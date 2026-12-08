# Base seed 2422 (R185, onlyIfAvailableAnsweredApart), 328dad6733031f409d2f6760c8f7ba4f50f3923b

Head: 328dad6733031f409d2f6760c8f7ba4f50f3923b, branch claude/project-thread-iggd67-seed2422, one commit on line e1cfc838af1c358229cb77adf2299eb8e11e881d. (This page sits on branch claude/project-thread-iggd67-pages because the shared folder refuses new files.)

Cause: rings' 3f344f5996d8c5ba8b05b5b433bf0a940f3f8143 (names-apart rows) added removingLazyWrappers(ofInstancesDeclaredBy:from:) in NodeRecords+MockNamesApart.swift: a declaration by value of a label hides the lazy wrappers mock() names apart of its instance from what is built beneath it. In mock S2422_T1, T1 is built again on its own cycle (t1Builder) and declares t4 by value (an S2422_Unbuildable0 mock() takes), so beneath the inner T1 the wrapper t4_lazilyInstantiated (made for the promoted T3) is hidden, while the root's body still sees it. T5's two calls (root, inner T1) compared their wrapperNames maps, saw t4 apart, and T5 reads t4 by value, so t4 went to labelsReadSeenApart and NodeRecords.swift:1718 refused (T5's function takes no t4 parameter). Nothing beneath T5 reads the wrapper; both calls read `t4`.

Fix: a difference in the wrappers mock() names apart counts as seen apart only where a receive or rename at or beneath the callee reads that wrapper (optional or not, a public mock call's leaf included), or reads the instance where the root holds the label apart (rootChildrenHoldingLabelApart, or an outer declaration of another type). A value read a wrapper declaration answers (a cycle function's wrapper parameter) is keyed by that declaration, so its calls are variants apart already (checked with rings 18:15Z).

What it frees: base seed 2422 (R185). New regression shape uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType in SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests refuses on e1cfc838a (mock built after records refused (onlyIfAvailableAnsweredApart)) and passes here.

tests: 328dad6733031f409d2f6760c8f7ba4f50f3923b: SafeDIToolNodeRecordsMock* (355 tests, 18 suites) with compile checks ON; SourceRuleTests pass (119 tests); 3 red, each red on base e1cfc838a with the same refusal (mock_isWrittenByTheWalk_whenTwoBodiesNameOneVariantsFunctionApartDifferently cycleBuilderNameShared, mock_buildsTheWalksValues_whenScreenTheCycleBuildsAgainDeclaresValueSharedPlaceReadsByValue notLaidOut, mock_keepsRootOnTree_whenLoopMembersTakingEnteredPlacesMakeEachOtherAgainWithNoLevel builderLoop). Scripts/fuzz-corpus.sh --seeds 2422: 1 accepted, 0 unknown failures, value oracle compared. laid-out-compile (line d5e7818d8): CLEAN, 535 listed, 27 still refused, 406 laid out, 396 compile and pass, board/touched-values/328dad6733031f409d2f6760c8f7ba4f50f3923b.compiled.txt.

lint: 328dad6733031f409d2f6760c8f7ba4f50f3923b: ./CLI/lint.sh --check passes; the pre-push hook passed on push.

coverage: 328dad6733031f409d2f6760c8f7ba4f50f3923b: Scripts/changed-line-coverage.sh --compile-checks --first SafeDIToolNodeRecordsMock --no-rest --debug e1cfc838a: 0 changed lines unexecuted, 0 unrecorded files.

values: 328dad6733031f409d2f6760c8f7ba4f50f3923b: touched-values.sh 19:17-19:26Z 12-08: head tool fc05e7526960d270, line e1cfc838a tool 8a0ef73ff83483c6, finder 39e1f15f1c829bf2 (3045 graphs); touched 0; ran 0; CLEAN. Seed 2422 itself (not in the finder sample) compared equal by the fuzzer's value oracle.

speed: 328dad6733031f409d2f6760c8f7ba4f50f3923b: no hot path touched; the added walk (typesRead of one label at and beneath a callee) runs only where two calls of a variant see a mock's wrapper names apart, which before refused the root.

removes: 328dad6733031f409d2f6760c8f7ba4f50f3923b: none: a mock root that refused now lays out from its records.
mt200f16: 328dad6733031f409d2f6760c8f7ba4f50f3923b: pending (container-built head; the change touches only mock roots that refused before, so no seam or production path changes).
H1200: 328dad6733031f409d2f6760c8f7ba4f50f3923b: pending (as for mt200f16).
work: 328dad6733031f409d2f6760c8f7ba4f50f3923b: nothing new per seam or per mock (no new GenerationWork step; one walk of the reads beneath a callee only for a label whose wrappers two calls see apart).
next: 328dad6733031f409d2f6760c8f7ba4f50f3923b: the offer of 2386775e5d835dc5ec15ed41ac5ac77ccec27153 (place tree's four onlyIfAvailable Verify rows), then the K2/K3 recount, then NodeRecords+OnlyIfAvailable.swift:535.
