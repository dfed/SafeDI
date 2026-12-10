# Hand-back: fix of the copied-call red (CallingMockMirrorsProduction), 2.4.8, 12-10

**Head:** d915993f8c91c81daa792720604bf5e1b6908636 on claude/project-thread-nf6p5e-248-copied-call-fix: one commit on batch 304 cb2ecbda171eaa0ac531e3cfc0d55d672e753c45 (which holds 3dd89551e).

**Red:** SafeDIToolCallingMockMirrorsProductionTests, ...ReadsLessOfValueThanReenteredFunctionTakes (12 cases) and ...ReadsNoneOfValueCallerHoldsByValue (3 cases): the generated mock did not compile ("value of optional type 'Log?' must be unwrapped" at __safeDI_api2Builder_F(log: log)). Bisected by the integrator and the Mac to 3dd89551e.

**Cause.** 3dd89551e copied every public mock call beneath a fill that a route outside the fills reaches too. In the "built again through another call's fill" shape (F's fill Live2 builds G; G's fill LiveG builds F; Root builds F as `f` too) the inner F was copied, so it no longer re-entered the enclosing F call's level functions, which take Root's `log`; the copy passed Live2's optional `log` instead. The same change left the re-entering path (publicMockFilledCallRecords reenteredFrom, enclosingCallsReenteredByFills) unrun, which is most of CI's 24 newly unrun lines.

**Fix.** A call is copied only where a fill of the call builds it again through no other call (TypeFactsWalk.isBuiltAgainByOwnFill): row 11's c3 and the re-entry graphs still copy; a call built again through another call's fill re-enters, as before 3dd89551e.

## Offer lines
tests: d915993f8c91c81daa792720604bf5e1b6908636: SourceRuleTests pass. SafeDIToolCallingMockMirrorsProductionTests, NodeRecordsPublicMockCallTests, FillReentryCycleTests, FillCrossingCycleTests: 241 of 241 pass, compile checks on (both mirrors tests included).
lint: d915993f8c91c81daa792720604bf5e1b6908636: ./CLI/lint.sh --check clean.
coverage: d915993f8c91c81daa792720604bf5e1b6908636: changed-line coverage and CI's 24 lines running; result added here.
values: d915993f8c91c81daa792720604bf5e1b6908636: value kit vs 2.4.5 on c2-c7 pmock+seam and re-entry 1/2 (14 graphs): 0 wrong both modes. 40-graph kit running.
speed: d915993f8c91c81daa792720604bf5e1b6908636: one walk of a call's fill trees per call beneath a fill reached outside; no hot path touched.
work: d915993f8c91c81daa792720604bf5e1b6908636: nothing new per seam or per mock root.
removes: d915993f8c91c81daa792720604bf5e1b6908636: fixes the mirrors red of 3dd89551e.
mt200f16: d915993f8c91c81daa792720604bf5e1b6908636: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: d915993f8c91c81daa792720604bf5e1b6908636: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: d915993f8c91c81daa792720604bf5e1b6908636: coverage of the 24 lines, then row 11's remaining kit.
