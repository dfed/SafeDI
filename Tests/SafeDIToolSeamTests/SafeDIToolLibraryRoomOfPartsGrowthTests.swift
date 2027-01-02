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

/// How the work of `generate` grows with the parts of a room, where each part holds a place of its own kind that another
/// module fills with a type that builds the room again, as a value.
struct SafeDIToolLibraryRoomOfPartsGrowthTests: ~Copyable {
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

	/// What fills a place asks only whether it is built in another fill, so each type has at most two variants, not one for
	/// each set of the parts on the way to it. Each part’s place still tells of every other part, so twice the parts may be four
	/// times the work of a step, and a little more where a part doesn’t count itself.
	@Test(arguments: RoomOfParts.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksNoFasterThanTheSquareOfTheParts_whenWhatFillsEachPartLeadsBackToTheRoom(room: RoomOfParts) async throws {
		var work = [[GenerationWork.Step: Int]]()
		for parts in [8, 16, 32] {
			try await work.append(countedWork(of: room.modules(parts: parts), isRefused: room.isRefused))
			// The larger ones would take hours if the variants doubled with each part again.
			try #require(work[work.count - 1][.holdingWorldFacts, default: 0] <= 600 * parts * parts, "\(parts) parts")
		}
		for (fewer, more) in zip(work, work.dropFirst()) {
			let stepsThatGrowFaster = more.filter { step, count in count > 5 * fewer[step, default: 0] }
			#expect(stepsThatGrowFaster.filter { $0.key != .followingValuesThroughLoops || room.mostValuesFollowed == nil } == [:])
		}
		if let mostValuesFollowed = room.mostValuesFollowed {
			let counts = work.map { $0[.followingValuesThroughLoops, default: 0] }
			#expect(zip(counts, mostValuesFollowed).allSatisfy { $0 <= $1 }, "\(counts)")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps of generating every module of `modules`, which has an app that `isRefused` with an error or none.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(of modules: [ModuleFixture], isRefused: Bool) async throws -> [GenerationWork.Step: Int] {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		var wasRefused = false
		do {
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &files)
			}
		} catch {
			wasRefused = true
		}
		try #require(wasRefused == isRefused)
		return work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
	}
}

/// A room with parts, in the six forms whose work once doubled with each part. `Base` declares the parts, `Block` the house
/// around the room, `Quarter` the street, and `App` the root.
enum RoomOfParts: CaseIterable, CustomTestStringConvertible {
	/// The place stands in a slot that a part opens with a `Sendable` builder, and `Block` fills it.
	case slotOfOrdinaryPart
	/// The room opens its parts with `Sendable` builders, has a public mock, and `Block` fills the places.
	case partsOpenedByRoom
	/// The parts are library types, `Quarter` fills their slots, and the fills read a value that a `Sendable` function can’t
	/// take, so the app is refused.
	case slotOfLibraryPart
	/// The parts are library types that hold a builder of what fills them, and all ropes share one label.
	case ropesOfOneLabel
	/// The parts are library types without a value, held by a `Sendable` builder two types beneath the room.
	case partsTwoTypesBeneath
	/// The room is an ordinary type of `Block` and makes the rope itself, and the parts are forwarded a number. The app is
	/// refused as in `slotOfLibraryPart`.
	case roomOfOrdinaryType

	var testDescription: String {
		switch self {
		case .slotOfOrdinaryPart: "slots of ordinary parts"
		case .partsOpenedByRoom: "parts that the room opens"
		case .slotOfLibraryPart: "slots of library parts"
		case .ropesOfOneLabel: "ropes of one label"
		case .partsTwoTypesBeneath: "parts two types beneath the room"
		case .roomOfOrdinaryType: "a room that is an ordinary type"
		}
	}

	var isRefused: Bool {
		switch self {
		case .slotOfLibraryPart, .roomOfOrdinaryType: true
		case .slotOfOrdinaryPart, .partsOpenedByRoom, .ropesOfOneLabel, .partsTwoTypesBeneath: false
		}
	}

	/// Upper limits for `followingValuesThroughLoops` with 8, 16 and 32 parts, today’s counts, where it grows faster than the square of
	/// the parts: the check against wrong values follows every part’s values through every way back into the room, until it compares
	/// only what changed since the round before, in a small release after 2.4.7. A change may lower them and never raise them.
	var mostValuesFollowed: [Int]? {
		switch self {
		case .partsOpenedByRoom:
			[4_120, 20_112, 116_480]
		case .slotOfLibraryPart:
			// The check stops after a million steps for each root, so the last count grows no further.
			[90_777, 615_401, 3_000_222]
		case .slotOfOrdinaryPart, .ropesOfOneLabel, .partsTwoTypesBeneath, .roomOfOrdinaryType:
			nil
		}
	}

	func modules(parts: Int) -> [ModuleFixture] {
		let numbers = 0..<parts
		func type(_ name: String, _ declarations: [String], isLibraryType: Bool = false) -> String {
			seamFixtureType(named: name, isSeam: isLibraryType, isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
		}
		func mocked(_ source: String) -> String {
			source.replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public")
		}
		func fill(_ number: Int, _ declarations: [String]) -> String {
			seamFixtureType(named: "Bell\(number)", isFinalClass: true, declarations: declarations, conformances: ", Ringing\(number), @unchecked Sendable")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Ringing\(number)).self])\n")
		}
		func bellBuilder(_ number: Int, _ builder: String) -> String {
			"@Instantiated(fulfilledByType: \"Bell\(number)\") let bell\(number)Builder: \(builder)<(), any Ringing\(number)>"
		}
		func slot(_ number: Int) -> String {
			type("Slot\(number)", ["@Instantiated let bell\(number): any Ringing\(number)"])
		}
		let rope = type("Rope", [])
		let slotBuilders = numbers.map { "@Instantiated let slot\($0)Builder: SendableInstantiator<Slot\($0)>" }
		func ropeRead(_ number: Int) -> String {
			"@Received(onlyIfAvailable: true) let rope\(number): Rope?"
		}
		let house = "@Instantiated let house: House"
		let room = "@Instantiated let room: Room"
		let ropeOfOneLabel = "@Received(onlyIfAvailable: true) let rope: Rope?"
		let nooks = numbers.map { "@Instantiated let nook\($0): Nook\($0)" }
		let nooksOfParts = numbers.map { type("Nook\($0)", ["@Instantiated let part\($0): Part\($0)"]) }
		let nooksOfBuilders = numbers.map { type("Nook\($0)", ["@Instantiated let part\($0)Builder: Instantiator<Part\($0)>"]) }

		let baseTypes: [String]
		var blockTypes = [type("House", [room], isLibraryType: true)]
		var quarterTypes = [type("Street", [house], isLibraryType: true)]
		switch self {
		case .slotOfOrdinaryPart:
			baseTypes = [rope, type("Room", nooks, isLibraryType: true)] + nooksOfParts + numbers.flatMap { [slot($0), type("Part\($0)", [slotBuilders[$0]])] }
			blockTypes += numbers.map { fill($0, [room, ropeRead($0)]) }
		case .partsOpenedByRoom:
			baseTypes = [rope, mocked(type("Room", numbers.map { "@Instantiated let part\($0)Builder: SendableInstantiator<Part\($0)>" }, isLibraryType: true))]
				+ numbers.map { type("Part\($0)", ["@Instantiated let rope\($0): Rope", bellBuilder($0, "ErasedInstantiator")]) }
			blockTypes = blockTypes.map(mocked) + numbers.map { fill($0, [room, ropeRead($0)]) }
		case .slotOfLibraryPart:
			baseTypes = [rope, type("Room", nooks, isLibraryType: true)] + nooksOfParts + numbers.flatMap { [slot($0), type("Part\($0)", ["@Instantiated let rope\($0): Rope", slotBuilders[$0]], isLibraryType: true)] }
			quarterTypes += numbers.map { fill($0, [house, ropeRead($0)]) }
		case .ropesOfOneLabel:
			baseTypes = [rope, type("Room", nooks, isLibraryType: true)] + nooksOfParts + numbers.map { type("Part\($0)", ["@Instantiated let rope: Rope", bellBuilder($0, "ErasedInstantiator")], isLibraryType: true) }
			quarterTypes += numbers.map { fill($0, [house, ropeOfOneLabel]) }
		case .partsTwoTypesBeneath:
			baseTypes = [type("Room", nooks, isLibraryType: true)] + nooksOfBuilders + numbers.map { type("Part\($0)", [bellBuilder($0, "SendableErasedInstantiator")], isLibraryType: true) }
			quarterTypes += numbers.map { fill($0, [house]) }
		case .roomOfOrdinaryType:
			baseTypes = [rope] + nooksOfBuilders + numbers.map { type("Part\($0)", ["@Forwarded let number\($0): Int", bellBuilder($0, "SendableErasedInstantiator")]) }
			blockTypes = blockTypes.map(mocked) + [type("Room", ["@Instantiated let rope: Rope"] + nooks)]
			quarterTypes = quarterTypes.map(mocked) + numbers.map { fill($0, [house, ropeOfOneLabel]) }
		}
		let protocols = numbers.map { "public protocol Ringing\($0): AnyObject, Sendable {}" }.joined(separator: "\n")
		return [
			ModuleFixture(name: "Base", packageName: "Shop", swiftFileContent: [protocols] + baseTypes),
			ModuleFixture(name: "Block", packageName: "Shop", swiftFileContent: blockTypes.map { "import Base\n\n" + $0 }, dependencies: ["Base"]),
			ModuleFixture(name: "Quarter", packageName: "Shop", swiftFileContent: quarterTypes.map { "import Base\nimport Block\n\n" + $0 }, dependencies: ["Base", "Block"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["import Base\nimport Block\nimport Quarter\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let street: Street"])], dependencies: ["Base", "Block", "Quarter"]),
		]
	}
}
