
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

	/// `Bolt` builds a `Room` inside the `@Sendable` function of `Gate`. The only way to that `Room`’s plain level leads through
	/// `Pole`, which fills the place of `Porch`. With every type’s properties in reverse, SafeDI still refuses the app.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTheWayToThePlaceLeadsThroughAnotherLibrary() async throws {
		try await compareWithOneModule(Loop.throughAnotherLibrary.app, reversed: false)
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

	/// Every way from a `Sendable` level to the plain one of `Passage` takes the lamp of the round, which the function that makes
	/// the level doesn’t have. So `House` hands on the plain levels that the later rounds read.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenEverySendableLevelThatLeadsToPassageTakesTheLamp(reversed: Bool) async throws {
		try await compareWithOneModule(Loop.withoutLevel.app, reversed: reversed)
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
		#expect(steps == [[766, 1_214, 2_110], [1_038, 1_646, 2_862], [1_582, 2_510, 4_366]])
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
		#expect(steps == [1_700, 2_740, 4_820])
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
		#expect(steps == [1_722, 3_850, 10_410])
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
		#expect(steps == [1_254, 2_606, 5_646])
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
		#expect(steps == [[758, 1_206, 2_102], [1_572, 2_572, 4_572], [4_396, 6_836, 11_716]])
	}

	/// The way from the type that `House` opens to the one that a `@Sendable` function reads is followed once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsTheWayToTheTypeReadInProportionToItsTypes_whenLoopIsLong() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			try await steps.append(stepsOfReadingPlaces(in: .leadingToTypeRead(cellarCount: cellarCount)))
		}
		#expect(steps == [316, 412, 604])
	}

	/// Whether a `@Sendable` function reads a level bound outside it is found in one walk of the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsBoundOutsideInProportionToTheTypes_whenLoopIsLong() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			try await steps.append(stepsOfReadingPlaces(in: .comingBackThroughTwoPlaces(cellarCount: cellarCount)))
		}
		#expect(steps == [692, 948, 1_460])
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
		#expect(steps == [412, 800, 1_576])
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
		#expect(steps == [48, 96, 192])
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
		/// What the error says of the lamp that a round lacks, who makes that lamp, and where, in each order of the properties.
		var loss = ""
		var makerOfLamp = ""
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
		static func withShelvesBeneathTheLoop(shelfCount: Int) -> Loop {
			func shelf(_ index: Int) -> String {
				"@Instantiated let shelf\(index): Shelf\(index)"
			}
			let shelves = (0..<shelfCount).map { index in
				let shelvesBeneath = [2 * index + 1, 2 * index + 2].filter { $0 < shelfCount }.map(shelf)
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
		private static let lossBeneathTheLoop = "`Pole` declares between where `House` instantiates `room: Instantiator<Room>` and where `Porch` instantiates it again. Inline, the `Room` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `Nook`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies."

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
				loss: "`Pole` declares between where `House` instantiates `passage: Instantiator<Passage>` and where `Porch` instantiates it again. Inline, the `Passage` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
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
				loss: "`House` declares outside the `@Sendable` function that builds `hall: Instantiator<Hall>`, and SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) only what that function binds. Instantiate `lamp` outside `House` and declare `@Received let lamp: Lamp` on `House`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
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
				loss: "`Pole` declares between where `House` instantiates `hall: Instantiator<Hall>` and where `Passage` instantiates it again. Inline, the `Hall` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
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
				loss: "`Hall` declares between where `Gate` instantiates `latch: any Latch` and where `Porch` instantiates it again. Inline, the `Bolt` built again receives `Hall`’s `lamp`, but SafeDI hands the builder for `Attic`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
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
				loss: lossBeneathTheLoop,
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
				loss: lossBeneathTheLoop,
				makerOfLamp: "Pole",
				lampLines: (asWritten: 27, reversed: 28),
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
				loss: "`Passage` declares between where `House` instantiates `hall: Instantiator<Hall>` and where `Passage` instantiates it again. Inline, the `Hall` built again receives `Passage`’s `lamp`, but SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
				makerOfLamp: "Passage",
				lampLines: (asWritten: 11, reversed: 13),
			),
		]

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
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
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

		/// Two loops like those of `separateLoops`, where the first loop’s `Attic0` opens the second’s `Room1`.
		static func chainedLoops() -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let porches = (0..<2).map { index in
				"""
				public protocol Post\(index): Sendable {}
				\(type.type("Porch\(index)", isLibraryType: true, ["@Instantiated let post\(index): any Post\(index)"]))
				"""
			}
			let loops = (0..<2).map { index in
				"""
				\(type.type("Room\(index)", ["@Instantiated let lamp: Lamp", "@Instantiated let window: any Window", "@Instantiated let attic\(index): Instantiator<Attic\(index)>"]))
				\(type.type("Attic\(index)", ["@Instantiated let room\(index): Instantiator<Room\(index)>", "@Instantiated let porch\(index): SendableInstantiator<Porch\(index)>"] + (index == 0 ? ["@Instantiated let room1: Instantiator<Room1>"] : [])))
				\(type.type("Pole\(index)", conformance: "Post\(index)", fulfilling: "Post\(index)", ["@Instantiated let attic\(index): SendableInstantiator<Attic\(index)>"]))
				"""
			}
			let text = """
			// module: Porches package: shop
			\(porches.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(loops.joined(separator: "\n"))
			\(type.type("House", isLibraryType: true, ["@Instantiated let room0: Instantiator<Room0>"]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "chained-loops", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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
