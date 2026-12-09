# Head 25e668c47ad32de55e0d1f0e956aefe86f852851 (claude/promotion-loop-sync-task-local, on line 46ac0cb1e4ae0052352c998701e60e1282ea899b; replaces 07f4f194a76a231267e62fd4bfb1471d498f6a40)
Fixes the Xcode 26 signal 6/10/11 crashes (every synchronous TaskLocal.withValue in a synchronous never-inlined frame; SourceRule syncTaskLocalScopeInAsync enforces it) and brings Check Async Frame Sizes under budget: the no-names oracle in DependencyTreeGenerator.lowering now runs in its caller after lowering returns (lead's direction 09:08Z), so no lowering nests in another.
tests: 25e668c47ad32de55e0d1f0e956aefe86f852851: SourceRuleTests pass; touched suites SourceRuleTests, MockWorldsLayout, NodeRecords, MockWorldsSharing (1024 tests) pass except the 2 known-failing SafeDIToolNodeRecordsFilledCallForwardingTests cases (builderLoopTakesCycleParameters, board/short-gate/known-failing); ReadsFromAbove and 4 fuzzer draw suites passed on 07f4f194a; all test targets build (Linux, Swift 6.2).
lint: 25e668c47ad32de55e0d1f0e956aefe86f852851: clean (./CLI/lint.sh).
coverage: 25e668c47ad32de55e0d1f0e956aefe86f852851: not measured; the moved oracle lines run in the same oracle tests as before (only their caller changed); the new if in the caller runs whenever a root with no names is lowered clean under the oracle.
values: 25e668c47ad32de55e0d1f0e956aefe86f852851: no generated text changes (the oracle runs only in tests); touched-values below.
speed: 25e668c47ad32de55e0d1f0e956aefe86f852851: no hot path touched; frame check (release SafeDITool, batch 260 2bb8a2c79655e2cc43befd84788675c6bcac5188 merged with this head): deepest chain 238,632 bytes vs budget 262,144 (line alone 262,696; with 07f4f194a 270,424); lowering 41,120 bytes (was 63,280).
removes: 25e668c47ad32de55e0d1f0e956aefe86f852851: none: no tree declaration touched.
mt200f16: 25e668c47ad32de55e0d1f0e956aefe86f852851: pending (no generation loop changed; rows to follow from rows-246.sh)
H1200: 25e668c47ad32de55e0d1f0e956aefe86f852851: pending (no generation loop changed; rows to follow from rows-246.sh)
work: 25e668c47ad32de55e0d1f0e956aefe86f852851: nothing new per seam or per mock.
next: async-frame-check.py closure edges (2.4.8); VH1 slot if open.
