# Review: what the loosened `cycleVariantsPartitionApart` guard admits (2026-12-01)

Read-only review of the line at `1cdbf532fdf5b7c25a019e2aadc82da7b0e28d53`. No product code was changed. Fixtures, seeds, tools and result tables are in `lanes/fable-reviews/guard-loosening-1201/`.

## Verdict

**Wrong-value risk: low. No graph found builds a value other than 2.4.5's.** But the ruling's premise is wrong, and that matters more than the risk:

1. **Difference 69 was not let in by `2920858782ec8dd85624622d81ef13a3649d48e2` or `88e3f23446cf4dc85afb7e62df8bb4c63983c7b3`.** The tool built at their parent, `9b5f3db4c4fd93560a598600190c345b5d13626b`, already lays C3's 69 fixture out from records with the shorter text. Tightening this guard does not remove 69. Main (`9a69f04fb6539b049d11aeea3442fa6a32dfc540`) refuses the same graph (`kind cycle`) and writes 2.4.5's bytes, so 69 entered somewhere on the line before the loosening. The commit is not located (see "Not done").
2. **What the two commits themselves admit is byte-equal to 2.4.5** on everything tested here. Every text difference found traces to the 69 kind, not to the loosened guard.
3. **The "answer differs only in the key" shape that built wrong values for mocks (cycles' Hub row) is carried correctly in production.** The production path takes each function's parameters from the tree's own solve (`placeCycleParameters`), so the differing label is a parameter. Fixture `r6-mixed-forms` is that shape: head writes `__safeDI_hubBuilder(logger: LazilyInstantiated<Logger>)`, each call passes its own nearest `logger`, and the file is byte-equal to 2.4.5. The mock relaxation failed because the mock path has no such parameter; that failure does not transfer.

## Evidence

**Hand fixtures (20), forcer and text against 2.4.5, at four tools** (`fixtures-table.txt`):

| Group | main | before loosening | after loosening | head |
|---|---|---|---|---|
| 69 kind: `r0-69`, `s1`, `s3`, `s4`, `s6`, `s7`, `s9` | tree, equal | records, **differs** | records, **differs** | records, **differs** |
| Twin shapes: `r5`, `r6`, `r7`, `r8`, `s2` | tree or records, equal | tree (`cycle`) | tree (`cycle`) | records, **equal** |
| `r9-shared-place` | tree | records, equal | records, equal | records, equal |
| Lazy form at root or between: `r2`, `r3`, `s8` | tree | refused `cycleVariantsPartitionApart` | same | same |
| Available then `nil`: `r1`, `r1b` | tree | refused `onlyIfAvailableAnsweredApart` | same | same |
| `@Sendable` twin: `r4` | tree | refused `cycleMemberBuiltTwoWays` | same | same |
| `s5` | tree | `notLaidOut` | same | same |

No fixture changes between the commit before the loosening and the commit after it. The twin shapes are lifted by later line commits; whether those depend on the loosening was not separated.

**Random graphs.** 7,500 one-module re-entry graphs (`tools/fuzz.py`, seeds 0–7499): 2,610 rejected by both tools, 4,890 accepted, 3,323 laid out from records at head. 3,284 are byte-equal to 2.4.5 and **39 differ (1.2% of laid-out roots)**. Of the 39, 37 already differ at the commit before the loosening, with the same text as head. The other two (`g2023`, `g960`) are refused `cycleVariantsPartitionApart` both before and after the loosening and are lifted by later line commits; they are the 69 kind too (2.4.5 writes 145 functions for `g960`, head writes 7).

**Values.** Each differing root was compiled with 2.4.5's text and head's text, with a creation stamp on every instance, and the object graph dumped to depth 12 through every instantiator (`tools/probe.py`, `tools/values.sh`). All 39 seeds and all 7 differing fixtures: **VALUES EQUAL** (identity, sharing and creation order). A hand mutation of one capture is detected by the probe, so it is not vacuous.

**C3's census agrees** (10,000 seam inline-variant graphs, 2.4.5 against `aef3f1e58`): 242 differ, 210 under approved entries, 32 left; 31 value-compared, 29 equal. Open there: `S1284` (needs a larger budget) and `S4708` (probe runs out of budget). The depth-bounded dump used here does not run out where a traversal budget does, so it should settle both.

## What 69 actually is

The tree writes a second family of functions for a type a cycle re-enters under another place (the `__safeDI_x_`, `__safeDI_x__` copies). Records write one function per variant and pass the differing values as arguments. It is broader than C3's cells: it also appears with a lazy root child (`s1`), a label the root holds before or after (`s3`, `s4`), two optional labels (`s6`), a type built twice at the root (`s7`) and a root label received only if available (`s9`). All value-equal.

## Still refused (the guard is doing its job here)

Lazy wrapper forms of a re-entered label (`r2`, `r3`, `s8`), a value available at one call and `nil` at another (`r1`, `r1b`), and a `@Sendable` twin (`r4`) all keep the tree. These are the shapes where one shared function could not carry the difference.

## Gaps

- **The 10k production slice read DIFF 0 while 69 existed.** It does not draw this shape. A slice that can show DIFF 0 for a known difference is not evidence for it.
- 69's reader has no structural check. Value equality here rests on sampled graphs.
- `reentryRefusedUnlessTreeLaysOut` (`NodeRecords.swift:1623`) asks the tree (`treeLaysOutByType`). It has no answer once the tree is deleted in 2.4.7.
- The two throws in `TwinsOnPath.enter` (`NodeRecords+Cycle.swift:177,182`) look unreachable in production now; none of 4,890 accepted graphs reached them.
- One module only. Seam-world roots take the same production path; they were not drawn here, and C3's census is the cover for them.

## Recommendations for the ruling

1. Rule on 69 as its own difference, not as a consequence of this guard. Reverting the loosening would cost the byte-equal layouts its commit messages name (three roots and the nested-lazy cycle root) and leave 69 in place, as a scratch build with the old closure restored at head confirmed on `r0-69`.
2. Before approving 69, give it the check entry 24 has: each records function takes every parameter the tree's family takes for that place, and each call hands the value the tree's call hands. That turns sampled equality into a per-root proof.
3. Add this re-entry draw to the production slice so DIFF counts mean something for it.
4. Find the commit that introduced 69 (bisect `9a69f04fb..9b5f3db4c` on `fixtures/r0-69.swift`, reading the `--tree-forcers-output` line: `kind cycle` is before, `none` is after; about 12 builds). Its message should say what it believed stayed byte-equal.
5. Run `tools/values.sh` at depth 12 on `S1284` and `S4708`.

## Repro graphs and what to check each against

| Graph | Check against |
|---|---|
| `fixtures/r0-69.swift`, `s1`, `s3`, `s4`, `s6`, `s7`, `s9` | 2.4.5's values (stamp dump equal); text is expected to differ until 69 is ruled on |
| `fuzz-seeds/g960.swift`, `g2023.swift` | same; largest text reductions, admitted after the loosening |
| `fixtures/r5`…`r8`, `s2` | 2.4.5's bytes (must stay equal) |
| `fixtures/r2`, `r3`, `s8`, `r1`, `r1b`, `r4` | forcer line must stay a refusal; if one starts laying out, value-compare before accepting |
| `fixtures/r6-mixed-forms.swift` | the function must keep its `logger` parameter; this is the production twin of the mock Hub failure |

## Not done

- The commit that introduced 69 is not located.
- No seam or multi-module graphs were drawn.
- Mock worlds were not examined; the loosening excludes them (`!world.isMockWorld`).
