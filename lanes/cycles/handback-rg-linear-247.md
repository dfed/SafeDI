# Cycles: RG's ring fold made linear (2.4.7 line)

Head: 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba on claude/project-thread-nf6p5e-rg-linear, one commit on the 2.4.7 line at ffe9385d76d18600891c917ddfaae83285bda28a. The same commit, cherry-picked onto #1209's head, is offered separately (handback-rg-linear-1209.md).

## What
Node records folded each place's set of cycle variants built up the walk's stack. In a ring every place's set held the rest of the ring, so RG's work grew with the square of the ring. A place now records only what it folds in, and a variant's set is made lazily when a later (shared) place of it reads it (new NodeRecords+CycleVariantsBuilt.swift). Generated code unchanged.

RG by callgrind instructions (growth-rows-instructions.py, release builds): line ffe9385d76d18600891c917ddfaae83285bda28a 2.299 (2.116 G / 4.864 G), head 2.118 (1.905 G / 4.034 G). 2.4.5: 2.045, 4.96 G at 2,000.

## Tests
- handback-suites.py ffe9385d76d18600891c917ddfaae83285bda28a on 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba: the change edits no test; SourceRuleTests 116 passed.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-rg-linear at 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: production, since node records run in both modes)
Run with SLICE_READER_LINE=claude/project-thread-7m497r-247: the 2.4.6 line branch is gone from origin, so slice.sh's default reader fetch fails.
=== CLAIM slice-production 2026-12-02T11:30Z ===
head: 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba
build: tool sha256 45e3c7ea6c603065 built from 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba, recorded 2026-12-02T11:25Z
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
reader: claude/project-thread-7m497r-247 at bfff93bbec65ba001bc9ed23820c7624a8a21244
verdict: CLEAN
note: accepted with every root on records: 1333 of 2470; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/e6a6ac41-4faf-52e6-a3ae-55b74aefe007/scratchpad/rgh/prod/SafeDITool (release build); hand-back slice
=== END CLAIM d624947cc5701097 ===

full slice asked | 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba | production | claude/project-thread-nf6p5e-rg-linear

## Checks
compile checks on, 116 run, 0 skipped (tests, no skip variable set)
base: ffe9385d76d18600891c917ddfaae83285bda28a, 50 min behind claude/project-thread-7m497r-247 (line now bfff93bbec65ba001bc9ed23820c7624a8a21244, which adds only Tests/SafeDIToolMockTests/SafeDIToolSharedSpellingTests.swift; merges clean)
rooted sites: 73 on head, 73 on base   (head 24b5a0a84bfe046a9ccf071ff4d7d41ad63943ba, base ffe9385d76d18600891c917ddfaae83285bda28a)
match-the-tree debt: none
runs stopped: yes
verify-touched lists: 8 filters, whole targets among them (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SourceRuleTests
