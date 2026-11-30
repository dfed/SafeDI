---
paths:
  - "Sources/SafeDICore/Generators/NodeRecords/{DependencyTreeGenerator+NodeRecords,NodeRecordsObservation,TreeForcers}.swift"
  - "Sources/SafeDICore/Generators/DependencyTreeGenerator+SeamDriver.swift"
  - "Tests/**/*TreeForcer*"
---

# Production and seam roots laid out from node records

A production root’s code is written from the node records of its world, one record per type, wherever they write exactly the code its tree writes, and from its tree otherwise. Mock roots are in `mock-node-records-layout.md`.

## The byte rule

Records lay a root out only where they write the tree’s bytes. A layout that would differ is a defect: the records refuse the world (`NodeRecordRefusal`) or are fixed, and the difference never ships. So turning a layout on moves no expected output and no fuzzer pin, and a pin that moves names a defect.

## What is on, by root

| Root | In a build | Decided by |
|---|---|---|
| A root of a module without seams | records | `nodeRecordsLayout` |
| A root of a module with seams that is none of its seams | records | `seamWorldRootLayout`, under `NodeRecordsObservation.laysOutSeamWorldRoots`, which is on |
| A seam’s own root | its tree | `ownSeamRootLayout`; see "A seam’s own root" |
| A root whose seam call passes a fill | its tree | `NodeRecordsObservation.recordsFilledCalls`, which is off |
| A mock root | the mock’s walk | `NodeRecordsObservation.laysOutMockRoots`, which is off |

`NodeRecordsObservation.laysOutSeamWorldRoots` off builds every tree of a module with seams. Only a test or a timing comparison turns it off.

## Where a tree keeps the path key’s body

A tree writes the type key’s layout, one function for alike places, and keeps the path key’s body, each function declared in the body that builds its place, where that layout gives up (`ScopeGenerator.rootCode`). Records do the same: where the layout of a root’s or a seam’s records returns `nil`, they are laid out again with every place keyed by its path (`keysEveryPlaceByItsPath`, in `laidOutRootCode(of:body:cycleVariants:)` and `laidOutSeamRootCode`), which writes that body. A root with cycle variants has no second layout yet, and stays `notLaidOut`. The first layout must give up exactly where the tree’s does, or the second writes a nested body where the tree shares a function: a rename only if available records whether its binding may be optional (`AliasPlaceRecord.readsOnlyIfAvailable`), which keeps a place that sees the optional form of its label in a class of its own, as the tree’s key does. `SafeDIToolNodeRecordsPathKeyBodyTests` holds a root per reason the first layout gives up.

## What keeps a root on its tree

Each root’s forcers are a list of `TreeForcer`, in this order: `seamWorld` where the switch is off; the kind node records refused (`nodeRecordKind`, `cycle` for a world that holds a cycle its per-type plan does not lay out, `notLaidOut` where the engine cannot lay the records out); a check of the root’s seam calls that reads the tree (`SeamCallCheck.passesFill`); a reader of every tree (`TreeReader`: the DOT graph, the received value supplies). A root with no forcer builds no tree.

A run that would build the tree anyway makes no facts and no records for the root: it would pay for both and then for the tree. `seamWorldRootLayout` returns before the world’s walk for a call that passes a fill, for a reader of every tree, and for a cycle.

`generate --tree-forcers-output` writes a line per root with its forcers and then how many roots built a tree. It sets `RootScopeInfo.keepsRootScopes` (`GenerationRequest.namesNodeRecordRefusals`), which makes the records of a forced root too, to name the kind they refuse. It is for measuring the move to per-type facts, not for builds.

## A seam’s own root

A seam’s signature is still computed from its tree, so a build keeps the tree the signature’s pass built and writes the seam’s code from it. A run that names what node records refuse lays the root out from its records instead: a run a test observes (`NodeRecordsObservation.observer`), or one that writes the tree forcers. Three things follow until signatures read facts and the guard in `seamWorldRootScopeGenerators` goes:

- This is the one place an observer chooses a path, against "Observers record and never choose a path" in `test-design.md`. `generate_writesASeamsOwnRootAlike_whenATestObservesTheRunAndWhenNoneDoes` runs a seam’s module both ways and requires the same text.
- A test that counts trees, layers or walks of a seam’s own root counts the observed path. A build still makes that root’s code from its tree.
- A count of roots on records taken from the tree forcers’ output includes own seam roots. Subtract them for what a build does.

## Tests

`NodeRecordsObservation.laysOutRoots` is a test’s mode, off in every build: it lays a forced root out too, so that the test compares it with its tree. A test that sets it does not show what a build writes for that root; its expected text does.

While the tree exists, an observed run builds each laid out root’s tree beside its records and compares code, imports and checks (`NodeRecordsChecks`). The work of the comparison tree is no run’s, so tests that count a run’s work count none of it. A test whose only assertion is that comparison has no oracle once the tree is deleted: give it the expected text.
