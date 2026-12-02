#!/bin/bash
# sweep-shard.sh SHARD SHARDS PREPARED RESULTS [h] [l] [c]
# With `h`: gen3 seeds 0...499 (flag wech) and 500...999 (flag mwech), the holder draw, both orders: 2,000 graphs.
# With `l`: lane 3's lazily held public mock draw, seeds 0...39 with l, lwe and lh and 40...199 with l, one order: 280.
# RESULTS/dropped-kinds.txt counts every override kind probed and dropped (drawer2/dropped-kinds.py); the shard fails
# when a kind was dropped in every graph that drew it.
# For .github/workflows/sweep.yml: this shard's graphs of the counted-defaults override differential, the seeds that
# leave SHARD when divided by SHARDS, of gen3 0...249 (flag wec), gen3 250...499 (flag mwec) and gen2 0...499 (flag
# mv), each in both orders: 2,000 graphs over all shards. One line per graph in RESULTS/graphs.txt, and for each graph
# whose evaluation counts or kept order differ from 2.4.5's, counts.py's lines in RESULTS/counts.txt.
# NOT YET RUN ON A RUNNER (written 2026-12-02 from the lane's container scripts).
set -uo pipefail
shard=$1; shards=$2; prepared=$(cd "$3" && pwd); results=$(mkdir -p "$4" && cd "$4" && pwd)
here=$(cd "$(dirname "$0")" && pwd); driver=$(dirname "$here")
chmod +x "$prepared/on/SafeDITool" "$prepared/off/SafeDITool" "$prepared/plugin/SafeDIMacros-tool"
export ON_TOOL=$prepared/on/SafeDITool OFF_TOOL=$prepared/off/SafeDITool
export DRAWER_RUNTIME=$prepared/rt DRAWER_MACRO_PLUGIN="$prepared/plugin/SafeDIMacros-tool#SafeDIMacros"
export RUN_DIR="${SWEEP_RUN_DIR:-$HOME/.cache/SafeDITests/override-differential/run}" LAPS=2  # SWEEP_RUN_DIR: a second set beside the first
export TMPDIR="$HOME/.cache/SafeDITests/override-differential/tmp"
mkdir -p "$RUN_DIR" "$TMPDIR"
jobs=$(nproc 2>/dev/null || echo 4)
batch() { # batch SRC FIRST LAST FLAG
  if [ "$1" = gen3 ]; then export GEN_FLAG=$4; else export GEN2_FLAG=$4; fi
  for seed in $(seq "$2" "$3"); do
    if [ $((seed % shards)) -eq "$shard" ]; then echo "$1 $seed f"; echo "$1 $seed r"; fi
  done | xargs -P "$jobs" -L 1 bash "$here/run-graph.sh" >> "$results/graphs.txt" 2>&1
}
: > "$results/graphs.txt"; : > "$results/counts.txt"
set_words=" ${*:5} "
# `c`: the creation-order rerun: builders called before lazy values are read, each value's creation step printed, and
# only graphs that hold a lazily built value.
case "$set_words" in *" c "*) export DRAWER_BUILDERS_FIRST=1 DRAWER_CREATION_STEPS=1 LAZY_ONLY=1;; esac
case "$set_words" in *" h "*) holder=1;; *) holder=0;; esac
case "$set_words" in *" l "*) lazy_shelf=1;; *) lazy_shelf=0;; esac
if [ "$lazy_shelf" = 1 ]; then  # lane 3's set: seeds 0...39 with flags l, lwe and lh, 40...199 with l, one order
  for flag in l lwe lh; do export GEN_FLAG=$flag
    for seed in $(seq 0 39); do [ $((seed % shards)) -eq "$shard" ] && echo "gen3 $seed f"; done | xargs -P "$jobs" -L 1 bash "$here/run-graph.sh" >> "$results/graphs.txt" 2>&1
  done
  export GEN_FLAG=l
  for seed in $(seq 40 199); do [ $((seed % shards)) -eq "$shard" ] && echo "gen3 $seed f"; done | xargs -P "$jobs" -L 1 bash "$here/run-graph.sh" >> "$results/graphs.txt" 2>&1
elif [ "$holder" = 1 ]; then
  batch gen3 0 499 wech
  batch gen3 500 999 mwech
else
  batch gen3 0 249 wec
  batch gen3 250 499 mwec
  batch gen2 0 499 mv
fi
# The evaluations and kept order of every probed graph: a probe can differ in its count of evaluations, or in the
# order of the instances it keeps, with every printed value equal, so counts.py reads each graph, not only differing ones.
# Only a graph with something to report gets lines in counts.txt.
for graph_directory in "$RUN_DIR"/v/*; do
  [ -f "$graph_directory/b-on/out.txt" ] && [ -f "$graph_directory/b-off/out.txt" ] || continue
  graph=$(basename "$graph_directory")
  report=$(python3 "$driver/counts.py" "$graph_directory" 2>&1)
  if [ "$(printf '%s\n' "$report" | wc -l)" -gt 1 ] || ! printf '%s\n' "$report" | grep -q 'non-serial differing lines: 0$'; then
    printf '%s\n' "$report" | sed "s/^/counts $graph /" >> "$results/counts.txt"
  fi
done
# Every override kind the writer drew, probed and dropped: fails when a kind was dropped in every graph that drew it.
python3 "$driver/drawer2/dropped-kinds.py" "$RUN_DIR/v" > "$results/dropped-kinds.txt"; kinds_status=$?
echo "shard $shard of $shards: $(wc -l < "$results/graphs.txt") graph lines; $(tail -1 "$results/dropped-kinds.txt")"
exit $kinds_status
