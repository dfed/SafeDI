# Cycles: #1207 coverage, the cycle plan lines the deleted comparisons' tests covered (2.4.6 line)

Head: 2d921e00e14eef471f7333a7c793558faf4c9e0b on claude/project-thread-nf6p5e-1207-coverage, one commit on #1207's head 0a08e91d824aa4f2f1410ffb4a784bca599a7f81. Tests only; no source change.

## What
The coverage gate's 16 lines lost their tests when the production plan bodies and plan calls comparisons were deleted (1b5a06ba3, 9bf74a4df): those tests were the only ones that ran a cycle plan's loop members passed made again, a body building a twin, the bound on one declaration's bodies, and an optional parameter made from an alias's plain form. The mock plan comparison runs the same code, so five tests in SafeDIToolMockVariantBodyTests read the plans of mock roots of those shapes, compared whatever their shape:
- mock_plansBodyOfTwinPathIsBuilding_whenLazilyInstantiatedDependencyClosesCycleOnConstant (VariantBodies 119)
- mock_plansOneBodyPerLoopMember_whenScopeBuildsItAfterCallOfLoopMate and mock_plansOneBodyPerLoopMember_whenCycleClosesOnFunctionOfLoopMate (VariantAnswers 74-76, 85-89, 153)
- mock_plansNothing_whenBodiesOfOneDeclarationPassTheirBound (VariantBodies 310-311)
- mock_plansOptionalParameter_whenAliasReceivesLabelOnlyIfAvailable (VariantOptionalParameters 62)
Checked with temporary markers and llvm-cov on these tests: all 13 lines run.

Still open, as a follow-up commit (coordinator's ruling 06:48Z): VariantBodies 115 (a body description's nil answer) and 398-399 (a facts-keyed call that reuses a body built with no variant). Each gets 20 minutes for a fixture, else is removed with its reason.

## Tests
- handback-suites.py 0a08e91d8 on 2d921e00e: 12 tests in 1 suite passed (SafeDIToolMockVariantBodyTests). Log /root/.cache/SafeDITests/verify-touched-logs/20261202T064623-15054.log.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-1207-coverage at 2d921e00e14eef471f7333a7c793558faf4c9e0b | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: production)
=== CLAIM slice-production 2026-12-02T07:05Z ===
head: 2d921e00e14eef471f7333a7c793558faf4c9e0b
build: tool sha256 9e468e4170b9012f built from 2d921e00e14eef471f7333a7c793558faf4c9e0b, recorded 2026-12-02T07:01Z
base: 2.4.5 built from source
switches: none (production), draws v
seeds: 0...1499
expected: 3000
judged: 3000
same: 2470
approved: 512 52=358 28=82 56=54 69=43
diff: 0 (not in --known: 0)
err: 0
refused: 18 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 2982 of 3000
fault: 0
reader: the cut candidate 0a08e91d824aa4f2f1410ffb4a784bca599a7f81 (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 0a08e91d824aa4f2f1410ffb4a784bca599a7f81)
verdict: CLEAN
note: accepted with every root on records: 1333 of 2470; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/e6a6ac41-4faf-52e6-a3ae-55b74aefe007/scratchpad/c1207/prod/SafeDITool (release build); hand-back slice
=== END CLAIM 0b8efecad007e70d ===

full slice asked | 2d921e00e14eef471f7333a7c793558faf4c9e0b | production | claude/project-thread-nf6p5e-1207-coverage

## Checks
compile checks on, 12 run, 0 skipped (tests, no skip variable set)
base: 0a08e91d824aa4f2f1410ffb4a784bca599a7f81, 0 min behind claude/project-thread-7m497r (the head contains the line's current head)
rooted sites: 73 on head, 73 on base   (head 2d921e00e14eef471f7333a7c793558faf4c9e0b, base 0a08e91d824aa4f2f1410ffb4a784bca599a7f81)
match-the-tree debt: none
runs stopped: yes
verify-touched lists: 1 filter (handback-suites.py); the rest is left to CI's verify.yml run
suites run: SafeDIToolMockVariantBodyTests
