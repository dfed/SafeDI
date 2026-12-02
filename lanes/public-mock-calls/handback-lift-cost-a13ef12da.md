2.4.7 lift cost: each mock world finds a type's configuration field arguments once per scope and construction (Entry lane; lead restaffing 12-01 22:24Z)

sha: a13ef12da1f973d2cf91ecc5a661113f3f210b8f (pushed, claude/project-thread-r9iqwa-lift-cost) = 449384717fe1a7ecd48fc16992eaf8859edc4ed4 merged with the 2.4.7 line e838018e2 (three conflicts resolved by hand: MockWorldsRows keeps only the new forwarder, the loop-work test file keeps the new test, SeamGenerationWork tests take the line's).
change: 449384717 = k1i7tt's 3739f3ef2 and 79e6c6d3c (cherry-picked) + MockConfigurationFieldArgumentColumn in TypeFactsGraph, built only for mock generation. A hole or alias leaf shares its declaring scope, so before this each place asked its type's whole initializer argument list again (places x arguments). Now NodeRecords.mockConfigurationFieldArguments(of:in:) reads the world's column, one list per (scope, construction). Production graphs build no column.
suites: on the merged head, the touched suites (SafeDIToolMockRootLoopWorkTests, SafeDIToolSeamGenerationWorkTests, the NodeRecords and public mock suites): 487 tests in 31 suites pass; compile checks on, 487 run, 0 skipped. Lint clean.
slice (hand-back, one mode: mocks, since the change runs only in mock worlds), debug tool by build-tool.sh, ON = a13ef12da with lay-out-mocks.sh's edits, OFF = a13ef12da unpatched:
=== CLAIM slice-mocks 2026-12-02T00:57Z ===
head: a13ef12da1f973d2cf91ecc5a661113f3f210b8f
build: tool sha256 99fc89b2efa09a26 built from a13ef12da1f973d2cf91ecc5a661113f3f210b8f with uncommitted changes 4903c3ee14039e13, recorded 2026-12-02T00:53Z
base: this checkout's HEAD a13ef12da1f973d2cf91ecc5a661113f3f210b8f without lay-out-mocks.sh's edits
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
reader: claude/project-thread-7m497r-247 at e838018e20611db78321d9377574f40398eff8f2
verdict: CLEAN
note: accepted with every root on records: 98 of 178; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wlift/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM 3b21195b430daab2 ===
reds: none.
verify-touched lists: (base e838018e2) --filter '^SafeDIToolTests\.', '^SafeDIToolDependencyTreeTests\.', '^SafeDIToolMockTests\.', '^SafeDIToolSeamTests\.', '^SafeDIToolFuzzerTests\.', '^SafeDIGeneratorPluginTests\.' (Sources/SafeDICore changed).
suites run: 'SafeDIToolMockRootLoopWork|SafeDIToolNodeRecordsPublicMock|SafeDIToolTypeFacts|SafeDIToolSeamGenerationWork|SafeDIToolNodeRecordsMock' (487 tests, 31 suites). The rest of the list is left for the Mac batch (hand-back budget rule, 16:00Z).
timing (Feat M, Linux, best of 3, same bytes as 2.4.5, switches on): 40 places 0.99x; 160 places 1.12-1.17x (was 1.33x); 320 places 1.25x (was 1.50x); 640 places 1.13x (was 1.93x). The gap no longer grows with places. What is left is the records layout on top of the tree public mocks still build: row 47's per-type place facts.
waits on: the integrator's 2.4.7 cut; the Mac batch's full mocks slice.
fails on: generate_asksConfigurationFieldArgumentsOncePerType_whenPublicMockHoldsManyPlaces fails with the column reverted (asks grow with places squared: 560 at 16 places, against the bar of 2x the 8-place count).
bytes: slice above, DIFF 0. Production text, seam signatures and .safedi files are unchanged (the column is not built for production).
census: the 11 census rows stay with the switch PR (lead's ruling 12-01 23:58Z).
match-the-tree debt: 47 (per-type place facts, the remaining cost)
runs stopped: yes
rooted sites: 73 on head, 73 on base (base e838018e2); stores of their own 24 and 24
base: e838018e20611db78321d9377574f40398eff8f2, 0 min behind claude/project-thread-7m497r-247
changed-line coverage: 0 unexecuted (Scripts/changed-line-coverage.sh --first, base e838018e2: the 3 touched suites, 59 tests, execute every changed line)
