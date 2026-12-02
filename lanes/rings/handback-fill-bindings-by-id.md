# Rings hand-back: a public mock call's fill bindings are looked up by property ID (2.4.7)

head: d82f8c9b17c411e8fb66017d6091aec8358cf744
branch: claude/rings-fill-bindings-by-id (pushed). The change is 3830230df679ef6c023242f00de7cda0c97fcf79, on ffe9385d76d18600891c917ddfaae83285bda28a, merged with the 2.4.7 line head 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c (clean merge).
for: the lead's 2.4.7 item (via the coordinator, 10:24Z): fill bindings carry an integer property ID; measure M80's contention at 4 and 10 cores.
what:
- `ScopeRecord.publicMockCallFillStructBindingIDs` holds each public mock call's fill struct bindings (bound, hidden from caller) as the generator's `PropertyID`s. They are interned when the scope is frozen, in `Property.<` order, so a new ID never depends on set order.
- `TypeFactsGraph+FieldsReceives` maps those IDs to world IDs through the class lookup, and falls back to the by-value lookup only for a seam's call. It no longer hashes every `Property` once per world. `TypeFactsRecordFacts` drops the by-value set it built per world.
- Split with facts core (agreed 11:02Z): rings owns the fill-binding lookups. Facts core owns `propertyFacts`, `publishedPropertyFacts`, the module tables' by-value interning, and the `existingID` copies (their 774c1d099, offered as 4abac99db).
- Generated code: unchanged. This is a lookup change with no effect on output: M80 App, Feat and Base generate the same text before and after, and the mocks slice moves nothing.

## Measurements (M80, container, 4 cores, four mock switches on, same inputs)
- callgrind, App instructions: ffe9385d7 6.517 G; this change alone 6.238 G (-4.3%); facts core's 774c1d099 alone 4.941 G; both 4.666 G (-5.6% on top of facts core).
- User CPU, median of 15 runs, three interleaved rounds at 4 cores: facts core alone 0.723 / 0.730 / 0.784 s; both 0.536 / 0.612 / 0.573 s. Wall: 0.315 / 0.329 / 0.331 s against 0.266 / 0.298 / 0.286 s.
- 1 core: facts core alone user 0.499 s, wall 0.540 s; both user 0.472 s, wall 0.501 s.
- Contention (user CPU from 1 core to 4): facts core alone +45%, both about +21%.
- 10 cores (the Mac, 14:16Z; contention = cycles at ten cores over one thread, LIBDISPATCH_COOPERATIVE_POOL_STRICT=1; medians of 15): ffe9385d7 3.9x (user 1.80 s, wall 0.26 s); facts core 774c1d099 alone 1.57x (0.44 s, 0.12 s); both 1.28x (0.32 s, 0.11 s), instructions 4269M against 4581M. Footprint unchanged.

## Tests
- The counted test is `SafeDIToolPerRootScalingTests`: `hashingWorldValues` falls 234 -> 144 (mock roots calling a public mock) and 243 -> 153 (sharing a chain and calling it). The pins are updated with a comment. Reverting the change fails both.
- No new shape, so no fuzzer draw is owed (the public mock corpus already draws fills of public mock calls).

## Checks
base: 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c, 0 min behind claude/project-thread-7m497r-247
rooted sites: 73 on head, 73 on base
match-the-tree debt: none
verify-touched lists: every SafeDITool test target (a SafeDICore change); handback-suites runs SafeDIToolPerRootScalingTests and SourceRuleTests here, the rest goes to the Mac batch
suites run: SafeDIToolPerRootScalingTests, SourceRuleTests, and with --also SafeDIToolNodeRecordsPublicMock*, SafeDIToolPublicMock*, SafeDIToolCallingMock*, SafeDIToolGraphFuzzerPublicMockTests: 963 tests in 53 suites on d82f8c9b1, all pass but one
compile checks on, 689 run, 0 skipped
runs stopped: yes
- The one red is inherited, checked: `SafeDIToolGraphFuzzerPublicMockTests.publicMockSmokeSeeds_produceNoUnknownFailures_whenRunThroughToolAndCompiler`, seed 836 (rename oracle, `S836_TwinHome+SafeDIMock.swift`). It fails the same way on 8e8aaf0cf alone (`SAFEDI_GRAPH_FUZZER_FEATURES=generateMockPublic SAFEDI_GRAPH_FUZZER_STARTING_SEED=836`, run on both). Owner: lane 7, one of the 18 public name-order seeds settled on #1209 (coordinator, 13:48Z).
- On the pre-merge head 3830230df, the same suites passed: 958 tests, 2 known issues.
- lint: `./CLI/lint.sh` clean, no changes.
- slice: mocks mode only (one-mode rule: the change is on the public mock call's records path). Debug tool. `--known` is the line head 8e8aaf0cf's own hand-back slice (37 differing graphs, 13:41Z). Those 37 are the same graphs on this head, with the same outputs; only the scratch paths in the warnings differ.

=== CLAIM slice-mocks 2026-12-02T13:47Z ===
head: d82f8c9b17c411e8fb66017d6091aec8358cf744
build: tool sha256 1be649b60f19fffc built from d82f8c9b17c411e8fb66017d6091aec8358cf744, recorded 2026-12-02T13:42Z
base: 2.4.5 built from source
switches: the gate's mock switches, draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 150
approved: 1781 1+2=1747 11=521 24=342 30=263 production-52=228 1+2nested=214 production-42=202 41=86 39homes=75 21twovariants=61 21perfunction=61 21=61 production-28=46 production-56=33 production-69=4 42=2 11perscope=2
diff: 37 (not in --known: 0)
err: 0
refused: 32 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1968 of 2000
fault: 0
reader: claude/project-thread-7m497r-247 at 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c
verdict: CLEAN
note: accepted with every root on records: 87 of 150; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-fbid/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM e9ca4f4e646132c8 ===
