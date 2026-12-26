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

	/// Where some step of the loop comes back without a level of its own, a round’s place is handed the level of a round before,
	/// so an app that builds could leave the window out in later rounds or give its pane an older lamp.
	@Test(arguments: RefusedApp.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenStepOfTheLoopHandsOnTheLevelOfAnEarlierRound(refused: RefusedApp, reversed: Bool) async {
		for app in [refused.app, refused.app.whosePaneRequiresTheLamp] {
			let ownTree = LibraryOwnTreeApp(name: "loop-place-hands-earlier-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			let lamp = app.paneRequiresLamp ? "Lamp" : "Lamp?"
			let received = app.paneRequiresLamp ? "@Received" : "@Received(onlyIfAvailable: true)"
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				refused.typesEntering.map { typeEntering in
					"""
					\(fixtures["App"]!["App.swift"]):\(app.porchStandsBesideHouse ? 5 : 6):2: error: `Pane` receives `lamp: \(lamp)`, which `\(refused.typeWithLamp)` declares between where `\(typeEntering)` instantiates `passage: Passage` and where `Hall` instantiates it again. Inline, the `Passage` built again receives `\(refused.typeWithLamp)`’s `lamp`, but SafeDI hands the builder for \(refused.place) the same values at every level of that cycle. Declare `\(received) let lamp: \(lamp)` on `Passage`, so each `Passage` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
					\(fixtures["Houses"]!["Houses.swift"]):\(refused.lineOfLamp + (reversed ? 1 : 0)):2: note: `\(refused.typeWithLamp)` declares `lamp: Lamp` here.
					"""
				}.joined(separator: "\n")
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
	}

	/// Each type on the way round makes a `Lamp`, and what the loop makes anew is found by going round it once, however many
	/// types stand on it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypes_whenEachTypeOnTheWayRoundMakesTheValue() async throws {
		var steps = [Int]()
		for halls in [4, 8, 16] {
			try await steps.append(stepsOfValuesMadeAnew(in: .loop(ofHalls: halls)))
		}
		#expect(steps == [98, 146, 242])
	}

	/// The library writes each type of the loop a level for each kind of place that the type leads to, and the way round is
	/// looked at once for each kind: the work grows with the levels written, no faster.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToLevels_whenLoopOfManyTypesLeadsToManyKindsOfPlace() async throws {
		var steps = [Int]()
		for (halls, kindsOfPlace) in [(4, 1), (4, 2), (4, 4), (8, 1), (8, 2), (8, 4)] {
			try await steps.append(stepsOfValuesMadeAnew(in: .loop(ofHalls: halls, kindsOfPlace: kindsOfPlace)))
		}
		#expect(steps == [98, 148, 248, 146, 220, 368])
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfValuesMadeAnew(in app: App) async throws -> Int {
		let ownTree = LibraryOwnTreeApp(name: "long-loop-place-hands-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 }
	}

	// MARK: Apps

	/// The types of `House`’s module. The app’s `Pane` fills the place `window` and reads the `Lamp` that `Room` makes.
	struct App: CustomTestStringConvertible {
		var testDescription: String
		/// What the types of the loop declare, and those of `House`, the library type.
		let types: [(name: String, conformance: String?, declarations: [String])]
		var paneRequiresLamp = false
		/// `Porch` is a library type of `House`’s module, not of the one beneath.
		var porchStandsBesideHouse = false
		/// Places beside `window`, each of a protocol of its own that a type of the app fulfills.
		var addedPlaces = 0

		static let window = "@Instantiated let window: any Window"
		static let windowOnlyIfAvailable = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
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
		/// `Lamp`. `Passage` owns a place of each kind.
		static func loop(ofHalls halls: Int, kindsOfPlace: Int = 1) -> App {
			App(
				testDescription: "a way round of \(halls) types that make the value",
				types: [
					("Passage", nil, [window] + (1..<kindsOfPlace).map { "@Instantiated let window\($0): any Window\($0)" } + ["@Instantiated let room: Instantiator<Room>"]),
					("Room", nil, ["@Instantiated let hall: Hall0", "@Instantiated let passage: Passage"]),
					("House", nil, ["@Instantiated let room: Room", lamp]),
				] + (0..<halls).map { ("Hall\($0)", nil, [lamp, $0 == halls - 1 ? "@Instantiated let passage: Passage" : "@Instantiated let hall: Hall\($0 + 1)"]) },
				addedPlaces: kindsOfPlace - 1,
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
			\(porchStandsBesideHouse ? "" : "// module: Porches package: shop\n\(Self.porch)\n")\
			// module: Houses package: shop
			\(porchStandsBesideHouse ? Self.porch : "import Porches")
			public protocol Window: Sendable {}
			\((0..<addedPlaces).map { "public protocol Window\($0 + 1): Sendable {}\n" }.joined())\
			\(Self.type("Lamp", []))
			\(types.map { Self.type($0.name, isLibraryType: $0.name == "House", conformance: $0.conformance, $0.declarations) }.joined(separator: "\n"))
			// module: App package: shop
			import Houses
			\(porchStandsBesideHouse ? "" : "import Porches\n")\
			\(Self.type("Pane", conformance: "Window", [paneRequiresLamp ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\((0..<addedPlaces).map { Self.type("Pane\($0 + 1)", conformance: "Window\($0 + 1)", ["@Received let lamp: Lamp"]) + "\n" }.joined())\
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		private static let porch = """
		public protocol Post: Sendable {}
		\(type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
		"""

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: conformance, declarations)
		}
	}

	/// An app that is refused, with what its error names.
	struct RefusedApp: CustomTestStringConvertible {
		var testDescription: String {
			app.testDescription
		}

		let app: App
		/// The place that the app’s type fills, as the error names it.
		let place: String
		/// The type of the loop that makes the `Lamp`, and the line where it does as written.
		let typeWithLamp: String
		let lineOfLamp: Int
		/// The types from which a first round reaches `Passage`, one error each.
		let typesEntering: [String]

		static let all = [
			RefusedApp(
				app: App(
					testDescription: "two ways into the loop, of which one leads through another library’s place",
					types: [
						("Passage", nil, ["@Instantiated let porch: Instantiator<Porch>", App.windowOnlyIfAvailable, "@Instantiated let hall: Instantiator<Hall>"]),
						("Hall", nil, [App.lamp, "@Instantiated let passage: Passage"]),
						("Pole", "Post", ["@Instantiated let passage: Passage"]),
						("House", nil, [App.lamp, "@Instantiated let hall: Hall", "@Instantiated let porch: Instantiator<Porch>"]),
					],
				),
				place: "`Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`)",
				typeWithLamp: "Hall",
				lineOfLamp: 18,
				typesEntering: ["Hall", "Pole"],
			),
			RefusedApp(
				app: App(
					testDescription: "the same with the place on what fills the other library’s place",
					types: [
						("Passage", nil, ["@Instantiated let porch: Instantiator<Porch>", "@Instantiated let hall: Instantiator<Hall>"]),
						("Hall", nil, [App.lamp, "@Instantiated let passage: Passage"]),
						("Pole", "Post", [App.windowOnlyIfAvailable, "@Instantiated let passage: Passage"]),
						("House", nil, [App.lamp, "@Instantiated let hall: Hall", "@Instantiated let porch: Instantiator<Porch>"]),
					],
				),
				place: "`Pole`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`)",
				typeWithLamp: "Hall",
				lineOfLamp: 17,
				typesEntering: ["Hall", "Pole"],
			),
			RefusedApp(
				app: App(
					testDescription: "a Sendable builder of another library type on one of two ways round",
					types: [
						("Room", nil, [App.lamp, "@Instantiated let hall: Hall"]),
						("Hall", nil, ["@Instantiated let passage: Passage", "@Instantiated let porch: SendableInstantiator<Porch>"]),
						("Passage", nil, [App.window, "@Instantiated let room: Instantiator<Room>"]),
						("Pole", "Post", ["@Received let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>"]),
						("House", nil, ["@Instantiated let room: Room", App.lamp]),
					],
					porchStandsBesideHouse: true,
				),
				place: "`Passage`’s `window: any Window` (`window` of `windowBuilder_post_hall_passage`)",
				typeWithLamp: "Room",
				lineOfLamp: 16,
				typesEntering: ["Hall"],
			),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
