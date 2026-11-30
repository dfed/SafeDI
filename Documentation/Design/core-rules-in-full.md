# The core rules in full

`CLAUDE.md` states each of these rules in a line. This is their whole text, with the reasons: build and test, architecture, validation boundaries, determinism, growth, code style and pull requests. The listed growth debt is in `.claude/rules/generator-design.md`, and the testing rules are in [testing-rules.md](testing-rules.md).

## Build & Test

```bash
swift build --traits sourceBuild   # Build all targets
swift test --traits sourceBuild    # Run all tests
./CLI/lint.sh                      # SwiftFormat — must pass before every push
swift test --traits sourceBuild --enable-code-coverage  # Coverage report
```

SwiftPM itself leaves a few `TemporaryDirectory.*` folders in `$TMPDIR` on every `swift` command (`build`, `test`, `run`), so point `TMPDIR` at a folder outside both the system temporary directory and the checkout when you run one locally (`mkdir -p ~/Library/Caches/SafeDITests/swiftpm && TMPDIR=~/Library/Caches/SafeDITests/swiftpm swift test …`), and empty it afterwards; `./CLI/lint.sh` already does this for its own run, in a folder under the gitignored `CLI/.build` that it removes when it exits. Inside the checkout, a test on an older branch that still writes fixtures to `TMPDIR` would have them read as part of the project.

The `sourceBuild` trait is required for local development to compile SafeDITool from source. Without it, the plugin uses the prebuilt binary from the artifact bundle.

Always lint before pushing. Always run the full test suite after changes — don't rely on filtered runs alone.

Formatting changes from `./CLI/lint.sh` go in a commit of their own, after the change. Coverage stays at 100%: every added or changed line under `Sources/` and `Plugins/` runs in a test or is removed. 2.x builds with Swift 6.2; a newer local compiler accepts code that fails there, so CI settles whether a change compiles. After resolving a conflict by hand, build the tests and check that no conflict marker is left before pushing; after a rebase, run the tests main changed; after merging documentation, check that the merge restored no text the base deleted. Never run an older release's test suite, which writes into the system temporary directory; compare with a release through its built `SafeDITool generate`.

**Run an integration before describing it.** A claim about what SwiftPM, Xcode, Bazel or Tuist passes the tool cites a captured build or a harness case.

## Architecture

SafeDI is a compile-time dependency injection framework for Swift. It uses Swift macros (`@Instantiable`, `@Instantiated`, `@Received`, `@Forwarded`) to declare dependency graphs, then generates initializer code and mock methods via a build tool plugin.

### Key modules

| Module | Role |
|--------|------|
| `SafeDICore` | Models (`TypeDescription`, `Property`, `Instantiable`, `Dependency`), visitors (`FileVisitor`, `InstantiableVisitor`), generators (`ScopeGenerator`, `DependencyTreeGenerator`) |
| `SafeDIMacros` | Swift macro implementations (`@Instantiable`, `@Received`, etc.), compiled with the SafeDICore files they use; see `Sources/SafeDIMacros/CLAUDE.md` |
| `SafeDIToolLibrary` | The CLI's `scan`, `generate`, `query`, and `dump` subcommands — scans Swift files for `@Instantiable` types, builds dependency tree, generates output; `query` reports what one type needs |
| `SafeDITool` | The executable, which only runs `SafeDIToolLibrary`'s root command (`SafeDIToolCommandLine.rootCommand`). The commands live in a library so that the test targets depend on a library: Swift Build orders a target that depends on an executable target after the module it imports only when that target is a test target nothing depends on, which `SafeDIToolTestSupport` is not. The executable keeps the name `SafeDITool`, which names the tool the plugin asks for and the binary releases ship |
| Plugins (`SafeDIGenerator`) | SPM build tool plugin that wires the tool into the build |

### Code generation flow

1. **Plugin** writes CSV of swift files → runs `SafeDITool scan` to build manifest → runs `SafeDITool generate` to produce code. The Bazel rule (`bazel/safedi.bzl`) and the Tuist plugin (`TuistPlugins/SafeDITuist`) run no `scan`: each runs `generate --combined-output --module-info-output` once per module, passing the `.safedi` files of the modules it lists as dependencies.
2. **`SafeDITool generate`** parses all files via `FileVisitor` → builds `DependencyTreeGenerator` → generates per-root code + mock code
3. **DependencyTreeGenerator** creates `ScopeGenerator` trees → each generates its code via `generatePropertyCode`. A seam (`@Instantiable(generateDependencyTree: true)`) is a root of its own module's generation (`generateSeamRootCode`, per access tier an initializer only generated code calls, whose labels start with `__safeDI_`, preceded by a plain one that forwards to it where the module sets `generatePlainDependencyTreeInitializers` and the tier takes an argument, plus a guard enum) and a leaf of every other tree, which calls that initializer; see `.claude/rules/seams.md`.
4. **Mock generation** (`generateMockCode`) creates `mock()` static methods: a flat parameter for each value the mock cannot build, and `safeDIOverrides: SafeDIOverrides = .init()`, whose fields are override closures or nested `SafeDIMockConfiguration` values; `ScopeGenerator.MockContext` carries what a mock root needs (the mock condition, flat parameter defaults, cycle edges, the module's public mock context). The steps of mock generation are under "Mock generation flow" in `.claude/rules/generator-design.md`.


### Validation boundaries

Validation is split between the macro and the plugin based on available context:

- **Reject nonsense shapes.** A shape only a confused user would write gets an error, never generator support. "Reject" covers nothing else: every valid combination of existing features, at every position and across a module boundary, is in scope, and a shape an adopter asked for is required. A discouraged shape (one label declared again along one root-to-leaf branch; siblings may share a label) is rejected only where SafeDI would generate code that does not compile or that misleads.
- **The macro prevents; the plugin trusts.** A shape decidable from one declaration gets a macro diagnostic (the rename check under "Plugin validation" stays in the plugin by ruling), and the tool never re-checks what the macro rejects. Where it relies on a macro check to keep from trapping, it reports a plain error instead, as "Never a trap on what the macro rejects" in `.claude/rules/validation-boundaries.md` describes. A project upgrades SafeDI in every module at once, so no check or compatibility code serves a module an older SafeDI compiled.
- **Isolation is what the user spells.** SafeDI never infers isolation and adds no setting for it: a generated declaration takes `mockAttributes` or `generatedInitializerAttributes` as written, and a declaration in a type's own extension takes the type's isolation however the type gets it. A design that meets an isolation problem starts from that spelling, and what it does not cover is under "Isolation comes from the spelling" in `.claude/rules/generator-design.md`.

The rest of this section (macro validation, plugin warnings, plugin validation, deprecations, and "Never a trap on what the macro rejects") is in `.claude/rules/validation-boundaries.md`.

## Determinism

Everything SafeDI produces must be identical on every run over the same inputs: generated code, diagnostics (their text, their order, and which one is reported first), fix-its, output file names, and the bytes of manifests, `.safedi` files and caches.

- Swift seeds hashing per process, and `Scope` hashes by object identity, so the order of a `Set` or `Dictionary` changes between runs — for scopes, even under a fixed hash seed. A task group's results arrive in completion order. None of these orders may reach output.
- When code chooses among candidates or emits a list, use declaration order, source path order, or a sorted order. Never use first-found or last-write-wins over an unordered collection.
- When a choice is genuinely ambiguous, report an error or apply a stated tie-break. Do not pick silently.
- Sorting only on the failure path is fine, and keeps the success path cheap: visit everything, and keep the candidate that sorts first only when there is something to report.
- A test of choice-making code needs enough candidates that a wrong order fails on nearly every run: twenty or more, or a permutation of six. A fixture with one candidate cannot catch this class of bug.
- The generator's own hazards (the fulfilling-instantiable map, a loop over a `Set<Scope>`, choosing a diagnostic by source location) are under "Determinism in the generator" in `.claude/rules/generator-design.md`.
- **What may follow names.** Generated code and signatures, which graphs are accepted, and which diagnostic is reported never depend on names or order. The order of suggestions inside one message, and a label sort of equivalent parameters (flat `mock()` parameters, overrides, a seam's pass-throughs), may. Fix an order-dependent choice in the change that notices it.

## Growth

`generate`'s work never grows with the number of paths through a graph, and nothing is exponential. Per world (a root, a seam, a mock root), `generate`'s time and peak memory are at most linear in the declarations and edges the world reads, times the number of labels a type reads from above, plus the size of what it writes, with sorting allowed. A type is generated once per world, except as listed under debt. Adopters' graphs are large and every build pays for `generate`, so work that grows with a product of two dimensions of a project, with a power of one, or by a factor with each layer is a defect, a quadratic step as much as an exponential one.

- **A difference a parameter can carry is never a variant.** Where two places build a type alike but for a value, the type is generated once and takes the value; a second copy of its code or its facts is growth with places. The `@Sendable` form of a type is a second copy at most, a constant factor and not growth.
- **A change that adds iteration proves its growth.** A new loop, walk, memo key or collection in the generator names what it grows with, and its pull request adds the proof: a growth row in `Scripts/generate-time-check.py` whose larger graph multiplies that dimension, or a counted step (`GenerationWork`) with a test that fails when its work grows faster than the dimension does.
- **Anything else is listed debt or needs the maintainer's approval.** Debt is listed here or as a growth row whose limit is above its larger graph's own multiple, with what removes it. No change raises such a limit or adds a row with one; the change that removes the growth lowers or deletes it.
- **Listed debt:**
  - A tree emits a node for each path to a type, so an inline tree's code, and the time and memory to write it, grow with the paths; building each type once from node records and per-type facts removes it.
  - A type read in more than one form (as a value and through `LazilyInstantiated` or `SendableLazilyInstantiated`, under a rename or an only-if-available read) is written once per combination of the forms its labels are bound in, which can double with each such label. Production code and mocks both write it so, as released versions’ production code already does; the graph fuzzer draws such graphs, and the lifelike benchmark graphs have none.
  - Each mock root writes its own tree, so a module's mock code grows with its mock roots times their types.
  - A mock root's tree build grows faster than its types.
  - The layout engine computes a partition twice.
  - A seam's signature is still computed from its tree, and the holes a seam passes up and its re-entries are not yet shown linear.
  - The walk that reports a rejected graph visits paths.
  - Debug builds compare the tree with the records at every place while the tree exists.
- **One exception:** the DOT graph draws every path, by design.
- "`generate` time grows with the code it generates" in `.claude/rules/generator-design.md` says how a step counts its work.

## Code Style

- **Compare for meaning through a projection.** A comparison for meaning (settling, the callers' view, a guard hash) uses an explicit projection, never the synthesized `==` or hash of a type that carries diagnostic payload.
- **No abbreviations.** Use `dependency` not `dep`, `parameter` not `param`, `declaration` not `decl`. Everywhere: variables, functions, tests, comments, commits.
- **No `default` or `case _` in switch statements when all cases are knowable.** Enumerate all cases explicitly for compile-time safety.
- **Use `for ... where` for simple boolean filters** instead of `guard ... else { continue }` inside the loop body.
- **Use `guard` for early exits**, not `if condition { continue/return }`.
- **No early return from bare `if`.** If an `if` branch returns, the non-returning path must be in an explicit `else` clause. Never fall through after `if { return }`.
- **Test names follow `method_expectation_conditionUnderTest`** pattern (e.g., `mock_disambiguatesAllParameters_whenThreeChildrenShareSameLabel`).
- **No traps in shipped code.** A validated tree, and the code generated from it, never crash. Code under `Sources` and `Plugins` uses none of the traps `SourceRuleTests` fails on (`.claude/rules/source-rules.md`), except at a site whose waiver states the invariant that keeps it from trapping on any input, including input the macro rejects ("Never a trap on what the macro rejects").
- **`SourceRuleTests` enforces source rules**, listed with the waiver syntax in `.claude/rules/source-rules.md`.
- **Spell an apostrophe ’ in the text SafeDI emits.** Diagnostics, fix-its, help and generated comments use ’ (U+2019), never '; a quotation mark and quoted compiler output keep theirs. `Scripts/sweep-apostrophes.py` rewrites a literal's apostrophes and the tests that compare them.
- **No `@unchecked Sendable` or `nonisolated(unsafe)`.** The compiler proves the concurrency safety of SafeDI's own code (`Sources` and `Plugins`; a test fixture's types are input); disentangle the state instead. `SourceRuleTests` fails on either unless Dan approved the site. Nor a lock around a shared reference type (`.claude/rules/generator-design.md`).
- **Name the compiler at each workaround.** A workaround for an older Swift or one platform's compiler, and a test that exists for it, names the Swift version and the diagnostic it avoids in a comment. The workarounds SafeDI's own sources need are in `.claude/rules/source-rules.md`.

## Pull requests

- The title and description become the squash commit: write them for a newcomer reading `git log` a year later. Say what changes in SafeDI's user-facing terms and why, the tests in a sentence, and the leftovers; no local paths, scratch files, decision identifiers, review rounds or history. Update the description with every push. A fix found in passing gets its own pull request.
- Each "Found and not fixed" item states its plan: a named pull request, a near-term follow-up release and why (never a version number), or left and why. A leftover earns a pull request only if it generates code that does not compile, or a wrong value, in a shape a real adopter writes.
- A "Found and not fixed" item whose fix is an open pull request links it, and that pull request links back.
- Work planned as several pull requests starts only after the whole plan is reviewed for soundness (rework, design coherence, scope, dependencies, risk), never on a plan assembled piece by piece.
