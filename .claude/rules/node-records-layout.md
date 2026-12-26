---
paths:
  - "Sources/SafeDICore/Generators/NodeRecords/{DependencyTreeGenerator+NodeRecords,NodeRecordsObservation,TreeForcers}.swift"
  - "Sources/SafeDICore/Generators/DependencyTreeGenerator+SeamDriver.swift"
  - "Tests/**/*TreeForcer*"
---

# Production and seam roots laid out from node records

A root’s code, a seam’s own included, is written from the bodies of its module’s types (`TypeBodies`), its calls of seams included: “Roots written from the module’s bodies” says how. Node records lay out only mock roots (`mock-node-records-layout.md`), so what this file says of them is about those. The place tree is deleted: a root nothing lays out is refused with "SafeDI cannot yet generate code for …" (`DependencyTreeGeneratorError.notLaidOut`). A change that refuses a root, or throws for it, where it generates today adds a refusal.

## The byte rule

A layout has to give 2.4.5's values in both modes, compile, and leave everything a user can write or see unchanged (initializer and mock parameters, override fields, protocols, public names). Private `__safeDI_` names and the order or shape of private code may differ. It still has to be the same on every run, not depend on names or order, and not write more or grow faster than the layout it replaces. A changed test expectation or pin is listed with its reason, as now.

## What lays each root out

| Root | Laid out by | Refused as |
|---|---|---|
| A root of any module, a seam’s own included, whether or not it calls seams | `rootTrees`, from one `TypeBodies` for all the module’s roots | nothing refuses it; a seam whose signature is not read from facts is `TreeFallback.seamOwnRootTree` |

`RootScopeInfo.Built` has the one case `nodeRecords`. `TreeFallback`, `TreeForcer` and `TreeReader` keep their names from the tree: each names why a root is refused, or what a run reads beside a root’s code, and none names a second way to write it.

## Roots written from the module’s bodies

- **A type has one body per module** (`TypeBody`): what it binds in build order, what it reads and calls, and its rows, which are what it or a body it calls reads and nothing it binds answers. A second body is for the calls inside a `@Sendable` function. A body is made by the first root that reaches the type and never changes.
- **A read is answered by the nearest declaration above it.** The body answers it where it binds the label in a type that gives the value; otherwise the read is a row, which every call of the body answers in turn. A declaration bound after the read hides the ones further out, so a read only if available gets `nil` there.
- **Declarations alone order a function’s parameters** (`TypeBodies.orderRows`): what the type is forwarded and what it receives, as it declares them; then what each type it builds takes, in that type’s order; then what only its own loop of calls reads, the nearest reader’s values first and, of those equally far, by the order of its calls (`orderRows(ofLoop:)`, which meets each row a call hands on once). No label, no root and no place in the source decides any of it. No call reads a lazy wrapper’s instance to hand it on: a function that any call has a wrapper for takes a wrapper (`RootCode.arguments(of:calling:in:)`), so no order of parameters makes a value early.
- **A plain lazy wrapper that a `@Sendable` function would capture is an error (`RootCaptures`), but not in a loop.** Where a call outside every `@Sendable` function hands the wrapper to a type in a loop of types, and what reads it reads the instance, the function takes and captures the wrapper (`RootReads.Row.isCapturedAsSendable`) and the compiler reports it: a warning in Swift 5, an error in Swift 6. SafeDI never makes the value early there, nor hides the capture. 2.4.6 builds some of those roots, which ones depends on what else the root builds, and SafeDI cannot tell which types are `Sendable`.
- **A root adds what differs** (`RootReads`): which bodies it reaches, and for each row whether its calls have a value, in which form, and whether every call hands one item of the root’s own, which the function then captures. `RootCode` spells the functions, and `RootCaptures` finds the wrapper a `@Sendable` function would capture, for a root whose answers say there may be one.
- **A function that constructs an actor makes a loop’s builder itself** (`RootReads`): Swift 6 lets a function send its own local value into an actor’s initializer, but not a plain parameter. Where every call would hand it the same member of one loop, the function, and every one that calls it, is declared inside the function that binds the loop. Where two types declare the loop, no function can make the builder of both, so the parameter is a function that makes one (`RootReads.Row.takesMaker`). Where any call hands on a value that a type is forwarded, holds or shares, the parameter stays plain. Nothing here asks what is `Sendable`. Mocks keep plain parameters, because an override’s closure outlives the call.
- **An actor in a loop takes a level through a closure where the level may hold a round’s value** (`TypeBodies.markLevelsSentToActors()`): a function that builds an actor declares its level `sending` only where every caller surely gives the level away. The level of a later round takes that round’s forwarded value, of which SafeDI can’t tell that it is `Sendable`, so there the function takes `up: @escaping () -> …` and calls it in the initializer’s argument (`TypeBody.Row.isReadByClosureForActor`). Swift 6.2 refuses a plain parameter (“sending 'up' risks causing data races”) and accepts what a closure returns. Deliberate gap: a level’s member at a place held in a builder keeps the plain parameter, since it spells `$0`.
- **A lazy value’s wrapper is taken where one call has one**: a function that one call hands a `SendableLazilyInstantiated` and another an instance takes the wrapper, and the call with the instance wraps it. The first call says that the type is `Sendable`, and Swift 6 lets the function hand the parameter to an `actor` (`RootReads`, `SafeDIToolLazyValueSentToActorTests`). Where any call hands it a `LazilyInstantiated`, it takes that. An `actor` whose lazy child reads the value then doesn’t compile in Swift 6, as in 2.4.6; declaring it as a `SendableLazilyInstantiated` repairs it.
- **What a seam receives only if available counts at its places only where a call hands it.** A level hands the seam’s own parameters as fields, which are there for every root; whether some call of this root hands one is read of the calls (`RootReads.leaveOutParametersThatEveryCallHandsNil()`), and only for a root whose `@Sendable` functions would capture a wrapper otherwise. So every other root’s text takes such a value and hands on its `nil`.
- **A call of a seam is a body too** (`TypeBody.Kind`), and so is each level of the seam’s enums that leads to a place the root fills: one per case, however many ways lead to it (`Hole.fillCaseKey`). A level’s function takes what the fills beneath it read, as a type’s does, so a seam called again inside its own fill hands on the nearest value. A level that opens another seam’s level is written once for the file, generic over what its places build, and takes that as a closure (`.placeBuilder`).
- **What a seam hands its places is read off its published levels** (`TypeBodies.lookUp(_:at:inLevel:)`): a value the level hands comes before the root’s, and a lazy value follows `passesWrappers`.
- **A seam’s own root is a body too.** Its open places are items that start after their siblings (`WaysToPlaces`), and between the two starts what leads to a place only through the type itself, built again further around a loop and through a fill of another library’s place, for the same property or where the library also enters the loop beyond the type (`BuildsOnEveryWayToPlaces`, never in a mock; what the library publishes orders each declaration of such a type by what all of them read, as its code builds the type in one order; what leads back without one keeps 2.4.6’s declared order, so that a place above it reaches the next round), its levels (`TypeBody.LevelUse`) are rows like any value, and a seam of the same module it builds is a call (`TypeBody.Library`). A level is handed on in the family the body was entered with; the way into a loop ends at the first type of the loop it reaches.
- **A level read in a wrapper’s closure is bound before the closure** (`RootCode.namesOfLevelsReadFirst(in:)`), so that the closure keeps only what the level holds, unless that would make a lazy value early or the member takes no value. A member without values is called in the closure, once per call of the builder, as the library’s caller expects of a builder.
- **Values a level hands its members in run structs are bound once** (`RootCode.bindRuns(in:)`): `seam-carriers.md`.
- **Fills are judged once per module**, over the module’s declarations (`ModuleFillJudgeWorld`), in one walk from every root (`FillFindingsFromFacts.reportedInPlaceOfTrees`). Only a run that finds something walks each root alone, to tell whose the findings are. The judge asks for every entry a library lists of a case, not only the one the call was made with. An entry stands for every way to its place (`SeamSignature.Hole.ways`), and what only another way has above it is told to the entry from the types (`SeamPlaceWays.declarationsOnOtherWays`). A call is judged for a fill where some way to it lies outside that fill and outside the fills of every call that passes it, which `FillsEnclosingOnEveryWay` reads off a tree of dominators, so no call holds a set of the keys around it. Each call reads its fills’ trees, the calls inside them included, so `readingFillTrees` grows with the declarations times the calls around each. A label a seam’s loop hands on in another form than a fill reads is found in the bodies (`LoopLabelsHandedInOneForm`).
- **A signature names a library’s own types without their modules**, except on the way to a place (`typesToOwner`), and two modules may each keep a type of one name. Look one up there, by module and name (`[TypeDescription: Instantiable].declaration(of:)`); the called type declares the first step.
- **Names in this layout.** A level’s function is named for its builder or its case, as a type’s is, and takes the fills’ rows, never a `scope` struct. A member’s closure takes what the library hands as `values` or `values_<label>`, with `_` appended until no name a function of the root or its calls read is hidden (`RootCode.valuesNames`). So the names `seam-hole-fills.md`, `seam-builder-structs.md` and `seam-carriers.md` give for level functions, fills and their parameters hold for roots laid out from node records and for mocks, and what they say of the library’s declared types holds for both.
- **`query graph`** lays nothing out: it reads what each receive is handed from the module’s bodies (`ReceivedValues`).

## What refuses a root

Nothing refuses a production root or a seam’s own root for how it is written, so each root’s forcers (`TreeForcer`) are empty and `generate --tree-forcers-output` says `none` for it; the option and its types go with the mocks’ node records. A mock root’s refusal is in `mock-node-records-layout.md`. A fill the judge finds findings of generates nothing for its root, and the run reports the findings (`DependencyTreeGenerator.FillFindingsFromFactsRoot`).

## A label received in several forms

In a production or seam world, a receive only if available is a read of its channel, its label and its form (`Read.form`, the received type without its optional), so types beneath one function can receive one label as `Leaf?` and as `LazilyInstantiated<Leaf>?`. The nearest declaration of the label answers each read whose form it provides, and `nil` answers every other; no read looks past it. A function takes one parameter per label, whose type provides every required form and every form some call answers with a value (`TypeFactsWorld`’s `parameterType`, from `TypeFactsFormsAnswered`), and a receive of another form is passed `nil` inside the function. Every place that asks what a label’s reader gets asks for the form: a place that asks by label alone gives one reader another’s answer, which is a wrong value and no error.

A mock’s world still reads such a receive by label, with form `-1`: a deliberate gap, stated at `Read.form` and in `TypeFactsGraph.binding(at:of:)`.

## A dependency loop through another module’s seam

An app’s type that fills a seam’s place can build that seam again, so a call inside a fill names functions that a call around it declares. The world has several routes to such a call, and `FilledCallRoutes`, made once per world, answers for all of them together; a question asked of one route alone, or of a function’s name instead of the call that declares it, is wrong for some loop.

- A `@Sendable` function captures no plain local function. Where a `@Sendable` function names a function of a filled call, that function is marked `@Sendable` or declared inside it.
- A call names a plain function of a call around it where every route that passes a `@Sendable` function passes a call that declares that function’s fill (`passCallDeclaring(_:beforeSendableFunctionReaches:)`). Where one passes none, the root is refused (`fillHoldsCall`).
- A call’s own plain functions are declared where the call is spelled wherever some route passes a `@Sendable` function inside a fill around it (`isPastSendableFunctionInFill(_:)`), since the root would keep them outside that function.
- The sets of fills declared above a call are trees over the fills’ numbers whose halves every set shares, and the answer for each pair of halves is kept. Copying or climbing the sets for each call grows with the square of the depth, or of a seam’s places.
- The routes are made only where a call lies inside a fill of another and some function is `@Sendable`, and a variant is looked at again only where what its routes pass has changed.
- A call of another module’s public mock is not answered for all routes: its loops past a `@Sendable` function stay refused (`PublicMockEnclosingCalls`).

## A seam’s own root

A seam’s signature is read from the facts of its world; a seam whose signature they do not read reports an erased instantiator’s mismatch at one of its places or holes, or else is refused with the reason (`SeamOwnRootTreeReason`).

`generate_writesASeamsOwnRootAlike_whenATestObservesTheRunAndWhenNoneDoes` runs a seam’s module with and without an observer and requires the same text ("Observers record and never choose a path" in `test-design.md`).

## Tests

`NodeRecordsObservation.laysOutRoots` is a test’s mode, off in every build: it keeps each root’s scope after its layout (`RootScopeInfo.kept(_:)`).

No run builds anything beside a root laid out from its records to compare the two. A root’s records are held to the test’s expected text, its compiled code, its values and its diagnostics, and, across the corpora, to the values the last release’s code builds and the compile checks (`NodeRecordsOracleObservation.Exemption.checkedByValuesAndCompiles`). An observed run hands the test what the records refuse or lay out (`NodeRecordsReport`).
