---
paths:
  - "Sources/SafeDICore/Generators/TypeBodies/**/*"
  - "Sources/SafeDICore/Generators/TypeFacts/Seam*.swift"
  - "Sources/SafeDICore/Generators/SeamScopeEnumsByType.swift"
  - "Tests/**/*{NestedFill,FillFilledItself}*.swift"
---

# Seams: fills that are filled themselves

Continues `seam-builder-structs.md`.

**A fill that is filled itself has a level of its own.** Where a seam fills a place with a second seam whose own place it fills too, the second type has an enum in the calling seam (`SeamDeclarationGraph.FulfillingCall`), held by the enclosing call’s `.fill` case; a route to a place beneath the inner fill passes both cases (`ReachedPlace.stepOfFulfillersLevel`). Only a family where a fill of the type leads on to a place has it. Deliberate gap: a public mock leaves the inner fill’s places out (`fulfillersHaveLevels`). A call enters a fill above it again only under the fill’s key (`TypeFactsFill.key`), never because one type fills both places: the site walk and the drafts’ route fold go by it, as the component split does. Where the first round of a loop hands no level, the seam’s root reads it of another member of its own enums (`Library.waysThroughFills(from:)`), as each level of one enum fills the same places.

**An actor filled inside a fill gets an empty level where Swift can’t prove its caller gives one away.** Swift 6.2 lets an actor’s initializer take a level read from a member only if everything the member is handed is `Sendable`, and SafeDI knows that only of a type whose declaration says so, handed positionally: a struct of values never says it (`TypeBodies.handNothingToActorsFilledInsideFills()`). A place built only if available is then `nil` though the app builds the type, as 2.4.6 has it. Deliberate gap: one module gives the value.
