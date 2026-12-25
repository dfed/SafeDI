---
paths:
  - "Sources/SafeDICore/Generators/TypeBodies/**/*"
  - "Sources/SafeDICore/Generators/TypeFacts/Seam*.swift"
  - "Sources/SafeDICore/Generators/SeamScopeEnumsByType.swift"
  - "Tests/**/*{NestedFill,FillFilledItself}*.swift"
---

# Seams: fills that are filled themselves

Continues `seam-builder-structs.md`.

**A fill that is filled itself has a level of its own.** Where a seam fills a place with a second seam whose own place it fills too, the second type has an enum in the calling seam (`SeamDeclarationGraph.FulfillingCall`), held by the enclosing call’s `.fill` case; a route to a place beneath the inner fill passes both cases (`ReachedPlace.stepOfFulfillersLevel`). Only a family where a fill of the type leads on to a place has it. Two places of one label and of different types that one type fills are two cases of its level, the second’s name with `_`, a third’s with `_3`, in the order the walk reaches them; a place’s own label comes first. Deliberate gap: a public mock leaves the inner fill’s places out (`fulfillersHaveLevels`). A call enters a fill above it again only where the fill has the same key and builds the same declaration (`TypeFactsTakenFill`). The declaration alone joins two libraries’ places that one type fills; the key alone joins two places of one type’s property, and a public mock’s inner call that fills a place with a type of its own. The site walk and the drafts’ route fold go by both. Where the first round of a loop hands no level, the seam’s root reads it of another member of its own enums (`Library.waysThroughFills(from:)`), as each level of one enum fills the same places.

**An actor filled inside a fill gets an empty level where Swift can’t prove its caller gives one away.** Swift 6.2 lets an actor’s initializer take a level read from a member only if everything the member is handed is `Sendable`, and SafeDI knows that only of a type whose declaration says so, handed positionally: a struct of values never says it (`TypeBodies.handNothingToActorsFilledInsideFills()`). A place built only if available is then `nil` though the app builds the type, as 2.4.6 has it. Deliberate gap: one module gives the value.

**What a filling library type’s level leads to is asked for beside the old initializer.** SafeDI 2.4.6 gave a place beneath such a level (`stepOfFulfillersLevel`) a silent `nil`. Its builder is marked `SeamSignature.Builder.leadsOnlyThroughFulfillersLevels`, which the `.safedi` stores, since a seam that calls this one asks for it newly too. Each tier then keeps the readable initializer of 2.4.6 for code people wrote (`SeamRoot.buildersBesideFulfillersLevels`): one, never one per combination, and with the setting off only where it took no argument. It hands `{ nil }` for the marked builders. Its labels are 2.4.6’s: named apart from the hole types 2.4.6 saw, places it left `nil` included (`holeTypesNamedBesideFulfillersLevels`), and from no place only the called type asks for newly. Generated code never calls it.

**A place beneath such a level that the widest initializer can’t take stays `nil`** (`ShapedBuilders.placesLeftNil`), where asking would be an error in a library 2.4.6 builds. The seam is shaped a second time without these places (`SeamFactsNode.root(of:…leavingOut:)`), its other places are asked for as before, and its initializers’ comment names each place with its cause. A place that something else leads to as well is asked for there, and reported.
