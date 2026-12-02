#!/bin/bash
# drawer-every-field.sh KEEP_DIR OUT: a gate2.sh kept graph (g.swift, off/, on/) compiled with each side's generated
# code, then drawer-override-probes.py's probes (an override at every field of every mock root) run on both: what
# each probe builds, walked with drawer-probe-helpers.swift (identities, laps through builders, marks). Probe lines the
# off side cannot compile are dropped (listed in OUT/dropped.txt); the same main runs on both sides. The last line
# names the probes whose walks differ (OUT/differ.txt) and those whose override the off side did not honor
# (OUT/unhonored-off.txt). DRAWER_RUNTIME is a directory with SafeDI's built module and libSafeDI.a;
# DRAWER_MACRO_PLUGIN is `PATH#SafeDIMacros` of a built SafeDIMacros-tool.
K=$1; O=$2; X=$(cd "$(dirname "$0")" && pwd)
RT=${DRAWER_RUNTIME:?a directory with SafeDI.swiftmodule and libSafeDI.a}; PLUGIN=${DRAWER_MACRO_PLUGIN:?PATH#SafeDIMacros}
rm -rf "${O:?}"; mkdir -p "$O/src"
python3 -I $X/split-modules.py $K/g.swift $O/src > $O/order.txt
python3 -I $X/drawer-override-probes.py $K/g.swift $(while read m p; do echo $K/off/$m.out.swift; done < $O/order.txt) > $O/probes.raw
cp $O/probes.raw $O/probes.txt  # drawer-override-probes.py spells each @autoclosure itself
for side in off on; do
  B=$O/b-$side; mkdir -p $B; libs=()
  while read -r m pkg; do
    mkdir -p $B/src/$m; { echo "import SafeDI"; cat $O/src/$m.swift; } > $B/src/$m/${m}Source.swift; { echo "import SafeDI"; cat $K/$side/$m.out.swift; } > $B/src/$m/$m.swift
    swiftc -parse-as-library -emit-library -static -emit-module -module-name $m -package-name $pkg -enable-testing -Onone -D DEBUG -swift-version ${DRAWER_SWIFT_VERSION:-6} \
      -I $B -I $RT -L $RT -load-plugin-executable "$PLUGIN" $B/src/$m/*.swift -o $B/lib$m.a -emit-module-path $B/$m.swiftmodule > $B/$m.log 2>&1 \
      || { echo "$side module $m failed: $(grep -m2 error: $B/$m.log | cut -c1-300)"; echo FAILED > $B/out.txt; continue 2; }
    libs=(-l$m "${libs[@]}")
  done < $O/order.txt
  echo "${libs[*]}" > $B/libs
done
compile() { # compile SIDE
  B=$O/b-$1; swiftc -swift-version ${DRAWER_SWIFT_VERSION:-6} -package-name shop -D DEBUG -I $B -I $RT -L $B -L $RT $O/main.swift $(cat $B/libs) -lSafeDI -load-plugin-executable "$PLUGIN" -o $B/app > $B/main.log 2>&1
}
make_main() { { echo "import SafeDI"; while read m p; do echo "@testable import $m"; done < $O/order.txt; cat $X/drawer-probe-helpers.swift; cat $O/probes.txt; } > $O/main.swift; }
: > $O/dropped.txt
[ -f $O/b-off/libs ] || { echo "off modules failed"; exit 1; }
for try in 1 2 3 4; do
  make_main; compile off && break
  bad=$(grep -oE '^[^:]*main.swift:[0-9]+' $O/b-off/main.log | sed 's/.*://' | sort -un)
  [ -n "$bad" ] || { echo "off main failed without a line: $(grep -m2 error: $O/b-off/main.log)"; exit 1; }
  head=$(( $(grep -n '^// probes' $O/main.swift | cut -d: -f1) ))
  pl=$(( $(wc -l < $O/main.swift) - $(wc -l < $O/probes.txt) ))
  for n in $bad; do i=$(( n - pl )); [ $i -ge 1 ] && sed -n "${i}p" $O/probes.txt >> $O/dropped.txt; done
  for n in $(echo "$bad" | sort -rn); do i=$(( n - pl )); [ $i -ge 1 ] && sed -i "${i}d" $O/probes.txt; done
done
(cd $O/b-off && ./app > out.txt 2>&1)
if [ -f $O/b-on/libs ]; then
  if compile on; then (cd $O/b-on && ./app > out.txt 2>&1); else echo "ON MAIN FAILED: $(grep -m3 error: $O/b-on/main.log | cut -c1-300)"; fi
fi
probes=$(grep -c '__probe(' $O/probes.txt); dropped=$(wc -l < $O/dropped.txt)
if [ -f $O/b-on/out.txt ] && [ -f $O/b-off/out.txt ]; then
  python3 -I - $O <<'PY'
import re, sys
o = sys.argv[1]
def blocks(path):
    return [b for b in open(path).read().split("\n\n") if b.strip()]
a, b = blocks(o + "/b-off/out.txt"), blocks(o + "/b-on/out.txt")
differ = [x.split("\n", 1)[0] for i, x in enumerate(a) if i >= len(b) or b[i] != x]
unhonored = []
for x in a:
    m = re.match(r"\w+\.mock\((.+?)\):", x)
    if m and m.group(1) != "every field" and not any(("[" + m.group(1) + s) in x for s in ("]", "/", "#")): unhonored.append(x.split("\n", 1)[0])
open(o + "/differ.txt", "w").write("".join(d + "\n" for d in differ))
open(o + "/unhonored-off.txt", "w").write("".join(d + "\n" for d in unhonored))
PY
  echo "probes $probes, dropped $dropped, differing $(wc -l < $O/differ.txt), unhonored off $(wc -l < $O/unhonored-off.txt): $(head -c 600 $O/differ.txt | tr '\n' '|')"
fi
