# Hand-back: seam seed 757 wrong value (R190c), 12-09

**Head:** cd0cb5a67cdd584937f2205977e768a8a7aaf9fe on claude/project-thread-nf6p5e-seam757 (one commit on line 8ffb87551).

**Red:** seam corpus seed 757 (graphs 757-9600DA5A…, 757-E2D4B483…), stamped mode: 2 of 2 graphs wrong against 2.4.5 on line 8ffb87551 (unstamped equal). VH1 bisected it to derisk's 3b2d539df stack (batch 247).

**Cause.** decb86e0e made a configured mock constant with no children (`isBuiltInCallersBody` false) get one function of its own in every world. In stamped mode `S757_Cycle4Reader` is configured (its default stamp). In a world with a cycle, `cycleParameters(of:)` gives such a function no parameter (its branch needs `cycleFacts == nil`), and the walk that reads the label through its callers' cycle functions (`labelsReadAsCallersParameter`) now skipped it, so the reader in `CycleB`'s function read the mock top's override binding `cycle6Tag_lazilyInstantiated` instead of `CycleB`'s parameter: beneath `CycleC` its onlyIfAvailable tag became the top's (nil) rather than `CycleC`'s.

**Fix.** The configured exception of `isBuiltInCallersBody` holds only in a mock world with no cycle (`world.cycleFacts == nil`), which is the world seed 4465 needed it for (derisk agreed). In a cycle world a configured constant reads its label through its callers' functions again, as before decb86e0e.

**Values.** Value kit against 2.4.5, both 757 graphs: 0 wrong stamped (314 probes) and unstamped (278 probes).

**Test.** mock_passesEachBodysNameToCycleFunction_whenConfiguredConstantInsideItReadsLabelNamedApartAtTop (SafeDIToolNodeRecordsMockOnlyIfAvailableTests): the 757 shape by hand (Screen → CycleA → CycleB → TagReader, CycleC declaring tag, default-valued parameters), whole mock pinned; fails with the fix reverted (reader reads `tag_lazilyInstantiated`).

## Offer lines
tests: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: SourceRuleTests pass. SafeDIToolMockTests and SourceRuleTests run (3,100 tests): 9 failing tests, all on board/short-gate/known-failing/8ffb87551e12ed3eb7e0642963cb7c91c01e32a2.txt (checked one by one). The new test passes; it fails with the fix reverted.
lint: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: ./CLI/lint.sh --check clean (push hook).
coverage: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: one changed condition, run by the new test (both outcomes: the cycle world here and derisk's no-cycle 4465 tests).
values: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: value kit vs 2.4.5 on both 757 graphs 0 wrong both modes. touched-values CLEAN (touched 0 of 3,045) against line 8ffb87551. laid-out-compile CLEAN: 422 laid out, 413 compile and pass, 4 still refused.
speed: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: one comparison more per constant asked.
work: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: nothing new per seam or per mock root.
removes: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: fixes the seam 757 wrong value (R190c).
mt200f16: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: cd0cb5a67cdd584937f2205977e768a8a7aaf9fe: FillFindingsFromFacts 346/702 coverage head.
