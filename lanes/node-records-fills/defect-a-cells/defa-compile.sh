#!/bin/bash
# defa-compile.sh KEEP SIDE: compiles KEEP/g.swift's modules with KEEP/SIDE/<m>.out.swift, prints per-module result
K=$1; side=$2; RT=$HOME/defa-rt; PLUGIN=/tmp/claude-0/-home-user/d4b46098-f8ba-593c-b836-8dabd543da09/scratchpad/wt/defa/.build/debug/SafeDIMacros-tool#SafeDIMacros
S=/mnt/project-files/lanes/value-harness/second-drawer; B=$K/b-$side; rm -rf $B; mkdir -p $B/src
python3 -I $S/split-modules.py $K/g.swift $B/src > $B/order.txt
status=0
while read -r m pkg; do
  mkdir -p $B/src/$m; { echo "import SafeDI"; cat $B/src/$m.swift; } > $B/src/$m/${m}Source.swift; { echo "import SafeDI"; cat $K/$side/$m.out.swift; } > $B/src/$m/$m.swift
  if swiftc -parse-as-library -emit-library -static -emit-module -module-name $m -package-name $pkg -enable-testing -Onone -D DEBUG -swift-version 6 -I $B -I $RT -L $RT -load-plugin-executable "$PLUGIN" $B/src/$m/*.swift -o $B/lib$m.a -emit-module-path $B/$m.swiftmodule > $B/$m.log 2>&1; then echo "$side $m ok"; else echo "$side $m FAILED: $(grep -m2 error: $B/$m.log | cut -c1-300)"; status=1; break; fi
done < $B/order.txt
exit $status
