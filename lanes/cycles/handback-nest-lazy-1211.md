# Hand-back: NestRoot lazy row (a lazy cycle's function takes the wrapper a call holds), 2.4.7, 12-11

**Head:** e53d27704f5b8d0613f77d1abf3c58a72677b6f5 on claude/project-thread-nf6p5e-nest-lazy: five commits on line d25aa4b1a5212bb739f9706b110d694e2546deda, merged with line batch 313 0119238f4af2a25c1d219e81ab9bd8dd35aa936b.

**Row:** the NestRoot wrong-value row, which ranks with wrong values. The seeds are checks' 102, 116, 2013, 2691, 2940, 4166, 4653 and 4690 (lanes/checks/ra-246-breaks), the value harness's lanes/value-harness/nest-lazy/ga.swift, and VH2's 9409942. On the line, a cycle function of a class that is a variant of the per-type plan took the label by value. The call then read `nestLabel.instance` at a shared builder call, which made the value before anything read it ("made 2" against 2.4.5's "made 1"). 2.4.5 and 2.4.6 pass the wrapper.

**Cause.** The type key typed such a parameter from the node records' cycle parameter (variantParameter). The records solve that parameter from the receive forms (CycleParameter.property(passing:requiredForms:)), which gives the plain value, whatever lazy wrapper the calls hold.

**Fix.** TypeKeyBody.computeParameterTypes takes the lazy wrapper of the variant's value where some call of the class holds one and every call that holds one holds the same wrapper (TypeKeyBody.wrapperPassed). A call that holds the value then passes `LazilyInstantiated<X> { x }`. The value is made at first read, as the Manual says and as 2.4.5 and 2.4.6 do. The change is in production and touches nothing per seam or per mock root.

**The lead's two-declaration question (21:04Z).** Two types inside the cycle declare the label, one as the wrapper and one as the plain value. The output is byte-identical to 2.4.5 with the names swapped both ways (Aaa/Zzz and Zzz/Aaa) and in both declaration orders: the wrapper wins in all four. These are pinned in SafeDIToolLazyCycleNearestDeclarationTests as generate_passesLazyWrapperAlongCycle_when*. The single-declaration test pins the tree and the mock together, and both make the value at first read (lead, 22:04Z).

**Ruled out of this row (lead 21:19Z and 22:04Z).**
- Seeds 9118101, 9311888, 9316794 and 9119805 are seams with a hole, where 2.4.6 reads eagerly.
- The base 290 mock is a mock where 2.4.6 reads eagerly.
- The line is lazier in both. Values are the same instances and only creation order moves.
- Evidence: lanes/cycles/nest-seam-evidence/README.md. Checks lists them as approved differences, and landing adds a Fixes line.
- The rule "Eager instances at a lazy cycle's calls" in .claude/rules/cycle-generation.md now states what is left. A call of a function that takes the value reads the wrapper's `instance` at the call. Lazier than 2.4.6 is approved, earlier is a defect, and a mock and its tree agree.
- New test: generate_passesLazyWrapperToFunctionLazyCycleClosesOn_whenSeamHasHole (SafeDIToolSeamLazyCycleTests).

**Moved pin.** generate_passesNearestDeclaration_whenTypeBuiltTwoWaysIsBuiltAgainBeneathScopeDeclaringLabelLazily now takes the wrapper, `__safeDI_tBuilder(mark: LazilyInstantiated<Mark>)`. Its parameter forms are those of 2.4.5 and 2.4.6, checked by generating the test's shape with both releases.

**Not in this head.** The self-cycle graph gd (NestLabel builds NestRedeclarer, which declares nestLabel lazily) is still refused notLaidOut. It is a different records stage, and a second head follows (lead: don't hold this offer).

## Offer lines
tests: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: SourceRuleTests pass. Touched suites on 24fe3edb4 (base d25aa4b1a), filter Cycle|Lazy|Loop|SourceRule|TypeKey|Seam: 3,838 tests. The only reds are two tests on the line's known-failing list (closingCallPassesItsOwnSidesDeclaration_whenRingMember…, handsPlaceTheValueTheFunctionWasPassed_whenPlaceInsideFill…) and 6 known issues. After the batch 313 merge, filter Lazy|TypeKey|OnlyIfAvailableAliasAboveBuilderCycle|SourceRule: 715 tests, all pass after re-pinning the new mock test to batch 313's 0051e9125 (no override read beneath a parent without a configuration).
lint: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: ./CLI/lint.sh clean.
coverage: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: Scripts/changed-line-coverage.sh against d25aa4b1a5212bb739f9706b110d694e2546deda: 0 changed lines no test executed.
values: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: touched-values CLEAN (touched 0 of 3,045, against line 0119238f4). laid-out-compile CLEAN (419 laid out, compile and pass). Value kit vs 2.4.5 (lanes/cycles/nest-seam-evidence/kit-*): the 8 checks seeds as base graphs, ga, 9409942 and the hand two-declaration shapes are equal in both modes.
speed: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: one pass over a class's call sites per label passed, only for a class that is a variant of the per-type plan; no hot path touched.
work: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: nothing new per seam or per mock root.
removes: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: frees no refusal; fixes the NestRoot creation-order row (8 checks seeds, ga, 9409942).
mt200f16: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: e53d27704f5b8d0613f77d1abf3c58a72677b6f5: the gd self-cycle refusal, then the unrun lines (productivity), then row 44.
