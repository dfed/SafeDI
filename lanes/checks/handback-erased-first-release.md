# Hand-back: release acceptance red (erased builder placed first), 2026-12-02T00:42Z

**Head:** 00aaf35f6955f10018017364c342a373188a1543 on claude/project-thread-dab9up-erased-first-release, one commit on candidate 146467f71. Tests only (Tests/SafeDIToolTestSupport/GraphFuzzer.swift, 3 lines).

**Red:** releaseAcceptanceFixture_drawsTheCorpusGraphWithoutFeaturesOlderReleaseRejects_whenDrawnForComparison, inherited, assigned to Checks by the lead at 23:59Z.

**Cause:** draw d9e69c843 (the erased builder placed first, `addingErasedBuilderFirstReachingMockedType`) has a `!omitsDrawsOlderReleasesReject` guard. With that guard, the fixture the release acceptance test builds is not the corpus's fixture for the 608 seeds that fire, and the test compares the two. No release is known to reject the shape, so the guard came out. The comment now says that the release run judges the shape.

**Corpus pins:** unchanged. `omitsDrawsOlderReleasesReject` is true only for the release acceptance fixture (GraphFuzzer.swift:2657 and GraphFuzzerPublicMocks.swift:737), so no corpus graph moves.

**Tests:** `swift test --filter SafeDIToolReleaseAcceptanceTests` on the head: 22 tests passed, including the red one (3 cases). Lint ran in the pre-push hook. The rest of the touched suites are left to CI.

- Hand-back suites line: claude/project-thread-dab9up-erased-first-release at 00aaf35f6955f10018017364c342a373188a1543 | verify.yml, whole | filter SafeDIToolReleaseAcceptanceTests | the touched suite of this hand-back
