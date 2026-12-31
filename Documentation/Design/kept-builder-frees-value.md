# A builder that keeps only what is read

Not built yet. `generate` reports an error for this form today (`TypeBodies.valuesKeptUnread()`); this change would replace the error.

## The form

A library type that is forwarded a `Session` holds the builder of a second library type, which is forwarded a `Tag`. An app fills a place beneath both in a `@Sendable` function. The library around them hands the app both values in one struct, once the second builder is called, so that builder holds the `Session` until then, whether the app reads it or not. A `Session` that stores the builder is never freed.

The library is generated before the app, so it can’t know what the app reads, and the app can’t change what the library’s closure holds.

## The change

The level’s member takes the outer values first and returns a function of the inner ones:

| Where | Today | Changed |
|---|---|---|
| the member’s type | `@Sendable (FirstFillSecondValues) -> Level` | `@Sendable (Session) -> (Tag) -> Level` |
| the library’s side | `{ [session = $0] in up.member(Values(session: session, tag: $0)) }` | `up.member($0)` |
| the app’s side, reading only the tag | `{ values in build(tag: values.tag) }` | `{ _ in { build(tag: $0) } }` |

The app’s closure then holds what it reads and nothing else. Changed by hand in the generated code of one app, this compiles in Swift 5 and 6 and frees the session after 1,000 openings.

## What it touches

- The case’s values in two parts: `SeamSignature.ScopeEnum`, and `draftFillCases` in `SeamScopeEnumsByType.swift`.
- The levels stored in `.safedi` files, and their declarations (`ScopeGenerator.scopeEnumDeclaration`).
- Both sides that write the member (`RootCode.source(readingMember:of:namedFirst:asFunctionOf:takingStruct:handing:writtenIn:)`), the levels made without a scope, and the libraries that pass such a place further up.
- Public mocks publish the same levels.

## Open questions

- Three libraries in a row need one function for each step, or the second builder would again hold the first value. Only two were tried.
- In a loop each round makes its function from its own values, so nothing should be added per round. That has to be counted as `SafeDIToolLibraryLoopKeepsNothingPerRoundTests` does.
- Where the app fills an optional place with nothing, 2.4.6 builds the app and frees the session, and the error stops it. This change has to give that app back.
