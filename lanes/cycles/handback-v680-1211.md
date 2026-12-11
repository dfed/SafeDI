# Hand-back: seed 9119680 wrong value (row 75), 2.4.7, 12-11

**Head:** b1aa8fc0f3627f5dc09f2be489694cceb28f3543 on claude/project-thread-nf6p5e-v680, on line batch 314 b47ea124466f21d974a7a51167a3a37d8a2030a0. Against the line it changes one emission function and adds tests. The earlier head 7d66d510a (a NodeRecords change) is replaced: a reader found a sibling graph (Root builds Reader and Screen) where it made a wrong value.

**Row:** row 75, graph fuzzer seed 9119680, a wrong value in a mock (stamped mode). It was bisected to cycles' cd0cb5a67. The mock top's `__safeDI_reader(…)` passed nil for the onlyIfAvailable label `cycle6Tag`, where 2.4.5 passes the top's override (`tag_lazilyInstantiated`).

**Cause.** cd0cb5a67 made a configured constant "built in its callers' body" in any mock world with a cycle. Emission still writes such a constant its own function where the mock root's body calls it. That function's construction read the label as the function's own body sees it, where no call passes it, so it spelled nil instead of the name the mock root binds apart.

**Fix.** TypeKeyBody+Spelling `spelledArgumentValues`: the construction a function returns, where only the mock root's body calls that function, reads as the root's body does (`PlaceRead.readInRootBody`), and a read that names the root's name apart (`rootBodyLabel`) never collapses to nil. The function captures that name. A construction made earlier in the function (an inline value of a Holder) reads what the function's body sees, as before. Records are unchanged from the line.

**Tests.** In SafeDIToolNodeRecordsMockOnlyIfAvailableTests: mock_passesTopsOverrideToConfiguredConstant_whenCycleBuildsConstantAgainBeneathDeclarationOfItsLabel (re-pinned; the top passes `tag_lazilyInstantiated`, the cycle its own `tag`), and new mock_passesTopsOverrideToConfiguredConstant_whenMockRootOutsideCycleBuildsConstantCycleMemberBuildsAgain (the reader's sibling shape). The suite passes 41/41.

**Found and not fixed.** The second reader found graphs that differ from 2.4.5 the same way on the line, not changed by this head: a wrapped Reader at the mock root whose value depends on the order of the root's properties (w4, w5), a wrapped Reader at the root and in Screen (u7, u8), and x1 to x3. Fixtures: /root/pt/v680read2/keep in the cycles container, notes lanes/cycles/read-v680-2.md. Reported as a new row. No fuzzer roll is added: the seed is a corpus seed already.

Read by: independent reader subagent (second, on b1aa8fc0f); question: does the emission change fire on any graph where the function's construction should read its own body's name, or leave any sibling of the seed wrong?; verdict: no graph found where the change fires wrongly; the neighbours it found are the same on the line; notes: lanes/cycles/read-v680-2.md
## Offer lines
tests: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: SourceRuleTests pass. Touched suites on b1aa8fc0f (filter SafeDIToolMockTests|NodeRecords|OnlyIfAvailable|Cycle|SourceRule|TypeKey): 4,770 tests in 309 suites pass, with 4 known issues. SafeDIToolNodeRecordsMockOnlyIfAvailableTests 41/41.
lint: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: ./CLI/lint.sh clean (push hook).
coverage: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: the changed lines of spelledArgumentValues run in every mock suite above; readsRootName's true arm runs in both new and re-pinned tests.
values: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: seed 9119680 against 2.4.5 with the head's release tool: 0 wrong in both modes (117 stamped and 105 unstamped probes). The hand fixture and the reader's sibling graphs v4, v4h, v4i: GREEN in both modes. touched-values CLEAN (touched 0 of 3,045 graphs, against line b47ea1244). laid-out-compile CLEAN (421 laid out, compile and pass). freed-graphs --changed --extra CLEAN: the head changes no graph's code in 509 hunt and extra graphs, newly refuses 0 and newly hangs 0.
speed: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: one comparison per call statement spelled; nothing new per seam or per mock root.
work: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: nothing new per seam or per mock root.
removes: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: frees no refusal; fixes row 75's wrong value (seed 9119680).
mt200f16: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: b1aa8fc0f3627f5dc09f2be489694cceb28f3543: row 44 with row 67's graphs, NestRoot re-offer.
