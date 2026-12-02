# SafeDI — Claude Code Guidelines

This file holds only what every change needs, a line per rule. The reasons are in `Documentation/Design/core-rules-in-full.md`, and each area's rules are in the files the table at the end names: read the one for your area before you edit.

## Documentation

`Documentation/Manual.md` is the source of truth for user-facing behavior. Read it before a change and update it when behavior changes. Each topic has one home section, which the others link to. Tests read parts of it by position: read `.claude/rules/documentation.md` before moving a section or a code block.

## Build & Test

```bash
swift build --traits sourceBuild   # Build all targets
swift test --traits sourceBuild    # Run all tests
./CLI/lint.sh                      # SwiftFormat — must pass before every push
swift test --traits sourceBuild --enable-code-coverage  # Coverage report
```

- The `sourceBuild` trait compiles SafeDITool from source; without it the plugin uses the prebuilt binary.
- Point `TMPDIR` at a folder outside the system temporary directory and the checkout for every local `swift` command, and empty it afterwards (`mkdir -p ~/Library/Caches/SafeDITests/swiftpm && TMPDIR=~/Library/Caches/SafeDITests/swiftpm swift test …`): SwiftPM leaves `TemporaryDirectory.*` folders there.
- Always lint before pushing. Formatting changes from `./CLI/lint.sh` go in a commit of their own, after the change.
- Always run the full test suite after changes; filtered runs alone are not enough.
- Coverage stays at 100%: every added or changed line under `Sources/` and `Plugins/` runs in a test or is removed.
- 2.x builds with Swift 6.2. A newer local compiler accepts code that fails there, so CI settles whether a change compiles.
- After resolving a conflict by hand, build the tests and check that no conflict marker is left. After a rebase, run the tests main changed. After merging documentation, check that the merge restored no text the base deleted.
- Never run an older release's test suite, which writes into the system temporary directory; compare with a release through its built `SafeDITool generate`.
- **Run an integration before describing it.** A claim about what SwiftPM, Xcode, Bazel or Tuist passes the tool cites a captured build or a harness case.
- The scripts, hooks and skills, and running CI for a branch, are in `.claude/rules/scripts.md`. Before a review, run the `pre-review` skill on the final head and put its block in the hand-back. The rules for CI itself are in `.claude/rules/ci.md`; read it before proposing a CI change.

## Architecture

SafeDI is a compile-time dependency injection framework for Swift. Macros (`@Instantiable`, `@Instantiated`, `@Received`, `@Forwarded`) declare dependency graphs; a build tool plugin generates initializer code and mock methods.

| Module | Role |
|--------|------|
| `SafeDICore` | Models (`TypeDescription`, `Property`, `Instantiable`, `Dependency`), visitors (`FileVisitor`, `InstantiableVisitor`), generators (`ScopeGenerator`, `DependencyTreeGenerator`) |
| `SafeDIMacros` | The macro implementations, compiled with the SafeDICore files they use; see `Sources/SafeDIMacros/CLAUDE.md` |
| `SafeDIToolLibrary` | The CLI's `scan`, `generate`, `query` and `dump` subcommands |
| `SafeDITool` | The executable, which only runs `SafeDIToolLibrary`'s root command. The commands live in a library because test targets must depend on a library |
| Plugins (`SafeDIGenerator`) | SPM build tool plugin that wires the tool into the build |

### Code generation flow

1. The **plugin** writes a CSV of Swift files, runs `SafeDITool scan` to build a manifest, then `SafeDITool generate`. The Bazel rule (`bazel/safedi.bzl`) and the Tuist plugin (`TuistPlugins/SafeDITuist`) run no `scan`: each runs `generate --combined-output --module-info-output` once per module with the `.safedi` files of its dependencies.
2. **`generate`** parses all files via `FileVisitor`, builds a `DependencyTreeGenerator`, and generates per-root code and mock code.
3. **`DependencyTreeGenerator`** creates `ScopeGenerator` trees, each generating its code via `generatePropertyCode`. A seam (`@Instantiable(generateDependencyTree: true)`) is a root of its own module's generation (`generateSeamRootCode`) and a leaf of every other tree; see `.claude/rules/seams.md`.
4. **Mock generation** (`generateMockCode`) creates `mock()` static methods: a flat parameter for each value the mock cannot build, and `safeDIOverrides: SafeDIOverrides = .init()`. `ScopeGenerator.MockContext` carries what a mock root needs. The steps are under "Mock generation flow" in `.claude/rules/generator-design.md`.

### Validation boundaries

- **Reject nonsense shapes.** A shape only a confused user would write gets an error, never generator support. Every valid combination of existing features, at every position and across a module boundary, is in scope, and a shape an adopter asked for is required. A discouraged shape (one label declared again along one root-to-leaf branch; siblings may share a label) is rejected only where SafeDI would generate code that does not compile or that misleads.
- **The macro prevents; the plugin trusts.** A shape decidable from one declaration gets a macro diagnostic, and the tool never re-checks what the macro rejects. Where the tool relies on a macro check to keep from trapping, it reports a plain error instead ("Never a trap on what the macro rejects"). A project upgrades SafeDI in every module at once, so no check or compatibility code serves a module an older SafeDI compiled.
- **Isolation is what the user spells.** SafeDI never infers isolation and adds no setting for it: a generated declaration takes `mockAttributes` or `generatedInitializerAttributes` as written, and a declaration in a type's own extension takes the type's isolation however the type gets it. A design that meets an isolation problem starts from that spelling, and what it does not cover is under "Isolation comes from the spelling" in `.claude/rules/generator-design.md`.

The rest (macro validation, plugin warnings and validation, deprecations) is in `.claude/rules/validation-boundaries.md`.

## Determinism

Everything SafeDI produces is identical on every run over the same inputs: generated code, diagnostics (text, order, and which is reported first), fix-its, output file names, and the bytes of manifests, `.safedi` files and caches.

- The order of a `Set` or `Dictionary` changes between runs (`Scope` hashes by object identity, so even under a fixed hash seed), and a task group's results arrive in completion order. None of these orders may reach output.
- Choose among candidates, and emit lists, in declaration order, source path order or a sorted order; never first-found or last-write-wins over an unordered collection.
- A genuinely ambiguous choice is an error or a stated tie-break, never a silent pick. Sorting only on the failure path is fine.
- A test of choice-making code needs twenty or more candidates, or a permutation of six, so that a wrong order fails on nearly every run.
- **What may follow names.** Generated code and signatures, which graphs are accepted, and which diagnostic is reported never depend on names or order. The order of suggestions inside one message, and a label sort of equivalent parameters (flat `mock()` parameters, overrides, a seam's pass-throughs), may. Fix an order-dependent choice in the change that notices it.
- The generator's own hazards are under "Determinism in the generator" in `.claude/rules/generator-design.md`.

## Growth

`generate`'s work never grows with the number of paths through a graph, and nothing is exponential. Work shared by worlds (roots, seams, mock roots) is done once per module; per world, work (time, peak memory) is at most linear in what that world alone declares, calls and writes, times the number of labels a type reads from above, with sorting allowed. A type is generated once per world. Work that grows with a product of two dimensions of a project (worlds times shared types included), with a power of one, or by a factor with each layer is a defect.

- **A difference a parameter can carry is never a variant.** Where two places build a type alike but for a value, the type is generated once and takes the value. The `@Sendable` form of a type is a second copy at most.
- **A change that adds iteration proves its growth.** A new loop, walk, memo key or collection in the generator names what it grows with, and its pull request adds a growth row in `Scripts/generate-time-check.py` or a counted step (`GenerationWork`) with a test that fails when the work grows faster than the dimension.
- **Anything else is listed debt or needs the maintainer's approval.** The debt, and what removes each item, is under "Listed growth debt" in `.claude/rules/generator-design.md`. No change raises a growth row's limit or adds debt. The one exception is the DOT graph, which draws every path by design.
- "`generate` time grows with the code it generates" in `.claude/rules/generator-design.md` says how a step counts its work.

## Where the generator is going

The generator is being rewritten from one tree per root to per-type facts. Every change to it moves toward this end state, and none moves away from it.

- **One fact set per module.** A type's facts are computed once per module run and read by every root, seam and mock root. Nothing is computed again because another root asked.
- **The tree is deleted.** New work replaces a piece of the tree path and ends with that piece removed, never kept beside it behind a switch.
- **Nothing is slower than the last release** on any benchmark shape, measured with the new path switched on.
- **Read facts; never build them.** Only the module's driver builds a fact set. No code makes a `TypeFactsGraph`, `NodeRecords` or a world from a root inside a loop over mock roots, seams or places. A fact the shared set lacks is added there, per type, never derived per root for now.
- **What differs between roots is a parameter or a small view** that refers to shared rows and cannot enumerate a subtree. Work per root is bounded by what that root itself writes (its signature and its top-level body), never by the world beneath it.
- **The bar applies from the first commit** that adds a walk, a fold, a graph or a table. Measure it switched on, alone, on the shapes with many mock roots; a row measured with the switch off is no evidence. It beats the piece of the tree path it replaces, in time, peak memory and generated lines.
- **Mock roots times types is debt of the old tree only.** No new step grows that way: over a chain of mocked types that each mock the next, builds and layouts grow with the chain's length, not its square.
- Code that already does work per root is reported with its file, line and measured share, and fixed in the shared set, not wrapped in a memo.

## Code Style

- **Compare for meaning through a projection**, never the synthesized `==` or hash of a type that carries diagnostic payload.
- **No abbreviations**, anywhere: `dependency` not `dep`, `parameter` not `param`, `declaration` not `decl`.
- **No `default` or `case _`** in a switch whose cases are knowable.
- **`for ... where`** for simple boolean filters; **`guard`** for early exits; no early return from a bare `if` (the other path goes in an explicit `else`).
- **Test names follow `method_expectation_conditionUnderTest`.**
- **No traps in shipped code.** Code under `Sources` and `Plugins` uses none of the traps `SourceRuleTests` fails on, except at a site whose waiver states the invariant that keeps it from trapping on any input, including input the macro rejects. The rules and the waiver syntax are in `.claude/rules/source-rules.md`.
- **Spell an apostrophe ’ (U+2019) in the text SafeDI emits**; a quotation mark and quoted compiler output keep theirs. `Scripts/sweep-apostrophes.py` rewrites a literal and the tests that compare it.
- **No `@unchecked Sendable` or `nonisolated(unsafe)`** in `Sources` and `Plugins` unless Dan approved the site, and no lock around a shared reference type.
- **Name the compiler at each workaround**: the Swift version and the diagnostic it avoids, in a comment.

## Testing Philosophy

Each line is stated in full in `Documentation/Design/testing-rules.md`; how to design a change's tests is in `.claude/rules/test-design.md`.

- **TDD**: write failing tests first. Design a change's tests before its code.
- **The fuzzer draws what the generator newly does**: a new shape adds a draw in the same pull request, a fixed defect adds a roll that fails with the fix reverted, and no flag turns an oracle off. Read "Drawing a change" in `.claude/rules/fuzzer-corpora.md` before changing the generator.
- **One behavior per test method. No tautological tests.** Test through the pipeline (`executeSafeDIToolTest`), with input exactly as production code would see it and valid under the macro.
- **Full `==` output comparison**, never `.contains()`. Check that an updated expectation would compile; the actual output may itself be wrong.
- **A test's title is observably verified** by its assertions.
- **Code a test with real parsed input cannot cover is removed**, and "structurally unreachable" needs a failing test or the rejection's file and line.
- **Same behavior on sibling paths** (inside and outside a cycle, seam and inline, mock and production) unless a stated reason makes it a deliberate gap, which is documented at both sites and never pinned by a test.
- **Invented names only**: nothing names a real project that uses SafeDI, or its counts.
- Before adding a test file or a fixture, read `.claude/rules/test-infrastructure.md`. Tests never write to the system temporary directory and never depend on where the checkout lives.

## Pull requests

- The title and description become the squash commit: write them for a newcomer reading `git log` a year later. Say what changes in SafeDI's user-facing terms and why, the tests in a sentence, and the leftovers; no local paths, scratch files, decision identifiers, review rounds or history. Update the description with every push. A fix found in passing gets its own pull request.
- Each "Found and not fixed" item states its plan: a named pull request (linked both ways), a near-term follow-up release and why (never a version number), or left and why. A leftover earns a pull request only if it generates code that does not compile, or a wrong value, in a shape a real adopter writes.
- Work planned as several pull requests starts only after the whole plan is reviewed for soundness, never on a plan assembled piece by piece.

## Where the rest lives

The deep rules load on their own when you Read, Write or Edit a matching file (`.claude/rules/*.md` with `paths:`). Grep and Glob load nothing, so before changing an area from a file outside it, read its file.

If your session started outside the worktree you are editing, nothing loads on its own: Read the files listed here for your area first.

| Before touching | Read |
|---|---|
| "Conditional compilation": `#if` handling, scan's cache, plugin build settings | `.claude/rules/conditional-compilation.md` |
| module membership, "Access between modules", generated imports | `.claude/rules/module-membership-and-access.md` |
| "Types a module cannot name": two modules' declarations of one name, the duplicate-name error | `.claude/rules/types-a-module-cannot-name.md` |
| "Type requirements query": `SafeDITool query needs` | `.claude/rules/query-needs.md` |
| "Serialization": `.safedi` files, the scan cache, `BinaryCoding` | `.claude/rules/serialization.md` |
| a script, a hook, a skill; running CI for one branch | `.claude/rules/scripts.md` |
| a workflow, a CI job, runners, timeouts, `verify.yml`, the coverage gate | `.claude/rules/ci.md` |
| CI's cache of passed compile checks, its identity, the sharing workflow | `.claude/rules/passed-compile-checks.md` |
| "File path spelling": any path comparison, the paths a diagnostic prints, finding another module’s file again | `.claude/rules/file-paths.md` |
| "Validation boundaries": a diagnostic, a macro check, a plugin check | `.claude/rules/validation-boundaries.md` |
| reserved names, nested-type qualification, identifier spelling, `any` | `.claude/rules/reserved-names-and-spelling.md` |
| "Cycle mechanisms": cycle closing, builder function names, sibling order, deep walks | `.claude/rules/cycle-generation.md` |
| "Cycle mechanisms": `isPropertyCycle`, `cycleEdges`, memoized walks, erasure | `.claude/rules/cycle-edges.md` |
| "Cycle mechanisms": a cycle or received-property walk | `.claude/rules/cycle-validation.md` |
| "Mock generation specifics": `mock()` bodies, hand-written mocks, overrides | `.claude/rules/mock-generation.md` |
| `mockRootParameters` or `seamMockBuilders` in `ScopeGenerator.swift`, which does not load it | `.claude/rules/mock-generation.md` |
| promotion to the mock root, parameter naming | `.claude/rules/mock-root-promotion.md` |
| a mock root laid out from node records, its tree names compared with its world's, a root that builds no tree | `.claude/rules/mock-node-records-layout.md` |
| a production or seam root laid out from node records, what forces a root's tree | `.claude/rules/node-records-layout.md` |
| `LazilyInstantiated` anywhere | `.claude/rules/lazily-instantiated.md` |
| `generateMock: .public`, generated attributes; a public mock's or a seam's own mock's builders that take nothing | `.claude/rules/public-mocks.md`, `public-mock-builders.md`, `calling-mock-hole-builders.md` |
| `generateDependencyTree: true` (seams) | `.claude/rules/seams.md`, `seam-access-proof.md`, `seam-generation.md`, `seam-builder-structs.md`, `seam-carriers.md`, `seam-holes.md`, `seam-hole-fills.md`, `seam-signature-passes.md` |
| a seam's or public mock's design: the contract, retention, hand-written builders | `.claude/rules/seam-and-mock-contract.md` |
| a generator's design: type spelling, cost, captures, parallel work, runtime safety | `.claude/rules/generator-design.md` |
| a tree's plan by declaration (`Generators/CycleTree`) | `.claude/rules/cycle-tree-per-type.md` |
| the construction memo; a decision made while code is emitted | `.claude/rules/construction-memo.md`, `construction-memo-calls.md`, `emission-decisions.md` |
| a source rule, `SourceRuleTests`, a waiver | `.claude/rules/source-rules.md` |
| a change's tests, before writing them | `.claude/rules/test-design.md` |
| a new test file, a fixture's file name, a temporary or expected path in a test | `.claude/rules/test-infrastructure.md` |
| `Documentation/`, `README.md` | `.claude/rules/documentation.md` |
| a breaking-change judgment, release notes, `publish.yml`, packaging | `.claude/rules/releases-and-packaging.md` |
| "Graph fuzzer" | `.claude/rules/fuzzer-overview.md`, then `fuzzer-known-issues.md`, `fuzzer-seam-draws.md`, `fuzzer-seam-oracles.md`, `fuzzer-builder-surface.md`, `fuzzer-gating-checks.md`, `fuzzer-corpora.md`, `fuzzer-seam-dependencies.md`, `fuzzer-value-oracles.md`, `fuzzer-every-depth-overrides.md`, `fuzzer-remedy-oracle.md`, `fuzzer-calling-mocks.md`, `fuzzer-calling-mock-draw.md`, `fuzzer-calling-mock-limits.md`, `fuzzer-query-oracle.md`, `fuzzer-public-mock-corpus.md`, `fuzzer-release-acceptance.md`, `fuzzer-base-comparison.md`, `fuzzer-nested-cycle-hole.md` |
| Bazel rules | `bazel/CLAUDE.md` |
| the macro target's sources (what it compiles of SafeDICore) | `Sources/SafeDIMacros/CLAUDE.md` |
| the Tuist plugin | `TuistPlugins/CLAUDE.md` |

Each rules file stays under 32,000 characters, each directory `CLAUDE.md` under 1,500 characters, and this file under 2,900 words; `Scripts/check-claude-instruction-files.sh` fails CI otherwise. Add a rule to the file that owns its topic, never here, unless every change needs it.
