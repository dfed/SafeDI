#!/usr/bin/env python3
"""summary.py RESULTS_FILE [HEAD MODE [FIRST LAST]]
For sweep.yml: reads every shard's lines of a byte slice (shard.sh) and prints the slice's verdict in the layout of
the gate's claim block: head, build, base, switches, seeds, counts, readers. It is not a sealed claim block
(claim-block.py seals one run of gate.sh, and this joins several), so it says so; the counts are the gate's own
verdict for each graph. Exits 1 unless every graph asked for was judged, every shard agrees on the header, and no
graph is DIFF, EXITDIFF or ERRDIFF."""
import collections
import sys


def main(arguments):
    first, last = (int(arguments[3]), int(arguments[4])) if len(arguments) >= 5 else (0, 4999)
    headers, graphs, failed, diffs = set(), {}, [], collections.defaultdict(list)
    with open(arguments[0], errors="replace") as handle:
        for line in handle:
            kind, _, rest = line.rstrip("\n").partition(" ")
            if kind == "header":
                headers.add(rest)
            elif kind == "graph" and rest:
                graphs[rest.split(" ", 1)[0]] = rest
            elif kind == "shard-failed":
                failed.append(rest)
            elif kind == "diff":
                name, _, text = rest.partition(" ")
                diffs[name].append(text)
    expected = (last - first + 1) * 2
    counts = collections.Counter(line.split(" ")[1] for line in graphs.values() if " " in line)
    entries = collections.Counter(entry for line in graphs.values() for word in line.split(" ") if word.startswith("entries=") for entry in word[len("entries="):].split(","))
    debug_only = sum(1 for line in graphs.values() if "debug-text-differs" in line)
    differing = sorted((name for name, line in graphs.items() if line.split(" ")[1] in ("DIFF", "EXITDIFF", "ERRDIFF")), key=lambda name: (int(name[:-1]), name[-1]))
    unexplained = counts["DIFF"] + counts["EXITDIFF"] + counts["ERRDIFF"]
    problems = []
    if len(headers) != 1:
        problems.append(f"{len(headers)} different headers among the shards")
    if failed:
        problems.append(f"{len(failed)} shard(s) judged nothing")
    if len(graphs) != expected:
        problems.append(f"{len(graphs)} graphs judged of {expected}")
    if unexplained:
        problems.append(f"{unexplained} unexplained")
    fields = dict(field.split("=", 1) for field in sorted(headers)[0].split("\t") if "=" in field) if headers else {}
    verdict = "CLEAN" if not problems else "NOT CLEAN (" + "; ".join(problems) + ")"
    lines = [f"=== SLICE ON LINUX RUNNERS gate.sh {fields.get('mode', '?')} (joined from shards; not a sealed claim block) ===",
             f"head: {fields.get('head', '?')}", f"build: {fields.get('build', '?')} (a Linux binary: its hash is not the Mac tool's; the commit and the uncommitted hash are what to compare)",
             f"uncommitted: {fields.get('on_uncommitted', '?')}", f"base: {fields.get('base', '?')}", f"switches: {fields.get('switches', '?')}",
             f"seeds: {first}...{last}, two orders, draws 'v' unless the run set GATE_DRAWS", f"expected: {expected}", f"judged: {len(graphs)}",
             f"same: {counts['SAME']} (of them {debug_only} whose text inside #if DEBUG alone differs, production mode)",
             f"approved: {counts['APPROVED']}" + "".join(f" {entry}={count}" for entry, count in entries.most_common()),
             f"known: {counts['KNOWN']}", f"diff: {counts['DIFF']}", f"err: EXITDIFF {counts['EXITDIFF']}, ERRDIFF {counts['ERRDIFF']}, ERRSAME {counts['ERRSAME']}",
             f"reader: {fields.get('reader', '?')} (line {fields.get('reader_line', '?')})", f"scripts: {fields.get('scripts', '?')}", f"compiler: {fields.get('swift', '?')}",
             f"verdict: {verdict}", "=== END ==="]
    lines += [f"shard that judged nothing: {line}" for line in failed]
    if differing:
        lines += ["", f"Differing graphs ({len(differing)}): " + " ".join(differing), ""]
        for name in differing[:40]:
            lines += [graphs[name]] + ["    " + text for text in diffs.get(name, [])[:12]]
    print("\n".join(lines))
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
