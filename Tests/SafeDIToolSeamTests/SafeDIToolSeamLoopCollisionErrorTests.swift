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

/// The errors of library types that build one another when two of them receive one label as different types: which of the
/// library types are named follows from what they build, never from what they are called.
struct SafeDIToolSeamLoopCollisionErrorTests: ~Copyable {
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

	@Test(arguments: [["Alpha", "Beta"], ["Zeta", "Beta"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsParametersShareLabelForBothLibraryTypes_whateverTheirNames(names: [String]) async {
		await expectCollisions(names: names, dyeHolder: 1, dyeHolderLine: 42)
	}

	/// Six library types in 43 of the 720 orders that their names can stand in, with each name in every place.
	@Test(arguments: (0..<43).map { 17 * $0 })
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsParametersShareLabelForLibraryTypesThatBuildThePens_inEveryOrderOfNames(order: Int) async {
		var names = ["Alpha", "Beta", "Delta", "Gamma", "Theta", "Zeta"]
		var remainder = order
		var orderedNames = [String]()
		while !names.isEmpty {
			orderedNames.append(names.remove(at: remainder % names.count))
			remainder /= names.count + 1
		}
		await expectCollisions(names: orderedNames, dyeHolder: 3, dyeHolderLine: 60)
	}

	/// The library types of a ring with an error are read together, each pass from what the pass before found, so what one asks
	/// for travels one call further in each pass: half the ring's length in passes and three more, each reading the whole ring.
	/// Release 2.4.6 takes as long. Without an error a pass reads each type after those it calls, and no such growth is left.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsRingOfLibraryTypesNoMoreThanToday_whenTypesAtOppositeEndsReceiveOneLabelAsTwoTypes() async throws {
		var readings = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			await #expect(throws: (any Error).self) {
				try await GenerationWork.$observer.withValue(work.observer) {
					_ = try await executeSafeDIToolMultiModuleTest(modules: [Self.library(named: (0..<count).map { "House\($0)" }, dyeHolder: count / 2)], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			readings.append(work.recorded.first { $0.step == .settlingLoopsOfLibraryTypes }?.elementCount ?? 0)
		}
		#expect(readings == [56, 176, 608])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Expects one error for each library type that builds a pen: the first of `names`, whose pen receives `color: Ink`, and the
	/// one at `dyeHolder`, whose pen receives `color: Dye`. Each reaches the other's pen through the ring, beside its own.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCollisions(names: [String], dyeHolder: Int, dyeHolderLine: Int) async {
		await assertThrowsMultiModuleError(inModule: "Library", diagnostics: { fixtures in
			let library = fixtures["Library"]!["Library.swift"]
			let remedy = "and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Rename one of the properties, or @Instantiated one of them inside the tree."
			return """
			\(library):31:1: error: SafeDI cannot generate the dependency tree of `\(names[0])`: its tree receives `color` as `color: Dye` on `Pen1` and `color: Ink` on `Pen0`, \(remedy)
			\(library):28:5: note: `Pen1` receives `color: Dye` here.
			\(library):19:5: note: `Pen0` receives `color: Ink` here.
			\(library):\(dyeHolderLine):1: error: SafeDI cannot generate the dependency tree of `\(names[dyeHolder])`: its tree receives `color` as `color: Ink` on `Pen0` and `color: Dye` on `Pen1`, \(remedy)
			\(library):19:5: note: `Pen0` receives `color: Ink` here.
			\(library):28:5: note: `Pen1` receives `color: Dye` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: [Self.library(named: names, dyeHolder: dyeHolder)], integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
	}

	/// A module whose library types build one another in a ring, in the order of `names`, all in one file so that their places
	/// in it stay the same whatever they are called.
	private static func library(named names: [String], dyeHolder: Int) -> ModuleFixture {
		var types = [
			seamFixtureType(named: "Ink", declarations: []),
			seamFixtureType(named: "Dye", declarations: []),
			seamFixtureType(named: "Pen0", declarations: ["@Received let color: Ink"]),
			seamFixtureType(named: "Pen1", declarations: ["@Received let color: Dye"]),
		]
		for (index, name) in names.enumerated() {
			var declarations = ["@Instantiated let next: Instantiator<\(names[(index + 1) % names.count])>"]
			if index == 0 {
				declarations.append("@Instantiated let pen0: Pen0")
			} else if index == dyeHolder {
				declarations.append("@Instantiated let pen1: Pen1")
			}
			types.append(seamFixtureType(named: name, isSeam: true, declarations: declarations))
		}
		return ModuleFixture(name: "Library", packageName: "shop", swiftFileContentByFilePath: ["Library.swift": "import SafeDI\n\n" + types.joined(separator: "\n\n")])
	}
}
