#!/bin/bash
# run-any.sh SRC SEED ORDER(f|r): SRC gen3 (GEN_FLAG) or gen2 (GEN2_FLAG); generates with ON_TOOL and OFF_TOOL,
# compiles both, runs every-field override probes (one field at a time, then every field at once) at LAPS laps.
X=/home/user/wt-drawer/.github/scripts/switch-attack
src=$1; s=$2; o=$3; R=${RUN_DIR:?}; K=$R/k/$src-$s$o; mkdir -p $K
rf=""; [ $o = r ] && rf=r
if [ $src = gen3 ]; then python3 $X/gen3.py $s $rf${GEN_FLAG:-} > $K/g.swift; drawn=$(python3 $X/gen3.py $s ${GEN_FLAG:-}d)
else { echo "// module: M package: shop"; python3 $X/gen2.py $s $rf${GEN2_FLAG:-mv}; } > $K/g.swift; drawn=""; fi
python3 /tmp/claude-0/-home-user/45c1132a-08a5-5144-89d6-8b793b029698/scratchpad/stamp/stamp.py $K/g.swift 2>/dev/null
$X/two-module-generate.sh ${ON_TOOL:?} $K/g.swift $K/on > /dev/null 2>&1; en=$?
$X/two-module-generate.sh ${OFF_TOOL:?} $K/g.swift $K/off > /dev/null 2>&1; eo=$?
if [ $en != 0 ] || [ $eo != 0 ]; then
  if [ $en != $eo ]; then echo "$src-$s$o GENERATE DIFFERS on=$en off=$eo"; else echo "$src-$s$o rejected by both"; fi; exit; fi
[ $src = gen2 ] && export DRAWER_SWIFT_VERSION=5
r=$(PROBE_LAPS=${LAPS:-2} bash /tmp/claude-0/-home-user/45c1132a-08a5-5144-89d6-8b793b029698/scratchpad/stamp/drawer2/drawer-every-field.sh $K $R/v/$src-$s$o 2>&1 | tail -3 | tr '\n' ' ')
echo "$src-$s$o :: $r"
