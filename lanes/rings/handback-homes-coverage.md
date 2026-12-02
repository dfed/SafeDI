# Rings hand-back: the three homes coverage spots of #1207

head: 5b3fa0a54660032fa09f57f10f269dc5a6a02bee (offered 04:55Z)
branch: claude/rings-homes-coverage (pushed): 565ebe786e87ab19622e065538ee31038361e4c6 (RowPrelay 247-248), 5b3fa0a54660032fa09f57f10f269dc5a6a02bee (MockHomes 689), on the 2.4.6 line head 8fe7053a38fc5772377c14f48ed4e2385e2f47ab.
for: #1207 coverage (coordinator ruling 04:35Z; lane 3 handed these three spots over in lanes/lane3/handback-cover-1207.md).
what:
- RowPrelay 247-248 (565ebe786): `laidWorldReadingPrelaidRows` reset its rows read as leaves and kept walking when a world that calls homes would walk only rows it calls; no test reached the reset. The loop now ends there (the loop condition carries it), and the caller, `spelledStatementsReadingPrelaidRows`, reads the rows as rows, which it already did for every other refusal. `var readsRowAsCall` and the reset branch are gone.
- MockHomes 689 (5b3fa0a54): the plain read's second try at `homes.world(...)` after the calling read refused. Removed per the ruling: a world that cannot read its rows as calls of their homes keeps every row's function, as a world without homes does. Values are equal either way; only an unreached shape's text could change. The mocks slice below shows no output moved (DIFF 0), so no approved difference is registered.
- MockLowering+NodeRecords 194-195: LEFT UNCOVERED, see below.

## 194-195 (30-minute box spent, no shape, no proof)
- The branch runs when `ownHome` is non-nil and has promoted captures, and `cleanWorld`, `layout` or the own-home surface is missing, or receiver binding lines exist.
- `cleanWorld` cannot be nil there: on the named path `ownHome` comes from `cleanWorld?.ownHomeCallWorld` (MockLowering+UnbuiltTree.swift:524, :527).
- `layout`, `receiverBindingLines` and the own-home surface are not proven redundant. Probe over 7 suites (266 tests): all 47 arrivals had clean, layout and surface present and 0 receiver lines. Two fixtures (a renamed receive beside a promoted capture; lane 3's ScreenB/Network `user` rename) gave no own home, so they never reach 194.
- A precondition is not available: SourceRuleTests bans traps unless a waiver states an invariant for any input, and none can be stated.
- Plan: left for the coordinator's call (cover with a shape the homes or emission lane finds, or accept the two uncovered lines on #1207).

## Tests
- No new tests: both commits remove code. The homes suites pass unchanged.

## Checks
base: 8fe7053a38fc5772377c14f48ed4e2385e2f47ab, 0 min behind claude/project-thread-7m497r (the line head at 04:50Z).
rooted sites: 73 on head, 73 on base; stores of their own: 24 on head, 24 on base.
match-the-tree debt: none (removes code from the records path; adds no walk).
verify-touched lists: every SafeDITool test target (a SafeDICore change lists them all). That is the full suite, which goes to the Mac batch, not a lane.
suites run: SafeDIToolMockBuilderHomesTests, SafeDIToolMockWorldsLayoutTests, SafeDIToolMockWorldSharingTests, SafeDIToolPerRootScalingTests, SafeDIToolNodeRecordsPublicMockCallTests, SafeDIToolNodeRecordsMockCycleWalkTests, SafeDIToolMockFileImportsTests: 266 tests in 7 suites passed on 5b3fa0a54 with 5 known issues, the same as on base.
compile checks on, 110 run, 18 skipped (128 executeSafeDIToolTest calls in those suites, 18 setting skipCompileVerification, counted from source; a parameterized one runs once per case).
- changed-line coverage: the new loop condition in RowPrelay ran in those suites; the MockHomes change only removes lines and keeps the guard, which ran.
- lint: `./CLI/lint.sh --check` clean (0 of 1006 files).
runs stopped: yes.
- slice: mocks mode only (one-mode rule: the change is on the mock records path). Debug tool; reader is the cut candidate 8fe7053a3.

=== CLAIM slice-mocks 2026-12-02T04:49Z ===
head: 5b3fa0a54660032fa09f57f10f269dc5a6a02bee
build: tool sha256 805b5968784a1955 built from 5b3fa0a54660032fa09f57f10f269dc5a6a02bee with uncommitted changes 6a2417d973a73954, recorded 2026-12-02T04:43Z
base: this checkout's HEAD 5b3fa0a54660032fa09f57f10f269dc5a6a02bee without lay-out-mocks.sh's edits
switches: the gate's mock switches, draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 178
approved: 1790 1+2=1790 11=534 24=373 30=292 41=88 39homes=83 21twovariants=61 21perfunction=61 21=61 1+2nested=16 11perscope=2
diff: 0 (not in --known: 0)
err: 0
refused: 32 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1968 of 2000
fault: 0
reader: the cut candidate 8fe7053a38fc5772377c14f48ed4e2385e2f47ab (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 8fe7053a38fc5772377c14f48ed4e2385e2f47ab)
verdict: CLEAN
note: accepted with every root on records: 98 of 178; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-pinreads/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM 412c8257cba31ad7 ===
