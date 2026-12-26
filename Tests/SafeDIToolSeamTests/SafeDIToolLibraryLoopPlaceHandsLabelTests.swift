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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Loops of a library whose way round makes a value anew that a place on the loop hands the app’s type: each round’s place
/// hands the round’s own value, so the app builds. Each app is compared with the same types in one module.
struct SafeDIToolLibraryLoopPlaceHandsLabelTests: ~Copyable {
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

	@Test(arguments: App.all.flatMap { [$0, $0.whosePaneRequiresTheLamp] }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenPlaceOnLoopHandsWhatTheLoopMakesAnew(app: App, reversed: Bool) async throws {
		let ownTree = LibraryOwnTreeApp(name: "loop-place-hands-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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

	/// Each type on the way round makes a `Lamp`, and what the loop makes anew is found by going round it once, however many
	/// types stand on it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypes_whenEachTypeOnTheWayRoundMakesTheValue() async throws {
		var steps = [Int]()
		for halls in [4, 8, 16] {
			let app = App.loop(ofHalls: halls)
			let ownTree = LibraryOwnTreeApp(name: "long-loop-place-hands-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [98, 146, 242])
	}

	// MARK: Apps

	/// The types of `House`’s module. The app’s `Pane` fills the place `window` and reads the `Lamp` that `Room` makes.
	struct App: CustomTestStringConvertible {
		var testDescription: String
		/// What the types of the loop declare, and those of `House`, the library type.
		let types: [(name: String, conformance: String?, declarations: [String])]
		var paneRequiresLamp = false

		static let window = "@Instantiated let window: any Window"
		static let lamp = "@Instantiated let lamp: Lamp"

		static let all = [
			App(
				testDescription: "the type that makes the value holds the place’s owner",
				types: [
					("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>"]),
					("Room", nil, ["@Instantiated let passage: Passage", lamp]),
					("House", nil, ["@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "a type of the loop between the two takes neither",
				types: [
					("Passage", nil, [window]),
					("Door", nil, ["@Instantiated let passage: Passage", "@Instantiated let room: Room"]),
					("Room", nil, ["@Instantiated let door: Instantiator<Door>", lamp]),
					("House", nil, ["@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "two ways round, of which one makes the value, and one above the loop",
				types: [
					("Hall", nil, [lamp, "@Instantiated let passage: Passage"]),
					("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>"]),
					("Room", nil, ["@Instantiated let hall: Hall", "@Instantiated let passage: Passage"]),
					("House", nil, ["@Instantiated let room: Room", lamp]),
				],
			),
			App(
				testDescription: "a way round through what fills another library’s place",
				types: [
					("Passage", nil, [window, "@Instantiated let room: Room", "@Instantiated let porch: Porch"]),
					("Room", nil, [lamp, "@Instantiated let passage: Instantiator<Passage>"]),
					("Pole", "Post", ["@Instantiated let room: Room"]),
					("House", nil, ["@Instantiated let passage: Passage", lamp]),
				],
			),
			App(
				testDescription: "a Sendable builder on both ways round",
				types: [
					("Passage", nil, [window, "@Received let lamp: Lamp", "@Instantiated let room: SendableInstantiator<Room>"]),
					("Room", nil, [lamp, "@Instantiated let passage: Passage", "@Instantiated let porch: Instantiator<Porch>"]),
					("Pole", "Post", ["@Instantiated let room: SendableInstantiator<Room>"]),
					("House", nil, ["@Instantiated let room: Room"]),
				],
			),
		]

		/// Two ways round from `Room` to `Passage`, which owns the place: at once, and through `halls` types that each make a
		/// `Lamp`.
		static func loop(ofHalls halls: Int) -> App {
			App(
				testDescription: "a way round of \(halls) types that make the value",
				types: [
					("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>"]),
					("Room", nil, ["@Instantiated let hall: Hall0", "@Instantiated let passage: Passage"]),
					("House", nil, ["@Instantiated let room: Room", lamp]),
				] + (0..<halls).map { ("Hall\($0)", nil, [lamp, $0 == halls - 1 ? "@Instantiated let passage: Passage" : "@Instantiated let hall: Hall\($0 + 1)"]) },
			)
		}

		/// The same with a `Pane` that requires the value, where it reads it only if available else.
		var whosePaneRequiresTheLamp: App {
			var app = self
			app.testDescription += ", which the app’s type requires"
			app.paneRequiresLamp = true
			return app
		}

		var text: String {
			"""
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(Self.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(Self.type("Lamp", []))
			\(types.map { Self.type($0.name, isLibraryType: $0.name == "House", conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			import Porches
			\(Self.type("Pane", conformance: "Window", [paneRequiresLamp ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
