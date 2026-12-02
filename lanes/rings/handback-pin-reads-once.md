# Rings hand-back: read a type's mock root pin reads once per scope record

head: a3420545c5851554c31c6dc62c191c42eadb3647 (offered 03:45Z)
branch: claude/rings-pin-reads-once (pushed), one commit on the 2.4.6 line head 1501590a7e31ad998e106e6604472445511483d8.
for: the 2.4.6 switch head (coordinator 02:10Z: LPB n5 spends +195M instructions over 2.4.4 in declaredLabelsAndReceivesFromAbove; fix by 6 AM PT Wednesday, or 2.4.7)
what: `TypeFactsMockRootPins.init` called `DependencyTreeGenerator.mockRootPinReads(of:)` for every non-leaf node of every mock world, and each call walked the type's dependencies again (`declaredLabelsAndReceivesFromAbove`) and interned a `Set<Property>` per required receive. The reads depend only on the scope's instantiable and public mock call, so `ScopeRecord` now computes them once when its map freezes (`DependencyTreeGenerator.MockRootPinReads`, structs, no labeled tuples), and the pins, `MockWorldsPinColumns`, `MockWorldsTable`, `NodeRecords+OnlyIfAvailable` and `NearestDeclarations.recordRequiredReceives(of:)` read the record. The pins also intern only the required read sets of labels that some receive only if available of the world reads, the only labels that can be pinned (`pinnableLabels` is drawn from them), so a world with none interns nothing. No new loop: the work moves from per world node to once per scope of a frozen map, linear in the scopes.

## Measured (callgrind, LPB n5, release -g static, ship switches, against cut 33773fafe built the same way)
- F3: total 8,822,702,188 -> 8,777,242,410 (-45.5M, -0.52%). `rootLevelReceives` (the pins) 63.5M -> 8.5M; `MockWorldsTable.exclusions` 22.5M -> 13.4M; `ScopeRecord.init(freezing:)` 83.8M -> 104.5M (+20.7M, the reads now made at freeze).
- F1: total 5,887,318,837 -> 5,851,352,921 (-36.0M, -0.61%). Pins 47.1M -> 6.1M; freeze 44.0M -> 54.6M.
- Generated files and .safedi byte-identical with the cut tool on all 7 modules (Core, F0-F4, App).
- Scaling 5 -> 10 layers (LPB10, cut tool): `declaredLabelsAndReceivesFromAbove` stays flat per module, 30.0M at F3 and 32.6M at F8; F3 is 8.82G in both LPB5 and LPB10, F8 is 18.14G. This cost does not grow faster than linear and does not drive LPB's per-layer growth.

## Checks
base: 1501590a7e31ad998e106e6604472445511483d8, 0 min behind claude/project-thread-7m497r (the line head at 03:40Z).
rooted sites: 73 on head, 73 on base; stores of their own: 24 on head, 24 on base, on the generation path (5 and 5 in observation and report files).
match-the-tree debt: none (no tree or records behavior changes; the same reads, computed once).
verify-touched lists: every test target (SafeDICoreTests, SafeDIMacrosTests, SafeDIToolTests, SafeDIToolDependencyTreeTests, SafeDIToolMockTests, SafeDIToolSeamTests, SafeDIToolFuzzerTests, SafeDIGeneratorPluginTests), because any change under Sources/SafeDICore lists them all. That is the full suite, which goes to the Mac batch, not a lane.
suites run: SafeDIToolMockPassedNilByPlaceTests, SafeDIToolMockHiddenLabelTests, SafeDIToolMockWorldSharingTests, SafeDIToolMockWorldsRowsTests, SafeDIToolMockTreeNamesWorldTests, SafeDIToolCallingMockOnlyIfAvailableOverrideTests, SafeDIToolMockKnownRightValueTests, SafeDIToolMockConstructionMemoTests, SafeDIToolNodeRecordsMockOverrideNotParentFieldTests, SafeDIToolCallingMockBuiltWhenNilPromotionTests, SourceRuleTests on a3420545c: 405 tests in 11 suites passed (2 known issues, the withKnownIssue cases of generate_reportsCleanLoweringApart_whenOracleDropsCleanLoweringsCode).
compile checks on, 189 run, 0 skipped (the executeSafeDIToolTest calls of those suites, counted from source; 12 more opt out in source with skipCompileVerification).
- lint: `./CLI/lint.sh --check` clean on a3420545c (0/1006 files).
runs stopped: yes.
- slice: mocks mode only (the changed behavior is behind the mock switches: the pins, pin columns and mock worlds' table run only there). Debug tool via build-tool.sh with lay-out-mocks.sh's edits; off tool this head unpatched.

full slice asked | a3420545c5851554c31c6dc62c191c42eadb3647 | mocks | claude/rings-pin-reads-once

=== CLAIM slice-mocks 2026-12-02T03:38Z ===
head: a3420545c5851554c31c6dc62c191c42eadb3647
build: tool sha256 f7410c00b8558808 built from a3420545c5851554c31c6dc62c191c42eadb3647 with uncommitted changes 6a2417d973a73954, recorded 2026-12-02T03:32Z
base: this checkout's HEAD a3420545c5851554c31c6dc62c191c42eadb3647 without lay-out-mocks.sh's edits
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
reader: the cut candidate 1501590a7e31ad998e106e6604472445511483d8 (board/byte-reader-candidate.txt, on claude/project-thread-7m497r at 1501590a7e31ad998e106e6604472445511483d8)
verdict: CLEAN
note: accepted with every root on records: 98 of 178; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /home/user/wt-pinreads/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice; the checkout has uncommitted changes under Sources or Plugins (lay-out-mocks.sh's edits are such changes)
=== END CLAIM 08d104a59d0c9b20 ===
