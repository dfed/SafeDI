# Name a loop member's _received function only where its record is built, 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee

Head: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee, branch claude/project-thread-iggd67-built-guard. It is one commit on 031d3a9f0, which is k1i7tt's offered head e35e2e135810d7c893e8db3c3c6f981eaed4f2ac (the "twice" removal, which edits the same naming block) merged with batch 260 2bb8a2c79655e2cc43befd84788675c6bcac5188. It merges clean with line 844631299 (git merge-tree). The lead assigned this through the coordinator at 06:23Z, taking it over from k1i7tt.

What it removes: the refusal NodeRecordRefusal.builderLoopTakesCycleParameters and its guard at NodeRecords.swift ~929 ("guard case var .built(built) = record else { throw }"), which was an unrun coverage line.

How the case is made impossible: a loop member wrapped through a __safeDI_<label>_received function needs a .built record, because that function calls the member's builder function, and only a built record declares one. The naming step now names such a function only for a declaration whose kind makes a .built record. NodeRecords.makesBuiltRecord(_:of:in:) decides that with an exhaustive switch over NodeRecordKind, with no default:
- built: builtByInitializer, inlineSeam, receivesOnlyIfAvailable, erased, lazy, sendable, seamHole, cycle, mockConstruction;
- alias: seamCall, unavailableDependency, rename, mockUnavailableDependency;
- publicMockCall: built unless the call fills a place (fillsAPlace).
It is computed once per declaration after the claim walk, so every case line runs in the suites. It applies to all three naming sites:
- the closer branch and the place branch skip naming;
- the world-built-two-ways branch keeps its existing cycleMemberBuiltTwoWays refusal for such a member.
The guard then becomes "if let receivedFunction, case var .built(built) = record". A frontier row of a clean world is a leaf of its top graph, so it is never named.

Evidence the guard was unreached (k1i7tt's instrumented sweep): 0 hits over 22,986 graphs (the 16,768 corpus graphs plus VH1's 6,220 unit graphs) and in 236 of 331 suites. All 61 namings the probe saw went to Instantiators built by an initializer, and 10 hand-built shapes did not reach it either. With no hit, no test pins it (lead's rule).

tests: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: SourceRuleTests pass (119 tests). Touched suites (SafeDIToolNodeRecords*, ReceivedBuilder, BuilderLoop, MockLoop, SafeDIToolSeamHoleOnCycle) with compile checks on: 1027 tests in 50 suites, all pass, 0 red.

lint: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: ./CLI/lint.sh --check passed (0/1057 files need formatting), and the pre-push hook passed on push.

coverage: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: Scripts/changed-line-coverage.sh --compile-checks --debug over the touched suites above, base 031d3a9f0: 0 changed lines unexecuted, 0 unrecorded files.

values: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: touched-values.sh 07:44-07:52Z 12-09: head tool 2a0c942db676ac9f, line 2bb8a2c79 tool 611dc45183f00357, finder 39e1f15f1c829bf2 (3045 graphs); touched 0; ran 0; CLEAN; 0 finder graphs refused by the head. laid-out-compile (line d5e7818d8): CLEAN, 535 listed, 0 still refused, 424 laid out, 416 compile and pass, board/touched-values/09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee.compiled.txt.

speed: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: no hot path touched. It adds one switch per declaration per world, beside the claim walk that already visits each, and drops nothing.

removes: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: none: one refusal case and its guard; no tree declaration is deleted.
mt200f16: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: pending (container-built head; the change only drops a check and adds one switch per declaration).
H1200: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: pending (as for mt200f16).
work: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: nothing new per seam or per mock (one Bool per declaration per world, beside the claim walk; no new walk over paths).
next: 09231f09a5fdd7077ea8684e06acc8bdcdf0a9ee: nothing started on this; back to the lead's list for iggd67.
