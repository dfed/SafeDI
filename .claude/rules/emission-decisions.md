---
paths:
  - "Sources/SafeDICore/Generators/ScopeGenerator.swift"
  - "Sources/SafeDICore/Generators/GeneratedImportAccess.swift"
  - "Sources/SafeDICore/Generators/UnreadTypeComment.swift"
  - "Sources/SafeDICore/Generators/Emission/**/*"
  - "Sources/SafeDICore/Generators/{TypeBodies,MockTypeBodies}/**/*"
  - "Sources/SafeDICore/Models/{Scope,Initializer}.swift"
---

# Decisions made while code is emitted

The bodies of a module’s types (`TypeBodies`, `MockTypeBodies`) decide what a function takes, binds and calls before any text is written, and `RootCode` spells them. No decision is taken from text already written. This file lists the decisions that are still made while text is spelled, or from a spelled name, with what each reads. A new one goes in this table in the change that adds it, with why the bodies can’t hold it as a fact.

| Decision | Site | What it reads |
|---|---|---|
| The root’s extension, attributes, `convenience`, and "no dependencies emits nothing" | `ScopeGenerator.rootInitializer(of:)` | `dependencies.isEmpty`, `generatedInitializerAttributes`, `declarationType`: facts of the root |
| Whether a seam’s level is a carrier, so its members take values as arguments | `ReservedName.seamCarrier(ofEnum:)` and `namesLevelType`, read wherever a level is declared, bound or called | The prefix of the enum’s spelled name (`SafeDICarrierScope_`, `SafeDISendableCarrierScope_`), and a level type’s name ending in `Carrier` or holding `Carrier_`. It would be a fact of the enum (`ScopeEnum`), set where `SeamBuilderFamilies` picks the names |
| Whether a place held in an instantiator forms its level before it hands the builder | `RootCode.levelFunctionLines(_:of:)` | Whether the level is a carrier (the row above) and whether the member is handed a value (`memberParameterNames(at:in:)`) |
| What the closure of a lazy wrapper captures where a row takes a `@Sendable` wrapper and a call has a plain one | `RootCode.wrapped(_:of:as:)` | The form of what the call hands (`ReadForm`) and of the row: facts, no text |
| Which types a generated file’s declarations name | `GeneratedImportAccess.namedTypes(inGeneratedCode:)` | The whole emitted file, after it is written |
| The unread-type comment | `UnreadTypeComment.resolvingMarkers(in:)` | Markers in the emitted file, after it is written |

Errors thrown while text is written (`Initializer.createInitializerArgumentList`’s `unexpectedArgument`) are reported in emission order, the first one the spelling reaches.

## A caller’s argument per form

A call hands each value a fill reads of the caller’s scope as the caller declares it (an `ArgumentSource`): the label itself, its `instance` where the caller holds it lazily, a wrapper made of the caller’s value where the fill reads a `LazilyInstantiated` the caller does not declare (`LazilyInstantiated<X>({ x })`, or `x.map { value in … }` for an optional), or `nil`. Every fill of one call reads the one scope enclosing the call, so the caller’s declaration in one form is the same for every fill, and nothing is chosen among spellings: two fills that take one label in different forms are each handed their own form, a form is passed as the declaration where any fill that takes it finds it available, and as `nil` where none does. `SafeDIToolSeamCallerArgumentFormTests` holds those shapes.
