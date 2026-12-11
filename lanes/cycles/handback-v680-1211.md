# Hand-back: seed 9119680 wrong value (row 75), 2.4.7, 12-11

**Head:** 7d66d510a300dcffe46698c15c48781cbd4c1282 on claude/project-thread-nf6p5e-v680. It is one commit, d3439023b802016ee698da205dd394beccfef252, on line batch 313 0119238f4af2a25c1d219e81ab9bd8dd35aa936b, merged with line batch 314 b47ea124466f21d974a7a51167a3a37d8a2030a0.

**Row:** row 75, graph fuzzer seed 9119680, a wrong value in a mock (stamped mode). It was bisected to cycles' cd0cb5a67. The mock top's `__safeDI_reader(…)` passed nil for the onlyIfAvailable label `cycle6Tag`, where 2.4.5 passes the top's override (`tag_lazilyInstantiated`). Probes `CycleA.mock(cycle6Tag)` and every field differed.

**Cause.** cd0cb5a67 made a configured constant (a type whose `SafeDIMockConfiguration` has a default-argument field) "built in its callers' body" in any mock world with a cycle (NodeRecords.isBuiltInCallersBody). Emission still writes such a constant its own function where the mock root's body calls it. That call then had no name for the onlyIfAvailable label the root binds apart, so it passed nil.

**Fix.** A configured constant keeps its own function where the mock root's body calls it, in a world with a cycle too. One condition in NodeRecords.isBuiltInCallersBody: `world.cycleFacts == nil || world.calls(of: world.rootVariant).contains(variant)`. A configured constant that only the cycle's functions build still reads the label as its caller's parameter, as before (corpus seed 757's `S757_Cycle4Reader`).

**Test.** mock_passesTopsOverrideToConfiguredConstant_whenCycleBuildsConstantAgainBeneathDeclarationOfItsLabel (SafeDIToolNodeRecordsMockOnlyIfAvailableTests). The hand fixture is Screen/Detail/Reader/Tag/Stamp/Service, and the test pins the whole mock. The top passes `tag_lazilyInstantiated`, and the cycle passes its own `tag`.
## Offer lines
tests: 7d66d510a300dcffe46698c15c48781cbd4c1282: SourceRuleTests pass on 7d66d510a (123 tests). On d3439023b, touched suites with filter SafeDIToolMockTests|NodeRecords|OnlyIfAvailable|Cycle|SourceRule: 4,652 tests in 306 suites pass, with 4 known issues. SafeDIToolNodeRecordsMockOnlyIfAvailableTests: 40/40 pass. The merge of b47ea1244 was clean, with no conflict.
lint: 7d66d510a300dcffe46698c15c48781cbd4c1282: ./CLI/lint.sh clean (push hook).
coverage: 7d66d510a300dcffe46698c15c48781cbd4c1282: the only changed source line is the return expression of NodeRecords.isBuiltInCallersBody. It runs in the new test and in every mock suite above.
values: 7d66d510a300dcffe46698c15c48781cbd4c1282: seed 9119680 against 2.4.5 with the head's release tool: 0 wrong in both modes (117 stamped and 105 unstamped probes). It was red stamped before the fix. The hand fixture is GREEN in both modes. touched-values CLEAN (1 touched, public/714, equal in both modes, against line b47ea1244). freed-graphs --changed CLEAN: the head changes no hunt graph's code, newly refuses 0 and newly hangs 0 (14,622 graphs). laid-out-compile CLEAN (421 laid out, compile and pass).
speed: 7d66d510a300dcffe46698c15c48781cbd4c1282: one lookup in the root variant's calls, and only for configured constants in a mock world with a cycle.
work: 7d66d510a300dcffe46698c15c48781cbd4c1282: nothing new per seam or per mock root.
removes: 7d66d510a300dcffe46698c15c48781cbd4c1282: frees no refusal; fixes row 75's wrong value (seed 9119680).
mt200f16: 7d66d510a300dcffe46698c15c48781cbd4c1282: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 7d66d510a300dcffe46698c15c48781cbd4c1282: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 7d66d510a300dcffe46698c15c48781cbd4c1282: row 44 with row 67's graphs, then the unrun lines (productivity).
