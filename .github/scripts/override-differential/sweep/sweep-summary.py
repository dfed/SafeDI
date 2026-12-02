#!/usr/bin/env python3
"""sweep-summary.py RESULTS_FILE
For .github/workflows/sweep.yml: every shard's lines in one file. Counts the graphs, probes, dropped and differing,
and lists every graph line that is neither "differing 0" nor "rejected by both", then counts.py's lines for those.
NOT YET RUN ON A RUNNER (written 2026-12-02)."""
import re, sys
graphs, counts = [], []
for line in open(sys.argv[1], errors="replace"):
    line = line.rstrip("\n")
    if line.startswith("counts "): counts.append(line)
    elif re.match(r"gen[23]-\d+[fr] ", line): graphs.append(line)
total = {"probes": 0, "dropped": 0, "differing": 0}
rejected = generate_differs = clean = no_lazy = 0; report = []
for line in graphs:
    if "rejected by both" in line: rejected += 1; continue
    if "no lazy value" in line: no_lazy += 1; continue
    if "GENERATE DIFFERS" in line: generate_differs += 1; report.append(line); continue
    found = {key: re.search(key + r" (\d+)", line) for key in total}
    if not all(found.values()): report.append(line + "   <- no counts in this line"); continue
    for key in total: total[key] += int(found[key].group(1))
    if int(found["differing"].group(1)) == 0: clean += 1
    else: report.append(line)
print(f"graphs {len(graphs)} (expected 2000): differing 0 on {clean}, rejected by both {rejected}, no lazy value {no_lazy}, GENERATE DIFFERS {generate_differs}, to read {len(report) - generate_differs}")
print(f"probes {total['probes']}, dropped {total['dropped']}, differing {total['differing']}")
if len(graphs) != 2000: print("WARNING: not 2,000 graph lines: a shard is missing or a graph printed no line")
print("\n".join(["", "Graphs to read:"] + (report or ["none"])))
print("\n".join(["", "Evaluations and kept order (counts.py):"] + (counts or ["none"])))
