# Rings hand-back: family (f) follow-up, column space checks under an observer

head: b2c7e967761d757821ca75ef8eb227ef52236dd9 (offered 02:20Z at 41a378051; nit folded in 02:35Z)
branch: claude/rings-family-f-checks (pushed): 2ba5abdcf65e62587e24f135acba32506c30ae66 (change and tests), merged with the 2.4.7 line head e0451a2e4c099fa231cd75d80cc713594144baa0 (clean merge, 41a3780510ccbdb9ffce177a253ca5c4fe2c3ee8), then b2c7e967761d757821ca75ef8eb227ef52236dd9: facts core's review nit, the made-again calls' answered rows checked too, with a cell.
for: the 2.4.7 line (facts core's review of family (f), 01:02Z, items 1 and 2)
what: `BitRows(rowCount:space:)` leaves out an ID its space does not hold, and `ReadsFromAbove` masks its reads with hidden rows column by column. Neither should ever happen, and either would drop or misplace a read with no sign. A new `BitColumnSpaceObservation` hears of each: `.idOutsideSpace(id)` from the row's guard, and `.foldOverRowsOfOtherSpaces` when a hidden, hidden-at-edge or made-again answered row differs from the own reads' rows in width or space. The test executors bind `BitColumnSpaceChecks`, which records an issue for each, so every pipeline test and the fuzzer's executors check both. The tool reads the task-local only when a fold starts or an ID is dropped. Nothing generated changes, and no iteration is added beyond one width-and-space comparison per fold.

## Tests
- `ReadsFromAboveTests.bitRows_tellsObserverOfIdItsSpaceLacks_whenGivenOne` and `readsFromAbove_tellsObserverOfHiddenRowsOfOtherColumns_whenOwnRowsHaveSpaceAndHiddenRowsNone` and `readsFromAbove_tellsObserverOfAnsweredRowsOfOtherColumns_whenMadeAgainCallsNumberReadsInAnotherSpace` show the observer fires on each case. The second test also builds rows through `BitRows(rowCount:columnsOf:)`, which is not reported.
- With the checks bound, 384 tests in 7 suites pass on 2ba5abdcf: ReadsFromAboveTests, SafeDIToolTypeFactsStorageTests, SourceRuleTests, SafeDIToolSeamGenerationWorkTests, SafeDIToolPerRootScalingTests, SafeDIToolSeamReceivedBuilderCycleTests and SafeDIToolMockGenerationTests. So no graph of theirs drops an ID or mixes spaces.

## Checks
base: e0451a2e4c099fa231cd75d80cc713594144baa0, 15 min behind claude/project-thread-7m497r-247.
rooted sites: 73 on head, 73 on base; stores of their own: 24 on head, 24 on base, on the generation path (5 and 5 in observation and report files).
match-the-tree debt: none (an observer, no new path).
verify-touched lists: The whole suite: Tests/SafeDIToolTestSupport/BitColumnSpaceChecks.swift reaches every test, or no rule says which it reaches. That run goes to the Mac batch.
suites run: the 7 suites above (384 tests) on 2ba5abdcf; ReadsFromAboveTests, SafeDIToolTypeFactsStorageTests and SourceRuleTests (150 tests) on 41a378051; ReadsFromAboveTests and SourceRuleTests (129 tests) on b2c7e9677, all passed.
compile checks on, 0 run, 0 skipped on the later heads' suites (they compile no generated code); the 384-test run had compile checks on.
- lint: `./CLI/lint.sh --check` clean on b2c7e9677.
runs stopped: yes.
- slice: production mode only (one-mode rule: facts code both modes run). Debug tool via build-tool.sh; reader is the line head e0451a2e4.

=== CLAIM slice-production 2026-12-02T02:21Z ===
head: b2c7e967761d757821ca75ef8eb227ef52236dd9
build: tool sha256 70681ee0bba86c25 built from b2c7e967761d757821ca75ef8eb227ef52236dd9, recorded 2026-12-02T02:19Z
base: 2.4.5 built from source
switches: none (production), draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 1652
approved: 338 52=234 28=46 56=40 69=34
diff: 0 (not in --known: 0)
err: 0
refused: 10 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1990 of 2000
fault: 0
reader: claude/project-thread-7m497r-247 at e0451a2e4c099fa231cd75d80cc713594144baa0
verdict: CLEAN
note: accepted with every root on records: 909 of 1652; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-famf/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM 3de084bd353e1613 ===
