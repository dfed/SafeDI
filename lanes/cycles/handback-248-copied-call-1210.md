# Hand-back: copied call beneath its fill (row 11 c2/c3/c6/c7) with c4/c5, 2.4.8, 12-10

**Head:** 3dd89551ef675f8cdc8817d72254f040b2f98e3e on claude/project-thread-nf6p5e-248-copied-call: batch 294 (2ebf4dcd5, which holds fills' refusal e9b37d2cb and the 2.4.8 line a90000816) + cycles' c4/c5 head cba182efa + two commits.

**Red:** row 11's cells c2/c3/c6/c7 (a public mock call's fill builds a type the root builds too, or builds the call again): on line bd8a4d5d2, stamped 8 of 8 wrong, unstamped 2 of 8 (c3) against 2.4.5. 2.4.7 refuses the class (fills' e9b37d2cb, `fillsDropConfiguration`). Lead (04:33Z): fix it for 2.4.8 together with c4/c5, lift the refusal, match 2.4.5.

**Causes.** (a) c3: one `Panel` call declaration was placed both outside the fills (reads `Router`'s overrides) and beneath its own fill (none), so one of them read the wrong configuration. (b) c2/c6/c7, stamped: a loop of builders inside a fill used the entered-level form with one stored configuration, so every lap shared one default; 2.4.5 builds the loop inside a fill plainly.

**Fix.** (1) `TypeFactsWalk.isCopiedBeneathFill`: a call of another module's public mock beneath a fill that a route outside the fills reaches too is copied whole, with its fills: the call outside reads the caller's overrides, the copy reads none, as 2.4.5. `buildsTreeRecordsMake` accepts a parent outside the fill's tree that is a fill or is reached only through fills (such a body reads no override either). (2) `MockEnteredSlots`: a fill that takes the entered places counts as built beneath an edge the configurations leave out, and `mockArgumentsHanded` enters a node a fill hands a new configuration `.leavingOut`, so each lap builds with its own defaults. (3) `fillsDropConfiguration` and its walk are removed. `holdsFillCopies` moves to `NodeRecordWholeWorldFacts` (a row world holds no fill).

**Values.** Value kit vs 2.4.5, 40 graphs (all 26 row-11 cells, c2-c7 pmock+seam, the two re-entry graphs): 0 wrong stamped (882 probes) and unstamped (541 probes). Graphs whose text changes: the 3 graphs 2.4.7 refuses (now laid out) and the two re-entry graphs (the root's call now takes its `f` override, as 2.4.5's mock does); all in that kit run.

**Tests.** Fills' three refusal tests now pin the full output (renamed mock_buildsCallAgainBeneathItsFillReadingNoOverride_…, mock_buildsLoopInsideFillWithItsOwnDefaults_…, mock_buildsLoopThroughFillWithItsOwnDefaults_…; loop fixtures gained a default-valued `Tag`). New: mock_readsOverrideOnlyInCallOutsideFills_… and mock_buildsEachLapsOwnDefaults_… (values described; each fails with its half of the fix reverted), mock_copiesTypeBeneathFill_whenTypeTheRootBuildsTooHoldsTwoChildrenThatBuildOneType. FillReentryCycleTests: the re-entry output re-pinned, the cycleVariantsPartitionApart refusal test now pins output (2.4.5 values per kit). NOTE: the in-tree walk now shares loop defaults too, so a value test against the walk cannot show this fix; the tests assert the description.

## Offer lines
tests: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: SourceRuleTests pass. Touched suites run (filter PublicMock|Fill|TypeFacts|MockWorlds|SourceRule|Loop|EnteredSlot|MockCycle|CycleWalk|Seam, 4,184 tests on 347a7cb66): only failures were the two FillReentryCycleTests this change re-pins (now passing on 3dd89551ef675f8cdc8817d72254f040b2f98e3e with compile checks on) plus 10 known issues. The two value tests each fail with their half of the fix reverted.
lint: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: ./CLI/lint.sh clean (no change), push hook passed.
coverage: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: Scripts/changed-line-coverage.sh vs 2ebf4dcd5 (includes cba182efa's lines): 0 changed lines unexecuted.
values: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: value kit vs 2.4.5 on 40 graphs (26 row-11 cells, c2-c7, re-entry 1/2) 0 wrong both modes. touched-values CLEAN (touched 0 of 3,045) against line a90000816. laid-out-compile CLEAN: 421 laid out, 421 compile and pass, 0 still refused.
speed: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: no hot path touched beyond worlds with a public mock call beneath its own fill (copied nodes there, as 2.4.5 writes them); one root walk per fill tree checked, built only when a node has a parent outside the tree.
work: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: nothing new per seam or per mock root outside worlds that copy beneath a fill.
removes: none: refusal fillsDropConfiguration (fills' e9b37d2cb) removed; lifts row 11 c2/c3/c6/c7 and c4/c5 for 2.4.8.
mt200f16: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 3dd89551ef675f8cdc8817d72254f040b2f98e3e: fuzzer roll for the copied call and the fill's loop (smallest graphs kfx2 c3-pmock, c2-pmock handed to checks).
