// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// `House`, a library type, leads to one place on several ways, of which some come round a loop through what fills another
/// library type’s place. What the loop does to the place holds whichever way `House` declares first.
struct SafeDIToolLibraryPlaceOnSeveralWaysTests: ~Copyable {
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

	/// `House` builds a `Shed`, which holds the place, and a `Yard`, whose `Door` leads back to it. A `Yard` builds a `Shed` too,
	/// so `Pane` would read the lamp that stands above the first `Yard` in every later one, though each `Door` makes its own.
	@Test(arguments: MakerOfOlderLamp.allCases.flatMap { maker in [false, true].map { (maker: maker, windowIsOptional: $0) } }, [false, true])
	mutating func generate_throwsUnfulfillable_whenHouseLeadsToThePlaceBesideTheLoopThatMakesTheValueAnew(app: (maker: MakerOfOlderLamp, windowIsOptional: Bool), reversed: Bool) async {
		let modules = Self.lampApp(maker: app.maker, windowIsOptional: app.windowIsOptional, paneReadsLamp: true).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp`, which `Door` declares between where `House` instantiates `yard: Yard` and where `Door` instantiates it again. Inline, the `Yard` built again receives `Door`’s `lamp`, but SafeDI hands the builder for `Shed`’s \(app.windowIsOptional ? "`window: (any Window)?` (`window` of `windowOptionalBuilder`)" : "`window: any Window` (`window` of `windowBuilder`)") the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Doors"]!["Doors.swift"]):\(reversed ? 11 : 12):2: note: `Door` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: MakerOfOlderLamp.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenHouseLeadsToThePlaceBesideTheLoopAndTheFillReadsNothing(maker: MakerOfOlderLamp, reversed: Bool) async throws {
		try await compareWithOneModule(Self.lampApp(maker: maker, windowIsOptional: false, paneReadsLamp: false), reversed: reversed)
	}

	/// A loop through a `Sendable` builder comes back to these places with no level that a `@Sendable` function can read.
	@Test(arguments: TwoLoops.leavingPlaceNil, [false, true])
	mutating func generate_throwsLeftNilOnCycleReentry_whenAWayRoundHasNoLevelForAFilledPlace(loops: TwoLoops, reversed: Bool) async {
		let modules = loops.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			loops.errors.map { "\(fixtures["App"]!["App.swift"]):\($0)" }.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each round of these loops hands on a level that leads to the place, its own or one of an earlier round.
	@Test(arguments: TwoLoops.handingEveryRoundItsPlace, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenEachWayRoundHasALevelForIt(loops: TwoLoops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// `House` opens the place’s loop at `Yard`, and once more through `Porch`, of the smaller loop inside it.
	@Test(arguments: HoldsWindow.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenHouseOpensTheLoopAtTwoTypes(window: HoldsWindow, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopOpenedAtTwoTypes(window: window), reversed: reversed)
	}

	/// `Passage` stands in `House` beside the loop too, where no `Shed` has made a lamp. Every later `Pane` reads its round’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenPassageStandsInAndBesideTheLoop(reversed: Bool) async throws {
		try await compareWithOneModule(Self.passageInAndBesideTheLoop, reversed: reversed)
	}

	/// `Ring1` reads the level that a `@Sendable` function made, which can’t take the title of the `Ring2` around it. `RealMark`
	/// would get no title though one is there, so `Home` is refused, whether `RealMark` needs the title or not.
	@Test(arguments: [false, true], [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenTheLevelInHandTakesFewerValuesThanTheLoopMakes(titleIsRequired: Bool, reversed: Bool) async {
		let modules = Self.ringApp(titleIsRequired: titleIsRequired).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Home", diagnostics: { fixtures in
			"""
			\(fixtures["Home"]!["Home.swift"]):\(reversed ? 15 : 12):2: error: SafeDI cannot hand every `Ring1` in `Home`’s dependency tree what the caller of `Home` builds for `mark: any Mark`: the tree builds `Ring1` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Mark` in module `Home` or a module it lists among its SafeDI dependencies, so `Home`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Passage` reads the level that `Attic`’s `@Sendable` function made, which can’t take the `sign` of `Room`. No type of the
	/// library receives a `sign`, so the library isn’t refused for a value that `Pane` doesn’t read either.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenNoTypeOfTheLibraryReceivesTheValueThatTheLevelInHandLacks(reversed: Bool) async throws {
		try await compareWithOneModule(Self.valueNobodyReceives, reversed: reversed)
	}

	/// `House` leads to the loop of `Shed` and `Nook` twice, once through the loop of `Door`. `Nook` is handed the level of the
	/// `Shed` around it, since a level that it made itself would leave out the lamp of the `Shed` that it builds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsOwnRound_whenALevelMadeOnTheWayRoundWouldLeaveItOut(reversed: Bool) async throws {
		try await compareWithOneModule(Self.lampInTheInnerLoop, reversed: reversed)
	}

	// MARK: Apps

	enum MakerOfOlderLamp: String, CaseIterable, CustomTestStringConvertible {
		case root
		case house

		var testDescription: String {
			rawValue
		}
	}

	private static func lampApp(maker: MakerOfOlderLamp, windowIsOptional: Bool, paneReadsLamp: Bool) -> LibraryOwnTreeApp {
		let lamp = "@Instantiated public let lamp: Lamp"
		let text = """
		// module: Doors package: Port
		public protocol Hall: Sendable {}
		public protocol Window: Sendable {}
		\(type("Lamp", "", []))
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall", lamp]))
		// module: Houses package: Port
		import Doors
		\(type("Yard", "", ["@Instantiated public let door: Instantiator<Door>", "@Instantiated public let shed: Shed"]))
		\(type("Shed", "", [windowIsOptional ? "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?" : "@Instantiated public let window: any Window"]))
		\(type("Passage", "fulfillingAdditionalTypes: [(any Hall).self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let shed: Shed", "@Instantiated public let yard: Yard"] + (maker == .house ? [lamp] : [])))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [(any Window).self]", conformance: "Window", paneReadsLamp ? ["@Received public let lamp: Lamp"] : []))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"] + (maker == .root ? [lamp] : [])))
		"""
		return LibraryOwnTreeApp(name: "place-beside-loop-\(maker.rawValue)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	enum HoldsWindow: String, CaseIterable, CustomTestStringConvertible {
		case required = "@Instantiated public let window: any Window"
		case lazy = "@Instantiated(fulfilledByType: \"Pane\") public let window: LazilyInstantiated<any Window>"
		case onlyIfAvailable = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"

		var testDescription: String {
			String(describing: self)
		}
	}

	private static func loopOpenedAtTwoTypes(window: HoldsWindow) -> LibraryOwnTreeApp {
		let text = """
		// module: Doors package: Port
		public protocol Hall: AnyObject, Sendable {}
		\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Houses package: Port
		import Doors
		public protocol Window: AnyObject, Sendable {}
		\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let attic: Attic"]))
		\(type("Attic", "", ["@Instantiated public let porchBuilder: Instantiator<Porch>", "@Instantiated public let yard: Yard"]))
		\(type("Porch", "", ["@Instantiated public let attic: Attic"]))
		\(type("Yard", "", [window.rawValue, "@Instantiated public let doorBuilder: Instantiator<Door>"]))
		\(type("House", "generateDependencyTree: true", ["@Instantiated public let yard: Yard", "@Instantiated public let porch: Porch"]))
		// module: App package: Port
		import Doors
		import Houses
		\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", []))
		\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
		"""
		return LibraryOwnTreeApp(name: "loop-opened-at-two-types-\(window)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let passageInAndBesideTheLoop = LibraryOwnTreeApp(name: "passage-in-and-beside-the-loop", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
	\(type("Yard", "", ["@Instantiated public let shed: Shed", "@Instantiated public let window: any Window"]))
	\(type("Shed", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let shed: Shed", "@Instantiated public let passage: Passage"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received(onlyIfAvailable: true) public let lamp: Lamp?"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let valueNobodyReceives = LibraryOwnTreeApp(name: "value-nobody-receives", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	public protocol Sign: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let room: Room", "@Instantiated public let attic: Attic", "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"]))
	\(type("Room", "", ["@Instantiated public let doorBuilder: Instantiator<Door>", "@Instantiated(onlyIfAvailable: true) public let sign: (any Sign)?"]))
	\(type("Attic", "", ["@Instantiated public let doorBuilder: SendableInstantiator<Door>"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let passage: Passage"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", []))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static let lampInTheInnerLoop = LibraryOwnTreeApp(name: "lamp-in-the-inner-loop", text: """
	// module: Doors package: Port
	public protocol Hall: AnyObject, Sendable {}
	\(type("Lamp", "", []))
	\(type("Door", "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
	// module: Houses package: Port
	import Doors
	public protocol Window: AnyObject, Sendable {}
	\(type("Passage", "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
	\(type("Yard", "", ["@Instantiated public let shed: Shed", "@Instantiated public let doorBuilder: Instantiator<Door>"]))
	\(type("Shed", "", ["@Instantiated public let lamp: Lamp", "@Instantiated public let nookBuilder: Instantiator<Nook>"]))
	\(type("Nook", "", ["@Instantiated public let shed: Shed", "@Instantiated public let window: any Window"]))
	\(type("House", "generateDependencyTree: true", ["@Instantiated public let lamp: Lamp", "@Instantiated public let yard: Yard", "@Instantiated public let shed: Shed"]))
	// module: App package: Port
	import Doors
	import Houses
	\(type("Pane", "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", ["@Received public let lamp: Lamp"]))
	\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
	""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)

	private static func ringApp(titleIsRequired: Bool) -> LibraryOwnTreeApp {
		let title = "@Received public let title: Title"
		let text = """
		// module: Core package: Port
		public protocol Mark: Sendable {}
		public protocol Row: Sendable {}
		\(type("Title", "", []))
		\(type("Board", "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		// module: Home package: Port
		import Core
		\(type("Ring0", "", [title, "@Instantiated public let next: LazilyInstantiated<Ring1>", "@Instantiated public let open: LazilyInstantiated<Ring2>"]))
		\(type("Ring1", "", ["@Instantiated public let mark: any Mark", title, "@Instantiated public let next: LazilyInstantiated<Ring2>", "@Instantiated public let board: Instantiator<Board>"]))
		\(type("Ring2", "", ["@Instantiated public let title: Title", "@Instantiated public let round: SendableInstantiator<Ring0>"]))
		\(type("Page", "fulfillingAdditionalTypes: [(any Row).self]", conformance: "Row", [title, "@Instantiated public let back: LazilyInstantiated<Ring0>"]))
		\(type("Home", "generateDependencyTree: true", ["@Instantiated public let ring: SendableInstantiator<Ring2>", "@Instantiated public let title: Title"]))
		// module: App package: Port
		import Core
		import Home
		\(type("RealMark", "fulfillingAdditionalTypes: [(any Mark).self]", conformance: "Mark", [titleIsRequired ? title : "@Received(onlyIfAvailable: true) public let title: Title?"]))
		\(type("Main", "isRoot: true", ["@Instantiated public let home: Home"]))
		"""
		return LibraryOwnTreeApp(name: "ring-\(titleIsRequired)", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Loops through the library types `Door1` and `Door2`, whose places `Passage1` and `Passage2` of `House`’s module fill.
	struct TwoLoops: CustomTestStringConvertible {
		let name: String
		/// How each `Door` holds its `Hall`.
		let halls: [String]
		/// What `House` builds.
		let entry: String
		/// The properties of `House`’s other types.
		let types: [(name: String, properties: [String])]
		/// The windows that the app has a type for.
		let filled: [Int]
		/// The errors at the app’s types, each from its line on.
		var errors = [String]()

		var testDescription: String {
			name
		}

		static let leavingPlaceNil = [
			TwoLoops(
				name: "the place’s two builders",
				halls: ["", "LazilyInstantiated"],
				entry: "Passage2",
				types: [
					("Passage1", ["window1", "attic: Attic"]),
					("Passage2", ["room: Room"]),
					("Room", ["door1: SendableLazilyInstantiated<Door1>", "door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Attic", ["window1", "door1: SendableInstantiator<Door1>"]),
				],
				filled: [1],
				errors: ["3:1: error: SafeDI cannot call the builders for `Attic`’s `window1: (any Window1)?` (`window1` of `window1OptionalBuilder`) and `Attic`’s `window1: (any Window1)?` (`window1` of `window1OptionalSendableBuilder`) everywhere: a cycle builds `Passage2` again inside a `@Sendable` function, which cannot read them, so its value, `Pane1`, would be `nil` there. Declare an @Instantiable type that fulfills `Window1` in module `Houses` or a module it lists among its SafeDI dependencies."],
			),
			TwoLoops(
				name: "the place stands beneath a `Sendable` and a plain door",
				halls: ["", ""],
				entry: "Room",
				types: [
					("Passage1", ["room: Room"]),
					("Passage2", ["room: Room", "window1"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: Instantiator<Door2>"]),
					("Attic", ["window1"]),
				],
				filled: [1],
				errors: ["3:1: error: SafeDI cannot call the builder for `Passage2`’s `window1: (any Window1)?` (`window1` of `window1OptionalBuilder`) everywhere: a cycle builds `Room` again inside a `@Sendable` function, which cannot read it, so its value, `Pane1`, would be `nil` there. Declare an @Instantiable type that fulfills `Window1` in module `Houses` or a module it lists among its SafeDI dependencies."],
			),
			TwoLoops(
				name: "two types hold the place",
				halls: ["LazilyInstantiated", ""],
				entry: "Room",
				types: [
					("Passage1", ["room: Room", "window1"]),
					("Passage2", ["attic: Attic", "room: Room", "window2"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: Instantiator<Door2>"]),
					("Attic", ["door1: SendableInstantiator<Door1>", "window2"]),
				],
				filled: [1, 2],
				errors: ["8:1: error: SafeDI cannot call the builder for `Attic`’s `window2: (any Window2)?` (`window2` of `window2OptionalBuilder`) and `Passage2`’s `window2: (any Window2)?` (`window2` of `window2OptionalBuilder`) everywhere: a cycle builds `Room` again inside a `@Sendable` function, which cannot read it, so its value, `Pane2`, would be `nil` there. Declare an @Instantiable type that fulfills `Window2` in module `Houses` or a module it lists among its SafeDI dependencies."],
			),
			TwoLoops(
				name: "one way round of two has no level",
				halls: ["", ""],
				entry: "Room",
				types: [
					("Passage1", ["door2: Instantiator<Door2>", "room: Room", "attic: Attic"]),
					("Passage2", ["attic: Attic"]),
					("Room", ["door2: Instantiator<Door2>"]),
					("Attic", ["door1: SendableInstantiator<Door1>", "window1"]),
				],
				filled: [1],
				errors: ["3:1: error: SafeDI cannot call the builder for `Attic`’s `window1: (any Window1)?` (`window1` of `window1OptionalSendableBuilder`) everywhere: a cycle builds `Attic` again inside a `@Sendable` function, which cannot read it, so its value, `Pane1`, would be `nil` there. Declare an @Instantiable type that fulfills `Window1` in module `Houses` or a module it lists among its SafeDI dependencies."],
			),
		]

		static let handingEveryRoundItsPlace = [
			TwoLoops(
				name: "a later round hands on the level of the first",
				halls: ["", "SendableLazilyInstantiated"],
				entry: "Passage1",
				types: [
					("Passage1", ["room: Room"]),
					("Passage2", ["window1", "window2", "door1: SendableInstantiator<Door1>", "room: Room", "attic: Attic"]),
					("Room", ["window1", "door2: Instantiator<Door2>", "attic: Attic"]),
					("Attic", ["door2: SendableInstantiator<Door2>"]),
				],
				filled: [2],
			),
			TwoLoops(
				name: "a lazy door between two `Sendable` ones",
				halls: ["", "SendableLazilyInstantiated"],
				entry: "Room",
				types: [
					("Passage1", ["room: Room", "window1"]),
					("Passage2", ["door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Room", ["door2: SendableInstantiator<Door2>", "window2"]),
					("Attic", ["door1: LazilyInstantiated<Door1>"]),
				],
				filled: [1],
			),
			TwoLoops(
				name: "two `Sendable` doors in one type",
				halls: ["LazilyInstantiated", "SendableLazilyInstantiated"],
				entry: "Room",
				types: [
					("Passage1", ["attic: Attic", "room: Room"]),
					("Passage2", ["room: Room", "window1"]),
					("Room", ["door1: SendableInstantiator<Door1>", "door2: SendableInstantiator<Door2>", "attic: Attic"]),
					("Attic", ["door2: SendableInstantiator<Door2>"]),
				],
				filled: [1],
			),
		]

		var app: LibraryOwnTreeApp {
			let doors = halls.enumerated().map { index, hall in
				let hallProtocol = "Hall\(index + 1)"
				return """
				public protocol \(hallProtocol): AnyObject, Sendable {}
				\(type("Door\(index + 1)", "generateDependencyTree: true", ["@Instantiated public let hall: \(hall.isEmpty ? "any \(hallProtocol)" : "\(hall)<any \(hallProtocol)>")"]))
				"""
			}
			let houses = types.map { name, properties in
				let declarations = properties.map { property in
					if property.hasPrefix("window") {
						"@Instantiated(onlyIfAvailable: true) public let \(property): (any W\(property.dropFirst()))?"
					} else {
						"@Instantiated public let \(property)"
					}
				}
				let hall = name.hasPrefix("Passage") ? "Hall\(name.suffix(1))" : nil
				return type(name, hall.map { "fulfillingAdditionalTypes: [\($0).self]" } ?? "", conformance: hall, declarations)
			}
			let panes = filled.map { type("Pane\($0)", "fulfillingAdditionalTypes: [Window\($0).self]", conformance: "Window\($0)", []) }
			let text = """
			// module: Doors package: Port
			\(doors.joined(separator: "\n"))
			// module: Houses package: Port
			import Doors
			public protocol Window1: AnyObject, Sendable {}
			public protocol Window2: AnyObject, Sendable {}
			\(houses.joined(separator: "\n"))
			\(type("House", "generateDependencyTree: true", ["@Instantiated public let \(entry.lowercased()): \(entry)"]))
			// module: App package: Port
			import Doors
			import Houses
			\(panes.joined(separator: "\n"))
			\(type("Root", "isRoot: true", ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		// Three rounds tell a level that is handed on from the one that it was made with.
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, _ arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
