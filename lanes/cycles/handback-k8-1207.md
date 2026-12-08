# Hand-back: K8, base 4090 and seams 757, 1267, 1937 (onlyIfAvailableAnsweredApart), 12-07/08

**Head:** 66801d414f27465834fc5f9b6730cf292c672d9e on claude/project-thread-nf6p5e-k8-oiaa: f6929cb9bd741daad5226c3b3d503f0d30d705b5 merged with line 0725aaa5c9e2c3f2f76a020910ffc9a3bac12e96 (two conflicts in TypeKeyBody+Checking/+Spelling: the line's closer names `namesRead(byCloserAt:)` kept, each call of a built place reads `namesRead(byCallOf:atEdge:)`); 2f4c376247d5d3b09e4d38e43adf9e7b969650df merged with line 9f4e2e02d324461618a1a6bfbe98bc8a2ed50470 (no conflicts). 2f4c376247d5d3b09e4d38e43adf9e7b969650df is derisk's step 2 7f5370401e202ff97ef392fde4a048e8bf706368, plus three commits (0702e5b6d, d7fa37b72, a22d9b251), merged with derisk's d292eb94cf4b19dc035bffa05494b116d6503519 (step 2 + line 2e438128910d2a3cc35db417f828e78102a54902). The merge had three conflicts in NodeRecords.swift, and each kept both sides. The head carries derisk's step 2.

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
tests: 66801d414f27465834fc5f9b6730cf292c672d9e: SourceRuleTests pass. The four new tests in SafeDIToolNodeRecordsMockOnlyIfAvailableTests pass, with values equal to 2.4.5. Touched suites on this head (MockOnlyIfAvailable, NodeRecordsCycle, LazyCycleNearestDeclaration, TypeKey, SourceRule; 324 tests): 10 red, all inherited (none new since the merge; 3 fewer). 6 are red on base 7f5370401e202ff97ef392fde4a048e8bf706368 or listed in known-line-reds.txt. The other 3 (createsAliasOfParameterLabelAfterItsFulfillingSibling, passesNilToTypeBuiltAsLazilyInstantiatedParameterLabel, mock_passesNearestDeclaration_whenTypeBuiltTwoWays) are green-line row B9, red on line 6c7657361 (Verify 47948767814). Full suite on a22d9b251: 266 failures, all also red on base 7f5370401 (checked by filter).
lint: 66801d414f27465834fc5f9b6730cf292c672d9e: ./CLI/lint.sh --check clean (push hook on this head).
coverage: 66801d414f27465834fc5f9b6730cf292c672d9e: 0 changed lines that no test executed (Scripts/changed-line-coverage.sh on a22d9b251 against 7f5370401; the merges add no lines of their own).
values: 66801d414f27465834fc5f9b6730cf292c672d9e: touched-values CLEAN, touched 0 of 3,045 against line 0725aaa5c (board/touched-values/66801d414f27465834fc5f9b6730cf292c672d9e.txt); laid-out-compile CLEAN (340 laid out, 317 compile and pass, 1 text/pin; board/touched-values/66801d414f27465834fc5f9b6730cf292c672d9e.compiled.txt); kit 4090 (8) 0 wrong in both modes on this head, 757 (2) 0 wrong both modes on f6929cb9b; 1267/1937 equal on a22d9b251 (helper 1). Derisk's 20 gen2 families oiaa graphs on this tool: 748 generates (values not yet checked), 595 refuses notLaidOut instead, 18 still oiaa (derisk fixing).
speed: 66801d414f27465834fc5f9b6730cf292c672d9e: no hot path touched: the caller walk and the parameter search run only for variants listed in labelsReadSeenApart.
work: 66801d414f27465834fc5f9b6730cf292c672d9e: nothing new per seam or per mock; work is only for variants whose calls see a label apart.
removes: 66801d414f27465834fc5f9b6730cf292c672d9e: none: frees base 4090 and seams 757, 1267, 1937 from the old engine (onlyIfAvailableAnsweredApart).
mt200f16: 66801d414f27465834fc5f9b6730cf292c672d9e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
H1200: 66801d414f27465834fc5f9b6730cf292c672d9e: pending (against 2.4.6 the Mac measures once per cut, rows-246.sh)
next: 66801d414f27465834fc5f9b6730cf292c672d9e: B9's 4 LazyCycleNearestDeclaration text failures (cause 05:00Z, head 08:00Z); seam 664 check for loops' K21 head.
