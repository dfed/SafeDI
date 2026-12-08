# Hand-back: B9, four LazyCycleNearestDeclaration text failures (12-08)

**Head:** 74cee2fa6e87dc02e162d480244cbd6510b3a063 on claude/project-thread-nf6p5e-b9-repin (test-only, one commit on line 0725aaa5c9e2c3f2f76a020910ffc9a3bac12e96).

**Cause.** These four tests pinned the old tree walk's nested mock text. On the deletion line, node records lay out their mock roots, so `mock()` is now written in the flat entered-places form (`__safeDI_Entered`, `entering(slot, …)`). Nothing refuses and the code compiles, so only the pins were stale:
- generate_createsAliasOfParameterLabelAfterItsFulfillingSibling_whenScopeAboveClosedOnFunctionProvidesLabelOnlyAsLazilyInstantiatedInstance
- generate_passesNilToNestedClosedOnFunctionAndCreatesAliasInItsBody_whenScopeDeclaringItIsBuiltAsOuterFunctionsParameterLabel
- generate_passesNilToTypeBuiltAsLazilyInstantiatedParameterLabel_whenItReceivesLabelOnlyIfAvailable
- mock_passesNearestDeclaration_whenTypeBuiltTwoWaysIsBuiltAgainBeneathScopeDeclaringLabel

**Change.** The four mock expectations are replaced by the outputs the tests recorded (SAFEDI_TEST_RECORD_DIRECTORY). No source changes.

**Values.** Each test's graph was dumped with VH's unit-graph-dump patch and run through the value kit against 2.4.5, using the line's generator: 4 of 4 equal in both modes (stamped 63 probes, unstamped 36, 0 differing). Each test also compares its mock's values with a hand-built tree through its own probes, and passes.

## Offer lines
tests: 74cee2fa6e87dc02e162d480244cbd6510b3a063: SourceRuleTests pass. SafeDIToolLazyCycleNearestDeclarationTests: the four tests pass with compile checks on. Only generate_bindsAliasOfParameterLabelFromSiblingBuiltFirst_whenTypeDeclaringAliasIsBuiltInsideLabel stays red, as it is on the line (not touched here).
lint: 74cee2fa6e87dc02e162d480244cbd6510b3a063: ./CLI/lint.sh --check clean (push hook).
coverage: 74cee2fa6e87dc02e162d480244cbd6510b3a063: no source line changed (test-only).
values: 74cee2fa6e87dc02e162d480244cbd6510b3a063: test-only; the four graphs equal 2.4.5 in both modes (value kit, 63/36 probes, 0 differing).
speed: 74cee2fa6e87dc02e162d480244cbd6510b3a063: test-only, no source change.
work: 74cee2fa6e87dc02e162d480244cbd6510b3a063: nothing new per seam or per mock; test-only.
removes: 74cee2fa6e87dc02e162d480244cbd6510b3a063: none: closes cycles' half of green-line row B9 (call roots' writesSettledTree half is 486d00cf9).
mt200f16: 74cee2fa6e87dc02e162d480244cbd6510b3a063: no change under Sources or Plugins
H1200: 74cee2fa6e87dc02e162d480244cbd6510b3a063: no change under Sources or Plugins
next: 74cee2fa6e87dc02e162d480244cbd6510b3a063: unreached GeneratedCode arms (TypeKeyBody+NodeShapes bodyShape, RootFunction.outermostNames) by 10:00Z.
