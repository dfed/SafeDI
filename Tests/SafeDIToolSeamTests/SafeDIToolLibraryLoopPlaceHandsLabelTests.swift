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

	@Test(arguments: (App.all + App.withLevelOnEachStep + App.whoseBuilderIsHandedTheLamp + [App.makerBuiltForTwoProperties, App.twoLoopsOfWhichOneMakesAnotherValue, App.loopBesideOneThatLeadsToNoPlace, App.separateLoops(2)]).flatMap { [$0, $0.whosePaneRequiresTheLamp] }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenPlaceOnLoopHandsWhatTheLoopMakesAnew(app: App, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed)
	}

	/// The maker of the value builds what leads round before it as written, where the app still gets an error, and after it with
	/// the properties in reverse.
	@Test(arguments: RefusedApp.all.filter { $0.lineOfLampReversed == nil }.flatMap { [$0.app, $0.app.whosePaneRequiresTheLamp] }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheValueOfItsRound_whenTheLoopMakesItBesideWhatLeadsRound(app: App, reversed: Bool) async throws {
		try await compareWithOneModule(app, reversed: reversed, openUntil: reversed ? nil : "Whether such an app builds still depends on the order of the properties (left to the release after 2.4.7).")
	}

	/// Where some step of the loop comes back without a level of its own, a round’s place is handed the level of a round before,
	/// so an app that builds could leave the window out in later rounds or give its pane an older lamp.
	@Test(arguments: RefusedApp.all.flatMap { refused in [false, true].compactMap { refused.lineOfLamp(reversed: $0) == nil ? nil : (refused, $0) } })
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenStepOfTheLoopHandsOnTheLevelOfAnEarlierRound(refused: RefusedApp, reversed: Bool) async {
		for app in [refused.app, refused.app.whosePaneRequiresTheLamp] {
			let ownTree = LibraryOwnTreeApp(name: "loop-place-hands-earlier-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			let lamp = app.paneRequiresLamp ? "Lamp" : "Lamp?"
			let received = app.paneRequiresLamp ? "@Received" : "@Received(onlyIfAvailable: true)"
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				refused.typesEntering.map { typeEntering in
					"""
					\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: \(lamp)`, which `\(refused.typeWithLamp)` declares between where `\(typeEntering)` instantiates `\(refused.typeBuiltAgain.lowercased()): \(refused.typeBuiltAgain)` and where `\(refused.typeReentering)` instantiates it again. Inline, the `\(refused.typeBuiltAgain)` built again receives `\(refused.typeWithLamp)`’s `lamp`, but SafeDI hands the builder for \(refused.place) the same values at every level of that cycle. Declare `\(received) let lamp: \(lamp)` on `\(refused.typeBuiltAgain)`, so each `\(refused.typeBuiltAgain)` receives the `lamp` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
					\(fixtures["Houses"]!["Houses.swift"]):\(refused.lineOfLamp(reversed: reversed)!):2: note: `\(refused.typeWithLamp)` declares `lamp: Lamp` here.
					"""
				}.joined(separator: "\n")
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
	}

	/// The way in stands in a `@Sendable` function, which can’t read the `Lamp` that `House` makes outside it. A later round
	/// makes a `Lamp` of its own, which its place hands on, so an app that builds would leave the first round’s out.
	@Test(arguments: App.enteredThroughSendableBuilder, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsError_whenFirstRoundStandsInSendableFunctionThatCannotReadTheValue(loop: App, reversed: Bool) async {
		for app in [loop, loop.whosePaneRequiresTheLamp] {
			let ownTree = LibraryOwnTreeApp(name: "loop-entered-through-sendable-builder", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: \(app.paneRequiresLamp ? "Lamp" : "Lamp?")`, which `House` declares outside the `@Sendable` function that builds `hall: SendableInstantiator<Hall>`, and SafeDI hands the builder for `Hall`’s `window: any Window` (`window` of `windowSendableBuilder`) only what that function binds. Instantiate `lamp` outside `House` and declare `@Received let lamp: Lamp` on `House`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.
				\(fixtures["Houses"]!["Houses.swift"]):\(loop.lineOfHousesLamp(reversed: reversed)):2: note: `House` declares `lamp: Lamp` here.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		}
	}

	/// `Room` forwards a value declared as an optional, which each round’s place then holds as declared. That says nothing about a
	/// value that only some of the ways to a place bind.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsTypeTheForwardedValueOfItsRound_whenTheValueIsDeclaredAsAnOptional(reversed: Bool) async throws {
		func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: String...) -> String {
			App.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, declarations)
		}
		let app = LibraryOwnTreeApp(
			name: "loop-forwards-optional-value",
			text: """
			// module: Houses package: shop
			public protocol Window: Sendable {}
			public final class Note: Sendable {
				public init() {}
			}
			\(type("House", isLibraryType: true, "@Instantiated let roomBuilder: SendableInstantiator<Room>"))
			\(type("Room", "@Forwarded let note: Note?", "@Instantiated let hall: LazilyInstantiated<Hall>", "@Instantiated let den: LazilyInstantiated<Den>"))
			\(type("Hall", "@Instantiated let roomBuilder: SendableInstantiator<Room>", "@Received let note: Note?", "@Instantiated let window: any Window"))
			\(type("Den", "@Instantiated let roomBuilder: SendableInstantiator<Room>"))
			// module: App package: shop
			import Houses
			\(type("Pane", conformance: "Window", "@Received(onlyIfAvailable: true) let note: Note?"))
			\(type("Root", isRoot: true, "@Instantiated let house: House"))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: """
			{ () -> [Bool] in
				func open(_ builder: SendableInstantiator<Room>, note: Note?) -> (room: Room, isHandedNote: Bool) {
					let room = builder.instantiate(note)
					return (room, (room.hall.instance.window as! Pane).note === note)
				}
				let first = open(Root().house.roomBuilder, note: Note())
				let second = open(first.room.hall.instance.roomBuilder, note: Note())
				let without = open(second.room.den.instance.roomBuilder, note: nil)
				let last = open(without.room.hall.instance.roomBuilder, note: Note())
				return [first, second, without, last].map(\\.isHandedNote)
			}()
			""",
		)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: App, reversed: Bool, openUntil: String? = nil) async throws {
		let ownTree = LibraryOwnTreeApp(name: "loop-place-hands-label", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeBlockerTests.expectingKnownIssue(openUntil) {
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
				name: ownTree.name,
				modules: ownTree.modules(reversed: reversed),
				oneModule: ownTree.oneModule(reversed: reversed),
				probe: ownTree.probe,
				limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
				filesToDelete: &files,
			)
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
		#expect(steps == [230, 334, 542])
	}

	/// The library writes each type of the loop a level for each kind of place that the type leads to, and the way round is
	/// looked at once for each kind. With eight kinds, one more costs up to a fifth more than with two,
	/// so this isn’t a straight line yet.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToLevels_whenLoopOfManyTypesLeadsToManyKindsOfPlace() async throws {
		var steps = [Int]()
		for (halls, kindsOfPlace) in [(4, 1), (4, 2), (4, 4), (4, 8), (8, 1), (8, 2), (8, 4), (8, 8)] {
			try await steps.append(stepsOfValuesMadeAnew(in: .loop(ofHalls: halls, kindsOfPlace: kindsOfPlace)))
		}
		#expect(steps == [230, 350, 602, 1_154, 334, 502, 850, 1_594])
	}

	/// Each loop leads to a kind of place of its own, for which only that loop is read: 149 steps. Beside them each place reads what
	/// `House` binds, which the library’s signature lists for each of its places: three steps for each loop there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewAsTheSquareOfLoops_whenEachLeadsToAKindOfPlaceOfItsOwn() async throws {
		var steps = [Int]()
		for loops in [4, 8, 16] {
			try await steps.append(stepsOfValuesMadeAnew(in: .separateLoops(loops)))
		}
		#expect(steps == [596, 1_272, 2_912])
	}

	/// `House` enters the loop at both ends, and `Passage` holds no `Lamp`. What each way into the loop passes is found by
	/// reading the library’s tree once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsOfEarlierRoundsInProportionToTypes_whenLoopIsEnteredAtTwoTypes() async {
		var steps = [Int]()
		for halls in [4, 8, 16] {
			await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopEnteredAtTwoTypes(ofHalls: halls)))
		}
		#expect(steps == [705, 1_165, 2_085])
	}

	/// Each type of the loop hands on a level without the values that it makes later. Only for a value that `House` makes too
	/// is it looked up how far the older one gets round the loop and beneath it, once per type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateInProportionToTypes_whenEachTypeMakesItsValuesAfterTheNextType() async {
		var steps = [Int]()
		for halls in [4, 8, 16] {
			await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopMakingValuesLate(ofHalls: halls)))
		}
		// Reading which types a loop builds again reads each declaration once more, so each type adds a constant to these steps.
		#expect(steps == [860, 1_360, 2_360])
	}

	/// `House` makes more and more of the values that the loop makes late, for which the older ones are looked up. All of them
	/// are followed round the loop together, so each adds what it takes to bind it, whatever the number of types.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateOncePerType_whenTypesAndValuesGrow() async {
		var steps = [Int]()
		for halls in [8, 16, 32] {
			for values in [1, 4, 8] {
				await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopMakingValuesLate(ofHalls: halls, ofWhichHouseMakes: values)))
			}
		}
		#expect(steps == [1_375, 1_420, 1_480, 2_375, 2_420, 2_480, 4_375, 4_420, 4_480])
	}

	/// `Passage` leads to more and more types beneath the loop, whose levels lack the late values too. Each of them adds the same,
	/// however many of those values `House` makes.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateOncePerType_whenTypesBeneathTheLoopAndValuesGrow() async {
		var steps = [Int]()
		for nooks in [8, 16, 32] {
			for values in [1, 8] {
				await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopMakingValuesLate(ofHalls: 8, ofWhichHouseMakes: values, leadingTo: nooks)))
			}
		}
		#expect(steps == [2_085, 2_190, 2_765, 2_870, 4_125, 4_230])
	}

	/// `Passage` has more and more kinds of place, `House` makes more and more of the late values, and more and more types are on
	/// the loop. The older values are followed round the loop once for each kind of place, all together: the work grows with the
	/// kinds of place times the sum of the loop's types and the late values, and a type and a value never multiply each other.
	/// `growth-debt.md` lists it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateOncePerKindOfPlace_whenKindsOfPlaceAndValuesGrow() async {
		var steps = [Int]()
		for halls in [4, 8] {
			for (kindsOfPlace, values) in [(2, 2), (4, 2), (2, 4), (4, 4), (8, 8)] {
				await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopMakingValuesLate(ofHalls: halls, ofWhichHouseMakes: values, kindsOfPlace: kindsOfPlace)))
			}
		}
		#expect(steps == [
			1_500, 2_780, 1_540, 2_840, 5_920,
			2_340, 4_300, 2_380, 4_360, 8_760,
		])
	}

	/// Each `Hall` leads back to the one before it, so what the last one lacks needs a pass for each of them to reach the first.
	/// Only the types that were handed something new take part in a pass, so all passes together take steps in proportion to the
	/// types. A walk that looked at every type in each pass took steps in proportion to their square.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateInProportionToTypes_whenEachTypeLeadsBackToTheOneBefore() async throws {
		var steps = [Int]()
		for halls in [8, 16, 32] {
			try await steps.append(stepsOfValuesMadeAnew(in: .typesLeadingBackToTheOneBefore(count: halls)))
		}
		#expect(steps == [614, 1_158, 2_246])
	}

	/// More than 64 labels take a second word of each type’s set, and the values of every `Hall` are still followed together.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeLateInProportionToTypes_whenMoreThanSixtyFourValuesAreMadeLate() async {
		var steps = [Int]()
		for halls in [66, 132] {
			await steps.append(stepsOfValuesMadeAnew(inRefusedApp: .loopMakingValuesLate(ofHalls: halls, ofWhichHouseMakes: 65)))
		}
		// Each `Hall` makes a value of its own, so the second size needs four words for its labels where the first needs three.
		#expect(steps == [10_965, 23_050])
	}

	/// `Room` makes more and more values before the next type, `House` makes them too and enters the loop past `Room`, `Passage` has
	/// more and more kinds of place, and more and more types stand between. The values of earlier rounds are followed round the loop
	/// once for each kind of place, all together, so doubling the types, the values and the kinds takes no more than four times the steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesOfEarlierRoundsOncePerKindOfPlace_whenTypesValuesAndKindsOfPlaceGrow() async throws {
		var steps = [Int]()
		for (halls, values, kindsOfPlace) in [(4, 4, 2), (8, 4, 2), (4, 8, 2), (4, 4, 4), (8, 8, 4), (16, 16, 8)] {
			try await steps.append(stepsOfValuesMadeAnew(in: .loopMakingValuesEarly(ofHalls: halls, values: values, kindsOfPlace: kindsOfPlace)))
		}
		#expect(steps == [576, 832, 656, 1_064, 1_656, 5_448])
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

	/// The same for an app that `generate` refuses once it has written the library.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsOfValuesMadeAnew(inRefusedApp app: App) async -> Int {
		let ownTree = LibraryOwnTreeApp(name: "long-loop-entered-at-two-types", text: app.text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		await #expect(throws: (any Error).self) {
			try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: ownTree.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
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
		var paneReadsBulb = false
		/// `Porch` is a library type of `House`’s module, not of the one beneath.
		var porchStandsBesideHouse = false
		/// Places beside `window`, each of a protocol of its own that a type of the app fulfills.
		var addedPlaces = 0

		static let window = "@Instantiated let window: any Window"
		static let windowOnlyIfAvailable = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		static let lamp = "@Instantiated let lamp: Lamp"
		static let lampOnlyIfAvailable = "@Received(onlyIfAvailable: true) let lamp: Lamp?"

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
			App(
				testDescription: "a Sendable builder of another library type on one of two ways round",
				types: [
					("Room", nil, [lamp, "@Instantiated let hall: Hall"]),
					("Hall", nil, ["@Instantiated let passage: Passage", "@Instantiated let porch: SendableInstantiator<Porch>"]),
					("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>"]),
					("Pole", "Post", ["@Received let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>"]),
					("House", nil, ["@Instantiated let room: Room", lamp]),
				],
				porchStandsBesideHouse: true,
			),
		]

		/// Loops with two ways in. Each step hands on a level of its own.
		static let withLevelOnEachStep = [
			App(
				testDescription: "a loop entered at both of its types, one of which makes the value",
				types: [
					("Room", nil, ["@Instantiated let passage: Passage", lamp]),
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", window]),
					("House", nil, ["@Instantiated let passage: Passage", lamp, "@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "the same with a type beside the loop that reads the value",
				types: [
					("Nook", nil, [lamp]),
					("Room", nil, ["@Instantiated let passage: Passage", "@Instantiated let nook: Nook", lamp]),
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", window]),
					("House", nil, ["@Instantiated let passage: Passage", lamp, "@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "a loop entered at the two types between which the place’s owner stands",
				types: [
					("Hall", nil, [window, "@Instantiated let passage: Instantiator<Passage>"]),
					("Passage", nil, ["@Instantiated let room: Room", lamp]),
					("Room", nil, ["@Instantiated let hall: Hall"]),
					("House", nil, [lamp, "@Instantiated let passage: Passage", "@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "two ways into the loop, of which one leads through another library’s place",
				types: [
					("Passage", nil, ["@Instantiated let porch: Instantiator<Porch>", windowOnlyIfAvailable, "@Instantiated let hall: Instantiator<Hall>"]),
					("Hall", nil, [lamp, "@Instantiated let passage: Passage"]),
					("Pole", "Post", ["@Instantiated let passage: Passage"]),
					("House", nil, [lamp, "@Instantiated let hall: Hall", "@Instantiated let porch: Instantiator<Porch>"]),
				],
			),
			App(
				testDescription: "the same with the place on what fills the other library’s place",
				types: [
					("Passage", nil, ["@Instantiated let porch: Instantiator<Porch>", "@Instantiated let hall: Instantiator<Hall>"]),
					("Hall", nil, [lamp, "@Instantiated let passage: Passage"]),
					("Pole", "Post", [windowOnlyIfAvailable, "@Instantiated let passage: Passage"]),
					("House", nil, [lamp, "@Instantiated let hall: Hall", "@Instantiated let porch: Instantiator<Porch>"]),
				],
			),
		]

		/// Loops in which a type builds the builder that leads round, and what makes the next level is handed a `Lamp` that the type
		/// is handed itself. A builder that the app keeps holds no other `Lamp`.
		static let whoseBuilderIsHandedTheLamp = [
			App(
				testDescription: "the builder’s type takes the value itself, and builds nothing after the builder",
				types: [
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", lampOnlyIfAvailable]),
					("Room", nil, [lamp, "@Instantiated let passage: Passage", window]),
					("House", nil, ["@Instantiated let passage: Instantiator<Passage>", "@Instantiated let room: Room"]),
				],
			),
			App(
				testDescription: "the builder’s type builds a type first whose level is handed the value too",
				types: [
					("Hall", nil, ["@Instantiated let door: Door", lampOnlyIfAvailable]),
					("Door", nil, [window, "@Instantiated let passage: Instantiator<Passage>", lamp]),
					("Passage", nil, ["@Instantiated let hall: Hall", "@Instantiated let room: Room"]),
					("Room", nil, ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let door: Door"]),
					("House", nil, ["@Instantiated let passage: Passage", "@Instantiated let hall: Hall"]),
				],
			),
		]

		/// `Passage` hands `Room` the level that `Room` was handed, and `Pole` opens one for it. Both ways round make the `Lamp`.
		static let makerBuiltForTwoProperties = App(
			testDescription: "two ways round to the maker of the value, of which one leads through another library’s place",
			types: [
				("Hall", nil, ["@Instantiated let room: Instantiator<Room>"]),
				("Room", nil, ["@Instantiated let passage: Passage", lamp]),
				("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: Instantiator<Porch>"]),
				("Pole", "Post", ["@Instantiated let room: Room"]),
				("House", nil, ["@Instantiated let hall: Hall", lamp]),
			],
		)

		/// `Attic` and `Loft` go round without `Room`, so what they are handed holds no `Bulb`, and `Room` makes one in each round.
		static let twoLoopsOfWhichOneMakesAnotherValue = App(
			testDescription: "two loops, of which one makes a value that the other never binds",
			types: [
				("Room", nil, ["@Instantiated let bulb: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
				("Passage", nil, ["@Instantiated let room: Instantiator<Room>", lamp, "@Instantiated let attic: Attic"]),
				("Attic", nil, ["@Instantiated let loft: Loft"]),
				("Loft", nil, ["@Instantiated let attic: Instantiator<Attic>", window, lamp]),
				("House", nil, [lamp, "@Instantiated let room: SendableInstantiator<Room>", "@Instantiated let loft: Loft"]),
			],
			paneReadsBulb: true,
		)

		static let enteredThroughSendableBuilder = [
			App(
				testDescription: "a loop of two types",
				types: [
					("Passage", nil, ["@Instantiated let hall: Hall", lamp]),
					("Hall", nil, ["@Instantiated let passage: Instantiator<Passage>", window]),
					("House", nil, ["@Instantiated let hall: SendableInstantiator<Hall>", lamp]),
				],
			),
			App(
				testDescription: "a loop of three types, also entered through a plain builder",
				types: [
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", lamp]),
					("Room", nil, ["@Instantiated let hall: Hall"]),
					("Hall", nil, ["@Instantiated let passage: Instantiator<Passage>", window]),
					("House", nil, ["@Instantiated let hall: SendableInstantiator<Hall>", lamp, "@Instantiated let room: Instantiator<Room>"]),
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

		/// The types of the second loop make a `Lamp` in each round too, and nothing there leads to a place.
		static let loopBesideOneThatLeadsToNoPlace = App(
			testDescription: "a loop beside another that makes the value too and leads to no place",
			types: [
				("Hall", nil, [lamp, "@Instantiated let passage: Passage"]),
				("Passage", nil, [window, "@Instantiated let room: Instantiator<Room>"]),
				("Room", nil, ["@Instantiated let hall: Hall", "@Instantiated let passage: Passage"]),
				("Barn", nil, ["@Instantiated let field: Field", lamp]),
				("Field", nil, ["@Instantiated let barn: Instantiator<Barn>"]),
				("House", nil, ["@Instantiated let room: Room", "@Instantiated let barn: Barn", "@Instantiated let field: Field", lamp]),
			],
		)

		/// `count` loops that share no type, each as `loop(ofHalls:)` with one type that makes a `Lamp` and a kind of place of its own.
		static func separateLoops(_ count: Int) -> App {
			App(
				testDescription: "\(count) loops that each lead to a kind of place of their own",
				types: (0..<count).flatMap { number -> [(name: String, conformance: String?, declarations: [String])] in
					[
						("Passage\(number)", nil, [number == 0 ? window : "@Instantiated let window\(number): any Window\(number)", "@Instantiated let room: Instantiator<Room\(number)>"]),
						("Room\(number)", nil, ["@Instantiated let hall: Hall\(number)", "@Instantiated let passage: Passage\(number)"]),
						("Hall\(number)", nil, [lamp, "@Instantiated let passage: Passage\(number)"]),
					]
				} + [("House", nil, (0..<count).map { "@Instantiated let room\($0): Room\($0)" } + [lamp])],
				addedPlaces: count - 1,
			)
		}

		/// `RefusedApp.hallBuiltBeforeTheLamp` with `halls` types in place of `Hall`, each of which makes a `Bulb` of its own after
		/// the next type. `House` makes the first `valuesOfHouse` of those too. `Passage` leads to
		/// `nooks` types that never lead back, of which the last has a place too. `Passage` owns a place of each kind.
		/// `Room` makes `values` before it builds the next type, and `House` makes them too.
		static func loopMakingValuesEarly(ofHalls halls: Int, values: Int, kindsOfPlace: Int) -> App {
			let bulbs = (0..<values).map { "@Instantiated let bulb\($0): Lamp" }
			let loop: [(name: String, conformance: String?, declarations: [String])] = (0..<halls).map { ("Hall\($0)", nil, [$0 == halls - 1 ? "@Instantiated let passage: Passage" : "@Instantiated let hall: Hall\($0 + 1)"]) }
			let places = [windowOnlyIfAvailable] + (1..<kindsOfPlace).map { "@Instantiated let window\($0): any Window\($0)" }
			return App(
				testDescription: "a way round of \(halls) types whose first makes values before the next type",
				types: [
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>"] + places),
					("Room", nil, bulbs + ["@Instantiated let hall: Hall0"]),
					("House", nil, bulbs + ["@Instantiated let hall: Instantiator<Hall0>", lamp]),
				] + loop,
				addedPlaces: kindsOfPlace - 1,
			)
		}

		static func loopMakingValuesLate(ofHalls halls: Int, ofWhichHouseMakes valuesOfHouse: Int = 0, leadingTo nooks: Int = 0, kindsOfPlace: Int = 1) -> App {
			let valuesMadeToo = (0..<valuesOfHouse).map { "@Instantiated let bulb\($0): Lamp" }
			let loop: [(name: String, conformance: String?, declarations: [String])] = (0..<halls).map { ("Hall\($0)", nil, [$0 == halls - 1 ? "@Instantiated let passage: Passage" : "@Instantiated let hall: Hall\($0 + 1)", "@Instantiated let bulb\($0): Lamp"]) }
			let beneathTheLoop: [(name: String, conformance: String?, declarations: [String])] = (0..<nooks).map { ("Nook\($0)", nil, [$0 == nooks - 1 ? windowOnlyIfAvailable : "@Instantiated let nook: Nook\($0 + 1)"]) }
			let otherPlaces: [String] = (1..<kindsOfPlace).map { "@Instantiated let window\($0): any Window\($0)" }
			let firstNook: [String] = nooks == 0 ? [] : ["@Instantiated let nook: Nook0"]
			return App(
				testDescription: "a way round of \(halls) types that make values after the next type",
				types: [
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", windowOnlyIfAvailable] + otherPlaces + firstNook),
					("Room", nil, ["@Instantiated let hall: Hall0", lamp]),
					("House", nil, ["@Instantiated let hall: Instantiator<Hall0>", lamp] + valuesMadeToo),
				] + loop + beneathTheLoop,
				addedPlaces: kindsOfPlace - 1,
			)
		}

		/// `count` types that each build the next one and lead back to the one before. The last opens `Room`, which builds it again
		/// before it makes its `Lamp`, and the first holds the place’s owner.
		static func typesLeadingBackToTheOneBefore(count: Int) -> App {
			App(
				testDescription: "\(count) types that each lead back to the one before",
				types: [
					("Passage", nil, [windowOnlyIfAvailable]),
					("Room", nil, ["@Instantiated let hall: Hall\(count - 1)", lamp]),
					("House", nil, ["@Instantiated let hall: Instantiator<Hall0>", lamp]),
				] + (0..<count).map { hall in
					(
						"Hall\(hall)",
						nil,
						[
							hall == count - 1 ? "@Instantiated let room: Instantiator<Room>" : "@Instantiated let next: Hall\(hall + 1)",
							hall == 0 ? "@Instantiated let passage: Passage" : "@Instantiated let previous: Instantiator<Hall\(hall - 1)>",
						],
					)
				},
			)
		}

		/// `halls` ways round from `Passage`, which owns the place, each through a type that makes a `Lamp`. `House` builds
		/// `Passage` and the first of them.
		static func loopEnteredAtTwoTypes(ofHalls halls: Int) -> App {
			App(
				testDescription: "a loop of \(halls) ways round, entered at two types",
				types: [("Passage", nil, [window] + (0..<halls).map { "@Instantiated let hall\($0): Instantiator<Hall\($0)>" })]
					+ (0..<halls).map { ("Hall\($0)", nil, ["@Instantiated let passage: Passage", lamp]) }
					+ [("House", nil, ["@Instantiated let passage: Passage", "@Instantiated let hall0: Hall0", lamp])],
			)
		}

		/// The line where `House` makes its `Lamp`, in an app of `enteredThroughSendableBuilder`.
		func lineOfHousesLamp(reversed: Bool) -> Int {
			let linesBeforeHouse = 11 + types.dropLast().reduce(0) { $0 + $1.declarations.count + 4 }
			return linesBeforeHouse + (reversed ? types[types.count - 1].declarations.reversed() : types[types.count - 1].declarations).firstIndex(of: Self.lamp)!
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
			\(Self.type("Pane", conformance: "Window", [paneRequiresLamp ? "@Received let lamp: Lamp" : "@Received(onlyIfAvailable: true) let lamp: Lamp?"] + (paneReadsBulb ? ["@Received(onlyIfAvailable: true) let bulb: Lamp?"] : [])))
			\((0..<addedPlaces).map { Self.type("Pane\($0 + 1)", conformance: "Window\($0 + 1)", ["@Received let lamp: Lamp"]) + "\n" }.joined())\
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		private static let porch = """
		public protocol Post: Sendable {}
		\(type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
		"""

		fileprivate static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, _ declarations: [String]) -> String {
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
		/// The type of the loop that makes the `Lamp`, and the line where it does as written and with every type’s properties in
		/// reverse, `nil` where the app builds then.
		let typeWithLamp: String
		let lineOfLamp: Int
		let lineOfLampReversed: Int?
		/// The type that the loop comes back to, and the one that builds it again.
		var typeBuiltAgain = "Passage"
		var typeReentering = "Hall"
		/// The types from which a first round reaches `typeBuiltAgain`, one error each.
		let typesEntering: [String]

		func lineOfLamp(reversed: Bool) -> Int? {
			reversed ? lineOfLampReversed : lineOfLamp
		}

		static let all = [
			RefusedApp(
				app: App(
					testDescription: "a loop entered at the type that builds the maker of the value again",
					types: [
						("Room", nil, ["@Instantiated let passage: Passage", App.lamp]),
						("Passage", nil, ["@Instantiated let room: Instantiator<Room>", App.window]),
						("House", nil, ["@Instantiated let passage: Passage", App.lamp]),
					],
				),
				place: "`Passage`’s `window: any Window` (`window` of `windowBuilder`)",
				typeWithLamp: "Room",
				lineOfLamp: 12,
				lineOfLampReversed: 11,
				typeReentering: "Room",
				typesEntering: ["House"],
			),
			hallBuiltBeforeTheLamp,
			placeBeneathTheLoop(
				testDescription: "a place beneath the loop, which is entered at two types",
				heldByPassage: "@Instantiated let nook: Nook",
				owner: ("Nook", nil, [App.window]),
			),
			placeBeneathTheLoop(
				testDescription: "the same on what fills another library’s place beneath the loop",
				heldByPassage: "@Instantiated let porch: Porch",
				owner: ("Pole", "Post", [App.window]),
			),
		]

		/// `owner` stands beneath `Passage` and never leads back to the loop. `House` enters the loop at `Hall` and `Passage`, so
		/// each type on it has a level of its own. As written `Room` builds `Hall` before the `Lamp`, so the level that it hands on
		/// lacks the `Lamp`, and with the properties in reverse it holds it.
		private static func placeBeneathTheLoop(testDescription: String, heldByPassage: String, owner: (name: String, conformance: String?, declarations: [String])) -> RefusedApp {
			RefusedApp(
				app: App(
					testDescription: testDescription,
					types: [
						("Passage", nil, ["@Instantiated let room: Instantiator<Room>", heldByPassage]),
						("Room", nil, ["@Instantiated let hall: Hall", App.lamp]),
						("Hall", nil, ["@Instantiated let passage: Passage"]),
						owner,
						("House", nil, ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Passage", App.lamp]),
					],
				),
				place: "`\(owner.name)`’s `window: any Window` (`window` of `windowBuilder`)",
				typeWithLamp: "Room",
				lineOfLamp: 18,
				lineOfLampReversed: nil,
				typesEntering: ["Hall", "House"],
			)
		}

		/// `House` enters the loop at `Hall` alone, so in neither order does `Room` open a level for it.
		static let hallBuiltBeforeTheLamp = RefusedApp(
			app: App(
				testDescription: "a type of the loop that makes the value after what leads round",
				types: [
					("Passage", nil, ["@Instantiated let room: Instantiator<Room>", App.windowOnlyIfAvailable]),
					("Room", nil, ["@Instantiated let hall: Hall", App.lamp]),
					("Hall", nil, ["@Instantiated let passage: Passage"]),
					("House", nil, ["@Instantiated let hall: Instantiator<Hall>", App.lamp]),
				],
			),
			place: "`Passage`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`)",
			typeWithLamp: "Room",
			lineOfLamp: 18,
			lineOfLampReversed: 17,
			typesEntering: ["Hall"],
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
