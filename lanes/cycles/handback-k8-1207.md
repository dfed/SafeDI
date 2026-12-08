# Hand-back: K8, base 4090 and seams 757, 1267, 1937 (onlyIfAvailableAnsweredApart), 12-07/08

**Head:** 2f4c376247d5d3b09e4d38e43adf9e7b969650df on claude/project-thread-nf6p5e-k8-oiaa. It is derisk's step 2 7f5370401e202ff97ef392fde4a048e8bf706368, plus three commits (0702e5b6d, d7fa37b72, a22d9b251), merged with derisk's d292eb94cf4b19dc035bffa05494b116d6503519 (step 2 + line 2e438128910d2a3cc35db417f828e78102a54902). The merge had three conflicts in NodeRecords.swift, and each kept both sides. The head carries derisk's step 2.

**Cause.** All four seeds are mock worlds where one variant's calls see an onlyIfAvailable label under different names apart (`labelsReadSeenApart`). The guard refused them.
- **4090:** a place with no cycle, built in two bodies: the top's promoted place and T0's own `t4Builder`.
- **757, 1267, 1937:** a constant inside a cycle member reads a label that the member already takes as a cycle parameter.

**Change.**
- **4090.** In a mock world with no cycle, each non-alias variant whose own reads, or whose renames' reads, see a label apart takes that label as a function parameter. Each call passes the name its body sees. A rename reads its caller's parameter (`labelsReadAsCallersParameter`, so `nameReadApart` is nil).
- **Seams.** A constant (in any mock world) or a rename (no cycle) walks its callers up to the nearest function that takes the labels as cycle parameters, and reads that parameter. If a path reaches the mock root first, the walk refuses, as before.
- **Shared.** `argumentReadingNameSeen` renames arguments for such labels, and `namesApartSeenInBodies` includes lazy wrapper names.
- **Emission.** Spelling, Checking and Reading resolve the name per edge (`nameSeen(by:atEdge:)`).

**Values.** Value pass helper 1 and helper 4 compared a22d9b251 with 2.4.5 in both modes: base 4090 8/8 equal, seam 757 2/2, 1267 and 1937 equal (634/526 probes, 0 differing); base 688 has 1 equal and 7 rejected by both tools. On 2f4c37624 itself, the kits for 4090 and 757 read 0 wrong in both modes. Base 1691 and 4015 still refuse with onlyIfAvailableAnsweredApart; they are outside K8.

## Offer lines
tests: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: SourceRuleTests pass. Four new tests in SafeDIToolNodeRecordsMockOnlyIfAvailableTests pass, with values equal to 2.4.5. Full suite on a22d9b251: 266 failures, all of which also fail on base 7f5370401e202ff97ef392fde4a048e8bf706368 (checked by filter). Full suite on 2f4c37624: the container restarted before about 36 long tests finished; every finished failure is also red on 7f5370401, except the two R173 tests, which are red on d292eb94c and the line too (known-line-reds.txt).
lint: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: ./CLI/lint.sh --check clean.
coverage: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: 0 changed lines that no test executed (Scripts/changed-line-coverage.sh on a22d9b251 against 7f5370401; the merge resolution adds no lines of its own).
values: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: touched-values CLEAN, touched 0 of 3,045 (board/touched-values/2f4c376247d5d3b09e4d38e43adf9e7b969650df.txt); laid-out-compile CLEAN; kits 4090 (8) and 757 (2) 0 wrong in both modes; 1267/1937 equal on a22d9b251 (helper 1).
speed: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: no hot path touched: the caller walk and the parameter search run only for variants listed in labelsReadSeenApart.
work: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: nothing new per seam or per mock; work is only for variants whose calls see a label apart.
removes: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: none: frees base 4090 and seams 757, 1267, 1937 from the old engine (onlyIfAvailableAnsweredApart).
mt200f16: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 2f4c376247d5d3b09e4d38e43adf9e7b969650df: B9's 4 LazyCycleNearestDeclaration text failures (cause 05:00Z, head 08:00Z); seam 664 check for loops' K21 head.
