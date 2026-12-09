# Hand-back: FillFindingsFromFacts 346 and 702 covered, 12-09

**Head:** 43369376425fbaf7297fd4d7fc31d706c6bcc417 on claude/project-thread-nf6p5e-fill-findings-cov (test-only commit 590505e04 on 46ac0cb1e, merged with line 844631299). No change under Sources or Plugins.

**Ask (lead):** FillFindingsFromFacts.swift lines 346 and 702 (numbering at 46ac0cb1e, same on the merged head) run in no test; cover or remove, no exemption.

**Both are reachable, so both stay, each with a test.**
- **346** (facts' fills made again leaving out labels a fill's tree reads only as its place's own wrapper): generate_passesUpSendableWrapperBesideThePlacesOwnWrapper_whenFillReadsOneLabelOnlyAsThatWrapperAndAnotherAsASendableWrapper (SafeDIToolNodeRecordsHandedMemoTests). Seam Hub fills Outer's Gizmo place; GizmoImpl reads `token` only as Outer's `LazilyInstantiated<Token>`, and SendReader beneath it reads `badge` (deferred by Inner for Leaf, passed up by Hub) as a `SendableLazilyInstantiated`, which makes the seam's root ask the facts for its fill findings. Whole output pinned and compiled; root laid out from records, no differences. Values checked by reading: SendReader reads Hub's wrapper, GizmoImpl reads Outer's own wrapper, Outer gets `badge.instance`.
- **702** (alias that keeps its fulfilling property's label inside a Sendable function): generate_throwsSendableWrapperReadBesidePlainMemo_whenTreeReadsSendableWrapperThroughAliasInsideSendableInstantiator (SafeDIToolSeamPassedUpDeferredFieldTests), the alias twin of the existing non-alias refusal test, same error text.

Both lines confirmed hit by a temporary print (not committed).

## Offer lines
tests: 43369376425fbaf7297fd4d7fc31d706c6bcc417: SourceRuleTests pass. SafeDIToolSeamTests and SourceRuleTests run on 590505e04 (2,020 tests): 4 failing tests, all on board/short-gate/known-failing/46ac0cb1e4ae0052352c998701e60e1282ea899b.txt. On the merged head the two new tests, SafeDIToolNodeRecordsHandedMemoTests and SourceRuleTests pass.
lint: 43369376425fbaf7297fd4d7fc31d706c6bcc417: ./CLI/lint.sh clean, no changes.
coverage: 43369376425fbaf7297fd4d7fc31d706c6bcc417: no change under Sources or Plugins; FillFindingsFromFacts.swift 346 and 702 now run in a test.
values: 43369376425fbaf7297fd4d7fc31d706c6bcc417: no change under Sources or Plugins. laid-out-compile CLEAN: 424 laid out, 414 compile and pass, 2 still refused.
speed: 43369376425fbaf7297fd4d7fc31d706c6bcc417: no change under Sources or Plugins.
work: 43369376425fbaf7297fd4d7fc31d706c6bcc417: nothing new per seam or per mock root (test-only).
removes: 43369376425fbaf7297fd4d7fc31d706c6bcc417: covers FillFindingsFromFacts 346 and 702 (coverage share).
mt200f16: 43369376425fbaf7297fd4d7fc31d706c6bcc417: no change under Sources or Plugins.
H1200: 43369376425fbaf7297fd4d7fc31d706c6bcc417: no change under Sources or Plugins.
next: 43369376425fbaf7297fd4d7fc31d706c6bcc417: cycles waits on lead or place tree for the next row.
