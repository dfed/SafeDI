# Rings hand-back: compare an output with the bytes to write a chunk at a time

head: c7c4ac0209b928b6dfc35181a0e8a6e219b9fb18 (offered 01:40Z)
branch: claude/rings-stream-compare (pushed): 4500d8c99e970f6db6fde04d87f2971697298a48 (change and tests), 130cd73f8c2241daac3ba8cd3a0d3d26290e43d8 (waiver), format commit c7c4ac020, on the 2.4.6 line head 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca.
for: the 2.4.6 switch head (M80 trace item 3, coordinator 01:00Z)
what: `Data.writeIfChanged(toPath:atomically:)` read the whole existing output into memory to compare it with the bytes about to be written, so a module's generated file was held twice at the end of `generate` (two 4.3 MB buffers on M80 App, in every build). It now reads the file 64 KiB at a time through a `FileHandle` and stops at the first difference. Whether a file is rewritten is unchanged: same bytes leave it untouched, any difference rewrites it. It adds one loop over the file's chunks, linear in the output it already writes.

## Expected effect
- About 4.3 MB off the end-of-run peak on M80 App (the resource lead's trace, last ~9 MB in both builds). Asked: one stamped M80 run against 35c9ecb2a.

## Tests
- `WriteIfChangedTests` (new): same bytes over several chunks left untouched (modification date kept); same size with a different last byte, a longer file, and a shorter file are each rewritten. The existing writes test in `SafeDIToolModuleInfoViewTests` covers a missing file and an unchanged rerun.
- These tests pass on the old code too: they pin behavior, not the memory saved. The saving is the Mac measure.

## Checks
base: 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca, 0 min behind claude/project-thread-7m497r (the line head at 01:40Z).
rooted sites: 73 on head, 73 on base; stores of their own: 24 on head, 24 on base, on the generation path (5 and 5 in observation and report files).
match-the-tree debt: none (no generator code; SafeDIToolLibrary's output write only).
verify-touched lists: every SafeDITool test target (SafeDIToolTests, SafeDIToolDependencyTreeTests, SafeDIToolMockTests, SafeDIToolSeamTests, SafeDIToolFuzzerTests, SafeDIGeneratorPluginTests), because any change under Sources/SafeDIToolLibrary lists them all. That is the full suite, which goes to the Mac batch, not a lane.
suites run: WriteIfChangedTests, SafeDIToolModuleInfoViewTests, SourceRuleTests, SafeDIToolGenerateSkipTests, SafeDIToolCombinedOutput* (first run on 4500d8c99 with compile checks off, 196 tests: one failure, SourceRuleTests' outsideRead on the new FileHandle read, fixed by the waiver in 130cd73f8); then the same 196 tests in 6 suites on c7c4ac020 with compile checks on, all passed.
compile checks on, 16 run, 0 skipped (the executeSafeDIToolTest calls of SafeDIToolCombinedOutputTests (14) and SafeDIToolModuleInfoViewTests (2) that do not set skipCompileVerification, counted from source; a parameterized one runs once per case).
- lint: `./CLI/lint.sh --check` clean on c7c4ac020.
runs stopped: yes.
- slice: production mode only (one-mode rule: SafeDIToolLibrary code both modes run). Debug tool via build-tool.sh; reader is the cut candidate 35c9ecb2a.

=== CLAIM slice-production 2026-12-02T01:26Z ===
head: c7c4ac0209b928b6dfc35181a0e8a6e219b9fb18
build: tool sha256 d3b7ef650f821e04 built from c7c4ac0209b928b6dfc35181a0e8a6e219b9fb18, recorded 2026-12-02T01:24Z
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
reader: the cut candidate 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 35c9ecb2a32138cf78d3ea89eba2e3343bb77dca)
verdict: CLEAN
note: accepted with every root on records: 909 of 1654; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-stream/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM c80e252703e4391a ===
