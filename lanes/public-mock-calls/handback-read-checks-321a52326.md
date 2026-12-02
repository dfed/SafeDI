Row 47 step 1: a laid-out body's reads checked once per class and statement, each declaration's type spelled once (Entry lane; lead's go 12-02 14:30Z, (a) then (b) 15:39Z)

sha: 321a52326a4f3366fe47b6d26356b1d8c7ce8aab (pushed, claude/project-thread-r9iqwa-row47) = 7b370ba8272ac5065b73cdb5b4b27007d1517e64 merged with line head 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333 (clean; the merge adds only the line's commits); 7b370ba82 = 47e2eec20 + lint 626bcff9c on line 8e8aaf0cf, merged with the 2.4.7 line 5b47dd77b (clean).
change: TypeKeyLayout's read check (TypeKeyBody+Checking.swift). (1) Whether each read is nil at every member of its class is asked once per class and statement, reading each member's statement once for all its reads (readsNilAtEveryMember, argumentsNilAtEveryMember), where it was asked per read, copying the member's statement record each time. (2) The members' statements are no longer read through a lazy sequence that captured, and so copied, the whole layout per read. (3) A text place's reads spell each declaration's type once per check (TypeSpellings), where each read copied the declaring statement again. Same answers: the checks and their order are unchanged.
why: M80 Feat with public mock places laid out spent 200M instructions in everyReadChecks at 160 places (holes axis, callgrind, release -Osize, ship set + laysOutPublicMockPlaces on).
timing (callgrind, M80 Feat, same Feat output at each T): places on 856.3M -> 825.6M at T80, 2,591.7M -> 2,454.7M at T160; everyReadChecks 200M -> 50M at T160. Places on against places off on this code: T80 825.6M / 779.3M = 1.059x (was 1.11x); T160 2,454.7M / 2,309.4M = 1.063x. Places stay off (lead): the rest is the records' layout run on top of the walk, step (b).
suites: on the merged head, compile checks on, 618 run, 0 skipped: 'SafeDIToolNodeRecords|SafeDIToolMockRootLoopWork|SafeDIToolPerRootScaling|SafeDIToolTypeKey|SafeDIToolSeamGenerationWork', 618 tests in 41 suites pass. Lint clean.
re-pinned: SafeDIToolTypeKeyViewTests.generate_checksEachReadAtEveryMemberOncePerClass_whenScreensOpenEachOtherAtTwoSizes, checkingReadsAtEveryMember 766 / 11,047 -> 152 / 2,127 (measured; the step's unit is unchanged, members read per call; fewer calls).
slice (hand-back, one mode: mocks), debug tool by build-tool.sh, ON = 7b370ba82 with lay-out-mocks.sh all, OFF = 2.4.5; --known board/byte-graphs/known-mocks-v-e743851b4.txt (the line's 37 known graphs, per board/notice-1202-1325):
=== CLAIM slice-mocks 2026-12-02T16:50Z ===
head: 321a52326a4f3366fe47b6d26356b1d8c7ce8aab (slice, verify-touched and coverage below ran on 7b370ba82; the integrator accepted them for the merged head)
build: tool sha256 8f7d306d1cbfcf03 built from 7b370ba8272ac5065b73cdb5b4b27007d1517e64, recorded 2026-12-02T16:40Z
base: 2.4.5 built from source
switches: the gate's mock switches, draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 150
approved: 1781 1+2=1747 11=521 24=342 30=263 production-52=228 1+2nested=214 production-42=202 41=86 39homes=75 21twovariants=61 21perfunction=61 21=61 production-28=46 production-56=33 production-69=4 42=2 11perscope=2
diff: 37 (not in --known: 0)
err: 0
refused: 32 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1968 of 2000
fault: 0
reader: claude/project-thread-7m497r-247 at 5b47dd77b11741918e619c0ec4b75a45c2404083
verdict: CLEAN
note: accepted with every root on records: 87 of 150; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wlift/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM d2e006e12f381fbc ===
reds: none (the 37 differing graphs are all in the known list; the same 37 differ without my change, per the notice).
verify-touched lists: (base 5b47dd77b) --filter '^SafeDIToolTests\.', '^SafeDIToolDependencyTreeTests\.', '^SafeDIToolMockTests\.', '^SafeDIToolSeamTests\.', '^SafeDIToolFuzzerTests\.', '^SafeDIGeneratorPluginTests\.' (Sources/SafeDICore changed).
suites run: the five filters under "suites" (618 tests, 41 suites). The rest of the list is left for the Mac batch (hand-back budget rule).
waits on: the integrator's 2.4.7 cut; the Mac batch's full mocks slice.
fails on: generate_checksEachReadAtEveryMemberOncePerClass_whenScreensOpenEachOtherAtTwoSizes fails with the change reverted (it reads 766 / 11,047 there, run on 8e8aaf0cf's TypeKeyBody+Checking.swift).
bytes: slice above, no DIFF outside the known list. Production text, seam signatures and .safedi files are unchanged.
changed-line coverage: 0 unexecuted (Scripts/changed-line-coverage.sh --no-rest 5b47dd77b on the merged head; the touched suites above left 7 lines, all TypeKeyBody+Checking.swift's .function case (a loop member's __safeDI_<label>_received function); --first 'SafeDIToolNodeRecordsMockLoopTests|SafeDIToolMockReceivedBuilderCycleTests|SafeDIToolMockKindsLoopValueTests|SafeDIToolPerTypePlanShapesTests|SafeDIToolNodeRecordsTests|SafeDIToolSeamReceivedBuilderCycleTests|SafeDIToolNodeRecordsPublicMockLoopTests|SafeDIToolTypeKeyViewTests', 279 tests in 8 suites pass, executes every changed line).
match-the-tree debt: 47 (this is its first step; the rest is (b), the walk not writing what the records lay out)
runs stopped: yes
rooted sites: 73 on head, 73 on base (base 5b47dd77b); stores of their own 24 and 24
base: 5b47dd77b11741918e619c0ec4b75a45c2404083, 0 min behind claude/project-thread-7m497r-247

## perf lines
peak memory: LPB-lifelike-chain-with-back-edges at 5: head 170.9 MB against main 159.3 MB = 1.072 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
peak memory: LPB-lifelike-chain-with-back-edges at 5: head 170.9 MB against line 174.6 MB = 0.978 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: LPB-lifelike-chain-with-back-edges at 5: head 47058.7 M against main 42197.3 M = 1.115 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: LPB-lifelike-chain-with-back-edges at 5: head 47058.7 M against line 47061.9 M = 1.000 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: LPB-lifelike-chain-with-back-edges at 5: head 109.4 MB against main 100.7 MB = 1.087 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: LPB-lifelike-chain-with-back-edges at 5: head 109.4 MB against line 108.9 MB = 1.005 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
peak memory: M80x80-calling-mocks: head 75.2 MB against main 62.5 MB = 1.203 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
peak memory: M80x80-calling-mocks: head 75.2 MB against line 74.4 MB = 1.010 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: M80x80-calling-mocks: head 5514.5 M against main 5769.0 M = 0.956 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: M80x80-calling-mocks: head 5514.5 M against line 5517.0 M = 1.000 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: M80x80-calling-mocks: head 20.3 MB against main 14.0 MB = 1.452 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: M80x80-calling-mocks: head 20.3 MB against line 19.5 MB = 1.043 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
peak memory: E24-public-mock: head 143.2 MB against main 141.1 MB = 1.015 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
peak memory: E24-public-mock: head 143.2 MB against line 142.3 MB = 1.006 (process peak with one arena, median of 3; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: E24-public-mock: head 20473.0 M against main 18144.2 M = 1.128 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
instructions: E24-public-mock: head 20473.0 M against line 20455.1 M = 1.001 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: E24-public-mock: head 87.8 MB against main 87.8 MB = 1.000 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)
heap peak: E24-public-mock: head 87.8 MB against line 87.8 MB = 1.000 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 M80x80-calling-mocks E24-public-mock)

head = 321a52326 with switches on via lay-out-mocks all; main = e160ab6ac; line = 22aad6a8f; all release, --static-swift-stdlib. Against the line: instructions 1.000, 1.000, 1.001; heap peak 1.005 (LPB), 1.043 (M80: 20.3 against 19.5 MB), 1.000 (E24). Against the line before (5b47dd77b) the same step measured M80 heap 1.001, so the 0.8 MB is how step 1 meets 22aad6a8f's module tables, not yet explained.

## M80 heap 1.043: re-measured (integrator's ask, 21:10Z)
Two more runs back to back, head 321a52326 against line 22aad6a8f, same static tools ("main" in these lines is the line tool):
heap peak: M80x80-calling-mocks: head 20.1 MB against line 20.3 MB = 0.990 (massif; run 1)
heap peak: M80x80-calling-mocks: head 20.1 MB against line 20.0 MB = 1.002 (massif; run 2)
instructions: M80x80-calling-mocks: head 5513.5 M against line 5518.5 M = 0.999; run 2 5515.3 M against 5515.9 M = 1.000 (callgrind)
The line's own M80 massif peak read 19.5, 20.3 and 20.0 MB across three runs, and the head's 20.3, 20.1 and 20.1, so the 1.043 was run-to-run spread in the line's measurement (the threaded generate's peak snapshot moves by about 0.8 MB), not this step.
