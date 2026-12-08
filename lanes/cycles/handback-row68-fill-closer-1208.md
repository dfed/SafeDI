# Hand-back: Verify row 68, fill closes above its seam call (12-08)

**Head:** c65f48e3536a5e6dfd1a1d32c9a4474919417629 on claude/project-thread-nf6p5e-fill-closer (one commit on line 22631ee3f55e9a92af5b6e34a91e8bee7749ffcf).

**Row:** SafeDIToolSeamBuilderParameterTests.generate_buildsValuesInlineBuilds_whenFillReadsWrapperFieldsInstanceOrRepeatsPropertyOfFillersPath, refused as "seam-world root tree (kind notLaidOut)" (board/verify-cannot-yet-generate row 69; lead 19:25Z moved it to cycles).

**Cause (emission's, confirmed).** Inside a seam call's fill, the walk closed the fill's xBuilder on Root's xBuilder above the seam call. The fill is laid out on its own and has no function for `__safeDI_xBuilder`, so read() refuses it (placeNotRead -> notLaidOut). 2.4.5 builds the fill on the seam's own path, so it builds that xBuilder again, with the fill's analytics.

**Rule (follows 2.4.5, from facts, one pass).** Beneath a seam call's fill, a call closes on a place above the call only where:
- the callee is on a cycle that passes through no fill edge (2.4.5 has the root's one function for such a member in reach on the seam's path), or
- the callee is a seam call, which the fill re-enters.
Any other place beneath the fill is built afresh, as 2.4.5 does. The cycle facts come from one Tarjan pass over the graph without its fill edges (NodeRecords+Cycle.swift `declarationsOnCycleWithoutFills`), run only in a world with a cycle that calls a seam. The walk's frame keeps the position of its innermost seam call. Calls that close on a fill twin keep the old rule.

**No refusal traded.** The 4 tests emission's first route turned red all pass here: C1.21 closesCycleInFillWithConstant, both SeamRootFill declaresFill* re-entry tests, and namesPropertysBuilderFunctionApart_whenFillCallsItsSeamBeneath. laid-out-compile: 21 of the 535 listed refusals still refused, 410 laid out, CLEAN (400 compile and pass).

## Offer lines
tests: c65f48e3536a5e6dfd1a1d32c9a4474919417629: SourceRuleTests pass. SafeDIToolMockTests, SourceRuleTests, SafeDIToolNodeRecords*, Cycle and SafeDIToolSeam* suites run (5,738 tests): 37 failing tests, all on board/short-gate/known-failing/22631ee3f55e9a92af5b6e34a91e8bee7749ffcf.txt (checked one by one). The row's test passes.
lint: c65f48e3536a5e6dfd1a1d32c9a4474919417629: ./CLI/lint.sh --check clean (push hook).
coverage: c65f48e3536a5e6dfd1a1d32c9a4474919417629: changed-line-coverage.sh --first (the row, C1.21 and the fill tests) --no-rest --debug against 22631ee3f: 0 changed lines unexecuted, 0 unrecorded files.
values: c65f48e3536a5e6dfd1a1d32c9a4474919417629: touched-values CLEAN, touched 0 of 3,045 against line 22631ee3f (board/touched-values/c65f48e3536a5e6dfd1a1d32c9a4474919417629.txt). laid-out-compile CLEAN: 410 laid out, 400 compile and pass (board/touched-values/c65f48e3536a5e6dfd1a1d32c9a4474919417629.compiled.txt).
speed: c65f48e3536a5e6dfd1a1d32c9a4474919417629: one linear pass over declarations and edges, only in a world with a cycle that calls a seam; the walk's added check is a comparison per closing candidate.
work: c65f48e3536a5e6dfd1a1d32c9a4474919417629: nothing new per seam or per mock root.
removes: c65f48e3536a5e6dfd1a1d32c9a4474919417629: frees the Verify row generate_buildsValuesInlineBuilds_whenFillReadsWrapperFieldsInstanceOrRepeatsPropertyOfFillersPath (board/verify-cannot-yet-generate row 69).
mt200f16: c65f48e3536a5e6dfd1a1d32c9a4474919417629: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: c65f48e3536a5e6dfd1a1d32c9a4474919417629: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: c65f48e3536a5e6dfd1a1d32c9a4474919417629: NodeRecords+Cycle.swift cycle-name throw coverage share (productivity), 23:00Z.
