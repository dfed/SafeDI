# Hand-back: production refusal 13 (only-if-available rename beneath a builder cycle), 2.4.7, 12-10

**Head:** b376bb6d7a4cbac956caf1cd83220ab9928120df on claude/project-thread-nf6p5e-r13: one commit on the line 09e5e93c1db40a08245b40ebe5841b10af8446df.

**Refusal:** lane 7's refusal 13 (lanes/lane7/refusal13-production-root-alias-oia-g.swift): a plain root that 2.4.5 and 2.4.6 generate is refused "production root tree (kind notLaidOut)". Home builds Instantiator<Menu> and Instantiator<Editor>; Menu builds Instantiator<Home> (a builder cycle) and Instantiator<Picker>; Picker renames editorBuilder only if available.

**Cause.** Menu's function takes editorBuilder as an optional cycle parameter, since nothing in it requires it, and Picker, built beneath Menu and off the cycle, reads that parameter. The records' answers (OnlyIfAvailableAnswers) bound Picker's rename from Home's non-optional declaration above the cycle: their readsOptionalCycleParameter only covered a rename whose own type is on the cycle. The rename therefore required the label, the type key typed Menu's parameter non-optional, the path key typed it optional, and the layout refused (readResolvesOtherwise). AliasPlaceRecord.readsOnlyIfAvailable has also had no setter since the place tree's deletion (e36b5c68f).

**Fix.** The answers hand "read through an optional cycle parameter" down from a cycle member that takes a renamed label optionally to the variants beneath it, until a declaration of the label hides it (labelsReadThroughOptionalCycleParameterByVariant; a variant is read again when the set grows). RenameBinding.bound carries readsOptionalCycleParameter, and the rename's record sets readsOnlyIfAvailable from it, so the rename requires nothing of the function, as 2.4.5's does. Production worlds only.

**Result.** The drawn graph generates 2.4.5's text byte for byte (pinned in SafeDIToolOnlyIfAvailableRenameTests, run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle). Derisk's neighbor tests on this head: Picker as a constant, and the alias over SendableInstantiator, ErasedInstantiator and SendableErasedInstantiator, now write 2.4.5's exact text. Still refused, with other owners: the mock-root and mock-Home neighbors (derisk, on this head), the alias over LazilyInstantiated / SendableLazilyInstantiated (cycles, second head: the type key's parameter typing keeps a lazy wrapper non-optional), VH1 seed 30000495 (cycles, a different stage: statementNotSpelled), seed 30015366 and refusals 16 and 21 (iggd67, the reused-label family). Pass-growth's merge lineup frees none of those (iggd67 checked).

## Offer lines
tests: b376bb6d7a4cbac956caf1cd83220ab9928120df: SourceRuleTests pass (123 of 123). Touched suites by filter: OnlyIfAvailable 954 pass (2 known issues), Rename 447 pass, Loop 301 pass, Cycle 1241 pass (2 known issues). Whole-filter runs crash inside the test harness's TypeFactsReport observation stream (`initializeWithCopy for TypeFactsReport`, AsyncStream observers); the same crash happens on base 09e5e93c1db40a08245b40ebe5841b10af8446df, so it is inherited. The Cycle run skips the 19 suites that observe reports plus SafeDIToolMockEnteredSlotsTests and SafeDIToolMockKindsCycleValueTests for that reason.
lint: b376bb6d7a4cbac956caf1cd83220ab9928120df: ./CLI/lint.sh --check clean.
coverage: b376bb6d7a4cbac956caf1cd83220ab9928120df: Scripts/changed-line-coverage.sh against 09e5e93c1db40a08245b40ebe5841b10af8446df: 0 changed lines no test executed (touched suites execute every changed line).
values: b376bb6d7a4cbac956caf1cd83220ab9928120df: touched-values CLEAN (touched 0 of 3,045). laid-out-compile CLEAN (182 laid out, compile and pass). The drawn graph's text equals 2.4.5's.
speed: b376bb6d7a4cbac956caf1cd83220ab9928120df: one set of renamed labels per variant in the answers' worklist, filled only in production worlds that hold a cycle member taking a renamed label optionally; no hot path touched.
work: b376bb6d7a4cbac956caf1cd83220ab9928120df: nothing new per seam or per mock root.
removes: b376bb6d7a4cbac956caf1cd83220ab9928120df: frees production refusal 13 and four of its neighbors.
mt200f16: b376bb6d7a4cbac956caf1cd83220ab9928120df: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: b376bb6d7a4cbac956caf1cd83220ab9928120df: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: b376bb6d7a4cbac956caf1cd83220ab9928120df: the lazy-wrapper neighbors, then seed 30000495.
