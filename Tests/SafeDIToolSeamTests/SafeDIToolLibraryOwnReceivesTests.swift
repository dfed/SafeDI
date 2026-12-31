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
@testable import SafeDICore
import Testing
@testable import SafeDIToolTestSupport

/// A loop of a library’s plain builders leads through one `SendableInstantiator`, so SafeDI builds some of the plain types in
/// `@Sendable` functions too. Such a function can’t capture the values that the library declares around it, but it has those that its own
/// type receives, and hands them to the places beneath.
struct SafeDIToolLibraryOwnReceivesTests: ~Copyable {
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

	/// `Hall` makes the key, `Cellar` receives it, and the app’s `Pane`, which fills the window beneath `Cellar`, reads it.
	@Test(arguments: ["@Received let key: Key", "@Received(onlyIfAvailable: true) let key: Key?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenTypeBuiltInSendableFunctionReceivesIt(key: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], paneReceives: [key]), reversed: reversed)
	}

	/// `Shelf`, between `Cellar` and the window, makes a key of its own, which hides the one that `Cellar` receives.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheNearestKey_whenTypeBeneathTheReceiverMakesAnother(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], shelfMakes: ["@Instantiated let key: Key"], paneReceives: ["@Received let key: Key"]), reversed: reversed)
	}

	/// `Hall` holds its key lazily, and `Cellar` receives the key itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheKeyOfTheRound_whenItsMakerHoldsItLazily(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loopThroughCellars(hallMakes: "@Instantiated let key: SendableLazilyInstantiated<Key>", cellarReceives: ["@Received let key: Key"], paneReceives: ["@Received let key: Key"]), reversed: reversed)
	}

	/// The app makes the lamp and hands it to the library, whose types only receive it. `Pane` reads the app’s own lamp, though
	/// `Cellar`, which a `@Sendable` function builds, receives it too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfTheApp_whenNoTypeOfTheLibraryMakesIt(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		try await compareWithOneModule(Self.app(name: "lamp-of-the-app", text: """
		// module: Houses package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Hall", ["@Instantiated let attic: Instantiator<Attic>"]))
		\(type.type("Attic", ["@Instantiated let cellar: SendableInstantiator<Cellar>", "@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Passage", ["@Instantiated let cellar: Instantiator<Cellar>"]))
		\(type.type("Cellar", ["@Instantiated let hall: Instantiator<Hall>", "@Received let lamp: Lamp"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let cellar: Instantiator<Cellar>"]))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", ["@Received let lamp: Lamp"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let lamp: Lamp"]))
		"""), reversed: reversed)
	}

	/// Each type more adds as much as the one before: what the types declare is collected once for the tree.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_collectsWhatTheTypesDeclareOnce_whenMoreTypesBuiltInSendableFunctionsReceiveTheKey() async throws {
		var collected = [Int]()
		for count in [4, 8, 12] {
			let app = Self.loopThroughCellars(cellarReceives: ["@Received let key: Key"], cellarCount: count, paneReceives: ["@Received let key: Key"])
			let work = GenerationWorkTotals()
			var files = [URL]()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			filesToDelete += files
			collected.append(work.recorded.reduce(0) { $1.step == .collectingValuesDeclaredInLibrary ? $0 + $1.elementCount : $0 })
		}
		#expect(collected[0] > 0)
		#expect(collected[2] - collected[1] == collected[1] - collected[0])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Hall` opens the loop, which leads through `Attic`’s `Sendable` builder back to it, and beside that round `Cellar`, `Shelf` and
	/// `Passage`, which all have plain builders. The app fills the window of each `Shelf`.
	private static func loopThroughCellars(hallMakes: String = "@Instantiated let key: Key", cellarReceives: [String], cellarCount: Int = 1, shelfMakes: [String] = [], paneReceives: [String]) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let cellars = (0..<cellarCount).map { "@Instantiated let cellar\($0): Instantiator<Cellar\($0)>" }
		let cellarTypes = (0..<cellarCount).map { type.type("Cellar\($0)", ["@Instantiated let shelf: Instantiator<Shelf>"] + cellarReceives) }.joined(separator: "\n")
		return app(name: "loop-through-cellars", text: """
		// module: Houses package: shop
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Key", []))
		\(type.type("Hall", [hallMakes, "@Instantiated let stairs: Instantiator<Stairs>", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Stairs", ["@Instantiated let attic: Instantiator<Attic>"]))
		\(type.type("Passage", ["@Instantiated let attic: Instantiator<Attic>"] + cellars))
		\(type.type("Attic", ["@Instantiated let hall: SendableInstantiator<Hall>"] + cellars))
		\(cellarTypes)
		\(type.type("Shelf", ["@Instantiated let passage: Instantiator<Passage>"] + shelfMakes + ["@Instantiated let window: any Window"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", paneReceives))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""")
	}

	private static func app(name: String, text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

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
