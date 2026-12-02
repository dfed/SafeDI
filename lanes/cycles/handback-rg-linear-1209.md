# Cycles: RG's ring fold made linear (#1209)

Head: e87a5ab55d4bd37c1badb754bd1ad640744d1869 on claude/project-thread-nf6p5e-rg-linear-1209, one commit on #1209 (claude/project-thread-dab9up-mocks-on-146) as of its 11:02Z head. It is the same change as handback-rg-linear-247.md, cherry-picked.

## What
Node records folded each place's set of cycle variants built up the walk's stack. In a ring, every place's set held the rest of the ring, so RG's work grew with the square of the ring. Now a place records only what it folds in, and a variant's set is made lazily when a later (shared) place of it reads it (NodeRecords+CycleVariantsBuilt.swift). Generated code is unchanged.

RG by callgrind instructions (growth-rows-instructions.py, release builds): #1209 head e743851b445c59480617d6d449c388764814c520 2.311 (over the 2.3 limit), this head 2.126.

## Tests
- handback-suites.py e743851b445c59480617d6d449c388764814c520 on e87a5ab55d4bd37c1badb754bd1ad640744d1869: the change edits no test; SourceRuleTests 116 passed.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-rg-linear-1209 at e87a5ab55d4bd37c1badb754bd1ad640744d1869 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: mocks; slice.sh then refused a production slice of any #1209 tool, fixed by productivity at 13:16Z)
Record only: this commit was merged into #1209 as 16375759c before this page was finished.
A production slice read 310 differing graphs, and the base tool (e743851b445c59480617d6d449c388764814c520) gives the same 310 with identical outputs: 270 are mock text, 40 are production lines main's reader approves (the Mac confirmed). Evidence: lanes/cycles/rg1209-slice-head-vs-base/.
The mocks slice below passes --known with the 53 graphs e743851b4 itself differs on (lanes/cycles/rg1209-slice-head-vs-base/mocks/, byte-identical outputs on both tools).
=== CLAIM slice-mocks 2026-12-02T13:20Z ===
head: e87a5ab55d4bd37c1badb754bd1ad640744d1869
build: tool sha256 a0005ee7d9a2ec91 built from e87a5ab55d4bd37c1badb754bd1ad640744d1869, recorded 2026-12-02T12:57Z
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
reader: claude/project-thread-dab9up-mocks-on-146 at 3f65c58d53877c1b3cbe263be45d88aca50c36f0
verdict: CLEAN
note: accepted with every root on records: 132 of 243; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/SafeDI/.claude/worktrees/rg1209/.build/x86_64-unknown-linux-gnu/release/SafeDITool (release build); hand-back slice
=== END CLAIM bea718d45b002b9a ===

full slice asked | e87a5ab55d4bd37c1badb754bd1ad640744d1869 | mocks | claude/project-thread-nf6p5e-rg-linear-1209

## Checks
compile checks on, 116 run, 0 skipped (tests, no skip variable set)
base: e743851b445c59480617d6d449c388764814c520, 0 min behind claude/project-thread-dab9up-mocks-on-146 (still its head at 12:42Z)
rooted sites: 73 on head, 73 on base   (head e87a5ab55d4bd37c1badb754bd1ad640744d1869, base e743851b445c59480617d6d449c388764814c520); stores of their own 24 on head, 24 on base
match-the-tree debt: none
runs stopped: yes
verify-touched lists: whole targets among them (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SourceRuleTests
