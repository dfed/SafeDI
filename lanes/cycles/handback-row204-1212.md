# Hand-back: row 204 (loop member placed only inside a public mock call's fill), 2.4.7, 12-12

**Head:** 9573dfa626bc896944947385245112727a3f28cc on claude/project-thread-nf6p5e-row204. It contains line ed9b6cf4f63a6aa9e0eb5856f292cdcc59fde165 (merge 493cb1ee7, clean).

**Row.** 204: VH2 mutB4-rg-row11-c2-cycle-member-built-outside-pmock__m2 (lanes/value-harness/read-review/suspects/mutB-new/), mock doesn't compile on the line ("'SafeDIMockConfiguration' is not a member type of class 'App.Meter'"). Triage: lanes/place-tree-removal/triage-rows-202-204.md.

**Cause.** The mock root's `Dial` closes on the `Dial` place that only the fill `LiveNavigator` of `Panel`'s public mock call builds. `mockConfigurationItems` (NodeRecords+MockConfigurations.swift) skips closers and does not descend into a place whose built record is nil or a public mock call. So `Meter`, the loop's other member, never got its configuration declared, while `Dial`'s configuration names it.

**Fix (7107263be).** The configuration walk gathers the places reached only beneath such skipped places (`placesEnteredOnlyInsidePublicMockCalls`). A closer outside the calls that closes on one of them enters that place once, from the first such closer in body order. The lead's ruling for this row was to fix the walk and not restore the refusal.

**Test.** SafeDIToolNodeRecordsPublicMockCallTests `mock_declaresConfigurationOfLoopMember_whenOnlyPlaceOfLoopMemberIsInsideFillOfPublicMockCall(rootDeclaresDialFirst:)`, both orders of Root's properties, with full text. Router-first fails without the fix. 9573dfa62 re-pins its two texts to the line's left-out laps (the line's batch 337 change in loops inside fills), plus a trailing newline.

**Found and not fixed.**
- No fuzzer roll for this defect yet. It goes with the mock loop head (06:00Z), which draws loops inside public mock fills.
- v5 below (the fill takes `SendableInstantiator<Dial>`): the line ed9b6cf4f and this head both refuse the mock ("mock built after records refused (notLaidOut)"), where 2.4.5 generates it. This head doesn't change that. Graphs: /mnt/project-files/lanes/cycles/graphs/row204-v5/. It is a new row for the mock loop head.

## Offer lines
tests: 9573dfa626bc896944947385245112727a3f28cc: touched suites (filter PublicMock|CallingMock|MockConfiguration|NodeRecordsMock|SeamHole|SourceRule|MockTests) on 493cb1ee7: 3,749 tests in 204 suites, 5 known issues; the only failure was this change's own test, whose two texts 9573dfa62 re-pins, and that test now passes. SourceRuleTests pass.
lint: 9573dfa626bc896944947385245112727a3f28cc: ./CLI/lint.sh --check clean (push hook).
values: 9573dfa626bc896944947385245112727a3f28cc: value kit, release tool, both modes against 2.4.5, on the row's graph and the reader's neighbours (/root/pt/r204v: v1 router first = row 204's graph, v2 dial first, v3 public mock root, v4 two closers in different branches in both orders, v6 three-member loop, v7 nested public mock call): all 7 equal. v5 (Sendable fill, both orders): refused by both this head and the line, see above.
speed: 9573dfa626bc896944947385245112727a3f28cc: one walk of the root's places per mock root, each place visited at most twice (inside and outside).
work: 9573dfa626bc896944947385245112727a3f28cc: nothing new per seam or per mock.
removes: 9573dfa626bc896944947385245112727a3f28cc: row 204's mock compiles, equal to 2.4.5.
next: 9573dfa626bc896944947385245112727a3f28cc: cycles area head 06:00Z; mock loop head with row 214 A+B; loop-mates re-offer fixing 30085339-min and 8542082-reduced.

Read by: an independent reader subagent; question: is the fix right and complete (wrong or duplicate configurations, determinism, missed shapes, expected texts compile, style); verdict: no misgeneration found by reading. It asked for a fuzzer roll and runs of four neighbour shapes: the shapes are run above (equal to 2.4.5 or pre-existing on the line), and the roll goes with the mock loop head; notes: lanes/cycles/read-row204.md
