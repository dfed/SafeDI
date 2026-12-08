# Hand-back: cycle-name throw coverage share (12-08)

**Head:** f1c02f1181791e1a74f9da63cacfdd73eeb371d2 on claude/project-thread-nf6p5e-cbns-throw-test (one test-only commit on line acf444c7e37392d91d6fa4aa1ff428e942bbf7a6).

**Share (productivity 19:40Z, board/coverage/delta-25d491f17.md):** NodeRecords+Cycle.swift `throw .cycleBuilderNameShared` in CycleFunctionNames' guard (line 375 on 25d491f17, 381 on acf444c7e) went unrun once my cycle-name head 84b8d113d let a function no call closes on take one of two names apart.

**Test.** SafeDIToolNodeRecordsMockCycleWalkTests.mock_refusesRoot_whenTwoBodiesNameApartDifferentlyAFunctionItsOwnBodyClosesOn. The cycle-name fixture again (A's body names Leaf's aBuilder `__safeDI_aBuilder_Leaf`, Other's body names it `__safeDI_aBuilder_Leaf_`), with Leaf's own `aBuilder: Instantiator<Leaf>` closing a cycle on that function. The two bodies hand the one place two names for the function the call refers to, so the guard throws; a temporary print at the throw confirmed this test executes it.

**Gap, said plainly.** 2.4.5 names the function per body and generates this shape. Today the records refuse it and the walk builds the mock, so nothing changes for users now; after the walk's deletion it would be "cannot yet generate". A fix (take one name apart in both bodies and rename the self-reference with it) works for the two-names case but not when one body keeps the label's name; I stopped to deliver the coverage by 23:00Z. Owner: cycles, if the lead wants it before the tag.

## Offer lines
tests: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: SourceRuleTests pass. SafeDIToolNodeRecordsMockCycleWalkTests pass (166 tests with SourceRuleTests, 0 failing).
lint: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: ./CLI/lint.sh --check clean (0/1055 files).
coverage: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: test-only; executes NodeRecords+Cycle.swift:381 `throw .cycleBuilderNameShared` (checked with a temporary print, not committed).
values: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: touched-values CLEAN, touched 0 of 3,045 against line acf444c7e (board/touched-values/f1c02f1181791e1a74f9da63cacfdd73eeb371d2.txt). laid-out-compile CLEAN: 412 laid out, 402 compile and pass (board/touched-values/f1c02f1181791e1a74f9da63cacfdd73eeb371d2.compiled.txt).
speed: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: test-only, no source change.
work: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: nothing new per seam or per mock root.
removes: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: one unexecuted line (productivity's coverage delta on 25d491f17).
mt200f16: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: no change under Sources or Plugins
H1200: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: no change under Sources or Plugins
next: f1c02f1181791e1a74f9da63cacfdd73eeb371d2: K21 seam 664 when loops sends a sha.
