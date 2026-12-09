# Refusal test for OnlyIfAvailable line 489 (onlyIfAvailableAnsweredApart, hidden label pinned at the other call), cad9698a96e655e582be92e0b4db062474563341

Head: cad9698a96e655e582be92e0b4db062474563341, branch claude/project-thread-iggd67-oia489-refusal-test. Test-only: one commit on line 283f49ec6abe4e2793d96a19d5fa0338c59dfe8c (the 12:30Z cut, line since 12:46Z). The lead asked for this through the coordinator at 11:40Z, as a race with derisk and cycles; the graph was found at 12:06Z and posted on board/refusals-left-247.md.

What it adds: SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests.mock_refusesRoot_whenScopeBeingBuiltHidesLabelPinnedAtOtherCallInWorldWithCycle. It is the first test to reach the throw at NodeRecords+OnlyIfAvailable.swift:489, which the 0-hit sweep (16,768 corpus graphs plus 6,220 unit graphs) never reached. It checks the full error text: "SafeDI cannot yet generate code for `Root`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph."

The shape (8 types): the mock root Root builds Pinner, then Holder.
- Pinner requires `token: Badge`. That pins the `token: Token?` that Reader receives only if available beneath Pinner, so the read gets nil there.
- Holder builds Token. Token builds Reader through its builder while Token is still being built, which hides the mock root's `token` from that call.
- Spinner's builder loop makes the world hold a cycle (holdsCycle).
Reader's read is answered nil alone at every call, so answersPerCall is false. Neither the callee nor the caller takes the label as a parameter at every read, so line 489 throws.

Checked with a probe tool built from line 62045671f, with a marker at the throw. It printed label=token, takesAll=false, callerTakes=false, perCall=false, and answers optionalValue:2, optional:2 (nil only), then threw at 489. No other refusal site fired.

What 2.4.6 does with the same graph: it generates the mock and passes `T0(t3: nil)` (here `Reader(token: nil)`) at both calls. So this refusal is stricter than needed, and a guard that accepts calls answered nil alone could generate it (told derisk, who owns 489's guard).

tests: cad9698a96e655e582be92e0b4db062474563341: SourceRuleTests pass. SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests + SourceRuleTests on the head: 125 tests in 2 suites, all pass (12:47-12:53Z). The new test also passed on lines 62045671f and 7836b036d. The cut added seed 938's test at the same place in the file; both are kept.
lint: cad9698a96e655e582be92e0b4db062474563341: ./CLI/lint.sh --check passed (0/1056 files need formatting), and the pre-push hook passed on push.
coverage: cad9698a96e655e582be92e0b4db062474563341: no change under Sources or Plugins; nothing to cover.
values: cad9698a96e655e582be92e0b4db062474563341: no change under Sources or Plugins (test-only head); no values run needed.
speed: cad9698a96e655e582be92e0b4db062474563341: no change under Sources or Plugins.
removes: cad9698a96e655e582be92e0b4db062474563341: none (test only).
mt200f16: cad9698a96e655e582be92e0b4db062474563341: no change under Sources or Plugins.
H1200: cad9698a96e655e582be92e0b4db062474563341: no change under Sources or Plugins.
work: cad9698a96e655e582be92e0b4db062474563341: nothing new per seam or per mock (test only).
next: cad9698a96e655e582be92e0b4db062474563341: back to the lead's list for iggd67. The graph is lanes/iggd67/oia489-graph.swift for derisk's guard work.
