#!/bin/bash
# rewrite-kept-pairs.sh REPORTS_DIRECTORY OUTPUT_DIRECTORY
# The mock gate's verdict on the graphs its shards kept as differing. REPORTS_DIRECTORY holds the shards' report
# artifacts (`targeted-report-*/`, each with `all.log` and `keep/<seed><order>/{on,off}.swift`). Every kept DIFF
# graph's two outputs are handed to the commit under test's reader (GATE_TESTED_MOCK_READER) as one pair, the layout-on output as the records' text and
# the layout-off output as the walk's, so a graph the shards' line-by-line normalizer left differing is judged again
# by the rewrite of the approved mock differences. Prints the entries the rewrite used and every pair it leaves, copies
# each left pair into OUTPUT_DIRECTORY as <seed><order>.records.swift and <seed><order>.walk.swift beside the script's
# line for it (left.txt), and exits 1 when a pair is left or a shard reported an EXITDIFF or ERRDIFF: only what the
# rewrite leaves fails the gate.
set -u
reports=$1 out=$2
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
cat "$reports"/*/all.log > "$out/all.log"
pairs=$out/pairs.tsv; : > "$pairs"
for seed in $(grep ' DIFF ' "$out/all.log" | awk '{ print $1 }' | sort -n); do
  kept=$(ls -d "$reports"/*/keep/"$seed" 2>/dev/null | head -1)
  if [ -z "$kept" ] || [ ! -f "$kept/on.swift" ] || [ ! -f "$kept/off.swift" ]; then
    echo "rewrite-kept-pairs.sh: no kept outputs for $seed" >&2; echo "$seed: no kept outputs" >> "$out/missing.txt"; continue
  fi
  # Equal outputs need no rewrite, which assumes the records' form and can change a walk's text that holds it.
  cmp -s "$kept/on.swift" "$kept/off.swift" || printf '%s\t%s\n' "$kept/on.swift" "$kept/off.swift" >> "$pairs"
done
kept=$(wc -l < "$pairs" | tr -d ' ')
python3 -I "${GATE_TESTED_MOCK_READER:?names the Scripts/node-records-mock-approved-differences.py of the commit under test}" --pairs "$pairs" > "$out/rewrite.txt" 2>&1
rewrite=$?
grep -E '^(entry |held for|[0-9]+ of [0-9]+ pairs)' "$out/rewrite.txt"
: > "$out/left.txt"
# A pair's failure is a line naming its records file, followed by indented lines quoting both texts.
grep -vE '^(entry |held for|[0-9]+ of [0-9]+ pairs)' "$out/rewrite.txt" | while IFS= read -r line; do
  case $line in
    " "*) echo "$line" >> "$out/left.txt"; continue ;;
    */keep/*/on.swift:*) ;;
    *) echo "$line" >> "$out/left.txt"; continue ;;
  esac
  path=${line%%: *}; seed=$(basename "$(dirname "$path")")
  cp "$path" "$out/$seed.records.swift"; cp "$(dirname "$path")/off.swift" "$out/$seed.walk.swift"
  echo "$seed: ${line#*: }" >> "$out/left.txt"
done
equal=$(sed -nE 's/^([0-9]+) of [0-9]+ pairs equal after rewrite$/\1/p' "$out/rewrite.txt")
left=$(( kept - ${equal:-0} ))
other=$(grep -cE ' (EXITDIFF|ERRDIFF) ' "$out/all.log")
missing=$(grep -c . "$out/missing.txt" 2>/dev/null || echo 0)
echo "kept DIFF graphs judged by the rewrite: $kept; left by it: $left; EXITDIFF or ERRDIFF: $other; kept outputs missing: $missing"
if [ "$left" -gt 0 ]; then
  echo "left by the rewrite, one line per pair:"; grep -E '^[0-9]+[fr]: ' "$out/left.txt" | cut -c1-300
  echo "left by the rewrite, with both texts (first 100 lines):"; head -100 "$out/left.txt" | cut -c1-300
fi
if [ "$left" -gt 0 ] || [ "$other" -gt 0 ] || [ "$missing" -gt 0 ] || { [ "$rewrite" != 0 ] && [ "$rewrite" != 1 ]; }; then exit 1; fi
exit 0
