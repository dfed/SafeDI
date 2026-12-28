"""python3 -I compile-generated.py MADE.jsonl OUT.tsv RUNTIME [JOBS] : whether Swift accepts each text with its generated code, module by module, in Swift 6 and, where that refuses, in Swift 5.
MADE holds `id`, `text` and `made`; RUNTIME holds SafeDI.swiftmodule and libSafeDI.a. SWIFTC names the compiler. Macros are taken out, and each module imports the ones before it.
A run that was cut off goes on where it stopped. A row is: id, result in Swift 6, result in Swift 5 (`-` if not needed), the first errors."""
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
swiftc = os.environ.get('SWIFTC', '/opt/swift/usr/bin/swiftc')
runtime = os.path.abspath(runtime)
attribute = re.compile(r'@(Instantiable|Received|Instantiated|Forwarded|SafeDIConfiguration)\b')
declaration = re.compile(r'(?m)^[ \t]*(?:[@\w]+(?:\([^{\n]*?\))? )*(?:class|struct|actor|enum) (\w+)[^{\n]*\{')
forwarded = re.compile(r'[{}]|@Forwarded(?:\([^)]*\))?\s+(?:(?:public|package|internal|private|fileprivate|nonisolated|final|unowned|weak)(?:\(\w+\))? )*(?:let|var) (\w+|`\w+`)\s*:\s*([^\n=;{]+)')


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


def compiled(row, mode):
    parts = re.split(r'(?m)^// module: (\w+)(?: package: (\w+))?[^\n]*\n', row['text'])[1:]
    folder, seen = tempfile.mkdtemp(), []
    try:
        for module, package, body in zip(parts[::3], parts[1::3], parts[2::3]):
            imports = 'import SafeDI\n' + ''.join(f'import {name}\n' for name in seen)
            files = [f'{folder}/{module}_written.swift', f'{folder}/{module}_generated.swift']
            for path, code in zip(files, (without_macros(with_forwarded(body.split('\n// main')[0])), row['made'].get(module, ''))):
                with open(path, 'w') as file:
                    file.write(imports + code)
            done = subprocess.run([swiftc, '-swift-version', mode, '-DDEBUG', '-parse-as-library', '-wmo', '-suppress-warnings', '-c', '-emit-module', '-emit-module-path', f'{folder}/{module}.swiftmodule', '-module-name', module, '-package-name', package or 'shop', '-I', runtime, '-I', folder, *files, '-o', f'{folder}/{module}.o'], capture_output=True, text=True)
            seen.append(module)
            if done.returncode:
                errors = [line.split('/')[-1] for line in done.stderr.split('\n') if re.match(r'/.*error:', line)][:2]
                return ' / '.join(errors) or f'{module}: code {done.returncode} {done.stderr[-200:]!r}'
        return ''
    finally:
        shutil.rmtree(folder)


def result(key, row):
    six = compiled(row, '6')
    five = compiled(row, '5') if six else None
    return key, '\t'.join(['refused' if six else 'compiles', '-' if five is None else 'refused' if five else 'compiles', (six + (' || ' + five if five else '')).replace('\t', ' ')])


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
        waiting.add(pool.submit(result, name, row))
        if len(waiting) > 4 * jobs:
            finished, waiting = concurrent.futures.wait(waiting, return_when=concurrent.futures.FIRST_COMPLETED)
            collect(finished)
    collect(concurrent.futures.wait(waiting).done)
with open(out, 'w') as file:
    print('id', 'Swift 6', 'Swift 5', 'errors', sep='\t', file=file)
    for row in rows():
        print(row['id'], done[key(row)], sep='\t', file=file)
