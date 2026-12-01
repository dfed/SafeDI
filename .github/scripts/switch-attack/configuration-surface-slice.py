#!/usr/bin/env python3
"""configuration-surface-slice.py RELEASE_TOOL HEAD_TOOL GENERATOR FIRST LAST OUTPUT [--flags F] [--workers N]

Runs every mocks slice's graphs through the release (2.4.5's `SafeDITool`) and the head, and compares only the mock
configurations each declares (`configuration-surface-check.py`), outside every approved-differences reader: a mock's
configuration keeps the release's fields, types, defaults and initializers, and no approved difference covers one.

GENERATOR is a slice's graph generator (gen2.py, gen3.py): `GENERATOR SEED [r] [F]` prints a graph, whose `// module:
NAME … PACKAGE` lines, if any, start each module's file. Each module is run through `generate` as Bazel runs it, one
run per module, each reading the `.safedi` of the modules before it. Both declaration orders run, and the release's
other order is the check's third input, so a field the release itself has under only one order is not compared. The
release's outputs are kept in OUTPUT/release and reused. Writes OUTPUT/report.txt (one line per graph) and prints the
counts; exits 1 when a configuration differs or the head rejects a graph the release accepts."""
import argparse, concurrent.futures, importlib.util, os, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('surface', os.path.join(here, 'configuration-surface-check.py'))
surface = importlib.util.module_from_spec(spec); spec.loader.exec_module(surface)

def modules(graph):
    """[(name, package, text)] in the graph's order; one module `M` without a package where it names none."""
    found, current = [], None
    for line in graph.split('\n'):
        if line.startswith('// module: '):
            parts = line.split(); current = [parts[2], parts[4] if len(parts) > 4 else None, [line]]; found.append(current)
        elif current is not None:
            current[2].append(line)
    if not found: return [('M', None, graph)]
    return [(name, package, '\n'.join(lines).rstrip('\n') + '\n') for name, package, lines in found]

def generate(tool, graph, directory):
    """Combined output of every module, or None with the first failing module's standard error."""
    os.makedirs(directory, exist_ok=True)
    combined, previous = [], []
    for name, package, text in modules(graph):
        source = os.path.join(directory, name + '.swift'); open(source, 'w').write(text)
        csv = os.path.join(directory, name + '.csv'); open(csv, 'w').write(source)
        output = os.path.join(directory, name + '.out.swift')
        if os.path.exists(output): os.remove(output)
        arguments = [tool, 'generate', csv, '--combined-output', output, '--compiler-receives-input-paths-unchanged',
                     '--module-info-output', os.path.join(directory, name + '.safedi'), '--module-name', name]
        if package: arguments += ['--package-name', package]
        if previous:
            dependencies = os.path.join(directory, name + '-dependencies.csv')
            open(dependencies, 'w').write(','.join(previous)); arguments += ['--dependent-module-info-file-path', dependencies]
        run = subprocess.run(arguments, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        if run.returncode != 0: return None, run.stderr
        combined.append(open(output).read() if os.path.exists(output) else '')
        previous.append(os.path.join(directory, name + '.safedi'))
    return '\n'.join(combined), ''

def judge(arguments, seed):
    lines = []
    graphs = {}
    for order in ('f', 'r'):
        command = [sys.executable, '-I', arguments.generator, str(seed)] + (['r'] if order == 'r' else []) + ([arguments.flags] if arguments.flags else [])
        graphs[order] = subprocess.run(command, capture_output=True, text=True, check=True).stdout
    release = {}
    for order in ('f', 'r'):
        kept = os.path.join(arguments.output, 'release', '%d%s.swift' % (seed, order))
        if os.path.exists(kept): release[order] = open(kept).read() or None; continue
        code, _ = generate(arguments.release, graphs[order], os.path.join(arguments.output, 'work', '%d%s-release' % (seed, order)))
        open(kept, 'w').write(code or ''); release[order] = code
    for order, other in (('f', 'r'), ('r', 'f')):
        name = '%d%s' % (seed, order)
        if release[order] is None: lines.append('%s RELEASE-REJECTS' % name); continue
        head, error = generate(arguments.head, graphs[order], os.path.join(arguments.output, 'work', name + '-head'))
        if head is None:
            lines.append('%s HEAD-REJECTS %s' % (name, (error.strip().split('\n') or [''])[0][:200])); continue
        found = surface.differences(surface.surfaces(release[order]), surface.surfaces(head),
                                    surface.surfaces(release[other]) if release[other] is not None else None)
        lines.append('%s %s' % (name, 'DIFFERS ' + ' | '.join(found) if found else 'SAME'))
    return lines

def main():
    parser = argparse.ArgumentParser(usage=__doc__.split('\n\n')[0])
    for name in ('release', 'head', 'generator'): parser.add_argument(name)
    parser.add_argument('first', type=int); parser.add_argument('last', type=int); parser.add_argument('output')
    parser.add_argument('--flags', default=''); parser.add_argument('--workers', type=int, default=os.cpu_count() or 4)
    arguments = parser.parse_args()
    arguments.release, arguments.head, arguments.generator = (os.path.abspath(p) for p in (arguments.release, arguments.head, arguments.generator))
    os.makedirs(os.path.join(arguments.output, 'release'), exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(arguments.workers) as pool:
        results = list(pool.map(lambda seed: judge(arguments, seed), range(arguments.first, arguments.last + 1)))
    lines = [line for result in results for line in result]
    open(os.path.join(arguments.output, 'report.txt'), 'w').write('\n'.join(lines) + '\n')
    count = lambda word: sum(1 for line in lines if line.split(' ', 2)[1] == word)
    print('configuration surfaces against the release: judged %d, SAME %d, DIFFERS %d, HEAD-REJECTS %d, RELEASE-REJECTS %d'
          % (len(lines) - count('RELEASE-REJECTS'), count('SAME'), count('DIFFERS'), count('HEAD-REJECTS'), count('RELEASE-REJECTS')))
    for line in lines:
        if line.split(' ', 2)[1] in ('DIFFERS', 'HEAD-REJECTS'): print(line[:400])
    sys.exit(1 if count('DIFFERS') or count('HEAD-REJECTS') else 0)

if __name__ == '__main__':
    main()
