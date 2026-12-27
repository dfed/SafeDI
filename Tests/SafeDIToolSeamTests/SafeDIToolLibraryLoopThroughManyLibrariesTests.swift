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

		var testDescription: String {
			switch self {
			case .throughOneRoom: "House and Pole open Room"
			case .behindLobby: "House opens Room behind Lobby"
			case .throughRoomAndAttic: "Pole opens Attic too, which House doesn’t"
			case .heldInEveryWay: "Room holds the gates in builders and directly"
			case .throughTwoPlacesWithOneSendableBuilder: "Shed leaves two places open and Room holds one gate in a Sendable builder"
			case .ofTwoLibrariesHeldInEveryWay: "Room holds the gates of two libraries in builders and directly"
			case .throughPlaceBesidePlace: "Shed leaves a place open and calls Latch, which leaves one open too"
			}
		}

		var gateCountComparedWithOneModule: Int {
			switch self {
			// Two `Gate`s held in each way.
			case .heldInEveryWay: 6
			// A `Gate` and a `Door` in each of two ways: the walk through more of them takes minutes.
			case .ofTwoLibrariesHeldInEveryWay: 2
			case .throughOneRoom, .behindLobby, .throughRoomAndAttic, .throughTwoPlacesWithOneSendableBuilder, .throughPlaceBesidePlace: 3
			}
		}

		var gateCounts: [Int] {
			switch self {
			case .throughOneRoom: [4, 6, 8, 16]
			case .behindLobby, .throughRoomAndAttic, .heldInEveryWay, .throughTwoPlacesWithOneSendableBuilder, .ofTwoLibrariesHeldInEveryWay, .throughPlaceBesidePlace: [4, 6, 8, 10]
			}
		}

		/// How often `generate` looks for the levels with each of `gateCounts`, whatever the order of the properties.
		var looksForLevels: [Int] {
			switch self {
			case .throughOneRoom: [22, 30, 38, 70]
			case .behindLobby: [25, 33, 41, 49]
			case .throughRoomAndAttic: [82, 114, 146, 178]
			case .heldInEveryWay: [74, 102, 130, 158]
			case .throughTwoPlacesWithOneSendableBuilder: [99, 139, 179, 219]
			case .ofTwoLibrariesHeldInEveryWay: [150, 210, 270, 330]
			case .throughPlaceBesidePlace: [32, 44, 56, 68]
			}
		}

		/// How many keys of levels `generate` compares with each of `gateCounts`.
		func keysComparedInLevels(reversed: Bool) -> [Int] {
			switch self {
			case .throughOneRoom: [36, 50, 64, 120]
			case .behindLobby: [39, 53, 67, 81]
			case .throughRoomAndAttic: [114, 160, 206, 252]
			case .heldInEveryWay: [96, 130, 164, 206]
			case .throughTwoPlacesWithOneSendableBuilder: [152, 220, 288, 356]
			case .ofTwoLibrariesHeldInEveryWay: [192, 260, 328, 412]
			// Which of the two kinds of place is met first decides how often one level is looked at again.
			case .throughPlaceBesidePlace: reversed ? [66, 90, 114, 138] : [65, 89, 113, 137]
			}
		}

		func app(gateCount: Int) -> LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let gates = (0..<gateCount).map { "@Instantiated let gate\($0): Instantiator<Gate\($0)>" }
			let gatesHeldInEveryWay = (0..<gateCount).map { gate in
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
