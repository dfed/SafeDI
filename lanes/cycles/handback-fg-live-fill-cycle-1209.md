# Hand-back: F/G/Live, a cycle a public mock's fill builds that the root reaches too (12-09)

**Head:** 991b6c41094674c3334b7d9bc34f97893ec0442e on claude/project-thread-nf6p5e-fill-cycle (fix 266967068, place tree's 0cb1c0570 merged, SeamHolePaths:121 default removed 87ab7905d, self-builder fix fb6512d64, format e6c0f9d1f, line 233d128b0 merged).

**Row:** lead list 01:30Z, F/G/Live cycle through a public mock call's fill. Feat: Api, F and G (each `@Instantiated(fulfilledByType: "Live") api: ErasedInstantiator<Int, any Api>`, generateMock .public). App: Live (forwards id, instantiates `Instantiator<G>`), Root (mock) with f: F, g: G. Refused publicMockCallFills (buildsTreeRecordsMake), then cycle (insideFillClaim), then notLaidOut in the fill body.

**Fix.**
- buildsTreeRecordsMake lets a node of the fill's tree with a parent outside the tree through where the node is on a cycle: the mock's one function of the cycle builds it.
- readsNoOverrideBeneathFill: a cycle node reached outside the fills is the mock's cycle node, whose function the fill's place enters with no configuration.
- mockArgumentsHanded: a fill on the cycle, and a node of the cycle the fill builds called from outside the entered places, are handed a new configuration. Called from a function that takes the places, the node reads its field of that function's configuration, so beneath Root's own g the nearest G holds Root's overrides, as 2.4.5 does (fb6512d64; without it `g`'s self-built G lost the g.api override).
- The fill body's declarations name the mock's entered places, so the fill's call into the cycle reads them.

**Values (= 2.4.5, both modes).** Value kit against 2.4.5, 5 hand fixtures: base F/G/Live, onlyIfAvailable (Live receives `tag: Tag?`), Root without g, G building itself (self-builder), self-builder without F. 0 of 5 wrong stamped (77 probes) and unstamped (49 probes).

**Tests.** mock_buildsTheWalksValues_whenRootBuildsTypeWhoseCycleThePublicMocksFillBuildsToo (compiles, 8 value probes vs the walk) and mock_buildsValuesOfRootWithoutTheFill_whenTypeOfCycleThePublicMocksFillBuildsTooBuildsItself (vs the same Root without F; fails with fb6512d64 reverted), both in SafeDIToolCallingMockInlineHoleBuilderTests. The walk is not an independent answer for the self-builder: it builds this mock's cycle from the records too.

**Twin row** (MockSharedCall reusesCallOfPublicMock…AboveSecondPlace): with rings, on this branch; rings' head due 05:00Z.

## Offer lines
tests: 991b6c41094674c3334b7d9bc34f97893ec0442e: SourceRuleTests pass. SafeDIToolMockTests and SourceRuleTests run (3,099 tests): 19 failing tests, all on board/short-gate/known-failing/233d128b0cb56e5dc71941957c32ef649db5216c.txt (checked one by one). Both new tests pass; the self-builder test fails with fb6512d64 reverted.
lint: 991b6c41094674c3334b7d9bc34f97893ec0442e: ./CLI/lint.sh --check clean (push hook).
coverage: 991b6c41094674c3334b7d9bc34f97893ec0442e: changed-line-coverage.sh --first (the two new tests) --no-rest --debug against 233d128b0: 0 changed lines unexecuted, 0 unrecorded files.
values: 991b6c41094674c3334b7d9bc34f97893ec0442e: value kit vs 2.4.5 on 5 F/G/Live fixtures 0 wrong both modes. touched-values CLEAN, touched 0 of 3,045 against line 233d128b0. laid-out-compile CLEAN: 416 laid out, 407 compile and pass, 12 still refused.
speed: 991b6c41094674c3334b7d9bc34f97893ec0442e: one isOnCycle and one takesMockEnteredPlaces lookup per check, only in worlds with a public mock call's fill.
work: 991b6c41094674c3334b7d9bc34f97893ec0442e: nothing new per seam or per mock root.
removes: 991b6c41094674c3334b7d9bc34f97893ec0442e: frees the F/G/Live row (lead list 01:30Z); placesOfHolesOnSeveralPaths' unreached default closure (SeamHolePaths:121) removed.
mt200f16: 991b6c41094674c3334b7d9bc34f97893ec0442e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 991b6c41094674c3334b7d9bc34f97893ec0442e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 991b6c41094674c3334b7d9bc34f97893ec0442e: three Verify rows' tests on line 2714d5cfa for place tree, 05:00Z.
