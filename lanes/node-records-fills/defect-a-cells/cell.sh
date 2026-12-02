#!/bin/bash
# cell.sh DIR TOOL: generate DIR/g.swift's modules in order (each reading every earlier .safedi) with TOOL into DIR/on, then compile them
D=$1; T=$2; S=/mnt/project-files/lanes/value-harness/second-drawer; rm -rf $D/on; mkdir -p $D/on; deps=""
while read -r name pkg; do
  printf '%s' "$D/on/$name.swift" > $D/on/$name.csv
  args=("$D/on/$name.csv" --combined-output "$D/on/$name.out.swift" --compiler-receives-input-paths-unchanged --module-info-output "$D/on/$name.safedi" --module-name "$name" --package-name "$pkg")
  if [ -n "$deps" ]; then printf '%s' "$deps" > $D/on/$name-deps.csv; args+=(--dependent-module-info-file-path "$D/on/$name-deps.csv"); fi
  $T generate "${args[@]}" 2> $D/on/$name.err || { echo "generate $name failed: $(head -c 300 $D/on/$name.err)"; exit 1; }
  deps="${deps:+$deps,}$D/on/$name.safedi"
done < <(python3 -I $S/split-modules.py $D/g.swift $D/on)
bash ~/defa-compile.sh $D on
