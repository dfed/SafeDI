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

/// `Street` calls the library type `Block`, whose `House` holds the `Room` with a `Window`. SafeDI 2.4.6 never asked for that
/// place, and gave it `nil`, where the app’s `Pane` now reads a `Lamp` that no builder can hand it. The place stays `nil`, but not
/// where a library type passes up a required place reached the same way, wherever it stands: SafeDI 2.4.6 gave it `nil` too, which
/// doesn’t compile, so the app gets the error.
struct SafeDIToolLibraryRequiredPlacePassedNilTests: ~Copyable {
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

	@Test(arguments: RequiredPlace.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenModuleHasRequiredPlaceBeneathFulfillersLevel(place: RequiredPlace, reversed: Bool) async {
		let modules = Self.app(place).modules(reversed: reversed)
		let moduleOfPane = place == .beneathThePlaceThatLibraryFills ? "Towns" : "App"
		await assertThrowsMultiModuleError(inModule: moduleOfPane, diagnostics: { fixtures in
			"""
			\(fixtures[moduleOfPane]!.compilerPath(of: "\(moduleOfPane).swift")):\(Self.line(of: "@Received public let lamp: Lamp", in: moduleOfPane, of: modules)):2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street` fills the builder itself.
			\(fixtures["Houses"]!.compilerPath(of: "Houses.swift")):\(Self.line(of: "@Instantiated public let lamp: Lamp", in: "Houses", of: modules)):2: note: `House` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library compiled with SafeDI 2.4.6, which asked for the required place.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenRequiredPlaceWasAskedForBefore(reversed: Bool) async throws {
		let app = Self.app(.besideInTheApp, stallIsReachedStraight: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: "\(Self.room(of: "Root().street")).window != nil", filesToDelete: &files)
	}

	/// Every place can be filled, so the app gets each value that one module builds.
	@Test(arguments: RequiredPlace.allCases.filter { $0 != .calledByNobody }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenModuleHasRequiredPlaceBeneathFulfillersLevelAndPlaceReadsNothing(place: RequiredPlace, reversed: Bool) async throws {
		let app = Self.app(place, paneReadsLamp: false)
		var files = [URL]()
		defer { filesToDelete += files }
		let street = switch place {
		case .inTheSameRoom, .beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .besideInTheApp, .calledByNobody: "Root().street"
		case .aroundThePlace: "(((Root().alley.yard.shedBuilder.instantiate() as! Shed).nook as! Stall).vent as! Duct).street"
		case .beneathThePlaceThatLibraryFills, .filledByLibraryBetween: "Root().town.street"
		}
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "\(Self.room(of: street)).window != nil", filesToDelete: &files)
	}

	/// A module of an app settles the library types of the `Mall`’s module again where it is given their source, and knows nothing
	/// of what only the `Mall` calls.
	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNil_whenOnlyRootOfItsModuleCallsLibraryTypeOfModuleWithRequiredPlace(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let app = Self.appWithRootBesideLibraryType(fillsStove: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), integration: integration, oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: "((Root().shop.lane.tower.suiteBuilder.instantiate() as! Suite).loft as! Attic).window != nil", filesToDelete: &files)
	}

	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_compiles_whenOnlyRootOfItsModuleCallsLibraryTypeOfModuleWithRequiredPlaceAndNothingFillsPlaceBeneathOther(integration: MultiModuleIntegration, reversed: Bool) async throws {
		_ = try await executeSafeDIToolMultiModuleTest(modules: Self.appWithRootBesideLibraryType(fillsStove: false).modules(reversed: reversed), integration: integration, filesToDelete: &filesToDelete)
	}

	// MARK: Apps

	/// Where the required place stands that SafeDI 2.4.6 gave `nil`: the `Vent` of the `Room` itself, or that of a `Stall`, which
	/// an `Alley` reaches as the `Street` reaches the `Room`.
	enum RequiredPlace: String, CaseIterable, CustomTestStringConvertible {
		/// Beside the `Window`.
		case inTheSameRoom
		/// The `Pane` that fills the `Window` builds the `Alley`.
		case beneathThePlace
		/// The same, and no module declares both the `Street` and the `Alley`.
		case beneathThePlaceInModuleOfItsOwn
		/// The same, and the library `Town` declares the `Pane`, so that it gets the error.
		case beneathThePlaceThatLibraryFills
		/// The `Duct` that fills the `Vent` builds the `Street`.
		case aroundThePlace
		/// The root builds the `Alley`.
		case besideInTheApp
		/// Nothing builds the `Alley`, which the module of the `Street` declares.
		case calledByNobody
		/// The library `Town` fills the `Vent`, so that no place of the `Alley` is left to the app, whose module sees neither.
		case filledByLibraryBetween

		var testDescription: String {
			rawValue
		}
	}

	private static func room(of street: String) -> String {
		"((\(street).block.houseBuilder.instantiate() as! House).den as! Room)"
	}

	private static func app(_ place: RequiredPlace, paneReadsLamp: Bool = true, stallIsReachedStraight: Bool = false) -> LibraryOwnTreeApp {
		let street = "@Instantiated public let street: Street"
		let alley = "@Instantiated public let alley: Alley"
		let vent = "@Instantiated public let vent: any Vent"
		let hasAlley = place != .inTheSameRoom
		let hasTown = place == .filledByLibraryBetween || place == .beneathThePlaceThatLibraryFills
		let hasModuleOfAlley = hasTown || place == .beneathThePlaceInModuleOfItsOwn
		let isPaneInTown = place == .beneathThePlaceThatLibraryFills
		let alleyType = type("Alley", isLibraryType: true, [stallIsReachedStraight ? "@Instantiated public let stall: Stall" : "@Instantiated public let yard: Yard"])
		let duct = type("Duct", fulfilling: "Vent", place == .aroundThePlace ? [street] : [])
		let pane = type("Pane", fulfilling: "Window", (paneReadsLamp ? ["@Received public let lamp: Lamp"] : []) + ([.beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .beneathThePlaceThatLibraryFills].contains(place) ? [alley] : []))
		let propertiesOfRoot = switch place {
		case .inTheSameRoom, .beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .calledByNobody: [street]
		case .aroundThePlace: [alley]
		case .besideInTheApp: [street, alley]
		case .beneathThePlaceThatLibraryFills, .filledByLibraryBetween: ["@Instantiated public let town: Town"]
		}
		var modules: [(name: String, declarations: [String])] = [
			("Plans", [
				["Window", "Home", "Den", "Vent", "Shelter", "Nook"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"),
				type("Lamp", []),
				type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"]),
				type("Yard", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Shed\") public let shedBuilder: ErasedInstantiator<(), any Shelter>"]),
			]),
			("Houses", [
				type("House", isLibraryType: true, fulfilling: "Home", ["@Instantiated public let lamp: Lamp", "@Instantiated public let den: any Den"]),
				type("Shed", isLibraryType: true, fulfilling: "Shelter", ["@Instantiated public let nook: any Nook"]),
			]),
			("Rooms", [
				type("Room", isLibraryType: true, fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"] + (hasAlley ? [] : [vent])),
				type("Stall", isLibraryType: true, fulfilling: "Nook", [vent]),
			]),
		]
		if hasModuleOfAlley {
			modules.append(("Alleys", [alleyType]))
		}
		modules.append(("Streets", [type("Street", isLibraryType: true, ["@Instantiated public let block: Block"])] + (hasAlley && !hasModuleOfAlley ? [alleyType] : [])))
		if hasTown {
			modules.append(("Towns", [isPaneInTown ? pane : duct, type("Town", isLibraryType: true, isPaneInTown ? [street] : [alley, street])]))
		}
		modules.append(("App", (place == .filledByLibraryBetween || place == .calledByNobody ? [] : [duct]) + (isPaneInTown ? [] : [pane]) + [type("Root", isRoot: true, propertiesOfRoot)]))
		return app(named: "required-place-passed-nil-\(place.rawValue)", of: modules)
	}

	/// `Mall`, a root, calls the `Street`, whose module has a required place beneath the level of the `House`. The library type
	/// `Shop` of the same module calls only the `Lane`, whose `Attic` holds the `Window`. The `Pane` that would fill it leads to
	/// the `Cabin`’s required `Stove`, which only the app can fill.
	private static func appWithRootBesideLibraryType(fillsStove: Bool) -> LibraryOwnTreeApp {
		let modules: [(name: String, declarations: [String])] = [
			("Plans", [
				["Window", "Home", "Den", "Vent", "Flat", "Loft", "Stove"].map { "public protocol \($0): Sendable {}" }.joined(separator: "\n"),
				type("Block", isLibraryType: true, ["@Instantiated(fulfilledByType: \"House\") public let houseBuilder: ErasedInstantiator<(), any Home>"]),
				type("Tower", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Suite\") public let suiteBuilder: ErasedInstantiator<(), any Flat>"]),
			]),
			("Houses", [
				type("House", isLibraryType: true, fulfilling: "Home", ["@Instantiated public let den: any Den"]),
				type("Suite", isLibraryType: true, fulfilling: "Flat", ["@Instantiated public let loft: any Loft"]),
			]),
			("Rooms", [type("Room", isLibraryType: true, fulfilling: "Den", ["@Instantiated public let vent: any Vent"])]),
			("Attics", [type("Attic", isLibraryType: true, fulfilling: "Loft", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"])]),
			("Cabins", [type("Cabin", isLibraryType: true, ["@Instantiated public let stove: any Stove"])]),
			("Streets", [type("Street", isLibraryType: true, ["@Instantiated public let block: Block"])]),
			("Lanes", [type("Lane", isLibraryType: true, ["@Instantiated public let tower: Tower"])]),
			("Malls", [
				type("Duct", fulfilling: "Vent", []),
				type("Pane", fulfilling: "Window", ["@Instantiated public let cabin: Cabin"]),
				type("Shop", isLibraryType: true, ["@Instantiated public let lane: Lane"]),
				type("Mall", isRoot: true, ["@Instantiated public let street: Street"]),
			]),
			("App", (fillsStove ? [type("Range", fulfilling: "Stove", [])] : []) + [type("Root", isRoot: true, ["@Instantiated public let shop: Shop"])]),
		]
		return app(named: "root-beside-library-type", of: modules)
	}

	private static func app(named name: String, of modules: [(name: String, declarations: [String])]) -> LibraryOwnTreeApp {
		let text = modules.enumerated().flatMap { index, module in
			["// module: \(module.name) package: Town"] + modules.prefix(index).map { "import \($0.name)" } + module.declarations
		}.joined(separator: "\n")
		return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	private static func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling type: String? = nil, _ declarations: [String]) -> String {
		let arguments = (isLibraryType ? ["generateDependencyTree: true"] : []) + (isRoot ? ["isRoot: true"] : []) + (type.map { ["fulfillingAdditionalTypes: [(any \($0)).self]"] } ?? [])
		let properties = declarations.map { $0.split(separator: " let ", maxSplits: 1)[1].split(separator: ": ", maxSplits: 1) }
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(name): Instantiable\(type.map { ", \($0)" } ?? ""), @unchecked Sendable {
			public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
		\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
		}
		"""
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
