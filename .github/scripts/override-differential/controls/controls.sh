#!/bin/bash
# controls.sh HEAD_TOOL OUT: the known-bad runs every value-harness result starts with. Each must read RED in verdict.py;
# a control that reads GREEN means the harness cannot see that kind, and the run's GREEN means nothing.
#   builder, stamp, nested: mutant-tool.sh over HEAD_TOOL on gen3 107 f wech (draws every kind they break)
#   flat builder: f76c3ed24 (FLAT_BAD_TOOL, lane 7's ignored apiSendableBuilder) on lane 7's shape (LANE7_GRAPH)
#   counts: HEAD_TOOL on base seed 4717, whose mocks evaluate 980 defaults where 2.4.5 evaluates 908 (the 1738 class)
#   creation: HEAD_TOOL on base seed 16 with creation steps (entry 78: S16_Root0 and S16_Root1 make T5 later)
# Needs the environment run-graph.sh needs (OFF_TOOL, DRAWER_RUNTIME, DRAWER_MACRO_PLUGIN, swift on PATH), and for the
# two base seeds BASE_SEED_RUNNER, a script taking NAME OUT that runs one dumped base seed (the value lane's container).
head=$1; out=$2; here=$(cd "$(dirname "$0")" && pwd); driver=$(dirname "$here"); G=$driver/sweep/run-graph.sh
rm -rf -- "${out:?}"; mkdir -p "$out"; failures=0
verdict() { # NAME DIR WANT VERDICT_ARGUMENTS...: RED, both sides compiled, and WANT is a kind among the differing probes
  # (or a phrase of the verdict's reasons, for counts and creation order), so a control is red for its own reason
  name=$1; dir=$2; want=$3; shift 3
  line=$(python3 "$driver/verdict.py" "$@" "$dir" | tail -1)
  reasons=$(python3 - "$dir" <<'PY'
import os, re, sys
kinds = []
for graph in sorted(os.listdir(sys.argv[1])):
    path = os.path.join(sys.argv[1], graph)
    if not os.path.isfile(os.path.join(path, "differ.txt")): continue
    by_title = {}
    for line in open(os.path.join(path, "probes.txt")):
        m = re.match(r'_ = __probe\("([^"]+)"', line)
        if m and " // kind: " in line: by_title[m.group(1)] = line.rsplit(" // kind: ", 1)[1].strip()
    kinds += [by_title.get(line.split(":")[0], "") for line in open(os.path.join(path, "differ.txt"))]
print("|".join(sorted(set(kinds))))
PY
)
  compiled=$(grep -l "^FAILED" "$dir"/*/b-*/out.txt 2>/dev/null | head -1)
  case "$line" in
    "VERDICT: RED"*)
      if [ -n "$compiled" ] || { ! printf '%s' "$reasons" | grep -qF "$want" && ! printf '%s' "$line" | grep -qF "$want"; }; then
        echo "control $name: RED for another reason (${line#VERDICT: }; differing kinds: ${reasons:-none}${compiled:+; a side failed to compile}): not a control of $want"; failures=$((failures+1))
      else echo "control $name: RED as required ($want): ${line#VERDICT: }"; fi;;
    *) echo "control $name: NOT RED ($line): the harness cannot see $want"; failures=$((failures+1));;
  esac
}
for mutant in builder stamp nested; do
  MUTANT=$mutant REAL_TOOL=$head ON_TOOL=$here/mutant-tool.sh RUN_DIR=$out/$mutant GEN_FLAG=wech bash "$G" gen3 107 f > "$out/$mutant.txt" 2>&1
  case $mutant in builder) want="override safeDIBuilder";; stamp) want="override defaultStamp";; nested) want="override closure returning overrides";; esac
  verdict "$mutant (mutant)" "$out/$mutant/v" "$want"
done
mkdir -p "$out/flat/k"; K=$out/flat/k/lane7; mkdir -p "$K"; cp "${LANE7_GRAPH:?}" "$K/g.swift"; python3 "$driver/stamp.py" "$K/g.swift" 2>/dev/null
bash "$driver/switch-attack/two-module-generate.sh" "${FLAT_BAD_TOOL:?}" "$K/g.swift" "$K/on" > /dev/null 2>&1
bash "$driver/switch-attack/two-module-generate.sh" "$OFF_TOOL" "$K/g.swift" "$K/off" > /dev/null 2>&1
PROBE_LAPS=2 bash "$driver/drawer2/drawer-every-field.sh" "$K" "$out/flat/v/lane7" > "$out/flat.txt" 2>&1
verdict "flat builder (f76c3ed24)" "$out/flat/v" "flat closure parameter"
ON_TOOL=$head bash "${BASE_SEED_RUNNER:?}" base-4717 "$out/counts" > "$out/counts.txt" 2>&1
verdict "counts (base 4717)" "$out/counts/v" "other default evaluations"
ON_TOOL=$head DRAWER_BUILDERS_FIRST=1 DRAWER_CREATION_STEPS=1 bash "$BASE_SEED_RUNNER" base-16 "$out/creation" > "$out/creation.txt" 2>&1
verdict "creation (base 16)" "$out/creation/v" "made in another order" --stamps serial,creation
[ $failures = 0 ] && echo "CONTROLS: every control RED" || echo "CONTROLS: $failures control(s) not RED"
exit $failures
