# Hand-back: loop mates (rows d2/c3/d1mo, 138, 139), 2.4.7, 12-11

**Head:** 48ca5c50183a8c7806757ecd908b73280df64451 on claude/project-thread-nf6p5e-loopmates. It contains line 384b0acac0764d8129f3c572b5f1d210f3b482b4 (row 44 is on it): merges 48ca5c501 (line 384b0acac; NodeRecords by hand: the line moved the made-again rebinding loop into wrapMatesMadeAgainThroughReceivedFunctions(), and this change's per-chain check and production two-ways pass go in the same places of the moved code, the same 177-line diff), ae471fcc8 (line 2fdaf2df4, clean) and 41d72fa88 (line fd062ad76; NodeRecords merged by hand, where both sides add a function beside twoWaysParameters, the per-chain caller check and the line's captured-label filter, and both are kept).

**Rows.**
- d2/c3: production loop mates (read-r44.md).
- d1mo: production part only. Its mock doesn't compile on the line either and goes to the mock loop head.
- 138: m305, the per-type plan merging screens whose `_received` call different panels.
- 139: min421.
- Reader graphs m3 (`__safeDI_panelBuilder_received_(childBuilder:)` dropped childBuilder) and fz 8588/9205/12467, fz2 19563/20752, fz3 46137/48874 (not compiling on the line).
- Row 158 (s5-600081, s5-600288: wrong badge on the line): merged with the line, whose second walk drops the root's `_received` functions where the first refuses, both are laid out equal to 2.4.5 (walk depth 7).

**Cause.** A `_received` function declared in Row's body is a calling function. A closer from a class hoisted to the root named it by its name and resolved to the root's same-named function. Production two-ways frames also took no label from their callers, where a mock's did.

**Fix.**
- TypeKeyBody+Placement hoists calling functions called from place classes outside nested mode (ff887f534).
- A mate handed by the body's caller is handed on, not made again with the body's declarations (d3491f934, e8271211d). A moved received function is named apart from the root's.
- Production two-ways frames take a label their callers take, as a mock's do (b3cdd0829).

**Guards** (each from a reader graph):
- A production mate made again across chains is judged on each chain by where its place is (99394263f, replacing 5a0cb4f80's R1 and 8bec61ce7). It refuses (cycleMemberBuiltTwoWays) where the type's tree would read another chain's declaration (m7a, m10a = 600366).
- A closer handed a label that its place's panel reads elsewhere refuses the walk through the root's functions (m4a; 600081/600288); the line's second walk then lays those roots out right.

**Tests** (SafeDIToolNodeRecordsLoopMatesTests unless named otherwise):
- generate_handsEachRowItsOwnBadge_... (d2/c3, value oracle vs 2.4.6).
- generate_handsEachRowsChildItsOwnBadge_whenScreenFunctionEveryPanelCallsTakesRowsChildBuilder (m3, oracle plus a badge probe).
- Refusals:
  - generate_refusesRoot_whenScreenMakesChildAgainWhoseFunctionCapturesBadgeARowDeclares (m7a)
  - generate_refusesRoot_whenScreenMakesOtherPanelAgainHandingBadgeARowDeclaresBetween (m10a)
- generate_handsRowsChildItsOwnBadge_whenRowDeclaresChildBuilderAboveScreenClosingOnRootsPanel (600081 minimized; the parent and line 2fdaf2df4 gave the Row's Child root.badge): pinned text, badge probe against 2.4.6's code. A whole-root probe differs from 2.4.6 only in which Instantiator<Panel> instances are shared (builders holding the same values).
- min421 and m305 tests.
- Re-pins:
  - SafeDIToolReceivedBuilderCycleTests generate_handsEachMembersReceivedFunctionTheValueItsBuildHolds_whenLoopIsBuiltInPlainAndSendableBuildsOfOneType: its `_received` functions nest inside the flow functions; same values.
  - The two-ways parameter work count in SafeDIToolNodeRecordsCycleTests: [2_651, 5_301, 10_601, 21_201], still linear.

## Offer lines
tests: 48ca5c50183a8c7806757ecd908b73280df64451: touched suites (filter SafeDIToolMockTests|NodeRecords|LoopMates|ReceivedBuilderCycle|Cycle|SourceRule|TypeKey|Placement|Received): 4,798 tests in 312 suites pass, 3 known issues (fuzzer remedy suite, as on the line). SourceRuleTests pass.
lint: 48ca5c50183a8c7806757ecd908b73280df64451: ./CLI/lint.sh clean (push hook).
coverage: cdb802476ffebdfb3de4d47dfd413a6dd2eb4505: Scripts/changed-line-coverage.sh --first 'LoopMates|NodeRecordsCycle|ReceivedBuilderCycle' against line 2fdaf2df4: 10,184 tests pass, 0 changed lines unrun. The later commits are a line merge (both sides' functions kept, each covered on its own side) and a test.
values: 48ca5c50183a8c7806757ecd908b73280df64451: own graphs (kit lmfinal, 11 graphs, release tool, both modes against 2.4.5): 10 clean. d1mo's mock doesn't compile on the line either, so it goes to the mock loop head. m305, min421, m3fz4_100421 and m3s2fz6_300231 match 2.4.5 by probe. The reader's 8 reads cover 1,448 graphs (fuzzer pools plus 157 fresh s5): no accepted graph is wrong against 2.4.5 (depth 7, depth 8 where needed), and no graph the parent got right is refused.
speed: 48ca5c50183a8c7806757ecd908b73280df64451: per-chain walks are bounded at 64 steps and run only for made-again mates in loops built two ways. The labels declared outside the root are mapped once per world, lazily.
work: 48ca5c50183a8c7806757ecd908b73280df64451: nothing new per seam or per mock; generate_foldsEachVariantsParametersOnce_whenRootHoldsGrowingNumberOfCyclesWhoseMemberIsBuiltTwoWays counts the two-ways parameter work, its count is re-pinned at [2_651, 5_301, 10_601, 21_201] over the doubling sizes, still linear.
removes: 48ca5c50183a8c7806757ecd908b73280df64451: lays out d2, c3, d1mo (production), m305 (row 138), min421 (row 139), m3 and the 7 reader graphs that didn't compile on the line; row 158's two graphs equal 2.4.5.
mt200f16: 48ca5c50183a8c7806757ecd908b73280df64451: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 48ca5c50183a8c7806757ecd908b73280df64451: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 48ca5c50183a8c7806757ecd908b73280df64451: mock loop head (tier omissions b6/d2/d3, row 134, row 142, d1mo mock) Sat 01:00Z; Sendable cycle D-22/23/24 + rows 167/168 Sat 03:00Z; row 158 laid out right Sat 06:00Z.

Read by: an independent reader subagent, eight reads (on the code before the fd062ad76 merge); question: does the head make any graph wrong, refused, or failing to compile that the parent (2859db2a8) got right, or newly accept a wrong value; verdict: reads 1-6 found newly accepted wrong or over-refused graphs, each fixed by a guard above; read 7 (99394263f) CLEAN; read 8 rejected a keep-the-capture variant that accepted 600081/600288 wrong, so the refusal stays (cdb802476 = read-7 code + line merge + one unreachable branch removed + a test); notes: lanes/cycles/read-loopmates.md
