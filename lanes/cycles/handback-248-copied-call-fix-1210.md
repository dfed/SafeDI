# Hand-back: fix of the copied-call red (CallingMockMirrorsProduction), 2.4.8, 12-10

**Head:** 2ef2f880d6d823c904975f889faef9aa96fb1605 on claude/project-thread-nf6p5e-248-copied-call-fix-247: one commit (cherry-pick of d915993f8) on the line 09e5e93c1db40a08245b40ebe5841b10af8446df (which holds 3dd89551e).

**Red:** SafeDIToolCallingMockMirrorsProductionTests, ...ReadsLessOfValueThanReenteredFunctionTakes (12 cases) and ...ReadsNoneOfValueCallerHoldsByValue (3 cases): the generated mock did not compile ("value of optional type 'Log?' must be unwrapped" at __safeDI_api2Builder_F(log: log)). Bisected by the integrator and the Mac to 3dd89551e.

**Cause.** 3dd89551e copied every public mock call beneath a fill that a route outside the fills reaches too. In the "built again through another call's fill" shape (F's fill Live2 builds G; G's fill LiveG builds F; Root builds F as `f` too) the inner F was copied, so it no longer re-entered the enclosing F call's level functions, which take Root's `log`; the copy passed Live2's optional `log` instead. The same change left the re-entering path (publicMockFilledCallRecords reenteredFrom, enclosingCallsReenteredByFills) unrun, which is most of CI's 24 newly unrun lines.

**Fix.** A call is copied only where a fill of the call builds it again through no other call (TypeFactsWalk.isBuiltAgainByOwnFill): row 11's c3 and the re-entry graphs still copy; a call built again through another call's fill re-enters, as before 3dd89551e.

## Offer lines
tests: 2ef2f880d6d823c904975f889faef9aa96fb1605: SourceRuleTests pass. SafeDIToolCallingMockMirrorsProductionTests, NodeRecordsPublicMockCallTests, FillReentryCycleTests, FillCrossingCycleTests: 241 of 241 pass on d915993f8 (same commit on batch 304), compile checks on (both mirrors tests included).
lint: 2ef2f880d6d823c904975f889faef9aa96fb1605: ./CLI/lint.sh --check clean.
coverage: 2ef2f880d6d823c904975f889faef9aa96fb1605: changed-line coverage and CI's 24 lines running; result added here.
values: 2ef2f880d6d823c904975f889faef9aa96fb1605: touched-values CLEAN (touched 0 of 3,045) against line 09e5e93c1. laid-out-compile CLEAN (157 laid out, 157 compile and pass). Value kit vs 2.4.5 on c2-c7 pmock+seam and re-entry 1/2 (14 graphs): 0 wrong both modes. 40-graph kit running.
speed: 2ef2f880d6d823c904975f889faef9aa96fb1605: one walk of a call's fill trees per call beneath a fill reached outside; no hot path touched.
work: 2ef2f880d6d823c904975f889faef9aa96fb1605: nothing new per seam or per mock root.
removes: 2ef2f880d6d823c904975f889faef9aa96fb1605: fixes the mirrors red of 3dd89551e.
mt200f16: 2ef2f880d6d823c904975f889faef9aa96fb1605: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 2ef2f880d6d823c904975f889faef9aa96fb1605: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 2ef2f880d6d823c904975f889faef9aa96fb1605: coverage of the 24 lines, then row 11's remaining kit.
