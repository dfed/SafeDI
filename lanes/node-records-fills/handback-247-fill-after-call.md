# Hand-back: a seam fill that reads a value its caller builds after the call keeps the tree (2.4.7 line)

- sha: 5be25ff99b53daa24f418a0561bf2867a20f3bca on claude/project-thread-1vvbhl-247-fill-after-call: the fix f7545deb849e005b8e41364d1305edf15f679ed8 (on 5b47dd77b), merged with the 2.4.7 line head 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333. The integrator's cut 29278194c already carries f7545deb8.
base: 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333, 0 min behind claude/project-thread-7m497r-247 (the head contains the line's head).
rooted sites: 73 on head, 73 on base (stores of their own: 24 on head, 24 on base; no RISE).
match-the-tree debt: none
verify-touched lists: every suite (`Sources/SafeDICore changed`): SafeDICoreTests, SafeDIMacrosTests, SafeDIToolTests, SafeDIToolDependencyTreeTests, SafeDIToolMockTests, SafeDIToolSeamTests, SafeDIToolFuzzerTests, SafeDIGeneratorPluginTests.
suites run: the three seam suites of the red (SafeDIToolSeamCallerArgumentFormTests and its two neighbours, 147 tests, census run, 0 failures) on f7545deb8; not the whole list. The lane container is serving the #1209 H1200 blocker; the integrator's cut gate (29278194c, which carries f7545deb8) runs every suite.
compile checks on, 0 run, 147 skipped (the census run skips compiles; the change keeps a tree, whose text is unchanged, and adds no generated text).
runs stopped: yes
- the red: `SafeDIToolSeamCallerArgumentFormTests.generate_handsNilToFillReadingWrapperOnlyIfAvailable_whenCallerDeclaresValueThatAnotherFillTakesAfterSeam` on line head 5b47dd77b. The line's onlyIfAvailable lift let records lay out a seam-world root whose fill reads a caller's value that the caller builds after the seam call (the tree's sibling order builds it before). `FillCallerSources.readsAboveRoot` already refused such a read for public mock calls; seam calls never asked it.
- change: `FilledCallRecords.of` (`NodeRecords+FilledCall.swift`) refuses `.fill` when any fill reads a caller's value that `readsAboveRoot` refuses (built after the call, or answered by no declaration above it). One guard, no new code path; the root keeps the tree, whose text is 2.4.5's.
- #1209: not affected (the root is refused `onlyIfAvailable` there; the test passes 13/13 on #1209).
- tests: the only root whose refusal changed in the census is the red one, now `fill`; the added line runs in that test. Lint clean.
- reds: none. Waits on: the full production slice (queued, board/full-slice-queue.tsv).
match-the-tree debt: none added (this keeps a tree for a shape records spell wrong; it is covered by the seam-world fill rows).
- slice: production hand-back slice with `--known /mnt/project-files/board/byte-graphs/known-production-v-e743851b4.txt`.

## Perf (static release tools, valgrind; `python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<5be25ff99 tool> main=<e160ab6ac tool> line=<22aad6a8f tool> -- LPB:5 E24-fill E24-seam`)

peak memory: LPB-lifelike-chain-with-back-edges at 5: head 169.3 MB against main 155.1 MB = 1.092 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
peak memory: LPB-lifelike-chain-with-back-edges at 5: head 169.3 MB against line 168.9 MB = 1.002 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: LPB-lifelike-chain-with-back-edges at 5: head 47059.2 M against main 42198.2 M = 1.115 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: LPB-lifelike-chain-with-back-edges at 5: head 47059.2 M against line 47058.7 M = 1.000 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: LPB-lifelike-chain-with-back-edges at 5: head 109.4 MB against main 100.7 MB = 1.087 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: LPB-lifelike-chain-with-back-edges at 5: head 109.4 MB against line 107.4 MB = 1.019 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
peak memory: E24-fill: head 233.7 MB against main 230.1 MB = 1.016 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
peak memory: E24-fill: head 233.7 MB against line 233.8 MB = 1.000 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: E24-fill: head 19848.6 M against main 18908.4 M = 1.050 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: E24-fill: head 19848.6 M against line 19828.0 M = 1.001 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: E24-fill: head 182.5 MB against main 182.5 MB = 1.000 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: E24-fill: head 182.5 MB against line 182.5 MB = 1.000 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
peak memory: E24-seam: head 133.5 MB against main 130.2 MB = 1.025 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
peak memory: E24-seam: head 133.5 MB against line 133.9 MB = 0.997 (process peak with one arena, median of 5; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: E24-seam: head 10509.0 M against main 10152.2 M = 1.035 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
instructions: E24-seam: head 10509.0 M against line 10507.8 M = 1.000 (callgrind; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: E24-seam: head 86.9 MB against main 87.3 MB = 0.996 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)
heap peak: E24-seam: head 86.9 MB against line 86.9 MB = 1.000 (massif; python3 -I /mnt/project-files/productivity/tools/shape-cost.py head=<head tool> main=<main tool> line=<line tool> -- LPB:5 E24-fill E24-seam)

```
=== CLAIM slice-production 2026-12-02T20:26Z ===
head: 5be25ff99b53daa24f418a0561bf2867a20f3bca
build: tool sha256 cc9d4a99d7939bd4 built from 5be25ff99b53daa24f418a0561bf2867a20f3bca, recorded 2026-12-02T20:23Z
base: 2.4.5 built from source
switches: none added (production); HEAD's committed defaults on: laysOutMockRoots,recordsFilledCalls,sharesMockWorldsInProduction,writesHomes, draws v
seeds: 0...1499
expected: 3000
judged: 3000
same: 2470
approved: 512 52=358 28=82 56=54 69=43
diff: 0 (not in --known: 0)
err: 0
refused: 18 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 2982 of 3000
fault: 0
reader: claude/project-thread-7m497r-247 at 22aad6a8f64bd8b0924ad9e67dbbca4a0ef32333
verdict: CLEAN
note: accepted with every root on records: 1333 of 2470; gate scripts claude/targeted-byte-runs at 250b0e5a7c4fd5e893640ae5bbe8b4739836d942; on tool /tmp/claude-0/-home-user/d4b46098-f8ba-593c-b836-8dabd543da09/scratchpad/wt/after/.build/x86_64-unknown-linux-gnu/release/SafeDITool (release build); hand-back slice
=== END CLAIM 706346911ea6f9e5 ===
```
