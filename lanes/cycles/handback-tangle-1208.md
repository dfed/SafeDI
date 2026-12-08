# Hand-back: Verify row tangle (12-08)

**Head:** 09690c48402a5766b0cc5aae6f267eda794eec59 on claude/project-thread-nf6p5e-tangle-partition (the fix bd0b16469772c31bc491f15d730009075800f7e3 and a test-only probe commit, on line e1cfc838af1c358229cb77adf2299eb8e11e881d).

**Row:** SafeDIToolPublicMockTests.generate_fillsPlaceWithInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromLazilyInstantiatedDeclaration, refused as "mock built after records refused (cycleVariantsPartitionApart)" at the twin guard (NodeRecords+Cycle.swift:175).

**Cause.** Hub.tBuilder's T and C.tBuilder's T are one declaration. Their variants are keyed apart only by the form mark is read in (Hub's LazilyInstantiated, C's constant). In a mock's world the walk closes a call on a place of its own declaration only where the keys are equal, so the T beneath Hub.tBuilder's C was entered again beneath its own place. The guard refuses that in a mock's world with a hole, since the nested place passes no fill. 2.4.6 closes the call on Hub.tBuilder's function and hands it C's mark.

**Change (NodeRecords.swift walk, NodeRecords+Cycle.swift).** Where entering again would be refused (TwinsOnPath.refusesEnteringAgain, the guard's own condition) and the keys differ only at reads of labels that a body between declares, the call closes on the place above. Those labels become the closed-on function's parameters (labelsDeclaredBetween), and the call passes its own. Other worlds are unchanged: the rule fires only where the walk refused before.

**Test.** The row's expected text is re-pinned to the records output. Its values agree with the inline mocks (expectValuesAgreeWithInlineMocks), and three new probes check that each override of T's reader (tBuilder, cBuilder.tBuilder, t) reaches the Ts its tree builds, including through the closed cycle.

**Identity (place tree 18:50Z).** No instance is shared. What the records keep from the first C is the T_Scope builder, a struct of closures that C_Scope.tBuilder returns, not an object. Each T's own body calls `.api(api_Values(...))`, so every T builds a new api, as in 2.4.6. The probe "T's api at each build down the cycle" (commit 09690c484) follows hub.cBuilder → C → T three levels deep, the t path two levels and the tBuilder path two levels, and compares every api and T, stamped, with the inline mocks: equal.

**Not done, on purpose.** 2.4.6 calls the generated C_Scope.tBuilder fill again for each C instance. The records reuse the fill of the first C. Every value is equal, since the generated fills read nothing of their scope there. An alternative that threads the fill's maker through T was tried and dropped as more code for no value change.

## Offer lines
tests: 09690c48402a5766b0cc5aae6f267eda794eec59: SourceRuleTests pass (on the probe head). On the fix bd0b16469: SafeDIToolMockTests, SafeDIToolSeam*, SafeDIToolNodeRecords* and Cycle suites run (5,726 tests): 46 failing tests, all on board/short-gate/known-failing/e1cfc838af1c358229cb77adf2299eb8e11e881d.txt (checked one by one). The row's test and its seam sibling pass.
lint: 09690c48402a5766b0cc5aae6f267eda794eec59: ./CLI/lint.sh --check clean (push hook).
coverage: 09690c48402a5766b0cc5aae6f267eda794eec59: every added line runs in the row's test (refusesEnteringAgain, the closing check over the keys).
values: 09690c48402a5766b0cc5aae6f267eda794eec59: touched-values CLEAN, touched 0 of 3,045 against line e1cfc838a (board/touched-values/bd0b16469772c31bc491f15d730009075800f7e3.txt). laid-out-compile CLEAN: 407 laid out, 397 compile and pass (board/touched-values/bd0b16469772c31bc491f15d730009075800f7e3.compiled.txt).
speed: 09690c48402a5766b0cc5aae6f267eda794eec59: no hot path; the key check runs only for a call whose declaration's place is on the path with other keys, in a mock's world with a hole or a fill.
work: 09690c48402a5766b0cc5aae6f267eda794eec59: nothing new per seam or per mock root.
removes: 09690c48402a5766b0cc5aae6f267eda794eec59: frees the Verify row generate_fillsPlaceWithInlineValues_whenBuildByValueBesideTangleReadsCycleParameterFromLazilyInstantiatedDeclaration (board/verify-cannot-yet-generate-41dfa4ef3.tsv).
mt200f16: 09690c48402a5766b0cc5aae6f267eda794eec59: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 09690c48402a5766b0cc5aae6f267eda794eec59: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 09690c48402a5766b0cc5aae6f267eda794eec59: Verify row 68 (fill closes above its seam call), head by 23:00Z.
