2.4.7 lift cost, re-offered on the 2.4.7 line 824c3c2fe: each mock world finds a type's configuration field arguments once per scope and construction (Entry lane). Supersedes a13ef12da.

sha: 8ca042c84210cbf8a2b202aa846452dd96c28301 (pushed, claude/project-thread-r9iqwa-lift-cost) = a13ef12da + merge of e0451a2e4 (clean) + bdd76c56a (re-pin) + merge of 824c3c2fe (clean).
change: as a13ef12da (449384717: k1i7tt's 3739f3ef2 and 79e6c6d3c + MockConfigurationFieldArgumentColumn, built only for mock generation). New: bdd76c56a re-pins SafeDIToolPerRootScalingTests' holdingWorldFacts from a measured run on the merge with e0451a2e4: callingPublicMock 729 -> 738, rootsSharingChainAndCallingPublicMock 738 -> 747. The column holds one list index per declaration in each mock world, which columnElementCount counts. The two other per-root pins and every other step are unchanged.
suites: on the merged head, compile checks on, 493 run, 0 skipped: 'SafeDIToolMockRootLoopWork|SafeDIToolNodeRecordsPublicMock|SafeDIToolTypeFacts|SafeDIToolNodeRecordsMock|SafeDIToolPerRootScaling|SafeDIToolSeamGenerationWork', 493 tests in 32 suites pass. Lint clean. (After the line merge the seam work suite crashed in GenerationWork.Step.rawValue from stale objects; it passes after removing SafeDICore.build, SafeDICore-tool.build, SafeDIToolSeamTests-tool.build and SafeDIPackageTests.xctest.)
slice (hand-back, one mode: mocks), debug tool by build-tool.sh, ON = 8ca042c84 with lay-out-mocks.sh's edits, OFF = 8ca042c84 unpatched:
=== CLAIM slice-mocks 2026-12-02T03:00Z ===
head: 8ca042c84210cbf8a2b202aa846452dd96c28301
build: tool sha256 d177c25288adf15a built from 8ca042c84210cbf8a2b202aa846452dd96c28301 with uncommitted changes 4903c3ee14039e13, recorded 2026-12-02T02:54Z
base: this checkout's HEAD 8ca042c84210cbf8a2b202aa846452dd96c28301 without lay-out-mocks.sh's edits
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
reader: claude/project-thread-7m497r-247 at 824c3c2fe96fe5c010d00dc669de10b87c907abe
verdict: CLEAN
note: accepted with every root on records: 98 of 178; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wlift/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM ecf99f3103b6268c ===
reds: none.
verify-touched lists: (base 824c3c2fe) --filter '^SafeDIToolTests\.', '^SafeDIToolDependencyTreeTests\.', '^SafeDIToolMockTests\.', '^SafeDIToolSeamTests\.', '^SafeDIToolFuzzerTests\.', '^SafeDIGeneratorPluginTests\.' (Sources/SafeDICore changed).
suites run: the six filters above under "suites" (493 tests, 32 suites). The rest of the list is left for the Mac batch (hand-back budget rule, 16:00Z).
timing (Feat M, Linux, best of 3, same bytes as 2.4.5, switches on, measured on 449384717): 40 places 0.99x; 160 places 1.12-1.17x (was 1.33x); 320 places 1.25x (was 1.50x); 640 places 1.13x (was 1.93x).
waits on: the integrator's 2.4.7 cut; the Mac batch's full mocks slice.
fails on: generate_asksConfigurationFieldArgumentsOncePerType_whenPublicMockHoldsManyPlaces fails with the column reverted (560 asks at 16 places against the 2x bar).
bytes: slice above, DIFF 0. Production text, seam signatures and .safedi files are unchanged.
changed-line coverage: 0 unexecuted (Scripts/changed-line-coverage.sh --first, run on a13ef12da against e838018e2; the Sources diff of 8ca042c84 against 824c3c2fe has the same added and removed lines, checked by diffing the two diffs)
census: the 11 census rows stay with the switch PR (lead's ruling 12-01 23:58Z).
match-the-tree debt: 47 (per-type place facts, the remaining cost)
runs stopped: yes
rooted sites: 73 on head, 73 on base (base 824c3c2fe); stores of their own 24 and 24
base: 824c3c2fe96fe5c010d00dc669de10b87c907abe, 0 min behind claude/project-thread-7m497r-247
