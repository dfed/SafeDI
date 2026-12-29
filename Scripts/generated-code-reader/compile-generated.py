"""python3 -I compile-generated.py MADE.jsonl OUT.tsv RUNTIME [JOBS] : whether Swift accepts each text with its generated code, module by module, in Swift 6 and, where that refuses, in Swift 5.
MADE holds `id`, `text` and `made`; RUNTIME holds SafeDI.swiftmodule and libSafeDI.a. SWIFTC names the compiler. MODES=each compiles every text in Swift 6 and in Swift 5, each for itself, and gives both answers with their errors. Macros are taken out, and each module imports the ones before it. Functions that many stored texts call without declaring them (`note`, `keep`, `Stamp` and the like) are added to the first module.
A run that was cut off goes on where it stopped. A row is: id, the mode in which the production code compiles (`Swift 6`, `Swift 5 only` or `refused`), the same with the mocks under `#if DEBUG`, the first error without its names, the line it stands in, and the first errors. The errors are the production code’s, or the mocks’ where only those are refused."""
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

made, out, runtime = sys.argv[1:4]
jobs = int(sys.argv[4]) if len(sys.argv) > 4 else os.cpu_count()
each = os.environ.get('MODES') == 'each'
# The front end by itself gives the same errors as `swiftc` in less than half the time. On a Mac it would also need `-sdk`.
compiler = [os.environ.get('SWIFTC', '/opt/swift/usr/bin/swiftc').replace('swiftc', 'swift-frontend'), '-frontend']
runtime = os.path.abspath(runtime)
attribute = re.compile(r'(?:@(Instantiable|Received|Instantiated|Forwarded|SafeDIConfiguration)|#SafeDIConfiguration)\b')
declaration = re.compile(r'(?m)^[ \t]*(?:[@\w]+(?:\([^{\n]*?\))? )*(?:class|struct|actor|enum) (\w+)[^{\n]*\{')
forwarded = re.compile(r'[{}]|@Forwarded(?:\([^)]*\))?\s+(?:(?:public|package|internal|private|fileprivate|nonisolated|final|unowned|weak)(?:\(\w+\))? )*(?:let|var) (\w+|`\w+`)\s*:\s*([^\n=;{]+)')
helpers = {
    'note': 'public nonisolated func note(_ name: String, _ held: [AnyObject]) {}',
    'keep': 'public nonisolated func keep(_ value: Any) {}',
    'deeper': 'public nonisolated func deeper() -> Bool { false }',
    'rounds': 'public nonisolated(unsafe) var rounds = 0',
    'Stamp': 'public nonisolated struct Stamp: @unchecked Sendable { public init(_ name: String, _ entries: [Entry]) {} }',
    'Stamped': 'public nonisolated protocol Stamped { var stamp: Stamp { get } }',
    'stampOf': 'public nonisolated func stampOf(_ value: Any) -> Stamp { (value as! any Stamped).stamp }',
    'Entry': 'public nonisolated struct Entry { public init(_ label: String, _ field: Field) {} }',
    'Field': 'public nonisolated enum Field { case value(Stamp), once(() -> Stamp), open(() -> Stamp), none }',
}


def missing_helpers(text):
    used = {name for name in helpers if re.search(rf'(?<![.\w"]){name}\b(?!:)', text)}
    if used & {'Stamp', 'Stamped', 'stampOf'}:
        used |= {'Stamp', 'Stamped', 'stampOf', 'Entry', 'Field'}
    return ''.join(code + '\n' for name, code in helpers.items() if name in used and not re.search(rf'\b(?:func|var|let|struct|class|protocol|enum|actor|typealias) {name}\b', text))


def end(text, start, opening, closing):
    depth = 0
    for index in range(start, len(text)):
        depth += (text[index] == opening) - (text[index] == closing)
        if depth == 0:
            return index
    return len(text) - 1


def without_macros(text):
    result, index = '', 0
    while found := attribute.search(text, index):
        result += text[index:found.start()]
        index = found.end()
        if text[index:index + 1] == '(':
            index = end(text, index, '(', ')') + 1
    return result + text[index:]


def with_forwarded(text):
    """Adds the `ForwardedProperties` that the macro would add."""
    result, index = '', 0
    for found in declaration.finditer(text):
        body, properties, depth = text[found.end():end(text, found.end() - 1, '{', '}')], [], 0
        for part in forwarded.finditer(body):
            if part[0] == '{':
                depth += 1
            elif part[0] == '}':
                depth -= 1
            elif depth == 0:
                properties.append((part[1], part[2].split('//')[0].strip()))
        if properties and 'typealias ForwardedProperties' not in body:
            type = '(' + ', '.join(f'{a}: {b}' for a, b in properties) + ')' if len(properties) > 1 else properties[0][1]
            access = re.search(r'\b(public|open|package)\b', found[0])
            access = access[1].replace('open', 'public') + ' ' if access else ''
            result += text[index:found.end()] + f' {access}typealias ForwardedProperties = {type};'
            index = found.end()
    return result + text[index:]


def compiled(row, mode, mocks=True):
    parts = re.split(r'(?m)^// module: (\w+)(?: package: (\w+))?[^\n]*\n', row['text'])[1:]
    folder, seen, added = tempfile.mkdtemp(), [], missing_helpers('\n'.join(parts[2::3]))
    try:
        for module, package, body in zip(parts[::3], parts[1::3], parts[2::3]):
            imports = 'import SafeDI\n' + ''.join(f'import {name}\n' for name in seen)
            files = [f'{folder}/{module}_written.swift', f'{folder}/{module}_generated.swift']
            for path, code in zip(files, (without_macros(with_forwarded(body.split('\n// main')[0])), row['made'].get(module, ''))):
                with open(path, 'w') as file:
                    file.write(imports + code)
            if added and not seen:
                files.append(f'{folder}/{module}_added.swift')
                with open(files[-1], 'w') as file:
                    file.write(added)
            done = subprocess.run([*compiler, '-swift-version', mode, *(['-DDEBUG'] if mocks else []), '-parse-as-library', '-suppress-warnings', '-c', '-emit-module', '-emit-module-path', f'{folder}/{module}.swiftmodule', '-module-name', module, '-package-name', package or 'shop', '-I', runtime, '-I', folder, *files, '-o', f'{folder}/{module}.o'], capture_output=True, text=True)
            seen.append(module)
            if done.returncode:
                errors = [line for line in done.stderr.split('\n') if re.match(r'/.*error:', line)][:2]
                if not errors:
                    return f'{module}: code {done.returncode} {done.stderr[-200:]!r}', f'code {done.returncode}', ''
                path, number, _, _, message = errors[0].split(':', 4)
                with open(path) as file:
                    place = file.read().split('\n')[int(number) - 1].strip()
                return ' / '.join(line.split('/')[-1] for line in errors), re.sub(r"'[^']*'", "'…'", message).strip(), place
        return None
    finally:
        shutil.rmtree(folder)


def in_each_mode(key, row):
    """Swift 6 and Swift 5, each run for itself: the answer, the first error without its names, its line, and the first errors."""
    cells = []
    for mode in ('6', '5'):
        errors = compiled(row, mode)
        answer = 'no' if errors else 'yes'
        if errors and any('#if DEBUG' in code for code in [row['text'], *row['made'].values()]):
            alone = compiled(row, mode, mocks=False)
            answer = 'no' if alone else 'production yes, mocks no'
            errors = alone or errors
        texts, kind, place = errors or ('', '', '')
        cells += [answer, kind, place, texts]
    return key, '\t'.join(' '.join(cell.split()) for cell in cells)


def result(key, row):
    """Production code is judged apart from the mocks where both together are refused."""
    six = compiled(row, '6')
    five = compiled(row, '5') if six else None
    mode = 'Swift 6' if not six else 'refused' if five else 'Swift 5 only'
    alone, alone_mode = six, mode
    if six and any('#if DEBUG' in code for code in [row['text'], *row['made'].values()]):
        alone = compiled(row, '6', mocks=False)
        alone_mode = 'Swift 6' if not alone else 'Swift 5 only' if not five or not compiled(row, '5', mocks=False) else 'refused'
    texts, kind, place = alone or six or ('', '', '')
    return key, '\t'.join(' '.join(cell.split()) for cell in (alone_mode, mode, kind, place, texts))


def key(row):
    return hashlib.sha256((row['text'] + '\0' + json.dumps(row['made'])).encode()).hexdigest()


def rows():
    with open(made) as file:
        for line in file:
            yield json.loads(line)


done = {}
if os.path.exists(out + '.known'):
    with open(out + '.known') as file:
        done = dict(line.rstrip('\n').split('\t', 1) for line in file if line.endswith('\n'))
with open(out + '.known', 'a') as known, concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    waiting = set()

    def collect(finished):
        for future in finished:
            name, answer = future.result()
            done[name] = answer
            print(name, answer, sep='\t', file=known, flush=True)

    started = set(done)
    for row in rows():
        if (name := key(row)) in started:
            continue
        started.add(name)
        waiting.add(pool.submit(in_each_mode if each else result, name, row))
        if len(waiting) > 4 * jobs:
            finished, waiting = concurrent.futures.wait(waiting, return_when=concurrent.futures.FIRST_COMPLETED)
            collect(finished)
    collect(concurrent.futures.wait(waiting).done)
with open(out, 'w') as file:
    if each:
        print('id', *(f'{mode}{cell}' for mode in ('Swift 6', 'Swift 5') for cell in ('', ': first error without names', ': line', ': errors')), sep='\t', file=file)
    else:
        print('id', 'production code compiles in', 'with its mocks', 'first error without names', 'line', 'errors', sep='\t', file=file)
    for row in rows():
        print(row['id'], done[key(row)], sep='\t', file=file)
