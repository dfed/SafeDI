Replace the three rows 1235-BASE-b3c07be92, 3099-BASE-b3c07be92, 771-BASE-b3c07be92 of board/value-regressions.tsv
(both tools reject those graphs, so they compared nothing) with rows.tsv here, and copy the 10 JSONs into
lanes/value-harness/regression-fixtures/. regression-values.sh matches each row's token to "$token"-*.json.
Kit rows on line 82bcfcf186e02dcb840824b685a7f519945f4187 vs 2.4.5 (kit fcb71ea355328adb):
- 1235 (base x2, seam x2, drawn by the fuzzer at 82bcfcf18): unstamped equal 4/4; stamped: line refuses (builderLoop).
- 3099 (base, seam, drawn at 82bcfcf18): line's mock does not compile (R149); loops' 2e56790c6 refuses it.
- 771 (base x2, seam x2 from corpora/seam-base-77357637a.tgz, where the line accepted them): line refuses (builderLoop).
