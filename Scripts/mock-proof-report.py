#!/usr/bin/env python3
"""Usage: mock-proof-report.py FIRST-LAST SUMMARY SHARD_OUT…

Combines the shards of a corpus's shipped mock proof (graph-fuzzer.yml's `mock_proof`). Each SHARD_OUT is one shard's
Scripts/mock-proof-shipped.py output: its graphs.tsv, and pairs.verdicts.tsv, which MockProofPairsTests wrote for its
pairs. Every seed FIRST…LAST must have an accepted graph in some shard, no graph may be rejected by either tool, and
every pair must be EQUAL. Writes the counts, each seed with no accepted graph, each rejected graph and each pair that is
not EQUAL to SUMMARY (Markdown, for the job summary) and to standard output, and exits 1 when any is listed: nothing is
skipped without a line.
"""
import collections
import os
import sys


def rows(path):
    if not os.path.exists(path):
        return None
    with open(path) as file:
        return [line.rstrip('\n').split('\t') for line in file if line.strip()]


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__.split('\n')[0])
    first, last = (int(seed) for seed in sys.argv[1].split('-'))
    summary_path = sys.argv[2]
    graphs = []
    verdicts = []
    faults = []
    for shard in sys.argv[3:]:
        shard_graphs = rows(os.path.join(shard, 'graphs.tsv'))
        shard_verdicts = rows(os.path.join(shard, 'pairs.verdicts.tsv'))
        if shard_graphs is None:
            faults.append(f'{shard}: no graphs.tsv, so the shard wrote no fixtures or the script did not run')
            continue
        if shard_verdicts is None and any(row[2].startswith('pairs') for row in shard_graphs):
            faults.append(f'{shard}: pairs were written and no pairs.verdicts.tsv, so the comparison did not run')
        graphs += shard_graphs
        verdicts += shard_verdicts or []
    graphs_by_seed = collections.Counter(int(row[0]) for row in graphs)
    missing = [seed for seed in range(first, last + 1) if graphs_by_seed[seed] == 0]
    rejected = [row for row in graphs if row[2].startswith('rejected')]
    unequal = [row for row in verdicts if row[1] != 'EQUAL']
    outcomes = collections.Counter('pairs' if row[2].startswith('pairs') else row[2] for row in graphs)
    lines = [
        f'Shipped mock proof of seeds {first}…{last}: {len(graphs)} accepted graphs, {dict(sorted(outcomes.items()))};'
        f' {len(verdicts)} pairs, {len(verdicts) - len(unequal)} EQUAL; {len(missing)} seeds with no accepted graph.',
        '',
    ]
    lines += [f'- harness: {fault}' for fault in faults]
    lines += [f'- no accepted graph: seed {seed}' for seed in missing]
    lines += [f'- {row[2]}: seed {row[0]} ({row[1]}): {row[3] if len(row) > 3 else ""}' for row in rejected]
    lines += [f'- not EQUAL: {row[0]}: {row[1]}' for row in unequal]
    text = '\n'.join(lines) + '\n'
    print(text, end='')
    with open(summary_path, 'a') as file:
        file.write(text)
    return 1 if faults or missing or rejected or unequal else 0


if __name__ == '__main__':
    sys.exit(main())
