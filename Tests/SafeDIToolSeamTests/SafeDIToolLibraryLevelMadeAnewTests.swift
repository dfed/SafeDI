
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

	@Test(arguments: Loop.withWindowInEveryRound, [false, true])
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

	/// `Room` receives the lamp and hands it to its window itself. The `@Sendable` function of `Porch`’s place makes `Room`’s
	/// level anew from `House`’s `Sendable` builder, whose member for `Room` has no lamp to hand over.
	@Test(arguments: Loop.receivingLampInRoom, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenSendableMemberForRoomHandsNone(loop: Loop, reversed: Bool) async throws {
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

	/// As above, but `Room` doesn’t receive the lamp, so nothing hands it to the window of the later `Room`. With every type’s
	/// properties in reverse, each round gets its lamp.
	@Test
	mutating func generate_throwsUnfulfillable_whenRoomWithoutTheLampOpensAgainAroundLevelWrittenOut() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Hall` declares outside the `@Sendable` function that builds `next: LazilyInstantiated<Room>`, and SafeDI hands the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):23:2: note: `Hall` declares `lamp: Lamp` here.
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `House` declares outside the `@Sendable` function that builds `room: LazilyInstantiated<Room>`, and SafeDI hands the builder for `Room`’s `window: any Window` (`window` of `windowBuilder`) only what that function binds. Instantiate `lamp` outside `House` and declare `@Received let lamp: Lamp` on `House`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):42:2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.openingRoomAroundAttic(testDescription: "Room receives no lamp", attic: "Instantiator", roomReceivesLamp: false).app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Every way from a `Sendable` level to the plain one of `Passage` takes the lamp of the round, which the function that makes
	/// the level doesn’t have.
	@Test(arguments: [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenNoSendableLevelLeadsToTheLaterRound(reversed: Bool) async {
		let (builders, pronoun) = reversed
			? ("builders for `Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) and `Passage`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`)", "them")
			: ("builder for `Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`)", "it")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"\(fixtures["App"]!["App.swift"]):3:1: error: SafeDI cannot call the \(builders) everywhere: a cycle builds `Passage` again inside a `@Sendable` function, which cannot read \(pronoun), so its value, `Pane`, would be `nil` there. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Loop.withoutLevel.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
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
		#expect(steps == [[732, 1_260, 2_316], [940, 1_628, 3_004], [1_356, 2_364, 4_380]])
	}

	/// Each `Cellar` passes `Hall`’s level along, which is followed once from the function that makes it to the last of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLabelsLostInProportionToTypes_whenLongLoopPassesOneLevelAlong() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Loop.passingLevelAlong(cellarCount: cellarCount).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesOfLaterRounds ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [576, 984, 1_800])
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

		static let receivingLampInRoom = [
			openingRoomAroundAttic(testDescription: "the function writes the level of Hall out, which leaves the lamp out", attic: "Instantiator"),
			openingRoomAroundAttic(testDescription: "House opens Room through a Sendable builder", hall: "Instantiator", first: "SendableInstantiator"),
			openingRoomAroundAttic(testDescription: "Room’s level only leads the function to Attic’s", hall: "Instantiator", first: "Instantiator", paneRequiresLamp: true),
		]

		/// `House`, `Room`, `Attic` and `Hall` each hold the next type, `Hall` a `Room` again, and `Pole` an `Attic`.
		static func openingRoomAroundAttic(
			testDescription: String,
			attic: String = "LazilyInstantiated",
			hall: String = "LazilyInstantiated",
			first: String = "LazilyInstantiated",
			roomReceivesLamp: Bool = true,
			paneRequiresLamp: Bool = false,
		) -> Loop {
			Loop(
				testDescription: testDescription,
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let window: any Window"] + (roomReceivesLamp ? ["@Received let lamp: Lamp"] : []) + ["@Instantiated let attic: \(attic)<Attic>"]),
					("Attic", ["@Received let lamp: Lamp", "@Instantiated let next: \(hall)<Hall>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let next: LazilyInstantiated<Room>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Received let lamp: Lamp", "@Instantiated let attic: SendableInstantiator<Attic>"]),
					("Bolt", []),
					("House", ["@Instantiated let room: \(first)<Room>", "@Instantiated let lamp: Lamp"]),
				],
				pane: [paneRequiresLamp ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"],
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

		/// The last `Cellar` opens `Hall`, for which no `Cellar`’s level has a case.
		static func passingLevelAlong(cellarCount: Int) -> Loop {
			let cellars = (0..<cellarCount).map { index in
				("Cellar\(index)", [Self.window, index + 1 < cellarCount ? "@Instantiated let next: Instantiator<Cellar\(index + 1)>" : "@Instantiated let next: Instantiator<Hall>"])
			}
			return Loop(
				testDescription: "\(cellarCount) cellars",
				types: [
					("Lamp", []),
					("Hall", [Self.window, "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let lamp: Lamp", "@Instantiated let next: Instantiator<Cellar0>"]),
					("Bolt", []),
					("House", ["@Instantiated let hall: Instantiator<Hall>"]),
				] + cellars,
			)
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

		private static let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
