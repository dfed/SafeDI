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

/// `Street`, a library type, holds `House`, a library type of another module, and fills its place `den` with `Room`, a library type
/// of a third, whose `window` only the app builds. `House`’s tree holds a loop of `West` and `East`, and opens `West` in a
/// `@Sendable` function, which can’t capture the plain level that the later rounds’ `Room`s read. The member for the property of
/// `House` that leads to `East` takes what `House` builds before that property, which the function can’t give it, so `Streets` hands
/// the function a level of its own.
struct SafeDIToolLibraryLevelLostInSomeOrderTests: ~Copyable {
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

	/// In one order the member takes a value that the function can’t give, so the function has a level of its own from `Streets`.
	@Test(arguments: Tree.takingValueInSomeOrder, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenMemberLeadingToLaterRoundTakesValueInSomeOrder(tree: Tree, reversed: Bool) async throws {
		try await compareWithOneModule(tree.app, reversed: reversed)
	}

	/// `Gate` reads the yard and `Porch` doesn’t, so the member for the yard takes the porch only where `House` declares that first.
	@Test(arguments: 0..<6)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_inEachOrderOfThreeProperties(order: Int) async throws {
		try await compareWithOneModule(Tree(name: "three properties", house: Tree.gateReadingYard(order: order)).app, reversed: false)
	}

	/// `Room` opens a `Shelf` itself and through a `Nook` that a `@Sendable` function builds, and what fills the shelf’s `hat` opens
	/// `Den`, which holds a `Room` again. The function reads no level that a round makes. SafeDI once made one there where the nook’s
	/// builder stands first, and what the shelf or the nook makes was left out of it: the filler of `Den`’s `vent` read the app’s
	/// first lamp in every later round. `House` hands each of the room’s two builders a level of its own.
	@Test(arguments: LampMaker.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLoopLeadsThroughSendableFunctionToPlaceThatIsAlsoOpenedOutside(lampMaker: LampMaker, isNookFirst: Bool) async throws {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		let lamp = "@Instantiated let lamp: Lamp"
		let hat = "@Instantiated let hat: any Hat"
		let shelfBuilder = "@Instantiated let shelfBuilder: Instantiator<Shelf>"
		let nookBuilder = "@Instantiated let nookBuilder: SendableInstantiator<Nook>"
		let app = LibraryOwnTreeApp(
			name: "shelf on two ways",
			text: """
			// module: Kit package: shop
			public protocol Hat: AnyObject, Sendable {}
			public protocol Vent: AnyObject, Sendable {}
			\(type("Lamp", []))
			\(type("Nook", lampMaker == .nook ? [lamp, shelfBuilder] : [shelfBuilder]))
			\(type("Room", isNookFirst ? [nookBuilder, shelfBuilder] : [shelfBuilder, nookBuilder], isLibraryType: true))
			\(type("Shelf", [lampMaker == .shelf ? lamp : "@Received let lamp: Lamp", hat]))
			// module: Middle package: shop
			import Kit
			\(type("HatFill", ["@Instantiated let denBuilder: Instantiator<Den>"], fulfilling: "Hat"))
			\(type("Den", ["@Instantiated let vent: any Vent", "@Instantiated let room: Room"]))
			\(type("House", ["@Instantiated let denBuilder: SendableInstantiator<Den>"], isLibraryType: true))
			// module: App package: shop
			import Kit
			import Middle
			\(type("VentFill", ["@Received let lamp: Lamp"], fulfilling: "Vent"))
			\(type("Root", [lamp, "@Instantiated let houseBuilder: Instantiator<House>"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		try await compareWithOneModule(app, reversed: false)
	}

	/// Plain builders lead round the same loop, and only the way through the nook makes the lamp: the shelf that `Room` opens itself
	/// hands on the one that the room’s caller has. Where that way came first SafeDI read it alone, and the filler of `Den`’s `vent`
	/// got the app’s first lamp in every later round instead of the nook’s.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenOnlyOneOfTwoWaysToPlaceMakesValueThatLaterRoundsMiss(isNookFirst: Bool) async {
		let modules = Self.modulesOfShelfOnTwoWays(lampMaker: .nook, isNookFirst: isNookFirst, nookBuilder: "Instantiator<Nook>", denBuilder: "Instantiator<Den>") + [
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"import Kit\nimport Middle\n\n" + seamFixtureType(named: "VentFill", isFinalClass: true, declarations: ["@Received public let lamp: Lamp"], conformances: ", Vent, @unchecked Sendable").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Vent).self])\n"),
				"import Kit\nimport Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let lamp: Lamp", "@Instantiated public let houseBuilder: Instantiator<House>"], conformances: ", @unchecked Sendable"),
			], dependencies: ["Kit", "Middle"]),
		]

		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["VentFill.swift"]):10:5: error: `VentFill` receives `lamp: Lamp`, which `Nook` declares between where `House` instantiates `denBuilder: Instantiator<Den>` and where `HatFill` instantiates it again. Inline, the `Den` built again receives `Nook`’s `lamp`, but SafeDI can hand the builder for `Den`’s `vent: any Vent` (`vent` of `ventBuilder`) the `lamp` of an earlier level of that cycle. Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Nook.swift"]):8:5: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Room` opens a `Shelf` itself and through a `Nook` that is handed a lamp, and leads to the next `Room` through `cap` too, so its
	/// loops bind more labels than stand above the place. The way past the nook hands on no lamp of its round.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenOneWayOfSeveralLoopsIsHandedValue(reversed: Bool) async {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		let shelfBuilder = "@Instantiated let shelfBuilder: Instantiator<Shelf>"
		let modules = LibraryOwnTreeApp(
			name: "nook is handed a lamp",
			text: """
			// module: Kit package: shop
			public protocol Cap: AnyObject, Sendable {}
			public protocol Hat: AnyObject, Sendable {}
			public protocol Vent: AnyObject, Sendable {}
			\(type("Lamp", []))
			\(type("Nook", ["@Forwarded let lamp: Lamp", shelfBuilder]))
			\(type("Room", ["@Instantiated let roomShelfBuilder: Instantiator<Shelf>", "@Instantiated(fulfilledByType: \"CapFill\") let cap: ErasedInstantiator<(), any Cap>", "@Instantiated let nookBuilder: Instantiator<Nook>"], isLibraryType: true))
			\(type("Shelf", ["@Received let lamp: Lamp", "@Instantiated let hat: LazilyInstantiated<any Hat>"]))
			// module: Middle package: shop
			import Kit
			\(type("CapFill", ["@Instantiated let room: Instantiator<Room>"], fulfilling: "Cap"))
			\(type("HatFill", ["@Instantiated let den: Instantiator<Den>"], fulfilling: "Hat"))
			\(type("Den", ["@Instantiated let vent: any Vent", "@Instantiated let room: Room"]))
			\(type("House", ["@Instantiated let den: Instantiator<Den>"], isLibraryType: true))
			// module: App package: shop
			import Kit
			import Middle
			\(type("VentFill", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"], fulfilling: "Vent"))
			\(type("Root", ["@Instantiated let lamp: Lamp", "@Instantiated let house: Instantiator<House>"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `VentFill` receives `lamp: Lamp?`, which `Nook` declares between where `House` instantiates `den: Instantiator<Den>` and where `HatFill` instantiates it again. Inline, the `Den` built again receives `Nook`’s `lamp`, but SafeDI can hand the builder for `Den`’s `vent: any Vent` (`vent` of `ventBuilder`) the `lamp` of an earlier level of that cycle. Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(Self.line(of: " let lamp: ", in: "Kit", of: modules)):2: note: `Nook` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `House` opens three rooms, two of them in `@Sendable` functions, and `Study` alone makes no `lock`. A later round’s `Study` gets
	/// the level that the round before it was handed, so its lamp’s `Shade` would miss the `lock` of `Hall`, whichever room
	/// `House` declares first.
	@Test(arguments: 0..<6)
	mutating func generate_throwsDeclarationBoundOnCycleReentry_whenOnlySomeWaysThroughSecondBuilderOfPlaceMakeValue(order: Int) async {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		var rooms = [
			"@Instantiated let attic: Instantiator<Attic>",
			"@Instantiated let cellar: SendableInstantiator<Cellar>",
			"@Instantiated let study: SendableInstantiator<Study>",
		]
		let first = rooms.remove(at: order / 2)
		let orderedRooms = [first] + (order.isMultiple(of: 2) ? rooms : rooms.reversed())
		let modules = LibraryOwnTreeApp(
			name: "three rooms",
			text: """
			// module: Kit package: shop
			public protocol Light: AnyObject, Sendable {}
			\(type("Lock", []))
			\(type("Shelf", ["@Instantiated let light: any Light"]))
			\(type("Attic", ["@Instantiated let lock: Lock", "@Instantiated let shelf: Shelf"]))
			\(type("Cellar", ["@Instantiated let lock: Lock", "@Instantiated let shelf: Shelf"]))
			\(type("Study", ["@Instantiated let shelf: Shelf"]))
			\(type("House", orderedRooms, isLibraryType: true))
			// module: Feature package: shop
			import Kit
			public protocol Shading: AnyObject, Sendable {}
			\(type("Lamp", ["@Instantiated let shade: any Shading", "@Instantiated let hall: Instantiator<Hall>"], fulfilling: "Light"))
			\(type("Hall", ["@Instantiated let lock: Lock", "@Instantiated let house: House"]))
			\(type("Shop", ["@Instantiated let house: SendableInstantiator<House>"], isLibraryType: true))
			// module: App package: shop
			import Kit
			import Feature
			\(type("Shade", ["@Received(onlyIfAvailable: true) let lock: Lock?"], fulfilling: "Shading"))
			\(type("Root", ["@Instantiated let shop: Shop"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		).modules(reversed: false)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Shade` receives `lock: Lock?`, which `Hall` declares between where `Shelf` instantiates `light: any Light` and where `House` instantiates it again. Inline, the `Lamp` built again receives `Hall`’s `lock`, but SafeDI can hand the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) the `lock` of an earlier level of that cycle. Move `Shade` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Feature.swift"]):12:2: note: `Hall` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Attic` makes a `lock` and `Study` doesn’t. `Den` builds `House` in a `@Sendable` function alone, so no second builder leads to
	/// the place, and each round’s `Shade` gets the lock of the nearest attic above it, or else the root’s.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsShadeTheNearestLock_whenOnlyOneRoomBehindTheOneBuilderOfTheHouseMakesOne() async throws {
		func type(_ name: String, _ properties: [String], isLibraryType: Bool = false, isRoot: Bool = false, fulfilling place: String? = nil) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: place, fulfilling: place.map { "(any \($0))" }, properties)
		}
		try await compareWithOneModule(LibraryOwnTreeApp(
			name: "one builder of the house",
			text: """
			// module: Kit package: shop
			public protocol Light: AnyObject, Sendable {}
			\(type("Lock", []))
			\(type("Shelf", ["@Instantiated let light: any Light"]))
			\(type("Study", ["@Instantiated let shelfBuilder: Instantiator<Shelf>"]))
			\(type("Attic", ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let lock: Lock"]))
			\(type("House", ["@Instantiated let attic: LazilyInstantiated<Attic>", "@Instantiated let studyBuilder: Instantiator<Study>"], isLibraryType: true))
			// module: Dens package: shop
			import Kit
			\(type("Den", ["@Instantiated let houseBuilder: SendableInstantiator<House>"], isLibraryType: true))
			// module: Feature package: shop
			import Dens
			import Kit
			public protocol Shading: AnyObject, Sendable {}
			\(type("Lamp", ["@Instantiated let denBuilder: Instantiator<Den>", "@Instantiated let shade: any Shading"], fulfilling: "Light"))
			\(type("Shop", ["@Instantiated let denBuilder: Instantiator<Den>"], isLibraryType: true))
			// module: App package: shop
			import Dens
			import Feature
			import Kit
			\(type("Shade", ["@Received let lock: Lock"], fulfilling: "Shading"))
			\(type("Root", ["@Instantiated let shopBuilder: Instantiator<Shop>", "@Instantiated let lock: Lock"], isRoot: true))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		), reversed: false)
	}

	/// `Streets` fills the place itself, so nothing is handed up.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTheModuleOfTheLibraryTypeFulfillsIt(reversed: Bool) async throws {
		try await compareWithOneModule(Tree(name: "advised", house: Tree.westBesideEast, isPaneInStreets: true).app, reversed: reversed)
	}

	/// `Houses` knows `Room`, whose level it then hands on itself.
	@Test(arguments: Tree.takingValueInSomeOrder.filter(\.isRoomBuiltBeneathAnotherModulesType), [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTheOtherModuleImportsTheModuleOfTheTypeBuiltAgain(tree: Tree, reversed: Bool) async throws {
		var advised = tree
		advised.isRoomsImportedInHouses = true
		try await compareWithOneModule(advised.app, reversed: reversed)
	}

	/// `Office` and `Studio` open each other. `Pantry` opens an `Office` through a `Sendable` instantiator in a module that doesn’t
	/// import `Office`’s, and `Kitchen` opens one plainly.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenModuleOpensTypeOfLoopThroughSendableInstantiatorWithoutImportingIt(reversed: Bool) async {
		let modules = Self.appOfTwoDoors(isOfficeImportedInPantries: false).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(Self.line(of: "[Window.self]", in: "App", of: modules)):1: error: SafeDI cannot hand every `Office` in `House`’s dependency tree what the caller of `House` builds for `window: (any Window)?`: the tree builds `Office` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// As above, once `Pantry`’s module imports `Office`’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesPlaceNilThatNothingFills_whenModuleThatOpensTypeOfLoopImportsIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfTwoDoors(isOfficeImportedInPantries: true), reversed: reversed)
	}

	/// What starts after the property that leads to `East` in every order is no value that its member could take.
	@Test(arguments: Tree.keepingWindowInEveryOrder, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenSomeMemberLeadingToLaterRoundTakesNoValueInAnyOrder(tree: Tree, reversed: Bool) async throws {
		try await compareWithOneModule(tree.app, reversed: reversed)
	}

	/// `Passage` of `Pages` opens a `Hall` in a `@Sendable` function, and the next `Room` beneath it leads to the next `Passage`. No
	/// way leads to the level that this one opens its `Hall` with, so `Page` makes it for `Stair` and `Landing`, which `Hall` leads
	/// through before it comes to the `Room`.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenRootMakesTheLevelOfTypesBetweenTwoLibraries(lampOfPane: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfRoomBeneathStairs(lampOfPane: lampOfPane), reversed: reversed)
	}

	/// `Landing` opens the next `Landing` as well, so what the `Page` makes for one holds itself again.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenRootMakesTheLevelOfLoopBetweenTwoLibraries(lampOfPane: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfRoomBeneathStairs(lampOfPane: lampOfPane, landingOpensNext: true), reversed: reversed)
	}

	/// `Hall` opens a `Room` itself and through a `Porch`, whose builder is a `@Sendable` function. What fills the room’s shade leads
	/// through a `Nook`, which holds the app’s window, and a `Study`, which makes a lamp, to the next `Hall`. The window reads that
	/// lamp, and the library can hand the app’s builder only the lamp of an earlier round there.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueOfEarlierRound_whenAppFillsPlaceBeneathTypeThatMakesItsValueInEachRound(reversed: Bool) async {
		let modules = Self.appOfNookBeneathPorch().modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):\(Self.line(of: "let lamp: Lamp?", in: "App", of: modules)):2: error: `GlassWindow` receives `lamp: Lamp?`, which `Study` declares between where `Room` instantiates `shade: any Shade` and where `Hall` instantiates it again. Inline, the `PaperShade` built again receives `Study`’s `lamp`, but SafeDI can hand the builder for `Nook`’s `window: any Window` (`window` of `windowSendableBuilder`) the `lamp` of an earlier level of that cycle. Move `GlassWindow` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Houses"]!["Houses.swift"]):\(Self.line(of: "let lamp: Lamp", in: "Houses", of: modules)):2: note: `Study` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The error’s advice, followed: the window’s type is the library module’s own, so every round’s window has its round’s lamp.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenTypeThatReadsItIsMovedIntoLibrarysModuleAsTheErrorAdvises(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appOfNookBeneathPorch(isWindowInHouses: true), reversed: reversed)
	}

	/// The way to a later round goes out of `Arch` through its place and into `Arch` again, and `House` builds `West`, whose `den`
	/// `Streets` fills, both inside and outside a `@Sendable` function.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLibraryTypeStandsOnTheWayToTheTypeThatHoldsItAgain(reversed: Bool) async throws {
		try await compareWithOneModule(Tree.archOnBothSidesOfWest.app, reversed: reversed)
	}

	// MARK: Growth

	/// Each type of the loop has a `den` of its own, so that the loop’s length and the levels asked for grow together. What a
	/// library’s level leads to is worked out once, however many levels are asked for.
	@Test(arguments: [true, false])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_searchesOrdersInProportionToLoop_whenEachTypeOfTheLoopHasPlace(isWindowKept: Bool) async {
		var steps = [Int]()
		for lanes in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let house = isWindowKept ? Tree.readingYardOnly : Tree.westBesideEast
			let modules = Tree(name: "lanes", house: house, lanes: lanes).app.modules(reversed: false)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == (isWindowKept ? [88, 136, 232] : [82, 130, 226]))
	}

	/// Each `Post` receives the one before it and leads to `East`, so the member for each takes the values of some of the others
	/// in some order. Which property reads which is worked out once for the type.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_searchesOrdersInProportionToLabelsOfEachMember_whenEachPropertyReadsTheOneBefore() async {
		var steps = [Int]()
		for posts in [8, 16, 32, 64] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Tree(name: "posts", house: Tree.postsInRow(count: posts)).app.modules(reversed: false)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingPlacesAskedForBefore ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [94, 158, 286, 542])
	}

	/// `Room` and `Hall` are library types of two modules, and the pane that `Passage` leaves open is the app’s.
	private static func appOfRoomBeneathStairs(lampOfPane: String, landingOpensNext: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		var app = LibraryOwnTreeApp(
			name: "room-beneath-stairs",
			text: """
			// module: Rooms package: shop
			public protocol Door: Sendable {}
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Nook", ["@Instantiated let door: any Door"]))
			\(type.type("Room", isLibraryType: true, ["@Instantiated let nook: Instantiator<Nook>", "@Received let lamp: Lamp"]))
			// module: Halls package: shop
			import Rooms
			\(type.type("Landing", ["@Instantiated let room: Room"] + (landingOpensNext ? ["@Instantiated let next: Instantiator<Landing>"] : [])))
			\(type.type("Stair", ["@Instantiated let landing: Instantiator<Landing>"]))
			\(type.type("Hall", isLibraryType: true, ["@Instantiated let further: SendableInstantiator<Stair>", "@Instantiated let stair: Stair"]))
			// module: Pages package: shop
			import Halls
			import Rooms
			\(type.type("Passage", conformance: "Door", fulfilling: "Door", ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let window: any Window", "@Received let lamp: Lamp"]))
			\(type.type("Page", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]))
			// module: App package: shop
			import Halls
			import Pages
			import Rooms
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", [lampOfPane]))
			\(type.type("Root", isRoot: true, ["@Instantiated let page: Page", "@Instantiated let lamp: Lamp"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		app.dependsOnlyOnImports = true
		return app
	}

	private static func appOfNookBeneathPorch(isWindowInHouses: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let glassWindow = type.type("GlassWindow", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"])
		var app = LibraryOwnTreeApp(
			name: "nook-beneath-porch",
			text: """
			// module: Halls package: shop
			public protocol Shade: Sendable {}
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Room", ["@Instantiated let shade: any Shade"]))
			\(type.type("Porch", ["@Instantiated let room: SendableInstantiator<Room>"]))
			\(type.type("Hall", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>", "@Instantiated let porch: Instantiator<Porch>"]))
			// module: Houses package: shop
			import Halls
			\(type.type("PaperShade", conformance: "Shade", fulfilling: "Shade", ["@Instantiated let nook: Nook"]))
			\(type.type("Nook", ["@Instantiated let study: Instantiator<Study>", "@Instantiated let window: any Window"]))
			\(type.type("Study", ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let lamp: Lamp"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>"]))
			\(isWindowInHouses ? glassWindow : "")
			// module: App package: shop
			import Halls
			import Houses
			\(isWindowInHouses ? "" : glassWindow)
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		app.dependsOnlyOnImports = true
		return app
	}

	private static func appOfTwoDoors(isOfficeImportedInPantries: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(
			name: "two doors",
			text: """
			// module: Shapes package: shop
			public protocol Arch: Sendable {}
			public protocol Latch: Sendable {}
			public protocol Road: Sendable {}
			public protocol Window: Sendable {}
			// module: Offices package: shop
			import Shapes
			\(type.type("Office", isLibraryType: true, conformance: "Arch", fulfilling: "Arch", ["@Instantiated(fulfilledByType: \"Studio\") let inside: ErasedInstantiator<(), any Latch>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
			// module: Studios package: shop
			import Shapes
			\(type.type("Studio", isLibraryType: true, conformance: "Latch", fulfilling: "Latch", ["@Instantiated(fulfilledByType: \"Office\") let far: ErasedInstantiator<(), any Arch>"]))
			// module: Pantries package: shop
			import Shapes
			\(isOfficeImportedInPantries ? "import Offices" : "")
			\(type.type("Pantry", isLibraryType: true, conformance: "Road", fulfilling: "Road", ["@Instantiated(fulfilledByType: \"Office\") let far: SendableErasedInstantiator<(), any Arch>"]))
			// module: Kitchens package: shop
			import Shapes
			import Offices
			import Pantries
			\(type.type("Kitchen", isLibraryType: true, ["@Instantiated let beneath: LazilyInstantiated<any Road>", "@Instantiated(fulfilledByType: \"Office\") let far: ErasedInstantiator<(), any Arch>"]))
			// module: Joined package: shop
			import Shapes
			import Offices
			import Studios
			import Pantries
			import Kitchens
			\(type.type("House", isLibraryType: true, ["@Instantiated let kitchen: Kitchen"]))
			// module: App package: shop
			import Shapes
			import Offices
			import Studios
			import Pantries
			import Kitchens
			import Joined
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
	}

	/// Every further nook is a way to the one shelf, whose filler leads back. What each way binds is read once, and the ways are never
	/// compared with one another.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForValuesOfLaterRoundsInProportionToWays_whenRoomOpensShelfThroughManyNooks() async {
		var steps = [Int]()
		for nooks in [8, 16, 32, 64] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Self.modulesOfShelfOnTwoWays(lampMaker: .nook, isNookFirst: false, nookBuilder: "Instantiator<Nook>", denBuilder: "Instantiator<Den>", furtherNooks: nooks)
			_ = await GenerationWork.$observer.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [744, 1_048, 1_656, 2_872])
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	fileprivate static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Tree

	/// Which type of the library’s module makes the lamp that the app’s type reads.
	enum LampMaker: CaseIterable {
		case shelf
		case nook
	}

	/// `Room` opens a `Shelf` itself and through a `Nook`. What fills the shelf’s `hat` opens `Den`, which holds a `Room` again and has
	/// a `vent` that only the app fills. Each of `furtherNooks` more types is a nook too.
	private static func modulesOfShelfOnTwoWays(lampMaker: LampMaker, isNookFirst: Bool, nookBuilder: String, denBuilder: String, furtherNooks: Int = 0) -> [ModuleFixture] {
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let rooms = ["@Instantiated public let nookBuilder: \(nookBuilder)", "@Instantiated public let shelfBuilder: Instantiator<Shelf>"]
		let hat = "@Instantiated public let hat: any Hat"
		let shelfBuilder = "@Instantiated public let shelfBuilder: Instantiator<Shelf>"
		let (nook, shelf) = switch lampMaker {
		case .shelf: ([shelfBuilder], ["@Instantiated public let lamp: Lamp", hat])
		case .nook: (["@Instantiated public let lamp: Lamp", shelfBuilder], ["@Received public let lamp: Lamp", hat])
		}
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Hat: AnyObject, Sendable {}\npublic protocol Vent: AnyObject, Sendable {}",
				type("Lamp", []),
				type("Room", (isNookFirst ? rooms : rooms.reversed()) + (0..<furtherNooks).map { "@Instantiated public let nook\($0)Builder: Instantiator<Nook\($0)>" }, isSeam: true),
				type("Nook", nook),
				type("Shelf", shelf),
			] + (0..<furtherNooks).map { type("Nook\($0)", nook) }),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
				type("House", ["@Instantiated public let denBuilder: \(denBuilder)"], isSeam: true),
				type("Den", ["@Instantiated public let vent: any Vent", "@Instantiated public let room: Room"]),
				type("HatFill", ["@Instantiated public let denBuilder: Instantiator<Den>"], conformances: ", Hat").replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Hat).self])\n"),
			].map { "import Kit\n\n" + $0 }, dependencies: ["Kit"]),
		]
	}

	/// The app, by what `House` and the types only it builds declare.
	struct Tree: CustomTestStringConvertible {
		let name: String
		/// The types of `House`’s module but `East` and `West`, each with its properties, `House` first.
		let house: [(type: String, properties: [String])]
		var isWindowRequired = false
		var isPaneInStreets = false
		var isRoomsImportedInHouses = false
		/// What `West` declares beside its `den` and the builder of `East`.
		var westBesideDen = [String]()
		/// Why the later `Room` can’t read its window, as the error says it.
		var whereRoomIsBuiltAgain = "inside a `@Sendable` function, which cannot read it"
		/// The protocol of another module that a type fulfills. A `Garden` fills the place of `Arch`, a library type of `Shapes`, so
		/// that a way to `East` leads through a library that `Houses` calls.
		static let protocols = ["House": "Home", "Garden": "Beyond"]
		/// How many types stand between `East` and `West`, each with a `den` of its own.
		var lanes = 0

		var testDescription: String {
			name
		}

		var window: String {
			isWindowRequired ? "any Window" : "(any Window)?"
		}

		var isRoomBuiltBeneathAnotherModulesType: Bool {
			whereRoomIsBuiltAgain == Self.beneathAnotherModulesType
		}

		/// The module that fills the window, or the one that calls `Room` where every app has to fill it.
		var moduleOfError: String {
			isWindowRequired ? "Streets" : "App"
		}

		func error(in fixtures: [String: FixturePaths], of modules: [ModuleFixture]) -> String {
			if isWindowRequired {
				"""
				\(fixtures["Streets"]!["Streets.swift"]):7:2: error: SafeDI cannot hand every `Room` in `Room`’s dependency tree what the caller of `Room` builds for `window: \(window)`: the tree builds `Room` again \(whereRoomIsBuiltAgain). To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Room`’s tree builds it.
				"""
			} else {
				"""
				\(fixtures["App"]!["App.swift"]):\(SafeDIToolLibraryLevelLostInSomeOrderTests.line(of: "[Window.self]", in: "App", of: modules)):1: error: SafeDI cannot hand every `Room` in `Street`’s dependency tree what the caller of `Street` builds for `window: \(window)`: the tree builds `Room` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Street`’s tree builds it.
				"""
			}
		}

		static let takingValueInSomeOrder = [
			Tree(name: "west beside east", house: westBesideEast),
			Tree(name: "west beside east, window required", house: westBesideEast, isWindowRequired: true),
			Tree(name: "east under two labels", house: [("House", [west, east, "@Instantiated let eastToo: Instantiator<East>"])]),
			Tree(name: "porch reads nothing", house: [("House", [yard, porch]), ("Yard", [east]), ("Porch", [west])]),
			Tree(name: "porch reads yard of its own", house: [("House", [yard, porch]), ("Yard", [east]), ("Porch", [west, yard, step]), ("Step", [receivedYard])]),
			Tree(name: "gate reads nothing", house: [("House", [yard, porch, "@Instantiated let gate: Instantiator<Gate>"]), ("Yard", [east]), ("Porch", [west, receivedYard]), ("Gate", ["@Forwarded let key: Int"])]),
			Tree(name: "east by either kind of builder", house: [("House", [west, east, "@Instantiated let eastToo: SendableInstantiator<East>"])]),
			Tree(name: "garden behind arch opens east", house: [("House", [west, "@Instantiated let arch: Arch"]), ("Garden", [east])], whereRoomIsBuiltAgain: beneathAnotherModulesType),
			Tree(name: "arch by either kind of builder", house: [("House", [west, "@Instantiated let arch: Instantiator<Arch>", "@Instantiated let archToo: SendableInstantiator<Arch>"]), ("Garden", [east])], whereRoomIsBuiltAgain: beneathAnotherModulesType),
		]

		static let keepingWindowInEveryOrder = [
			Tree(name: "porch reads yard", house: readingYardOnly),
			Tree(name: "step beneath porch reads yard", house: [("House", [yard, porch]), ("Yard", [east]), ("Porch", [west, step]), ("Step", [receivedYard])]),
			Tree(name: "porch reads yard under another label", house: [("House", [yard, porch]), ("Yard", [east]), ("Porch", [west, "@Received(fulfilledByDependencyNamed: \"yard\", ofType: Yard.self) let garden: Yard"])]),
			Tree(name: "porch reads post, which reads yard", house: [("House", [yard, "@Instantiated let post: Post", porch]), ("Yard", [east]), ("Post", [receivedYard]), ("Porch", [west, "@Received let post: Post"])]),
			Tree(name: "either of two yards starts first", house: [("House", [yard, "@Instantiated let yardToo: Yard", porch]), ("Yard", [east]), ("Porch", [west, receivedYard, "@Received let yardToo: Yard"])]),
		]

		/// `Arch` stands both on the way to `West` and in it.
		static let archOnBothSidesOfWest = Tree(
			name: "arch on both sides of west",
			house: [
				("House", [yard, "@Instantiated let yardToo: Yard"]),
				("Garden", [east]),
				("Yard", ["@Instantiated let archToo: SendableInstantiator<Arch>", "@Instantiated let west: Instantiator<West>"]),
			],
			westBesideDen: ["@Instantiated let arch: Arch"],
		)

		static let westBesideEast = [("House", [west, east])]
		/// `House` with its three properties in one of their six orders.
		static func gateReadingYard(order: Int) -> [(type: String, properties: [String])] {
			var left = [yard, porch, "@Instantiated let gate: Gate"]
			let first = left.remove(at: order / 2)
			let second = left.remove(at: order % 2)
			return [("House", [first, second] + left), ("Yard", [east]), ("Porch", [west]), ("Gate", [receivedYard, east])]
		}

		static func postsInRow(count: Int) -> [(type: String, properties: [String])] {
			[("House", [west] + (0..<count).map { "@Instantiated let post\($0): Post\($0)" })]
				+ (0..<count).map { ("Post\($0)", ($0 == 0 ? [] : ["@Received let post\($0 - 1): Post\($0 - 1)"]) + [east]) }
		}

		static let readingYardOnly = [("House", [yard, porch]), ("Yard", [east]), ("Porch", [west, receivedYard])]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let pane = type.type("Pane", conformance: "Window", fulfilling: "Window", [])
			let arch = type.type("Arch", isLibraryType: true, ["@Instantiated let beyond: any Beyond"])
			let typesOfLoop = (0..<lanes).map { "Lane\($0)" } + ["West"]
			// Each module sees every one before it.
			let rooms = """
			// module: Rooms package: shop
			import Shapes
			\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated\(isWindowRequired ? "" : "(onlyIfAvailable: true)") let window: \(window)"]))
			"""
			let houses = """
			// module: Houses package: shop
			import Shapes
			\(house.map { type.type($0.type, isLibraryType: $0.type == "House", conformance: Self.protocols[$0.type], fulfilling: Self.protocols[$0.type], $0.properties) }.joined(separator: "\n"))
			\(type.type("East", ["@Instantiated let other: Instantiator<\(typesOfLoop[0])>"]))
			\((0..<lanes).map { type.type("Lane\($0)", ["@Instantiated let den: any Den", "@Instantiated let next: Instantiator<\(typesOfLoop[$0 + 1])>"]) }.joined(separator: "\n"))
			\(type.type("West", ["@Instantiated let den: any Den", "@Instantiated let other: SendableInstantiator<East>"] + westBesideDen))
			"""
			return LibraryOwnTreeApp(
				name: name,
				text: """
				// module: Shapes package: shop
				public protocol Home: Sendable {}
				public protocol Den: Sendable {}
				public protocol Window: Sendable {}
				public protocol Beyond: Sendable {}
				\(house.contains { $0.type == "Garden" } ? arch : "")
				\(isRoomsImportedInHouses ? rooms + "\n" + houses.replacingOccurrences(of: "import Shapes", with: "import Shapes\nimport Rooms") : houses + "\n" + rooms)
				// module: Streets package: shop
				import Shapes
				import Houses
				import Rooms
				\(type.type("Street", isLibraryType: true, ["@Instantiated let home: any Home"]))
				\(isPaneInStreets ? pane : "")
				// module: App package: shop
				import Shapes
				import Houses
				import Rooms
				import Streets
				\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
				\(isPaneInStreets ? "" : pane)
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}

		private static let beneathAnotherModulesType = "beneath a type of another module, and only that module’s code can read it there"
		private static let west = "@Instantiated let west: SendableInstantiator<West>"
		private static let east = "@Instantiated let east: Instantiator<East>"
		private static let yard = "@Instantiated let yard: Yard"
		private static let porch = "@Instantiated let porch: Porch"
		private static let step = "@Instantiated let step: Step"
		private static let receivedYard = "@Received let yard: Yard"
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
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
