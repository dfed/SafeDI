# Hand-back: seam Verify row buildsInlineValues…SendableInstantiatorBuildsAgain (12-08)

**Head:** e3c1f292daab8bc8b5db18039803480fd0b65772 on claude/project-thread-nf6p5e-route-parameter (one commit on line 3079f778579f0bdc93ec93ffb818605ce39a4e6a). It merges with the newest line 2a9597862 without conflict.

**Row:** SafeDIToolSeamFillRemedyTests.generate_buildsInlineValues_whenTypeASendableInstantiatorBuildsAgainTakesValueForwardedAsTheErrorSays, refused on the line as "seam own root tree (not laid out)" (readResolvesOtherwise).

**Cause.** The api hole beneath T is reached along two routes, so T is placed once per route (NodeRecords+SeamHolePaths). The place on the route through C reads C's level struct `__safeDI_apiSendableBuilder_cBuilder_Sendable`. The call under C that closes the cycle on that place is made in a body that binds the struct again, and the place didn't take it, so the read check refused.

**Change (shape a, the lead's pick: keep the line's per-route places).**
- variantsPlacedPerPath also places per route each variant whose call closes a cycle on a place made per route, and every variant between them.
- The per-route walk reports, for each place it enters, the structs its member calls read that a place above it on this route binds (`entered` → `structsReadOnPath`).
- A place a cycle closes on beneath takes those structs as parameters. Its call and every closing call pass their own binding.

**Values and growth.** The row's test passes: it compiles with no warning, and its values equal the walk's in both modes. The output has 2.4.6's functions plus one, a C that takes the struct where 2.4.6 reuses C's route function. Growth on generated shapes (generator and counts in lanes/cycles/route-scale/), functions in Hub's init, 2.4.6 → head:
- routes: 1: 4→5, 2: 9→11, 4: 25→29, 8: 81→89.
- nested: 1: 4→5, 2: 6→8, 4: 10→14, 8: 18→26.
That is +N, linear. The lead ruled it may land, and 2.4.6's own (N+1)² growth on routes goes to 2.4.8 with the per-route placement item.

## Offer lines
tests: e3c1f292daab8bc8b5db18039803480fd0b65772: SourceRuleTests pass. SafeDIToolSeamTests and every SafeDIToolNodeRecords suite were run: 2,721 tests, and the row's test passes. The 26 reds are all on board/short-gate/known-failing/3079f778579f0bdc93ec93ffb818605ce39a4e6a.txt (checked one by one).
lint: e3c1f292daab8bc8b5db18039803480fd0b65772: ./CLI/lint.sh --check clean (push hook).
coverage: e3c1f292daab8bc8b5db18039803480fd0b65772: every added line runs in the row's test (per-route marking, the walk's struct report, the place's parameters and call arguments, the closer's arguments).
values: e3c1f292daab8bc8b5db18039803480fd0b65772: touched-values CLEAN, touched 1 of 3,045 against line 3079f7785 (board/touched-values/e3c1f292daab8bc8b5db18039803480fd0b65772.txt). laid-out-compile CLEAN: 385 laid out, 373 compile and pass, 1 text/pin (board/touched-values/e3c1f292daab8bc8b5db18039803480fd0b65772.compiled.txt).
speed: e3c1f292daab8bc8b5db18039803480fd0b65772: no hot path. The added marking pass is one walk over postOrder, and only in worlds with a hole on several routes.
work: e3c1f292daab8bc8b5db18039803480fd0b65772: nothing new per seam or per mock; places per route grow only by the variants between a per-route place and a call closing on it (+N on generated shapes, above).
removes: e3c1f292daab8bc8b5db18039803480fd0b65772: frees the Verify row buildsInlineValues…SendableInstantiatorBuildsAgain (board/verify-cannot-yet-generate-41dfa4ef3.tsv).
mt200f16: e3c1f292daab8bc8b5db18039803480fd0b65772: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: e3c1f292daab8bc8b5db18039803480fd0b65772: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: e3c1f292daab8bc8b5db18039803480fd0b65772: none queued for cycles; K21 seam 664 check when loops sends a sha.
