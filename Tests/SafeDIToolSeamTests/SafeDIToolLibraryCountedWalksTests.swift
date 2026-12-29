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

/// How the walks that a library’s loops ask for grow with the types of a loop and with the values or places beneath it. Each
/// count is the work in all modules of an app.
struct SafeDIToolLibraryCountedWalksTests: ~Copyable {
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

	/// `Pane` reads the notes that `Hall` makes. Each `Cellar` inside the thread-safe function takes them all, and for each note
	/// the levels of the types between that function and the place are walked once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksTheLevelsInsideFunctionOncePerLabel_whenPaneReadsValuesOfItsRound() async throws {
		let steps = try await work(by: .answeringReadsFromAbove, ofTypes: [2, 4, 8], timesValues: [2, 4, 8], in: Self.notesHandedInsideFunction)
		#expect(steps == [[103, 159, 271], [119, 187, 323], [151, 243, 427]])
	}

	/// The thread-safe function of `Ring0` builds a loop whose place reads each title. For each title the plain levels that lead
	/// to a place are walked once, however many types ask.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksPlainLevelsOncePerLabel_whenLoopHandsTitlesToAnotherLibrarysPlace() async throws {
		let steps = try await work(by: .answeringReadsFromAbove, ofTypes: [4, 8, 16], timesValues: [2, 4, 8], in: Self.titlesHandedRoundTheRing)
		#expect(steps == [[249, 345, 537], [313, 449, 721], [441, 657, 1_089]])
	}

	/// Where a loop comes back to a type, each label that the loop binds is marked as one of an earlier round, on each way there.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_marksLabelsOfEarlierRoundsInProportionToLabels_whenLoopComesBackThroughFill() async throws {
		let steps = try await work(by: .comparingFormsOfSeamWays, ofTypes: [4, 8, 16], timesValues: [2, 4, 8], in: Self.titlesHandedRoundTheRing)
		// A label adds 340, 500 and 820, in proportion to the types. What the types add without labels grows with their square: each is
		// compared with those above it, as in every chain of types (`SafeDIToolLibraryOwnTreeHandOverGrowthTests`).
		#expect(steps == [[6_028, 6_708, 8_068], [10_758, 11_758, 13_758], [24_054, 25_694, 28_974]])
	}

	/// The way to each of `Nook`’s windows is read once from its end up. A step without a level of its own goes on at the round
	/// before, which the frames of the way are listed for once.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsTheWayToEachPlaceOnce_whenStepsHandOnLevelOfEarlierRound() async throws {
		let steps = try await work(by: .findingValuesMadeAnew, ofTypes: [4, 8, 16], timesValues: [1, 2, 4], in: Self.windowsBeneathCellars)
		#expect(steps == [[682, 1_026, 1_750], [906, 1_362, 2_310], [1_354, 2_034, 3_430]])
	}

	/// Each `Cellar` passes the levels of every `Hall` along, so whether a later round finds its levels is asked for each pair.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsMadeAnewInProportionToTypes_whenLoopPassesLevelsAlong() async throws {
		let steps = try await work(by: .findingValuesMadeAnew, ofTypes: [4, 8, 16], timesValues: [2, 4, 8], in: Self.hallsPassedAlong)
		// Four more cellars add 304, 880 and 3,184: a straight line in the cellars, and the square of the halls, since the house opens
		// the loop at each of them.
		#expect(steps == [[874, 2_462, 8_326], [1_178, 3_342, 11_510], [1_786, 5_102, 17_878]])
	}

	/// `RealMark` fills the place of a ring whose types take turns between thread-safe and plain builders. Only where it reads
	/// nothing of the title that `Home` binds outside the ring’s functions is the app’s module asked to look for a value.
	@Test(arguments: [(isTitleOutside: false, work: [0, 0, 0]), (isTitleOutside: true, work: [14, 18, 26])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInTheApp_onlyWhenPlaceLeavesOutValueBoundOutside(ring: (isTitleOutside: Bool, work: [Int])) async throws {
		var steps = [Int]()
		for typeCount in [4, 8, 16] {
			let modules = Self.modules(of: Self.ring(typeCount: typeCount, isTitleOutside: ring.isTitleOutside))
			try await steps.append(work(by: .findingValuesMadeAnew, in: modules) - work(by: .findingValuesMadeAnew, in: modules.dropLast()))
		}
		#expect(steps == ring.work)
	}

	/// Every type of the ring has a level with one case, so each further type adds as much.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypes_whenRingTakesTurnsBetweenThreadSafeAndPlainBuilders() async throws {
		var steps = [Int]()
		for typeCount in [4, 8, 16] {
			try await steps.append(work(by: .findingValuesMadeAnew, in: Self.modules(of: Self.ring(typeCount: typeCount, isTitleOutside: false)).dropLast()))
		}
		#expect(steps == [638, 858, 1_298])
	}

	/// A function of the loop takes a value of every window’s builder from above, whose labels its own body has too. A search for a
	/// free name goes on from where the label’s last one ended, so a further window adds as many tries as the one before.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_triesNamesInProportionToThePlaces_whenLoopLeadsThroughAnotherLibrary() async throws {
		var steps = [Int]()
		for windowCount in [5, 10, 20] {
			try await steps.append(work(by: .settlingReadsOfRoot, in: Self.modules(of: Self.windowsOfPassage(windowCount: windowCount))))
		}
		#expect(steps == [117, 237, 477])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The work of `step` for each number of types, and for each of them with each number of values.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step, ofTypes typeCounts: [Int], timesValues valueCounts: [Int], in app: (Int, Int) -> String) async throws -> [[Int]] {
		var steps = [[Int]]()
		for typeCount in typeCounts {
			var stepsOfValues = [Int]()
			for valueCount in valueCounts {
				try await stepsOfValues.append(work(by: step, in: Self.modules(of: app(typeCount, valueCount))))
			}
			steps.append(stepsOfValues)
		}
		return steps
	}

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step, in modules: some Collection<ModuleFixture>) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: Array(modules), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}

	private static func modules(of text: String) -> [ModuleFixture] {
		LibraryOwnTreeApp(name: "counted-walks", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
	}

	/// `House` opens a loop of `Porch`, the cellars, `Stairs` and `Hall` at two types. `Porch` opens the first `Cellar` with a
	/// thread-safe builder, each `Cellar` takes every note that `Hall` makes, and `Pane` reads them in the `Attic` of a `Porch`.
	private static func notesHandedInsideFunction(cellarCount: Int, noteCount: Int) -> String {
		let made = (0..<noteCount).map { "@Instantiated public let note\($0): Note\($0)" }
		let received = (0..<noteCount).map { "@Received public let note\($0): Note\($0)" }
		let porch = "@Instantiated public let porchBuilder: Instantiator<Porch>"
		let hall = "@Instantiated public let hallBuilder: Instantiator<Hall>"
		return """
		// module: Home package: Port
		public protocol Window: AnyObject, Sendable {}
		\((0..<noteCount).map { type("Note\($0)", []) }.joined(separator: "\n"))
		\(type("Attic", ["@Instantiated public let window: any Window"]))
		\((0..<cellarCount).map { type("Cellar\($0)", [$0 + 1 < cellarCount ? "@Instantiated public let nextBuilder: Instantiator<Cellar\($0 + 1)>" : "@Instantiated public let stairsBuilder: Instantiator<Stairs>"] + received) }.joined(separator: "\n"))
		\(type("Stairs", [hall]))
		\(type("Hall", [porch] + made))
		\(type("Porch", ["@Instantiated public let cellarBuilder: SendableInstantiator<Cellar0>", "@Instantiated public let atticBuilder: Instantiator<Attic>"]))
		\(type("House", arguments: "generateDependencyTree: true", [porch, hall, "@Instantiated public let atticBuilder: SendableInstantiator<Attic>"]))
		// module: App package: Port
		import Home
		\(type("Pane", arguments: "fulfillingAdditionalTypes: [Window.self]", conformance: "Window", received))
		\(type("Root", arguments: "isRoot: true", ["@Instantiated public let house: House"] + made))
		"""
	}

	/// `Ring0` makes the titles and opens the next type with a thread-safe builder and a plain one. The last type leads through the
	/// library type `Board`, which hands its place every title, and back to `Ring0`.
	private static func titlesHandedRoundTheRing(typeCount: Int, titleCount: Int) -> String {
		let made = (0..<titleCount).map { "@Instantiated public let title\($0): Title\($0)" }
		let received = (0..<titleCount).map { "@Received public let title\($0): Title\($0)" }
		return """
		// module: Boards package: shop
		public protocol Row: Sendable {}
		\((0..<titleCount).map { type("Title\($0)", []) }.joined(separator: "\n"))
		\(type("Shelf", ["@Instantiated public let row: any Row"] + received))
		\(type("Board", arguments: "generateDependencyTree: true", ["@Instantiated public let shelf: Shelf"] + received))
		// module: Homes package: shop
		import Boards
		public protocol Mark: Sendable {}
		\(type("Ring0", ["@Instantiated public let open: Instantiator<Ring1>", "@Instantiated public let next: SendableInstantiator<Ring1>"] + made + ["@Instantiated public let mark: any Mark"]))
		\((1..<typeCount).map { type("Ring\($0)", ($0 + 1 < typeCount ? ["@Instantiated public let onward: Instantiator<Ring\($0 + 1)>"] : ["@Instantiated public let board: Instantiator<Board>", "@Instantiated public let round: Instantiator<Ring0>"]) + received) }.joined(separator: "\n"))
		\(type("Page", arguments: "fulfillingAdditionalTypes: [Row.self]", conformance: "Row", ["@Instantiated public let back: Instantiator<Ring0>"]))
		\(type("Home", arguments: "generateDependencyTree: true", made + ["@Instantiated public let ring: Instantiator<Ring0>"]))
		// module: App package: shop
		import Boards
		import Homes
		\(type("RealMark", arguments: "fulfillingAdditionalTypes: [Mark.self]", conformance: "Mark", received))
		\(type("Root", arguments: "isRoot: true", ["@Instantiated public let home: Home"]))
		"""
	}

	/// `Room` leads down the cellars to `Nook`, which holds the windows, and through the place of `Porch` back to itself.
	private static func windowsBeneathCellars(cellarCount: Int, windowCount: Int) -> String {
		"""
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(type("Porch", arguments: "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
		// module: Houses package: shop
		import Porches
		\((0..<windowCount).map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		\(type("Lamp", []))
		\(type("Nook", (0..<windowCount).map { "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" } + ["@Instantiated public let lamp: Lamp"]))
		\((0..<cellarCount).map { type("Cellar\($0)", ["@Instantiated public let beneath: \($0 + 1 < cellarCount ? "Cellar\($0 + 1)" : "Nook")"]) }.joined(separator: "\n"))
		\(type("Room", ["@Instantiated public let porch: SendableInstantiator<Porch>", "@Instantiated public let beneath: Cellar0"]))
		\(type("Pole", arguments: "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", ["@Instantiated public let room: Instantiator<Room>", "@Instantiated public let lamp: Lamp"]))
		\(type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let room: Instantiator<Room>"]))
		"""
	}

	/// `House` opens every `Hall`, whose `Porch` leads through its place to the cellars, and the last `Cellar` opens every `Hall` again.
	private static func hallsPassedAlong(cellarCount: Int, hallCount: Int) -> String {
		let window = "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
		let halls = (0..<hallCount).map { "@Instantiated public let hall\($0): Instantiator<Hall\($0)>" }
		return """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(type("Porch", arguments: "generateDependencyTree: true", ["@Instantiated public let post: any Post"]))
		// module: Houses package: shop
		import Porches
		public protocol Window: Sendable {}
		\(type("Lamp", []))
		\((0..<hallCount).map { type("Hall\($0)", [window, "@Instantiated public let porch: SendableInstantiator<Porch>"]) }.joined(separator: "\n"))
		\((0..<cellarCount).map { type("Cellar\($0)", $0 + 1 < cellarCount ? ["@Instantiated public let next: Instantiator<Cellar\($0 + 1)>"] : halls) }.joined(separator: "\n"))
		\(type("Pole", arguments: "fulfillingAdditionalTypes: [Post.self]", conformance: "Post", ["@Instantiated public let lamp: Lamp", "@Instantiated public let next: Instantiator<Cellar0>"]))
		\(type("House", arguments: "generateDependencyTree: true", halls))
		"""
	}

	/// The types of a ring that open each other with a plain and a thread-safe builder in turn. The first makes a mark, which the app
	/// fills, and the last leads through `Board`’s place back to the first.
	private static func ring(typeCount: Int, isTitleOutside: Bool) -> String {
		let made = "@Instantiated public let title: Title"
		let types = (0..<typeCount).map { index in
			let title = index == 0 && !isTitleOutside ? [made] : !isTitleOutside || index.isMultiple(of: 2) ? ["@Received public let title: Title"] : []
			return type("Ring\(index)", (index == 0 ? ["@Instantiated public let mark: any Mark"] : []) + title
				+ ["@Instantiated public let next: \(index.isMultiple(of: 2) ? "" : "Sendable")Instantiator<Ring\((index + 1) % typeCount)>"]
				+ (index + 1 == typeCount ? ["@Instantiated public let board: Board"] : []))
		}
		return """
		// module: Boards package: shop
		public protocol Row: Sendable {}
		\(type("Title", []))
		\(type("Board", arguments: "generateDependencyTree: true", ["@Instantiated public let row: any Row"]))
		// module: Homes package: shop
		import Boards
		public protocol Mark: Sendable {}
		\(types.joined(separator: "\n"))
		\(type("Page", arguments: "fulfillingAdditionalTypes: [Row.self]", conformance: "Row", ["@Instantiated public let back: Instantiator<Ring0>"]))
		\(type("Home", arguments: "generateDependencyTree: true", [made, "@Instantiated public let ring: Instantiator<Ring0>"]))
		// module: App package: shop
		import Boards
		import Homes
		\(type("RealMark", arguments: "fulfillingAdditionalTypes: [Mark.self]", conformance: "Mark", isTitleOutside ? [] : ["@Received(onlyIfAvailable: true) public let title: Title?"]))
		\(type("Root", arguments: "isRoot: true", ["@Instantiated public let home: Home"]))
		"""
	}

	/// `Passage` holds the windows and opens `Door`, whose place leads back to `Passage`.
	private static func windowsOfPassage(windowCount: Int) -> String {
		"""
		// module: Doors package: shop
		public protocol Hall: Sendable {}
		\(type("Door", arguments: "generateDependencyTree: true", ["@Instantiated public let hall: any Hall"]))
		// module: Homes package: shop
		import Doors
		\((0..<windowCount).map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		\(type("Passage", (0..<windowCount).map { "@Instantiated public let window\($0): any Window\($0)" } + ["@Instantiated public let door: Instantiator<Door>"]))
		\(type("Foyer", arguments: "fulfillingAdditionalTypes: [Hall.self]", conformance: "Hall", ["@Instantiated public let yard: Yard"]))
		\(type("Yard", ["@Instantiated public let passage: Instantiator<Passage>"]))
		\(type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let yard: Yard"]))
		"""
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
