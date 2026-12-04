#!/usr/bin/env python3
"""Usage: mock-proof-report.py FIRST-LAST SUMMARY SHARD_OUT…

Combines the shards of a corpus's shipped mock proof (graph-fuzzer.yml's `mock_proof`). Each SHARD_OUT is one shard's
Scripts/mock-proof-shipped.py output: its graphs.tsv, and pairs.verdicts.tsv, which MockProofPairsTests wrote for its
pairs. Every seed FIRST…LAST must have an accepted graph in some shard, no graph may be rejected by either tool, and
every pair must be EQUAL, as must every module's configurations (`configurations.verdicts.tsv`) and the declarations
every module's code outside it reaches (`modules.verdicts.tsv`). A seed the fuzzer marked as one whose graph the tool rejects by design (its shard's seeds.tsv
says `rejected by design`) has nothing to prove: it is skipped, and named with the count in the summary. Writes the counts, each seed with no accepted graph, each rejected graph and each pair that is
not EQUAL to SUMMARY (Markdown, for the job summary) and to standard output, and exits 1 when any is listed: nothing is
skipped without a line. As a canary that ON and OFF are different tools, it also fails when the two wrote the same mocks
for every graph both generated.

An existing entry may allow a pair that is DIFFERENT only where the proof itself shows that the mock's events come in
production's order for that root (the lead, 12-02): Scripts/mock-proof-allowances.tsv lists each pair an entry is
claimed for (a pattern of its folder's name, entry, why: `<seed>-*-<module>-<type>` for a corpus root, the pair's own
name for a test's pair), and the shard's pairs.production-order.tsv holds the comparison of the
pair's records mock with production for that root (folder, then EQUAL or what differs). A DIFFERENT pair is allowed only
when an allowance names its root and that comparison is EQUAL: order may follow production, and nothing else may
differ. Otherwise it stays listed, with what is missing.
"""
import collections
import fnmatch
import os
import sys


def rows(path):
    if not os.path.exists(path):
        return None
    with open(path) as file:
        return [line.rstrip('\n').split('\t') for line in file if line.strip()]


ALLOWANCES = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mock-proof-allowances.tsv')


def allowance_of(folder, allowances):
    """The allowance whose pattern matches the name of a pair's folder (`<seed>-<identity>-<module>-<type>` for a corpus
    root), or None."""
    name = os.path.basename(folder)
    for pattern, entry, why in allowances:
        if fnmatch.fnmatchcase(name, pattern):
            return entry, why
    return None


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__.split('\n')[0])
    first, last = (int(seed) for seed in sys.argv[1].split('-'))
    summary_path = sys.argv[2]
    graphs = []
    designed = set()
    verdicts = []
    production_orders = {}
    configuration_rows = []
    configuration_count = 0
    module_rows = []
    module_count = 0
    field_count = 0
    unjudged_fields = []
    faults = []
    allowances = [row[:3] for row in rows(ALLOWANCES) or [] if not row[0].startswith('#') and len(row) >= 3]
    for shard in sys.argv[3:]:
        shard_graphs = rows(os.path.join(shard, 'graphs.tsv'))
        shard_verdicts = rows(os.path.join(shard, 'pairs.verdicts.tsv'))
        if shard_graphs is None:
            faults.append(f'{shard}: no graphs.tsv, so the shard wrote no fixtures or the script did not run')
            continue
        if shard_verdicts is None and any(row[2].startswith('pairs') for row in shard_graphs):
            faults.append(f'{shard}: pairs were written and no pairs.verdicts.tsv, so the comparison did not run')
        graphs += shard_graphs
        designed |= {int(row[0]) for row in rows(os.path.join(shard, 'seeds.tsv')) or [] if len(row) > 2 and row[2] == 'rejected by design'}
        verdicts += shard_verdicts or []
        # The module-level configurations two tools declare differently (`configurations.tsv`), compared as callers read
        # them by MockProofPairsTests (`configurations.verdicts.tsv`): each must be EQUAL as a pair is.
        shard_configurations = rows(os.path.join(shard, 'configurations.tsv')) or []
        configuration_verdicts = rows(os.path.join(shard, 'configurations.verdicts.tsv'))
        if shard_configurations and configuration_verdicts is None:
            faults.append(f'{shard}: configurations were written and no configurations.verdicts.tsv, so their comparison did not run')
        configuration_rows += [row for row in configuration_verdicts or [] if len(row) > 1 and row[1] != 'EQUAL']
        configuration_count += len(shard_configurations)
        # Every module whose two outputs differ (`modules.tsv`), compared declaration by declaration by MockProofPairsTests
        # (`modules.verdicts.tsv`, `GeneratedDeclarationSurface`): each must be EQUAL as a pair is.
        shard_modules = rows(os.path.join(shard, 'modules.tsv')) or []
        module_verdicts = rows(os.path.join(shard, 'modules.verdicts.tsv'))
        if shard_modules and module_verdicts is None:
            faults.append(f'{shard}: modules were written and no modules.verdicts.tsv, so their declarations were not compared')
        module_rows += [row for row in module_verdicts or [] if len(row) > 1 and row[1] != 'EQUAL']
        module_count += len(shard_modules)
        # Every override field of each pair and whether each run read it (`pairs.fields.tsv`: folder, path, declared, read
        # by the records, read by the walk): a field of an EQUAL pair that neither run read was never judged.
        equal_pairs = {row[0] for row in shard_verdicts or [] if len(row) > 1 and row[1] == 'EQUAL'}
        for row in rows(os.path.join(shard, 'pairs.fields.tsv')) or []:
            if len(row) == 5 and row[0] in equal_pairs:
                field_count += 1
                if row[3] == '0' and row[4] == '0':
                    unjudged_fields.append(row)
        for row in rows(os.path.join(shard, 'pairs.production-order.tsv')) or []:
            production_orders[row[0]] = row[1] if len(row) > 1 else ''

    graphs_by_seed = collections.Counter(int(row[0]) for row in graphs)
    missing = [seed for seed in range(first, last + 1) if graphs_by_seed[seed] == 0 and seed not in designed]
    skipped = [seed for seed in range(first, last + 1) if graphs_by_seed[seed] == 0 and seed in designed]
    rejected = [row for row in graphs if row[2].startswith('rejected')]
    unequal = []
    allowed = []
    for row in verdicts:
        if row[1] == 'EQUAL':
            continue
        allowance = allowance_of(row[0], allowances) if row[1].startswith('DIFFERENT') else None
        if allowance is None:
            unequal.append(row)
        elif production_orders.get(row[0]) == 'EQUAL':
            allowed.append(row + [f'entry {allowance[0]} ({allowance[1]}); the mock\'s events come in production\'s order'])
        else:
            order = production_orders.get(row[0])
            missing_proof = 'no comparison with production ran' if order is None else f'production\'s order differs: {order}'
            unequal.append([row[0], f'{row[1]}; entry {allowance[0]} is claimed, and {missing_proof}'])
    outcomes = collections.Counter('pairs' if row[2].startswith('pairs') else row[2] for row in graphs)
    lines = [
        f'Shipped mock proof of seeds {first}…{last}: {len(graphs)} accepted graphs, {dict(sorted(outcomes.items()))};'
        f' {len(verdicts)} pairs, {len(verdicts) - len(unequal) - len(allowed)} EQUAL, {len(allowed)} allowed by an entry;'
        f' {len(skipped)} seeds rejected by design, skipped; {len(missing)} seeds with no accepted graph;'
        f' {configuration_count} modules declare their configurations differently, {configuration_count - len(configuration_rows)} of them alike to callers;'
        f' {module_count} modules generate other code, {module_count - len(module_rows)} of them with the same declarations;'
        f' {field_count} override fields of EQUAL pairs, {field_count - len(unjudged_fields)} of them judged.',
        '',
    ]
    # The canary: a run whose two tools write the same mocks for every graph compared nothing, as when both sides were
    # built from one source.
    generated = [row for row in graphs if not row[2].startswith('rejected')]
    if generated and not any(row[2].startswith('pairs') for row in generated):
        faults.append(f'ON and OFF wrote the same mocks for every one of the {len(generated)} graphs both generated, so the two tools are not different builds and the proof compared nothing')
    lines += [f'- harness: {fault}' for fault in faults]
    lines += [f'- no accepted graph: seed {seed}' for seed in missing]
    lines += [f'- {row[2]}: seed {row[0]} ({row[1]}): {row[3] if len(row) > 3 else ""}' for row in rejected]
    lines += [f'- not EQUAL: {row[0]}: {row[1]}' for row in unequal]
    lines += [f'- allowed: {row[0]}: {row[2]}; {row[1]}' for row in allowed]
    lines += [f'- configurations not EQUAL: {row[0]}: {row[1]}' for row in configuration_rows]
    lines += [f'- declarations not EQUAL: {row[0]}: {row[1]}' for row in module_rows]
    lines += [f'- override never judged: {row[0]}: safeDIOverrides.{row[1]}' for row in unjudged_fields]
    if skipped:
        lines.append(f'- rejected by design, nothing to prove ({len(skipped)} seeds): ' + ', '.join(str(seed) for seed in skipped))
    text = '\n'.join(lines) + '\n'
    print(text, end='')
    with open(summary_path, 'a') as file:
        file.write(text)
    return 1 if faults or missing or rejected or unequal or configuration_rows or module_rows or unjudged_fields else 0


if __name__ == '__main__':
    sys.exit(main())
