# Hand-back: base 2403, cycleBuilderNameShared (12-07)

**Head:** 3df819af42f011a9938d822fb7cc7656e891b81b on claude/project-thread-nf6p5e-b2403: fix bfbae71f9, Format 45e98fdd5, merged with line 59bc7a1cb9c5458827d0e0958041b64406cbaa4a (no conflicts).

**Cause.** A variant of a cycle placed in two bodies got, as its children's map of enclosing function names, a copy of each body's whole map. One body named apart a function the child never closes on (B's own `SendableInstantiator<B>` named apart inside B's body), so the two bodies disagreed on a name no call beneath the child uses, and the world was refused (cycleBuilderNameShared).

**Change.** NodeRecords+Cycle.swift: a child's enclosing names keep only the functions that some call beneath the child closes on (`enclosing.filter { variantsClosedOn[child].contains($0.key) }`). No partition is needed.

**Values.** Value pass helper 3, both modes against 2.4.5: all 46 graphs equal (base 2403 12, base 1637 11, seam 1637 23; 6 to 97 probes each, 0 differing, no refusal, no compile failure). The graph fuzzer longRun on seeds 1637 and 2403 at the head passes with only seed 2403's listed known issue. The minimal shape's generated code equals 2.4.5's text exactly (new test). Seed 1637 is now accepted every way, so two fuzzer tests that wrapped it in withKnownIssue lose the wrapper and pass.

## Offer lines
tests: 3df819af42f011a9938d822fb7cc7656e891b81b: SourceRuleTests pass (119). New test generate_laysOutRootFromNodeRecords_whenTypeIsPlacedInBodiesThatNameAFunctionTheyEncloseApart (SafeDIToolNodeRecordsCycleTests, full text equal to 2.4.5, laid out from records) passes. Full suite on bfbae71f9: one new red, valueFailures_reportsOtherValues_whenFillReadsAnotherLevelOfACycleThanItsVisibleBuild ("Known issue was not recorded": seed 1637 now generates), fixed by dropping the withKnownIssue wrapper from it and from results_reportInlineDifference_whenKnownIssueDocumentsOnlyTheFillsDifferenceFromItsVisibleBuild; both pass on this head with compile verification.
lint: 3df819af42f011a9938d822fb7cc7656e891b81b: ./CLI/lint.sh --check clean.
coverage: 3df819af42f011a9938d822fb7cc7656e891b81b: 0 (Scripts/changed-line-coverage.sh 59bc7a1cb9c5458827d0e0958041b64406cbaa4a: "0 changed line(s) no test executed").
values: 3df819af42f011a9938d822fb7cc7656e891b81b: touched-values CLEAN, touched 0 of 3,045 against line 59bc7a1cb9c5458827d0e0958041b64406cbaa4a (board/touched-values/3df819af42f011a9938d822fb7cc7656e891b81b.txt); 46 graphs of base 2403, base 1637 and seam 1637 equal to 2.4.5 in both modes (value pass helper 3); minimal 2403 shape's text equal to 2.4.5.
speed: 3df819af42f011a9938d822fb7cc7656e891b81b: no hot path touched: one filter of a small dictionary per child of a cycle variant.
work: 3df819af42f011a9938d822fb7cc7656e891b81b: nothing new per seam or per mock; the filter makes the copied map smaller.
removes: 3df819af42f011a9938d822fb7cc7656e891b81b: none: frees base seed 2403 (cycleBuilderNameShared) and seed 1637 from the old engine.
mt200f16: 3df819af42f011a9938d822fb7cc7656e891b81b: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 3df819af42f011a9938d822fb7cc7656e891b81b: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 3df819af42f011a9938d822fb7cc7656e891b81b: K8 base 4090 + seams 757, 1267, 1937 as one head by Tue 02:00Z.
