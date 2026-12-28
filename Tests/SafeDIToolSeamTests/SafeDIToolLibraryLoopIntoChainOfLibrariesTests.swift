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

/// Each `Gate` leads down through library types that stand inside one another to `Shed`, whose place `Pole` fills. `Pole` opens
/// `Room` again and, beside it, one of the library types in between, so the loop leads into the chain at two of them. The code of
/// these apps was refused by the compiler, since a function of the loop was handed the level of another library type than its own.
struct SafeDIToolLibraryLoopIntoChainOfLibrariesTests: ~Copyable {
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

	@Test(arguments: Loop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenFillOpensLibraryInTheMiddleOfTheChain(loop: Loop, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "\(loop)",
			modules: loop.app.modules(reversed: reversed),
			oneModule: loop.app.oneModule(reversed: reversed),
			probe: loop.app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	enum Loop: CaseIterable, CustomTestStringConvertible {
		/// `Pole` opens `Barn`, which each `Gate` holds inside `Yard`, through a `SendableInstantiator`.
		case intoBarnSendably
		/// The same with a second place on `Barn`, whose own fill opens `Room` too.
		case intoBarnWithAPlaceOfItsOwn
		/// `Pole` opens `Yard`, which opens `Barn`.
		case intoYard
		/// `Pole` opens `Yard`, and `Room` holds a third `Gate` directly.
		case intoYardBesideThirdGate
		/// The `Gate`s hold `Barn` itself, and `Yard` stands beside them.
		case intoBarnBesideYard
		/// `Pole` opens a `Gate` and `Barn` and leads back to `Room` only through them.
		case intoGateAndBarn
		/// The `Gate`s of two libraries, each with a fill of its own. One of the fills opens `Hall`, which opens a `Gate` beside `Room`.
		case throughTwoLibraries

		var testDescription: String {
			switch self {
			case .intoBarnSendably: "Pole opens Barn in a Sendable builder"
			case .intoBarnWithAPlaceOfItsOwn: "Barn leaves a place open too"
			case .intoYard: "Pole opens Yard, which opens Barn"
			case .intoYardBesideThirdGate: "Room holds a third Gate directly"
			case .intoBarnBesideYard: "the Gates hold Barn, and Yard stands beside them"
			case .intoGateAndBarn: "Pole opens a Gate and Barn"
			case .throughTwoLibraries: "the Gates of two libraries"
			}
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let room = "@Instantiated let room: Instantiator<Room>"
			let window = "@Instantiated let window: any Window"
			let windowIfAvailable = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
			let post = "@Instantiated let post: any Post"
			let postIfAvailable = "@Instantiated(onlyIfAvailable: true) let post: (any Post)?"
			let shed: [String]
			let barn: [String]
			let yard: [String]
			let gate: String
			let types: [String]
			switch self {
			case .intoBarnSendably:
				(shed, barn, yard, gate) = ([postIfAvailable], ["@Instantiated let shed: Shed"], ["@Instantiated let barn: Barn"], "Yard")
				types = [
					type.type("Room", [windowIfAvailable, "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: Instantiator<Gate1>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let barn: SendableInstantiator<Barn>", room]),
				]
			case .intoBarnWithAPlaceOfItsOwn:
				(shed, barn, yard, gate) = ([postIfAvailable], ["@Instantiated let shed: Shed", "@Instantiated let bolt: any Bolt"], ["@Instantiated let barn: Instantiator<Barn>"], "Yard")
				types = [
					type.type("Room", [window, "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: SendableInstantiator<Gate1>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let barn: SendableInstantiator<Barn>", room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
				]
			case .intoYard:
				(shed, barn, yard, gate) = ([post], ["@Instantiated let shed: Shed"], ["@Instantiated let barn: Instantiator<Barn>"], "Yard")
				types = [
					type.type("Room", [windowIfAvailable, "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: SendableInstantiator<Gate1>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let yard: Instantiator<Yard>", room]),
				]
			case .intoYardBesideThirdGate:
				(shed, barn, yard, gate) = ([post], ["@Instantiated let shed: Instantiator<Shed>"], ["@Instantiated let barn: Barn"], "Yard")
				types = [
					type.type("Room", [window, "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: SendableInstantiator<Gate1>", "@Instantiated let gate2: Gate2"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let yard: Instantiator<Yard>", room]),
				]
			case .intoBarnBesideYard:
				(shed, barn, yard, gate) = ([postIfAvailable], ["@Instantiated let shed: Shed"], ["@Instantiated let barn: Barn"], "Barn")
				types = [
					type.type("Room", [windowIfAvailable, "@Instantiated let gate0: Instantiator<Gate0>", "@Instantiated let gate1: SendableInstantiator<Gate1>", "@Instantiated let gate2: Gate2"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room, "@Instantiated let barn: Instantiator<Barn>"]),
				]
			case .intoGateAndBarn:
				(shed, barn, yard, gate) = ([post], ["@Instantiated let shed: Shed", "@Instantiated let bolt: any Bolt"], ["@Instantiated let barn: Instantiator<Barn>"], "Barn")
				types = [
					type.type("Room", [window, "@Instantiated let gate0: SendableInstantiator<Gate0>", "@Instantiated let gate1: Instantiator<Gate1>"]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let gate: Instantiator<Gate0>", "@Instantiated let barn: Instantiator<Barn>"]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", [room]),
				]
			case .throughTwoLibraries:
				(shed, barn, yard, gate) = ([post], ["@Instantiated let bolt: any Bolt"], [], "Shed")
				types = [
					type.type("Room", ["@Instantiated let door0: SendableInstantiator<Door0>", "@Instantiated let gate0: SendableInstantiator<Gate0>", "@Instantiated let door1: SendableInstantiator<Door1>", "@Instantiated let gate1: SendableInstantiator<Gate1>", windowIfAvailable]),
					type.type("Hall", ["@Instantiated let gate0: Instantiator<Gate0>", room, windowIfAvailable]),
					type.type("Pole", conformance: "Post", fulfilling: "Post", [room]),
					type.type("Rod", conformance: "Bolt", fulfilling: "Bolt", ["@Instantiated let hall: Instantiator<Hall>"]),
				]
			}
			let gates = (0..<3).map { type.type("Gate\($0)", isLibraryType: true, ["@Instantiated let held: \(gate)"]) }
			let doors = (0..<2).map { type.type("Door\($0)", isLibraryType: true, ["@Instantiated let barn: Barn"]) }
			return LibraryOwnTreeApp(name: "loop-into-chain-of-libraries", text: """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			public protocol Bolt: Sendable {}
			\(type.type("Shed", isLibraryType: true, shed))
			\(type.type("Barn", isLibraryType: true, barn))
			\(type.type("Yard", isLibraryType: true, yard))
			\((gates + doors).joined(separator: "\n"))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(types.joined(separator: "\n"))
			\(type.type("House", isLibraryType: true, [room]))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
