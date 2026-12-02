#!/bin/bash
# two-module-generate.sh TOOL GRAPH DIRECTORY: runs a gen3.py graph's modules through TOOL's generate in order, as Bazel
# does (one run per module, --module-info-output, each module after the first reading the .safedi of every module before
# it: gen3.py's `t` graphs have three modules, the last importing both others; with two modules that is the one before),
# writing DIRECTORY/<Module>.out.swift and <Module>.err; the combined error text goes to DIRECTORY/all.err and the
# combined output to DIRECTORY/all.swift (each module's file headed `// generated: NAME`). With TWO_MODULE_FORCERS=1 each
# run also writes --tree-forcers-output, collected in DIRECTORY/f.txt. Exits with the first nonzero status of a module's
# run, or 0.
tool=$1; graph=$2; d=$3; mkdir -p "$d"; here=$(cd "$(dirname "$0")" && pwd)
: > "$d/all.err"; : > "$d/all.swift"; rm -f "$d/f.txt"; status=0; previous=""; previous_infos=""
while read -r name package; do
  rm -f "$d/$name.out.swift"
  printf '%s' "$d/$name.swift" > "$d/$name.csv"
  args=("$d/$name.csv" --combined-output "$d/$name.out.swift" --compiler-receives-input-paths-unchanged --module-info-output "$d/$name.safedi" --module-name "$name" --package-name "$package")
  if [ -n "$previous" ]; then printf '%s' "$previous_infos" > "$d/$name-deps.csv"; args+=(--dependent-module-info-file-path "$d/$name-deps.csv"); fi
  [ "${TWO_MODULE_FORCERS:-}" = 1 ] && args+=(--tree-forcers-output "$d/$name.f.txt") && rm -f "$d/$name.f.txt"
  "$tool" generate "${args[@]}" > /dev/null 2> "$d/$name.err"; e=$?
  { echo "// generated: $name exit $e"; cat "$d/$name.err"; } | sed "s|$d/||g" >> "$d/all.err"
  { echo "// generated: $name"; cat "$d/$name.out.swift" 2>/dev/null; } >> "$d/all.swift"
  [ -f "$d/$name.f.txt" ] && cat "$d/$name.f.txt" >> "$d/f.txt"
  [ $status = 0 ] && status=$e
  previous=$name; previous_infos="${previous_infos:+$previous_infos,}$d/$name.safedi"
done < <(python3 -I "$here/split-modules.py" "$graph" "$d")
exit $status
