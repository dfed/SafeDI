
import Foundation
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Places of a library type that stand inside a `@Sendable` function, for which the app’s type reads a value that the library
/// binds: the place is handed one where, on every way to it, the library reads or binds it inside that function. Each app that
/// builds is compared with the same types in one module.
struct SafeDIToolLibraryHandsPlaceValueTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = []
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: App.withFillThatLeadsBack + App.withLoopThroughBoard + App.withLampOfDoor, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenEveryWayToThePlaceHandsIt(app: App, reversed: Bool) async throws {
		let ownTree = app.ownTree
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: ownTree.name,
			modules: ownTree.modules(reversed: reversed),
			oneModule: ownTree.oneModule(reversed: reversed),
			probe: ownTree.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// `House` makes the `Lamp` outside the `@Sendable` function of `Door`, inside which a later `Room` stands.
	@Test(arguments: App.withLampOutsideSendableFunction, [false, true])
	mutating func generate_throwsUnfulfillable_whenValueIsBoundOutsideTheSendableFunctionOfThePlace(app: App, reversed: Bool) async {
		// Where `House` holds the `Room` itself, the later ones are built through the `Hall` of `Door`, whose `@Sendable` function
		// reads the levels of another family. Each family’s places have an error of their own.
		let functionsByBuilder = if app.holdsRoom {
			[(builder: "windowOptionalSendableBuilder", function: "hall: any Hall"), (builder: "windowOptionalBuilder", function: "room: Room")]
		} else {
			[(builder: "windowOptionalBuilder", function: "next: Room")]
		}
		let lineOfLamp = app.lineOfHousesLamp + (reversed ? 1 : 0)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			(reversed ? functionsByBuilder.reversed() : functionsByBuilder).map { builder, function in
				let places = (app.hasSkylight ? ["skylight", "window"] : ["window"]).map { "`Room`’s `\($0): (any Window)?` (`\($0)` of `\(builder)`)" }.joined(separator: " and ")
				return """
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp`, which `House` declares outside the `@Sendable` function that builds `\(function)`, and SafeDI hands the builder for \(places) only what that function binds. Instantiate `lamp` outside `House` and declare `@Received let lamp: Lamp` on `House`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Middle` or a module it lists among its SafeDI dependencies.
				\(fixtures["Middle"]!["Middle.swift"]):\(lineOfLamp):2: note: `House` declares `lamp: Lamp` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Board` hands its place `title`, but the level of `Room` that `Hall` passes along through `Board` gets nothing of it.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnfulfillable_whenCalledTypeHandsItsPlaceValueThatALevelPassedAlongLacks(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let app = fixtures["App"]!["App.swift"]
			return """
			\(app):6:2: error: `RealMark` receives `title: Title`, which `Board` declares outside the `@Sendable` function that builds `back: Hall`, and SafeDI hands the builder for `Hall`’s `mark: any Mark` (`mark` of `markSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Mark` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Boards"]!["Boards.swift"]):\(reversed ? 11 : 10):2: note: `Board` declares `title: Title` here.
			\(app):6:2: error: `RealMark` receives `title: Title`, which `Home` declares outside the `@Sendable` function that builds `hall: Hall`, and SafeDI hands the builder for `Hall`’s `mark: any Mark` (`mark` of `markBuilder`) only what that function binds. Instantiate `title` outside `Home` and declare `@Received let title: Title` on `Home`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Mark` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 32 : 33):2: note: `Home` declares `title: Title` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: App.withLevelPassedAlongThroughBoard.ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Pole` makes a lamp in each round of the loop, and the window that reads it stands in a type that fills another library’s
	/// place beside the loop. In one module each round’s window holds the lamp of its own round, which no builder can hand it here.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsUnfulfillable_whenWindowInFillBesideLoopReadsTheLampOfItsRound(isBehindTwoFills: Bool, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Pole` declares between where `House` instantiates `room: Instantiator<Room>` and where `Porch` instantiates it again. Inline, the `Room` built again receives `Pole`’s `lamp`, but SafeDI hands the builder for `\(isBehindTwoFills ? "Key" : "Bolt")`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 18 : 17):2: note: `Pole` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: App.windowInFillBesideLoop(isBehindTwoFills: isBehindTwoFills).ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What each level hands on is read once for each way that hands on fewer values, and here every way hands on the same.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesHandedToPlacesInProportionToTypes_whenLongChainLeadsToThePlace() async throws {
		var steps = [Int]()
		for cellarCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: App.chain(ofCellars: cellarCount).ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		withKnownIssue("A loop that closes through a fill that a call passes on by name is walked too, with its chain read twice, which takes 60 steps for a cellar instead of 48.") {
			#expect(steps == [499, 691, 1_075])
		}
		#expect(zip(steps, [633, 873, 1_353]).allSatisfy(<=))
	}

	// MARK: Apps

	struct App: CustomTestStringConvertible {
		struct DeclaredType {
			init(_ name: String, conformance: String? = nil, isLibraryType: Bool = false, _ declarations: [String]) {
				self.name = name
				self.conformance = conformance
				self.isLibraryType = isLibraryType
				self.declarations = declarations
			}

			let name: String
			let conformance: String?
			let isLibraryType: Bool
			let declarations: [String]
		}

		let testDescription: String
		/// The modules beneath the app’s, each importing those before it.
		let libraries: [(name: String, protocols: [String], types: [DeclaredType])]
		/// The app’s type, and what its root holds.
		var filler: DeclaredType
		let root: String
		var hasSkylight = false
		/// Whether `House` holds the `Room` itself, and not the `Passage` that leads to it.
		var holdsRoom = false
		/// The line of module `Middle` on which `House` declares its `Lamp`, as written.
		var lineOfHousesLamp = 0

		var ownTree: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let modules = libraries + [("App", [], [filler])]
			let text = modules.enumerated().map { index, module in
				let imports = modules.prefix(index).map { "import \($0.name)" }
				let protocols = module.protocols.map { "public protocol \($0): Sendable {}" }
				let types = module.types.map { type.type($0.name, isLibraryType: $0.isLibraryType, conformance: $0.conformance, fulfilling: $0.conformance, $0.declarations) }
				let root = module.name == "App" ? [type.type("Root", isRoot: true, [root])] : []
				return (["// module: \(module.name) package: shop"] + imports + protocols + types + root).joined(separator: "\n")
			}.joined(separator: "\n")
			return LibraryOwnTreeApp(name: "library-hands-place-value", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		/// `Fill` fills the place of `Crate`, whose `Stamp` it receives, and leads back to `Crate` inside a `@Sendable` function and
		/// to `Depot` in plain code.
		static let withFillThatLeadsBack = [
			fillLeadingBack(
				testDescription: "the place stands on what the fill holds",
				hole: "any Hole",
				fill: ["@Instantiated let depot: Instantiator<Depot>", "@Instantiated let crate: SendableInstantiator<Crate>", "@Instantiated let middle: Middle", stampOnlyIfAvailable],
				beneathFill: [DeclaredType("Middle", [gone])],
			),
			fillLeadingBack(
				testDescription: "a place in a builder, behind two libraries",
				hole: "ErasedInstantiator<(), any Hole>",
				fill: [gone, "@Instantiated let crate: SendableInstantiator<Crate>", "@Instantiated let depot: Instantiator<Depot>", stamp],
				isBehindTwoLibraries: true,
			),
			fillLeadingBack(
				testDescription: "a lazy place, behind two libraries",
				hole: "LazilyInstantiated<any Hole>",
				fill: [stamp, "@Instantiated let depot: Instantiator<Depot>", "@Instantiated let crate: SendableInstantiator<Crate>", gone],
				isBehindTwoLibraries: true,
			),
			fillLeadingBack(
				testDescription: "a plain place, behind two libraries, whose fill leads back through a type that it holds",
				hole: "any Hole",
				fill: [gone, "@Instantiated let crate: SendableInstantiator<Crate>", "@Instantiated let link: Link", stamp],
				beneathFill: [DeclaredType("Link", ["@Instantiated let depot: Instantiator<Depot>"])],
				isBehindTwoLibraries: true,
			),
			fillLeadingBack(
				testDescription: "a place in a builder, behind two libraries, with the value received first",
				hole: "ErasedInstantiator<(), any Hole>",
				fill: [stamp, "@Instantiated let depot: Instantiator<Depot>", "@Instantiated let crate: SendableInstantiator<Crate>", gone],
				isBehindTwoLibraries: true,
			),
		]

		private static let stamp = "@Received let stamp: Stamp"
		private static let stampOnlyIfAvailable = "@Received(onlyIfAvailable: true) let stamp: Stamp?"
		private static let gone = "@Instantiated(onlyIfAvailable: true) let gone: (any Gone)?"

		private static func fillLeadingBack(testDescription: String, hole: String, fill: [String], beneathFill: [DeclaredType] = [], isBehindTwoLibraries: Bool = false) -> App {
			App(
				testDescription: testDescription,
				libraries: [
					("Quarry", ["Hole", "Gone"], [
						DeclaredType("Stamp", []),
						DeclaredType("Crate", ["@Instantiated\(hole == "any Hole" ? "" : "(fulfilledByType: \"Fill\")") let hole: \(hole)", "@Instantiated let stamp: Stamp"]),
						DeclaredType("Depot", isLibraryType: true, ["@Instantiated let crate: Instantiator<Crate>"]),
					]),
					("Yard", [], [
						DeclaredType("Fill", conformance: "Hole", fill),
					] + beneathFill + [
						DeclaredType("Top", isLibraryType: true, ["@Instantiated let depot: Instantiator<Depot>"]),
					]),
				] + (isBehindTwoLibraries ? [("Street", [], [DeclaredType("Outer", isLibraryType: true, ["@Instantiated let top: Top"])])] : []),
				filler: DeclaredType("Real", conformance: "Gone", [stampOnlyIfAvailable]),
				root: isBehindTwoLibraries ? "@Instantiated let outer: Outer" : "@Instantiated let top: Top",
			)
		}

		/// `Room` and `Hall` lead round, once at once and once through `Page`, which fills the place of the library type `Board`.
		static let withLoopThroughBoard = [
			loopThroughBoard(testDescription: "Hall makes the title, and Room opens it twice", board: "Instantiator", hall: "Hall", opensHallToo: true, makersOfTitle: ["Hall", "Home"], roomReceivesTitle: true),
			loopThroughBoard(testDescription: "the same with Sendable builders", board: "SendableInstantiator", hall: "Hall", opensHallToo: true, makersOfTitle: ["Hall", "Home"], roomReceivesTitle: true),
			loopThroughBoard(testDescription: "Hall in a Sendable builder makes the title", board: "SendableInstantiator", hall: "SendableInstantiator<Hall>", opensHallToo: false, makersOfTitle: ["Hall", "Home"], roomReceivesTitle: true),
			loopThroughBoard(testDescription: "the same with a plain builder for the board", board: "Instantiator", hall: "SendableInstantiator<Hall>", opensHallToo: false, makersOfTitle: ["Hall", "Home"], roomReceivesTitle: false),
			loopThroughBoard(testDescription: "only Home makes the title", board: "SendableInstantiator", hall: "Hall", opensHallToo: true, makersOfTitle: ["Home"], roomReceivesTitle: false),
			loopThroughBoard(testDescription: "nobody makes the title", board: "SendableInstantiator", hall: "Hall", opensHallToo: true, makersOfTitle: [], roomReceivesTitle: false),
		]

		private static func loopThroughBoard(testDescription: String, board: String, hall: String, opensHallToo: Bool, makersOfTitle: Set<String>, roomReceivesTitle: Bool) -> App {
			let title = "@Instantiated let title: Title"
			let received = "@Received(onlyIfAvailable: true) let title: Title?"
			return App(
				testDescription: testDescription,
				libraries: [
					("Boards", ["Row"], [
						DeclaredType("Title", []),
						DeclaredType("Shelf", [received, "@Instantiated let row: any Row"]),
						DeclaredType("Board", isLibraryType: true, [received, "@Instantiated let shelf: Shelf"]),
					]),
					("Homes", ["Mark"], [
						DeclaredType("Room", ["@Instantiated let mark: any Mark"] + (roomReceivesTitle ? [received] : []) + ["@Instantiated let next: \(hall)"] + (opensHallToo ? ["@Instantiated let open: Instantiator<Hall>"] : [])),
						DeclaredType("Hall", (makersOfTitle.contains("Hall") ? [title] : []) + ["@Instantiated let round: Instantiator<Room>", "@Instantiated let board: \(board)<Board>"]),
						DeclaredType("Page", conformance: "Row", ["@Instantiated let back: Instantiator<Room>"]),
						DeclaredType("Home", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"] + (makersOfTitle.contains("Home") ? [title] : [])),
					]),
				],
				filler: DeclaredType("RealMark", conformance: "Mark", [received]),
				root: "@Instantiated let home: Home",
			)
		}

		/// `Door`, which `Room` opens in a `@Sendable` function, makes a lamp and hands it to its place. `Passage` fills the place and
		/// leads back to `Room`, whose window then holds the lamp of its own `Door`, and not the one of `House`.
		static let withLampOfDoor = [
			lampOfDoor(testDescription: "Door’s lamp, with a Room that Passage holds", passage: "Room", house: "Instantiator<Room>", houseMakesLamp: true, pane: "@Received let lamp: Lamp"),
			lampOfDoor(testDescription: "Door’s lamp, with a Room that Passage opens", passage: "Instantiator<Room>", house: "Room", houseMakesLamp: true, pane: "@Received let lamp: Lamp"),
			lampOfDoor(testDescription: "Door’s lamp alone, with a Room that Passage holds", passage: "Room", house: "Instantiator<Room>", houseMakesLamp: false, pane: "@Received(onlyIfAvailable: true) let lamp: Lamp?"),
			lampOfDoor(testDescription: "Door’s lamp alone, with a Room that Passage opens", passage: "Instantiator<Room>", house: "Room", houseMakesLamp: false, pane: "@Received(onlyIfAvailable: true) let lamp: Lamp?"),
		]

		private static func lampOfDoor(testDescription: String, passage: String, house: String, houseMakesLamp: Bool, pane: String) -> App {
			let lamp = "@Instantiated let lamp: Lamp"
			return App(
				testDescription: testDescription,
				libraries: [
					("Feature", ["Hall"], [
						DeclaredType("Lamp", []),
						DeclaredType("Door", isLibraryType: true, [lamp, "@Instantiated let hall: any Hall"]),
					]),
					("Middle", ["Window"], [
						DeclaredType("Passage", conformance: "Hall", ["@Instantiated let room: \(passage)"]),
						DeclaredType("Room", ["@Instantiated let door: SendableInstantiator<Door>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
						DeclaredType("House", isLibraryType: true, (houseMakesLamp ? [lamp] : []) + ["@Instantiated let room: \(house)"]),
					]),
				],
				filler: DeclaredType("Pane", conformance: "Window", [pane]),
				root: "@Instantiated let house: House",
			)
		}

		/// `Room`, `Porch` and `Pole`, which fills the place of `Porch`, lead round, and `Room` opens `Gate`, whose place `Bolt` fills.
		/// `Bolt` holds the window, or the library type `Case`, whose place `Key` fills with the window in it.
		static func windowInFillBesideLoop(isBehindTwoFills: Bool) -> App {
			let window = "@Instantiated let window: any Window"
			return App(
				testDescription: "a window behind \(isBehindTwoFills ? "two fills" : "one fill")",
				libraries: [
					("Porches", ["Post", "Latch", "Lock"], [
						DeclaredType("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]),
						DeclaredType("Gate", isLibraryType: true, ["@Instantiated let latch: any Latch"]),
						DeclaredType("Case", isLibraryType: true, ["@Instantiated let lock: any Lock"]),
					]),
					("Houses", ["Window"], [
						DeclaredType("Lamp", []),
						DeclaredType("Room", ["@Instantiated let gate: Instantiator<Gate>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
						DeclaredType("Pole", conformance: "Post", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"]),
						DeclaredType("Bolt", conformance: "Latch", [isBehindTwoFills ? "@Instantiated let box: Case" : window]),
					] + (isBehindTwoFills ? [DeclaredType("Key", conformance: "Lock", [window])] : []) + [
						DeclaredType("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]),
					]),
				],
				filler: DeclaredType("Pane", conformance: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]),
				root: "@Instantiated let house: House",
			)
		}

		/// `Room` and `Hall` lead round through `Attic`, and `Page`, which fills the place of `Board`, leads back to `Hall`.
		static let withLevelPassedAlongThroughBoard = App(
			testDescription: "Board hands Page the title, and Hall leads on to Room",
			libraries: [
				("Boards", ["Row"], [
					DeclaredType("Title", []),
					DeclaredType("Board", isLibraryType: true, [title, "@Instantiated let row: any Row"]),
				]),
				("Homes", ["Mark"], [
					DeclaredType("Attic", [title, "@Instantiated let room: Room"]),
					DeclaredType("Room", [title, "@Instantiated let hall: Hall"]),
					DeclaredType("Hall", [title, "@Instantiated let mark: any Mark", "@Instantiated let round: Instantiator<Attic>", "@Instantiated let board: SendableInstantiator<Board>"]),
					DeclaredType("Page", conformance: "Row", [title, "@Instantiated let back: Hall"]),
					DeclaredType("Home", isLibraryType: true, ["@Instantiated let room: Room", "@Instantiated let title: Title"]),
				]),
			],
			filler: DeclaredType("RealMark", conformance: "Mark", [title]),
			root: "@Instantiated let home: Home",
		)

		private static let title = "@Received let title: Title"

		/// `Passage` fills the place of `Door`, which `Room` opens in a `@Sendable` function, and leads back to `Room`.
		static let withLampOutsideSendableFunction = [
			lampOutsideSendableFunction(cellars: 0, holdsRoom: true),
			lampOutsideSendableFunction(cellars: 1, holdsRoom: false),
			lampOutsideSendableFunction(cellars: 2, holdsRoom: true),
			lampOutsideSendableFunction(cellars: 0, holdsRoom: true, hasSkylight: true),
			lampOutsideSendableFunction(cellars: 2, holdsRoom: true, hasSkylight: true),
			lampOutsideSendableFunction(cellars: 1, holdsRoom: false, hasSkylight: true),
			lampOutsideSendableFunction(cellars: 0, holdsRoom: false),
		]

		/// `cellars` types between `Passage` and `Room`, whose windows hang on no value of the loop.
		static func chain(ofCellars cellars: Int) -> App {
			var app = lampOutsideSendableFunction(cellars: cellars, holdsRoom: true)
			app.filler = DeclaredType("Pane", conformance: "Window", [])
			return app
		}

		private static func lampOutsideSendableFunction(cellars: Int, holdsRoom: Bool, hasSkylight: Bool = false) -> App {
			let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let names = (0..<cellars).map { "Cellar\($0)" } + ["Room"]
			return App(
				testDescription: "\(cellars) cellars, House holds \(holdsRoom ? "Room" : "Passage")\(hasSkylight ? ", with a skylight" : "")",
				libraries: [
					("Feature", ["Hall"], [
						DeclaredType("Lamp", []),
						DeclaredType("Door", isLibraryType: true, ["@Instantiated let hall: any Hall"]),
					]),
					("Middle", ["Window"], [
						DeclaredType("Passage", conformance: "Hall", ["@Instantiated let next: \(names[0])"]),
					] + (0..<cellars).map { DeclaredType(names[$0], ["@Instantiated let next: \(names[$0 + 1])"]) } + [
						DeclaredType("Room", ["@Instantiated let door: SendableInstantiator<Door>", window] + (hasSkylight ? ["@Instantiated(onlyIfAvailable: true) let skylight: (any Window)?"] : [])),
						DeclaredType("House", isLibraryType: true, ["@Instantiated let lamp: Lamp", holdsRoom ? "@Instantiated let room: Room" : "@Instantiated let passage: Passage"]),
					]),
				],
				filler: DeclaredType("Pane", conformance: "Window", ["@Received let lamp: Lamp"]),
				root: "@Instantiated let house: House",
				hasSkylight: hasSkylight,
				holdsRoom: holdsRoom,
				lineOfHousesLamp: 17 + 5 * cellars + (hasSkylight ? 1 : 0),
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
