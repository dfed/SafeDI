# Cycles: #1207 coverage, part 2: the cycle plan's two unreachable branches removed (2.4.6 line)

Head: c65d1551c690695b2c00d37df801569a0a0b9214 on claude/project-thread-nf6p5e-1207-coverage: part 1 (2d921e00e14eef471f7333a7c793558faf4c9e0b, tests for 13 lines) plus one source commit, on #1207's head 0a08e91d824aa4f2f1410ffb4a784bca599a7f81. Together they answer all 16 lines of the gate.

## What
Per the coordinator's ruling (06:48Z), after 20 minutes each without a fixture:
- VariantBodies 397-400 (gate lines 398-399) removed. Its comment's reason was a body the deleted comparison with today's tree built before the plan (1b5a06ba3). The plan builds every body itself now; no suite run here (plan shapes, plan values, plan draws, code task, construction memo, variant bodies, mock variant bodies) and no test or corpus seed in CI reaches a facts-keyed call reusing a body built with no variant. Such a call still shares the body by the plan's key, which keeps no variant.
- VariantBodies 115 removed: a body's description, read only by test observations (mock plan bodies, facts key observation), now leaves out a label no declaration answers instead of writing it as nil. Tried fixture: a label received in two forms no one parameter provides is refused by the hidden-chain check, so no observed body has an unanswered label.

## Tests
- handback-suites.py 0a08e91d8 on c65d1551c690695b2c00d37df801569a0a0b9214: 128 tests in 2 suites passed (SafeDIToolMockVariantBodyTests, SourceRuleTests).
- Also run here: SafeDIToolVariantBodyTests, SafeDIToolPerTypePlanShapesTests, SafeDIToolPerTypePlanValueTests, SafeDIToolGraphFuzzerPerTypePlanDrawTests: 97 tests in 4 suites passed.
- Lint: 0 files require formatting.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-1207-coverage at c65d1551c690695b2c00d37df801569a0a0b9214 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: production)
=== CLAIM slice-production 2026-12-02T07:22Z ===
head: c65d1551c690695b2c00d37df801569a0a0b9214
build: tool sha256 60853454e96a2ab4 built from c65d1551c690695b2c00d37df801569a0a0b9214, recorded 2026-12-02T07:19Z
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
note: accepted with every root on records: 1333 of 2470; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/e6a6ac41-4faf-52e6-a3ae-55b74aefe007/scratchpad/c1207b/prod/SafeDITool (release build); hand-back slice
=== END CLAIM c286dbd7ddf2af5d ===

full slice asked | c65d1551c690695b2c00d37df801569a0a0b9214 | production | claude/project-thread-nf6p5e-1207-coverage

## Checks
compile checks on, 128 run, 0 skipped (tests, no skip variable set)
base: 0a08e91d824aa4f2f1410ffb4a784bca599a7f81, 0 min behind claude/project-thread-7m497r (the head contains the line's current head)
rooted sites: 73 on head, 73 on base   (head c65d1551c690695b2c00d37df801569a0a0b9214, base 0a08e91d824aa4f2f1410ffb4a784bca599a7f81)
match-the-tree debt: none
runs stopped: yes
verify-touched lists: 8 filters, whole targets among them (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SafeDIToolMockVariantBodyTests, SourceRuleTests, SafeDIToolVariantBodyTests, SafeDIToolPerTypePlanShapesTests, SafeDIToolPerTypePlanValueTests, SafeDIToolGraphFuzzerPerTypePlanDrawTests
