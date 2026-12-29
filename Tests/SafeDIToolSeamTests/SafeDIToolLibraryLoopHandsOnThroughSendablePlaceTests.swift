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
@testable import SafeDIToolTestSupport

/// `Porch` is a library type of another module, and `Pole` fills its place in `House`’s module. A type of the loop holds `Porch`
/// behind a `Sendable` builder, and `Pole` opens the loop again, so a round hands the `window` of the app on through a `@Sendable`
/// function. What that function hands on it can read only from a builder that the app makes for `@Sendable` code.
struct SafeDIToolLibraryLoopHandsOnThroughSendablePlaceTests: ~Copyable {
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

	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLoopComesBackThroughPlaceBehindSendableBuilder(loop: Loop, reversed: Bool) async throws {
		let app = loop.app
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

	/// `House` makes `key` outside the loop, and no builder hands it to a later round.
	@Test(arguments: ["Key", "Key?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFillReadsValueThatLibraryMakesOutsideLoop(key: String, reversed: Bool) async {
		var loop = Loop.roomOpensHall
		loop.types = loop.types.map { name, declarations in (name, name == "House" ? ["@Instantiated let key: Key"] + declarations : declarations) }
		loop.pane = [key == "Key" ? "@Received let key: Key" : "@Received(onlyIfAvailable: true) let key: Key?"]
		let modules = loop.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `Pane` receives `key: \(key)`, which `House` declares outside the `@Sendable` function that builds `room: Instantiator<Room>`, and SafeDI hands the builder for `Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) only what that function binds. Instantiate `key` outside `House` and declare `@Received let key: Key` on `House`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 41 : 39):2: note: `House` declares `key: Key` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` makes many values outside the loop.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesOutsideLoopInProportionToTheirNumber_whenHouseMakesManyValues() async throws {
		var totals = [Int]()
		for count in [8, 16, 32] {
			var loop = Loop.roomOpensHall
			loop.types = loop.types.map { name, declarations in
				(name, name == "House" ? declarations + (0..<count).map { "@Instantiated let key\($0): Key" } : declarations)
			}
			try await totals.append(steps(of: .findingValuesOfLaterRounds, in: loop))
		}
		#expect(totals == [720, 1_136, 1_968])
	}

	/// `House` opens `Room` under many labels, each of which gets a case in `House`’s `Sendable` level.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToTheirNumber_whenHouseOpensLoopUnderManyLabels() async throws {
		var totals = [Int]()
		for count in [8, 16, 32] {
			var loop = Loop.roomOpensHall
			loop.types = loop.types.map { name, declarations in
				(name, name == "House" ? declarations + (0..<count).map { "@Instantiated let room\($0): Instantiator<Room>" } : declarations)
			}
			try await totals.append(steps(of: .readingPlacesOfEveryHoleType, in: loop))
		}
		// Whether a `@Sendable` function reads a level bound outside it takes 12 more steps, however many labels there are.
		#expect(totals == [738, 1_218, 2_178])
	}

	// MARK: Loop

	/// The app’s `Pane` fills the window.
	struct Loop: CustomTestStringConvertible {
		let testDescription: String
		/// What the types of `Houses` hold. `House` is the library type, and `Pole` fills the place of `Porch`.
		var types: [(name: String, declarations: [String])]
		var pane = ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]
		/// The module that `Passage` is a library type of, where that isn’t `Houses`.
		var moduleOfPassage: String?

		static let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		static let lamp = "@Instantiated let lamp: Lamp"

		/// SafeDI 2.4.6 leaves the window of each later round out.
		static let roomOpensHall = Loop(
			testDescription: "Room opens Hall, which opens the window’s owner",
			types: [
				("Passage", [lamp, window]),
				("Hall", [lamp, "@Instantiated let passage: Instantiator<Passage>"]),
				("Room", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
				("Pole", ["@Instantiated let room: Instantiator<Room>"]),
				("House", [lamp, "@Instantiated let room: Instantiator<Room>"]),
			],
		)

		static let all = [
			roomOpensHall,
			Loop(
				testDescription: "House opens the window’s owner beside the loop too",
				types: roomOpensHall.types.map { name, declarations in
					(name, name == "House" ? [lamp, "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"] : declarations)
				},
			),
			Loop(
				testDescription: "a loop inside the loop, and a window’s owner that opens itself through a Sendable builder",
				types: [
					("Passage", ["@Instantiated let passage: SendableInstantiator<Passage>", lamp, window]),
					("Hall", [lamp, "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: Instantiator<Porch>"]),
					("House", [lamp, "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
				],
			),
			Loop(
				testDescription: "the window’s owner holds the library type, and the fill holds the next round as a value",
				types: [
					("Passage", ["@Instantiated let porch: SendableInstantiator<Porch>", window]),
					("Hall", ["@Instantiated let room: Instantiator<Room>", lamp, "@Instantiated let passage: Instantiator<Passage>"]),
					("Room", ["@Instantiated let hall: Hall", lamp]),
					("Pole", ["@Instantiated let room: Room"]),
					("House", ["@Instantiated let porch: SendableInstantiator<Porch>"]),
				],
				pane: [],
			),
			Loop(
				testDescription: "Hall opens Room as well, which holds the library type behind the Sendable builder",
				types: [
					("Passage", [window]),
					("Hall", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Pole", ["@Instantiated let room: Instantiator<Room>"]),
					("House", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
				],
				pane: [],
			),
			Loop(
				testDescription: "Hall opens Room as well, which the fill opens through the Sendable builder",
				types: [
					("Passage", [window]),
					("Hall", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: Instantiator<Porch>"]),
					("Pole", ["@Instantiated let room: SendableInstantiator<Room>"]),
					("House", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
				],
				pane: [],
			),
			Loop(
				testDescription: "the window’s owner is a library type of a module between",
				types: roomOpensHall.types,
				moduleOfPassage: "Pages",
			),
			Loop(
				testDescription: "every way round makes a lamp, but the window’s owner opens itself",
				types: [
					("Passage", ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>", window]),
					("Hall", [lamp, "@Instantiated let porch: Instantiator<Porch>"]),
					("Pole", [lamp, "@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"]),
					("House", ["@Instantiated let hall: SendableInstantiator<Hall>"]),
				],
			),
		]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let texts = types.map { name, declarations in
				name == "Pole" ? type.type("Pole", conformance: "Post", fulfilling: "Post", declarations) : type.type(name, isLibraryType: name == "House" || name == "Passage" && moduleOfPassage != nil, declarations)
			}
			let passageAndHouses = if let moduleOfPassage {
				"""
				\(texts[0])
				// module: Houses package: shop
				import \(moduleOfPassage)
				import Porches
				\(texts.dropFirst().joined(separator: "\n"))
				"""
			} else {
				texts.joined(separator: "\n")
			}
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: \(moduleOfPassage ?? "Houses") package: shop
			\(moduleOfPassage == nil ? "import Porches" : "")
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Key", []))
			\(passageAndHouses)
			// module: App package: shop
			import Houses
			\(moduleOfPassage.map { "import \($0)" } ?? "")
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-sendable-place", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How often the generator takes `step` for the modules of `loop`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func steps(of step: GenerationWork.Step, in loop: Loop) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}
}
