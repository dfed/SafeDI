# Head 07f4f194a76a231267e62fd4bfb1471d498f6a40 (claude/promotion-loop-sync-task-local, on line 46ac0cb1e4ae0052352c998701e60e1282ea899b)
Fixes the Xcode 26 signal 6/10/11 crashes: every Dec 6 signal-6 log reads "freed pointer was not the last allocation" (a synchronous TaskLocal.withValue inlined into an async function). Every synchronous scope now goes through TaskLocal.withValueInItsOwnFrame (@inline(never)); SourceRule syncTaskLocalScopeInAsync now fails any synchronous withValue outside a synchronous @inline(never) function (Sources, Plugins, Tests/SafeDIToolTestSupport).
tests: 07f4f194a76a231267e62fd4bfb1471d498f6a40: SourceRuleTests pass; SourceRuleTests (120, incl. new rule cases) pass; touched suites ReadsFromAboveTests, SafeDIToolGraphFuzzerSendableChildWithDefaultDrawTests, DenseCycleDrawTests, SharedCallCallerFormsTests, CycleMockBindingsDrawTests pass; all test targets build (Linux, Swift 6.2.3).
lint: 07f4f194a76a231267e62fd4bfb1471d498f6a40: clean (./CLI/lint.sh).
coverage: 07f4f194a76a231267e62fd4bfb1471d498f6a40: not measured; each changed line under Sources is an existing call renamed to withValueInItsOwnFrame at the same site, and the new 3-line helper runs wherever those sites run.
values: 07f4f194a76a231267e62fd4bfb1471d498f6a40: no generated text changes.
speed: 07f4f194a76a231267e62fd4bfb1471d498f6a40: no hot path touched (one non-inlined call per task-local scope, at test-observer and oracle sites).
removes: 07f4f194a76a231267e62fd4bfb1471d498f6a40: none: no tree declaration touched; the head changes how task-local scopes are set, not the tree path.
mt200f16: 07f4f194a76a231267e62fd4bfb1471d498f6a40: not measured; the change under Sources only routes each existing synchronous task-local scope through one non-inlined call, and no generation loop changes.
H1200: 07f4f194a76a231267e62fd4bfb1471d498f6a40: not measured, for the same reason as mt200f16.
work: 07f4f194a76a231267e62fd4bfb1471d498f6a40: nothing new per seam or per mock.
next: stack-frame budget on batch 260 (Check Async Frame Sizes red by 552 bytes), head by 09:30Z.
