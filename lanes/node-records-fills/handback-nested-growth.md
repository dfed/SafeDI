# Hand-back: nested-fill growth (2.4.6 switch blocker, SeamGenerationWork:237)

- sha: 5790b8f3683a84cb424388a533d1035b21b40f78 on claude/project-thread-1vvbhl-nested-growth: 6045e9c83 (step), 6fdb7955b (CPU folds), 8acb542b6 (fuzzer draw), merged with candidate 0a08e91d8.
- base: candidate 0a08e91d824aa4f2f1410ffb4a784bca599a7f81 (board/byte-reader-candidate.txt).
- change 1, the counted step: records' filled call held each nested fill's laid-out code, so RootFunctionHoisting re-read every level below at each call around it. Records now list the root functions a fill's code and a filled call's statements hold (`rootFunctionNamesOfCode`, the alias's `calledRootFunctionNames`), as the tree's seam-call records do. The :237 test on mocks-on-146 now gives [425, 897, 1841], where it gave [653, 2409, 9185] (the tree gives [500, 1044, 2132]).
- change 2, the CPU: whether the trees beneath a call's fills hold a re-entering call is one walk up per world (`FilledCallRecordsMemo.treeHoldsReenteringCall`). `labelsBuiltByFills` indexes each label's readers in its one walk, and stops the walk up once they are covered.
- times: App generate, release builds in this container, pass-growth's shape, in seconds. Depth 32: off 0.06, before 0.06, fixed 0.06. Depth 64: 0.08, 0.14, 0.09. Depth 128: 0.22, 0.53, 0.32. Depth 256: 1.15, 3.21, 1.68. App's bytes are identical across all three tools at every depth. From 128 to 256, the fixed build grows like off (5.3x against 5.2x); it is still 1.46x off at 256, mostly labelsBuiltByFills, which is still a walk per fill.
- tests: growth row `generate_findsRootFunctionsInWorkLinearInDepth_whenRecordsLayOutFillsThatNestDeep`, with records laying out the fills at depths 32, 64 and 128, pins [1841, 3729, 7505]. Fuzzer draw `nestedCallChain`: 7 to 10 seam calls, each in a fill of the call around it. The seam corpus hashes and pins move with it, and a CI corpus run was asked for.
- suites: handback-suites.py: 2181 tests in 90 suites passed (110 known issues). CI line: claude/project-thread-1vvbhl-nested-growth at 5790b8f3683a84cb424388a533d1035b21b40f78 | verify.yml, whole | no filter | the rest of the touched suites of this hand-back. The fuzzer suites were not run here; they are left to the corpora.
- for checks: once this merges, the :237 expectation on mocks-on-146 becomes [425, 897, 1841].
- reds: none. Waits on: the seam corpus run for the draw's pins.

```
=== CLAIM slice-production 2026-12-02T07:12Z ===
head: 5790b8f3683a84cb424388a533d1035b21b40f78
build: tool sha256 19df6333d4d2e605 built from 5790b8f3683a84cb424388a533d1035b21b40f78, recorded 2026-12-02T07:10Z
base: 2.4.5 built from source
switches: none (production), draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 1654
approved: 336 52=234 28=46 56=40 69=32
diff: 0 (not in --known: 0)
err: 0
refused: 10 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1990 of 2000
fault: 0
reader: the cut candidate 0a08e91d824aa4f2f1410ffb4a784bca599a7f81 (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 0a08e91d824aa4f2f1410ffb4a784bca599a7f81)
verdict: CLEAN
note: accepted with every root on records: 909 of 1654; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/d4b46098-f8ba-593c-b836-8dabd543da09/scratchpad/wt/defa/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM e100cf225115ae7a ===
```
