# Hand-back: base 502, onlyIfAvailableAnsweredApart kept for a label the mock's top binds to another type (12-07)

**Head:** 8231cb2c85800ad6867698cc70e9a560d5fe5f6d on claude/project-thread-nf6p5e-base502: fix 27aac693141d2ee934d74d9e84d0c420a86947bb (with its test), merged with line 2ace6f4e416c0928276856cdc780a6bb119d00a1 (one conflict in TypeKeyBody+Reading.swift resolution(of:atPlace:edge:), both sides kept), plus a format commit.

**Cause.** A loop of builders (Middle -> Inner -> Top -> Middle) whose member receives `token` only if available. The mock's top binds `token` to a Badge that another type reads, so the Token the top call passes is named apart (`token_Token_`). Inner declares the Token that mock() cannot build (`token_Token`), which the inner call passes. No name can bind both at the top, so checks' two-pass fix (095eabc78) still refused.

**Change.** As 2.4.5 does, each call passes its own name apart for the cycle parameter. Records: a label still read apart after both passes is kept per variant (MockNamesReadApart.labelsReadSeenApart, with each body's names apart), its receive is not bound again, and the world is refused only when the variant is built two ways or the label is not one of its cycle parameters. Each call's PlaceRead names the name apart its calling body sees. Emission: spelledArguments, checkCall, resolution and the parameter typing in Outcomes read that name in place of the label (emission told 09:2xZ: no overlap with its LSH fix).

**Values.** base 502 (direct kit run, both modes): generates; 102 probes, 0 differing vs 2.4.5 (rerun on this head: stamped 102 probes, unstamped 63, 0 differing, 0 dropped). The other 29 of derisk's 33 :508 graphs are unchanged (values equal); 688 and 757 x2 still refused, owned by C1 and C3.

## Offer lines
tests: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: SourceRuleTests pass. New test mock_passesEachCallsNameApartAsCycleArgument_whenLabelIsBoundToAnotherTypeAtTheMocksTop (SafeDIToolNodeRecordsMockOnlyIfAvailableTests, full mock text, compiled) passes; the line refuses it. Touched suites after the merge (OnlyIfAvailable|MockNamesApart|MockCycleTests|TypeKeyBody, 1,051 tests): the 35 failing tests are all on known-failing d4adcad2f.
lint: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: ./CLI/lint.sh clean after the format commit.
coverage: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: 0 (Scripts/changed-line-coverage.sh 2f286e34ec489346e9e89568287a84831874df6d on 27aac6931: "0 changed line(s) no test executed").
values: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: touched-values CLEAN, touched 0 of 3,045 against line 2ace6f4e416c0928276856cdc780a6bb119d00a1 (board/touched-values/8231cb2c85800ad6867698cc70e9a560d5fe5f6d.txt); base 502 equal to 2.4.5 in both modes (above).
speed: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: no hot path touched: the new work runs only in mock worlds with a label read apart after both passes.
work: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: nothing new per seam or per mock beyond one dictionary look-up per cycle argument in such worlds.
removes: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: none: one more mock root laid out from records.
mt200f16: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 8231cb2c85800ad6867698cc70e9a560d5fe5f6d: remove NodeRecordsReport.isApprovedWhereTextsAreEqual (no caller left, coverage delta 720bea68d) by 16:00Z; K16 mockOverrideNotParentField head 20:00Z.
