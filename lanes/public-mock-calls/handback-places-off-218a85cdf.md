Public mock places laid out only where a test asks, on the 2.4.7 line until debt row 47 (Entry lane; lead ruling 12-02 ~03:40Z)

sha: 218a85cdf332019be613ae8f80d22a6cea83c67a (pushed, claude/project-thread-r9iqwa-lift-cost) = f6a2ef199 merged with the 2.4.7 line a48494d2d (which already holds lift cost 8ca042c84) and 79d815279 (CI and generate-time-check only); both merges clean.
change: f6a2ef199. NodeRecordsObservation.laysOutPublicMockPlaces defaults to false, so a public mock root that holds a place keeps the walk's body, as on the 2.4.6 line. The lift's tests bind it on: the six SafeDIToolNodeRecordsPublicMockRootTests already did; mock_buildsTheWalksValues_whenLoopOfBuildersInsidePublicMocksFillIsOverriddenOnEveryLap and generate_asksConfigurationFieldArgumentsOncePerType_whenPublicMockHoldsManyPlaces now do. Doc comments of the switch and of NodeRecords+PublicMockRoot say it turns on with debt row 47.
why: M80 Feat callgrind (release -Osize, ship set, run-point.sh m80 80 80, same Feat output c8a928386eab0ace in all): 2.4.6 cut 33773fafe 769.8M; line 0b0f50871 953.4M (1.24x); lift cost 8ca042c84 855.9M (1.11x); 8ca042c84 with this switch off 770.7M (1.001x).
suites: on b91383a5c (the merge with a48494d2d; 79d815279 changes no Swift), compile checks on, 497 run, 0 skipped: 'SafeDIToolMockRootLoopWork|SafeDIToolNodeRecordsPublicMock|SafeDIToolPerRootScaling|SafeDIToolNodeRecordsMock|SafeDIToolTypeFacts|SafeDIToolSeamGenerationWork', 497 tests in 32 suites pass with 1 known issue (the line's generate_holdsReadColumnsOncePerDeclaration_whenRootsSharingChainOfDeclarationsGrow, withKnownIssue on the line). Lint clean.
slice (hand-back, one mode: mocks), debug tool by build-tool.sh, ON = 218a85cdf with lay-out-mocks.sh's edits, OFF = 218a85cdf unpatched:
=== CLAIM slice-mocks 2026-12-02T04:24Z ===
head: 218a85cdf332019be613ae8f80d22a6cea83c67a
build: tool sha256 d4da6032b34ae03d built from 218a85cdf332019be613ae8f80d22a6cea83c67a with uncommitted changes 985de057f3c15aa5, recorded 2026-12-02T04:20Z
base: this checkout's HEAD 218a85cdf332019be613ae8f80d22a6cea83c67a without lay-out-mocks.sh's edits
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
reader: claude/project-thread-7m497r-247 at 79d8152794c68df9e0729a95c34f253ceb65ccf4
verdict: CLEAN
note: accepted with every root on records: 98 of 178; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wlift/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM 600e414927cc48c8 ===
reds: none.
verify-touched lists: (base 79d815279) --filter '^SafeDIToolTests\.', '^SafeDIToolDependencyTreeTests\.', '^SafeDIToolMockTests\.', '^SafeDIToolSeamTests\.', '^SafeDIToolFuzzerTests\.', '^SafeDIGeneratorPluginTests\.' (Sources/SafeDICore changed).
suites run: the six filters under "suites" (497 tests, 32 suites). The rest of the list is left for the Mac batch (hand-back budget rule, 16:00Z).
switch off: the default now. M80 Feat 770.7M instructions, 1.001x the 2.4.6 cut; a public mock root that holds a place keeps the walk's body.
switch on: the lift as on the line before this change, 855.9M on M80 Feat (1.11x). The lift's tests bind it on.
waits on: the integrator's 2.4.7 cut; the Mac batch's full mocks slice.
fails on: not run with a binding removed. The loop test expects Inner laid out (true), which only the binding gives now; the six public mock root tests expect the layout, as they did on 2.4.6 with the switch off (6a57dd645).
bytes: slice above, DIFF 0. Production text, seam signatures and .safedi files are unchanged.
changed-line coverage: 0 unexecuted (Scripts/changed-line-coverage.sh --first SafeDIToolNodeRecordsPublicMockRoot|SafeDIToolNodeRecordsPublicMockLoop, base 79d815279: 29 tests execute every changed line)
match-the-tree debt: 47 (turns the switch on; a deletion blocker per the lead)
runs stopped: yes
rooted sites: 73 on head, 73 on base
base: 79d8152794c68df9e0729a95c34f253ceb65ccf4, 0 min behind claude/project-thread-7m497r-247
