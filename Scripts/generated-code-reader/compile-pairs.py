"""python3 compile-pairs.py ONE.jsonl TWO.jsonl ONE.tsv TWO.tsv RUNTIME CACHE [JOBS] : whether Swift accepts the generated code of two versions, a pair at a time.
Both files hold the same ids in the same order, with `id`, `text` and `made` as for compile-generated.py. A module whose sources and whose lower modules are the same is compiled once, and its result is kept in the folder CACHE. Swift 5 runs only where Swift 6 refuses; `yes*` marks an answer taken over from Swift 6.
A run that was cut off goes on where it stopped. A row is: id, then for Swift 6 and for Swift 5 the answer (`yes`, `no` or `production yes, mocks no`), the first errors, the first error without its names, and its line. The errors name the refused module first: a module that only one version wrote has nothing to be compared with."""
import concurrent.futures
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import threading

inputs, outputs, (runtime, cache) = sys.argv[1:3], sys.argv[3:5], map(os.path.abspath, sys.argv[5:7])
jobs = int(sys.argv[7]) if len(sys.argv) > 7 else os.cpu_count()
os.makedirs(cache, exist_ok=True)
# The functions of compile-generated.py, without the run at its end.
sys.argv = ['compile-generated.py', inputs[0], outputs[0], runtime]
helper = {}
exec((pathlib.Path(__file__).parent / 'compile-generated.py').read_text().split('\ndone = {}\n')[0], helper)
refusals = {}


def compiled(row, mode, mocks=True):
    parts = re.split(r'(?m)^// module: (\w+)(?: package: (\w+))?[^\n]*\n', row['text'])[1:]
    folder, seen, chain = tempfile.mkdtemp(), [], f'{mode} {mocks}'
    added = helper['missing_helpers']('\n'.join(parts[2::3]))
    try:
        for module, package, body in zip(parts[::3], parts[1::3], parts[2::3]):
            imports = 'import SafeDI\n' + ''.join(f'import {name}\n' for name in seen)
            sources = {
                f'{module}_written.swift': imports + helper['without_macros'](helper['with_forwarded'](body.split('\n// main')[0])),
                f'{module}_generated.swift': imports + row['made'].get(module, ''),
            }
            if added and not seen:
                sources[f'{module}_added.swift'] = added
            chain = hashlib.sha256('\0'.join([chain, module, package or 'shop', *sources.values()]).encode()).hexdigest()
            seen.append(module)
            built, kept = f'{folder}/{module}.swiftmodule', f'{cache}/{chain}'
            if chain in refusals:
                return refusals[chain]
            if os.path.exists(kept):
                os.symlink(kept, built)
                continue
            for name, code in sources.items():
                pathlib.Path(folder, name).write_text(code)
            done = subprocess.run([*helper['compiler'], '-swift-version', mode, *(['-DDEBUG'] if mocks else []), '-parse-as-library', '-suppress-warnings', '-c', '-emit-module', '-emit-module-path', built, '-module-name', module, '-package-name', package or 'shop', '-I', runtime, '-I', folder, *(f'{folder}/{name}' for name in sources), '-o', f'{folder}/{module}.o'], capture_output=True, text=True)
            if done.returncode:
                errors = [line for line in done.stderr.split('\n') if re.match(r'/.*error:', line)][:2]
                if not errors:
                    return f'{module}: code {done.returncode} {done.stderr[-200:]!r}', f'code {done.returncode}', ''
                path, number, _, _, message = errors[0].split(':', 4)
                place = pathlib.Path(path).read_text().split('\n')[int(number) - 1].strip()
                refusals[chain] = ' / '.join(line.split('/')[-1] for line in errors), re.sub(r"'[^']*'", "'…'", message).strip(), place
                return refusals[chain]
            shutil.copy(built, f'{kept}.{threading.get_ident()}')
            os.rename(f'{kept}.{threading.get_ident()}', kept)
        return None
    finally:
        shutil.rmtree(folder)


def answers(line):
    row, cells = json.loads(line), []
    for mode in ('6', '5'):
        if cells and cells[0] == 'yes':
            cells += ['yes*', '', '', '']
            break
        errors = compiled(row, mode)
        answer = 'no' if errors else 'yes'
        if errors and any('#if DEBUG' in code for code in [row['text'], *row['made'].values()]):
            alone = compiled(row, mode, mocks=False)
            answer = 'no' if alone else 'production yes, mocks no'
            errors = alone or errors
        cells += [answer, *(errors or ('', '', ''))]
    return '\t'.join(' '.join(cell.split()) for cell in [row['id'], *cells])


def finished_rows(path):
    if not os.path.exists(path):
        return set()
    with open(path) as file:
        return {line.split('\t')[0] for line in file if line.endswith('\n')}


have = [finished_rows(path) for path in outputs]
with open(inputs[0]) as one, open(inputs[1]) as two, open(outputs[0], 'a') as first, open(outputs[1], 'a') as second, concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    files, waiting = (first, second), set()

    def pair(lines):
        return [(version, answers(line)) for version, line in lines]

    def collect(finished):
        for future in finished:
            for version, answer in future.result():
                print(answer, file=files[version], flush=True)

    for lines in zip(one, two, strict=True):
        ids = [json.loads(line)['id'] for line in lines]
        if ids[0] != ids[1]:
            sys.exit(f'the two files differ in their ids: {ids}')
        if left := [(version, line) for version, line in enumerate(lines) if ids[0] not in have[version]]:
            waiting.add(pool.submit(pair, left))
        if len(waiting) > 10 * jobs:
            finished, waiting = concurrent.futures.wait(waiting, return_when=concurrent.futures.FIRST_COMPLETED)
            collect(finished)
    collect(concurrent.futures.wait(waiting).done)
