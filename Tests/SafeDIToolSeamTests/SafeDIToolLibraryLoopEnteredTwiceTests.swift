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

/// `House`’s tree holds a loop that `House` enters at two of its types, where the loop makes a `Lamp` anew in each round. Each of
/// the two is declared twice, by `House` and by a type of the loop, and the way round through the second declaration has to
/// hand on a level that takes the round’s own `Lamp`, which the app’s `Pane` reads.
struct SafeDIToolLibraryLoopEnteredTwiceTests: ~Copyable {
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

	@Test(arguments: [
		Loop(testDescription: "the second type entered makes the lamp"),
		Loop(testDescription: "the pane takes a lamp only if available", pane: "@Received(onlyIfAvailable: true) let lamp: Lamp?"),
		Loop(testDescription: "a longer loop of values", room: ["@Instantiated let attic: Attic"], between: [("Attic", ["@Instantiated let passage: Instantiator<Passage>"])], entries: ["@Instantiated let attic: Attic", "@Instantiated let passage: Instantiator<Passage>"]),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenLibraryEntersTheLoopAtTwoTypes(loop: Loop, reversed: Bool) async throws {
		try await compareWithOneModule(loop.app, reversed: reversed)
	}

	/// `Room` makes a `Nook` anew too, which its level has to take as well as `Passage`’s takes the `Lamp`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenEachTypeEnteredMakesAValue(reversed: Bool) async throws {
		try await compareWithOneModule(Loop(room: Loop.roomWithNook).app, reversed: reversed)
	}

	/// `Passage` opens `Room` in a `@Sendable` function, and `House` opens both of them in plain code. Which of the two a type
	/// declares first once decided whether SafeDI built the app or stopped it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenOneOfTheTypesEnteredStandsBehindSendableBuilder(reversed: Bool) async throws {
		let receivesLamp = "@Received(onlyIfAvailable: true) let lamp: Lamp?"
		try await compareWithOneModule(
			Loop.app(
				types: [
					("Lamp", []),
					("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>"]),
					("Hall", [receivesLamp, "@Instantiated let passage: Passage"]),
					("Passage", [receivesLamp, "@Instantiated let room: SendableInstantiator<Room>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
					("House", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Instantiator<Room>"]),
				],
				pane: [receivesLamp],
			),
			reversed: reversed,
		)
	}

	/// The way back leads through `Door`, which stands beneath both types that `House` enters, and the window is built only if
	/// available. What fills it builds `House` again, so each `Lamp` reaches the next `House` too.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenPaneBuildsTheLibraryAgain(reversed: Bool) async throws {
		try await compareWithOneModule(
			Loop.app(
				types: [
					("Lamp", []),
					("Door", ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let room: Instantiator<Room>"]),
					("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let hall: Hall"]),
					("Hall", ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let door: Door"]),
					("Passage", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let door: Instantiator<Door>"]),
					("House", ["@Instantiated let lamp: Lamp", "@Instantiated let room: Room", "@Instantiated let hall: Hall"]),
				],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?", "@Instantiated let house: Instantiator<House>"],
			),
			reversed: reversed,
		)
	}

	/// The first `Passage` that `House` builds has no `Nook` above it and doesn’t hand on that of its round, so an app’s `Pane`
	/// may not read it there. One that `Room` builds gets the `Nook` of that `Room`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnfulfillable_whenPaneReadsTheValueThatPassageDoesNotHandOn() async {
		let loop = Loop(room: Loop.roomWithNook, pane: "@Received(onlyIfAvailable: true) let nook: Nook?")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `nook: Nook?`, which `Room` declares between where `House` instantiates `passage: Instantiator<Passage>` and where `Room` instantiates it again. Inline, the `Passage` built again receives `Room`’s `nook`, but SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let nook: Nook?` on `Passage`, so each `Passage` receives the `nook` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):16:2: note: `Room` declares `nook: Nook` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// All declarations of `Passage` are read once the first of them is found to lead to the window, not again for the others.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToTheirNumber_whenLibraryEntersTheLoopAtOneTypeUnderManyLabels() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Loop(entries: ["@Instantiated let room: Room"] + (0..<count).map { "@Instantiated let passage\($0): Passage" }, pane: "@Instantiated let nook: Nook").app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .readingPlacesOfEveryHoleType ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [90, 154, 282])
	}

	// MARK: Loop

	/// `Room` leads to `Passage`, `Passage` to `Hall`, and `Hall`, which has the window, back to `Room`.
	struct Loop: CustomTestStringConvertible {
		static let roomWithNook = ["@Instantiated let nook: Nook", "@Instantiated let passage: Instantiator<Passage>"]

		var testDescription = ""
		var room = ["@Instantiated let passage: Instantiator<Passage>"]
		/// The types between `Room` and `Passage`, if any.
		var between = [(name: String, declarations: [String])]()
		var entries = ["@Instantiated let room: Room", "@Instantiated let passage: Instantiator<Passage>"]
		var pane = "@Received let lamp: Lamp"

		var app: LibraryOwnTreeApp {
			Self.app(
				types: [
					("Lamp", []),
					("Nook", []),
					("Room", room),
					("Passage", ["@Instantiated let hall: Hall", "@Instantiated let lamp: Lamp"]),
					("Hall", ["@Instantiated let window: any Window", "@Instantiated let room: Instantiator<Room>"]),
					("House", ["@Instantiated let lamp: Lamp"] + entries),
				] + between.map { ($0.name, $0.declarations) },
				pane: [pane],
			)
		}

		/// `types` in one module, where `House` is the library type, and an app whose `Pane` is each `Window` of theirs.
		static func app(types: [(name: String, declarations: [String])], pane: [String]) -> LibraryOwnTreeApp {
			let text = """
			// module: Houses package: shop
			public protocol Window: Sendable {}
			\(types.map { SafeDIToolLibraryLoopInsideLoopTests.Loops.type($0.name, isLibraryType: $0.name == "House", $0.declarations) }.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-entered-twice", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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
