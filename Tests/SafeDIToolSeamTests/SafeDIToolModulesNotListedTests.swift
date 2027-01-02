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

/// An app whose list lacks a module on the way to a library's place, as a Tuist project's or a custom build's may: SafeDI reads that module from
/// the copy that a listed module's file carries, and fills the place as it does with a list of every module. Where such a list doesn't
/// help, the app gets the error that its own list leads to.
struct SafeDIToolModulesNotListedTests: ~Copyable {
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

	@Test(arguments: Gap.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesCodeOfFullListAndWarns_whenAppLeavesOutModulesOnTheWayToPlace(gap: Gap, reversed: Bool) async throws {
		let full = try await executeSafeDIToolMultiModuleTest(modules: gap.modules(leavesOut: false, reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let short = try await executeSafeDIToolMultiModuleTest(modules: gap.modules(leavesOut: true, reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(short.modules["App"]?.generatedFiles == full.modules["App"]?.generatedFiles)
		#expect(short.modules["App"]?.moduleInfoFile?.dependencyModuleNames == full.modules["App"]?.moduleInfoFile?.dependencyModuleNames)
		#expect(full.modules["App"]?.warnings.map(\.formatted) == [])
		#expect(short.modules["App"]?.warnings.map(\.formatted) == [gap.warning])
	}

	/// A SafeDITool run by hand may not say which module it runs for.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsOfThisModule_whenRunOfAppThatLeavesOutModuleDoesNotNameIt() async throws {
		let modules = Gap.ownerOfOptionalPlace.modules(leavesOut: true).map { module in
			module.name == "App" ? ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent, dependencies: module.dependencies, omitsModuleName: true) : module
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.warnings.map(\.formatted) == [
			"warning: This module doesn’t list module `Feature`, so SafeDI ran twice to fill a place on the way through it. List every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.",
		])
	}

	/// `SaleBanner` needs a `price` that nothing makes, so the app doesn't build with a list of every module either.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfAppsOwnList_whenTypeForPlaceReceivesValueNothingMakes(isOptional: Bool, reversed: Bool) async {
		let modules = Self.modulesThatNoListBuilds(isOptional: isOptional, reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			isOptional ? """
			error: SafeDI cannot build `banner: (any Banner)?` of `Page` of module `Feature` everywhere: on some way to `Page` through a library type of another module, it would be `nil`, although `SaleBanner` fulfills it. This module doesn’t list module `Feature`. First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.
			""" : """
			\(fixtures["App"]!["Root.swift"]):11:5: error: `SaleBanner` fulfills `Banner`, which @Instantiated property `banner: any Banner` instantiates in chain: Root -> Shell -> Page, but SafeDI cannot follow that chain, because module `App` does not list `Feature`. A module that declares a root lists every module beneath it: list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist, or list its `.safedi` file in the file you pass to `--dependent-module-info-file-path` in a custom build.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the files store of a library type says nothing of where a declaration lies, so each list's run computes it before its error is
	/// the last word. So four runs stop: the app's own list and the list of every module, each with what the files store and then without.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_computesStoredBlocksOnceForEachList_whenNeitherBuildsTheApp(isOptional: Bool, reversed: Bool) async {
		let work = GenerationWorkLog(of: [.readingModuleNotListed, .generatingAgainWithoutStoredBlocks])
		await GenerationWork.$observer.withValue(work.observer) {
			_ = try? await executeSafeDIToolMultiModuleTest(modules: Self.modulesThatNoListBuilds(isOptional: isOptional, reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		// `Feature` alone isn't listed, so each run that reads every module counts one. The last one is of the run that the test helper compares
		// with, over files that store nothing: there the two lists' runs are the only ones.
		#expect(work.recorded.map(\.step) == [
			.readingModuleNotListed, .generatingAgainWithoutStoredBlocks, .readingModuleNotListed, .generatingAgainWithoutStoredBlocks,
			.readingModuleNotListed,
		])
		#expect(work.recorded.map(\.elementCount) == [1, 1, 1, 1, 1])
	}

	/// `Shared`'s file carries a copy of `Middle` and only names `Deep`, which has a second type for the place. A list of every module stops
	/// with an error that names both, so the app may not build as if `Deep` had none.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorOfAppsOwnList_whenModuleThatOnlyACopyNamesCouldHoldSecondTypeForPlace() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { _ in
			"""
			error: SafeDI cannot build `banner: (any Banner)?` of `Page` of module `Middle` everywhere: on some way to `Page` through a library type of another module, it would be `nil`, although `SaleBanner` fulfills it. This module doesn’t list module `Middle`. First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					Self.kit,
					ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: ["import Kit\n\n" + Self.fill(named: "OldBanner", declarations: [])], dependencies: ["Kit"]),
					ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: ["import Kit\n\n" + Self.type(named: "Page", declarations: [Self.optionalBanner])], dependencies: ["Kit", "Deep"]),
					ModuleFixture(name: "Shared", packageName: "Shop", swiftFileContent: ["import Middle\n\n" + Self.type(named: "Shell", isSeam: true, declarations: ["@Instantiated let page: Page"])], dependencies: ["Kit", "Middle"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Kit\n\n" + Self.fill(named: "SaleBanner", declarations: []),
						"import Shared\n\n" + Self.type(named: "Root", isRoot: true, declarations: ["@Instantiated let shell: Shell"]),
					], dependencies: ["Kit", "Shared"]),
				],
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// The run that the gap stops reports nothing, so a warning that both runs find is printed once.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_warnsOnce_whenBothRunsFindTheSameWarning() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: Self.modules(page: [Self.optionalBanner], root: ["@Instantiated let shell: Shell", "@Instantiated let owner: Owner"], inApp: [
				Self.type(named: "Child", declarations: ["@Received let price: Price"]),
				Self.type(named: "Owner", declarations: ["@Instantiated let price: LazilyInstantiated<Price>", "@Instantiated let child: Child"]),
			], leavesOut: ["Feature"]),
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let owner = try #require(output.modules["App"]?.fixtures["Owner.swift"])
		#expect(output.modules["App"]?.warnings.map(\.formatted) == [
			Self.warning(naming: "module `Feature`", pronoun: "it"),
			"\(owner):12:5: warning: @Instantiated property `price: LazilyInstantiated<Price>` is instantiated whenever `Owner` is created: `Child` is created with `Owner` and receives the instance as `price: Price`. To instantiate it lazily, receive `price: LazilyInstantiated<Price>` on `Child`.",
		])
	}

	/// A module without a root hands the place on or takes a builder for it, so nothing stops its run.
	@Test(arguments: ["(generateMock: true)", "(generateMock: .public)", "(generateDependencyTree: true)", "(generateDependencyTree: true, generateMock: true)"])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_runsOnceWithoutWarning_whenAppThatLeavesOutModuleHasNoRoot(attribute: String) async throws {
		let work = GenerationWorkCount(of: [.readingModuleNotListed])
		let output = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modules(page: [Self.optionalBanner], rootAttribute: attribute, leavesOut: ["Feature"]), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		#expect(work.elementCount == 0)
		#expect(output.modules["App"]?.warnings.map(\.formatted) == [])
	}

	/// `Shared`'s file was written against another `Feature` than `Lobby`'s, so there is no one copy to read.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorThatNamesBothFiles_whenListedFilesCarryDifferentCopiesOfModuleNotListed() async throws {
		let directoryName = UUID().uuidString
		let earlier = try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfTwoLibraries(inFeature: "Clock"), integration: .moduleInfo, compileVerification: .skipped, fixtureDirectoryName: directoryName, filesToDelete: &filesToDelete)
		let moduleInfo = try Data(contentsOf: URL(fileURLWithPath: #require(earlier.modules["Lobby"]?.moduleInfoOutputPath)))
		let directory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString, isDirectory: true)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		let earlierPath = directory.appendingPathComponent("Lobby.safedi").path
		try moduleInfo.write(to: URL(fileURLWithPath: earlierPath))
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let moduleInfoDirectory = fixtures["App"]!["Root.swift"].replacingOccurrences(of: "/Shop/Sources/App/Root.swift", with: "/ModuleInfo")
			return "SafeDI was given two module infos that describe module `Feature` differently: `\(moduleInfoDirectory)/Lobby.safedi` and `\(moduleInfoDirectory)/Shared.safedi` were written against two different builds of `Feature`. Build `Feature` and the modules that depend on it again, so that every module info is written against the current one."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.modulesOfTwoLibraries(inFeature: "Calendar"), integration: .moduleInfo, compileVerification: .skipped, moduleInfoOverrides: ["Lobby": earlierPath], fixtureDirectoryName: directoryName, filesToDelete: &filesToDelete)
		}
	}

	/// Each module that the list lacks is read once, whatever the number of roots and of places behind them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachModuleNotListedOnce_whenAppLeavesOutMany() async throws {
		var counts = [Int]()
		for (modules, roots, places) in [(5, 1, 1), (10, 1, 1), (20, 1, 1), (10, 2, 1), (10, 1, 2)] {
			try await counts.append(readModulesNotListed(in: Self.floors(modules, roots: roots, places: places, leavesOut: true)))
		}
		#expect(counts == [5, 10, 20, 10, 10])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsNoModuleNotListed_whenAppListsEveryModule() async throws {
		#expect(try await readModulesNotListed(in: Self.floors(10, roots: 1, places: 1, leavesOut: false)) == 0)
	}

	/// Both runs together do at most what the run that stops and a run with a list of every module do.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_doesAtMostTwiceTheWorkOfFullList_whenAppLeavesOutMany() async throws {
		for modules in [5, 10, 20] {
			let full = try await work(of: Self.floors(modules, roots: 1, places: 1, leavesOut: false))
			let short = try await work(of: Self.floors(modules, roots: 1, places: 1, leavesOut: true))
			#expect(short > full)
			#expect(short <= 2 * full, "\(modules) modules: \(short) steps against \(full)")
		}
	}

	// MARK: Fixtures

	/// A way to a library's place through modules that the app may leave out of its list.
	enum Gap: CaseIterable {
		case ownerOfOptionalPlace
		case ownerOfRequiredPlace
		case libraryType
		case twoModules
		case fillThatReceivesValueOfRoot
		case packageTypes
		case builderOfPlace
		case twoRoots
		case rootWithMock
		case moduleWithItsOwnMockCondition

		var warning: String {
			switch self {
			case .twoModules: SafeDIToolModulesNotListedTests.warning(naming: "modules `Deep`, `Feature`", pronoun: "them")
			case .ownerOfOptionalPlace, .ownerOfRequiredPlace, .libraryType, .fillThatReceivesValueOfRoot, .packageTypes, .builderOfPlace, .twoRoots, .rootWithMock, .moduleWithItsOwnMockCondition: SafeDIToolModulesNotListedTests.warning(naming: "module `Feature`", pronoun: "it")
			}
		}

		/// - Parameter reversed: Whether each type declares its properties in the other order.
		fileprivate func modules(leavesOut: Bool, reversed: Bool = false) -> [ModuleFixture] {
			typealias Tests = SafeDIToolModulesNotListedTests
			let leftOut = leavesOut ? ["Feature", "Deep"] : []
			return switch self {
			case .ownerOfOptionalPlace:
				Tests.modules(page: [Tests.optionalBanner], leavesOut: leftOut, reversed: reversed)
			case .ownerOfRequiredPlace:
				Tests.modules(page: [Tests.banner], leavesOut: leftOut, reversed: reversed)
			case .libraryType:
				Tests.modules(page: [Tests.optionalBanner], isPageSeam: true, leavesOut: leftOut, reversed: reversed)
			case .twoModules:
				Tests.modules(page: ["@Instantiated let room: Room"], isPageSeam: true, room: [Tests.optionalBanner], leavesOut: leftOut, reversed: reversed)
			case .fillThatReceivesValueOfRoot:
				Tests.modules(page: [Tests.optionalBanner], saleBanner: ["@Received let price: Price"], root: ["@Instantiated let price: Price", "@Instantiated let shellBuilder: Instantiator<Shell>"], leavesOut: leftOut, reversed: reversed)
			case .packageTypes:
				Tests.modules(page: [Tests.optionalBanner], leavesOut: leftOut, reversed: reversed).map { module in
					guard module.name != "Kit" else { return module }
					return ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent.map { $0.replacingOccurrences(of: "public ", with: "package ") }, dependencies: module.dependencies)
				}
			case .builderOfPlace:
				Tests.modules(page: ["@Instantiated(fulfilledByType: \"SaleBanner\") let bannerBuilder: ErasedInstantiator<(), any Banner>"], leavesOut: leftOut, reversed: reversed)
			case .twoRoots:
				Tests.modules(page: [Tests.optionalBanner], inApp: [Tests.type(named: "Other", isRoot: true, declarations: ["@Instantiated let shell: Shell"])], leavesOut: leftOut, reversed: reversed)
			case .rootWithMock:
				Tests.modules(page: [Tests.optionalBanner], rootAttribute: "(isRoot: true, generateMock: true)", leavesOut: leftOut, reversed: reversed)
			case .moduleWithItsOwnMockCondition:
				Tests.modules(page: [Tests.optionalBanner], isPageSeam: true, pageAttribute: "(generateDependencyTree: true, generateMock: .public)", rootAttribute: "(isRoot: true, generateMock: true)", featureMockCondition: "TESTING", leavesOut: leftOut, reversed: reversed)
			}
		}
	}

	private static let optionalBanner = "@Instantiated(onlyIfAvailable: true) let banner: (any Banner)?"
	private static let banner = "@Instantiated let banner: any Banner"

	private static func warning(naming modules: String, pronoun: String) -> String {
		"warning: Module `App` doesn’t list \(modules), so SafeDI ran twice to fill a place on the way through \(pronoun). List every module beneath `App` among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build."
	}

	private static func type(named name: String, isSeam: Bool = false, isRoot: Bool = false, declarations: [String], conformances: String = "") -> String {
		seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: declarations, conformances: conformances)
	}

	/// A type that fulfills `Banner`.
	private static func fill(named name: String, declarations: [String]) -> String {
		type(named: name, declarations: declarations, conformances: ", Banner").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Banner).self])\n")
	}

	private static var kit: ModuleFixture {
		ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: ["public protocol Banner: AnyObject {}", "public protocol Door: AnyObject {}", type(named: "Price", declarations: [])])
	}

	/// `App`'s root opens `Shell`, a library type of `Shared`, which opens `Page` of `Feature`. `Page` holds the place, or `Room` of `Deep` does.
	/// - Parameter leavesOut: The modules that the app's list lacks.
	private static func modules(
		page: [String],
		isPageSeam: Bool = false,
		pageAttribute: String? = nil,
		room: [String]? = nil,
		inFeature: [String] = [],
		saleBanner: [String] = [],
		root: [String] = ["@Instantiated let shell: Shell"],
		rootAttribute: String = "(isRoot: true)",
		inApp: [String] = [],
		featureMockCondition: String? = nil,
		leavesOut: [String],
		reversed: Bool = false,
	) -> [ModuleFixture] {
		func inOrder(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let deep = room == nil ? [] : ["Deep"]
		var pageType = type(named: "Page", isSeam: isPageSeam, declarations: inOrder(page))
		if let pageAttribute {
			pageType = pageType.replacingOccurrences(of: "(generateDependencyTree: true)", with: pageAttribute)
		}
		return [
			kit,
		] + (room.map { [ModuleFixture(name: "Deep", packageName: "Shop", swiftFileContent: ["import Kit\n\n" + type(named: "Room", declarations: inOrder($0))], dependencies: ["Kit"])] } ?? []) + [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: ([pageType] + inFeature).map { "import Kit\n" + deep.map { "import \($0)\n" }.joined() + "\n" + $0 },
				swiftFileContentByFilePath: featureMockCondition.map { ["SafeDIConfiguration.swift": "#SafeDIConfiguration(mockConditionalCompilation: \"\($0)\")\n"] } ?? [:],
				dependencies: ["Kit"] + deep,
				mockConditionalCompilation: featureMockCondition,
			),
			ModuleFixture(name: "Shared", packageName: "Shop", swiftFileContent: ["import Feature\n\n" + type(named: "Shell", isSeam: true, declarations: ["@Instantiated let page: Page"])], dependencies: ["Kit", "Feature"]),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: (inOrder([fill(named: "SaleBanner", declarations: saleBanner)] + inApp) + [
					type(named: "Root", isRoot: true, declarations: inOrder(root)).replacingOccurrences(of: "(isRoot: true)", with: rootAttribute),
				]).map { "import Feature\nimport Kit\nimport Shared\n\n" + $0 },
				dependencies: (["Kit"] + deep + ["Feature", "Shared"]).filter { !leavesOut.contains($0) },
			),
		]
	}

	/// The app of `modules(page:…)`, whose type for the place needs a `price` that nothing makes.
	private static func modulesThatNoListBuilds(isOptional: Bool, reversed: Bool) -> [ModuleFixture] {
		modules(page: [isOptional ? optionalBanner : banner, "@Instantiated let clock: Clock"], inFeature: [type(named: "Clock", declarations: [])], saleBanner: ["@Received let price: Price"], leavesOut: ["Feature"], reversed: reversed)
	}

	/// The app of `modules(page:…)`, which also lists `Lobby`, a second library above `Feature`, whose other type is named `name`.
	private static func modulesOfTwoLibraries(inFeature name: String) -> [ModuleFixture] {
		modules(page: [optionalBanner], inFeature: [type(named: name, declarations: [])], leavesOut: ["Feature"]).flatMap { module in
			module.name == "App" ? [
				ModuleFixture(name: "Lobby", packageName: "Shop", swiftFileContent: ["import Feature\n\n" + type(named: "Hall", isSeam: true, declarations: ["@Instantiated let page: Page"])], dependencies: ["Kit", "Feature"]),
				ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContent: module.swiftFileContent, dependencies: module.dependencies + ["Lobby"]),
			] : [module]
		}
	}

	/// An app that opens a library type, which opens the page of each of `count` modules, each with `places` places.
	private static func floors(_ count: Int, roots: Int, places: Int, leavesOut: Bool) -> [ModuleFixture] {
		let floors = (0..<count).map { "Floor\($0)" }
		return [kit] + floors.map { floor in
			ModuleFixture(name: floor, packageName: "Shop", swiftFileContent: ["import Kit\n\n" + type(named: "\(floor)Page", declarations: [optionalBanner, "@Instantiated(onlyIfAvailable: true) let door: (any Door)?"].prefix(places).map(\.self))], dependencies: ["Kit"])
		} + [
			ModuleFixture(name: "Shared", packageName: "Shop", swiftFileContent: [floors.map { "import \($0)\n" }.joined() + "\n" + type(named: "Shell", isSeam: true, declarations: floors.map { "@Instantiated let page\($0): \($0)Page" })], dependencies: ["Kit"] + floors),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ["import Kit\n\n" + fill(named: "SaleBanner", declarations: [])] + (0..<roots).map { "import Shared\n\n" + type(named: "Root\($0)", isRoot: true, declarations: ["@Instantiated let shell: Shell"]) }, dependencies: ["Kit"] + (leavesOut ? [] : floors) + ["Shared"]),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How many modules the run of the app of `modules` read without having them in its list.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func readModulesNotListed(in modules: [ModuleFixture]) async throws -> Int {
		let work = GenerationWorkCount(of: [.readingModuleNotListed])
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		return work.elementCount
	}

	/// The steps of every run over `modules`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(of modules: [ModuleFixture]) async throws -> Int {
		let work = GenerationWorkTotals()
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
		return work.recorded.reduce(0) { $0 + $1.elementCount }
	}
}
