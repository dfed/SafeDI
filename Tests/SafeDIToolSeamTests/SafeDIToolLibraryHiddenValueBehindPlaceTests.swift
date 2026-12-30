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

/// `Kit`’s `Room` opens `Hat` and `Cap`, which `Feature` fills, and `CapFill` holds a `Room` again beside a `Rope` of its own. `HatFill`
/// opens a `Vent`, which `Extra` fills, and `VentFill` a `Grille`, which the app fills with a type that reads the rope. Where
/// `CapFill` declares `room` before `rope`, there is no rope yet when the inner `Room` is built. The library `Feature` says so of
/// its place for the `Vent`, and what `VentFill` opens stands inside that place.
struct SafeDIToolLibraryHiddenValueBehindPlaceTests: ~Copyable {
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

	/// The reader would get the root’s rope, or `nil`, in the inner `Room` without a word.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOnWayRound_whenPlaceInsideFillReadsValueDeclaredAfterTheCall(integration: MultiModuleIntegration, isRequired: Bool) async {
		let modules = Self.app(ropeHolder: .capFill, isRequired: isRequired).modules(reversed: false)
		let rope = isRequired ? "Rope" : "Rope?"
		let remedy = isRequired
			? "declare `@Received let rope: Rope` on `Room`, with `rope` declared above every `Room`, so SafeDI hands it to the builder; receive it only if available on `Room` and `GrilleFill`, with `@Received(onlyIfAvailable: true) let rope: Rope?`"
			: "declare `@Received(onlyIfAvailable: true) let rope: Rope?` on `Room`, so SafeDI hands it to the builder"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.path(to: "App", in: fixtures, integration: integration)):\(Self.line(of: "public let rope: \(rope)", in: "App", of: modules)):2: error: `GrilleFill` receives `rope: \(rope)`, which `CapFill` declares between the builder for `Room`’s `cap: ErasedInstantiator<(), any Cap>` (`cap` of `capFill_CapBuilder`) and the call by which `CapFill` instantiates `Room` again (`room`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `CapFill`’s values. Declare `rope` before `room` in `CapFill`, so that call hands it to the builder; \(remedy); or move the type that fulfills `Hat`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
			\(Self.path(to: "Feature", in: fixtures, integration: integration)):\(Self.line(of: "public let rope: Rope", in: "Feature", of: modules)):2: note: `CapFill` declares `rope: Rope` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error says to declare first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenValueIsDeclaredBeforeTheCall(isRequired: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(ropeHolder: .capFill, isRequired: isRequired), reversed: true)
	}

	/// `Hall`, a type of the library `Kit` itself, holds the rope and the builder for a `Cap`: its code hands the rope on.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceInsideFillTheValueOfItsRound_whenTypeThatOpensTheFillHoldsIt(isRequired: Bool, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app(ropeHolder: .hall, isRequired: isRequired), reversed: reversed)
	}

	/// Each library in a row of them fills the place of the one before and opens one of its own, and each takes over what its place
	/// is told to hide: once for each label, in line with the libraries.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_takesOverHiddenValuesInLineWithLibrariesAndLabels_whenEachOpensPlaceInsideFillOfTheOneBefore() async throws {
		var steps = [[Int]]()
		for libraryCount in [4, 8, 16] {
			var stepsOfLibraries = [Int]()
			for ropeCount in [4, 8, 16] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.row(ofLibraries: libraryCount, ropeCount: ropeCount).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsOfLibraries.append(work.recorded.reduce(0) { [.gatheringHiddenValuesOfFills, .makingDeclarationsHiddenFromFills].contains($1.step) ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsOfLibraries)
		}
		#expect(steps == [[160, 288, 544], [280, 504, 952], [520, 936, 1_768]])
	}

	// MARK: Apps

	private enum RopeHolder {
		case capFill
		case hall
	}

	private static func app(ropeHolder: RopeHolder, isRequired: Bool) -> LibraryOwnTreeApp {
		let cap = #"@Instantiated(fulfilledByType: "CapFill") public let cap: ErasedInstantiator<(), any Cap>"#
		let rope = "@Instantiated public let rope: Rope"
		let isInHall = ropeHolder == .hall
		let room = type("Room", "generateDependencyTree: true", holding: ["@Instantiated public let hat: any Hat", isInHall ? "@Instantiated public let hall: Hall" : cap])
		let capFill = type("CapFill", "fulfillingAdditionalTypes: [(any Cap).self]", conformingTo: "Cap", holding: ["@Instantiated public let room: Room"] + (isInHall ? [] : [rope]))
		let capOfRoom = isInHall ? "hall.cap" : "cap"
		return app(
			name: "value-behind-place",
			kit: [type("Rope"), room] + (isInHall ? [type("Hall", holding: [rope, cap])] : []),
			protocols: ["Hat", "Cap", "Vent", "Grille"],
			libraries: [
				("Feature", [
					capFill,
					type("HatFill", "fulfillingAdditionalTypes: [(any Hat).self]", conformingTo: "Hat", holding: ["@Instantiated(onlyIfAvailable: true) public let vent: (any Vent)?"]),
					type("House", "generateDependencyTree: true", holding: ["@Instantiated public let room: Room"]),
				]),
				("Extra", [
					type("VentFill", "fulfillingAdditionalTypes: [(any Vent).self]", conformingTo: "Vent", holding: ["@Instantiated(onlyIfAvailable: true) public let grille: (any Grille)?"]),
					type("Porch", "generateDependencyTree: true", holding: ["@Instantiated public let house: House"]),
				]),
			],
			app: [
				type("GrilleFill", "fulfillingAdditionalTypes: [(any Grille).self]", conformingTo: "Grille", holding: [isRequired ? "@Received public let rope: Rope" : "@Received(onlyIfAvailable: true) public let rope: Rope?"]),
				type("Root", "isRoot: true", holding: [rope, "@Instantiated public let porch: Porch"]),
			],
			openedValues: """
			{
				let first = Root().porch.house.room
				let second = (first.\(capOfRoom).instantiate() as! CapFill).room
				let third = (second.\(capOfRoom).instantiate() as! CapFill).room
				return [first, second, third].map { (($0.hat as! HatFill).vent as! VentFill).grille as Any }
			}()
			""",
		)
	}

	private static func row(ofLibraries libraryCount: Int, ropeCount: Int) -> LibraryOwnTreeApp {
		let ropes = 0..<ropeCount
		let ropeProperties = ropes.map { "@Instantiated public let rope\($0): Rope\($0)" }
		let librariesInRow = (0..<libraryCount).map { index -> (name: String, types: [String]) in
			let next = "vent\(index + 1): (any Vent\(index + 1))?"
			let house = index == 0 ? "House" : "Porch\(index - 1)"
			return ("Extra\(index)", [
				type("VentFill\(index)", "fulfillingAdditionalTypes: [(any Vent\(index)).self]", conformingTo: "Vent\(index)", holding: ["@Instantiated(onlyIfAvailable: true) public let \(next)"]),
				type("Porch\(index)", "generateDependencyTree: true", holding: ["@Instantiated public let house: \(house)"]),
			])
		}
		let feature: (name: String, types: [String]) = ("Feature", [
			type("CapFill", "fulfillingAdditionalTypes: [(any Cap).self]", conformingTo: "Cap", holding: ["@Instantiated public let room: Room"] + ropeProperties),
			type("HatFill", "fulfillingAdditionalTypes: [(any Hat).self]", conformingTo: "Hat", holding: ["@Instantiated(onlyIfAvailable: true) public let vent0: (any Vent0)?"]),
			type("House", "generateDependencyTree: true", holding: ["@Instantiated public let room: Room"]),
		])
		let room = type("Room", "generateDependencyTree: true", holding: ["@Instantiated public let hat: any Hat", #"@Instantiated(fulfilledByType: "CapFill") public let cap: ErasedInstantiator<(), any Cap>"#])
		return app(
			name: "row-of-libraries",
			kit: ropes.map { type("Rope\($0)") } + [room],
			protocols: ["Hat", "Cap"] + (0...libraryCount).map { "Vent\($0)" },
			libraries: [feature] + librariesInRow,
			app: [
				type("GrilleFill", "fulfillingAdditionalTypes: [(any Vent\(libraryCount)).self]", conformingTo: "Vent\(libraryCount)"),
				type("Root", "isRoot: true", holding: ["@Instantiated public let porch: Porch\(libraryCount - 1)"]),
			],
			openedValues: nil,
		)
	}

	/// Each module sees every module before it.
	private static func app(name: String, kit: [String], protocols: [String], libraries: [(name: String, types: [String])], app: [String], openedValues: String?) -> LibraryOwnTreeApp {
		let modules = [("Kit", protocols.map { "public protocol \($0): Sendable {}" } + kit)] + libraries + [("App", app)]
		let text = modules.enumerated().map { index, module in
			"// module: \(module.0) package: shop\n" + (modules.prefix(index).map { "import \($0.0)" } + ["import SafeDI"] + module.1).joined(separator: "\n")
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
	}

	private static func type(_ name: String, _ arguments: String = "", conformingTo conformance: String = "", holding declarations: [String] = []) -> String {
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		let parameters = properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", ")
		let assignments = properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
		public final class \(name): Instantiable\(conformance.isEmpty ? "" : ", \(conformance)"), @unchecked Sendable {
			public init(\(parameters)) { \(assignments) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	private static func path(to moduleName: String, in fixtures: [String: FixturePaths], integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo:
			fixtures[moduleName]!["\(moduleName).swift"]
		case .swiftPackagePlugin:
			NormalizedFilePath(fixtures[moduleName]!.compilerPath(of: "\(moduleName).swift")).path
		}
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
