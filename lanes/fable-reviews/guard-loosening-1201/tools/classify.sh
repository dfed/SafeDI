#!/bin/bash
# classify.sh: for each kept seed, the forcer at each tool and whether its text equals 2.4.5's.
cd /home/user/repros
for d in fz/g*; do
  row="$(basename $d)"
  for t in 9b5f3db4c 88e3f2344; do
    tools/SafeDITool-$t generate $d/files.csv --module-name M --combined-output $d/out-$t.swift --tree-forcers-output $d/f-$t.txt >/dev/null 2>&1
    f=$(head -1 $d/f-$t.txt | cut -f2-); cmp -s $d/out-$t.swift $d/out-2.4.5.swift && e=same || e=DIFF
    row="$row|$f/$e"
  done
  echo "$row"
done
