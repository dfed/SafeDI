# Rings hand-back: the mock world answers fold clears the capture check exactly (debt row 21, 2.4.7)

head: 1d54911084bcb3c0b93ca66f408701f3152b255a
branch: claude/rings-row21-capture-column (pushed). Promotion loop's change 4cd91e450601e7460a69ae04a5a4b5be0af02d55 (taken over with row 21, 18:10Z), rings' test commits ff6b9fc74c660ed3b9a1403842de124123d48be4 and 5c8546b68daf247d4ff80c4fdc811e9960c68957, merged with the 2.4.7 line head 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333 (clean merge).
for: debt row 21 of board/match-the-tree-debt.md (moved to rings by the lead, coordinator 18:05Z): the capture check of a mock root left unbuilt scanned its world built whole for `@Sendable` functions, growing with S.
what:
- `TypeFactsWorldAnswersFold` judges each receive by its form (`Receive(property, isOnlyIfAvailable)`) against the declarations of its label (`DeclarationsAnsweringReads.Declaration(property:instanceProperty:)`), with `capturesWrapper(receiving:among:)` mirroring `DeclarationsAnsweringReads.readsNonSendableWrapper`, and drops a read only if available of the label being built along an edge, which generation passes `nil`. So the fold clears a capture question the module's folded columns answer, without the root's world.
- `worldAnswers` (DependencyTreeGenerator+MockRootPromotion.swift) counts `buildingMockRootWorld` and `findingMockSendableCapture` only where generation asks the world; a world built only for the test oracle's comparison is no work of generation's.
- `MockRootTreeChecksOracle` holds the fold to the tree: a capture the fold clears must be one the tree does not find (the world's scan may over-refuse: it does not see a wrapper being built).
- Generated code: unchanged. The fold decides only whether the world is asked.

## Measurements
Counted (the change's proof, `GenerationWork`):
- `SafeDIToolMockRootLoopWorkTests`' featured shared chain, per added mock root: `findingMockSendableCapture` 2(t + 7 + S) -> 0; `buildingMockRootWorld` 4(t + 2 + S) -> 2(t + 2 + S) (the two left are the lowering's and the tree walk's, not row 21's). The plain cell pins both at 0.
- `SafeDIToolPerRootScalingTests` (roots sharing a chain): `findingMockSendableCapture` leaves the broken list (was 9) and `buildingMockRootWorld` leaves the debt list (was 9).

Per shape, static release tools (`build-tool.sh --static-swift-stdlib -Xswiftc -g`; valgrind crashes on the dynamic runtime). Command for every line: `python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 S12-mocks M80x80-calling-mocks`, head 1d5491108, main e160ab6ac, line 22aad6a8f.
instructions: LPB-lifelike-chain-with-back-edges at 5: head 47077.7 M against main 42202.2 M = 1.116; against line 47055.7 M = 1.000
heap peak: LPB-lifelike-chain-with-back-edges at 5: head 109.2 MB against main 100.7 MB = 1.085; against line 108.9 MB = 1.003
instructions: S12-mocks: head 20817.0 M against main 19653.5 M = 1.059; against line 20810.6 M = 1.000
heap peak: S12-mocks: head 149.2 MB against main 116.4 MB = 1.282; against line 149.2 MB = 1.000
instructions: M80x80-calling-mocks: head 5521.5 M against main 5773.2 M = 0.956; against line 5515.3 M = 1.001
heap peak: M80x80-calling-mocks: head 20.1 MB against main 14.1 MB = 1.422; against line 20.2 MB = 0.992
- Process peak (one arena, median of 5): LPB 170.9 MB (main 160.3, line 175.6); S12-mocks 199.3 MB (main 156.7, line 200.6); M80 75.6 MB (main 63.9, line 75.4).
- Reading: neutral against the line on all three shapes (within 0.3% on instructions, heap peak 0.99 to 1.00). These shapes' mock roots are not ones whose capture question the old fold left open and the world then scanned, so row 21 moves none of them; the counted shared-chain shape is where the scan grew with S. The gaps to main are the line's (S12-mocks and M80 heap peak are rows 52 and the M80 lifetime work), not this change's.

## Census (SAFEDI_SENDABLE_CAPTURE_LOG over the suites run below)
- 3,881 fold judgements; in 980 the scopes ask the capture question. The fold clears 213 of them without the world. Of the 767 left open, the world finds a capture in 74 and none in 693: those 693 are the roots the fold could still clear, mostly the numbered roots of multi-root shapes (`Root0`...`Root6`, `Screen`), where the cycle question is open too. Each of those still pays one world scan; the next step on row 21's line is to find which judgement keeps them open.
- No root where the fold clears a capture the tree finds (the oracle records an issue for that; none recorded).

## Tests
- `SafeDIToolMockWorldAnswersFoldTests`: two new cells. `…ReadsOnlyIfAvailableWrapperStillBeingBuilt`: the fold clears a capture the world's scan finds and the tree does not (the tree generates). `…ReadsSendableWrapperBesideOtherKindItsRootBinds`: the fold clears the capture; the label received in two forms leaves the cycle-label question open, as the world answers yes.
- `SafeDIToolMockRootLoopWorkTests`, `SafeDIToolPerRootScalingTests`: pins moved as above, with comments saying what each was before.
- No new shape, so no fuzzer draw is owed: the fold decides only whether a world is asked, and the oracle runs on every test graph.

## Checks
base: 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333, 0 min behind claude/project-thread-7m497r-247
rooted sites: 73 on head, 73 on base
match-the-tree debt: 21 (the fold now clears the capture check where the folded columns answer it; the census above lists the roots it still leaves open)
verify-touched lists: every SafeDITool test target (a SafeDICore change and a change under Tests/SafeDIToolTestSupport); handback-suites runs SafeDIToolMockRootLoopWorkTests, SafeDIToolMockWorldAnswersFoldTests and SourceRuleTests here, the rest goes to the Mac batch
suites run: on ff6b9fc74 with compile checks, the touched suites plus --also SafeDIToolMockSendableCaptureCheckTests, SafeDIToolMockSendableBuilderCaptureTests, SafeDIToolMockRootTreeChecksTests, SafeDIToolMockRootTreeSkipTests, SafeDIToolMockWorldAnswersCallTests, SafeDIToolPerRootScalingTests, SafeDIToolMockGenerationTests, SafeDIToolPublicMockTests, SafeDIToolMockReceivedBuilderCycleTests: 636 tests in 12 suites, one red (the scaling pin above, moved in 5c8546b68, then green); after the merge, on 1d5491108, SafeDIToolMockWorldAnswersFoldTests, SafeDIToolMockRootLoopWorkTests, SafeDIToolPerRootScalingTests, SafeDIToolTypeFactsStorageTests and SafeDIToolSeamGenerationWorkTests (the line's touched suites beside mine): 69 tests in 5 suites, all pass, 1 known issue
compile checks on, 636 run, 0 skipped (the 636 tests on ff6b9fc74; the post-merge 69 count work and compile no generated code)
runs stopped: yes
- lint: `./CLI/lint.sh --check` clean.
- slice: mocks mode only (the change is on the mock roots' path). Release static tool. `--known` is the line head 22aad6a8f's own hand-back slice of the same seeds (53 differing graphs, 20:10Z). The head's first slice found the same 53 graphs; 46 have the same outputs and 7 differ only in the scratch paths of warnings.

=== CLAIM slice-mocks 2026-12-02T20:27Z ===
head: 1d54911084bcb3c0b93ca66f408701f3152b255a
build: tool sha256 3423e8efc9080cfa built from 1d54911084bcb3c0b93ca66f408701f3152b255a, recorded 2026-12-02T19:48Z
base: 2.4.5 built from source
switches: the gate's mock switches, draws v
seeds: 0...1499
expected: 3000
judged: 3000
same: 243
approved: 2660 1+2=2622 11=789 24=513 30=391 production-52=349 1+2nested=332 production-42=316 41=131 39homes=123 21twovariants=95 21perfunction=95 21=95 production-28=78 production-56=46 11perscope=10 production-69=4 42=4
diff: 53 (not in --known: 0)
err: 0
refused: 44 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 2956 of 3000
fault: 0
reader: claude/project-thread-7m497r-247 at 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333
verdict: CLEAN
note: accepted with every root on records: 132 of 243; gate scripts claude/targeted-byte-runs at 250b0e5a7c4fd5e893640ae5bbe8b4739836d942; on tool /home/user/sgtmp/tools/r21b-static/SafeDITool (release build); hand-back slice
=== END CLAIM 1a2ca0b5a594c89b ===
