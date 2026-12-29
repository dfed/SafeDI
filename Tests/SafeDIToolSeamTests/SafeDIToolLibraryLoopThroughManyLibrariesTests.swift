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
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// A library whose `Room` calls several library types of another module, `Gate0`, `Gate1` and so on, each of which leaves open
/// the place that `Pole` fills. `Pole` opens `Room` again, so the loop leads through each `Gate`, in any order.
struct SafeDIToolLibraryLoopThroughManyLibrariesTests: ~Copyable {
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

	/// The `Gate`s can stand around each other in every order, and a level for each order made one more `Gate` up to ten times the
	/// work and the code. Each function of the loop is handed the level of its own library alone, and forms the others around it.
	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsWithGatesAndNotTheirOrders_whenLoopLeadsThroughThemInAnyOrder(loop: Loop, reversed: Bool) async throws {
		var looks = [Int]()
		var comparisons = [Int]()
		var codeSizes = [Int]()
		for gateCount in loop.gateCounts.prefix(2) {
			let (look, comparison, codeSize) = try await levelWorkAndCodeSize(generating: loop.app(gateCount: gateCount).modules(reversed: reversed))
			looks.append(look)
			comparisons.append(comparison)
			codeSizes.append(codeSize)
		}
		// The larger apps would never be done if each order counted.
		try #require(looks == Array(loop.looksForLevels.prefix(2)))
		try #require(codeSizes[1] < codeSizes[0] * 2)
		for gateCount in loop.gateCounts.dropFirst(2) {
			let (look, comparison, codeSize) = try await levelWorkAndCodeSize(generating: loop.app(gateCount: gateCount).modules(reversed: reversed))
			looks.append(look)
			comparisons.append(comparison)
			codeSizes.append(codeSize)
		}
		#expect(looks == loop.looksForLevels)
		#expect(comparisons == loop.keysComparedInLevels(reversed: reversed))
		// However many `Gate`s there are, one more writes about as much more code.
		let codePerGate = zip(zip(codeSizes.dropFirst(), codeSizes), zip(loop.gateCounts.dropFirst(), loop.gateCounts)).map { sizes, counts in
			(sizes.0 - sizes.1) / (counts.0 - counts.1)
		}
		#expect(try #require(codePerGate.max()) < codePerGate[0] + codePerGate[0] / 4)
	}

	/// Whether a `Gate`’s level is asked for in several orders is found while the levels are handed on, one after the other. Which
	/// of them comes first follows the order in which `Room` lists the `Gate`s.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksAsOftenAndWritesAsMuchCode_whenRoomListsFourGatesInAnyOrder() async throws {
		let orders = [0, 1, 2, 3].reduce(into: [[Int]()]) { orders, gate in
			orders = orders.flatMap { order in
				(0...order.count).map { position in Array(order[..<position]) + [gate] + Array(order[position...]) }
			}
		}
		try #require(Set(orders).count == 24)
		var looks = [Int]()
		var codeSizes = [Int]()
		for order in orders {
			let (look, _, codeSize) = try await levelWorkAndCodeSize(generating: Loop.heldInEveryWay.app(gatesInOrder: order).modules(reversed: false))
			looks.append(look)
			codeSizes.append(codeSize)
		}
		#expect(looks == Array(repeating: Loop.heldInEveryWay.looksForLevels[0], count: 24))
		// Of several functions of one name, the later ones end in a number, and which of them come later follows the order. So an
		// order writes at most one character more than another.
		#expect(try #require(codeSizes.max()) - #require(codeSizes.min()) <= 1)
	}

	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLoopLeadsThroughSeveralLibraries(loop: Loop, reversed: Bool) async throws {
		let app = loop.app(gateCount: loop.gateCountComparedWithOneModule)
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

	/// Two of the `Gate`s are forwarded a number, so `Room` opens them with a value of its own in each round.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenGatesOnTheLoopAreForwardedNumbers(mayPlaceStayOpen: Bool, reversed: Bool) async throws {
		let app = Self.appWithGatesForwardedNumbers(mayPlaceStayOpen: mayPlaceStayOpen)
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

	/// `Room` holds a `Gate` and a `Door` in an `Instantiator` and one of each in a `SendableInstantiator`, and `Pole` fills the place of
	/// both libraries. A call was handed one library’s level where it takes the other’s, which Swift refused.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenOneTypeFillsPlacesOfTwoLibrariesHeldInBothBuilders(reversed: Bool) async throws {
		let app = Self.appWithTwoLibrariesHeldInBothBuilders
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

	/// `Loft` opens `Kitchen` again, both itself and through the `Workshop` it holds, and `Entry` leaves the window of both ways open.
	/// The `Kitchen` of `Workshop` is asked for a second level of `Loft` around the same innermost one, which a loop with one library
	/// type around it hands on only at the end. Without it, that call is handed `nil` where it takes a level, which Swift refuses.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLoopIsReachedAgainThroughLazyLibraryValue(reversed: Bool) async throws {
		let app = Self.appReachingLoopThroughLazyValue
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

	private static var appReachingLoopThroughLazyValue: LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let kitchen = "@Instantiated(fulfilledByType: \"Kitchen\") let kitchen: SendableErasedInstantiator<(), any Way>"
		var app = LibraryOwnTreeApp(name: "loop-reached-again-through-a-lazy-library-value", text: """
		// module: Base package: shop
		public protocol Way: AnyObject, Sendable {}
		public protocol Arch: AnyObject, Sendable {}
		public protocol Latch: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		// module: Kitchens package: shop
		import Base
		\(type.type("Kitchen", isLibraryType: true, conformance: "Way", fulfilling: "(any Way)", ["@Instantiated(fulfilledByType: \"Loft\") let loft: ErasedInstantiator<Int, any Arch>"]))
		// module: Lofts package: shop
		import Base
		import Kitchens
		\(type.type("Loft", isLibraryType: true, conformance: "Arch", fulfilling: "(any Arch)", [
			kitchen,
			"@Instantiated let latch: LazilyInstantiated<any Latch>",
			"@Forwarded let number: Int",
			"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
		]))
		// module: Workshops package: shop
		import Base
		import Kitchens
		\(type.type("Workshop", isLibraryType: true, conformance: "Latch", fulfilling: "(any Latch)", [kitchen]))
		// module: Entries package: shop
		import Base
		import Kitchens
		import Lofts
		import Workshops
		\(type.type("Entry", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Kitchen\") let kitchen: ErasedInstantiator<(), any Way>"]))
		// module: App package: shop
		import Base
		import Entries
		import Kitchens
		import Lofts
		import Workshops
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let entry: Entry"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		// Each round is opened with a number of its own, once through the loft and once through its workshop.
		app.openedValues = """
		{
			let first = (Root().entry.kitchen.instantiate() as! Kitchen).loft.instantiate(1) as! Loft
			let second = (first.kitchen.instantiate() as! Kitchen).loft.instantiate(2) as! Loft
			let third = ((second.latch.instance as! Workshop).kitchen.instantiate() as! Kitchen).loft.instantiate(3) as! Loft
			let fourth = ((third.latch.instance as! Workshop).kitchen.instantiate() as! Kitchen).loft.instantiate(4) as! Loft
			return [first, second, third, fourth].map { "\\($0.number) \\($0.window is Pane)" }
		}()
		"""
		return app
	}

	private static func appWithGatesForwardedNumbers(mayPlaceStayOpen: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let room = "@Instantiated let room: Instantiator<Room>"
		let post = mayPlaceStayOpen ? "@Instantiated(onlyIfAvailable: true) let post: (any Post)?" : "@Instantiated let post: any Post"
		let shed = "@Instantiated let shed: Shed"
		let number = "@Forwarded let number: Int"
		return LibraryOwnTreeApp(name: "loop-through-libraries-forwarded-numbers", text: """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(type.type("Shed", isLibraryType: true, [post]))
		\(type.type("Gate0", isLibraryType: true, [number, shed]))
		\(type.type("Gate1", isLibraryType: true, [number, shed]))
		\(type.type("Gate2", isLibraryType: true, [shed]))
		// module: Houses package: shop
		import Porches
		public protocol Window: Sendable {}
		\(type.type("Room", [
			"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
			"@Instantiated let gate0: SendableInstantiator<Gate0>",
			"@Instantiated let gate1: Instantiator<Gate1>",
			"@Instantiated let gate2: Gate2",
		]))
		\(type.type("Pole", conformance: "Post", fulfilling: "Post", [room]))
		\(type.type("House", isLibraryType: true, [room]))
		// module: App package: shop
		import Houses
		import Porches
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static var appWithTwoLibrariesHeldInBothBuilders: LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let room = "@Instantiated let room: Instantiator<Room>"
		return LibraryOwnTreeApp(name: "loop-through-two-libraries-with-one-filler", text: """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
		\(type.type("Gate0", isLibraryType: true, ["@Instantiated let shed: Shed"]))
		\(type.type("Gate1", isLibraryType: true, ["@Instantiated let shed: Shed"]))
		// module: Fences package: shop
		public protocol Bolt: Sendable {}
		\(type.type("Barn", isLibraryType: true, ["@Instantiated let bolt: any Bolt"]))
		\(type.type("Door0", isLibraryType: true, ["@Instantiated let barn: Barn"]))
		\(type.type("Door1", isLibraryType: true, ["@Instantiated let barn: Barn"]))
		// module: Houses package: shop
		import Fences
		import Porches
		public protocol Window: Sendable {}
		\(type.type("Room", [
			"@Instantiated let door1: Instantiator<Door1>",
			"@Instantiated let door0: SendableInstantiator<Door0>",
			"@Instantiated let gate1: SendableInstantiator<Gate1>",
			"@Instantiated let gate0: Instantiator<Gate0>",
			"@Instantiated(onlyIfAvailable: true) let window: (any Window)?",
		]))
		\(type.type("Pole", conformance: "Post, Bolt", fulfilling: "Post.self, Bolt", [room]))
		\(type.type("House", isLibraryType: true, [room]))
		// module: App package: shop
		import Fences
		import Houses
		import Porches
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// The levels that `Room` forms at a call are the call’s own, so an actor on the loop takes them too.
	@Test(arguments: LoopOfActors.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLibrariesOnLoopAreActors(loop: LoopOfActors, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: loop.app.name,
			modules: loop.app.modules(reversed: reversed),
			oneModule: loop.app.oneModule(reversed: reversed),
			probe: loop.app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	enum LoopOfActors: CaseIterable, CustomTestStringConvertible {
		/// `Room` holds one of two actors directly and `Hall`, which `Pole` opens, builds it in a `SendableInstantiator` beside `Room`.
		case throughHall
		/// `Room` holds four actors in builders and directly, and `Pole` opens it.
		case throughOneRoom

		var testDescription: String {
			switch self {
			case .throughHall: "Hall builds an actor beside Room"
			case .throughOneRoom: "Room holds four actors"
			}
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let room = "@Instantiated let room: Instantiator<Room>"
			let gateCount: Int
			let types: [String]
			switch self {
			case .throughHall:
				gateCount = 2
				types = [
					type.type("Room", ["@Instantiated let gate1: SendableInstantiator<Gate1>", "@Instantiated let gate0: Gate0", window]),
					type.type("Hall", [room, "@Instantiated let side: SendableInstantiator<Gate0>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let hall: Instantiator<Hall>"]),
				]
			case .throughOneRoom:
				gateCount = 4
				types = [
					type.type("Room", [window, "@Instantiated let gate3: Instantiator<Gate3>", "@Instantiated let gate2: SendableInstantiator<Gate2>", "@Instantiated let gate1: Gate1", "@Instantiated let gate0: Instantiator<Gate0>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
				]
			}
			let gates = (0..<gateCount).map {
				type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let shed: Shed"])
					.replacingOccurrences(of: "final class Gate\($0): Instantiable, @unchecked Sendable", with: "actor Gate\($0): Instantiable")
			}
			// Swift 6 refuses to send a level that others could read, in one module's code too.
			var app = LibraryOwnTreeApp(name: "loop-through-libraries-that-are-actors", text: """
			// module: Porches package: shop
			public protocol Post: AnyObject {}
			\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
			\(gates.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: AnyObject {}
			\(types.joined(separator: "\n"))
			\(type.type("House", isLibraryType: true, [room]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			app.swiftLanguageMode = "5"
			return app
		}
	}

	// MARK: Loop

	enum Loop: CaseIterable, CustomTestStringConvertible {
		/// Only the reading of the bodies that finds the levels a root lacks met the levels of every order.
		case throughOneRoom
		/// `House` opens the loop behind a type that opens nothing else.
		case behindLobby
		/// `Pole` opens `Attic` too, which calls the `Gate`s but is no type that `House` opens. The bodies that are written met the
		/// levels of every order, one more on each lap that passes `Attic` and not `Room`.
		case throughRoomAndAttic
		/// `Room` holds the `Gate`s in an `Instantiator`, in a `SendableInstantiator` and directly, in turn. No root lacks a level
		/// then, and each order of the `Gate`s was a parameter of each function.
		case heldInEveryWay
		/// `Shed` leaves two places open, `Pole` fills both, and `Room` holds one of the `Gate`s in a `SendableInstantiator`. A fourth
		/// `Gate` kept `generate` from ending.
		case throughTwoPlacesWithOneSendableBuilder
		/// The same with the `Gate`s of two libraries, whose places are filled by a type each.
		case ofTwoLibrariesHeldInEveryWay
		/// `Shed` calls `Latch`, which leaves a place open too, and what fills that opens `Room` as well.
		case throughPlaceBesidePlace
		/// Each `Gate` builds `Barn`, which builds `Shed`, and both leave a place open. What fills `Shed`’s opens `Barn` beside
		/// `Room`, so the loop leads into the libraries at two of them. Three `Gate`s held in each way kept `generate` from ending.
		case throughLibraryInsideLibrary
		/// Each `Gate` builds `Yard`, which builds `Barn`, which leaves a place open and builds `Shed`, which leaves one open too.
		/// Three `Gate`s held in each way kept `generate` busy for more than half a minute.
		case throughLibrariesInsideLibraries

		var testDescription: String {
			switch self {
			case .throughOneRoom: "House and Pole open Room"
			case .behindLobby: "House opens Room behind Lobby"
			case .throughRoomAndAttic: "Pole opens Attic too, which House doesn’t"
			case .heldInEveryWay: "Room holds the gates in builders and directly"
			case .throughTwoPlacesWithOneSendableBuilder: "Shed leaves two places open and Room holds one gate in a Sendable builder"
			case .ofTwoLibrariesHeldInEveryWay: "Room holds the gates of two libraries in builders and directly"
			case .throughPlaceBesidePlace: "Shed leaves a place open and calls Latch, which leaves one open too"
			case .throughLibraryInsideLibrary: "Barn calls Shed, and what fills Shed’s place opens Barn too"
			case .throughLibrariesInsideLibraries: "Yard calls Barn, which calls Shed, and Barn and Shed leave a place open each"
			}
		}

		var gateCountComparedWithOneModule: Int {
			switch self {
			// Two `Gate`s held in each way.
			case .heldInEveryWay: 6
			// A `Gate` and a `Door` in each of two ways: the walk through more of them takes minutes.
			case .ofTwoLibrariesHeldInEveryWay: 2
			case .throughOneRoom, .behindLobby, .throughRoomAndAttic, .throughTwoPlacesWithOneSendableBuilder, .throughPlaceBesidePlace, .throughLibraryInsideLibrary, .throughLibrariesInsideLibraries: 3
			}
		}

		var gateCounts: [Int] {
			switch self {
			case .throughOneRoom: [4, 6, 8, 16]
			case .behindLobby, .throughRoomAndAttic, .heldInEveryWay, .throughTwoPlacesWithOneSendableBuilder, .ofTwoLibrariesHeldInEveryWay, .throughPlaceBesidePlace, .throughLibraryInsideLibrary, .throughLibrariesInsideLibraries: [4, 6, 8, 10]
			}
		}

		/// How often `generate` looks for the levels with each of `gateCounts`, whatever the order of the properties.
		var looksForLevels: [Int] {
			switch self {
			case .throughOneRoom: [22, 30, 38, 70]
			case .behindLobby: [25, 33, 41, 49]
			case .throughRoomAndAttic: [82, 114, 146, 178]
			case .heldInEveryWay: [74, 102, 130, 158]
			case .throughTwoPlacesWithOneSendableBuilder: [82, 114, 146, 178]
			case .ofTwoLibrariesHeldInEveryWay: [142, 198, 254, 310]
			case .throughPlaceBesidePlace: [29, 39, 49, 59]
			case .throughLibraryInsideLibrary: [110, 142, 174, 206]
			case .throughLibrariesInsideLibraries: [94, 126, 158, 190]
			}
		}

		/// How many keys of levels `generate` compares with each of `gateCounts`.
		func keysComparedInLevels(reversed: Bool) -> [Int] {
			switch self {
			case .throughOneRoom: [40, 56, 72, 136]
			case .behindLobby: [42, 58, 74, 90]
			case .throughRoomAndAttic: [118, 170, 222, 274]
			case .heldInEveryWay: [104, 144, 184, 232]
			case .throughTwoPlacesWithOneSendableBuilder: [172, 252, 332, 412]
			case .ofTwoLibrariesHeldInEveryWay: [216, 296, 376, 472]
			// Which of the two kinds of place is met first decides how often one level is looked at again.
			case .throughPlaceBesidePlace: reversed ? [76, 104, 132, 160] : [74, 102, 130, 158]
			case .throughLibraryInsideLibrary: reversed ? [216, 280, 344, 424] : [220, 284, 348, 428]
			case .throughLibrariesInsideLibraries: [212, 276, 340, 420]
			}
		}

		func app(gateCount: Int) -> LibraryOwnTreeApp {
			app(gatesInOrder: Array(0..<gateCount))
		}

		func app(gatesInOrder: [Int]) -> LibraryOwnTreeApp {
			let gateCount = gatesInOrder.count
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let gates = gatesInOrder.map { "@Instantiated let gate\($0): Instantiator<Gate\($0)>" }
			let gatesHeldInEveryWay = gatesInOrder.map { gate in
				"@Instantiated let gate\(gate): \(["Instantiator<Gate\(gate)>", "SendableInstantiator<Gate\(gate)>", "Gate\(gate)"][gate % 3])"
			}
			let room = "@Instantiated let room: Instantiator<Room>"
			let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			var libraries = (0..<gateCount).map { type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let shed: Shed"]) }
			var shed = ["@Instantiated let post: any Post"]
			var types: [String]
			switch self {
			case .throughOneRoom:
				types = [
					type.type("Room", [window] + gates),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .behindLobby:
				types = [
					type.type("Room", [window] + gates),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("Lobby", [room]),
					type.type("House", isLibraryType: true, ["@Instantiated let lobby: Lobby"]),
				]
			case .throughRoomAndAttic:
				types = [
					type.type("Room", [window] + gates),
					type.type("Attic", ["@Instantiated(onlyIfAvailable: true) let skylight: (any Skylight)?"] + gates),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room, "@Instantiated let attic: Instantiator<Attic>"]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .heldInEveryWay:
				types = [
					type.type("Room", [window] + gatesHeldInEveryWay),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .throughTwoPlacesWithOneSendableBuilder:
				shed.append("@Instantiated let bolt: any Bolt")
				types = [
					type.type("Room", [window, "@Instantiated let gate0: SendableInstantiator<Gate0>"] + gates.dropFirst()),
					type.type("Pole", conformance: "Post, Bolt", fulfilling: "Post.self, Bolt", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .ofTwoLibrariesHeldInEveryWay:
				libraries.append(type.type("Barn", isLibraryType: true, ["@Instantiated let bolt: any Bolt"]))
				libraries += (0..<gateCount).map { type.type("Door\($0)", isLibraryType: true, ["@Instantiated let barn: Barn"]) }
				types = [
					type.type("Room", [window] + gatesHeldInEveryWay + gatesHeldInEveryWay.map {
						$0.replacingOccurrences(of: "gate", with: "door").replacingOccurrences(of: "Gate", with: "Door")
					}),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .throughPlaceBesidePlace:
				libraries.append(type.type("Latch", isLibraryType: true, ["@Instantiated let bolt: any Bolt"]))
				shed.append("@Instantiated let latch: Latch")
				types = [
					type.type("Room", [window] + gates),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .throughLibraryInsideLibrary:
				shed = ["@Instantiated(onlyIfAvailable: true) let post: (any Post)?"]
				libraries = [type.type("Barn", isLibraryType: true, ["@Instantiated let shed: Shed", "@Instantiated let bolt: any Bolt"])]
					+ (0..<gateCount).map { type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let barn: Barn"]) }
				types = [
					type.type("Room", [window] + gatesHeldInEveryWay),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let barn: Instantiator<Barn>", room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			case .throughLibrariesInsideLibraries:
				libraries = [
					type.type("Barn", isLibraryType: true, ["@Instantiated let shed: Shed", "@Instantiated let bolt: any Bolt"]),
					type.type("Yard", isLibraryType: true, ["@Instantiated let barn: Barn"]),
				] + (0..<gateCount).map { type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let yard: Yard"]) }
				types = [
					type.type("Room", [window] + gatesHeldInEveryWay),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
					type.type("House", isLibraryType: true, [room]),
				]
			}
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Bolt: Sendable {}
			\(type.type("Shed", isLibraryType: true, shed))
			\(libraries.joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			public protocol Skylight: Sendable {}
			\(types.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Dome", conformance: "Skylight", fulfilling: "Skylight", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-many-libraries", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How often `generate` looks, in all modules, for the level that a library has where it fills another’s place, how many keys
	/// of levels it compares to tell the levels asked for apart, and how many bytes of code it writes.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func levelWorkAndCodeSize(generating modules: [ModuleFixture]) async throws -> (looks: Int, comparisons: Int, codeSize: Int) {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		let output = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
		}
		return (
			looks: work.recorded.lazy.filter { $0.step == .findingMembersOfFillersLevels }.map(\.elementCount).reduce(0, +),
			comparisons: work.recorded.lazy.filter { $0.step == .comparingLevelsAskedFor }.map(\.elementCount).reduce(0, +),
			codeSize: output.modules.values.lazy.flatMap(\.generatedFiles.values).map(\.utf8.count).reduce(0, +),
		)
	}
}
