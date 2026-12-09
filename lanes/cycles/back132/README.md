# Back draw 132 (growth nightly, line 01a35995d): production root notLaidOut

Cause: the root is laid out from the per-type cycle plan. One Leaf function serves two `Instantiator<Leaf>` calls; Leaf reads `holder` only if available. Hub's call passes nil (Holder is built after the builder); Looper's passes Looper's own `holder` parameter, which Looper only hands through and never reads. The plan's typing loop (TypeKeyBody+Outcomes, final `guard parameterTypes[owner][label] != nil else { return false }`, ~417 on 62045671f) never types Looper's `holder`, so Leaf's parameter stays [nil] (incomplete), the guard fails and TypeKeyBody.statements(ofRootBody:variants:) returns nil.

Smallest graph (smallest/, 7 types): root Top builds Left and Right; each builds Hub and Instantiator<Top>; Hub builds Instantiator<Leaf>, then Holder (receives that builder), then Instantiator<Looper>; Looper builds Instantiator<Leaf> and Instantiator<Looper>; Leaf receives `holder: Holder?` only if available. One of Left/Right alone lays out.

2.4.5 and 2.4.6 generate it identically (out-2.4.5.swift) and it type-checks with Swift 6.2.3. Repro: bash gen.sh TOOL DIR (DIR/App/Sources).
