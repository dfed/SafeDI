# Head 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1 (claude/promotion-loop-mocks-task-group, on 2f08a7bc018cc6805ff4333c1392a23ece782d83 and 7225f1b565183628978a7d88ad7391d2f692b49e). Merge with cut A a90000816e8137f277d22a21b378438c6f303f25: 8120837db3e111a645a339b5aa252e9cb147f8fb (claude/promotion-loop-mocks-task-group-248)
generate runs the mocks' generator beside the trees' again, as a child task of a task group (never an async let, the Swift 6.2 miscompile 7225f1b56 removed). The trees' error is still thrown first; the mocks' result is read only after. Restores the overlap cut A gave up (mock150 0.15 to 0.37 s) and the fold-comparison counts behind cut A's three moved pins (ReceivedCycleFold, ReceivedPropertiesByComponent, CleanSubtree), which pass with their old values here.
tests: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: SourceRuleTests pass (123); mock suites, SafeDIToolGenerationLayerTests, SafeDIToolTests pass (4,144, known issues only); ReceivedCycleFold, ReceivedPropertiesByComponent, CleanSubtree pass with the pre-cut-A pins (61); new generate_throwsTreesErrorAlone_whenMocksGeneratedBesideThemAlsoThrow.
lint: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: clean (./CLI/lint.sh --check).
coverage: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: COVERED, board/coverage/973cddbb077a205bc8da5294b34d7c0f1a2f7ed1.txt (every changed line executed).
values: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: touched-values rc 0, cannot-yet-generate 0; laid-out-compile CLEAN, 421 compile and pass (board/touched-values/973cddbb077a205bc8da5294b34d7c0f1a2f7ed1.compiled.txt); mock150 output byte-identical to 2.4.6 and cut A.
speed: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: mock150 Linux release 1.90 s vs published 2.4.6 2.26 s (0.84x), cut A 2.33 s; Mac 0.85x wall, peak 186 vs 136 MB (lead 23:08Z: memory accepted).
removes: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: none: no tree declaration.
mt200f16: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: pending (Mac: A300 and H1200 match cut A)
H1200: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: pending (Mac: matches cut A)
work: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: nothing new per seam or per mock; the two generators already existed, only their order changes.
next: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: none.
census: 973cddbb077a205bc8da5294b34d7c0f1a2f7ed1: 20-pass debug seam census loop (209 seeds, 4 workers): 20 of 20 passes exit 0, no abort, 793 rows each (census on f0bb499bc = this source without its test, plus the place tree helper census commits; a pass cut by a container restart was rerun).
