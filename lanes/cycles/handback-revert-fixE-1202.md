# Cycles: revert Fix E (2.4.7 line)

Head: f985720749dfae90994e7d12e3e2414a148a17a7 on claude/project-thread-nf6p5e-revert-fixe. It is the revert 18313bb56246d1d932339110198cbf8a63925a85 merged with the line's current head 824c3c2fe96fe5c010d00dc669de10b87c907abe.

## What
Fix E (47898015a, on the line as 82c6d0365) turned two line tests red: SafeDIToolVariantBodyTests.generate_writesOneFunctionPerTypeOnCycle_whenEachMemberDeclaresLabelHubReceivesOnlyIfAvailable and SafeDIToolNodeRecordsCycleTests.generate_laysOutRootAsTheTreeDoes_whenCycleFunctionTakesLazyWrapperThatReceiveOnlyIfAvailableReadsInstanceOf. The cause: Fix E put a closed-on function's cycle parameters in the order its record's `cycleParameters` holds, and that order is label-ID order since the facts module tables, not the tree's body order. Its own hand-back ran only its changed test file and SourceRuleTests, so the red was missed.

This reverts `passedLabels(ofClass:)` in TypeKeyBody+Spelling.swift and Fix E's test in SafeDIToolNodeRecordsMockCycleTests.swift. The diff against the line is those two files only (3 insertions, 79 deletions). Seed 2156 is open again for the cycles lane, with a route that does not read the record's order.

## Tests
- handback-suites.py on 18313bb56 (before the merge with 824c3c2fe; the merge brings only the line's corpus pins and 2.4.6 line merge, no file this change touches): 144 tests in 2 suites passed in 199 s (SafeDIToolNodeRecordsMockCycleTests, SourceRuleTests). Log /root/.cache/SafeDITests/verify-touched-logs/20261202T030919-2078.log.
- The two line tests named above are the ones the revert makes green again; they are in suites left to CI's verify.yml run, not run here.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-revert-fixe at f985720749dfae90994e7d12e3e2414a148a17a7 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: production, since the layout code runs in both modes)
=== CLAIM slice-production 2026-12-02T03:19Z ===
head: f985720749dfae90994e7d12e3e2414a148a17a7
build: tool sha256 ef7b774c4894d1de built from f985720749dfae90994e7d12e3e2414a148a17a7, recorded 2026-12-02T03:16Z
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
reader: claude/project-thread-7m497r-247 at 824c3c2fe96fe5c010d00dc669de10b87c907abe
verdict: CLEAN
note: accepted with every root on records: 1333 of 2470; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/e6a6ac41-4faf-52e6-a3ae-55b74aefe007/scratchpad/rv/prod/SafeDITool (release build); hand-back slice
=== END CLAIM 322add11dd43cf9f ===

full slice asked | f985720749dfae90994e7d12e3e2414a148a17a7 | production | claude/project-thread-nf6p5e-revert-fixe

## Checks
compile checks on, 144 run, 0 skipped (tests, no skip variable set)
base: 824c3c2fe96fe5c010d00dc669de10b87c907abe, 0 min behind claude/project-thread-7m497r-247 (the head contains the line's current head)
rooted sites: 73 on head, 73 on base   (head f985720749dfae90994e7d12e3e2414a148a17a7, base 824c3c2fe96fe5c010d00dc669de10b87c907abe)
match-the-tree debt: none
runs stopped: yes
verify-touched lists: the touched suites' whole targets (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SafeDIToolNodeRecordsMockCycleTests, SourceRuleTests
