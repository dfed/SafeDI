---
paths:
  - "Sources/SafeDICore/Generators/TypeBodies/**/*"
  - "Sources/SafeDI/DelayedInstantiation/SharedLazyValue.swift"
  - "Tests/**/*SharedLazyValue*.swift"
---

# `__safeDI_SharedLazyValue`

- **One object creates a lazy value that a `@Sendable` function of a loop captures.** Where a type declares a plain `LazilyInstantiated<X>` and such a function reads it, the root, mock or library binds `let __safeDI_shared_x = __safeDI_SharedLazyValue<X>(…)`, functions take that object, and each reader’s wrapper asks it (`RootReads.itemsSharingCreation`). A copy of the plain wrapper for each side would create two instances, and one shared plain wrapper is a race.
  - `X` must be `Sendable`, which the compiler checks: SafeDI doesn’t know, so it neither guesses nor reports it. The class is `Sendable` only where `X` is, so Swift 6 refuses the capture. Swift 5 says nothing where a type of the app breaks a `Sendable` requirement (Swift 6.2), so a second, deprecated initializer without the requirement, which it picks for such an `X`, draws the warning; a plain wrapper draws one for every `X`. SafeDI’s own error, for a value beneath a `Sendable` builder and no loop entered outside it, stands as before: `mayCaptureDeclaredWrapper` asks what was captured before the object took its place.
  - Every function that creates `X` is `@Sendable`, in Swift 5 too, so that what it captures is checked in the same place in both modes. A mock reads `X`’s override into a constant before it binds the object (`MockTypeCodeForm.readsOverrideFromLocal`), since the closure can’t capture `safeDIOverrides`.
  - A wrapper that the app forwards stays plain: the app created it, so no item stands for its creation (`rowsOfOtherValues`). SafeDI refuses the root where a `@Sendable` function would capture it, in a loop too (`RootCaptures.isMadeByOneObject`): Swift 5 only warns, and two threads that read it first at once crash. Its advice is to forward the instance or, where SafeDI could guard the wrapper, to instantiate it (`NonSendableWrapperCapture.sharesInstantiatedWrapper`), never the `Sendable` twin, whose forwarding is deprecated too.
  - Each object has a lock of its own, held for its state and never while `X` is created. One lock for all would have unrelated values wait for one another. No read waits for a creation: a creation may wait for the main thread or a queue that reads the value meanwhile, which the class can’t know. So threads that read `X` for the first time at the same moment may each create one; the first one stored is the one every reader gets, and the others are released after the lock is. A dropped `X` that stored itself elsewhere while it was created lives on there.
