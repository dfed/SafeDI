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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// `Room`, in the tree of the library type `House`, builds a `Door`, a library type of another module, whose place `Passage`
/// of `House`’s module fills. `Passage` builds a `Room` again, with a `Cellar` between them where the app has one. The
/// `Window` of a `Room`, which only the app builds, reads a `Lamp`. No level that the app hands `House` leads to the window of
/// the second round, so a `Room` hands on its own, unless the lamp in it is the one of the round before.
struct SafeDIToolLibraryLoopThroughAnotherLibraryTests: ~Copyable {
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

	@Test(arguments: Loop.handingLevelOn, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenNothingOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		let rounds = loop.lampOfEachWindow
		try await compareWithOneModule(loop, reversed: reversed, probe: rounds, splitProbe: rounds)
	}

	@Test(arguments: Loop.makingLampAnew, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilFromTheSecondRoundOn_whenTypeOnTheWayRoundMakesTheValueAnew(loop: Loop, reversed: Bool) async throws {
		// The caller of `House` is never asked for these windows, as in SafeDI 2.4.6. The lamp of the first round would be wrong.
		try await compareWithOneModule(loop, reversed: reversed, probe: "[0, nil, nil, nil] as [Int?]", splitProbe: loop.lampOfEachWindow)
	}

	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenTypeOnTheWayRoundMakesTheValueOfRequiredPlaceAnew(reversed: Bool) async {
		let modules = Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: true).app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 12 : 13):2: error: SafeDI cannot hand every `Room` in `House`’s dependency tree what the caller of `House` builds for `window: any Window`: the tree builds `Room` again through another library type, and what is built for it there would be handed a value from before that, instead of the one built anew on the way. To fix this, declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Growth

	/// Each type on the way round is asked for each value the level holds, and nothing is asked twice.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTypesTimesLabels_whenWayRoundIsLong() async throws {
		var steps = [[Int]]()
		for lamps in [4, 8, 16] {
			var stepsOfLamps = [Int]()
			for cellars in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				let modules = Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false, lamps: lamps, cellars: cellars).app.modules(reversed: false)
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLamps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLamps)
		}
		#expect(steps == [[62, 94, 158], [94, 142, 238], [158, 238, 398]])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesMadeAnewInProportionToTheLoop_whenLibraryEntersItAtEachType() async throws {
		var steps = [Int]()
		for cellars in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Loop(entry: .everyType, makerOfLamp: .nobody, isWindowRequired: false, cellars: cellars).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew || $1.step == .answeringReadsFromAbove ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [])
	}

	// MARK: Apps

	/// One app of the loop.
	struct Loop: Sendable, CustomTestStringConvertible {
		/// The types that `House` builds, at which the loop begins.
		enum Entry: String {
			case room
			case passage
			case roomAndPassage = "room and passage"
			/// `House` builds a `Hallway`, which builds both.
			case hallway
			case everyType
		}

		/// The type besides `House` that makes a `Lamp`.
		enum MakerOfLamp: String {
			case nobody
			case room
			case passage
			case cellar
			case hallway
			/// `Door` forwards one.
			case door
		}

		/// The loops in which each `Room`’s level can go to the next.
		static let handingLevelOn = [
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .nobody, isWindowRequired: true),
			Loop(entry: .room, makerOfLamp: .room, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .passage, isWindowRequired: true),
			Loop(entry: .roomAndPassage, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .roomAndPassage, makerOfLamp: .nobody, isWindowRequired: true),
			Loop(entry: .roomAndPassage, makerOfLamp: .nobody, isWindowRequired: false, cellars: 1),
			Loop(entry: .roomAndPassage, makerOfLamp: .cellar, isWindowRequired: false),
			Loop(entry: .hallway, makerOfLamp: .nobody, isWindowRequired: false),
			Loop(entry: .hallway, makerOfLamp: .nobody, isWindowRequired: true),
			Loop(entry: .hallway, makerOfLamp: .hallway, isWindowRequired: true),
		]
		/// The loops in which the level holds the lamp of the round before.
		static let makingLampAnew = [
			Loop(entry: .room, makerOfLamp: .passage, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .cellar, isWindowRequired: false),
			Loop(entry: .room, makerOfLamp: .door, isWindowRequired: false),
			Loop(entry: .passage, makerOfLamp: .door, isWindowRequired: false),
			Loop(entry: .roomAndPassage, makerOfLamp: .door, isWindowRequired: false),
		]

		let entry: Entry
		let makerOfLamp: MakerOfLamp
		let isWindowRequired: Bool
		/// How many values a `Room`’s window is handed, and how many types stand between `Passage` and `Room`.
		var lamps = 1
		var cellars: Int?

		var testDescription: String {
			"from \(entry.rawValue), lamp made by \(makerOfLamp.rawValue), window \(isWindowRequired ? "required" : "only if available")"
		}

		/// Which lamp the window of each of the first four rounds reads, numbered in the order they are met.
		var lampOfEachWindow: String {
			let room = numberOfCellars == 0 ? "" : ".cellar0"
			return """
			{
				var room = Root().house.\(entry == .passage ? "passage\(room).room" : entry == .hallway ? "hallway.room" : "room")
				var lamps = [Lamp]()
				var numbers = [Int?]()
				for _ in 0..<4 {
					let lamp = \(isWindowRequired ? "Optional(room.window.lamp0)" : "room.window?.lamp0")
					numbers.append(lamp.map { lamp in
						if !lamps.contains(where: { $0 === lamp }) { lamps.append(lamp) }
						return lamps.firstIndex { $0 === lamp }!
					})
					room = (room.doorBuilder.instantiate(\(makerOfLamp == .door ? "Lamp()" : "")).hall as! Passage)\(room).room
				}
				return numbers
			}()
			"""
		}

		var app: LibraryOwnTreeApp {
			let lampDeclarations = (0..<lamps).map { "@Instantiated public let lamp\($0): Lamp" }
			func made(by maker: MakerOfLamp) -> [String] {
				makerOfLamp == maker ? lampDeclarations : []
			}
			let window = isWindowRequired ? "@Instantiated public let window: any Window" : "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"
			let cellars = (0..<numberOfCellars).map { index in
				Self.type("Cellar\(index)", made(by: .cellar) + [index + 1 == numberOfCellars ? "@Instantiated public let room: Room" : "@Instantiated public let cellar\(index + 1): Cellar\(index + 1)"])
			}
			let text = """
			// module: Doors package: Shop
			public protocol Hall: AnyObject {}
			\(Self.type("Lamp", []))
			\(Self.type("Door", isLibraryType: true, (makerOfLamp == .door ? ["@Forwarded public let lamp0: Lamp"] : []) + ["@Instantiated public let hall: any Hall"]))
			// module: Houses package: Shop
			import Doors
			public protocol Window: AnyObject { \((0..<lamps).map { "var lamp\($0): Lamp { get }" }.joined(separator: "; ")) }
			\(Self.type("Passage", conformances: ", Hall", fulfilling: "Hall", made(by: .passage) + [numberOfCellars == 0 ? "@Instantiated public let room: Room" : "@Instantiated public let cellar0: Cellar0"]))
			\(Self.type("Room", made(by: .room) + ["@Instantiated public let doorBuilder: Instantiator<Door>", window]))
			\(Self.type("House", isLibraryType: true, lampDeclarations + declarationsOfEntry))
			\(cellars.joined(separator: "\n"))
			\(entry == .hallway ? Self.type("Hallway", made(by: .hallway) + ["@Instantiated public let room: Room", "@Instantiated public let passage: Passage"]) : "")
			// module: App package: Shop
			import Doors
			import Houses
			\(Self.type("Pane", conformances: ", Window", fulfilling: "Window", (0..<lamps).map { "@Received public let lamp\($0): Lamp" }))
			\(Self.type("Root", isRoot: true, ["@Instantiated public let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-through-another-library", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var declarationsOfEntry: [String] {
			switch entry {
			case .room: ["@Instantiated public let room: Room"]
			case .passage: ["@Instantiated public let passage: Passage"]
			case .roomAndPassage: ["@Instantiated public let room: Room", "@Instantiated public let passage: Passage"]
			case .hallway: ["@Instantiated public let hallway: Hallway"]
			case .everyType: ["@Instantiated public let room: Room", "@Instantiated public let passage: Passage"] + (0..<numberOfCellars).map { "@Instantiated public let cellar\($0): Cellar\($0)" }
			}
		}

		private var numberOfCellars: Int {
			cellars ?? (makerOfLamp == .cellar ? 1 : 0)
		}

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformances: String = "", fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformances) {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
			}
			"""
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loop: Loop, reversed: Bool, probe: String, splitProbe: String) async throws {
		let app = loop.app
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: probe, splitProbe: splitProbe, filesToDelete: &files)
	}
}
