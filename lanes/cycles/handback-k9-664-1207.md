# Hand-back: K9 seed 664, mock loop members built two ways (12-07)

**Head:** c0720c483236a91cb0c95df4e1a207f7bc4f9c80 on claude/project-thread-nf6p5e-k9-664: call roots' port 4ed8a76279aa34c0bf937944aabd116b2f7e6720 (mock cycleMemberBuiltTwoWays refusals dropped), scaling's K7 df62845348be3b7bee252779ec8e3bafef58dd1d (handedToChildren resolved per body), my fixes (68a4215e5479213aaf6aba31372166b0bb5ae325 … f82524a44e0b40175eea9fb1c6af015fadd3fca2), merged with line 1394ccfe579f824ba8d1ec415fb0e9fb33e777f5 (three conflicts with loops' d6222caff in NodeRecords.swift: the line's flip condition for declaresOnlyItsFunction kept, isWrittenByRootBody kept, per-body received place kept).

**Cause.** A mock world whose loop members are built two ways (a level-taking member and a production-style `_received` wrapper) was refused, and with the refusal dropped its code did not compile: one received place was copied into every body with the root's arguments, a member was bound twice, wrapped calls dropped the level's loop configuration, and an unread binding and a self-rebinding with missing arguments were written.

**Change.** mockReceivedFunctionPlaces is a closure per body, which hands each body's entered places and passed arguments to the member's `_received` function; a wrapped call that closes on a level-taking member gets its level argument; a level-taking member's `_received` function makes no mates again; a member's place the root does not read writes no binding (AliasPlaceRecord.bindsNothing); a member that makes itself again hands its own `_received` function the closing call's values.

**Values.** 22 local seed-664 graphs on this head, unstamped: 383 probes, 0 differing vs 2.4.5. On 9eac3cb5e: the 14 seed-267 graphs and scaling's 10 seamx copies equal; helper 4's 61 graphs: 46 equal (all of 664 and 267), base 114 x2 refuse builderLoop (loops' K21), 13 of seed 136 do not compile (call roots' head, offered separately). Stamped: all 664 graphs refuse builderLoop (loops' K21 row), as on the line.

## Offer lines
tests: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: SourceRuleTests pass. New test mock_handsEachBodysEnteredPlacesToLoopMember_whenMockRootIsBuiltAgainBeneathItsLoop (SafeDIToolMockReceivedBuilderCycleTests, full mock text, compiled) passes. Full suite on 9eac3cb5e: one new red, mock_laysOutLoopFromNodeRecords_whenMemberMakesItselfAgainBeforeCallThatTakesIt, fixed by f82524a44 and passing; the other non-listed failures pass on rerun or are acceptedDrawFeatureCounts tests that read only pinned literals this head does not change. Touched suites on c0720c483236a91cb0c95df4e1a207f7bc4f9c80 (SafeDIToolMockReceivedBuilderCycleTests, SafeDIToolNodeRecordsMockLoopTests, 87 tests): 5 failing, all on known-failing 1394ccfe5.
lint: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: ./CLI/lint.sh --check clean.
coverage: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: 0 (Scripts/changed-line-coverage.sh 1394ccfe579f824ba8d1ec415fb0e9fb33e777f5: "0 changed line(s) no test executed").
values: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: touched-values CLEAN, touched 0 of 3,045 against line 1394ccfe579f824ba8d1ec415fb0e9fb33e777f5 (board/touched-values/c0720c483236a91cb0c95df4e1a207f7bc4f9c80.txt); 22 seed-664 graphs equal to 2.4.5 unstamped (above).
speed: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: no hot path touched: the new work runs only in mock worlds whose loop members are built two ways.
work: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: nothing new per seam or per mock beyond one closure call per received member place per body in such worlds.
removes: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: none: frees K9 seed 664's mock roots from the old engine.
mt200f16: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: c0720c483236a91cb0c95df4e1a207f7bc4f9c80: base 2403 head by 23:30Z (fix found, suites running); base 1860 draw on this head.
