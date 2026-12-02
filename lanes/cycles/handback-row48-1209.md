# Cycles: row 48, a left-out lap evaluates no defaults nothing reads (#1209)

Head: eee49289d31f327051a751e5d27e5008fa47e9f7 on claude/project-thread-nf6p5e-row48-1209.
It sits on #1209 (claude/project-thread-dab9up-mocks-on-146) as of its 13:37Z head. Lead's 14:24Z ruling: this fix is chosen, and C1's fallback is parked.

## What
A laid-out mock entered a lap its configurations leave out with a `SafeDIMockConfiguration()` stand-in, so every default of that configuration was evaluated even when nothing read it. 2.4.5 evaluates none of them. Two changes:
- The plain entered-places helper holds each configuration behind a lazily made reference (`__safeDI_Made`), handed by autoclosure.
- A node that may be entered left out first builds its type with only the arguments no default supplies (`if __safeDI_entered.isLeftOut { T(…) } else if let safeDIBuilder … else …`). It reads afresh only the defaults a hand-written mock declares.
The Sendable helper is unchanged. Production text, seam signatures and .safedi are untouched. The mock proof's copy of the helper and its syntax reader learn the new forms.

Commits on #1209:
- d1d7cd2f8: tests that count defaults.
- 6b1650ff5: the fix.
- e89f54547: format.
- ec578df0f: fuzzer lists.
- eee49289d: the helper text in the comparison tests #1209 added.
There are also two merges of #1209.

## Evidence
- Tests: SafeDIToolMockLeftOutDefaultCountTests has 5 tests that count the defaults each probe evaluates, against the walk. All 5 fail on e743851b4 and pass here.
- Shipped mock proof: ON is this head's Sources (release, tool 41e849e9b at e89f54547, with identical Sources). OFF is 2.4.5 from source. It ran over the 217 accepted graphs of the 20 base seeds C3 listed. Result: 437 of 444 pairs are EQUAL, against 149 DIFFERENT on e743851b4. Cleared: 204, 1311, 1329, 1596, 1738, 2529, 2553, 2669, 2686, 2702, 3049, 3232, 3577, 3594, 4128, 4717 and 4781. Left: 16 (4 pairs), 1279 (2) and 1402 (1), which are other classes and are with Kinds. Files are in lanes/cycles/row48-proof-ec578df0f/.
- Bisect: 3f65c58d5 without the fix fails the fuzzer's node-records oracle on all 10 seeds tried (204, 1311, 1329, 1596, 1738, 2529, 3049, 3577, 4128, 4717). With the fix it passes on all of them.
- Value harness, override differential on e89f54547 against 2.4.5, over the 84 flagged graphs (5,833 probes): 0 value differences, 0 extra evaluations, 0 kept-order differences. 3577's order matches 2.4.5. Evidence: lanes/value-harness/override-differential/e89f54547-row48/.
- Value harness, full 2,000-graph counted-defaults override differential on eee49289d against 2.4.5 (15:16Z): 119,600 probes, 0 value differences, 0 graphs with extra evaluations or a kept-order difference over all 1,972 probed graphs (28 rejected by both). Evidence: lanes/value-harness/override-differential/eee49289d-2000/.
- Fuzzer lists:
  - 3577 leaves lazyCycleConfigurationFieldReason, because its renamed graphs no longer differ in fields.
  - 4717 joins cycleEdgeChosenByNameSeeds, because its laid-out mock code differs under renaming.
  - 2.4.5 also differs under renaming on 4717: 2.4.5's own test sources (ae642c3f5, Tests/SafeDIToolFuzzerTests/SafeDIToolGraphFuzzerTests.swift line 9927) list 4717 under lazyCycleConfigurationFieldReason (`.renamedGraphDiffers(.mockConfigurationFieldPresence)`). The cause is the same: the cycle edge is chosen by name. The values are equal (the value oracle passes on both namings).
  - These move known-issue pins, so the head owes a CI pins run.

## Tests
- Here: SourceRuleTests and SafeDIToolMockLeftOutDefaultCountTests, 121 passed with compile checks on, on eee49289d. MockProgramComparisonTests: 45 passed after the merge.
- Before the merge, the affected suites ran on 6b1650ff5: 1094 tests in 24 suites. They pass except 2 tests of SafeDIToolNodeRecordsMockCycleWalkTests (mock_buildsEagerSiblingBeforeReadingNearestLazyWrapperAsProductionDoes_whenFunctionReceivesItsLabelByValue and mock_readsInstanceWhereProductionDoes_whenCycleFunctionTakesLazyLabelNodeBeneathReceivesOnlyIfAvailable). Both fail with the same 7 issues on e743851b445c59480617d6d449c388764814c520 (checked on base).
- Fuzzer suites: NOT run here, left to the cut's corpora and CI. Only named seeds ran here: the 20 above, plus 3577, 4717, 2553, 2669 and 3594 after the list change, with no unknown issue.
- CI line: claude/project-thread-nf6p5e-row48-1209 at eee49289d31f327051a751e5d27e5008fa47e9f7 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: mocks, since the change is mock emission only)
The --known list holds the 53 graphs that #1209's e743851b4 itself differs on (lanes/cycles/rg1209-slice-head-vs-base/mocks/). The lead ruled at 14:24Z that no reader entries are made for them: the mock proof decides.
=== CLAIM slice-mocks 2026-12-02T14:27Z ===
head: eee49289d31f327051a751e5d27e5008fa47e9f7
build: tool sha256 e0da5110184ea068 built from eee49289d31f327051a751e5d27e5008fa47e9f7, recorded 2026-12-02T14:20Z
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
reader: claude/project-thread-dab9up-mocks-on-146 at 12b2875426c23f181039e60010b9285f856484d5
verdict: CLEAN
note: accepted with every root on records: 87 of 150; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/SafeDI/.claude/worktrees/fc/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM 1b0e36f221ce65d1 ===

full slice asked | eee49289d31f327051a751e5d27e5008fa47e9f7 | mocks | claude/project-thread-nf6p5e-row48-1209

## Checks
compile checks on, 121 run, 0 skipped (tests, no skip variable set)
base: 12b2875426c23f181039e60010b9285f856484d5, 51 min behind claude/project-thread-dab9up-mocks-on-146 (line now 88ea61afa3d1aaf47b75c2c83019b8090593dac2: CI, tests, pins and one Sources file; merges clean)
rooted sites: 73 on head, 73 on base   (head eee49289d31f327051a751e5d27e5008fa47e9f7, base 12b2875426c23f181039e60010b9285f856484d5); stores of their own 24 on head, 24 on base
match-the-tree debt: none
runs stopped: yes
verify-touched lists: whole targets among them (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SourceRuleTests, SafeDIToolMockLeftOutDefaultCountTests, MockProgramComparisonTests
