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

/// `Hall` makes a note and leaves its door open, which `Gate` fills, and `Gate` leaves its bell open. A `House` holds a `Hall`
/// and opens an `Attic`, which fills the door itself through a `Sendable` builder and opens the next `Hall` through another. So
/// `Street` can read the bell for that `Hall` from the attic’s own door, without the note that `Hall` makes, or from the level of
/// the first `Hall`, which hands the note on. The app’s `Chime` receives the note.
struct SafeDIToolLibraryLevelOfCalledLibraryTests: ~Copyable {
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

	/// SafeDI 2.4.6’s code for these apps doesn’t compile.
	@Test(arguments: Neighborhood.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsChimeTheNoteOfItsHall_whenSendableBuilderBesideTheHallFillsTheSameDoor(neighborhood: Neighborhood, reversed: Bool) async throws {
		let app = neighborhood.app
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

	/// The ways from a type’s own level are found once for all the attics that it leads to.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_answersReadsFromAboveInLinearWork_whenStreetHoldsManyHouses() async throws {
		var steps = [Int]()
		for houseCount in [2, 4, 8] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let app = Neighborhood(testDescription: "many houses", houseCount: houseCount).app
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .answeringReadsFromAbove ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [132, 222, 402])
		// Twice the houses take no more than twice the steps.
		#expect(steps[2] - steps[1] <= 2 * (steps[1] - steps[0]))
	}

	// MARK: Neighborhood

	struct Neighborhood: CustomTestStringConvertible, Sendable {
		let testDescription: String
		/// How `Hall` holds its door.
		var door = "@Instantiated(fulfilledByType: \"Gate\") let doorBuilder: ErasedInstantiator<(), any Door>"
		/// How each `House` is held.
		var house = "@Instantiated let house: House"
		/// Whether a type of `Street`’s module that is no library type stands between `Street` and the house.
		var hasLane = false
		var houseCount = 1

		static let all = [
			Neighborhood(testDescription: "a street that holds the house"),
			Neighborhood(testDescription: "a hall that holds its door", door: "@Instantiated let door: any Door"),
			Neighborhood(testDescription: "a street that opens the house through a Sendable builder", house: "@Instantiated let houseBuilder: SendableInstantiator<House>"),
			Neighborhood(testDescription: "a lane between the street and the house", hasLane: true),
		]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let numbers = houseCount == 1 ? [""] : (0..<houseCount).map(String.init)
			let text = """
			// module: Halls package: town
			public protocol Door: Sendable {}
			\(type.type("Note", []))
			\(type.type("Hall", isLibraryType: true, ["@Instantiated let note: Note", door]))
			// module: Gates package: town
			import Halls
			public protocol Bell: Sendable {}
			\(type.type("Gate", conformance: "Door", fulfilling: "Door", ["@Instantiated let bell: any Bell"]))
			// module: Attics package: town
			import Halls
			\(numbers.map { type.type("Attic\($0)", isLibraryType: true, [
				"@Instantiated(fulfilledByType: \"Gate\") let doorBuilder: SendableErasedInstantiator<(), any Door>",
				"@Instantiated let hallBuilder: SendableInstantiator<Hall>",
			]) }.joined(separator: "\n"))
			// module: Houses package: town
			import Attics
			import Halls
			\(numbers.map { type.type("House\($0)", isLibraryType: true, [
				"@Instantiated let hall: Hall",
				"@Instantiated let atticBuilder: Instantiator<Attic\($0)>",
			]) }.joined(separator: "\n"))
			// module: Streets package: town
			import Attics
			import Gates
			import Halls
			import Houses
			\(hasLane ? type.type("Lane", [house]) : "")
			\(type.type("Street", isLibraryType: true, hasLane ? ["@Instantiated let lane: Lane"] : houseCount == 1 ? [house] : numbers.map { "@Instantiated let house\($0): House\($0)" }))
			// module: App package: town
			import Attics
			import Gates
			import Halls
			import Houses
			import Streets
			\(type.type("Chime", conformance: "Bell", fulfilling: "Bell", ["@Received let note: Note"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street", "@Instantiated let note: Note"]))
			"""
			var app = LibraryOwnTreeApp(name: "sendable-builder-beside-the-hall-\(testDescription.replacingOccurrences(of: " ", with: "-"))", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			// `Attics` doesn’t see `Gates`, or it would fill its door itself.
			app.dependsOnlyOnImports = true
			return app
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
