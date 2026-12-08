# Hand-back: Verify row cycleBuilderNameShared (12-08)

**Head:** 84b8d113d3e7a5e56088efe107845e9143fa9eda on claude/project-thread-nf6p5e-cbns-unit (one commit on line d07a5c3e15275aaed61c13b45c940c68158886dd).

**Row:** SafeDIToolNodeRecordsMockCycleWalkTests.mock_isWrittenByTheWalk_whenTwoBodiesNameOneVariantsFunctionApartDifferently, refused on the line as "mock built after records refused (cycleBuilderNameShared)".

**Cause.** One variant (a builder function no cycle closes on) is placed in two bodies, and each body names its function apart in a different way (one keeps the plain name, the other renames it). CycleFunctionNames requires one name per variant, so it refused. Nothing calls that function from another body, since no cycle closes on it, so one fresh name serves both bodies.

**Change (NodeRecords+Cycle.swift, CycleFunctionNames).** A child whose two bodies name it differently, that takes no name apart of its own, and that no body closes on, gets one name apart that no body takes (the plain name plus underscores until free). The existing renamed-again loop uses the same helper. Partition was not needed.

**Test.** The row's test now checks values against the walk (mock_buildsTheWalksValues_whenTwoBodiesNameOneVariantsFunctionApartDifferently, expectWalksValues with five probes and three override markers): equal in both modes.

## Offer lines
tests: 84b8d113d3e7a5e56088efe107845e9143fa9eda: SourceRuleTests pass. Touched suites run (4,099 tests): 45 failing tests, 44 on board/short-gate/known-failing/d07a5c3e15275aaed61c13b45c940c68158886dd.txt, and generate_laysOutRootFromNodeRecords_whenCallMakingLoopMemberAgainPassesNoLabelItsPlaceTakes fails the same expectation on base d07a5c3e1 sources (checked, not on the list).
lint: 84b8d113d3e7a5e56088efe107845e9143fa9eda: ./CLI/lint.sh --check clean (push hook).
coverage: 84b8d113d3e7a5e56088efe107845e9143fa9eda: every added line runs in the row's test (the two-ways check, the fresh-name helper, the rename loop).
values: 84b8d113d3e7a5e56088efe107845e9143fa9eda: touched-values CLEAN, touched 0 of 3,045 against line d07a5c3e1 (board/touched-values/84b8d113d3e7a5e56088efe107845e9143fa9eda.txt). laid-out-compile CLEAN: 402 laid out, 391 compile and pass, 1 text/pin (board/touched-values/84b8d113d3e7a5e56088efe107845e9143fa9eda.compiled.txt).
speed: 84b8d113d3e7a5e56088efe107845e9143fa9eda: no hot path; one set union over variantsClosedOn per cycle world.
work: 84b8d113d3e7a5e56088efe107845e9143fa9eda: nothing new per seam or per mock root.
removes: 84b8d113d3e7a5e56088efe107845e9143fa9eda: frees the Verify row mock_isWrittenByTheWalk_whenTwoBodiesNameOneVariantsFunctionApartDifferently (board/verify-cannot-yet-generate-41dfa4ef3.tsv row 56).
mt200f16: 84b8d113d3e7a5e56088efe107845e9143fa9eda: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 84b8d113d3e7a5e56088efe107845e9143fa9eda: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 84b8d113d3e7a5e56088efe107845e9143fa9eda: none queued for cycles; K21 seam 664 check when loops sends a sha.
