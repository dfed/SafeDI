# Hand-back: Verify row tangle (12-08)

**Head:** bd0b16469772c31bc491f15d730009075800f7e3 on claude/project-thread-nf6p5e-tangle-partition (one commit on line e1cfc838af1c358229cb77adf2299eb8e11e881d).

**Row:** SafeDIToolPublicMockTests.generate_fillsPlaceWithInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromLazilyInstantiatedDeclaration, refused as "mock built after records refused (cycleVariantsPartitionApart)" at the twin guard (NodeRecords+Cycle.swift:175).

**Cause.** Hub.tBuilder's T and C.tBuilder's T are one declaration. Their variants are keyed apart only by the form mark is read in (Hub's LazilyInstantiated, C's constant). In a mock's world the walk closes a call on a place of its own declaration only where the keys are equal, so the T beneath Hub.tBuilder's C was entered again beneath its own place. The guard refuses that in a mock's world with a hole, since the nested place passes no fill. 2.4.6 closes the call on Hub.tBuilder's function and hands it C's mark.

**Change (NodeRecords.swift walk, NodeRecords+Cycle.swift).** Where entering again would be refused (TwinsOnPath.refusesEnteringAgain, the guard's own condition) and the keys differ only at reads of labels that a body between declares, the call closes on the place above. Those labels become the closed-on function's parameters (labelsDeclaredBetween), and the call passes its own. Other worlds are unchanged: the rule fires only where the walk refused before.

**Test.** The row's expected text is re-pinned to the records output. Its values agree with the inline mocks (expectValuesAgreeWithInlineMocks), and three new probes check that each override of T's reader (tBuilder, cBuilder.tBuilder, t) reaches the Ts its tree builds, including through the closed cycle.

**Not done, on purpose.** 2.4.6 calls the generated C_Scope.tBuilder fill again for each C instance. The records reuse the fill of the first C. Every value is equal, since the generated fills read nothing of their scope there. An alternative that threads the fill's maker through T was tried and dropped as more code for no value change.

## Offer lines
tests: bd0b16469772c31bc491f15d730009075800f7e3: SourceRuleTests pass. SafeDIToolMockTests, SafeDIToolSeam*, SafeDIToolNodeRecords* and Cycle suites run (5,726 tests): 46 failing tests, all on board/short-gate/known-failing/e1cfc838af1c358229cb77adf2299eb8e11e881d.txt (checked one by one). The row's test and its seam sibling pass.
lint: bd0b16469772c31bc491f15d730009075800f7e3: ./CLI/lint.sh --check clean (push hook).
coverage: bd0b16469772c31bc491f15d730009075800f7e3: every added line runs in the row's test (refusesEnteringAgain, the closing check over the keys).
values: bd0b16469772c31bc491f15d730009075800f7e3: touched-values CLEAN, touched 0 of 3,045 against line e1cfc838a (board/touched-values/bd0b16469772c31bc491f15d730009075800f7e3.txt). laid-out-compile CLEAN: 407 laid out, 397 compile and pass (board/touched-values/bd0b16469772c31bc491f15d730009075800f7e3.compiled.txt).
speed: bd0b16469772c31bc491f15d730009075800f7e3: no hot path; the key check runs only for a call whose declaration's place is on the path with other keys, in a mock's world with a hole or a fill.
work: bd0b16469772c31bc491f15d730009075800f7e3: nothing new per seam or per mock root.
removes: bd0b16469772c31bc491f15d730009075800f7e3: frees the Verify row generate_fillsPlaceWithInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromLazilyInstantiatedDeclaration (board/verify-cannot-yet-generate-41dfa4ef3.tsv).
mt200f16: bd0b16469772c31bc491f15d730009075800f7e3: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: bd0b16469772c31bc491f15d730009075800f7e3: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: bd0b16469772c31bc491f15d730009075800f7e3: coverage share from productivity (TypeFactsDOT and RootScopeInfo.seamTree removals) by 23:00Z.
