# Defect A, three-module gen3 10k on the Mac at 6c690a8ca: proof of the 552 unexplained pairs

- Input: t3-6c690a8ca.tgz (the resource lead's GATE_THREE=1 run, 552 kept pairs, seeds 0...4999 both orders).
- Pairs: make-pairs.py (the pairing of C3's Scripts/mock-proof-shipped.py at the mock-proof gate branch, applied to the
  kept on/ and off/ module outputs instead of regenerating; homes, module declarations, production.swift as there).
  Every pair is App's AppRoot mock; t3-pairs.tgz holds them.
- Proof: MockProofPairsTests at comparator fc0ab23b20a1a142279fa7aff560ad1d2dc4fbd6, merged locally with 6c690a8ca, Linux, Swift 6.2.
- Verdict: 552 of 552 EQUAL (t3pairs2.verdicts.tsv). No DIFFERENT, no HARNESS FAULT.
- What differs in text: the shared homes hoisting (a mock function taking `safeDIOverrides:` in place of reading
  `safeDIOverrides.<label>.`); the reader's rewrite of entries 1+2 and 30 loses its place around a fill body
  (`__safeDI_fillBody_<hash>() -> any KitPartApi`), which is at the same line with the same text in both files.
  112 of the 552 equal the walk outright once that hoisting is undone by text.
