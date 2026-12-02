# Hand-back: census r5 rows lazy (P1) and recordsThrew (Screen), 2.4.7 line

- sha: 213672bd5867e15c2f5d4c2f711f490886cc9d33 on claude/project-thread-1vvbhl-247-census: c9c5b64d7 (lazy row), f0ca2d6b1 (Screen row), merged with the 2.4.7 line head 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c.
- base: claude/project-thread-7m497r-247 at 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c.
- change 1, the lazy row (`mock_keepsTheWalk_whenRenameOnlyIfAvailableReadsMockRootsParameterLabelBoundLazilyBeneath`, root P1): a rename only if available that reads a mock root's parameter was refused `.lazy` because a lazy wrapper binds the label beneath. The mock root's own parameter binding is no lazy wrapper, so the rename now reads the value itself (`NodeRecords+Rename.swift`, `.bound`). The test is renamed `mock_readsMockRootsParameter_whenRenameOnlyIfAvailableReadsMockRootsParameterLabelBoundLazilyBeneath` and asserts refusal nil, laid out, and the full text.
- change 2, the Screen row (`generate_generatesMockInsideFillWithoutError_whenBuildLeavesMockConditionInactive`): on the line it was the deliberate-gap `construction` refusal, no longer `recordsThrew`. A fill's tree that builds a node with a hand-written mock taking a parameter no dependency fulfills (only an inactive `#if` declares it, in a build that compiles no generated mock) now gets that mock called without the argument, and the argument's value spelled as the bare text of its own name, which reads no declaration: exactly the walk's `createHandWrittenMockArgumentList` text. `fillTreeHandWrittenMock` returns the stripped mock and the arguments' places. The pinned refusal test is renamed `mock_laysOutFillsHandWrittenMockConstruction_whenItTakesDependencyOnlyInactiveClauseDeclares` and asserts nil and laid out; the generated text is unchanged.
- tests: SafeDIToolNodeRecords* and SafeDIToolMockConditionalCompilationTests, 570 tests passed; after the merge with 8e8aaf0cf, the two touched suites, 66 passed. Changed-line coverage (`--debug --first` those suites): 0 unexecuted lines. Lint clean.
- reds: none. Waits on: the full mocks slice (queued, board/full-slice-queue.tsv).
- slice: mocks hand-back slice with `--known /mnt/project-files/board/byte-graphs/known-mocks-v-e743851b4.txt`.

```
=== CLAIM slice-mocks 2026-12-02T14:29Z ===
head: 213672bd5867e15c2f5d4c2f711f490886cc9d33
build: tool sha256 f9557a2d610a1ccf built from 213672bd5867e15c2f5d4c2f711f490886cc9d33, recorded 2026-12-02T14:20Z
base: 2.4.5 built from source
switches: the gate's mock switches, draws v
seeds: 0...999
expected: 2000
judged: 2000
same: 150
approved: 1781 1+2=1747 11=521 24=342 30=263 production-52=228 1+2nested=214 production-42=202 41=86 39homes=75 21twovariants=61 21perfunction=61 21=61 production-28=46 production-56=33 production-69=4 42=2 11perscope=2
diff: 37 (not in --known: 0)
err: 0
refused: 32 (ERRSAME: both tools refuse the graph, so nothing is compared); compared 1968 of 2000
fault: 0
reader: claude/project-thread-7m497r-247 at 8e8aaf0cf0acfa6151e99eafdc0701f6c7777c9c
verdict: CLEAN
note: accepted with every root on records: 87 of 150; gate scripts claude/targeted-byte-runs at a59ef0a4ce64bd8a68a75113f73aef607ba50995; on tool /tmp/claude-0/-home-user/d4b46098-f8ba-593c-b836-8dabd543da09/scratchpad/wt/bis/.build/x86_64-unknown-linux-gnu/debug/SafeDITool (debug build); hand-back slice
=== END CLAIM 733832d80c303cb4 ===
```
