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
		try await compareWithOneModule(loops, reversed: reversed)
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
		try await compareWithOneModule(loops, reversed: reversed)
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
		try await compareWithOneModule(loops, reversed: reversed)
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

		private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling type: String? = nil, _ declarations: [String]) -> String {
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

	/// Compiles `loops`’ app in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loops: Loops, reversed: Bool) async throws {
		let app = loops.app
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
