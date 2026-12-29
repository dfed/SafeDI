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

/// `Foyer` fills the place of `Door`, a library type of another module, and leads through `Yard`, `Hatch` and `Passage` back to
/// `Door`. `House` holds a `Foyer` and also a `Yard`, so one way enters the loop beneath `Foyer`. On that way no round has made
/// `Foyer`’s level when `Door`’s builder asks for it, and a type of the loop makes one. What the types above that one bind in
/// each round was left out of it, so the app’s `Pane` got the value of `House` in every later round, without a word.
struct SafeDIToolLibraryLoopEnteredBeneathItsTypeTests: ~Copyable {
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

	/// `House`, `Foyer` and `Yard` each make an `item`, a `Lamp` or a `Fan`, and `Pane` reads one of the two. `Yard`, the type
	/// that the level is made around, is one of those whose item was lost.
	@Test(arguments: Entrance.withItemOnEveryType, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsItem_whenLibraryAlsoEntersTheLoopBeneathFoyer(entrance: Entrance, reversed: Bool) async throws {
		try await compareWithOneModule(entrance.app, reversed: reversed)
	}

	/// Only `House` and `Foyer` make an item. On the way that enters the loop beneath `Foyer`, `Yard` makes that type’s level around
	/// its own, which can’t hold the item, so SafeDI names the one that `Pane` would miss. That holds in either order of the
	/// properties: where `House` declares its `Foyer` first, it could hand that one’s level to `Yard`, but whether an app builds
	/// isn’t up to the order.
	@Test(arguments: Entrance.withItemOfFoyer, [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenTypeBeneathFoyerMakesNoItem(entrance: Entrance, reversed: Bool) async {
		let error = { (fixtures: [String: FixturePaths], type: String, typeOfLaterRound: String) in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `item: Lamp?`, which `Foyer` declares between where `\(type)` instantiates `yard: Yard` and where `\(typeOfLaterRound)` instantiates it again. Inline, the `Yard` built again receives `Foyer`’s `item`, but SafeDI hands the builder for `Passage`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Window` in module `Homes` or a module it lists among its SafeDI dependencies.
			\(fixtures["Homes"]!["Homes.swift"]):\(reversed ? 22 : 23):2: note: `Foyer` declares `item: Lamp` here.
			"""
		}
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { [error($0, "Foyer", "Foyer"), error($0, "House", "Door")].joined(separator: "\n") }) {
			try await executeSafeDIToolMultiModuleTest(modules: entrance.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` opens the loop at `Room` through a `Sendable` builder, past `Pole`, which makes the item. A `Sendable` level leads
	/// to every plain one, so `Pole`’s is handed on and nothing is left out.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsItem_whenLibraryEntersTheLoopThroughSendableBuilder(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(
			LibraryOwnTreeApp(
				name: "House opens Room through a Sendable builder",
				text: """
				// module: Porches package: shop
				public protocol Post: AnyObject, Sendable {}
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
				\(type.type("Gate", isLibraryType: true, ["@Instantiated let shed: SendableInstantiator<Shed>"]))
				// module: Houses package: shop
				import Porches
				public protocol Window: AnyObject, Sendable {}
				\(type.type("Lamp", []))
				\(type.type("Room", ["@Instantiated let gate: SendableInstantiator<Gate>", "@Instantiated let window: any Window"]))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let item: Lamp"]))
				\(type.type("House", isLibraryType: true, ["@Instantiated let room: SendableInstantiator<Room>"]))
				// module: App package: shop
				import Houses
				import Porches
				\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let item: Lamp?"]))
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			),
			reversed: reversed,
		)
	}

	/// Every type from `House` to `Passage` makes a `mat` of its own, and `Hatch` opens `Passage` through a builder. Once the types of
	/// the loop make the levels that they are handed none of, one more level is still handed on by none, so they make that one too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsMat_whenEveryTypeOnTheLoopMakesOne(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let mat = "@Instantiated let mat: Mat"
		let yard = "@Instantiated let yard: Yard"
		try await compareWithOneModule(
			LibraryOwnTreeApp(
				name: "Every type on the loop makes a mat",
				text: """
				// module: Doors package: shop
				public protocol Hall: AnyObject, Sendable {}
				\(type.type("Door", isLibraryType: true, ["@Instantiated let hall: any Hall"]))
				// module: Homes package: shop
				import Doors
				public protocol Window: AnyObject, Sendable {}
				\(type.type("Mat", []))
				\(type.type("Passage", [mat, "@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let door: Instantiator<Door>"]))
				\(type.type("Foyer", conformance: "Hall", fulfilling: "Hall", [mat, yard]))
				\(type.type("Yard", [mat, "@Instantiated let hatch: Hatch"]))
				\(type.type("Hatch", [mat, "@Instantiated let passage: Instantiator<Passage>"]))
				\(type.type("House", isLibraryType: true, [mat, yard, "@Instantiated let foyerBuilder: Instantiator<Foyer>"]))
				// module: App package: shop
				import Doors
				import Homes
				\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received let mat: Mat"]))
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			),
			reversed: reversed,
		)
	}

	// MARK: Entrance

	struct Entrance: CustomTestStringConvertible, Sendable {
		let testDescription: String
		let house: [String]
		let foyer: [String]
		var yard = ["@Instantiated let hatch: Hatch"]
		let pane: String

		/// Each app is one that got an older item in one order of its properties at least.
		static let withItemOnEveryType = [
			making(house: .first("Lamp"), foyer: .first("Fan"), yard: .last("Lamp"), reading: "@Received let item: Lamp"),
			making(house: .last("Fan"), foyer: .last("Fan"), yard: .first("Lamp"), reading: "@Received let item: Lamp"),
			making(house: .last("Fan"), foyer: .first("Lamp"), yard: .last("Lamp"), reading: "@Received let item: Lamp"),
			making(house: .last("Fan"), foyer: .last("Lamp"), yard: .first("Lamp"), reading: "@Received(onlyIfAvailable: true) let item: Lamp?"),
			making(house: .first("Lamp"), foyer: .first("Fan"), yard: .first("Fan"), reading: "@Received(onlyIfAvailable: true) let item: Fan?"),
			making(house: .first("Lamp"), foyer: .last("Lamp"), yard: .last("Fan"), reading: "@Received(onlyIfAvailable: true) let item: Fan?"),
			making(house: .last("Fan"), foyer: .first("Lamp"), yard: .last("Fan"), reading: "@Received(onlyIfAvailable: true) let item: Fan?"),
			making(house: .first("Lamp"), foyer: .first("Lamp"), yard: .first("Fan"), reading: "@Received(onlyIfAvailable: true) let item: Fan?"),
		]

		static let withItemOfFoyer = ["foyer: Foyer", "foyerBuilder: Instantiator<Foyer>"].map { foyer in
			Entrance(
				testDescription: "House holds \(foyer)",
				house: ["@Instantiated let \(foyer)", "@Instantiated let yard: Yard", "@Instantiated let item: Lamp"],
				foyer: ["@Instantiated let yard: Yard", "@Instantiated let item: Lamp"],
				pane: "@Received(onlyIfAvailable: true) let item: Lamp?",
			)
		}

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			return LibraryOwnTreeApp(
				name: testDescription,
				text: """
				// module: Doors package: shop
				public protocol Hall: AnyObject, Sendable {}
				\(type.type("Door", isLibraryType: true, ["@Instantiated let hall: any Hall"]))
				// module: Homes package: shop
				import Doors
				public protocol Window: AnyObject, Sendable {}
				\(type.type("Lamp", []))
				\(type.type("Fan", []))
				\(type.type("Passage", ["@Instantiated let door: Instantiator<Door>", "@Instantiated let window: any Window"]))
				\(type.type("Foyer", conformance: "Hall", fulfilling: "Hall", foyer))
				\(type.type("Yard", yard))
				\(type.type("Hatch", ["@Instantiated let passage: Instantiator<Passage>"]))
				\(type.type("House", isLibraryType: true, house))
				// module: App package: shop
				import Doors
				import Homes
				\(type.type("Pane", conformance: "Window", fulfilling: "Window", [pane]))
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}

		// MARK: Private

		/// The item that a type makes, before or after what it builds of the loop.
		private enum Item {
			case first(String)
			case last(String)

			func declarations(beside others: [String]) -> [String] {
				switch self {
				case let .first(type):
					["@Instantiated let item: \(type)"] + others
				case let .last(type):
					others + ["@Instantiated let item: \(type)"]
				}
			}
		}

		private static func making(house: Item, foyer: Item, yard: Item, reading pane: String) -> Entrance {
			Entrance(
				testDescription: "House \(house), Foyer \(foyer), Yard \(yard), Pane \(pane)",
				house: house.declarations(beside: ["@Instantiated let foyer: Foyer", "@Instantiated let yard: Yard"]),
				foyer: foyer.declarations(beside: ["@Instantiated let yard: Yard"]),
				yard: yard.declarations(beside: ["@Instantiated let hatch: Hatch"]),
				pane: pane,
			)
		}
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
