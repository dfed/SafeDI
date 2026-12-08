# Hand-back: families seed 748, narrow refusal after K8 (12-08)

**Head:** cb95cdfcf6e88f2037ad65a5097cc9512b44aace on claude/project-thread-nf6p5e-k8-748 (commit 2afbabd28 on line ab38898c2, then newest line 30adcd5e66a1a0fddb61ff26186c279c8bb093f6 merged).

**Cause.** K8 (f6929cb9b) let a no-cycle mock world lay out a variant whose calls see a label apart, by passing each body's name of that label as a parameter of the variant's function. In seed 748 the mock root binds the label's wrapper apart (`x0` as `x0_sendableLazilyInstantiated`, MockNamesReadApart.wrapperArgumentNames). The variant's body reads that wrapper name, so no parameter answers the read, emission drops the parameter, and every call reads the root's wrapper. 2.4.5 hands `M0`'s `R0` the `x0` that `M0` declares. That is a wrong value.

**Change (the lead's narrow refusal).** In the `labelsReadSeenApart` guard loop of NodeRecords, a mock world with no cycle facts refuses with `onlyIfAvailableAnsweredApart` when the variant's label is one whose wrapper the root binds apart. This is the line's behaviour from before K8, for this shape only. Test: mock_refusesRoot_whenPlaceWithoutCycleReadsLabelWhoseWrapperMockBindsApart (SafeDIToolNodeRecordsMockDrawnRenameValueTests), a minimal Root/Holder/Reader shape of 748.

**Values.** Seed 748's graph now refuses M1 and M2 (it no longer generates a wrong value). K8's own graphs stay freed and equal to 2.4.5 on this head's release tool: base 4090 9 of 9 and seam 757 2 of 2, 0 wrong in both modes.

## Offer lines
tests: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: SourceRuleTests pass. SafeDIToolNodeRecordsMockDrawnRenameValueTests, SafeDIToolNodeRecordsMockOnlyIfAvailableTests, SafeDIToolNodeRecordsCycleTests and SourceRuleTests run on the merged head. The new test passes. Four tests stay red, as on the line, all listed in board/short-gate/known-failing/30adcd5e66a1a0fddb61ff26186c279c8bb093f6.txt: mock_keepsRootOnTree_whenCyclePlacesCallersAnswerOnlyIfAvailableLabelApart, mock_keepsRootOnTree_whenLoopMembersTakingEnteredPlacesMakeEachOtherAgainWithNoLevel, generate_keepsTheTree_whenCycleClosesOnPlaceOutsideItBeneathDeclarationOfLabelItsTreeReads, mock_passesEachCallsNameApartAsCycleArgument_whenLabelIsBoundToAnotherTypeAtTheMocksTop.
lint: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: ./CLI/lint.sh --check clean (push hook).
coverage: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: one guard. The new test runs its throw, and every other mock-world graph in the touched suites runs its pass.
values: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: touched-values CLEAN, touched 0 of 3,045 against line 30adcd5e6 (board/touched-values/cb95cdfcf6e88f2037ad65a5097cc9512b44aace.txt). laid-out-compile CLEAN: 382 laid out, 369 compile and pass, 1 text/pin (board/touched-values/cb95cdfcf6e88f2037ad65a5097cc9512b44aace.compiled.txt). Kit 4090 (9) and 757 (2): 0 wrong in both modes.
speed: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: no hot path. One dictionary lookup per variant listed in labelsReadSeenApart.
work: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: nothing new per seam or per mock; the check runs only for variants whose calls see a label apart.
removes: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: none. Closes the 748 value red from f6929cb9b, by refusal.
mt200f16: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: cb95cdfcf6e88f2037ad65a5097cc9512b44aace: freeing 748 properly means passing each body's wrapper name apart as the parameter; not before the tag unless the lead asks. Next up: the seam Verify row buildsInlineValues…SendableInstantiatorBuildsAgain (14:00Z), then the GeneratedCode arms.
