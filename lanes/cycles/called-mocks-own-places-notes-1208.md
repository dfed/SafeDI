# calledMocksOwnPlaces (takesSendableBuilderOfWhatNothingFulfills…): cycles' 45-minute reading, handed on (12-08 15:35Z)

Base: C3's 2e299c6013503e60ed0c5374cc0bc536b607ab5d. Refusal: NodeRecords+FilledCall.swift ~428, `else { throw .fillHoldsCall }` after `holdsSendableFunctionBetweenEnclosingCalls`.

Probe (stderr print at that throw; never commit) for the call `Book`:
- route: Screen (initializer) → Page (seamCall) → DefaultService (fill, in the @Sendable family) → Book (seamCall). enclosingCalls = [Page].
- keysNamedFromSendableFunctions = Book's store fill "Book SafeDICarrierScope_Store store", "dispatcher Book Store (plain)", Page's service fill, and "dispatcher Book Service (@Sendable)".
- enclosing.sendableKeys = Page service fill, dispatcher Book Service, dispatcher Page Service (plain spelling in the key, but in sendableKeys).
- The names that are not @Sendable are Book's own store fill and store dispatcher. They're in `enclosing.keysDeclaredInPlace`, but `holdsSendableFunctionBetweenEnclosingCalls` is true (DefaultService is a @Sendable fill between Page and Book), so the third branch fails.

Reading: the plain keys that fail are the call's own (Book's store fill and its dispatcher). Page's enclosing table lists them only because Page's fill tree holds Book. 2.4.6 (the test's expected App output) declares them inside `__safeDI_book`, inside the @Sendable fill function `__safeDI_serviceBuilder_Page_service`, so nothing captures them across the @Sendable function. The re-entry goes `__safeDI_serviceSendableBuilder_Book` → `__safeDI_serviceBuilder_Page(up:)` (@Sendable), which recurses into the same fill function.

Likely fix direction (untested): leave the call's own keys out of the plain keys this guard checks, i.e. the keys of the call's own `fills` and `dispatchers` (variables just above it). Then check that the layout writes them in the call's body as 2.4.6 does.
