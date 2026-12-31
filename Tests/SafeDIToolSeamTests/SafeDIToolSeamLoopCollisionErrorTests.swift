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

	/// The library types of a ring with an error are read from what the pass before found, so what one asks for travels one call
	/// further in each pass: half the ring's length in passes. Each pass reads only those that call one which changed.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLibraryTypesInProportionToTheRing_whenTypesAtOppositeEndsReceiveOneLabelAsTwoTypes() async throws {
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
		#expect(readings == [24, 48, 96])
	}

	/// Drawn modules whose two to four library types build one another in a ring, most of them with other ways between them, pens
	/// that receive one label as several types, and optional places with fills that build the library types again. Whether SafeDI
	/// refuses such a module, and with what words, is the same whichever name each library type has.
	@Test(arguments: 0..<23)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsTheSameErrors_whateverTheNamesOfDrawnLibraryTypesThatBuildOneAnother(group: Int) async throws {
		var refusedModules = 0
		for seed in (20 * group)..<(20 * group + 20) {
			var random = GraphFuzzerRandomNumberGenerator(seed: UInt64(seed))
			let count = random.element(of: [2, 2, 3, 4])
			let names = Array(["Alpha", "Beta", "Gamma", "Zeta"].prefix(count))
			let orders = count == 2 ? [names, names.reversed()] : [names, names.reversed(), Array(names.dropFirst()) + names.prefix(1)]
			var texts = [String]()
			for order in orders {
				var sameRandom = random
				try await texts.append(errorText(of: Self.drawnLibrary(named: order, using: &sameRandom), restoring: order))
			}
			#expect(texts == Array(repeating: texts[0], count: orders.count), "seed \(seed)")
			refusedModules += texts[0].isEmpty ? 0 : 1
		}
		#expect(refusedModules > 0, "No drawn module is refused, so nothing was compared.")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The error of `library`, each of `names` written as its position and the path of the file left out, or nothing where it builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func errorText(of library: ModuleFixture, restoring names: [String]) async throws -> String {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: [library], integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return ""
		} catch let error as SafeDIToolMultiModuleTestError {
			let text = try "\(error.underlyingError)".replacingOccurrences(of: #require(error.fixtures["Library"])["Library.swift"], with: "Library.swift")
			return names.enumerated().reduce(text) { $0.replacingOccurrences(of: $1.element, with: "LibraryType\($1.offset)") }
		}
	}

	/// A module of library types called `names`, in this order in one file. What `random` draws depends on their count alone.
	private static func drawnLibrary(named names: [String], using random: inout GraphFuzzerRandomNumberGenerator) -> ModuleFixture {
		let count = names.count
		var protocols = [String]()
		var types = (0..<count).map { seamFixtureType(named: "Ink\($0)", declarations: []) } + [seamFixtureType(named: "Lamp", declarations: [])]
		var declarations = (0..<count).map { ["@Instantiated let next: Instantiator<\(names[($0 + 1) % count])>"] }
		for index in 0..<count {
			if count > 2, random.percentChance(30) {
				declarations[index].append("@Instantiated let other: Instantiator<\(random.element(of: names))>")
			}
			if random.percentChance(75) {
				types.append(seamFixtureType(named: "Pen\(index)", declarations: ["@Received let color: Ink\(random.percentChance(50) ? index % 2 : index)"]))
				declarations[index].append("@Instantiated let pen\(index): Pen\(index)")
			}
		}
		for window in 0..<random.element(of: [0, 1, 1, 2]) {
			protocols.append("public protocol Window\(window) {}")
			declarations[random.integer(in: 0...(count - 1))].append("@Instantiated(onlyIfAvailable: true) let window\(window): (any Window\(window))?")
			let again = random.percentChance(60) ? ["@Instantiated let again: Instantiator<\(random.element(of: names))>"] : []
			let lamp = random.percentChance(50) ? ["@Received(onlyIfAvailable: true) let lamp: Lamp?"] : []
			let color = random.percentChance(30) ? ["@Received let color: Ink\(random.integer(in: 0...(count - 1)))"] : []
			if random.percentChance(75) {
				types.append(LibraryAppType("Pane\(window)", .fulfilling("Window\(window)"), again + lamp + color).source(reversed: false, isInOneModule: false, isSendable: false))
			}
		}
		if random.percentChance(50) {
			declarations[random.integer(in: 0...(count - 1))].append("@Instantiated let lamp: Lamp")
		}
		for (name, declarationsOfType) in zip(names, declarations) {
			let first = random.integer(in: 0...(declarationsOfType.count - 1))
			types.append(seamFixtureType(named: name, isSeam: true, declarations: Array(declarationsOfType[first...] + declarationsOfType[..<first])))
		}
		return ModuleFixture(name: "Library", packageName: "shop", swiftFileContentByFilePath: ["Library.swift": "import SafeDI\n\n" + (protocols + types).joined(separator: "\n\n")])
	}

	/// Expects one error for each library type that builds a pen: the first of `names`, whose pen receives `color: Ink`, and the
	/// one at `dyeHolder`, whose pen receives `color: Dye`. Each reaches the other's pen through the ring, beside its own.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectCollisions(names: [String], dyeHolder: Int, dyeHolderLine: Int) async {
		await assertThrowsMultiModuleError(inModule: "Library", diagnostics: { fixtures in
			let library = fixtures["Library"]!["Library.swift"]
			let remedy = "and the generated initializer takes each property the tree receives from outside the seam as one parameter named after it. Rename one of the properties, or @Instantiated one of them inside the tree, which then makes an instance of its own."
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
