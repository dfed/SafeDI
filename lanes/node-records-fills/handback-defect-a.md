# Hand-back: Defect A (a public mock call's function returned the called type)

- sha: 80a3d0facb3518b8f5e3568bc218a6b1fcd6be55 on claude/project-thread-1vvbhl-defect-a (fix 1 aca84c4b569119045756ac89a5166e23435c52f9, merged with the candidate in 6acf522bb3cfe55730cefc61d9055a27ece7e570, fix 2 80a3d0fac); supersedes 6acf522bb
- base: candidate 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca (board/byte-reader-candidate.txt)
- change, mocks only (production text unchanged; both arms key off `returnsPropertyType`, which only mocks set):
  1. NodeRecords+PublicMockCall.swift: a call of another module's public mock that tries a value of the place's type first (the override closure, or the value `mock()` takes for a call it promotes) returns the property's type from its function (`mockErasedDecoration`), as the walk's builder function does. Emission approved this part.
  2. TypeKeyBody+Spelling.swift `spelledInPlace`: a call spelled in place with its fills (the gen3 mwt seeds 9 and 27 shape) returned `record.concreteType` whatever the record said; it now returns the property's type where the record does, erasing an erased place's value itself, and its binding (constant, instantiator, lazy) then erases nothing.
- tests: SafeDIToolNodeRecordsPublicMockCallTests `mock_returnsPlacesTypeFromCallsFunction_…` and `mock_returnsPlacesTypeFromCallSpelledInPlace_…`. Each fails with its fix reverted (`-> KitGadget`; the whole-text oracle reports the line) and passes with it, and neither has whole-text differences.
- suites: handback-suites.py ran SafeDIToolNodeRecordsPublicMockCallTests and SourceRuleTests: 182 tests passed. CI line: claude/project-thread-1vvbhl-defect-a at 80a3d0facb3518b8f5e3568bc218a6b1fcd6be55 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back
- three-module draw: the 11 gen3 mwt graphs that failed at the cut (seeds 4 8 9 11 12 16 23 25 27 28 38, gen3.py + lanes/iggd67/gen3-three-module.patch) all compile at 80a3d0fac (Swift 6.2). At 6acf522bb, 9 and 27 still failed. The roll for this fix is seed 8 mwt: red on 35c9ecb2a, green here.
- cells (Swift 6.2, every module compiled): A 8mwt three modules by protocol (no override builds KitGadget, an override builds its value); B by type; C two modules; D reversed declaration order; E one module; I called mock takes overrides. Cousins: F promoted child of a public mock root, G Instantiator, L LazilyInstantiated: none fail. Inputs and outputs are in defect-a-cells/, with cell.sh and defa-compile.sh.
- not run: Swift 6.4 (not installed in this container).
- reds: none. Waits on: nothing.

```
=== CLAIM slice-mocks 2026-12-02T02:03Z ===
head: 80a3d0facb3518b8f5e3568bc218a6b1fcd6be55
build: tool sha256 35035810295a2e38 built from 80a3d0facb3518b8f5e3568bc218a6b1fcd6be55 with uncommitted changes 6a2417d973a73954, recorded 2026-12-02T01:58Z
base: this checkout's HEAD 80a3d0facb3518b8f5e3568bc218a6b1fcd6be55 without lay-out-mocks.sh's edits
switches: the gate's mock switches, draws v
seeds: 0...1499
expected: 3000
judged: 3000
same: 275
approved: 2681 1+2=2681 11=810 24=553 30=432 39homes=135 41=134 21twovariants=96 21perfunction=96 21=96 1+2nested=22 11perscope=10
diff: 0 (not in --known: 0)
err: 0
refused: 44 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 2956 of 3000
fault: 0
reader: the cut candidate 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca)
verdict: CLEAN
note: accepted with every root on records: 147 of 275; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /root/m80fx/SafeDITool-on-defa2 (release build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM 3088cbd8aec4c66c ===
```
