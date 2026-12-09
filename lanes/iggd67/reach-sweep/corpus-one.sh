#!/bin/bash
# reach-one.sh CORPUS/NAME.json: generates one corpus graph (unstamped) with the instrumented tool; prints rel<TAB>reach|none|failed
rel=$1; K=/root/reach-work/fck/$(echo "$rel" | tr / _); KIT=/root/.cache/value-kit-vh; CORPORA=/root/.cache/value-corporb
mkdir -p "$K"
python3 -I - "$CORPORA/$rel" "$K/g.swift" > "$K/prep.log" 2>&1 <<'PY' || { printf '%s\tprepare failed\n' "$rel"; rm -rf "$K"; exit 0; }
import json, sys
text = []
for module in json.load(open(sys.argv[1]))["modules"]:
    text.append(f"// module: {module['name']} package: {module['packageName'] or 'shop'}")
    for name, body in sorted(module["files"].items()):
        text.append("\n".join(line for line in body.split("\n") if not line.startswith("// module:")))
open(sys.argv[2], "w").write("\n".join(text) + "\n")
PY
python3 -c "import json,sys; [print(m['name'], ','.join(m['dependencies'])) for m in json.load(open(sys.argv[1]))['modules']]" "$CORPORA/$rel" > "$K/deps.txt"
GEN_DEPS=$K/deps.txt bash "$KIT/lpb/gen-g-deps.sh" /root/reach-fc-tool/SafeDITool "$K/g.swift" "$K/out" > /dev/null 2>&1; code=$?
if grep -q -s PROBEFC8 "$K/out"/*.err; then printf '%s\treach\t%s\t%s\n' "$rel" "$code" "$(grep -h PROBEFC8 "$K/out"/*.err | sort -u | paste -sd' ')"
else printf '%s\tnone\t%s\n' "$rel" "$code"; fi
rm -rf -- "${K:?}"
