---
paths:
  - "Sources/SafeDICore/Generators/TypeFacts/PlacesBeneathTypes*.swift"
  - "Tests/**/*PlacesBeneathTypes*.swift"
---

# Builders listed once per module

`PlacesBeneathTypes` lists the open places beneath each declaration and the builders a library or a public mock takes for them, once for a module's libraries and once for its mocks. Each declaration has two rows, built outside and inside a `@Sendable` function; a way that opens such a function, or that enters a loop some way round of which opens one, leads inside. A root reads its own row, never a walk of what is beneath it.

- **A loop closed only by a caller's fills isn't a loop here.** A fill is built where the caller hands it over, so its loop opens no function of the module's own.
- **A library call's fill is one function.** It is `@Sendable` as soon as anything beneath the call fills the same place inside a `@Sendable` function (`buildInsideWhatIsFilledAgainInside`). A public mock's call decides per way there, so its fills are left out.
- **A mock whose own type stands in a loop reads that loop's second row**: the places the loop builds plainly. `mock()` has taken those plain builders since 2.4.6, where the mock enters the loop at two declarations or more.
- **A `Sendable` builder takes no value where only the mocked type holds its place** and builds itself again there: `mock()` has spelled it `() -> T` since 2.4.6.
- `places(beneathRoot:)` walks the levels that lead to a root's places, so only a library, which writes those levels, calls it. Over a chain of mocks it would grow with the mocks times the depth.
