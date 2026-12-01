#!/bin/bash
# Census round 5 shards (place tree lane, 2026-12-01). Run from the root of a checkout of claude/izksgk-tree-deletion
# at 2bb3770551b816c69f6d74288a5b259eee1800c6 (the 2.4.7 line 0b0f50871 merged), after `swift build --build-tests --traits sourceBuild`.
#   bash shards.sh SHARD OUT_DIR        SHARD is 1..4; OUT_DIR collects one census report per batch.
# Uncompiled count (--skip-compile), mocks and filled calls on, as round 4 counted (round 4 compiled; compare row sets, not pass/fail).
#   Shard 1: SafeDIToolTests            Shard 2: SafeDIToolMockTests
#   Shard 3: SafeDIToolDependencyTreeTests   Shard 4: SafeDIToolSeamTests
# Within a shard the suites run in batches (one swift test per batch); PublicMockDeepHoleTests and TypeFactsParameterTests run alone.
set -uo pipefail
shard=$1; out=$2; mkdir -p "$out"
targets=(SafeDIToolTests SafeDIToolMockTests SafeDIToolDependencyTreeTests SafeDIToolSeamTests)
t=${targets[$((shard-1))]}
case $t in SafeDIToolTests) n=12 ;; SafeDIToolMockTests) n=8 ;; SafeDIToolDependencyTreeTests) n=6 ;; *) n=4 ;; esac
CENSUS=${CENSUS:-$(dirname "$0")/census.sh}
grep -ho '\(struct\|final class\) SafeDI[A-Za-z]*Tests' Tests/$t/*.swift | awk '{print $NF}' | sort -u > "$out/$t.suites"
split -l $n -d "$out/$t.suites" "$out/$t.batch."
run() { bash "$CENSUS" --skip-compile --mocks --filled-calls "$out/$1.tsv" "$2" > "$out/$1.log" 2>&1; echo "$1 exit $?" >> "$out/done.log"; }
for b in "$out"/$t.batch.??; do
  if grep -qx -e SafeDIToolPublicMockDeepHoleTests -e SafeDIToolTypeFactsParameterTests "$b"; then
    for s in $(cat "$b"); do run "$(basename "$b").$s" "^$t\.$s/"; done
  else
    run "$(basename "$b")" "^$t\.($(paste -sd'|' "$b"))/"
  fi
done
echo "shard $shard ($t) done" >> "$out/done.log"
