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

/// `House`’s tree holds two loops, one inside the other. Each leads through a `Door`, a library type of another module, whose
/// place a `Passage` of `House`’s module fills, and both `Passage`s come back to one type. The `Window`, which only the app
/// builds, stands where the loops meet or on one of them, so every round of either has to be handed it.
struct SafeDIToolLibraryLoopInsideLoopTests: ~Copyable {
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

	/// Nothing here is `Sendable`, so no level may be asked for in a form that only a `Sendable` builder needs.
	@Test(arguments: Loops.Meeting.allCases.flatMap { meeting in
		[1, 2].map { Loops(meeting: meeting, numberOfLibraries: $0) }
	}, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenEveryBuilderIsPlain(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	@Test(arguments: [
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 1, typesOnFirstWay: 1),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, typesOnSecondWay: 2),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 2, typesOnFirstWay: 2, typesOnSecondWay: 1),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 1, makerOfLamp: "Attic"),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, makerOfLamp: "Shed"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenLoopsAreLongerOrHoldTheValueTheWindowReads(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// The `@Sendable` functions of the loops can’t capture a plain level, so what they hand on has to be published `Sendable`.
	@Test(arguments: [
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, sendableLoops: [.first]),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, sendableLoops: [.second]),
		Loops(meeting: .atTypeOutsideWindow, numberOfLibraries: 2, sendableLoops: [.first, .second]),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 2, sendableLoops: [.second]),
		Loops(meeting: .atTypeWithWindow, numberOfLibraries: 2, sendableLoops: [.first, .second]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.first]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.second]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 1, sendableLoops: [.first, .second]),
		Loops(meeting: .atTypeWithBothBuilders, numberOfLibraries: 2, sendableLoops: [.first]),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundOfBothLoopsItsPlace_whenBuilderOfOneLoopOrBothIsSendable(loops: Loops, reversed: Bool) async throws {
		try await compareWithOneModule(loops.app, reversed: reversed)
	}

	/// A `Mark` in a loop with a `Sendable` builder and a second way round through `Board`’s place. The app’s `RealMark` reads a
	/// value that stands outside the `@Sendable` function, so the function that builds the mark has to stay a plain one.
	@Test(arguments: Ring.all.flatMap { ring in
		(ring.isRefusedReversed ? [false] : [false, true]).map { (ring: ring, reversed: $0) }
	})
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenOnlyAPlainLevelHoldsTheValueThatTheFillReads(app: (ring: Ring, reversed: Bool)) async throws {
		try await compareWithOneModule(app.ring.app, reversed: app.reversed)
	}

	/// A round is built again beneath `Board`’s fill, inside a `@Sendable` function, and only a `Sendable` level can hand it what
	/// builds its mark. No other place of `Home` asks for such a level, so `Home` publishes it for that round.
	@Test(arguments: Ring.allWhoseLastRoundNeedsASendableLevel, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsPlace_whenOnlyARoundBeneathAFillNeedsASendableLevel(ring: Ring, reversed: Bool) async throws {
		try await compareWithOneModule(ring.app, reversed: reversed)
	}

	/// Each `Home` of the module holds the ring in a tree of its own, and all of them are looked at together.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsSendableLevelsInProportionToLibraryTypes_whenEachHoldsARoundThatNeedsOne() async throws {
		var steps = [Int]()
		for homes in [2, 4, 8] {
			var ring = Ring.allWhoseLastRoundNeedsASendableLevel[0]
			ring.numberOfHomes = homes
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: ring.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .publishingSendableLevels ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [64, 128, 256])
	}

	// MARK: Rings

	/// A loop of `Home`’s tree whose types also come back to it through `Board`, a library type of another module.
	struct Ring: CustomTestStringConvertible {
		let testDescription: String
		/// What `Board` declares beside its place, and the types of `Home`’s module, `Home` last.
		var board = [String]()
		let types: [(name: String, declarations: [String])]
		var readsTitleOnlyIfAvailable = true
		/// Whether `generate` refuses the app with every type’s properties in reverse, as the release before did.
		var isRefusedReversed = false
		/// How many library types like `Home` stand in its module, each with the same declarations.
		var numberOfHomes = 1

		static let all = [
			Ring(
				testDescription: "Sendable board at the second type",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: Ring1", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let round: Instantiator<Ring0>", "@Instantiated let board: SendableInstantiator<Board>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring0>"]),
					("Home", ["@Instantiated let ring: Instantiator<Ring0>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "Sendable builder beside the mark",
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Instantiated let next: Ring1", "@Instantiated let open: SendableInstantiator<Ring1>", "@Instantiated let board: Board"]),
					("Ring1", ["@Instantiated let next: Ring2"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: Instantiator<Ring0>"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: LazilyInstantiated<Ring1>"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring0>", "@Instantiated let title: Title"]),
				],
				isRefusedReversed: true,
			),
			Ring(
				testDescription: "Sendable builder where the loop is entered",
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Board"]),
					("Ring2", ["@Received let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring2>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "Sendable builder between the title and the mark",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let open: SendableInstantiator<Ring0>"]),
					("Ring2", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let round: Instantiator<Ring0>", "@Instantiated let board: Board"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: Instantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: Ring0", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "a mark that requires the title",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: LazilyInstantiated<Ring2>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Instantiator<Board>"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: LazilyInstantiated<Ring0>"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
			Ring(
				testDescription: "a mark beside the Sendable builder, on the type that every way leads to",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: Instantiator<Ring1>"]),
					("Ring1", ["@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Board"]),
					("Ring2", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: Instantiator<Ring2>", "@Received let title: Title"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring2>", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "a mark that requires the title, above the Sendable builder",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let mark: any Mark", "@Received let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let open: LazilyInstantiated<Ring2>"]),
					("Ring1", ["@Instantiated let next: LazilyInstantiated<Ring2>", "@Instantiated let board: Instantiator<Board>", "@Instantiated let title: Title"]),
					("Ring2", ["@Instantiated let title: Title", "@Instantiated let round: SendableInstantiator<Ring0>"]),
					("Page", ["@Instantiated let back: LazilyInstantiated<Ring0>", "@Received let title: Title"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
		]

		static let allWhoseLastRoundNeedsASendableLevel = [
			Ring(
				testDescription: "a page that opens the type where the loop is entered",
				types: [
					("Ring0", ["@Instantiated let next: Instantiator<Ring1>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Instantiated let title: Title", "@Instantiated let round: LazilyInstantiated<Ring0>", "@Instantiated let board: Instantiator<Board>"]),
					("Page", ["@Instantiated let back: SendableInstantiator<Ring0>"]),
					("Home", ["@Instantiated let ring: Ring0", "@Instantiated let title: Title"]),
				],
			),
			Ring(
				testDescription: "a page that opens the type before the board",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let board: LazilyInstantiated<Board>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Instantiated let next: LazilyInstantiated<Ring2>"]),
					("Ring2", ["@Instantiated let round: Instantiator<Ring0>"]),
					("Page", ["@Instantiated let back: SendableInstantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
			Ring(
				testDescription: "a title beside the mark",
				types: [
					("Ring0", ["@Instantiated let next: LazilyInstantiated<Ring1>", "@Instantiated let board: LazilyInstantiated<Board>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Instantiated let title: Title", "@Instantiated let next: LazilyInstantiated<Ring2>"]),
					("Ring2", ["@Instantiated let round: Instantiator<Ring0>"]),
					("Page", ["@Instantiated let back: SendableInstantiator<Ring2>"]),
					("Home", ["@Instantiated let ring: Ring2", "@Instantiated let title: Title"]),
				],
				readsTitleOnlyIfAvailable: false,
			),
			Ring(
				testDescription: "a Sendable board and a plain page",
				board: ["@Received let title: Title"],
				types: [
					("Ring0", ["@Received let title: Title", "@Instantiated let next: Instantiator<Ring1>"]),
					("Ring1", ["@Instantiated let mark: any Mark", "@Instantiated let title: Title", "@Instantiated let next: Instantiator<Ring2>", "@Instantiated let board: SendableInstantiator<Board>"]),
					("Ring2", ["@Received let title: Title", "@Instantiated let round: Ring0", "@Instantiated let open: Ring1"]),
					("Page", ["@Received let title: Title", "@Instantiated let back: Instantiator<Ring0>"]),
					("Home", ["@Instantiated let ring: LazilyInstantiated<Ring0>", "@Instantiated let title: Title"]),
				],
			),
		]

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "ring-with-sendable-builder", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private var text: String {
			"""
			// module: Boards package: shop
			public protocol Row: Sendable {}
			\(Loops.type("Title", []))
			\(Loops.type("Board", isLibraryType: true, board + ["@Instantiated let row: any Row"]))
			// module: Homes package: shop
			import Boards
			public protocol Mark: Sendable {}
			\((types + namesOfFurtherHomes.map { (name: $0, declarations: types[types.count - 1].declarations) }).map { name, declarations in
				Loops.type(name, isLibraryType: name.hasPrefix("Home"), conformance: name == "Page" ? "Row" : nil, fulfilling: name == "Page" ? "Row" : nil, declarations)
			}.joined(separator: "\n"))
			// module: App package: shop
			import Boards
			import Homes
			\(Loops.type("RealMark", conformance: "Mark", fulfilling: "Mark", [readsTitleOnlyIfAvailable ? "@Received(onlyIfAvailable: true) let title: Title?" : "@Received let title: Title"]))
			\(Loops.type("Root", isRoot: true, ["@Instantiated let home: Home"] + namesOfFurtherHomes.map { "@Instantiated let \($0.lowercased()): \($0)" }))
			"""
		}

		private var namesOfFurtherHomes: [String] {
			(1..<numberOfHomes).map { "Home\($0)" }
		}
	}

	// MARK: Loops

	/// Two loops of `House`’s tree and what the app’s types hold.
	struct Loops: CustomTestStringConvertible {
		/// Where the two loops meet, and which type holds the window.
		enum Meeting: CaseIterable {
			/// At `Attic`, whose `Shed` holds the window and leads into the first loop, where `Attic` leads into the second.
			case atTypeOutsideWindow
			/// At `Attic`, which holds the window. `House` enters the first loop at another type.
			case atTypeWithWindow
			/// At `Room`, which holds the window and the builders of both loops. `House` enters the first loop at its `Passage`.
			case atTypeWithBothBuilders
		}

		enum Way: Int {
			case first = 1
			case second
		}

		let meeting: Meeting
		let numberOfLibraries: Int
		var typesOnFirstWay = 0
		var typesOnSecondWay = 0
		var sendableLoops = Set<Way>()
		/// The type that builds the `Lamp` the window reads, where it reads one.
		var makerOfLamp: String?

		var testDescription: String {
			"\(meeting), \(numberOfLibraries) libraries, \(typesOnFirstWay) and \(typesOnSecondWay) types more, Sendable: \(sendableLoops.map(\.rawValue).sorted()), lamp: \(makerOfLamp ?? "none")"
		}

		var app: LibraryOwnTreeApp {
			LibraryOwnTreeApp(name: "loop-inside-loop", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		private func builder(_ way: Way) -> String {
			let door = numberOfLibraries == 1 ? "Door1" : "Door\(way.rawValue)"
			return "@Instantiated let door\(way.rawValue)Builder: \(sendableLoops.contains(way) ? "Sendable" : "")Instantiator<\(door)>"
		}

		/// The types from a `Passage` to where the loops meet.
		private func way(_ way: Way, typesBetween: Int, to target: String) -> [(name: String, declarations: [String])] {
			let names = ["Passage\(way.rawValue)"] + (0..<typesBetween).map { "Step\(way.rawValue)\($0)" } + [target]
			return zip(names, names.dropFirst()).map { ($0, ["@Instantiated let \($1.prefix(1).lowercased() + $1.dropFirst()): \($1)"]) }
		}

		private var text: String {
			let window = "@Instantiated let window: any Window"
			let (meetingType, entry, types): (String, String, [(name: String, declarations: [String])]) = switch meeting {
			case .atTypeOutsideWindow:
				("Attic", "Room", [
					("Room", ["@Instantiated let yard: Yard"]),
					("Yard", [builder(.first)]),
					("Shed", ["@Instantiated let yard: Yard", window]),
					("Attic", ["@Instantiated let shed: Shed", builder(.second)]),
				])
			case .atTypeWithWindow:
				("Attic", "Yard", [
					("Yard", [builder(.first)]),
					("Attic", ["@Instantiated let yard: Yard", builder(.second), window]),
				])
			case .atTypeWithBothBuilders:
				("Room", "Passage1", [
					("Room", [builder(.first), builder(.second), window]),
				])
			}
			let ways = way(.first, typesBetween: typesOnFirstWay, to: meetingType) + (numberOfLibraries == 2 ? way(.second, typesBetween: typesOnSecondWay, to: meetingType) : [])
			let homeTypes = (types + ways).map { name, declarations in
				let place = name.hasPrefix("Passage") ? "Hall\(name.suffix(1))" : nil
				return Self.type(name, conformance: place, fulfilling: place, (name == makerOfLamp ? ["@Instantiated let lamp: Lamp"] : []) + declarations)
			}
			let libraries = 1...numberOfLibraries
			return """
			\(libraries.map { number in
				"""
				// module: Doors\(number) package: shop
				public protocol Hall\(number): Sendable {}
				\(Self.type("Door\(number)", isLibraryType: true, ["@Instantiated let hall: any Hall\(number)"]))
				"""
			}.joined(separator: "\n"))
			// module: Houses package: shop
			\(libraries.map { "import Doors\($0)" }.joined(separator: "\n"))
			public protocol Window: Sendable {}
			\(Self.type("Lamp", []))
			\(homeTypes.joined(separator: "\n"))
			\(Self.type("House", isLibraryType: true, ["@Instantiated let \(entry.prefix(1).lowercased() + entry.dropFirst()): \(entry)"]))
			// module: App package: shop
			\(libraries.map { "import Doors\($0)" }.joined(separator: "\n"))
			import Houses
			\(Self.type("Pane", conformance: "Window", fulfilling: "Window", makerOfLamp == nil ? [] : ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
			\(Self.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
		}

		static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling type: String? = nil, _ declarations: [String]) -> String {
			let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [\($0).self]"] } ?? [])
			let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
			public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
				public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
			\(declarations.map { "\t\($0.replacingOccurrences(of: " let ", with: " public let "))" }.joined(separator: "\n"))
			}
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
