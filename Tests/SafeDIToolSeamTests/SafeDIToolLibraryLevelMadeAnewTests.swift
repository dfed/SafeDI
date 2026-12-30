
import Foundation
import SafeDICore
import Testing
@testable import SafeDIToolTestSupport

/// A loop of `House`, a library type, comes back inside a `@Sendable` function to a type that it builds in plain code too. That
/// function can’t capture the plain level of the round before, so it makes one from a `Sendable` level. Such a level leads to
/// the app’s `Pane`, but it knows nothing of what the loop, or `House`, binds outside the function.
struct SafeDIToolLibraryLevelMadeAnewTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: Loop.withWindowInEveryRound + Loop.withWindowBeneathTheLoop, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenSendableLevelLeadsToThePlace(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `House` holds the `Room` that the loop opens lazily, so one type stands under two declarations. A `Sendable` level of
	/// the loop leads on to each of them, so `House` reads no plain `Room` of its own from its `Sendable` builder and asks no
	/// app for one, which has no lamp to hand it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLoopOpensRoomUnderAnotherDeclarationThanHouse(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.openingRoomLazily.app, reversed: reversed)
	}

	/// A `@Sendable` function builds `Pole`, which reads the levels of `Room` and `Attic` that stand outside the function. A second
	/// `Sendable` level, that of `Bolt`, does lead to both, but nothing on the way to `Pole` binds it, so `Pole` can’t read them there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenOnlySendableLevelOfAnotherPlaceLeadsToTheTypesRead(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.comingBackThroughTwoPlaces().app, reversed: reversed)
	}

	/// The loop comes back to `Attic0`, which `Room0` opens with a `Sendable` builder: with that builder again, or with a plain one
	/// from `Pole0`. `House` hands `Room0` a `Sendable` level, which leads to `Attic0`, so nothing needs a plain level of `Room0` there.
	/// The library asked for one all the same, and the app had to write `lamp: nil` for the lamp that `Pane` requires.
	@Test(arguments: Loop.comingBackToTypeInSendableFunction, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppThatCompiles_whenLoopComesBackToTypeThatSendableFunctionBuilds(app: LibraryOwnTreeApp, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// `Pole` opens `Attic` in a `@Sendable` function, and `House` opens the loop at `Room`. `Hall`, on the way from `Attic` back
	/// to `Room`, makes the lamp that `Pane` reads only if available: one that a level leaves out is `nil` without a word. That
	/// happened only where `Room` declares its window before the way on, so the reverse order proves nothing.
	@Test(arguments: Loop.readBetweenItsTypes)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenSendableFunctionReadsTypeThatHouseDoesNotOpen(loop: Loop) async throws {
		try await compareWithOneModule(loop.app, reversed: false)
	}

	/// The same loops where `Pane` requires the lamp, so that an app without it doesn’t compile, in either order.
	@Test(arguments: Loop.readBetweenItsTypesRequiringLamp, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsAppThatCompiles_whenPaneRequiresTheLampOfTheRound(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `House` opens the loop at `Attic`, and `Pole` opens `Room` of it in a `@Sendable` function. That `Room` opens the next
	/// round’s `Attic`, so `House` hands on `Attic`’s plain level from its own `Sendable` one as well. Each type with a window makes its lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenSendableFunctionReadsTypeBehindTheOneThatHouseOpens(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.openedBeforeTypeRead.app, reversed: reversed)
	}

	/// Two loops, each through a library of its own, where the first opens the second. `House` opens the first at `Room0`, and
	/// `Pole0` opens `Attic0` of it in a `@Sendable` function. Each `Room` makes the lamp of its own window.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLoopOpensAnotherLoop(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.chainedLoops(), reversed: reversed)
	}

	/// Three library types stand in one another’s trees: the pole that fills `Porch0`’s place opens `Porch1`, whose pole opens
	/// `Porch2`, whose pole opens `Porch1` again. Each porch makes a lamp, which the pole that fills its place reads.
	@Test(arguments: ["Instantiator", "SendableInstantiator"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenPlaceOfInnermostLibraryLeadsBackToTheMiddleOne(builder: String, reversed: Bool) async throws {
		try await compareWithOneModule(Loop.librariesInOneAnother(openedWith: builder), reversed: reversed)
	}

	/// `Pole` opens `Bolt` again, which fills `Gate`’s place in the loop. The lamp was missing only where `Room` declares its
	/// window before the way on.
	@Test(arguments: Loop.readingTypeThatFillsPlace)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenSendableFunctionReadsTypeThatFillsPlaceOfTheLoop(loop: Loop) async throws {
		try await compareWithOneModule(loop.app, reversed: false)
	}

	/// The objects behind 162 properties: 18 times round the loop, each time through both fills. The lamp was missing only from the
	/// second or third round on, which the comparison above meets once beneath each two calls.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTheRoundItsLamp_whenTheLoopHasGoneRoundEighteenTimes(reversed: Bool) async throws {
		try await compareWithOneModule(
			Loop.readingTypeThatFillsPlace[1].app,
			reversed: reversed,
			probe: """
			(0..<18).reduce((Root().house.room.instantiate().attic.instantiate().gate.instance.latch as! Bolt).hall.instantiate()) { hall, _ in
				((hall.next.instance.attic.instantiate().gate.instance.latch as! Bolt).hall.instantiate().porch.instantiate().post as! Pole).bolt.instantiate().hall.instantiate()
			}
			""",
		)
	}

	/// The loops that the tests above run in one order, with every type’s properties in reverse. No known fault touched them.
	@Test(arguments: Loop.readBetweenItsTypes + Loop.readingTypeThatFillsPlace)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenRoomDeclaresItsWindowAfterTheWayOn(loop: Loop) async throws {
		try await compareWithOneModule(loop.app, reversed: true)
	}

	/// `Bolt` reads the lamp of the round too, and builds `Attic` in plain code where `Pole` builds it in a `@Sendable` function.
	/// `Pane` was left without the lamp where `Room` declares its window before the way on and got it where the window comes
	/// after, so `Room` declares it on either side here.
	@Test(arguments: Loop.readBesideAnotherReader, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whicheverSideOfTheWayOnRoomDeclaresItsWindow(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Pole` opens `Bolt` in a `@Sendable` function, whose level is made anew. Every way from `Bolt` to `Attic` leads through
	/// `Hall`, which makes a lamp of its own, so no view is handed the lamp of an earlier round.
	@Test(arguments: Loop.makingLampOnEveryWayBack, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTypeOnEveryWayBackMakesIt(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Pole` opens `Attic` in a `@Sendable` function, and `Attic` has a window of its own, or builds a type outside the loop that
	/// has one. The level that `Pole` reads leads to that window, and not to the one of `Room`, which `Attic` builds again.
	@Test(arguments: Loop.withWindowsOnBothSides, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundBothWindows_whenTheTypeReadBuildsAgainOneWithItsOwn(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Bolt`, which `Gate`’s plain builder opens, leads on into the loop. `Pole` opens `Attic` in a `@Sendable` function, so the
	/// loop leads from there to `Gate`’s place too, whose plain way stays one.
	@Test(arguments: Loop.leadingOnBehindGate, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenThePlainWayLeadsThroughAnotherLibrary(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Attic` opens `Gate` in a `@Sendable` function, where `Bolt` opens `Room` again, and `Bolt`’s own level leads to both types
	/// of the loop. So `House` needs no `Sendable` level that holds `Room`’s plain one, which no lamp would reach.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTheLevelReadInTheSendableFunctionLeadsRoundTheWholeLoop(lamp: String, reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let text = """
		// module: Gates package: shop
		public protocol Latch: Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Gate", isLibraryType: true, ["@Instantiated let latch: any Latch", lamp]))
		// module: Houses package: shop
		import Gates
		public protocol Window: Sendable {}
		\(type.type("Room", ["@Instantiated let attic: LazilyInstantiated<Attic>", lamp, "@Instantiated let window: any Window"]))
		\(type.type("Attic", ["@Instantiated let gate: SendableInstantiator<Gate>", "@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]))
		\(type.type("Bolt", conformance: "Latch", fulfilling: "Latch", ["@Instantiated let room: LazilyInstantiated<Room>", lamp]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let front: Room"]))
		// module: App package: shop
		import Gates
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", [lamp]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""
		try await compareWithOneModule(LibraryOwnTreeApp(name: "level-leading-round-the-loop", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil), reversed: reversed)
	}

	/// `Pole` opens `Attic` in a `@Sendable` function, and the way to `Attic` leads through the place of `Gate`, where
	/// `Bolt` stands. `Attic` and `Hall` make the lamps of each later round.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTheWayToTheLevelReadLeadsThroughAnotherLibrary(lamp: String, reversed: Bool) async throws {
		try await compareWithOneModule(Loop.makingLampsBehindGate(pane: lamp).app, reversed: reversed)
	}

	@Test(arguments: Loop.losingLamp, [false, true])
	mutating func generate_throwsUnfulfillable_whenLevelMadeAnewLacksTheLampThatPaneReads(loop: Loop, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which \(loop.loss)
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? loop.lampLines.reversed : loop.lampLines.asWritten):2: note: `\(loop.makerOfLamp)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pole0` or `Pole1` makes the lamp on one loop, which the level that this loop makes anew lacks. The other loop’s `Room` makes
	/// its own, so that only one of the two loops above `Shelf` leaves its window without the lamp.
	@Test(arguments: [0, 1], [false, true])
	mutating func generate_throwsUnfulfillable_whenOneOfTwoLoopsAboveShelfLosesTheLamp(losingLoop: Int, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Pole\(losingLoop)` declares between where `House` instantiates `room\(losingLoop): Instantiator<Room\(losingLoop)>` and where `Pole\(losingLoop)` instantiates it again. Inline, the `Room\(losingLoop)` built again receives `Pole\(losingLoop)`’s `lamp`, but SafeDI can hand the builder for `Shelf`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\([[22, 23], [34, 35]][losingLoop][reversed ? 1 : 0]):2: note: `Pole\(losingLoop)` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.aboveOneShelf(makersOfLamp: ["Pole\(losingLoop)", "Room\(1 - losingLoop)"]).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenNeitherOfTwoLoopsAboveShelfLosesIt(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.aboveOneShelf(makersOfLamp: ["Room0", "Room1"]), reversed: reversed)
	}

	/// The loop of `Attic1` loses the lamp that `Pole1` makes, and `Attic1` opens the library type that `Pole0` fills, which is on
	/// the other loop.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenTypeOfLosingLoopOpensPorchOfAnotherLoop(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Pole1` declares between where `House` instantiates `attic1: Instantiator<Attic1>` and where `Pole1` instantiates it again. Inline, the `Attic1` built again receives `Pole1`’s `lamp`, but SafeDI can hand the builder for `Pole0`’s `window: any Window` (`window` of `windowSendableBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 29 : 28):2: note: `Pole1` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.openingOnePorchFromTwoLoops(makerOfLamp: "Pole1").modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTwoLoopsOpenOnePorchWhosePoleMakesIt(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.openingOnePorchFromTwoLoops(makerOfLamp: "Pole0"), reversed: reversed)
	}

	/// Every way from a `Sendable` level to the plain one of `Passage` takes the lamp of the round, which the function that makes
	/// the level doesn’t have. So `House` hands on the plain levels that the later rounds read.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenEverySendableLevelThatLeadsToPassageTakesTheLamp(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.withoutLevel.app, reversed: reversed)
	}

	/// `Room`, which `Gate`’s `@Sendable` function builds, holds an `Attic`. The way from `Room`’s `Sendable` level to `Attic`’s
	/// plain one leads through `Pole`, which hands its window on to its `Attic`, and `Room` has none. So whoever opens the loop
	/// hands `Attic`’s plain level on, whichever of its properties `Pole` builds first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTheWayToTheLaterRoundCanTakeWindowOfAnotherType(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.takingWindowOfPole().app, reversed: reversed)
	}

	/// No app loses a window that it doesn’t fill.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesEveryWindowNil_whenNoLevelLeadsToTheLaterRoundAndAppFillsNoWindow(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.takingWindowOfPole(isWindowFilled: false).app, reversed: reversed)
	}

	/// `Bolt` builds a `Room` inside the `@Sendable` function of `Gate`. The only way to that `Room`’s plain level leads through
	/// `Pole`, which fills the place of `Porch`. As written, every round would have its window, and with every type’s
	/// properties in reverse the later ones wouldn’t, so SafeDI refuses both.
	@Test(arguments: [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenTheWayToTheLaterRoundLeadsThroughAnotherLibrary(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"\(fixtures["App"]!["App.swift"]):3:1: error: SafeDI cannot call the builders for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`), `Attic`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`), `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`), and `Room`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) everywhere: a cycle builds `Room` again inside a `@Sendable` function, which cannot read them, so its value, `Pane`, would be `nil` there. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.throughAnotherLibrary.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Door`, a library type of another module, leaves the window open, and `Passage` holds a `Door`. The level that `Porch`’s
	/// `@Sendable` function makes for the next `Passage` leads to no such window, so `House` hands one on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenAnotherLibraryTypeOnTheLoopLeavesThePlaceOpen(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = LibraryOwnTreeApp(
			name: "place-of-another-library-type",
			text: """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Door", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
			\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			\(type.type("Passage", ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let door: Door", "@Instantiated let lamp: Lamp"]))
			\(type.type("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]))
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Received let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let hall: Instantiator<Hall>"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// `Ladder` opens an `Attic` in a `@Sendable` function, and `House` hands that function the plain level of `Room` that it reads.
	/// So the `Room` that the `Ladder` of a `Cellar` beneath it opens gets its window. SafeDI 2.4.6 left it out of each later round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenCellarBeneathSendableFunctionOpensTheLadderAgain(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.throughAtticAndCellar(hasHall: false), reversed: reversed)
	}

	/// `Pole`, which stands on no way to a window that `House`’s levels hold, builds a `Room` inside the `@Sendable` function of `Ladder`.
	/// `Pole` has no plain level of its own and hands on the one it is handed, whichever of its properties it declares first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTypeWithoutLevelBeneathSendableFunctionOpensTheRoomAgain(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.throughAtticAndPole, reversed: reversed)
	}

	/// A `Hall` beside the `Attic` gives `Ladder` a plain level of its own, which leads to the `Hall` and to no `Room`. The `Sendable`
	/// level of `Cellar` leads to that one, so the `Room` which the `Ladder` of a `Cellar` opens could be handed no level with a window.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenLevelOfTypeOnTheWayLeadsToNoRoom(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 7 : 6):2: error: SafeDI cannot hand every `Room` in `House`’s dependency tree what the caller of `House` builds for `window: (any Window)?`: the tree builds `Room` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.throughAtticAndCellar(hasHall: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The smallest loop that a `@Sendable` function opens again, with all of its code. `House` hands `Pole`’s builder no level of the
	/// round before: `Porch`’s `@Sendable` function makes a plain level anew from the `Sendable` one, and `Pole`’s lamp goes into it.
	@Test
	mutating func generatedCode_makesPlainLevelOfEachRoundAnew_whenRoomOpensPorchInSendableFunction() async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = LibraryOwnTreeApp(
			name: "smallest-loop",
			text: """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Room", ["@Instantiated let window: any Window", "@Instantiated let porchBuilder: SendableInstantiator<Porch>"]))
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let lamp: Lamp", "@Instantiated let roomBuilder: Instantiator<Room>"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let room: Room"]))
			// module: App package: shop
			import Houses
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)

		#expect(output.modules["Houses"]?.generatedFiles["Houses.swift"] == generatedFileHeader + """
		#if canImport(Porches)
		import Porches
		#endif

		extension House {
		    nonisolated public enum SafeDIScope_Window {
		        nonisolated public struct room_Values {}

		        nonisolated public enum Room_Scope {
		            nonisolated public struct window_Values {
		                public let porchBuilder: SendableInstantiator<Porch>
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let window: (window_Values) -> __safeDI_Built

		                public init(window: @escaping (window_Values) -> __safeDI_Built) {
		                    self.window = window
		                }
		            }
		        }

		        nonisolated public enum Pole_Scope {
		            nonisolated public struct roomBuilder_Values {
		                public let lamp: Lamp
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let roomBuilder: (roomBuilder_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(roomBuilder: @escaping (roomBuilder_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.roomBuilder = roomBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let room: (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(room: @escaping (room_Values) -> SafeDIScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.room = room
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_Window {
		        nonisolated public struct room_Sendable_Values: Sendable {}

		        nonisolated public enum Room_Scope {
		            nonisolated public struct porchBuilder_postBuilder_Values: Sendable { public init() {} }

		            nonisolated public struct porchBuilder_postBuilder_Sendable_Values: Sendable { public init() {} }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let porchBuilder_postBuilder: @Sendable (porchBuilder_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_Window.Pole_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let porchBuilder_postBuilder_Sendable: @Sendable (porchBuilder_postBuilder_Sendable_Values) -> SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(porchBuilder_postBuilder: @escaping @Sendable (porchBuilder_postBuilder_Values) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_Window.Pole_Scope.__safeDI_Builder<__safeDI_Built>>, porchBuilder_postBuilder_Sendable: @escaping @Sendable (porchBuilder_postBuilder_Sendable_Values) -> SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.porchBuilder_postBuilder = porchBuilder_postBuilder
		                    self.porchBuilder_postBuilder_Sendable = porchBuilder_postBuilder_Sendable
		                }
		            }
		        }

		        nonisolated public enum Pole_Scope {
		            nonisolated public struct roomBuilder_Sendable_Values: Sendable {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		                public let roomBuilder_Sendable: @Sendable (roomBuilder_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		                public init(roomBuilder_Sendable: @escaping @Sendable (roomBuilder_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                    self.roomBuilder_Sendable = roomBuilder_Sendable
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let room_Sendable: @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(room_Sendable: @escaping @Sendable (room_Sendable_Values) -> SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.room_Sendable = room_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_windowBuilder: SafeDIScope_Window.__safeDI_Builder<any Window>, __safeDI_windowSendableBuilder: SafeDISendableScope_Window.__safeDI_Builder<any Window>) {
		        @inline(never) @Sendable nonisolated func __safeDI_porchBuilder(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_Window.Pole_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<any Window>) -> Porch {
		            _ = Porch.__safeDI_Porch_C299A61A150EFF3B.self // If this line does not compile, compile the code SafeDI generates for module Porches into Porches: under Bazel, add Porches’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Porch(__safeDI_postBuilder: __safeDI_postBuilder(up: up, up_above: up_above))
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_postBuilder(up: __safeDI_Porches_Porch.__safeDI_PostCarrier<SafeDIScope_Window.Pole_Scope.__safeDI_Builder<any Window>>, up_above: SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<any Window>) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<any Post> {
		            .init(post: { __safeDI_post(up: up.post(), up_above: up_above) })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_post(up: SafeDIScope_Window.Pole_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<any Window>) -> Pole {
		            let lamp = Lamp()
		            let up_roomBuilder = up.roomBuilder(SafeDIScope_Window.Pole_Scope.roomBuilder_Values(lamp: lamp))
		            let roomBuilder = Instantiator<Room> {
		                __safeDI_roomBuilder(up: up_roomBuilder, up_above: up_above.roomBuilder_Sendable(SafeDISendableScope_Window.Pole_Scope.roomBuilder_Sendable_Values()))
		            }
		            return Pole(lamp: lamp, roomBuilder: roomBuilder)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_roomBuilder(up: SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_above_porchBuilder_postBuilder = up_above.porchBuilder_postBuilder
		            let up_above_porchBuilder_postBuilder_Sendable = up_above.porchBuilder_postBuilder_Sendable
		            let porchBuilder = SendableInstantiator<Porch> {
		                __safeDI_porchBuilder(up: up_above_porchBuilder_postBuilder(SafeDISendableScope_Window.Room_Scope.porchBuilder_postBuilder_Values()), up_above: up_above_porchBuilder_postBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.porchBuilder_postBuilder_Sendable_Values()))
		            }
		            let window: any Window = up.window(SafeDIScope_Window.Room_Scope.window_Values(porchBuilder: porchBuilder))
		            return Room(window: window, porchBuilder: porchBuilder)
		        }
		        @inline(never) func __safeDI_room(up: SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window>, up_above: SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<any Window>) -> Room {
		            let up_above_porchBuilder_postBuilder = up_above.porchBuilder_postBuilder
		            let up_above_porchBuilder_postBuilder_Sendable = up_above.porchBuilder_postBuilder_Sendable
		            let porchBuilder = SendableInstantiator<Porch> {
		                __safeDI_porchBuilder(up: up_above_porchBuilder_postBuilder(SafeDISendableScope_Window.Room_Scope.porchBuilder_postBuilder_Values()), up_above: up_above_porchBuilder_postBuilder_Sendable(SafeDISendableScope_Window.Room_Scope.porchBuilder_postBuilder_Sendable_Values()))
		            }
		            let window: any Window = up.window(SafeDIScope_Window.Room_Scope.window_Values(porchBuilder: porchBuilder))
		            return Room(window: window, porchBuilder: porchBuilder)
		        }
		        let room: Room = __safeDI_room(up: __safeDI_windowBuilder.room(SafeDIScope_Window.room_Values()), up_above: __safeDI_windowSendableBuilder.room_Sendable(SafeDISendableScope_Window.room_Sendable_Values()))
		        self.init(room: room)
		    }
		}

		public typealias __safeDI_Houses_House = House

		extension House {
		    public enum __safeDI_House_C6F4B791BFE0306D {}
		}
		""")
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Houses)
		import Houses
		import class Houses.Lamp
		#endif
		#if canImport(Porches)
		import Porches
		#endif

		nonisolated func __safeDI_level_Porch_EA9DADFF2EA6EA49<__safeDI_Built>(__safeDI_placeBuilder: @escaping () -> __safeDI_Built) -> __safeDI_Porches_Porch.__safeDI_PostCarrier<__safeDI_Built> {
		    .init(post: { __safeDI_placeBuilder() })
		}

		extension Root {
		    public convenience init() {
		        func __safeDI_windowBuilder() -> __safeDI_Houses_House.SafeDIScope_Window.__safeDI_Builder<any Window> {
		            .init(room: { _ in __safeDI_room() })
		        }
		        func __safeDI_room() -> __safeDI_Houses_House.SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window> {
		            .init(window: { values in Pane(lamp: nil) })
		        }
		        @Sendable nonisolated func __safeDI_windowSendableBuilder() -> __safeDI_Houses_House.SafeDISendableScope_Window.__safeDI_Builder<any Window> {
		            .init(room_Sendable: { _ in __safeDI_room_Sendable() })
		        }
		        @Sendable nonisolated func __safeDI_room_Sendable() -> __safeDI_Houses_House.SafeDISendableScope_Window.Room_Scope.__safeDI_Builder<any Window> {
		            .init(porchBuilder_postBuilder: { _ in __safeDI_level_Porch_EA9DADFF2EA6EA49(__safeDI_placeBuilder: { __safeDI_porchBuilder_postBuilder() }) }, porchBuilder_postBuilder_Sendable: { _ in __safeDI_porchBuilder_postBuilder_Sendable() })
		        }
		        @Sendable nonisolated func __safeDI_porchBuilder_postBuilder_Sendable() -> __safeDI_Houses_House.SafeDISendableScope_Window.Pole_Scope.__safeDI_Builder<any Window> {
		            .init(roomBuilder_Sendable: { _ in __safeDI_room_Sendable() })
		        }
		        @Sendable nonisolated func __safeDI_porchBuilder_postBuilder() -> __safeDI_Houses_House.SafeDIScope_Window.Pole_Scope.__safeDI_Builder<any Window> {
		            .init(roomBuilder: { values in __safeDI_roomBuilder(lamp: values.lamp) })
		        }
		        @Sendable nonisolated func __safeDI_roomBuilder(lamp: Lamp?) -> __safeDI_Houses_House.SafeDIScope_Window.Room_Scope.__safeDI_Builder<any Window> {
		            .init(window: { values in Pane(lamp: lamp) })
		        }
		        func __safeDI_house() -> House {
		            _ = House.__safeDI_House_C6F4B791BFE0306D.self // If this line does not compile, compile the code SafeDI generates for module Houses into Houses: under Bazel, add Houses’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return House(__safeDI_windowBuilder: __safeDI_windowBuilder(), __safeDI_windowSendableBuilder: __safeDI_windowSendableBuilder())
		        }
		        let house: House = __safeDI_house()
		        self.init(house: house)
		    }
		}
		""")
	}

	// MARK: Growth

	/// The types that lose a label where a level is made anew are found once for each label, over the steps of the loop, not once
	/// for each place and label.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsLostInProportionToTypesTimesLabels_whenManyLabelsAreBoundOnLongLoop() async throws {
		var steps = [[Int]]()
		for lampCount in [4, 8, 16] {
			var stepsOfLamps = [Int]()
			for cellarCount in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Loop.withManyLamps(lampCount: lampCount, cellarCount: cellarCount).app.modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLamps.append(work.recorded.reduce(0) { $1.step == .findingValuesOfLaterRounds ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLamps)
		}
		#expect(steps == [[650, 1_050, 1_850], [914, 1_442, 2_498], [1_442, 2_226, 3_794]])
	}

	/// `Room` makes every lamp before its window, which nothing in the library fills. Each lamp asks whether a level made anew
	/// loses it, and what `Room` declares is read once for all of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsLostInProportionToLabels_whenTypeMakesManyValuesBesideItsPlace() async throws {
		var steps = [Int]()
		for lampCount in [8, 16, 32] {
			try await steps.append(stepsOfLaterRounds(in: .withLampsBesidePlace(lampCount: lampCount)))
		}
		#expect(steps == [1_360, 2_248, 4_024])
	}

	/// Each `Cellar` above the loop opens it, and the next one. A way through some of them says nothing of the loop, whose rounds
	/// are walked once for all of these ways. Only the ways themselves are read one by one, and with twice the cellars they are
	/// twice as many and twice as long.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTheWaysLengths_whenEachTypeOfChainOpensTheLoop() async throws {
		var steps = [Int]()
		for cellarCount in [8, 16, 32] {
			try await steps.append(work(by: .findingValuesMadeAnew, in: Loop.openedByEachCellar(cellarCount: cellarCount).app.modules(reversed: false)))
		}
		#expect(steps == [1_624, 3_752, 10_312])
	}

	/// The levels that lead to `Attic`’s plain one are found once for the loop. Where the `Room`s double, that adds little to what the
	/// ways round the loop take.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsMadeAnewOnceForTheLoop_whenManyTypesLeadToTheLaterRound() async throws {
		var steps = [Int]()
		for roomCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			let modules = Loop.takingWindowOfPole(roomCount: roomCount, isWindowFilled: false).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [2_544, 3_860, 6_876])
	}

	/// Each `Shelf` beneath the loop gets its level from the one above it, which is followed once from the loop down. Beside that, the
	/// other places’ checks read the route to each `Shelf`, whose length grows by one where the shelves double.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsLostInProportionToTypes_whenManyTypesHangBeneathTheLoop() async throws {
		var steps = [Int]()
		for shelfCount in [7, 15, 31] {
			try await steps.append(stepsOfLaterRounds(in: .withShelvesBeneathTheLoop(shelfCount: shelfCount)))
		}
		#expect(steps == [1_161, 2_441, 5_337])
	}

	/// One `Shelf` builds all the others, and what it binds is read once for all of them. The counts still grow with the square of
	/// the shelves, since each window is handed every shelf built before its own (“Siblings in a library that all lead to one open
	/// place” in `Documentation/Design/growth-debt.md`). They are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatShelfBindsOnceForAllOthers_whenOneTypeBeneathTheLoopBuildsManyOthers() async throws {
		var steps = [Int]()
		for shelfCount in [8, 16, 32] {
			try await steps.append(stepsOfLaterRounds(in: .withShelvesBeneathTheLoop(shelfCount: shelfCount, firstBuildsAll: true)))
		}
		#expect(steps == [1_435, 3_491, 10_291])
	}

	/// `Pole` opens each `Room` of the loop again, and each asks for each kind of window whether its rounds find their levels made
	/// anew. That question’s share grows with the rooms times the kinds of window, and stays far below the rest, which compares
	/// each way to a window with each loop on it, one more for each room. These are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesEachWayToWindowWithEachLoopOnIt_whenEveryTypeOfTheLoopIsOpenedAgainAboveManyKindsOfPlace() async throws {
		var steps = [[Int]]()
		for windowCount in [2, 4, 8] {
			var stepsOfWindows = [Int]()
			for roomCount in [4, 8, 16] {
				try await stepsOfWindows.append(work(by: .findingValuesMadeAnew, in: Loop.openedAgainAtEveryRoom(roomCount: roomCount, windowCount: windowCount).modules(reversed: false)))
			}
			steps.append(stepsOfWindows)
		}
		#expect(steps == [[3_490, 9_350, 29_038], [6_416, 17_268, 53_468], [12_820, 34_424, 105_184]])
	}

	/// Each `Gate` builds the library type `Shed`, which opens the first of the shelves. Each `Shelf` binds lamps and holds a place,
	/// and what its level hands on is read once for the module that opens the gates, so that part grows by the same with each further
	/// shelf and lamp. The rest compares each way to a place with each loop on it: a place for each shelf, whose way leads past
	/// all shelves above and which closes a loop of its own, so it grows faster than the square of the shelves, and with the
	/// square of the gates. These are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatLevelHandsOnOnceForTheModule_whenLevelsOfCalledLibrariesHandManyLabelsOn() async throws {
		var steps = [Int]()
		for (gateCount, shelfCount, lampCount) in [(2, 4, 2), (4, 4, 2), (8, 4, 2), (2, 8, 2), (2, 16, 2), (2, 16, 4), (2, 16, 8)] {
			try await steps.append(work(by: .findingValuesMadeAnew, in: Loop.throughGatesOverShelves(gateCount: gateCount, shelfCount: shelfCount, lampCount: lampCount).modules(reversed: false)))
		}
		#expect(steps == [4_951, 16_715, 61_671, 16_863, 62_575, 65_255, 70_615])
	}

	/// The same shelves. Each `Pole` leads back to `Room`, and from there past every shelf to each of their places again, so the
	/// ways grow with the cube of the shelves. A way tells what it loses only where it can lose a label that no other way has
	/// told: reading what all shelves bind for each way would make the work grow with the fourth power, eleven times per doubling.
	/// These are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatShelvesBindOnlyForWaysThatLoseMore_whenFillsLeadBackAboveManyShelves() async throws {
		var steps = [Int]()
		for shelfCount in [4, 8, 16] {
			try await steps.append(work(by: .findingValuesOfLaterRounds, in: Loop.throughGatesOverShelves(gateCount: 2, shelfCount: shelfCount, lampCount: 2).modules(reversed: false)))
		}
		#expect(steps == [16_123, 77_311, 423_239])
	}

	/// The same shelves. What the ways to one place bring is compared for each label and way, and the ways grow with the shelves as
	/// above. These are exact counts.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesWhatWaysBringOncePerLabelAndWay_whenFillsLeadBackAboveManyShelves() async throws {
		var steps = [Int]()
		for shelfCount in [4, 8, 16] {
			try await steps.append(work(by: .comparingFormsOfSeamWays, in: Loop.throughGatesOverShelves(gateCount: 2, shelfCount: shelfCount, lampCount: 2).modules(reversed: false)))
		}
		#expect(steps == [32_456, 189_984, 1_261_136])
	}

	/// The levels of all `Hall`s are passed along by every `Cellar`, and one walk of the loop’s steps answers for all of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsLostInProportionToLevelsTimesSteps_whenLoopPassesSeveralLevelsAlong() async throws {
		var steps = [[Int]]()
		for hallCount in [1, 2, 4] {
			var stepsOfHalls = [Int]()
			for cellarCount in [4, 8, 16] {
				try await stepsOfHalls.append(stepsOfLaterRounds(in: .passingLevelAlong(cellarCount: cellarCount, hallCount: hallCount)))
			}
			steps.append(stepsOfHalls)
		}
		#expect(steps == [[692, 1_132, 2_012], [1_139, 1_939, 3_539], [3_125, 5_237, 9_461]])
	}

	/// The way from the type that `House` opens to the one that a `@Sendable` function reads is followed once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsTheWayToTheTypeReadInProportionToItsTypes_whenLoopIsLong() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			try await steps.append(stepsOfReadingPlaces(in: .leadingToTypeRead(cellarCount: cellarCount)))
		}
		#expect(steps == [160, 208, 304])
	}

	/// Whether a `@Sendable` function reads a level bound outside it is found in one walk of the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsBoundOutsideInProportionToTheTypes_whenLoopIsLong() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			try await steps.append(stepsOfReadingPlaces(in: .comingBackThroughTwoPlaces(cellarCount: cellarCount)))
		}
		#expect(steps == [348, 476, 732])
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfReadingPlaces(in loop: Loop) async throws -> Int {
		try await work(by: .readingPlacesOfEveryHoleType, in: loop.app.modules(reversed: false))
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step, in modules: [ModuleFixture]) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfLaterRounds(in loop: Loop) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == .findingValuesOfLaterRounds ? $0 + $1.elementCount : $0 }
	}

	/// Each loop’s types are followed for that loop alone, however many loops the library has.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsTheWaysToTheTypesReadInProportionToTheLoops_whenLibraryHasSeparateLoops() async throws {
		var steps = [Int]()
		for loopCount in [2, 4, 8] {
			try await steps.append(work(by: .readingPlacesOfEveryHoleType, in: Loop.separateLoops(count: loopCount).modules(reversed: false)))
		}
		#expect(steps == [208, 404, 796])
	}

	/// What the functions of every loop take is worked out once for the library, not once for each call of another library
	/// type’s that a loop goes through.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_sizesTheLoopsInProportionToTheirNumber_whenEachGoesThroughLibraryTypeOfItsOwn() async throws {
		var steps = [Int]()
		for loopCount in [2, 4, 8] {
			try await steps.append(work(by: .sizingClosableCycles, in: Loop.separateLoops(count: loopCount).modules(reversed: false)))
		}
		#expect(steps == [32, 64, 128])
	}

	// MARK: Loop

	/// `Pole` fills the place of `Porch`, `Bolt` the one of `Gate`, both library types of another module. The app’s `Pane` fills
	/// the window.
	struct Loop: CustomTestStringConvertible, Sendable {
		let testDescription: String
		var gate = "@Instantiated let latch: any Latch"
		/// What `Porch` declares before its place. Where it reads the lamp, its module declares `Lamp`.
		var porch = [String]()
		/// The declarations of each type of `House`’s module, in the order in which the module declares the types.
		let types: [(name: String, declarations: [String])]
		var pane = [String]()
		var isWindowFilled = true
		/// What the error says of the lamp that a round lacks, who makes that lamp, and where, in each order of the properties.
		var loss = ""
		var makerOfLamp = ""
		/// What the app’s `Root` declares beside `House`.
		var root = [String]()
		var lampLines = (asWritten: 0, reversed: 0)

		static let withWindowInEveryRound = [
			Loop(
				testDescription: "House opens the loop at three of its types",
				gate: "@Instantiated let latch: LazilyInstantiated<any Latch>",
				types: [
					("Pole", [Self.window, "@Instantiated let attic: Attic"]),
					("Bolt", ["@Instantiated let room: Room"]),
					("Room", ["@Instantiated let porch: SendableLazilyInstantiated<Porch>", "@Instantiated let gate: SendableInstantiator<Gate>", "@Instantiated let attic: Attic"]),
					("Attic", [Self.window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("House", ["@Instantiated let bolt: LazilyInstantiated<Bolt>", "@Instantiated let room: Room", "@Instantiated let porch: Instantiator<Porch>"]),
				],
			),
			Loop(
				testDescription: "a later round makes Gate’s level around Attic’s",
				types: [
					("Pole", ["@Instantiated let attic: Attic", "@Instantiated let room: SendableInstantiator<Room>", "@Instantiated let gate: Instantiator<Gate>"]),
					("Bolt", ["@Instantiated let attic: Attic"]),
					("Room", ["@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let porch: SendableInstantiator<Porch>", Self.window]),
					("House", [Self.window, "@Instantiated let attic: Attic", "@Instantiated let gate: LazilyInstantiated<Gate>"]),
				],
			),
			Loop(
				testDescription: "House’s plain member for Room can’t be captured",
				types: [
					("Pole", ["@Instantiated let room: Room", "@Instantiated let attic: Attic"]),
					("Bolt", ["@Instantiated let room: Room"]),
					("Room", ["@Instantiated let gate: SendableInstantiator<Gate>", "@Instantiated let porch: Instantiator<Porch>", Self.window]),
					("Attic", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("House", ["@Instantiated let room: Room"]),
				],
			),
			Loop(
				testDescription: "a @Sendable function reads one of the types that House opens",
				types: [
					("Lamp", []),
					("Passage", ["@Instantiated let gate: Instantiator<Gate>", Self.window, "@Instantiated let porch: Instantiator<Porch>"]),
					("Room", ["@Instantiated let attic: Instantiator<Attic>", "@Instantiated let passage: Instantiator<Passage>"]),
					("Attic", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let lamp: Lamp"]),
					("Pole", ["@Instantiated let gate: SendableInstantiator<Gate>"]),
					("Bolt", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("House", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>", "@Instantiated let passage: Instantiator<Passage>"]),
				],
				pane: ["@Received let lamp: Lamp"],
			),
			Loop(
				testDescription: "Passage opens itself again with the level that it was handed",
				types: [
					("Lamp", []),
					("Passage", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>", Self.window]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let porch: Instantiator<Porch>"]),
					("Pole", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let gate: Instantiator<Gate>"]),
					("Bolt", ["@Instantiated let lamp: Lamp", "@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"]),
					("House", ["@Instantiated let hall: SendableInstantiator<Hall>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "House opens the loop at Hall, and Pole’s @Sendable function reads Attic",
				types: [
					("Hall", ["@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let attic: LazilyInstantiated<Attic>"]),
					("Attic", [Self.window, "@Instantiated let hall: LazilyInstantiated<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: LazilyInstantiated<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let hall: Instantiator<Hall>"]),
				],
			),
		]

		static let readBetweenItsTypes = [
			Loop(
				testDescription: "Pane reads the lamp only if available",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Room receives the lamp only if available",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Attic and Hall both make a lamp",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "the way to Attic leads through Gate’s place",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let attic: Attic"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		static let readBesideAnotherReader = [
			Loop(
				testDescription: "Room declares its window before the way on",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let attic: Instantiator<Attic>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Room declares its window after the way on",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let window: any Window"]),
					("Attic", ["@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let attic: Instantiator<Attic>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		static let readBetweenItsTypesRequiringLamp = [
			Loop(
				testDescription: "the way to Attic leads through no library",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received let lamp: Lamp"],
			),
			Loop(
				testDescription: "the way to Attic leads through Gate’s place",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let attic: Attic"]),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received let lamp: Lamp"],
			),
			Loop(
				testDescription: "Bolt opens Attic through a builder, and Attic makes a lamp too",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let attic: Instantiator<Attic>"]),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received let lamp: Lamp"],
			),
			Loop(
				testDescription: "House, Attic and Hall each make a lamp",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received let lamp: Lamp"],
			),
		]

		static let readingTypeThatFillsPlace = [
			Loop(
				testDescription: "Gate’s place leads from Room to Attic",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let bolt: SendableInstantiator<Bolt>"]),
					("Bolt", ["@Instantiated let attic: Attic"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Gate’s place leads from Attic to Hall, and House makes a lamp too",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let gate: LazilyInstantiated<Gate>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let bolt: SendableInstantiator<Bolt>"]),
					("Bolt", ["@Instantiated let hall: Instantiator<Hall>"]),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		static let openedBeforeTypeRead = Loop(
			testDescription: "House opens Attic, and the @Sendable function reads Room",
			types: [
				("Lamp", []),
				("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let next: Instantiator<Attic>"]),
				("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
				("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let next: Instantiator<Room>", "@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let nook: Instantiator<Nook>"]),
				("Nook", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let nook: Instantiator<Nook>"]),
				("Pole", ["@Instantiated let back: SendableInstantiator<Room>"]),
				("Bolt", []),
				("House", ["@Instantiated let attic: Instantiator<Attic>"]),
			],
			pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
		)

		static let withWindowsOnBothSides = [
			Loop(
				testDescription: "Attic has a window too",
				types: [
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let window: any Window"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
			),
			Loop(
				testDescription: "Hall stands between Attic and Room, with a window each",
				types: [
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: LazilyInstantiated<Attic>"]),
					("Attic", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let window: any Window"]),
					("Hall", ["@Instantiated let window: any Window", "@Instantiated let room: Room"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
			),
			Loop(
				testDescription: "a second loop leads on from Attic",
				types: [
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let cellar: Instantiator<Cellar>"]),
					("Cellar", ["@Instantiated let window: any Window", "@Instantiated let shelf: Instantiator<Shelf>"]),
					("Shelf", ["@Instantiated let cellar: Instantiator<Cellar>", "@Instantiated let gate: LazilyInstantiated<Gate>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let shelf: SendableInstantiator<Shelf>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
			),
		]

		static let leadingOnBehindGate = [
			Loop(
				testDescription: "what fills the place of Gate has the window and opens Attic",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Hall keeps a lazy Gate, whose place leads on to Room, and a Sendable builder of Porch",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let next: Instantiator<Attic>", "@Instantiated let window: any Window"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>"]),
					("Hall", ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let gate: LazilyInstantiated<Gate>", "@Instantiated let lamp: Lamp"]),
					("Pole", ["@Instantiated let back: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let on: Room"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Hall keeps a lazy Gate, whose place leads on to Room, and holds Porch",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let next: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let gate: LazilyInstantiated<Gate>", "@Instantiated let porch: Porch"]),
					("Pole", ["@Instantiated let back: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let on: Room"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		static let throughAnotherLibrary = Loop(
			testDescription: "the way to Room’s plain level leads through Porch’s place",
			types: [
				("Pole", ["@Instantiated let room: Room", "@Instantiated let porch: Instantiator<Porch>", "@Instantiated let attic: Attic"]),
				("Bolt", ["@Instantiated let porch: Instantiator<Porch>", "@Instantiated let room: Room", Self.window, "@Instantiated let attic: Attic"]),
				("Room", ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let gate: SendableInstantiator<Gate>", Self.window, "@Instantiated let attic: Attic"]),
				("Attic", ["@Instantiated let porch: SendableInstantiator<Porch>", Self.window]),
				("House", ["@Instantiated let pole: Pole"]),
			],
		)

		static let openingRoomLazily = Loop(
			testDescription: "House holds the Room that the loop opens lazily",
			porch: ["@Received let lamp: Lamp"],
			types: [
				("Room", [Self.window, "@Received let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Hall>"]),
				("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
				("Pole", ["@Received let lamp: Lamp", "@Instantiated let back: LazilyInstantiated<Room>"]),
				("Bolt", []),
				("House", ["@Instantiated let room: Room", "@Instantiated let lamp: Lamp"]),
			],
			pane: ["@Received let lamp: Lamp"],
		)

		static func comingBackThroughTwoPlaces(cellarCount: Int = 0) -> Loop {
			let cellars = (0..<cellarCount).map { index in
				("Cellar\(index)", [index + 1 < cellarCount ? "@Instantiated let next: Cellar\(index + 1)" : "@Instantiated let attic: Attic"])
			}
			return Loop(
				testDescription: "the loop comes back through Pole and, from there, through Bolt",
				types: [
					("Bolt", [window, "@Instantiated let room: Room"]),
					("Pole", ["@Instantiated let attic: Attic", "@Instantiated let room: Room", "@Instantiated let gate: SendableInstantiator<Gate>"]),
					("Room", ["@Instantiated let attic: Attic"] + (cellarCount == 0 ? [] : ["@Instantiated let next: Cellar0"])),
					("Attic", [window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("House", ["@Instantiated let bolt: Bolt"]),
				] + cellars,
			)
		}

		static let withoutLevel = Loop(
			testDescription: "only levels that take the lamp lead to Passage",
			types: [
				("Lamp", []),
				("Passage", ["@Instantiated let porch: SendableInstantiator<Porch>", Self.window, "@Instantiated let lamp: Lamp"]),
				("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
				("Pole", ["@Received let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let hall: Instantiator<Hall>"]),
				("Bolt", []),
				("House", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
			],
		)

		static func takingWindowOfPole(roomCount: Int = 1, isWindowFilled: Bool = true) -> Loop {
			let rooms = (1...roomCount).map { index in
				(name: index == 1 ? "Room" : "Room\(index)", declarations: [
					"@Instantiated let gate: SendableInstantiator<Gate>",
					index == roomCount ? "@Instantiated let attic: Attic" : "@Instantiated let room: Room\(index + 1)",
					"@Instantiated let porch: SendableLazilyInstantiated<Porch>",
				])
			}
			return Loop(
				testDescription: "the only way to Attic’s plain level takes the window of Pole",
				gate: "@Instantiated let latch: LazilyInstantiated<any Latch>",
				types: [
					("Pole", [window, "@Instantiated let attic: Attic"]),
					("Bolt", ["@Instantiated let room: Room"]),
				] + rooms + [
					("Attic", ["@Instantiated let gate: SendableInstantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>", window]),
					("House", ["@Instantiated let pole: SendableInstantiator<Pole>", window, "@Instantiated let attic: Attic"]),
				],
				isWindowFilled: isWindowFilled,
			)
		}

		/// `Pole` makes the lamps, and each `Cellar` between it and `Passage` has a window.
		static func withManyLamps(lampCount: Int, cellarCount: Int) -> Loop {
			let cellars = (0..<cellarCount).map { index in
				("Cellar\(index)", [Self.window, index + 1 < cellarCount ? "@Instantiated let next: Instantiator<Cellar\(index + 1)>" : "@Instantiated let next: Instantiator<Passage>"])
			}
			return Loop(
				testDescription: "\(lampCount) lamps and \(cellarCount) cellars",
				types: [
					("Lamp", []),
					("Passage", [Self.window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", (0..<lampCount).map { "@Instantiated let lamp\($0): Lamp" } + ["@Instantiated let next: Instantiator<Cellar0>"]),
					("Bolt", []),
					("House", ["@Instantiated let passage: Instantiator<Passage>"]),
				] + cellars,
			)
		}

		/// `House` opens the first `Cellar`, each of which opens the next one and the loop’s `Room`.
		static func openedByEachCellar(cellarCount: Int) -> Loop {
			Loop(
				testDescription: "\(cellarCount) cellars above the loop",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let porch: Instantiator<Porch>", window]),
					("Pole", ["@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
				] + (0..<cellarCount).map { cellar in
					("Cellar\(cellar)", ["@Instantiated let room: Instantiator<Room>"] + (cellar + 1 < cellarCount ? ["@Instantiated let cellar\(cellar + 1): Instantiator<Cellar\(cellar + 1)>"] : []))
				} + [("House", ["@Instantiated let cellar0: Instantiator<Cellar0>"])],
			)
		}

		/// `Pole` opens `Attic` in a `@Sendable` function, and `Room`, which makes every lamp, in plain code.
		static func withLampsBesidePlace(lampCount: Int) -> Loop {
			Loop(
				testDescription: "\(lampCount) lamps beside a place",
				types: [
					("Lamp", []),
					("Room", (0..<lampCount).map { "@Instantiated let lamp\($0): Lamp" } + ["@Instantiated let attic: SendableInstantiator<Attic>", window]),
					("Attic", [window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Room"]),
				],
			)
		}

		/// The last `Cellar` opens each `Hall`, for which no `Cellar`’s level has a case.
		static func passingLevelAlong(cellarCount: Int, hallCount: Int) -> Loop {
			let hallBuilders = (0..<hallCount).map { "@Instantiated let hall\($0): Instantiator<Hall\($0)>" }
			let cellars = (0..<cellarCount).map { index in
				("Cellar\(index)", [Self.window] + (index + 1 < cellarCount ? ["@Instantiated let next: Instantiator<Cellar\(index + 1)>"] : hallBuilders))
			}
			let halls = (0..<hallCount).map { ("Hall\($0)", [Self.window, "@Instantiated let porch: SendableInstantiator<Porch>"]) }
			return Loop(
				testDescription: "\(cellarCount) cellars and \(hallCount) halls",
				types: [
					("Lamp", []),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Cellar0>"]),
					("Bolt", []),
					("House", hallBuilders),
				] + halls + cellars,
			)
		}

		/// `Pole` opens `Attic` again, and `Room`, which `House` opens, leads to it through every `Cellar`.
		static func leadingToTypeRead(cellarCount: Int) -> Loop {
			let cellars = (0..<cellarCount).map { index in
				("Cellar\(index)", [index + 1 < cellarCount ? "@Instantiated let next: Instantiator<Cellar\(index + 1)>" : "@Instantiated let next: Instantiator<Attic>"])
			}
			return Loop(
				testDescription: "\(cellarCount) cellars between Room and Attic",
				types: [
					("Room", ["@Instantiated let window: any Window", "@Instantiated let next: Instantiator<Cellar0>"]),
					("Attic", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				] + cellars,
			)
		}

		static let makingLampOnEveryWayBack = [
			Loop(
				testDescription: "Attic declares its window after the way on",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let gate: LazilyInstantiated<Gate>", "@Instantiated let window: any Window"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let bolt: SendableInstantiator<Bolt>"]),
					("Bolt", ["@Instantiated let hall: Instantiator<Hall>"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "Attic declares its window before the way on, and House makes a lamp too",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let window: any Window", "@Instantiated let gate: LazilyInstantiated<Gate>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let bolt: SendableInstantiator<Bolt>"]),
					("Bolt", ["@Instantiated let hall: Instantiator<Hall>"]),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		/// `Room` holds the first `Shelf`, and each `Shelf` a window and the next two.
		static func withShelvesBeneathTheLoop(shelfCount: Int, firstBuildsAll: Bool = false) -> Loop {
			func shelf(_ index: Int) -> String {
				"@Instantiated let shelf\(index): Shelf\(index)"
			}
			let shelves = (0..<shelfCount).map { index in
				let indicesBeneath = if firstBuildsAll {
					index == 0 ? Array(1..<shelfCount) : []
				} else {
					[2 * index + 1, 2 * index + 2].filter { $0 < shelfCount }
				}
				let shelvesBeneath = indicesBeneath.map(shelf)
				return (name: "Shelf\(index)", declarations: shelvesBeneath + [Self.window])
			}
			return Loop(
				testDescription: "\(shelfCount) shelves",
				types: [
					("Lamp", []),
					("Room", [shelf(0), Self.window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				] + shelves,
			)
		}

		/// `Nook`, which owns the window, hangs beneath `Room` and never leads back into the loop. Its lamp is made beside or
		/// above it in the round itself.
		static let withWindowBeneathTheLoop = [
			windowBeneathTheLoop(testDescription: "Nook makes the lamp for its window", makersOfLamp: ["Nook"]),
			windowBeneathTheLoop(testDescription: "Nook makes a lamp nearer than Pole’s", makersOfLamp: ["Pole", "Nook"]),
			windowBeneathTheLoop(testDescription: "Room makes the lamp for the window beneath", makersOfLamp: ["Room"]),
		]

		private static func windowBeneathTheLoop(testDescription: String, makersOfLamp: Set<String>) -> Loop {
			func lamp(of type: String) -> [String] {
				makersOfLamp.contains(type) ? ["@Instantiated let lamp: Lamp"] : []
			}
			return Loop(
				testDescription: testDescription,
				types: [
					("Lamp", []),
					("Nook", lamp(of: "Nook") + [Self.window]),
					("Room", lamp(of: "Room") + ["@Instantiated let nook: Instantiator<Nook>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", lamp(of: "Pole") + ["@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			)
		}

		/// `Pole`’s lamp in `losingLamp`, read beneath the loop.
		private static func lossBeneathTheLoop(of owner: String) -> String {
			"`Pole` declares between where `House` instantiates `room: Instantiator<Room>` and where `Pole` instantiates it again. Inline, the `Room` built again receives `Pole`’s `lamp`, but SafeDI can hand the builder for `\(owner)`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies."
		}

		static let losingLamp = [
			Loop(
				testDescription: "Pole’s lamp",
				types: [
					("Lamp", []),
					("Passage", ["@Instantiated let window: any Window", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
					("Bolt", []),
					("House", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let lamp: Lamp"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: "`Pole` declares between where `House` instantiates `passage: Instantiator<Passage>` and where `Pole` instantiates it again. Inline, the `Passage` built again receives `Pole`’s `lamp`, but SafeDI can hand the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.",
				makerOfLamp: "Pole",
				lampLines: (asWritten: 17, reversed: 18),
			),
			Loop(
				testDescription: "House’s lamp, bound above the loop",
				types: [
					("Lamp", []),
					("Passage", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let window: any Window"]),
					("Hall", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: Instantiator<Porch>"]),
					("Bolt", []),
					("House", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: "`House` declares outside the `@Sendable` function that builds `hall: Instantiator<Hall>`, and SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) only what that function binds. Instantiate `lamp` outside `House` and declare `@Received let lamp: Lamp` on `House`, so the builder’s caller reads its own, or move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.",
				makerOfLamp: "House",
				lampLines: (asWritten: 40, reversed: 42),
			),
			Loop(
				testDescription: "Pole’s lamp, made after the level that Passage passes on to Hall",
				types: [
					("Lamp", []),
					("Hall", ["@Instantiated let window: any Window", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Passage", ["@Instantiated let window: any Window", "@Instantiated let hall: Instantiator<Hall>"]),
					("Pole", ["@Instantiated let window: any Window", "@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
					("Bolt", []),
					("House", ["@Instantiated let hall: Instantiator<Hall>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: "`Pole` declares between where `House` instantiates `hall: Instantiator<Hall>` and where `Passage` instantiates it again. Inline, the `Hall` built again receives `Pole`’s `lamp`, but SafeDI can hand the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.",
				makerOfLamp: "Pole",
				lampLines: (asWritten: 24, reversed: 24),
			),
			Loop(
				testDescription: "Hall’s lamp, which Attic’s window misses where Pole builds Bolt again",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window", "@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let next: LazilyInstantiated<Hall>", "@Instantiated let window: any Window"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let back: SendableInstantiator<Bolt>"]),
					("Bolt", ["@Instantiated let on: Attic"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: "`Hall` declares between where `Gate` instantiates `latch: any Latch` and where `Pole` instantiates it again. Inline, the `Bolt` built again receives `Hall`’s `lamp`, but SafeDI can hand the builder for `Attic`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.",
				makerOfLamp: "Hall",
				lampLines: (asWritten: 23, reversed: 25),
			),
			Loop(
				testDescription: "Pole’s lamp, which a window beneath the loop lacks",
				types: [
					("Lamp", []),
					("Nook", [Self.window]),
					("Room", ["@Instantiated let nook: Instantiator<Nook>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: lossBeneathTheLoop(of: "Nook"),
				makerOfLamp: "Pole",
				lampLines: (asWritten: 22, reversed: 23),
			),
			Loop(
				testDescription: "the same with the window two types beneath the loop",
				types: [
					("Lamp", []),
					("Shelf", ["@Instantiated let nook: Nook"]),
					("Nook", [Self.window]),
					("Room", ["@Instantiated let shelf: Shelf", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: lossBeneathTheLoop(of: "Nook"),
				makerOfLamp: "Pole",
				lampLines: (asWritten: 27, reversed: 28),
			),
			Loop(
				testDescription: "Pole’s lamp, which a window lacks in what fills Gate’s place beneath the loop",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", [Self.window]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: lossBeneathTheLoop(of: "Bolt"),
				makerOfLamp: "Pole",
				lampLines: (asWritten: 17, reversed: 18),
			),
			Loop(
				testDescription: "the same with the window in a type that the filling type builds",
				types: [
					("Lamp", []),
					("Nook", [Self.window]),
					("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", ["@Instantiated let nook: Nook"]),
					("House", ["@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: lossBeneathTheLoop(of: "Nook"),
				makerOfLamp: "Pole",
				lampLines: (asWritten: 22, reversed: 23),
			),
			Loop(
				testDescription: "Pole’s lamp, which a window lacks in what fills Gate’s place, where the app hands House a lamp",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
					("Bolt", [Self.window]),
					("House", ["@Received let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: lossBeneathTheLoop(of: "Bolt"),
				makerOfLamp: "Pole",
				root: ["@Instantiated let lamp: Lamp"],
				lampLines: (asWritten: 17, reversed: 18),
			),
			Loop(
				testDescription: "Passage’s lamp, nearer to Hall than Pole’s",
				types: [
					("Lamp", []),
					("Passage", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let hall: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let window: any Window"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]),
					("Bolt", []),
					("House", ["@Instantiated let hall: Instantiator<Hall>"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
				loss: "`Passage` declares between where `House` instantiates `hall: Instantiator<Hall>` and where `Passage` instantiates it again. Inline, the `Hall` built again receives `Passage`’s `lamp`, but SafeDI can hand the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.",
				makerOfLamp: "Passage",
				lampLines: (asWritten: 11, reversed: 13),
			),
		]

		static func makingLampsBehindGate(pane: String) -> Loop {
			Loop(
				testDescription: "Attic and Hall make lamps behind the place of Gate",
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let gate: Instantiator<Gate>"]),
					("Attic", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Room", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", ["@Instantiated let window: any Window", "@Instantiated let attic: Instantiator<Attic>"]),
					("House", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: [pane],
			)
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let declaredTypes = types.map { name, declarations in
				switch name {
				case "Pole":
					type.type(name, conformance: "Post", fulfilling: "Post", declarations)
				case "Bolt":
					type.type(name, conformance: "Latch", fulfilling: "Latch", declarations)
				default:
					type.type(name, isLibraryType: name == "House", declarations)
				}
			}
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Latch: Sendable {}
			\(type.type("Porch", isLibraryType: true, porch + ["@Instantiated let post: any Post"]))\(porch.isEmpty ? "" : "\n" + type.type("Lamp", []))
			\(type.type("Gate", isLibraryType: true, [gate]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(declaredTypes.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			import Porches
			\(isWindowFilled ? type.type("Pane", conformance: "Window", fulfilling: "Window", pane) : "")
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"] + root))
			"""
			return LibraryOwnTreeApp(name: "level-made-anew", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// `count` loops like those of `readBetweenItsTypes`, each through a library type of its own. They share the window alone.
		static func separateLoops(count: Int) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let porches = (0..<count).map { index in
				"""
				public protocol Post\(index): Sendable {}
				\(type.type("Porch\(index)", isLibraryType: true, ["@Instantiated let post\(index): any Post\(index)"]))
				"""
			}
			let loops = (0..<count).map { index in
				"""
				\(type.type("Room\(index)", ["@Instantiated let window: any Window", "@Instantiated let attic\(index): Instantiator<Attic\(index)>"]))
				\(type.type("Attic\(index)", ["@Instantiated let room\(index): Instantiator<Room\(index)>", "@Instantiated let porch\(index): SendableInstantiator<Porch\(index)>"]))
				\(type.type("Pole\(index)", conformance: "Post\(index)", fulfilling: "Post\(index)", ["@Instantiated let attic\(index): SendableInstantiator<Attic\(index)>"]))
				"""
			}
			let text = """
			// module: Porches package: shop
			\(porches.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(loops.joined(separator: "\n"))
			\(type.type("House", isLibraryType: true, (0..<count).map { "@Instantiated let room\($0): Instantiator<Room\($0)>" }))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "separate-loops", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// A loop of `roomCount` rooms, the last of which holds a place of each of `windowCount` kinds. `Pole` opens every room.
		static func openedAgainAtEveryRoom(roomCount: Int, windowCount: Int) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let windows = (0..<windowCount).map { "@Instantiated(onlyIfAvailable: true) let window\($0): (any Window\($0))?" }
			let rooms = (0..<roomCount).map { index in
				type.type("Room\(index)", index + 1 < roomCount ? ["@Instantiated let next: Instantiator<Room\(index + 1)>"] : windows + ["@Instantiated let porch: SendableInstantiator<Porch>"])
			}
			return withManyWindows(
				windowCount: windowCount,
				porches: ["public protocol Post: Sendable {}", type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"])],
				houses: rooms + [
					type.type("Pole", conformance: "Post", fulfilling: "Post", (0..<roomCount).map { "@Instantiated let room\($0): Instantiator<Room\($0)>" }),
					type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room0>"]),
				],
			)
		}

		/// `Room` opens `gateCount` library types, which each build the library type `Shed`: a chain of `shelfCount` shelves, each with
		/// `lampCount` lamps of its own labels and a place that `Pole` fills.
		static func throughGatesOverShelves(gateCount: Int, shelfCount: Int, lampCount: Int) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let shelves = (0..<shelfCount).map { index in
				type.type("Shelf\(index)", (0..<lampCount).map { "@Instantiated let lamp\(index)x\($0): Lamp" } + ["@Instantiated let post: any Post"] + (index + 1 < shelfCount ? ["@Instantiated let next: SendableInstantiator<Shelf\(index + 1)>"] : []))
			}
			return withManyWindows(
				windowCount: 1,
				porches: ["public protocol Post: Sendable {}", type.type("Lamp", [])] + shelves + [type.type("Shed", isLibraryType: true, ["@Instantiated let shelf: SendableInstantiator<Shelf0>"])] + (0..<gateCount).map {
					type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let shed: Shed"])
				},
				houses: [
					type.type("Room", ["@Instantiated(onlyIfAvailable: true) let window0: (any Window0)?"] + (0..<gateCount).map { "@Instantiated let gate\($0): SendableInstantiator<Gate\($0)>" }),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room: Instantiator<Room>"]),
					type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]),
				],
			)
		}

		/// An app that fills a window of each of `windowCount` kinds, over a library of `porches` and one of `houses`.
		private static func withManyWindows(windowCount: Int, porches: [String], houses: [String]) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Porches package: shop
			\(porches.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			\((0..<windowCount).map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
			\(houses.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			import Porches
			\((0..<windowCount).map { type.type("Pane\($0)", conformance: "Window\($0)", fulfilling: "Window\($0)", []) }.joined(separator: "\n"))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "many-windows", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// Two loops like those of `separateLoops`, where the first loop’s `Attic0` opens the second’s `Room1`.
		static func chainedLoops() -> LibraryOwnTreeApp {
			let loops: [(name: String, declarations: [String])] = (0..<2).flatMap { index -> [(name: String, declarations: [String])] in
				[
					("Room\(index)", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let attic\(index): Instantiator<Attic\(index)>"]),
					("Attic\(index)", ["@Instantiated let room\(index): Instantiator<Room\(index)>", "@Instantiated let porch\(index): SendableInstantiator<Porch\(index)>"] + (index == 0 ? ["@Instantiated let room1: Instantiator<Room1>"] : [])),
					("Pole\(index)", ["@Instantiated let attic\(index): SendableInstantiator<Attic\(index)>"]),
				]
			}
			return overTwoPorches(name: "chained-loops", types: loops + [("House", ["@Instantiated let room0: Instantiator<Room0>"])])
		}

		/// Loops through `Porch0`, whose place `Pole0` fills, where `Room0` opens `Attic0` with a `Sendable` builder and reads the lamp
		/// of whoever opens it. `Pole0` leads back to `Room0`, or to `Attic0`.
		static var comingBackToTypeInSendableFunction: [LibraryOwnTreeApp] {
			let room = ("Room0", ["@Instantiated let window: any Window", "@Received let lamp: Lamp", "@Instantiated let attic0: SendableInstantiator<Attic0>"])
			return ["Instantiator", "LazilyInstantiated", "SendableInstantiator"].map { builder in
				overTwoPorches(
					name: "back-to-room-through-\(builder)",
					types: [
						room,
						("Attic0", ["@Instantiated let lamp: Lamp", "@Instantiated let room0: Instantiator<Room0>", "@Instantiated let porch0: \(builder)<Porch0>"]),
						("Pole0", ["@Instantiated let lamp: Lamp", "@Instantiated let room0: Instantiator<Room0>"]),
						("House", ["@Instantiated let room0: Room0", "@Instantiated let lamp: Lamp"]),
					],
					pane: ["@Received let lamp: Lamp"],
				)
			} + ["Instantiator", "SendableInstantiator"].map { builder in
				overTwoPorches(
					name: "back-to-attic-through-\(builder)",
					types: [
						room,
						("Attic0", ["@Received let lamp: Lamp", "@Instantiated let hall0: \(builder)<Hall0>"]),
						("Hall0", ["@Instantiated let lamp: Lamp", "@Instantiated let room0: Instantiator<Room0>", "@Instantiated let porch0: Instantiator<Porch0>"]),
						("Pole0", ["@Received let lamp: Lamp", "@Instantiated let attic0: LazilyInstantiated<Attic0>"]),
						("House", ["@Instantiated let room0: Instantiator<Room0>", "@Instantiated let lamp: Lamp"]),
					],
					pane: ["@Received let lamp: Lamp"],
				)
			}
		}

		/// Two loops, `Room0 → Pole0` and `Room1 → Pole1`, that share only `Shelf` beneath them, which has the window. Each of
		/// `makersOfLamp` makes a lamp. One that a `Pole` makes is missing from the level that `Shelf` gets in the next round.
		static func aboveOneShelf(makersOfLamp: Set<String>) -> LibraryOwnTreeApp {
			func lamp(of type: String) -> [String] {
				makersOfLamp.contains(type) ? ["@Instantiated let lamp: Lamp"] : []
			}
			let loops: [(name: String, declarations: [String])] = (0..<2).flatMap { index -> [(name: String, declarations: [String])] in
				[
					("Room\(index)", lamp(of: "Room\(index)") + ["@Instantiated let shelf: Shelf", "@Instantiated let porch\(index): SendableInstantiator<Porch\(index)>"]),
					("Pole\(index)", lamp(of: "Pole\(index)") + ["@Instantiated let room\(index): Instantiator<Room\(index)>"]),
				]
			}
			return overTwoPorches(
				name: "loops-above-one-shelf",
				types: [("Shelf", ["@Instantiated let window: any Window"])] + loops + [("House", ["@Instantiated let room0: Instantiator<Room0>", "@Instantiated let room1: Instantiator<Room1>"])],
			)
		}

		/// `Attic0` and `Attic1`, on a loop each, both open `Porch0`, whose place `Pole0` fills. `Pole0` leads back to `Attic0` alone, so
		/// `Attic1` stands on its own loop and takes a step of the other. `Pole0` has the window, and `makerOfLamp` makes a lamp.
		static func openingOnePorchFromTwoLoops(makerOfLamp: String) -> LibraryOwnTreeApp {
			func lamp(of type: String) -> [String] {
				makerOfLamp == type ? ["@Instantiated let lamp: Lamp"] : []
			}
			return overTwoPorches(
				name: "one-porch-from-two-loops",
				types: [
					("Attic0", ["@Instantiated let porch0: Instantiator<Porch0>"]),
					("Pole0", lamp(of: "Pole0") + ["@Instantiated let window: any Window", "@Instantiated let attic0: SendableInstantiator<Attic0>"]),
					("Attic1", ["@Instantiated let porch0: Instantiator<Porch0>", "@Instantiated let porch1: SendableInstantiator<Porch1>"]),
					("Pole1", lamp(of: "Pole1") + ["@Instantiated let attic1: Instantiator<Attic1>"]),
					("House", ["@Instantiated let attic1: Instantiator<Attic1>"]),
				],
			)
		}

		/// An app over a library of `types`, whose `Pole0` and `Pole1` fill the places of two library types of another module.
		/// `pane` is what the window declares.
		private static func overTwoPorches(name: String, types: [(name: String, declarations: [String])], pane: [String] = ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let porches = (0..<2).map { index in
				"""
				public protocol Post\(index): Sendable {}
				\(type.type("Porch\(index)", isLibraryType: true, ["@Instantiated let post\(index): any Post\(index)"]))
				"""
			}
			let posts = ["Pole0": "Post0", "Pole1": "Post1"]
			let text = """
			// module: Porches package: shop
			\(porches.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(types.map { type.type($0.name, isLibraryType: $0.name == "House", conformance: posts[$0.name], fulfilling: posts[$0.name], $0.declarations) }.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// Three library types, where the type of the app that fills each one’s place opens the next with `builder`, and the
		/// last one’s opens the second again.
		static func librariesInOneAnother(openedWith builder: String) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let porches = (0..<3).map { index in
				"""
				public protocol Post\(index): Sendable {}
				\(type.type("Porch\(index)", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let post\(index): any Post\(index)"]))
				"""
			}
			let poles = [1, 2, 1].enumerated().map { index, next in
				type.type("Pole\(index)", conformance: "Post\(index)", fulfilling: "Post\(index)", ["@Received let lamp: Lamp", "@Instantiated let porch\(next): \(builder)<Porch\(next)>"])
			}
			let text = """
			// module: Porches package: shop
			\(type.type("Lamp", []))
			\(porches.joined(separator: "\n"))
			// module: App package: shop
			import Porches
			\(poles.joined(separator: "\n"))
			\(type.type("Root", isRoot: true, ["@Instantiated let porch0: Porch0"]))
			"""
			return LibraryOwnTreeApp(name: "libraries-in-one-another", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// A `Ladder` opens the next `Room` and, in a `@Sendable` function, an `Attic`, whose `Pole` opens a `Cellar` with a `Ladder`
		/// of its own.
		static func throughAtticAndCellar(hasHall: Bool) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Rail: Sendable {}
			\(type.type("Gate", isLibraryType: true, ["@Instantiated let post: any Post"]))
			\(type.type("Stair", isLibraryType: true, ["@Instantiated let rail: any Rail"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Room", [window, "@Instantiated let stair: Instantiator<Stair>"]))
			\(type.type("Attic", ["@Instantiated let gate: Instantiator<Gate>"]))
			\(type.type("Cellar", ["@Instantiated let stair: Instantiator<Stair>"]))
			\(hasHall ? type.type("Hall", ["@Instantiated let gate: Instantiator<Gate>"]) : "")
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let attic: Instantiator<Attic>", "@Instantiated let cellar: Instantiator<Cellar>", "@Instantiated let room: LazilyInstantiated<Room>"]))
			\(type.type("Ladder", conformance: "Rail", fulfilling: "Rail", (hasHall ? ["@Instantiated let hall: Instantiator<Hall>"] : []) + ["@Instantiated let room: Instantiator<Room>", "@Instantiated let attic: SendableInstantiator<Attic>"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "through-attic-and-cellar", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// `Room` leads to `Ladder` through the place of `Stair`. `Ladder` opens a `Room` lazily and an `Attic` in a `@Sendable` function, and
		/// the `Attic` leads through the place of `Gate` to `Pole`, which opens both again.
		static var throughAtticAndPole: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Rail: Sendable {}
			\(type.type("Gate", isLibraryType: true, ["@Instantiated let post: any Post"]))
			\(type.type("Stair", isLibraryType: true, ["@Instantiated let rail: any Rail"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Room", [window, "@Instantiated let stair: Instantiator<Stair>"]))
			\(type.type("Attic", ["@Instantiated let gate: Instantiator<Gate>"]))
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let attic: SendableInstantiator<Attic>", "@Instantiated let room: Instantiator<Room>"]))
			\(type.type("Ladder", conformance: "Rail", fulfilling: "Rail", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let attic: SendableInstantiator<Attic>"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "through-attic-and-pole", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private static let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `app` in its modules and in one, and expects the same objects in every round, from the app’s root or `probe` on.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool, probe: String? = nil) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: probe ?? app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
