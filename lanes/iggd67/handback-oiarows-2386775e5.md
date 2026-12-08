# Four onlyIfAvailable Verify rows, 2386775e5d835dc5ec15ed41ac5ac77ccec27153

Head: 2386775e5d835dc5ec15ed41ac5ac77ccec27153, branch claude/project-thread-iggd67-oiarows, one commit on line e1cfc838af1c358229cb77adf2299eb8e11e881d. (This page sits on branch claude/project-thread-iggd67-pages because the shared folder refuses new files.)

What it frees: the four rows place tree listed, each of which refused on e1cfc838a and now lays its root out from node records:
(a) SafeDIToolCallingMockMirrorsProductionTests.generate_compilesCallingMockAndItsCall_whenFillReceivesBuilderItsCallerDeclaresOnlyIfAvailableAsCycleErrorSays(caller:)
(b) SafeDIToolCallingMockMirrorsProductionTests.generate_compilesListedMockAndItsCall_whenFillReceivesBuilderItsCallerDeclaresOnlyIfAvailableAsCycleErrorSays
(c) SafeDIToolSeamFillCycleTests.generate_buildsFill_whenFillReceivesBuilderItsCallerDeclaresOnlyIfAvailableAsCycleErrorSays
(d) SafeDIToolCleanSubtreeTests.generate_reportsWhatWalkWithoutSkipReports_whenPathsToSharedSubtreeDeclareOneLabelWithDifferentTypes, case rootDeclaresAnotherTypeThanEveryOtherParent x leafRenamesOnlyIfAvailable

Fix: (1) OnlyIfAvailableAnswers: a fill, or a node a fill's tree builds, passes nil for a receive only if available whose every declaration on its path is built after the call (state builtLater), as the tree passes it (FillCallerReads), instead of keeping the tree. (2) TypeFactsOutcomes: a production root's call hands a read that none of its declarations answers nil, not the mock root's value (rootTakesMockValues is set only for mock generation), so a rename only if available that one call answers and another sees declared as another type is passed nil by that call.

tests: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: touched suites (SafeDIToolTypeFacts, TypeFactsOutcomesTests, SafeDIToolNodeRecords*, every *OnlyIfAvailable* suite, SafeDIToolCleanSubtree, SafeDIToolSeamFillCycle, MirrorsProduction, SafeDIToolOnlyIfAvailableRename: 1242 tests, 66 suites) with compile checks ON: the four rows pass; 9 red, the same 9 red on base e1cfc838a with the same refusals (FilledCallForwarding x2 builderLoopTakesCycleParameters, NodeRecordsCycle x2 cycleVariantsPartitionApart and expected text, CallingMockOnlyIfAvailableOverride publicMockCallFills, NodeRecordsMockCycle notLaidOut, NodeRecordsMockCycleWalk cycleBuilderNameShared, NodeRecordsMockDrawnRenameValue builderLoop, NodeRecordsPublicMockCall onlyIfAvailable), plus 1 known issue (TypeFactsStorage read columns). SourceRuleTests pass (119 tests).. laid-out-compile (line d5e7818d8): CLEAN, 535 listed, 25 still refused, 408 laid out, 398 compile and pass, board/touched-values/2386775e5d835dc5ec15ed41ac5ac77ccec27153.compiled.txt.

lint: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: ./CLI/lint.sh --check passes (0/1055 files need formatting); the pre-push hook passed on push.

coverage: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: Scripts/changed-line-coverage.sh --compile-checks --debug over the touched suites above, base e1cfc838a: 0 changed lines unexecuted, 0 unrecorded files.

values: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: touched-values.sh 20:01-20:10Z 12-08: head tool 3b9e794f092cc85d, line e1cfc838a tool 8a0ef73ff83483c6, finder 39e1f15f1c829bf2 (3045 graphs); touched 0; ran 0; CLEAN. The four rows compare full expected text and compile their output.

speed: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: no hot path touched; one allSatisfy over a label's declarations where a read only if available is already unavailable, and one flag read per root read.

removes: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: none: roots that kept their tree now lay out from their records.
mt200f16: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: pending (container-built head; the change touches only reads only if available that refused or kept the tree before).
H1200: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: pending (as for mt200f16).
work: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: nothing new per seam or per mock (no new GenerationWork step, no new walk or collection).
next: 2386775e5d835dc5ec15ed41ac5ac77ccec27153: the K2/K3 recount of seam seeds 851, 1065, 1475, 1798, 1903 and 1393, 1890, 883, 931, then NodeRecords+OnlyIfAvailable.swift:535.
