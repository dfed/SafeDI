---
paths:
  - "Sources/SafeDICore/Generators/TypeBodies/LoopValueWalk.swift"
  - "Sources/SafeDICore/Generators/TypeBodies/BodySteps.swift"
  - "Sources/SafeDICore/Generators/TypeBodies/StoredBodySteps.swift"
  - "Sources/SafeDICore/Generators/DependencyTreeGenerator+LoopValues.swift"
  - "Sources/SafeDICore/Generators/DependencyTreeGenerator+WrongValues.swift"
---

# Following an app's values

**The app's own code is followed before SafeDI believes an error about a lost value, and before it writes the code.** What a library's signature says is lost on some way round a loop is judged once for the library, so the finding can't tell whether this app ever goes that way with another value, and what no signature says is found by nobody. `LoopValueWalk` judges the whole app instead: from the app's roots it follows every value through the bodies that would be written (`BodySteps`), beside what each type on the way declares, and ends at the states it has met. It does two things (`DependencyTreeGenerator.followValues(ofRoots:refusedRoots:hasOtherErrors:in:of:foreignSeamRoots:)`):

- **It takes a false error away.** If every type gets the nearest value above it, a root whose only findings are those of `FillFinding.isOfValueThatLoopWalkCanProveRight` is generated. One such finding is of a library that binds a value above a call whose place it passes up (`boundByPassingUpSeam`): the called library’s levels may hand on a nearer one on every way, which the signature doesn’t say. Another is of a place whose fill opens the library type again (`fieldOfReenteringPlace`): each round’s builder may hand its own value on. The error stays at a value that isn't the nearest, at any loop that a type of a library enters at two types of the loop (which of the two properties comes first can decide which levels the functions of the loop are handed, and whether an app is accepted never follows the order), at a type that reads the level of a sibling that another order would bind later (`LevelUse.levelOfSibling`), and where the code hands `nil` for a value that a type beneath requires.
- **It stops an app that would be silently wrong.** In an app without another error, each property that would get another value than the nearest type above it makes, or `nil` in its place, is an error (`DependencyTreeGenerator+WrongValues.swift`), which names a move that helps where `MoveSearch` finds one within its limit. An app in which no value could go wrong (`isAnyValueMadeOnTwoWays`) isn't followed at all.

Where the walk can't follow the code, after `LoopValueWalk.stepLimitPerRoot` steps for a root or `depthLimit` reads inside one another, or at code it doesn't know, an error stays and an app is generated with a warning (`warnings(ofRootsNotFollowed:)`). Only a root is followed: a library type or a mock that no root leads to can leave a place empty, which is why `LoopsRefusedBefore` stays. It refuses what 2.4.6 refused for a library alone, where nothing else would say a word.

Two modules can each have an internal type for one place, which the app tells apart by the module's name (`typesToldApartByModule`). Such a type fills only the places beneath its own module's library types, so the walk remembers which of these modules' types it is beneath (`keyByTypeToldApart`), and an empty place there asks for the import that the module lacks (`MissingImport`).

A library's file holds the steps of its own bodies alone (`StoredBodySteps`), and none where its types lead to no place that another module fills, leave none empty, and call no library type with steps. A run whose lists lack the file of a deeper library runs again without the stored signatures (`MissingBodySteps`). `SafeDIToolLibraryLoopValuesFollowedTests` and `SafeDIToolLibraryWrongValuesTests` hold the shapes, `GraphFuzzerQueueOfEveryRoundDraw` draws them.
