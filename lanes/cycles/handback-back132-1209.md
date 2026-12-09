# Hand-back: back draw 132 generates (hand-on cycle parameter typed), 12-09

**Head:** 76f893b1b95c1a94123b360590332614a3ec6efc on claude/project-thread-nf6p5e-back132 (fix a324dc59ebab5b1873086ff5ed36c0fc23e57fdb on line 62045671f, merged with line 2a3b8ff87d0ca01226647fe518664cd7e474e874).

**Ask (lead, 12:08Z):** fix back draw 132's refusal by typing the parameter (optional when any call passes nil); offered by 13:30Z, else it ships refused with its row.

**Cause.** A shared cycle function (Leaf's builder, reached from Hub and from Looper) takes `holder`. Hub's call passes nil; Looper's call hands on Looper's own `holder` parameter. The per-type plan types parameters in a fixed-point loop over classes. Looper's class took its type from its variant parameter, but that branch never said it changed anything, so the loop stopped before Leaf's class (typed earlier in the pass) saw it. Leaf's `holder` stayed untyped and the root was refused (notLaidOut).

**Fix.** TypeKeyBody+Outcomes.swift `computeParameterTypes()`: setting a type from the variant parameter or from a cycle parameter read as text now marks the pass changed, as the calls' combined types already did. Four lines. The type is the one the calls combine to, so `Holder?` when any call passes nil; a wrong type fails to compile.

**Test.** generate_laysOutRootFromNodeRecords_whenSharedFunctionTakesLabelOneCallPassesNilAndAnotherHandsOnFromItsOwnParameter (SafeDIToolNodeRecordsCycleTests): the 7-type graph (Top, Left, Right, Hub, Holder, Looper, Leaf) with its whole output pinned; the output is identical to 2.4.5's. Fails without the fix (root refused).

## Offer lines
tests: 76f893b1b95c1a94123b360590332614a3ec6efc: SourceRuleTests pass. On a324dc59ebab5b1873086ff5ed36c0fc23e57fdb, SafeDIToolDependencyTreeTests, SafeDIToolMockTests and SourceRuleTests (4,868 tests): 20 failing tests, all on board/short-gate/known-failing/62045671fa26c89b1e39d6d8ea2e47e2274b213e.txt (plus one timing known issue recorded under load). The new test passes, and fails without the fix.
lint: 76f893b1b95c1a94123b360590332614a3ec6efc: ./CLI/lint.sh clean, no changes.
coverage: 76f893b1b95c1a94123b360590332614a3ec6efc: the four changed lines run in the new test (both branches set a type that a later class reads).
values: 76f893b1b95c1a94123b360590332614a3ec6efc: laid-out-compile CLEAN: 422 laid out, 419 compile and pass, 0 still refused. Value kit: 7-type graph and seed 132 draws at depths 2 and 3, 29 probes, 0 differing, both modes; VH1: 7-type graph equal and self-builder list (352 graphs) clean, both modes. VH1's generate-and-diff runs on the final head.
speed: 76f893b1b95c1a94123b360590332614a3ec6efc: one more pass of the parameter-typing loop only where a class took its type from a variant parameter or text read; no new walk.
work: 76f893b1b95c1a94123b360590332614a3ec6efc: nothing new per seam or per mock root.
removes: 76f893b1b95c1a94123b360590332614a3ec6efc: frees back draw 132 (notLaidOut, untyped hand-on cycle parameter).
mt200f16: 76f893b1b95c1a94123b360590332614a3ec6efc: pending (rows-246.sh after the release build, typing loop only, no new walk).
H1200: 76f893b1b95c1a94123b360590332614a3ec6efc: pending (rows-246.sh after the release build, typing loop only, no new walk).
next: 76f893b1b95c1a94123b360590332614a3ec6efc: cycles waits on lead or place tree for the next row.
