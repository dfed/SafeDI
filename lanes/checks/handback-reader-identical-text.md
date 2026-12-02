# Hand-back: mock reader reads byte-identical text as equal (2026-12-02T01:28Z)

Head: claude/project-thread-dab9up-e42-e20 at d02b572abf9827ba6076fc98b7d220d8cb901b0c, one commit on a1931267658e8bbe4b1749ca1002550f8e71e558. Reader only (Scripts/).

Emission's false positive (2.4.7 gen3 seeds 10, 13 and 60): the 1+2 rewrite moves a fill body the mock hoists on the records' side only, so a byte-identical pair read 'line 56 differs after rewrite (entries: 1+2, 30)'. compare() now returns equal for identical texts before any rewrite. Fixture identical-fill-body (emission's AppHub file), with two must-differ edits (records side, walk side). The self-test exits 0.

```
=== CLAIM slice-mocks 2026-12-02T01:27Z ===
head: d02b572abf9827ba6076fc98b7d220d8cb901b0c
build: tool sha256 888a01fda7ae9788 built from d02b572abf9827ba6076fc98b7d220d8cb901b0c with uncommitted changes 7876d500ecfe6256, recorded 2026-12-02T00:45Z
base: this checkout's HEAD d02b572abf9827ba6076fc98b7d220d8cb901b0c without lay-out-mocks.sh's edits
switches: the gate's mock switches, draws v
seeds: 0...4999
expected: 10000
judged: 10000
same: 842
approved: 8986 1+2=8986 11=2657 24=1853 30=1522 41=414 39homes=391 21twovariants=275 21perfunction=275 21=275 1+2nested=42 11perscope=39
diff: 0 (not in --known: 0)
err: 0
refused: 172 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 9828 of 10000
fault: 0
reader: THE CHECKOUT'S OWN (SLICE_READER=checkout): this read does not count for a hand-back
verdict: CLEAN
note: accepted with every root on records: 413 of 842; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-m74/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM b2789dae6d5d9d17 ===
```
