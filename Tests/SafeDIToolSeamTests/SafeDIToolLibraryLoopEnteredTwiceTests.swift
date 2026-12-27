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

/// `House`’s tree holds a loop that `House` enters at two of its types, where the loop makes a `Lamp` anew in each round. The way
/// in through one type hands no level of the other, to which the loop comes back, so a type of the loop or `House` has to give
/// it: one that still takes the round’s own `Lamp`, which the app’s `Pane` reads.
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

	/// `Room` makes a `Nook` anew too, so no type beneath `House` gives `Room`’s level with every value. `House` hands on what its own
	/// builder returns for `room`, but where its `passage` comes first, `room` takes that, and only a type of the loop is left to
	/// make the level, without the `Nook`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenEachTypeEnteredMakesAValue(reversed: Bool) async throws {
		try await compareWithOneModule(Loop(room: Loop.roomWithNook).app, reversed: reversed)
	}

	/// The round before’s `Nook` is what the made level holds, so no app may read it there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnfulfillable_whenPaneReadsTheValueThatTheMadeLevelLeavesOut() async {
		let loop = Loop(room: Loop.roomWithNook, pane: "@Received(onlyIfAvailable: true) let nook: Nook?")
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `nook: Nook?`, which `Room` declares between where `House` instantiates `passage: Instantiator<Passage>` and where `Room` instantiates it again. Inline, the `Passage` built again receives `Room`’s `nook`, but SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let nook: Nook?` on `Passage`, so each `Passage` receives the `nook` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):16:2: note: `Room` declares `nook: Nook` here.
			\(fixtures["App"]!["App.swift"]):5:2: error: `Pane` receives `nook: Nook?`, which `Room` declares between where `Room` instantiates `passage: Instantiator<Passage>` and where `Room` instantiates it again. Inline, the `Passage` built again receives `Room`’s `nook`, but SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let nook: Nook?` on `Passage`, so each `Passage` receives the `nook` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):16:2: note: `Room` declares `nook: Nook` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: true), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// Each type of the loop but one is asked for the level that the loop comes back to.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsTheLevelInProportionToTheLoop_whenLibraryEntersTheLoopAtTwoTypes(everyTypeMakesAValue: Bool) async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Loop.long(typesBetween: count, everyTypeMakesAValue: everyTypeMakesAValue).app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .answeringReadsFromAbove ? $0 + $1.elementCount : $0 })
		}
		#expect(steps[2] - steps[1] <= 2 * (steps[1] - steps[0]) + 8, "\(steps)")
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

		static func long(typesBetween count: Int, everyTypeMakesAValue: Bool) -> Loop {
			Loop(
				room: ["@Instantiated let step0: Step0"],
				between: (0..<count).map { index in
					("Step\(index)", [index == count - 1 ? "@Instantiated let passage: Instantiator<Passage>" : "@Instantiated let step\(index + 1): Step\(index + 1)"] + (everyTypeMakesAValue ? ["@Instantiated let nook\(index): Nook"] : []))
				},
			)
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "loop-entered-twice", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var text: String {
			let types = [
				("Lamp", []),
				("Nook", []),
				("Room", room),
				("Passage", ["@Instantiated let hall: Hall", "@Instantiated let lamp: Lamp"]),
				("Hall", ["@Instantiated let window: any Window", "@Instantiated let room: Instantiator<Room>"]),
				("House", ["@Instantiated let lamp: Lamp"] + entries),
			] + between.map { ($0.name, $0.declarations) }
			return """
			// module: Houses package: shop
			public protocol Window: Sendable {}
			\(types.map { SafeDIToolLibraryLoopInsideLoopTests.Loops.type($0, isLibraryType: $0 == "House", $1) }.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Pane", conformance: "Window", fulfilling: "Window", [pane]))
			\(SafeDIToolLibraryLoopInsideLoopTests.Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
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
