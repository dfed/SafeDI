#!/bin/bash
# values.sh DIR [DEPTH]: compiles DIR's stamped types with each tool's generated text, runs both, diffs the dumps.
set -u
export PATH=/home/user/toolchain/swift-6.2-RELEASE-ubuntu24.04/usr/bin:$PATH
bin=/home/user/SafeDI/.claude/worktrees/guard-review/.build/debug
B=/root/.cache/SafeDIReleaseTools/2.4.5/SafeDITool.artifactbundle/SafeDITool-linux-x86_64/bin/SafeDITool
H=$bin/SafeDITool
d=$1; depth=${2:-9}
python3 /home/user/repros/tools/probe.py $d $depth
printf '%s' "$PWD/$d/Probe.swift" > $d/probe.csv
for t in base head; do
  tool=$B; [[ $t == head ]] && tool=$H
  $tool generate $d/probe.csv --module-name M --combined-output $d/gen-$t.swift >/dev/null 2>$d/gen-$t.log || { echo "$d: generate $t failed"; exit 1; }
  swiftc -o $d/run-$t -module-name M -I $bin/Modules -load-plugin-executable "$bin/SafeDIMacros-tool#SafeDIMacros" -swift-version 6 $d/Probe.swift $d/gen-$t.swift $d/main.swift $bin/SafeDI.build/*.o 2>$d/compile-$t.log || { echo "$d: compile $t failed"; grep error: $d/compile-$t.log | head -5; exit 1; }
  $d/run-$t > $d/dump-$t.txt
done
if cmp -s $d/dump-base.txt $d/dump-head.txt; then echo "$d: VALUES EQUAL ($(wc -l < $d/dump-head.txt) lines, text diff $(diff $d/gen-base.swift $d/gen-head.swift | grep -c '^[<>]'))"; else echo "$d: VALUES DIFFER"; diff $d/dump-base.txt $d/dump-head.txt | head -20; fi
