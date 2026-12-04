#!/usr/bin/env python3
"""Usage: mock-proof-shipped.py [--jobs N] [--seeds FIRST-LAST|N,N…] FIXTURES ON_TOOL OFF_TOOL OUT

Generates each graph of a graph fuzzer run that SafeDITool accepted with two release builds, and pairs the mocks they
write for the mock proof to compare: ON_TOOL is the head with the mock gate's switches on (lay-out-mocks.sh all),
OFF_TOOL SafeDI 2.4.5 as released (graph-fuzzer.yml's MOCK_PROOF_OFF_COMMIT). FIXTURES is the directory the run wrote with SAFEDI_GRAPH_FUZZER_ACCEPTED_FIXTURES
(`GraphFuzzerAcceptedFixtures`): one JSON file per accepted graph, `<seed>-<UUID>.json`.

Each graph's modules are written under OUT/work and run as Bazel runs them: one `generate` per module, in order, with
`--combined-output`, `--module-info-output` and the `.safedi` files of the modules it lists. A graph in one module runs
with no module name, as the fuzzer's single-module harness does. A module runs with the conditions the harness gave it,
and DEBUG where they hold neither DEBUG nor NDEBUG, so that the mocks are those a debug build compiles.

Each module's combined output is split into its top-level blocks. For each mocked type whose blocks the two tools write
differently, OUT/pairs/<seed>-<UUID>-<module>-<type>/ holds:
  records.swift               ON_TOOL's extension blocks of the type, but a production root's initializer, which is no
                              mock and goes to production.swift alone
  walk.swift                  OFF_TOOL's extension blocks of the type, but a production root's initializer
  home<N>.swift               every other block ON_TOOL writes, in any module of the graph, that declares a function
                              and no mock(): each distinct home once, and where modules write one home (type and
                              functions) apart, the copy the pair's module resolves to (its own, else a dependency's)
  walk-home<N>.swift          the same of OFF_TOOL's blocks
  module-declarations.swift   ON_TOOL's file-scope type declarations in the pair's module (`__safeDI_Entered`, …)
  production.swift            ON_TOOL's production root initializer of the type (an extension block declaring `init()`
                              and no mock()), where the type is a production root: the mock proof compares the records'
                              event order with it (`MockProgramComparison.compareWithProduction`)
  configurations.swift        every configuration ON_TOOL declares in any module of the graph, a type's own inside its
                              extension: the fields an override can reach beneath the pair's SafeDIOverrides
  walk-configurations.swift   the same of OFF_TOOL's
  meta.tsv                    seed, graph file, module, type
A mocked type both tools write byte for byte alike is proved without a pair.

The module-level configurations of public mocks (`struct __safeDI_<Module>_<Type>_MockConfiguration`) sit outside any
type's extension, and another module's callers name their fields: for each module whose two outputs declare them
differently, OUT/configurations/<seed>-<UUID>-<module>/ holds records.swift (ON_TOOL's) and walk.swift (OFF_TOOL's),
which MockProofPairsTests compares as callers read them, and OUT/configurations.tsv lists those folders.

Every declaration of a module's generated code that code outside it can reach (`GeneratedDeclarationSurface`): for each
module whose two outputs differ at all, OUT/modules/<seed>-<UUID>-<module>/ holds records.swift and walk.swift, the
whole combined outputs, which MockProofPairsTests compares declaration by declaration (access, attributes, isolation,
signature, the attributes and capture lists of the closures in its body) and import by import, and OUT/modules.tsv lists
those folders.

OUT/graphs.tsv lists every graph: seed, graph file, and `pairs N`, `identical`, `rejected by both`, `rejected by ON`
or `rejected by OFF` with the first error. OUT/seeds.tsv lists every seed of --seeds (or every seed a graph or a
`<seed>.rejected` mark names): seed, graphs, and, where the run wrote no graph, `rejected by design` where the fuzzer
marked the seed as one whose graph the tool rejects (the corpus draws some on purpose; there is nothing to prove) and
`no accepted graph` otherwise. Exits 1 when any seed has no accepted graph and no mark, or any graph is rejected by
either tool, after writing everything: nothing is skipped without a line.
"""
import argparse
import collections
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys

FUNCTION = re.compile(r'\bfunc\s+(\w+)')
PRODUCTION_ROOT_INITIALIZER = re.compile(r'^\s*(?:(?:public|internal|package) )?(?:convenience )?init\(\) \{', re.M)


def is_production_root(block):
    """Whether an extension block is a production root's initializer: it declares `init()` and no mock()."""
    return 'func mock(' not in block and PRODUCTION_ROOT_INITIALIZER.search(block) is not None
EXTENSION = re.compile(r'^(?:(?:public|internal|package|private|fileprivate) )?extension ([\w.]+)')
CONFIGURATION = re.compile(r'^(?:nonisolated )?(?:(?:public|package|internal) )?(?:nonisolated )?struct (__safeDI_\w+_MockConfiguration)\b')


def configurations(text):
    """The module-level configuration structs of a combined output, by name."""
    found = {}
    lines = text.split('\n')
    for index, line in enumerate(lines):
        match = CONFIGURATION.match(line)
        if match:
            end = index + 1
            while end < len(lines) and lines[end] != '}':
                end += 1
            found[match.group(1)] = '\n'.join(lines[index:end + 1])
    return found


NESTED_CONFIGURATION = re.compile(r'^    (?:nonisolated )?(?:(?:public|package|internal) )?(?:nonisolated )?struct SafeDIMockConfiguration\b.*\{$')


def every_configuration(outputs, order):
    """Every configuration a graph's outputs declare, module by module in `order`: a type's own (`extension T { struct
    SafeDIMockConfiguration … }`, written back inside its extension) and a public mock's module-level one. Where two
    modules declare one type's configuration, the first in `order` is the one the pair's module sees."""
    found = []
    for module in order:
        lines = outputs[module].split('\n')
        extension = None
        index = 0
        while index < len(lines):
            line = lines[index]
            match = EXTENSION.match(line)
            if match:
                extension = match.group(1)
            if extension and NESTED_CONFIGURATION.match(line):
                end = index + 1
                while end < len(lines) and lines[end] != '    }':
                    end += 1
                found.append(f'extension {extension} {{\n' + '\n'.join(lines[index:end + 1]) + '\n}')
                index = end
            index += 1
        found += [block for _, block in sorted(configurations(outputs[module]).items())]
    return '\n\n'.join(found) + '\n'


FILE_SCOPE_TYPE = re.compile(r'^(?:(?:public|internal|package|private|fileprivate) )?(?:final )?(?:struct|class|enum|actor) ')


def blocks(text):
    """The top-level blocks of a combined output: each extension by its type, and each file-scope type declaration."""
    extensions = collections.defaultdict(list)
    declarations = []
    lines = text.split('\n')
    index = 0
    while index < len(lines):
        extension = EXTENSION.match(lines[index])
        if extension or FILE_SCOPE_TYPE.match(lines[index]):
            end = index + 1
            while end < len(lines) and lines[end] != '}':
                end += 1
            block = '\n'.join(lines[index:end + 1])
            if extension:
                extensions[extension.group(1)].append(block)
            else:
                declarations.append(block)
            index = end + 1
        else:
            index += 1
    return extensions, declarations


def generate(tool, graph, work):
    """Each module's combined output by name, or the first error."""
    os.makedirs(work, exist_ok=True)
    outputs = {}
    for module in graph['modules']:
        name = module['name']
        source = os.path.join(work, 'Sources', name)
        paths = []
        for relative, content in sorted(module['files'].items()):
            path = os.path.join(source, relative)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w') as file:
                file.write(content.replace('$FIXTURE_ROOT', work))
            paths.append(path)
        csv = os.path.join(work, name + '.csv')
        with open(csv, 'w') as file:
            file.write(','.join(paths))
        conditions = module['activeCompilationConditions']
        if 'NDEBUG' not in conditions and 'DEBUG' not in conditions:
            conditions = ['DEBUG'] + conditions
        output = os.path.join(work, name + '.swift')
        arguments = [tool, 'generate', csv, '--combined-output', output, '--active-compilation-conditions', ','.join(conditions)]
        if module['passesModuleName']:
            arguments += ['--module-name', module['name'], '--module-info-output', os.path.join(work, name + '.safedi')]
        if module['packageName']:
            arguments += ['--package-name', module['packageName']]
        if module['dependencies']:
            dependencies = os.path.join(work, name + '-dependencies.csv')
            with open(dependencies, 'w') as file:
                file.write(','.join(os.path.join(work, dependency + '.safedi') for dependency in module['dependencies']))
            arguments += ['--dependent-module-info-file-path', dependencies]
        result = subprocess.run(arguments, capture_output=True, text=True)
        if result.returncode != 0:
            return None, f'{name}: ' + ' '.join(result.stderr.split())[:300]
        with open(output) as file:
            outputs[name] = file.read()
    return outputs, None


def prove(job):
    path, on, off, out = job
    with open(path) as file:
        graph = json.load(file)
    identity = os.path.basename(path)[:-len('.json')]
    work = os.path.join(out, 'work', identity)
    shutil.rmtree(work, ignore_errors=True)
    on_outputs, on_error = generate(on, graph, os.path.join(work, 'on'))
    off_outputs, off_error = generate(off, graph, os.path.join(work, 'off'))
    shutil.rmtree(work, ignore_errors=True)
    row = [str(graph['seed']), os.path.basename(path)]
    if on_outputs is None or off_outputs is None:
        verdict = 'rejected by both' if on_outputs is None and off_outputs is None else ('rejected by ON' if on_outputs is None else 'rejected by OFF')
        return graph['seed'], row + [verdict, on_error or off_error], [], []
    on_blocks = {module: blocks(text) for module, text in on_outputs.items()}
    off_blocks = {module: blocks(text) for module, text in off_outputs.items()}
    dependencies_of = {module['name']: module['dependencies'] for module in graph['modules']}
    def homes_of(module_blocks, module):
        # The homes a pair in `module` sees: a block two modules write alike is written once, and where modules write one
        # home (its type and the functions it declares) apart, only the copy a call in `module` resolves to is kept: the
        # module's own, else that of the first module it depends on that writes one, else the first other module's.
        order = [module] + [name for name in dependencies_of.get(module, []) if name in module_blocks] + [name for name in module_blocks if name != module and name not in dependencies_of.get(module, [])]
        homes = {}
        for name in order:
            for type_name, type_blocks in module_blocks[name][0].items():
                for block in type_blocks:
                    if 'func ' in block and 'func mock(' not in block:
                        homes.setdefault((type_name, tuple(sorted(FUNCTION.findall(block)))), block)
        return list(dict.fromkeys(homes.values()))
    pairs = 0
    configuration_folders = []
    module_folders = []
    for module in on_outputs:
        on_configurations = configurations(on_outputs[module])
        off_configurations = configurations(off_outputs.get(module, ''))
        if on_configurations != off_configurations:
            folder = os.path.join(out, 'configurations', f'{identity}-{module}')
            os.makedirs(folder, exist_ok=True)
            for file_name, found in [('records.swift', on_configurations), ('walk.swift', off_configurations)]:
                with open(os.path.join(folder, file_name), 'w') as file:
                    file.write('\n\n'.join(found[name] for name in sorted(found)) + '\n')
            configuration_folders.append(os.path.basename(folder))
        if on_outputs[module] != off_outputs.get(module, ''):
            folder = os.path.join(out, 'modules', f'{identity}-{module}')
            os.makedirs(folder, exist_ok=True)
            for file_name, text in [('records.swift', on_outputs[module]), ('walk.swift', off_outputs.get(module, ''))]:
                with open(os.path.join(folder, file_name), 'w') as file:
                    file.write(text)
            module_folders.append(os.path.basename(folder))
    for module in on_outputs:
        on_extensions, off_extensions = on_blocks[module][0], off_blocks[module][0]
        declarations = on_blocks[module][1]
        mocked = [name for extensions in (on_extensions, off_extensions) for name, type_blocks in extensions.items() if any('func mock(' in block for block in type_blocks)]
        for name in dict.fromkeys(mocked):
            # A production root's initializer is no mock: the proof compares mocks, and production's text against 2.4.5 is
            # slice.sh's to judge ("same as 2.4.5 or registered"), so its block goes to production.swift alone.
            records = '\n\n'.join(block for block in on_extensions.get(name, []) if not is_production_root(block))
            walk = '\n\n'.join(block for block in off_extensions.get(name, []) if not is_production_root(block))
            if records == walk:
                continue
            pair = os.path.join(out, 'pairs', f'{identity}-{module}-{name}')
            os.makedirs(pair, exist_ok=True)
            for file_name, text in [('records.swift', records), ('walk.swift', walk), ('module-declarations.swift', '\n\n'.join(declarations))]:
                with open(os.path.join(pair, file_name), 'w') as file:
                    file.write(text + '\n')
            for prefix, side_homes, own in [('home', homes_of(on_blocks, module), on_extensions), ('walk-home', homes_of(off_blocks, module), off_extensions)]:
                for number, home in enumerate(home for home in side_homes if home not in own.get(name, [])):
                    with open(os.path.join(pair, f'{prefix}{number}.swift'), 'w') as file:
                        file.write(home + '\n')
            production = [block for block in on_extensions.get(name, []) if is_production_root(block)]
            if production:
                with open(os.path.join(pair, 'production.swift'), 'w') as file:
                    file.write('\n\n'.join(production) + '\n')
            # The pair's module first, then those it depends on, then the rest: the configuration its code names first.
            order = [module] + [name for name in dependencies_of.get(module, []) if name in on_outputs] + sorted(name for name in on_outputs if name != module and name not in dependencies_of.get(module, []))
            for file_name, side_outputs in [('configurations.swift', on_outputs), ('walk-configurations.swift', off_outputs)]:
                with open(os.path.join(pair, file_name), 'w') as file:
                    file.write(every_configuration(side_outputs, [name for name in order if name in side_outputs]))
            with open(os.path.join(pair, 'meta.tsv'), 'w') as file:
                file.write('\t'.join([str(graph['seed']), os.path.basename(path), module, name]) + '\n')
            pairs += 1
    return graph['seed'], row + [f'pairs {pairs}' if pairs else 'identical', ''], configuration_folders, module_folders


def seeds_named(text):
    if '-' in text:
        first, last = text.split('-')
        return list(range(int(first), int(last) + 1))
    return [int(seed) for seed in text.split(',') if seed]


def main():
    parser = argparse.ArgumentParser(usage=__doc__.split('\n')[0][len('Usage: '):])
    parser.add_argument('--jobs', type=int, default=os.cpu_count())
    parser.add_argument('--seeds')
    parser.add_argument('fixtures')
    parser.add_argument('on')
    parser.add_argument('off')
    parser.add_argument('out')
    arguments = parser.parse_args()
    on, off = os.path.abspath(arguments.on), os.path.abspath(arguments.off)
    out = os.path.abspath(arguments.out)
    # The comparison reads the folder even where no mock differs.
    os.makedirs(os.path.join(out, 'pairs'), exist_ok=True)
    names = os.listdir(arguments.fixtures)
    paths = sorted(os.path.join(arguments.fixtures, name) for name in names if name.endswith('.json'))
    # Seeds whose graph the tool rejected, as the corpus draws some by design (`GraphFuzzerAcceptedFixtures.writeRejected`).
    rejected_by_design = {int(name[:-len('.rejected')]) for name in names if name.endswith('.rejected')}
    rows = []
    configuration_folders = []
    module_folders = []
    graphs_by_seed = collections.Counter()
    with concurrent.futures.ProcessPoolExecutor(max_workers=arguments.jobs) as executor:
        for seed, row, folders, modules in executor.map(prove, [(path, on, off, out) for path in paths], chunksize=8):
            rows.append(row)
            configuration_folders += folders
            module_folders += modules
            graphs_by_seed[seed] += 1
    rows.sort(key=lambda row: (int(row[0]), row[1]))
    with open(os.path.join(out, 'graphs.tsv'), 'w') as file:
        file.write(''.join('\t'.join(row) + '\n' for row in rows))
    with open(os.path.join(out, 'configurations.tsv'), 'w') as file:
        file.write(''.join(folder + '\n' for folder in sorted(configuration_folders)))
    with open(os.path.join(out, 'modules.tsv'), 'w') as file:
        file.write(''.join(folder + '\n' for folder in sorted(module_folders)))
    seeds = seeds_named(arguments.seeds) if arguments.seeds else sorted(set(graphs_by_seed) | rejected_by_design)
    def outcome(seed):
        if graphs_by_seed[seed]:
            return ''
        return 'rejected by design' if seed in rejected_by_design else 'no accepted graph'
    missing = [seed for seed in seeds if outcome(seed) == 'no accepted graph']
    designed = [seed for seed in seeds if outcome(seed) == 'rejected by design']
    with open(os.path.join(out, 'seeds.tsv'), 'w') as file:
        file.write(''.join(f'{seed}\t{graphs_by_seed[seed]}\t{outcome(seed)}\n' for seed in seeds))
    verdicts = collections.Counter(row[2].split(' ')[0] if row[2].startswith('pairs') else row[2] for row in rows)
    pair_count = sum(int(row[2].split(' ')[1]) for row in rows if row[2].startswith('pairs'))
    print(f'{len(rows)} graphs of {len(seeds)} seeds: {dict(sorted(verdicts.items()))}, {pair_count} pairs; {len(designed)} seeds rejected by design; {len(missing)} seeds with no accepted graph')
    for seed in missing:
        print(f'no accepted graph: seed {seed}')
    for row in rows:
        if row[2].startswith('rejected'):
            print(f'{row[2]}: seed {row[0]} ({row[1]}): {row[3]}')
    return 1 if missing or any(row[2].startswith('rejected') for row in rows) else 0


if __name__ == '__main__':
    sys.exit(main())
