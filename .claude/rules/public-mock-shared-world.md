---
paths:
  - "Sources/SafeDICore/Generators/MockParameters/PublicMockPlacesWorld.swift"
  - "Sources/SafeDICore/Generators/TypeFacts/{TypeFactsForms,TypeFactsTree}.swift"
  - "Tests/SafeDIToolMockTests/SafeDIToolPublicMockSharedWorldTests.swift"
---

# One world for a module's public mocks

The public mocks of a module that hold a place of their own share one world, `PublicMockPlacesWorld`: `generate` writes their code from it, and a module that reads their plans from source computes them from it. Each mock is walked once. What two mocks build alike is one form (`TypeFactsForms`), and each mock keeps the rows it writes (`TypeFactsTree`). So the world grows with the types plus the mocks, and in a loop with the ways into it, since a type's body differs with the type a mock enters the loop at. `SafeDIToolPublicMockSharedWorldTests` counts chains, shared types and loops, and the growth rows SP, CP and LP time them.

- **A mock reads only what it writes.** A step that shapes one mock reads its rows through the mock's tree, never the whole table: a scan of the table in each mock grows with mocks times types.
- **What depends on the root is a fact of the mock.** The builder carriers, the `@Sendable` marks of the calls that close a loop, the sets of types that are built again, and the order in which a type of a loop builds its children differ between two mocks that share the types, so none of them is read from the first root.
- **Several roots have no common ancestor.** A search for dominators in this world starts from one extra row above every root, or it never ends.
- **Properties are read from the newest numbering.** Roots settled at different times know different numbers of properties, and the table of the world is built from the one that knows the most. A table of the first root's lacks what a later mock reads.
- **Member binding names are worked out only for code that binds them.** They grow with the cube of a loop's size. A mock written from its types' bodies binds none; a seam and a mock written from its node records do (`namesMemberBindings`).
