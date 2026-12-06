#!/bin/bash
# shard.sh SHARD SHARDS PREPARED RESULTS HEAD MODE [FIRST LAST]
# For sweep.yml: runs the byte gate (gate.sh of the byte branch, as prepare.sh packed it) over this shard's share of
# seeds FIRST...LAST (default 0...4999, both declaration orders: the full slice's 10,000 graphs), a contiguous run
# of them. Writes the gate's line for each graph, one `header` line a shard, and, for each differing graph, the first
# lines of the diff of its two outputs, to RESULTS. Exits 0 whatever the graphs read: summary.py gives the verdict.
set -uo pipefail
shard=$1; shards=$2; prepared=$3; results=$4; mode=${6:?HEAD MODE}; first=${7:-0}; last=${8:-4999}
count=$(( last - first + 1 ))
from=$(( first + shard * count / shards )); to=$(( first + (shard + 1) * count / shards - 1 ))
mkdir -p "$results"
printf 'header %s\n' "$(tr '\n' '\t' < "$prepared/header.txt")" > "$results/0-header.txt"
if (( to < from )); then exit 0; fi
chmod +x "$prepared/on/SafeDITool" "$prepared/off/SafeDITool" "$prepared/readers/approved-production-differences"
out=${RUNNER_TEMP:-$HOME/.cache/SafeDITests}/slice-sweep-out; export TMPDIR=$out-tmp; mkdir -p "$TMPDIR"
status=0
GATE_MODE=$mode GATE_DRAWS=${GATE_DRAWS-v} GATE_APPROVED_READER=$prepared/readers/approved-production-differences \
  GATE_TESTED_MOCK_READER=$prepared/readers/node-records-mock-approved-differences.py \
  GATE_SWITCHES="$(sed -n 's/^switches=//p' "$prepared/header.txt")" \
  bash "$prepared/scripts/gate.sh" "$prepared/on/SafeDITool" "$prepared/off/SafeDITool" "$from" "$to" "$(nproc)" "$out" > "$out.txt" 2>&1 || status=$?
tail -n 40 "$out.txt"
if [[ ! -f $out/all.log ]]; then
  printf 'shard-failed %s seeds %s...%s gate.sh exited %s: %s\n' "$shard" "$from" "$to" "$status" "$(grep -m 2 -E 'ERROR|No graph' "$out.txt" | tr '\n' ' ')" > "$results/1-graphs.txt"
  exit 1
fi
sed 's/^/graph /' "$out/all.log" > "$results/1-graphs.txt"
printf 'shard %s seeds %s...%s graphs %s gate.sh exit %s\n' "$shard" "$from" "$to" "$(wc -l < "$out/all.log" | tr -d ' ')" "$status" > "$results/2-shard.txt"
# The first lines of each differing graph's diff, so that a difference is read from the run's page.
: > "$results/3-diffs.txt"
for graph in $(grep -E ' (DIFF|EXITDIFF|ERRDIFF) ' "$out/all.log" | cut -d' ' -f1 | head -n 20); do
  { diff "$out/keep/$graph/off.swift" "$out/keep/$graph/on.swift" 2>/dev/null; diff "$out/keep/$graph/off.err" "$out/keep/$graph/on.err" 2>/dev/null; } | head -n 12 | sed "s/^/diff $graph /" >> "$results/3-diffs.txt"
done
exit 0
