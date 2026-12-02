#!/bin/bash
# run-graph.sh SRC SEED ORDER(f|r)   (run-any-stamp2.sh with every path relative to this folder's parent)
# SRC gen3 (GEN_FLAG) or gen2 (GEN2_FLAG). Draws the graph, stamps every init with a counted default, generates with
# ON_TOOL and OFF_TOOL, compiles both and probes every override. Prints one line for the graph.
here=$(cd "$(dirname "$0")" && pwd); driver=$(dirname "$here"); X=$driver/switch-attack
src=$1; s=$2; o=$3; R=${RUN_DIR:?}; K=$R/k/$src-$s$o; mkdir -p "$K"
rf=""; [ "$o" = r ] && rf=r
if [ "$src" = gen3 ]; then python3 "$X/gen3.py" "$s" "$rf${GEN_FLAG:-}" > "$K/g.swift"
else { echo "// module: M package: shop"; python3 "$X/gen2.py" "$s" "$rf${GEN2_FLAG:-mv}"; } > "$K/g.swift"; fi
# The creation-order rerun reads only graphs that hold a lazily built value.
if [ "${LAZY_ONLY:-}" = 1 ] && ! grep -q LazilyInstantiated "$K/g.swift"; then echo "$src-$s$o no lazy value"; exit 0; fi
python3 "$driver/stamp.py" "$K/g.swift" 2>/dev/null
bash "$X/two-module-generate.sh" "${ON_TOOL:?}" "$K/g.swift" "$K/on" > /dev/null 2>&1; en=$?
bash "$X/two-module-generate.sh" "${OFF_TOOL:?}" "$K/g.swift" "$K/off" > /dev/null 2>&1; eo=$?
if [ $en != 0 ] || [ $eo != 0 ]; then
  if [ $en != $eo ]; then echo "$src-$s$o GENERATE DIFFERS on=$en off=$eo"; else echo "$src-$s$o rejected by both"; fi; exit 0; fi
[ "$src" = gen2 ] && export DRAWER_SWIFT_VERSION=5
r=$(PROBE_LAPS=${LAPS:-2} bash "$driver/drawer2/drawer-every-field.sh" "$K" "$R/v/$src-$s$o" 2>&1 | tail -3 | tr '\n' ' ')
echo "$src-$s$o :: $r"
