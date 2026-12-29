# Reading generated code

`read-generated-code` works out which object each type of an app receives by reading the code SafeDI generates, without compiling or running it. It starts at each root, opens every builder and lazy value, and follows each loop until its state repeats.

```bash
swift build -c release --package-path Scripts/generated-code-reader
read-generated-code TOOL APPS.jsonl OUT.jsonl [JOBS]
```

- `TOOL` is a built `SafeDITool`, or `-` where a row already holds the generated code under `made`.
- A row of `APPS.jsonl` has `id`, `order` and `text`. The text holds the app’s modules, each after a line `// module: NAME package: PACKAGE`.
- `KEEP=FILE` stores the generated code, `STATES=N` sets the most places read per app, and `MOCKS=1` reads each generated mock function in place of the roots. `MOCKS=passed` reads each mock once per optional parameter, with that one given, and `MOCKS=required` once per required parameter, following what is given for it.

| Verdict | Meaning |
|---|---|
| `RIGHT` | Every received value is the nearest one above it |
| `WRONG` | A value is an older one, `nil`, extra or wrongly shared |
| `WINDOW` | An optional is left `nil` though a type above could fill it |
| `CRASH`, `CUT` | The code reads itself without end, or the walk stopped at its limit |
| `REFUSED` | `SafeDITool` wrote an error |
| `NOT-COMPARED` | Nothing wrong was found, but a value or two couldn’t be told from another one; `uncompared` names them. It is never counted as right |
| `NOT-READ` | The program can’t read the app, and says why. It is never counted as right |
| `NO-ROOT` | The app has no root |

Each row of the result has the SHA-256 of the app’s text in `sha256`, and `read`, which is true only where the app was followed to its end; the verdict says nothing without it. `findings` names every mistake: `what`, `type`, `property`, `way` (how the place is reached), `round` (how many objects of the type stand on that way, this one included), and the object `found` and `expected`, each by the place that declares it.

With `FORMS=run-forms.txt` a row also gets `newForms`: statements, calls, closures and declarations of its generated code that no really run app has shown, with the app’s names taken out, and an example each. The verdict of such a row needs a real run of at least one app with that form. `LEARN=FILE` writes the forms of the apps read, to add those of a new real run.

It can’t see races, crashes of an actor check, or whether Swift accepts the code. With `MOCKS=1` it passes made-up values for required parameters and leaves the others at their defaults; `MOCKS=passed` and `MOCKS=required` say whether a given parameter arrives. Where two required parameters share a label and a type, it only sees that each arrives somewhere. `MOCKS=overrides` sets each value of `safeDIOverrides` alone, nested ones too, and then all together, and names every place where the app’s own generated code (`made`) and another version’s (`others`) hand over something else; `override-verdicts.py DIRECTORY OUT` turns those differences into one verdict per app. Where the other version has `nil` or nothing at all, a new value is judged against the nearest one like any other, and reads as `NOT-READ` where that can’t be told. A value that only the mock’s own setting holds, at a place where the other version has `nil`, is `WRONG`: nothing can make it there. A setting missing in a later round of a loop is judged by the declarations (`override_places.py`): a property entered again keeps the setting it had. An app that no other version generates code for reads as `NOT-READ`. A value counts by what each call hands over, never by the name of a parameter; another name for the nearest value on both sides is no difference. The column `on 412` says what the comparison rests on, also where the verdict is `RIGHT`.

With `MOCKS`, a mock of more than 3,000 states (20,000 elsewhere, or `STATES`) reads as `CUT`, which is no verdict. The verdicts of `MOCKS=1`, `passed` and `required` alone have two limits: where they say `RIGHT`, they don’t say what another version gives, and they don’t read what `safeDIOverrides` puts in. Only `MOCKS=overrides` reads that.

`sum.py` adds a result up, `plant.py` and, for mocks, `plant-mocks.py` and `plant-loops.py` plant mistakes in right code to see which ones are found (`plant-loops.py` loses a passed value from the second round of a loop on), `plant-overrides.py` takes out a `let … = nil` or enters a place beneath a mock with a new configuration, `plant-shared.py` makes a value once where the mock should make it anew for each opening or place, `plant-nearest.py` takes out `nearestOfType: true`, `plant-production-shared.py` and `plant-production-pairs.py` do that in production code (one value from outside its function, from a static or file-level constant, or handed to two types; plain, lazy, struct, or made by a function), and `land.py` compares a new version with older ones. `read-proof-set.sh` gives one verdict per text for a set of texts with their generated code: it reads the production code and the mocks, and both count. `read-and-compile.sh` reads and compiles many texts with one command: it compiles each pair of text and generated code once, in Swift 6 and, where that refuses, in Swift 5, and does the same on an older version where ours isn’t right or isn’t accepted. It needs a folder with SafeDI’s own module and library, built by the same compiler. `compile-pairs.py` compiles the code of two versions side by side, about five times faster: a module that both wrote alike is compiled once, and Swift 5 runs only where Swift 6 refuses.

What a root’s caller hands in is read twice: first every value and place is handed in, then every optional one is left out. A place that only the caller can fill has to hold what the caller hands in at every depth, or it reads as `WINDOW`; `(nil)` behind a root’s name marks the second reading. `plant-callers.py` plants a lost optional protocol, array and closure. Code under `#if swift(…)` is read once as Swift 6 and once as Swift 5; “in Swift 5” in `reason` marks a fault that only the second reading has. Each builder is opened twice, and an object, lazy wrapper or caller’s value that both openings hold where a type declares its own reads as `SHARED`, a kind of `WRONG`. So does a value that generated code keeps in a static or file-level constant, and one that a builder is opened with where a type declares its own. This holds for structs too, also where nobody could tell two equal ones apart. After the roots come the library screens that none of them opens. A way of more than 1,000 steps ends as `NOT-READ`: values that hold the last round’s value inside them never repeat.

Values that a builder is opened with are compared by where they come from: each opening gets values of its own, and what a page forwards has to be those. `forwarded-values.txt` is an app that forwards a string, a struct, a closure and a builder, and `plant-forwarded.py` plants an older one of each in every form that hands it on, 19 in all.

A value that SafeDI builds is told by the call that made it, also where two structs hold the same. A value that comes from the app’s own code and holds nothing with an identity can’t be told from an equal one. `uncompared` lists such places, and `foreign` and `unforwarded` count builders from outside and values handed to a builder that couldn’t be compared.

`unused` names what a generated initializer, or a function inside it, takes and never reads. It doesn’t change the verdict: a value may be lost there, or nothing beneath asks for it. Compare it between two versions.
