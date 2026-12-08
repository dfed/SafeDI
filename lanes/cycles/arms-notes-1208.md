# GeneratedCode arms: cycles' notes so far (12-08 09:55Z, handed on)

Arms (line numbers at ece1c6197): TypeKeyBody+NodeShapes `bodyShape` 177/184/187-191, RootFunction.outermostNames (RootFunctionHoisting) 329/331.
Probe patch (ZZArms.hit counters at each arm; never commit): /mnt/project-files/lanes/cycles/arms/arms-probe.patch.

## What reaches bodyShape
- `bodyShape` runs over a BuiltPlaceRecord's children only when two records fall in the same ShapeBucket. Most graphs never reach the inner switch, which is why the corpus doesn't cover it.
- Writers of the pieces it reads:
  - `NodeRecords.aliasPlace` writes `.sendableFunction` around filled-call statements that hold `.rootFunction`.
  - FilledCallPlace (~line 180) writes `.rootFunction` for `rootFunctionFillKeys`.
- So the `.rootFunction` and `.sendableFunction` arms ARE writable. The graph to try: a filled seam call (public mock call fill) in a type built under two parents, one of them through a Sendable builder (the `.sendableFunction` case), so that two records share a bucket. Not written yet.

## Arms that look impossible by type
- The outer `.built` inside the inner `switch plan.record`: a built place's record is never `.built` there (the outer case already took it). Narrow the switch: make the inner switch read a smaller enum, or the closer/alias field directly.
- `.none` (PlacePlan.record == nil): only a text place sets no record. The dead writer is `ScopeGenerator.fillPlace` (no caller reaches it on the line, check with grep). Remove it, make `PlacePlan.record` non-optional, and the `.none` arm goes away by type.
- `.omittingRootFunctions`: not settled. Read its writer, then either merge it with the arm that has the same body or narrow it.

## RootFunction.outermostNames 329/331
- `.place(plan) where plan.code.holdsRootFunction` and the plain `.place` arm. Same question: does any writer put a `.place` into the outer work list at that level? Not read yet. If none can, the work list's element type should exclude `.place`.

Rule from the lead/coordinator: answer from the writer, not the corpus; no trap, no exemption.
