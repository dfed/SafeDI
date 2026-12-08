# Hand-back: coverage share TypeFactsDOT + RootScopeInfo.seamTree (12-08)

**Head:** 3e36b422327039313f2bb4844cb01a4f55c24048 on claude/project-thread-nf6p5e-dot-coverage (one commit on line 46a71fe27df05322c4f53e3ee4fda610c98edf9f).

**Lines (productivity 18:05Z, unrun on d5c1c3a14):** TypeFactsDOT.swift 40-45, 151, 186; DependencyTreeGenerator.swift 712-713. All removed as unreachable, none tested:
- TypeFactsDOT makes every leaf with `lines: nil` (its one maker, init(graph:)), so the `.lines` frame (151, 186) never ran. Leaf now holds only its node, and the frame is a struct.
- `Item.isFill` (40-45) had no reader. The unfold reads the declaration case's own isFill.
- `RootScopeInfo.seamTree` (712-713) had no reader. `ownSeamRoot` stays (reportPlacesDraft reads it).

## Offer lines
tests: 3e36b422327039313f2bb4844cb01a4f55c24048: SourceRuleTests pass (119). Every DOT suite with SafeDIToolTreeFallbackCountTests, SafeDIToolGenerationLayerTests and SafeDIToolTreeForcerTests: 191 tests pass.
lint: 3e36b422327039313f2bb4844cb01a4f55c24048: ./CLI/lint.sh --check clean (push hook).
coverage: 3e36b422327039313f2bb4844cb01a4f55c24048: removes 10 unrun lines and adds none.
values: 3e36b422327039313f2bb4844cb01a4f55c24048: touched-values CLEAN, touched 0 of 3,045 against line 46a71fe27 (board/touched-values/3e36b422327039313f2bb4844cb01a4f55c24048.txt). laid-out-compile CLEAN: 406 laid out, 396 compile and pass (board/touched-values/3e36b422327039313f2bb4844cb01a4f55c24048.compiled.txt).
speed: 3e36b422327039313f2bb4844cb01a4f55c24048: no hot path; the DOT unfold drops a case it never took.
work: 3e36b422327039313f2bb4844cb01a4f55c24048: nothing new per seam or per mock root.
removes: 3e36b422327039313f2bb4844cb01a4f55c24048: unrun lines TypeFactsDOT.swift 40-45, 151, 186 and DependencyTreeGenerator.swift 712-713 (board/coverage/all/d5c1c3a14b8d1a206ead161ae7569963a07de154.txt).
mt200f16: 3e36b422327039313f2bb4844cb01a4f55c24048: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 3e36b422327039313f2bb4844cb01a4f55c24048: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 3e36b422327039313f2bb4844cb01a4f55c24048: VH1 graph 742 (emission handed it), head by 22:00Z.
