# Head 4bd0dcc6756f9e360b06fddc233256f3c37acac3 (claude/promotion-loop-autoclosure-guard, on line a1e1a509379cd25f6f590f7dcb08035370a37ee5)
Removes the 3 lines the auditor found unexecuted on a1e1a5093 (MockLowering+Signature 270-274): RootSignature.sendableAutoclosureBindings lost its reader in 75218447a; its one remaining use, MockHomes.oneCall's guard, now checks uncoveredRootParameters for an @Sendable autoclosure directly (the passed-up-builders guard above it already refuses what the getter's builder loop listed). Same behavior.
tests: SafeDIToolMockTests and SafeDIToolNodeRecordsTests (3055 tests): pass except the 3 SafeDIToolPublicMockHoleHostLoopTests cases already in board/short-gate/known-line-reds.txt.
lint: clean (./CLI/lint.sh).
coverage: the getter and its 3 unexecuted lines are deleted; the one changed guard line runs in every one-call home test (SafeDIToolMockHomeTests).
values: no generated text changes.
speed: no hot path touched (one scan of the root's uncovered parameters in place of building a dictionary).
removes: none: no tree declaration; it deletes a dead getter of the records path.
mt200f16: not measured; the change under Sources replaces one dictionary build per one-call home check with one scan, and deletes a getter.
H1200: not measured, for the same reason as mt200f16.
work: nothing new per seam or per mock.
next: stack-frame budget on batch 260 (Check Async Frame Sizes red by 552 bytes), head by 09:30Z.
