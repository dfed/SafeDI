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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// `Street` calls the library type `Block`, whose `House` holds the `Room` with a `Window`. SafeDI 2.4.6 never asked for that
/// place, and gave it `nil`, where the app’s `Pane` now reads a `Lamp`. The place stays `nil`, but not where the app sees a library
/// type that passes up a required place reached the same way, wherever it stands and whether or not anything calls it: SafeDI 2.4.6
/// gave it `nil` too, which doesn’t compile. There the app’s `Pane` fills the place.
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

	/// The builder that fills the `Window` hands on the `Lamp` of its own `House`.
	@Test(arguments: RequiredPlace.allCases.filter { !$0.isPaneInLibraryTown }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsHouse_whenModuleHasRequiredPlaceBeneathFulfillersLevel(place: RequiredPlace, reversed: Bool) async throws {
		let app = Self.app(place)
		// One module sees every type, so there the place that no called type leads to needs a fulfilling type too.
		let oneModule = Self.app(place, declaresDuct: true).oneModule(reversed: reversed)
		var files = [URL]()
		defer { filesToDelete += files }
		let probe = "{ (house: House) in ((house.den as! Room).window as? Pane)?.lamp === house.lamp }(\(place.street).block.houseBuilder.instantiate() as! House)"
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: oneModule, probe: probe, filesToDelete: &files)
	}

	/// SafeDI follows values only from an app, so the library that declares the `Pane` gets the error.
	@Test(arguments: RequiredPlace.allCases.filter(\.isPaneInLibraryTown), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillFinding_whenLibraryFillsPlaceBesideRequiredPlaceBeneathFulfillersLevel(place: RequiredPlace, reversed: Bool) async {
		let modules = Self.app(place).modules(reversed: reversed)
		let moduleOfPane = "Towns"
		await assertThrowsMultiModuleError(inModule: moduleOfPane, diagnostics: { fixtures in
			"""
			\(fixtures[moduleOfPane]!.compilerPath(of: "\(moduleOfPane).swift")):\(Self.line(of: "@Received public let lamp: Lamp", in: moduleOfPane, of: modules)):2: error: `Pane` receives `lamp: Lamp`, which `House` builds above `Street`’s call of `Room`, but `Street` passes the builder for `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Room`, so SafeDI hands it to the builder, or move `Pane` to module `Streets` or a module that `Streets` lists among its SafeDI dependencies, so `Street` fills the builder itself.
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
		let app = Self.app(.besideInTheApp, stallIsReachedStraight: true).withLibraryTypesForRoots
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "false", splitProbe: "\(Self.room(of: "Root().street")).window != nil", filesToDelete: &files)
	}

	/// Every place can be filled, so the app gets each value that one module builds.
	@Test(arguments: RequiredPlace.allCases.filter { ![.calledByNobody, .calledByNobodyInModuleOfItsOwn, .calledByNobodyBesideLibraryThatFills].contains($0) }, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenModuleHasRequiredPlaceBeneathFulfillersLevelAndPlaceReadsNothing(place: RequiredPlace, reversed: Bool) async throws {
		let app = Self.app(place, paneReadsLamp: false)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: "\(Self.room(of: place.street)).window != nil", filesToDelete: &files)
	}

	/// The library `Town` alone gives the `Window` of its `Room` the value `nil`, since its `Pane` needs a `Seal` that only the app
	/// makes. Its module also declares the root `Demo`, whose `Alley` leads to a required place beneath a fulfiller’s own level, so
	/// `Town` asks for the `Seal` instead. An app that works out `Town`’s initializer from its module’s files calls it as that
	/// module writes it.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsInitializerThatLibraryWrites_whenRootOfItsModuleReachesRequiredPlaceBeneathFulfillersLevel(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let app = Self.appWithRootDemoBesideTown()
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), integration: integration, oneModule: app.oneModule(reversed: reversed), probe: "((\(Self.room(of: "Root().town.street")).window as? Pane)?.seal as? AppSeal) != nil", filesToDelete: &files)
	}

	/// The library type `Shop` sees the `Street` that only the `Mall`, a root of its module, calls. So it asks its caller for what the
	/// `Pane` leads to, and gives the place no `nil`. A module of an app settles the `Shop` again where it is given its source.
	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlace_whenOnlyRootOfItsModuleCallsLibraryTypeOfModuleWithRequiredPlace(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let app = Self.appWithRootBesideLibraryType(fillsStove: true)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), integration: integration, oneModule: app.oneModule(reversed: reversed), probe: "((Root().shop.lane.tower.suiteBuilder.instantiate() as! Suite).loft as! Attic).window != nil", filesToDelete: &files)
	}

	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNoInstantiableFound_whenOnlyRootOfItsModuleCallsLibraryTypeOfModuleWithRequiredPlaceAndNothingFillsPlaceBeneathOther(integration: MultiModuleIntegration, reversed: Bool) async {
		let modules = Self.appWithRootBesideLibraryType(fillsStove: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.errorOfMissingStove(root: "@Instantiated public let shop: Shop", chain: "Root -> Shop -> Lane", in: fixtures, of: modules, integration)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app’s own root, not one of its library types, leads to the place that would stay `nil`.
	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsNoInstantiableFound_whenRootCallsLibraryTypeBesideModuleWithRequiredPlaceAndNothingFillsPlaceBeneathOther(integration: MultiModuleIntegration, reversed: Bool) async {
		let modules = Self.appWhoseRootCallsLane().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			Self.errorOfMissingStove(root: "@Instantiated public let lane: Lane", chain: "Root -> Lane", in: fixtures, of: modules, integration)
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// An app’s run reads a library that it never calls only where a place would stay `nil`, and once.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesNoLibraryItDoesNotCall_whenNoPlaceWouldStayNil() async {
		let modules = Self.app(.calledByNobodyInModuleOfItsOwn, paneReadsLamp: false).modules(reversed: false)
		var files = [URL]()
		defer { filesToDelete += files }
		let settled = await Self.modulesSettledByRunOfApp {
			_ = try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &files)
		}
		#expect(settled == ["Houses": 1, "Plans": 1, "Rooms": 1, "Streets": 1])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesLibraryItDoesNotCallOnce_whenPlaceWouldStayNil() async {
		let modules = Self.app(.calledByNobodyInModuleOfItsOwn).modules(reversed: false)
		var files = [URL]()
		defer { filesToDelete += files }
		let settled = await Self.modulesSettledByRunOfApp {
			_ = try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &files)
		}
		#expect(settled == ["Alleys": 1, "Houses": 1, "Plans": 1, "Rooms": 1, "Streets": 1])
	}

	/// The module of the `Shop` is settled again without places left `nil`, and no other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_settlesOnlyModuleThatLeftPlaceNilTwice_whenItSeesLibraryTypeOfModuleWithRequiredPlace() async {
		let modules = Self.appWithRootBesideLibraryType(fillsStove: true).modules(reversed: false)
		var files = [URL]()
		defer { filesToDelete += files }
		let settled = await Self.modulesSettledByRunOfApp {
			_ = try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, filesToDelete: &files)
		}
		#expect(settled == ["Attics": 1, "Cabins": 1, "Houses": 1, "Lanes": 1, "Malls": 2, "Plans": 1, "Rooms": 1, "Streets": 1])
	}

	/// How many times the `App`’s run settles the library types of each other module.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func modulesSettledByRunOfApp(_ body: () async -> Void) async -> [String: Int] {
		let (stream, continuation) = AsyncStream.makeStream(of: String.self)
		await GenerationLayerObservation.$observer.withValue(TaskLocalFunction { runModuleName, layer in
			if case let .seamSignatures(moduleName?, inCallersView: false) = layer, runModuleName == "App", moduleName != "App" {
				continuation.yield(moduleName)
			}
		}) {
			await body()
		}
		continuation.finish()
		var counts = [String: Int]()
		for await moduleName in stream {
			counts[moduleName, default: 0] += 1
		}
		return counts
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
		/// The same, and the `Alley` stands in a module of its own, no type of which is called.
		case calledByNobodyInModuleOfItsOwn
		/// The same, and the library `Town` declares the `Pane`, so that it gets the error.
		case calledByNobodyBesideLibraryThatFills
		/// The library `Town` fills the `Vent`, so that no place of the `Alley` is left to the app, whose module sees neither.
		case filledByLibraryBetween

		var testDescription: String {
			rawValue
		}

		/// The `Street` of the app’s root.
		var street: String {
			switch self {
			case .inTheSameRoom, .beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .besideInTheApp, .calledByNobody, .calledByNobodyInModuleOfItsOwn: "Root().street"
			case .aroundThePlace: "(((Root().alley.yard.shedBuilder.instantiate() as! Shed).nook as! Stall).vent as! Duct).street"
			case .beneathThePlaceThatLibraryFills, .calledByNobodyBesideLibraryThatFills, .filledByLibraryBetween: "Root().town.street"
			}
		}

		/// Whether the library `Town` declares the `Pane`.
		var isPaneInLibraryTown: Bool {
			self == .beneathThePlaceThatLibraryFills || self == .calledByNobodyBesideLibraryThatFills
		}
	}

	private static func room(of street: String) -> String {
		"((\(street).block.houseBuilder.instantiate() as! House).den as! Room)"
	}

	private static func app(_ place: RequiredPlace, paneReadsLamp: Bool = true, stallIsReachedStraight: Bool = false, declaresDuct: Bool = false) -> LibraryOwnTreeApp {
		let street = "@Instantiated public let street: Street"
		let alley = "@Instantiated public let alley: Alley"
		let vent = "@Instantiated public let vent: any Vent"
		let hasAlley = place != .inTheSameRoom
		let hasTown = place == .filledByLibraryBetween || place.isPaneInLibraryTown
		let hasModuleOfAlley = hasTown || place == .beneathThePlaceInModuleOfItsOwn || place == .calledByNobodyInModuleOfItsOwn
		let isAlleyCalled = ![.calledByNobody, .calledByNobodyInModuleOfItsOwn, .calledByNobodyBesideLibraryThatFills].contains(place)
		let isPaneInTown = place.isPaneInLibraryTown
		let alleyType = type("Alley", isLibraryType: true, [stallIsReachedStraight ? "@Instantiated public let stall: Stall" : "@Instantiated public let yard: Yard"])
		let duct = type("Duct", fulfilling: "Vent", place == .aroundThePlace ? [street] : [])
		let pane = type("Pane", fulfilling: "Window", (paneReadsLamp ? ["@Received public let lamp: Lamp"] : []) + ([.beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .beneathThePlaceThatLibraryFills].contains(place) ? [alley] : []))
		let propertiesOfRoot = switch place {
		case .inTheSameRoom, .beneathThePlace, .beneathThePlaceInModuleOfItsOwn, .calledByNobody, .calledByNobodyInModuleOfItsOwn: [street]
		case .aroundThePlace: [alley]
		case .besideInTheApp: [street, alley]
		case .beneathThePlaceThatLibraryFills, .calledByNobodyBesideLibraryThatFills, .filledByLibraryBetween: ["@Instantiated public let town: Town"]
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
		modules.append(("App", (place == .filledByLibraryBetween || !(isAlleyCalled || declaresDuct) ? [] : [duct]) + (isPaneInTown ? [] : [pane]) + [type("Root", isRoot: true, propertiesOfRoot)]))
		return app(named: "required-place-passed-nil-\(place.rawValue)", of: modules)
	}

	/// `Mall`, a root, calls the `Street`, whose module has a required place beneath the level of the `House`. The library type
	/// `Shop` of the same module calls only the `Lane`, whose `Attic` holds the `Window`. The `Pane` that would fill it leads to
	/// the `Cabin`’s required `Stove`, which only the app can fill.
	private static func appWithRootBesideLibraryType(fillsStove: Bool) -> LibraryOwnTreeApp {
		app(named: "root-beside-library-type", of: librariesOfStreetAndLane + [
			("Malls", [
				type("Duct", fulfilling: "Vent", []),
				type("Pane", fulfilling: "Window", ["@Instantiated public let cabin: Cabin"]),
				type("Shop", isLibraryType: true, ["@Instantiated public let lane: Lane"]),
				type("Mall", isRoot: true, ["@Instantiated public let street: Street"]),
			]),
			("App", (fillsStove ? [type("Range", fulfilling: "Stove", [])] : []) + [type("Root", isRoot: true, ["@Instantiated public let shop: Shop"])]),
		])
	}

	/// The root calls the `Lane` itself. Nothing calls the `Street`, whose module has a required place beneath the level of the
	/// `House`, and nothing fulfills the `Stove`.
	private static func appWhoseRootCallsLane() -> LibraryOwnTreeApp {
		app(named: "root-calls-lane", of: librariesOfStreetAndLane + [
			("App", [
				type("Pane", fulfilling: "Window", ["@Instantiated public let cabin: Cabin"]),
				type("Root", isRoot: true, ["@Instantiated public let lane: Lane"]),
			]),
		])
	}

	private static var librariesOfStreetAndLane: [(name: String, declarations: [String])] {
		[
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
		]
	}

	/// The modules beneath the `Alley` and the `Street`.
	private static func modulesOfRooms(roomHoldsVent: Bool) -> [(name: String, declarations: [String])] {
		let vent = "@Instantiated public let vent: any Vent"
		return [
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
				type("Room", isLibraryType: true, fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"] + (roomHoldsVent ? [vent] : [])),
				type("Stall", isLibraryType: true, fulfilling: "Nook", [vent]),
			]),
		]
	}

	private static func appWithRootDemoBesideTown() -> LibraryOwnTreeApp {
		app(named: "root-demo-beside-town", of: modulesOfRooms(roomHoldsVent: false) + [
			("Alleys", [type("Alley", isLibraryType: true, ["@Instantiated public let yard: Yard"])]),
			("Streets", [type("Street", isLibraryType: true, ["@Instantiated public let block: Block"])]),
			("Towns", [
				"public protocol Seal: Sendable {}",
				type("Pane", fulfilling: "Window", ["@Instantiated public let seal: any Seal"]),
				type("Duct", fulfilling: "Vent", []),
				type("Town", isLibraryType: true, ["@Instantiated public let street: Street"]),
				type("Demo", isRoot: true, ["@Instantiated public let alley: Alley"]),
			]),
			("App", [
				type("AppSeal", fulfilling: "Seal", []),
				type("Root", isRoot: true, ["@Instantiated public let town: Town"]),
			]),
		])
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

	/// The error for the `Stove` that `declaration` of the app’s root leads to by `chain`.
	private static func errorOfMissingStove(root declaration: String, chain: String, in fixtures: [String: FixturePaths], of modules: [ModuleFixture], _ integration: MultiModuleIntegration) -> String {
		"""
		\(path(of: "App", in: fixtures, integration)):\(line(of: declaration, in: "App", of: modules)):2: error: No @Instantiable type or extension that module `App` can see fulfills `Stove`, which @Instantiated property `stove: any Stove` instantiates in chain: \(chain) -> Tower -> Suite -> Attic -> Pane -> Cabin. `Cabin` generates its dependency tree in module `Cabins`, which cannot see one either, so the initializer SafeDI generated for it takes `stoveBuilder`, whose member `stove` builds `stove`, and the root `Root` must fill it. Decorate `Stove`, or an extension of it, with @Instantiable; list `Stove` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it; or, if such a declaration is in another module, make that module one SafeDI reads for this target: add its target to this target’s `dependencies` in `Package.swift`, declare that module with `safedi_swift_library` (or a `safedi_compile` rule) and list its `<name>_safedi` target in this target’s `safedi_deps` under Bazel, or give its target `SafeDI.preCompileScript` and list its module in the `dependencies:` of this target’s `SafeDI.preCompileScript` under Tuist.
		\(path(of: "Cabins", in: fixtures, integration)):\(line(of: "@Instantiated public let stove: any Stove", in: "Cabins", of: modules)):2: note: `Cabin` instantiates `stove: any Stove` here.
		"""
	}

	/// The path that an error prints for `moduleName`’s file.
	private static func path(of moduleName: String, in fixtures: [String: FixturePaths], _ integration: MultiModuleIntegration) -> String {
		let path = fixtures[moduleName]!.compilerPath(of: "\(moduleName).swift")
		return switch integration {
		case .moduleInfo: path
		case .swiftPackagePlugin: NormalizedFilePath(path).path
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
