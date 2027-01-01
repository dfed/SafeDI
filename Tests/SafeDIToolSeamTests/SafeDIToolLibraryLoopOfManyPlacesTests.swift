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

/// How the work on a library’s loop grows where many types of it have many kinds of place, and the loop comes back through what
/// fills another library type’s place, so that each place asks what the way round hands on.
struct SafeDIToolLibraryLoopOfManyPlacesTests: ~Copyable {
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

	/// The kinds of place that one type declares have the same ways to them, so the walks round the loop are made once for them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksRoundTheLoopOnceForThePlacesOfAType_whenEachTypeOfTheLoopDeclaresPlacesOfManyKinds() async throws {
		var steps = [[Int]]()
		for kindCount in [2, 4, 8] {
			try await steps.append(stepsRoundTheLoop(in: Self.loop(ofTypes: 4, kindsOfPlaceOfEach: kindCount)))
		}
		// Fewer than four times as many for twice the kinds: each place is still told each label bound on its way. Which types the loop
		// builds again is read once from its declarations, one for each kind of place of a type. The labels that a `Sendable` level takes
		// are read once too, a small part of the first count.
		#expect(steps == [[4_014, 2_789], [9_266, 6_534], [25_290, 18_020]])
	}

	/// What a level that is passed along lacks is found in one walk of the loop for the levels of all its types. Followed for
	/// each type by itself, it took every step again for each of them, for every label that the loop binds.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksRoundTheLoopOnceForEachLabelItBinds_whenItsLastTypeDeclaresPlaces() async throws {
		var steps = [[Int]]()
		for typeCount in [4, 8, 16] {
			try await steps.append(stepsRoundTheLoop(in: Self.loopOpenedAtEachType(ofTypes: typeCount, kindsOfPlace: 2)))
		}
		// Fewer than four times as many for twice the types: each round tells the places what every type of the loop binds.
		#expect(steps == [[3_482, 1_442], [9_334, 3_882], [29_006, 12_698]])
	}

	/// Every type of the loop but the last declares a place of one kind, and the last makes more and more values before it leads back.
	/// What a level that no round opened leaves `nil` is found in one walk of the loop for all the places together, and the values are
	/// listed once for all that are told of the same.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsTheLoopAndItsHiddenValuesOnce_whenPlacesInsideFillAndHiddenValuesGrowTogether() async throws {
		var steps = [[Int]]()
		for (placeCount, valueCount) in [(4, 4), (8, 4), (4, 8), (8, 8), (16, 16)] {
			try await steps.append(self.steps([.findingValuesMadeAnew, .orderingHiddenValuesOfOwnPlaces], in: Self.loopThroughFill(ofTypes: placeCount, values: valueCount)))
		}
		// Twice the places and the values take less than twice the steps. A pass that starts from the levels the pass before found
		// and finds others tells the places what the loop hands on in both of its readings.
		#expect(steps == [[427, 6], [611, 6], [527, 6], [711, 6], [1_279, 6]])
	}

	/// `Pole` opens more and more types that each open `Room` and its place again. The ways to the place tell what `Pole` opens in as
	/// many forms as there are types, which differ only in the type that opens `Room` again. Each form is hashed once and hardly ever
	/// compared with another, so twice the types take four times the steps, not eight.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesTheFormsOfAPlaceOnlyWithEqualOnes_whenManyTypesOpenItsOwnerAgain() async throws {
		var steps = [[Int]]()
		for cellarCount in [16, 32, 64] {
			try await steps.append(self.steps([.hashingFormsOfSeamWays], in: Self.placeOpenedAgainByManyTypes(cellarCount)))
		}
		#expect(steps == [[2_144], [8_384], [33_152]])
	}

	/// What the types on a way to a place bind is told with each way. The places beneath one level share those declarations, and
	/// the second reading, which such a loop needs, takes the first one's. Made for each way in each reading, they were most of
	/// what `generate` held in memory.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_sharesTheDeclarationsThatWaysTellOf_whenEachTypeOfTheLoopLeadsToManyKindsOfPlace() async throws {
		var declarationsMade = [Int]()
		for (typeCount, kindCount) in [(4, 2), (8, 2), (16, 2), (8, 4), (8, 8), (16, 8)] {
			try await declarationsMade += steps([.makingDeclarationsPlacesLack], in: Self.loopOpenedAtEachType(ofTypes: typeCount, kindsOfPlace: kindCount))
		}
		// The ways tell of 654, 1,278, 3,678, 2,724, 6,120 and 15,720 in both readings together. Twice the types make three times as
		// many, as they do of what the ways tell, since each type is a way in with levels of its own; four times the kinds of place
		// make three times as many, where the ways tell of five times as many.
		#expect(declarationsMade == [134, 290, 890, 402, 818, 1_418])
	}

	/// Every screen of a library holds a toolbar whose menu, which the library fills, opens every screen again. Each call that leads
	/// back to a screen tells of what stands above its place, and of that the first of each property is kept. A declaration is
	/// compared with those of its own label alone; compared with all that were kept, 16 screens took ten times as many steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_comparesWhatCallsTellOfOnlyWithinALabel_whenEveryScreensToolbarOpensEveryScreen() async throws {
		var steps = [Int]()
		for screenCount in [4, 8, 16] {
			try await steps += self.steps([.comparingDeclarationsOfPresentingCalls], in: Self.screensThatShareAToolbar(screenCount))
		}
		// One for each declaration that a call tells of, whose number grows with the screens read, the calls that lead back to each
		// and what stands above them. The toolbar of a screen counts for each way that leads on through its own tree, where it isn't
		// made yet: at most five for each two screens, a smaller share of the whole the more screens there are.
		// So do the looks that tell which declarations a place passed up by several calls lacks. SafeDI always did that work, comparing
		// each with every other of its label, but this step didn’t count it before 217febee16, so they are no new growth: a release tool takes 376, 891
		// and 3,486 million instructions for an app of four, eight and sixteen screens, and the one of SafeDI 2.4.6 400, 940 and 5,153.
		#expect(steps == [708, 4_248, 28_272])
	}

	/// In the same library, each screen is read three times, and each reading calls all the others. The call of a screen is kept
	/// until that screen is read again.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesTheCallOfAScreenOnceForEachReadingOfIt_whenEveryScreensToolbarOpensEveryScreen() async throws {
		var steps = [Int]()
		for screenCount in [4, 8, 16] {
			try await steps += self.steps([.findingPlacesOfCalledLevels], in: Self.screensThatShareAToolbar(screenCount))
		}
		// Made again for every reading, the calls took 1,618, 17,278 and 217,462.
		#expect(steps == [556, 3_188, 20_836])
	}

	/// Each screen of a library's tour opens the next and a menu that opens the first again, so the way to the call in the Nth screen
	/// leads through the N screens before it. A place is told once of what each screen declares, whichever calls lead through it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatAScreenDeclaresOnceForEachPlace_whenEveryScreenOfATourLeadsBackToTheFirst() async throws {
		var steps = [[Int]]()
		for screenCount in [4, 8, 16] {
			try await steps.append(self.steps([.comparingDeclarationsOfPresentingCalls, .presentingPassedUpPlaces], in: Self.tour(ofScreens: screenCount)))
		}
		// Each of the N places looks up what the N calls tell of the screens above them by the declaring type. Compared with one another,
		// the declarations took 1,485, 8,813 and 65,709 steps.
		#expect(steps == [[1_785, 12_432], [6_045, 68_948], [22_053, 440_844]])
	}

	// MARK: Apps

	/// The last screen opens a frame of another library, whose place the first screen fills.
	private static func tour(ofScreens screenCount: Int) -> LibraryOwnTreeApp {
		let screens = (0..<screenCount).map { index -> String in
			let isFirst = index == 0
			let way = index < screenCount - 1 ? "@Instantiated let next: SendableInstantiator<Screen\(index + 1)>" : "@Instantiated let frame: SendableInstantiator<Frame>"
			let declarations = ["@Instantiated let banner: any Banner", way, "@Instantiated let menu: SendableInstantiator<Menu>"]
			return type.type("Screen\(index)", conformance: isFirst ? "Content" : nil, fulfilling: isFirst ? "Content" : nil, declarations)
		}
		return LibraryOwnTreeApp(name: "tour-of-screens", text: """
		// module: Frames package: shop
		public protocol Content: Sendable {}
		\(type.type("Frame", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Screen0\") let content: SendableErasedInstantiator<(), any Content>"]))
		// module: Tours package: shop
		import Frames
		public protocol Banner: Sendable {}
		\(["Tour", "Menu"].map { type.type($0, isLibraryType: true, ["@Instantiated let screen0: SendableInstantiator<Screen0>"]) }.joined(separator: "\n"))
		\(screens.joined(separator: "\n"))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func screensThatShareAToolbar(_ screenCount: Int) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "screens-that-share-a-toolbar", text: """
		// module: Toolbars package: shop
		public protocol MenuContent: Sendable {}
		\(type.type("Toolbar", isLibraryType: true, ["@Instantiated let menu: any MenuContent"]))
		// module: Screens package: shop
		import Toolbars
		public protocol Banner: Sendable {}
		\((0..<screenCount).map { type.type("Screen\($0)", isLibraryType: true, ["@Instantiated let toolbar: Toolbar", "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"]) }.joined(separator: "\n"))
		\(type.type("Menu", conformance: "MenuContent", fulfilling: "MenuContent", (0..<screenCount).map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" }))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self

	/// Each type of the loop declares places of its own kinds.
	private static func loop(ofTypes typeCount: Int, kindsOfPlaceOfEach kindCount: Int) -> LibraryOwnTreeApp {
		app(
			kindCount: typeCount * kindCount,
			rooms: (0..<typeCount).map { index in
				type.type("Room\(index)", (0..<kindCount).map { window(index * kindCount + $0) } + [index < typeCount - 1 ? "@Instantiated let next: Room\(index + 1)" : porch])
			},
			declarationsOfPole: ["@Instantiated let room: Instantiator<Room0>"],
		)
	}

	/// What fills `Porch`’s place opens each type of the loop, and the last one declares the places.
	private static func loopOpenedAtEachType(ofTypes typeCount: Int, kindsOfPlace kindCount: Int) -> LibraryOwnTreeApp {
		app(
			kindCount: kindCount,
			rooms: (0..<typeCount).map { index in
				type.type("Room\(index)", index < typeCount - 1 ? ["@Instantiated let next: Instantiator<Room\(index + 1)>"] : (0..<kindCount).map(window) + [porch])
			},
			declarationsOfPole: (0..<typeCount).map { "@Instantiated let room\($0): Instantiator<Room\($0)>" },
		)
	}

	/// `Pole` fills `Porch`’s place and opens the first of `typeCount` types, each of which declares a place of one kind. The last
	/// leads to `Yard`, which makes the values before `Porch`.
	private static func loopThroughFill(ofTypes typeCount: Int, values valueCount: Int) -> LibraryOwnTreeApp {
		app(
			kindCount: 1,
			rooms: [type.type("Lamp", [])] + (0..<typeCount).map { index in
				type.type("Room\(index)", [window(0), index < typeCount - 1 ? "@Instantiated let next: Instantiator<Room\(index + 1)>" : "@Instantiated let yard: Instantiator<Yard>"])
			} + [type.type("Yard", (0..<valueCount).map { "@Instantiated let lamp\($0): Lamp" } + ["@Instantiated let porch: Instantiator<Porch>"])],
			declarationsOfPole: ["@Instantiated let room: Room0"],
		)
	}

	private static func placeOpenedAgainByManyTypes(_ cellarCount: Int) -> LibraryOwnTreeApp {
		app(
			kindCount: 1,
			rooms: [type.type("Room0", ["@Instantiated let porch: Instantiator<Porch>", window(0)])]
				+ (0..<cellarCount).map { type.type("Cellar\($0)", ["@Instantiated let room: Instantiator<Room0>"]) },
			declarationsOfPole: ["@Instantiated let room: Instantiator<Room0>"] + (0..<cellarCount).map { "@Instantiated let cellar\($0): Instantiator<Cellar\($0)>" },
		)
	}

	private static let porch = "@Instantiated let porch: SendableInstantiator<Porch>"

	private static func window(_ index: Int) -> String {
		"@Instantiated(onlyIfAvailable: true) let window\(index): (any Window\(index))?"
	}

	private static func app(kindCount: Int, rooms: [String], declarationsOfPole: [String]) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: "loop-of-many-places", text: """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
		// module: Houses package: shop
		import Porches
		\((0..<kindCount).map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		\(rooms.joined(separator: "\n"))
		\(type.type("Pole", conformance: "Post", fulfilling: "Post", declarationsOfPole))
		\(type.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room0>"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps of the walks round the loop: those that look what a level is made anew from, and those for later rounds’ values.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsRoundTheLoop(in app: LibraryOwnTreeApp) async throws -> [Int] {
		try await steps([.findingValuesMadeAnew, .findingValuesOfLaterRounds], in: app)
	}

	/// How often each of `steps` is counted while the app's modules are generated.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func steps(_ steps: [GenerationWork.Step], in app: LibraryOwnTreeApp) async throws -> [Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return steps.map { step in
			work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
		}
	}
}
