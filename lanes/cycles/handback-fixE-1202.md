# Cycles: Fix E, a closed-on cycle function's parameters in the body's order (2.4.7 line)

Head: 47898015a01d9120219d83985f45562439c6e29c on claude/project-thread-nf6p5e-fix-e. It contains the line's current head e838018e20611db78321d9377574f40398eff8f2. It does not contain 507f367e0 (the parameterOrder fix, offered on its own in handback-order-1201.md); the two touch different files.

## What
Seed 2156 (mock world): a lazy cycle closed on a function whose type declares a rename of a value from above (`t1Alias`, fulfilled by `t1`) before another receive (`t4`). The tree's closed-on function takes its parameters in the order its body first receives them, (t1, t4). The type-key layout spelled them from the body's reads, which list a construction's arguments before its statements' reads, so it wrote (t4, t1), and the root was not laid out alike.

The fix is at spelling only: TypeKeyBody+Spelling.swift gets `passedLabels(ofClass:)`, used by the function's declaration, its signature and its calls. It keeps each passed label's slot from the reads, and puts the cycle parameters a closed-on function's record holds (`Body.cycleParameters`, the walk's order) into their own slots in that order. Every other function keeps its order, so shared and hoisted functions with no cycle stay as 2.4.5 writes them. Reads, classes and outcomes are unchanged. The two earlier cuts of this fix reordered the reads themselves; that moved production output (188 graphs) and split type-key classes (duplicate functions), and both were dropped.

## Tests
- New: SafeDIToolNodeRecordsMockCycleTests.mock_laysOutCycleFunctionsParametersInBodysOrder_whenRenameOfValueFromAboveIsDeclaredBeforeAnotherReceive. It fails without the fix with 7 issues (records `func __safeDI_t1Builder(t4: T4, t1: T1?)`, walk `(t1: T1?, t4: T4)`).
- handback-suites.py e838018e2 on 47898015a: 145 tests in 2 suites passed in 219 s (SafeDIToolNodeRecordsMockCycleTests, SourceRuleTests). Log /root/.cache/SafeDITests/verify-touched-logs/20261202T010853-9784.log.
- Seed 2156 under the mock switches (fuzz-corpus --seeds 2156,2403,3722,3915,1416 after lay-out-mocks.sh all): 2156 no longer fails. 2403 and 3915 still fail on "which back-edge of a lazy cycle loses its override follows the order of type names", a configuration-struct field, not this group. Not called inherited here.
- Fuzzer suites: NOT run here, left to the cut's corpora and CI.
- CI line: claude/project-thread-nf6p5e-fix-e at 47898015a01d9120219d83985f45562439c6e29c | verify.yml, whole | no filter | the rest of the touched suites of this hand-back

## Slice (one mode: production, since the layout code runs in both modes)
=== CLAIM slice-production 2026-12-02T01:04Z ===
head: 47898015a01d9120219d83985f45562439c6e29c
build: tool sha256 4eaba99d147f11f0 built from 47898015a01d9120219d83985f45562439c6e29c, recorded 2026-12-02T01:00Z
base: 2.4.5 built from source
switches: none (production), draws v
seeds: 0...1499
expected: 3000
judged: 3000
same: 2468
approved: 514 52=358 28=82 56=54 69=45
diff: 0 (not in --known: 0)
err: 0
refused: 18 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 2982 of 3000
fault: 0
reader: claude/project-thread-7m497r-247 at e838018e20611db78321d9377574f40398eff8f2
verdict: CLEAN
note: accepted with every root on records: 1333 of 2468; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/e6a6ac41-4faf-52e6-a3ae-55b74aefe007/scratchpad/hbE/prod/SafeDITool (release build); hand-back slice
=== END CLAIM 820c600673a8b547 ===

full slice asked | 47898015a01d9120219d83985f45562439c6e29c | production | claude/project-thread-nf6p5e-fix-e

## Checks
compile checks on, 145 run, 0 skipped (tests, no skip variable set)
base: e838018e20611db78321d9377574f40398eff8f2, 0 min behind claude/project-thread-7m497r-247 (the head contains the line's current head)
rooted sites: 73 on head, 73 on base   (head 47898015a01d9120219d83985f45562439c6e29c, base e838018e20611db78321d9377574f40398eff8f2)
match-the-tree debt: none
runs stopped: yes
verify-touched lists: 8 filters, whole targets among them (handback-suites.py); the whole of them is left to CI's verify.yml run
suites run: SafeDIToolNodeRecordsMockCycleTests, SourceRuleTests
