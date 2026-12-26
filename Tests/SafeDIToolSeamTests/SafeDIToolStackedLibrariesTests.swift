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
import Synchronization
import Testing
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Libraries stacked on one another, each with one library type that builds the one of the library beneath it. Such a
/// library type is a leaf of the tree above it, so what a module works out about the types of a tree ends there.
struct SafeDIToolStackedLibrariesTests: ~Copyable {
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

	/// Reading module info, the top library makes the facts of its own types alone, however many libraries are beneath it.
	/// Under the SwiftPM plugin it computes the signature of each of those libraries too, and makes the facts of each one's
	/// types for that library alone: 6 more for each further library, where each made those of every library beneath it too.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesFactsOfEachLibrarysTypesOnce_whenLibrariesAreStacked(integration: MultiModuleIntegration) async throws {
		var factsMadeForTheTop = [Int]()
		for depth in [6, 12, 24] {
			let factsMadeForAll = try await factsMade(for: Self.stackedLibraries(depth: depth), integration: integration)
			let factsMadeForThoseBeneath = try await factsMade(for: Self.stackedLibraries(depth: depth - 1), integration: integration)
			factsMadeForTheTop.append(factsMadeForAll - factsMadeForThoseBeneath)
		}
		switch integration {
		case .moduleInfo:
			#expect(factsMadeForTheTop == [11, 11, 11])
		case .swiftPackagePlugin:
			#expect(factsMadeForTheTop == [39, 75, 147])
		}
	}

	/// The type that fills a place of the lowest library, passed up through the two above it, belongs to the tree of each
	/// library type that fills the place. Its facts are made once for all of them, and each further library type adds the 3
	/// facts of its own. The library types that one task settles (`settle(together:context:baseFrozenScopeMap:)`) share the
	/// facts of the call they all make too; a further task freezes that call in a record of its own, one fact more. The tool
	/// runs as many tasks as the machine has processors, so the test says how many.
	@Test(arguments: [
		(taskCount: 1, expected: [32, 44, 68]),
		(taskCount: 4, expected: [35, 47, 71]),
	])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesFactsOfFillOnce_whenManyLibraryTypesFillPlacePassedUpThroughTwoLibraries(taskCount: Int, expected: [Int]) async throws {
		var made = [Int]()
		for libraryTypeCount in [4, 8, 16] {
			let modules = Self.app(topLibraryTypeCount: libraryTypeCount, fillsInTopLibrary: true).modules(reversed: false)
			let factsMadeForAll = try await SeamSignatureObservation.$width.withValue(taskCount) {
				try await factsMade(for: modules, integration: .moduleInfo)
			}
			made.append(factsMadeForAll)
		}
		#expect(made == expected)
	}

	/// Each task that settles library types numbers the names, types and properties it meets for itself, so a level is split
	/// only where its library types have enough to go through. What ten tasks take on top of one stays small, and the code is
	/// the same. The list of the types beneath each library type, which each task makes too, was made before anything counted
	/// it, so the limits don’t hold it.
	@Test(arguments: LevelOfLibraryTypes.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_takesAboutAsManyStepsOnTenProcessorsAsOnOne_whenLibraryTypesShareWhatTheyBuild(level: LevelOfLibraryTypes) async throws {
		var stepsByProcessorCount = [Int]()
		var generatedFiles = [[String: [String: String]]]()
		for processorCount in [1, 4, 10] {
			let totals = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let output = try await SeamSignatureObservation.$processorCount.withValue(processorCount) {
				try await GenerationWork.$observer.withValue(totals.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: level.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			stepsByProcessorCount.append(totals.recorded.filter { $0.step != .listingTypesBeneathLibraryTypes }.map(\.elementCount).reduce(0, +))
			generatedFiles.append(output.modules.mapValues(\.generatedFiles))
		}
		#expect(stepsByProcessorCount.allSatisfy { $0 - stepsByProcessorCount[0] <= level.stepsOnTop(ofOneTasksSteps: stepsByProcessorCount[0]) }, "\(stepsByProcessorCount)")
		#expect(generatedFiles[1] == generatedFiles[0])
		#expect(generatedFiles[2] == generatedFiles[0])
	}

	/// A level gets a further task for every 64 steps its library types have to go through, up to one for each processor: too
	/// few tasks and a large library waits for one processor, too many and a small one pays for tables it hardly fills.
	@Test(arguments: LevelOfLibraryTypes.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesLevelOnTaskForEverySixtyFourSteps_whenProcessorsAreLeft(level: LevelOfLibraryTypes) async throws {
		var taskCounts = [Int]()
		for processorCount in [1, 4, 10] {
			let levels = Mutex([SeamSignatureLevel]())
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await SeamSignatureObservation.$processorCount.withValue(processorCount) {
				try await SeamSignatureObservation.$observesLevels.withValue(TaskLocalFunction { settled in levels.withLock { $0.append(settled) } }) {
					try await executeSafeDIToolMultiModuleTest(modules: level.modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
			}
			taskCounts += levels.withLock { $0 }.filter { $0.componentCount == level.libraryTypeCount }.map(\.taskCount)
		}
		#expect(taskCounts == level.taskCounts)
	}

	/// The run of an app under the SwiftPM plugin computes the signature of each library from that library's own view, and makes
	/// the facts of the types they share again for each, so it grows with the libraries times the types they share, as SafeDI
	/// 2.4.6's does: 0.15 s of processor time for 16 libraries over 200 shared types, 0.53 s for 64 over 200, and 1.05 s for 64
	/// over 400. A change that shares what a run finds of a type lowers these numbers; none may raise them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesFactsOfSharedTypesOncePerLibrary_whenPluginBuildsAppOfManyLibrariesOverOneModule() async throws {
		#expect(try await factsMadeForTheApp(libraryCounts: [4, 8, 16], sharedTypeCount: 10, integration: .swiftPackagePlugin) == [49, 97, 193])
		#expect(try await factsMadeForTheApp(libraryCounts: [4, 8, 16], sharedTypeCount: 20, integration: .swiftPackagePlugin) == [89, 177, 353])
	}

	/// A run that reads the signatures from the libraries' files, as Bazel's and Tuist's do, makes the facts of the app's root
	/// and of the library types it calls alone, however many types these share.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesNoFactsOfSharedTypes_whenAppReadsSignaturesOfManyLibrariesFromTheirFiles() async throws {
		#expect(try await factsMadeForTheApp(libraryCounts: [4, 8, 16], sharedTypeCount: 10, integration: .moduleInfo) == [5, 9, 17])
		#expect(try await factsMadeForTheApp(libraryCounts: [4, 8, 16], sharedTypeCount: 20, integration: .moduleInfo) == [5, 9, 17])
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSameValuesAsOneModule_whenPlaceIsPassedUpThroughTwoLibraries(fillsInTopLibrary: Bool, reversed: Bool) async throws {
		let app = Self.app(topLibraryTypeCount: 1, fillsInTopLibrary: fillsInTopLibrary)
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &filesToDelete,
		)
	}

	/// The library types that one level of a module's signature computation holds.
	enum LevelOfLibraryTypes: String, CaseIterable, CustomTestStringConvertible {
		/// Sixteen that each call one library and fill its place, eight types each.
		case fewTypesEach
		/// The same, with what fills the place in the app.
		case fewTypesEachPassingThePlaceUp
		/// Fifty that each build one tree of 100 types.
		case manyTypesEach
		/// Sixteen that each build one tree of 40 types.
		case fewOverOneTree

		var testDescription: String {
			rawValue
		}

		/// How many steps ten tasks may take on top of the steps one task takes. Fifty library types over one shared tree keep a
		/// task for each processor, since that takes a third off the time they take, and each task goes through the shared
		/// tree’s names, types and properties once: at most the number of tasks times the shared tree. Sixteen over one tree
		/// pay the largest share for that, so their limit is a number of steps: what each task goes through again doesn’t depend
		/// on what the rest of the module costs, and a share of one task’s steps would forbid the same extra steps as soon as
		/// one task takes fewer.
		func stepsOnTop(ofOneTasksSteps stepCount: Int) -> Int {
			switch self {
			case .fewTypesEach, .fewTypesEachPassingThePlaceUp: stepCount * 3 / 100
			case .manyTypesEach: stepCount * 6 / 100
			case .fewOverOneTree: 8_379
			}
		}

		/// How many library types the level holds.
		var libraryTypeCount: Int {
			switch self {
			case .fewTypesEach, .fewTypesEachPassingThePlaceUp, .fewOverOneTree: 16
			case .manyTypesEach: 50
			}
		}

		/// How many tasks settle the level where the machine has one, four and ten processors.
		var taskCounts: [Int] {
			switch self {
			case .fewTypesEach: [1, 2, 2]
			case .fewTypesEachPassingThePlaceUp: [1, 1, 1]
			case .manyTypesEach, .fewOverOneTree: [1, 4, 10]
			}
		}

		@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
		var modules: [ModuleFixture] {
			switch self {
			case .fewTypesEach:
				SafeDIToolStackedLibrariesTests.app(topLibraryTypeCount: 16, fillsInTopLibrary: true).modules(reversed: false)
			case .fewTypesEachPassingThePlaceUp:
				SafeDIToolStackedLibrariesTests.app(topLibraryTypeCount: 16, fillsInTopLibrary: false).modules(reversed: false)
			case .manyTypesEach:
				Self.libraryTypes(libraryTypeCount, overOneTreeOf: 100)
			case .fewOverOneTree:
				Self.libraryTypes(libraryTypeCount, overOneTreeOf: 40)
			}
		}

		/// A module of `libraryTypeCount` library types that each build the same tree of `partCount` types, where each type
		/// builds the next two.
		private static func libraryTypes(_ libraryTypeCount: Int, overOneTreeOf partCount: Int) -> [ModuleFixture] {
			let parts = (0..<partCount).map { (part: Int) -> String in
				let children = ((2 * part + 1)...(2 * part + 2)).filter { child in child < partCount }
				let declarations = children.map { child in "@Instantiated let part\(child): Part\(child)" }
				return seamFixtureType(named: "Part\(part)", isFinalClass: true, declarations: declarations)
			}
			let libraryTypes = (0..<libraryTypeCount).map { (number: Int) -> String in
				seamFixtureType(named: "Shelf\(number)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let part0: Part0"])
			}
			return [ModuleFixture(name: "Shelves", packageName: "Shop", swiftFileContent: parts + libraryTypes, dependencies: [])]
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many scope records' facts the app's own run makes for each count of libraries: those of every run, without those
	/// of the libraries' runs.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func factsMadeForTheApp(libraryCounts: [Int], sharedTypeCount: Int, integration: MultiModuleIntegration) async throws -> [Int] {
		var factsMadeForTheApp = [Int]()
		for libraryCount in libraryCounts {
			let factsMadeForAll = try await factsMade(for: Self.librariesOverOneModule(libraryCount, sharedTypeCount: sharedTypeCount, withApp: true), integration: integration)
			let factsMadeForThoseBeneath = try await factsMade(for: Self.librariesOverOneModule(libraryCount, sharedTypeCount: sharedTypeCount, withApp: false), integration: integration)
			factsMadeForTheApp.append(factsMadeForAll - factsMadeForThoseBeneath)
		}
		return factsMadeForTheApp
	}

	/// How many scope records' facts the runs of `modules` make.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func factsMade(for modules: [ModuleFixture], integration: MultiModuleIntegration) async throws -> Int {
		let count = GenerationWorkCount(of: [.makingRecordFacts, .makingRecordFactsMissingFromModule])
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(count.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &files)
		}
		return count.elementCount
	}

	/// `depth` modules, each with a library type that builds three types of its own and the library type of the module beneath.
	private static func stackedLibraries(depth: Int) -> [ModuleFixture] {
		(0..<depth).map { level in
			let parts = (0..<3).map { "Part\(level)x\($0)" }
			let entry = seamFixtureType(
				named: "Entry\(level)",
				isSeam: true,
				isFinalClass: true,
				declarations: parts.map { "@Instantiated let \($0.lowercased()): \($0)" } + (level == 0 ? [] : ["@Instantiated let entry\(level - 1)Builder: Instantiator<Entry\(level - 1)>"]),
			)
			return ModuleFixture(
				name: "Library\(level)",
				packageName: "Shop",
				swiftFileContent: [(level == 0 ? "" : "import Library\(level - 1)\n") + entry] + parts.map { seamFixtureType(named: $0, isFinalClass: true, declarations: []) },
				dependencies: level == 0 ? [] : ["Library\(level - 1)"],
			)
		}
	}

	/// A module `Shared` with a chain of `sharedTypeCount` types, `libraryCount` modules over it, each with one library type that
	/// builds the chain, and, where `withApp`, an app whose root builds every library type.
	private static func librariesOverOneModule(_ libraryCount: Int, sharedTypeCount: Int, withApp: Bool) -> [ModuleFixture] {
		func module(_ name: String, importing dependencies: [String] = [], _ types: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "Shop", swiftFileContent: types.map { dependencies.map { "import \($0)\n" }.joined() + $0 }, dependencies: dependencies)
		}
		let shared = (0..<sharedTypeCount).map { number in
			seamFixtureType(named: "Part\(number)", isFinalClass: true, declarations: number + 1 < sharedTypeCount ? ["@Instantiated public let part\(number + 1): Part\(number + 1)"] : [])
		}
		let libraries = (0..<libraryCount).map { number in
			module("Library\(number)", importing: ["Shared"], [seamFixtureType(named: "Entry\(number)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let part0: Part0"])])
		}
		let root = seamFixtureType(named: "Root", isFinalClass: true, declarations: (0..<libraryCount).map { "@Instantiated public let entry\($0): Entry\($0)" })
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(isRoot: true)\n")
		return [module("Shared", shared)] + libraries + (withApp ? [module("App", importing: libraries.map(\.name), [root])] : [])
	}

	/// `Canvas` of the lowest library declares a place for a `Paint`, which `Board` of the middle library passes up. The top
	/// library's `Wall`s fill it, or pass it up to the app, with an `Oil` that builds a `Pigment` and receives a `Shade`: the
	/// `Wall`'s own, or the one the app hands the `Wall`s.
	fileprivate static func app(topLibraryTypeCount: Int, fillsInTopLibrary: Bool) -> LibraryOwnTreeApp {
		func type(_ name: String, arguments: String? = nil, conformances: String = "", _ declarations: [String] = []) -> String {
			seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: conformances)
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable\(arguments.map { "(\($0))" } ?? "")\n")
		}
		let fill = [
			type("Oil", arguments: "fulfillingAdditionalTypes: [Paint.self]", conformances: ", Paint", ["@Received public let shade: Shade", "@Instantiated public let pigment: Pigment"]),
			type("Pigment"),
		]
		let walls = (0..<topLibraryTypeCount).map { number in
			type("Wall\(number)", arguments: "generateDependencyTree: true", ["\(fillsInTopLibrary ? "@Instantiated" : "@Received") public let shade: Shade", "@Instantiated public let board: Board"])
		}
		let modules = [
			"// module: Lower package: Shop\npublic protocol Paint: AnyObject {}",
			type("Canvas", arguments: "generateDependencyTree: true", ["@Instantiated public let paint: any Paint"]),
			"// module: Middle package: Shop\nimport Lower",
			type("Board", arguments: "generateDependencyTree: true", ["@Instantiated public let canvas: Canvas"]),
			"// module: Upper package: Shop\nimport Lower\nimport Middle",
			type("Shade"),
		] + walls + (fillsInTopLibrary ? fill : []) + [
			"// module: App package: Shop\nimport Lower\nimport Middle\nimport Upper",
			type("Root", arguments: "isRoot: true", (fillsInTopLibrary ? [] : ["@Instantiated public let shade: Shade"]) + (0..<topLibraryTypeCount).map { "@Instantiated public let wall\($0): Wall\($0)" }),
		] + (fillsInTopLibrary ? [] : fill)
		return LibraryOwnTreeApp(
			name: "place-passed-up-through-two-libraries-\(fillsInTopLibrary)",
			text: modules.joined(separator: "\n\n"),
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			openedValues: "[Root().wall0]",
		)
	}
}
