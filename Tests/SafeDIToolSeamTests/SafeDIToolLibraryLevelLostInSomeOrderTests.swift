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
/// `@Sendable` function, which can’t capture the plain level that the later rounds’ `Room`s read. The function makes that level
/// from its own, through the member for the property of `House` that leads to `East`. The member takes what `House` builds
/// before that property, and the function has nothing to give it.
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

	/// In one order the member takes a value, and an optional window would be `nil` without a word in every `West` that the
	/// `@Sendable` function builds. In the other it takes none, but whether an app builds doesn’t depend on the order.
	@Test(arguments: Tree.losingWindowInSomeOrder, [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenMemberLeadingToLaterRoundTakesValueInSomeOrder(tree: Tree, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "Streets", diagnostics: { fixtures in
			"\(fixtures["Streets"]!["Streets.swift"]):7:2: error: SafeDI cannot hand every `Room` in `Room`’s dependency tree what the caller of `Room` builds for `window: \(tree.window)`: the tree builds `Room` again \(tree.whereRoomIsBuiltAgain). To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Room`’s tree builds it."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: tree.app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Gate` reads the yard and `Porch` doesn’t, so the member for the yard takes the porch only where `House` declares that first.
	@Test(arguments: 0..<6)
	mutating func generate_throwsUnreachableOpenPlace_inEachOrderOfThreeProperties(order: Int) async {
		let tree = Tree(name: "three properties", house: Tree.gateReadingYard(order: order))
		await assertThrowsMultiModuleError(inModule: "Streets", diagnostics: { fixtures in
			"\(fixtures["Streets"]!["Streets.swift"]):7:2: error: SafeDI cannot hand every `Room` in `Room`’s dependency tree what the caller of `Room` builds for `window: \(tree.window)`: the tree builds `Room` again \(tree.whereRoomIsBuiltAgain). To fix this, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, so `Room`’s tree builds it."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: tree.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Room` opens a `Shelf` itself and through a `Nook` that a `@Sendable` function builds, and what fills the shelf’s `hat` opens
	/// `Den`, which holds a `Room` again. The function reads no level that a round makes. SafeDI once made one there where the nook’s
	/// builder stands first, and what the shelf or the nook makes was left out of it: the filler of `Den`’s `vent` read the app’s
	/// first lamp in every later round. Where neither makes a value the error still says the same in both orders.
	@Test(arguments: LampMaker.allCases, [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenLoopLeadsThroughSendableFunctionToPlaceThatIsAlsoOpenedOutside(lampMaker: LampMaker, isNookFirst: Bool) async {
		let modules = Self.modulesOfShelfOnTwoWays(lampMaker: lampMaker, isNookFirst: isNookFirst, nookBuilder: "SendableInstantiator<Nook>", denBuilder: "SendableInstantiator<Den>")

		await assertThrowsMultiModuleError(inModule: "Middle", diagnostics: { fixtures in
			"\(fixtures["Middle"]!["Den.swift"]):10:5: error: SafeDI cannot hand every `Den` in `House`’s dependency tree what the caller of `House` builds for `vent: any Vent`: the tree builds `Den` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Vent` in module `Middle` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it."
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What the error above advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTheModuleOfTheLibraryTypeFulfillsIt(reversed: Bool) async throws {
		try await compareWithOneModule(Tree(name: "advised", house: Tree.westBesideEast, isPaneInStreets: true).app, reversed: reversed)
	}

	/// What starts after the property that leads to `East` in every order is no value that its member could take.
	@Test(arguments: Tree.keepingWindowInEveryOrder, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenSomeMemberLeadingToLaterRoundTakesNoValueInAnyOrder(tree: Tree, reversed: Bool) async throws {
		try await compareWithOneModule(tree.app, reversed: reversed)
	}

	/// The way to a later round goes out of `Arch` through its place and into `Arch` again. The error for two builders of `West`
	/// already covers the window, so no second one asks about the order.
	@Test(arguments: [false, true])
	mutating func generate_throwsOnlyValuesOfTwoBuilds_whenLibraryTypeStandsOnTheWayToTheTypeThatHoldsItAgain(reversed: Bool) async {
		let modules = Tree.archOnBothSidesOfWest.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Streets", diagnostics: { fixtures in
			"""
			\(fixtures["Rooms"]!.compilerPath(of: "Rooms.swift")):\(Self.line(of: " let window: ", in: "Rooms", of: modules)):2: error: SafeDI fills every place of the builders for `West`’s `den: any Den` (`den` of `denBuilder`) and `West`’s `den: any Den` (`den` of `denSendableBuilder`) with one function, whose tree builds `Room`’s `window: (any Window)?`, which no type that module `Streets` can see fulfills. `House` builds `West` both inside and outside a `@Sendable` function, so that function would be handed the values of either build, and can be handed only one. To fill it, declare an @Instantiable type that fulfills `Window` in module `Streets` or a module it lists among its SafeDI dependencies, or declare an @Instantiable type that fulfills `Den` in module `Houses` or a module it lists among its SafeDI dependencies.
			\(fixtures["Houses"]!.compilerPath(of: "Houses.swift")):\(Self.line(of: " let den: ", in: "Houses", of: modules)):2: note: `West` instantiates `den: any Den` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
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
		#expect(steps == (isWindowKept ? [127, 191, 319] : [705, 1_137, 2_001]))
	}

	/// Each `Post` receives the one before it and leads to `East`, so the member for each takes the values of some of the others
	/// in some order. Which property reads which is worked out once for the type, and what grows with the square is the labels that
	/// the members list.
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
		#expect(steps == [1_344, 3_804, 12_756, 46_788])
	}

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	// MARK: Tree

	/// Which type of the library’s module makes the lamp that the app’s type reads.
	enum LampMaker: CaseIterable {
		case shelf
		case nook
		case nothing
	}

	/// `Room` opens a `Shelf` itself and through a `Nook`. What fills the shelf’s `hat` opens `Den`, which holds a `Room` again and has
	/// a `vent` that only the app fills.
	private static func modulesOfShelfOnTwoWays(lampMaker: LampMaker, isNookFirst: Bool, nookBuilder: String, denBuilder: String) -> [ModuleFixture] {
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let rooms = ["@Instantiated public let nookBuilder: \(nookBuilder)", "@Instantiated public let shelfBuilder: Instantiator<Shelf>"]
		let hat = "@Instantiated public let hat: any Hat"
		let shelfBuilder = "@Instantiated public let shelfBuilder: Instantiator<Shelf>"
		let (nook, shelf) = switch lampMaker {
		case .shelf: ([shelfBuilder], ["@Instantiated public let lamp: Lamp", hat])
		case .nook: (["@Instantiated public let lamp: Lamp", shelfBuilder], ["@Received public let lamp: Lamp", hat])
		case .nothing: ([shelfBuilder], [hat])
		}
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Hat: AnyObject, Sendable {}\npublic protocol Vent: AnyObject, Sendable {}",
				type("Lamp", []),
				type("Room", isNookFirst ? rooms : rooms.reversed(), isSeam: true),
				type("Nook", nook),
				type("Shelf", shelf),
			]),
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

		static let losingWindowInSomeOrder = [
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
			return LibraryOwnTreeApp(
				name: name,
				text: """
				// module: Shapes package: shop
				public protocol Home: Sendable {}
				public protocol Den: Sendable {}
				public protocol Window: Sendable {}
				public protocol Beyond: Sendable {}
				\(house.contains { $0.type == "Garden" } ? arch : "")
				// module: Houses package: shop
				import Shapes
				\(house.map { type.type($0.type, isLibraryType: $0.type == "House", conformance: Self.protocols[$0.type], fulfilling: Self.protocols[$0.type], $0.properties) }.joined(separator: "\n"))
				\(type.type("East", ["@Instantiated let other: Instantiator<\(typesOfLoop[0])>"]))
				\((0..<lanes).map { type.type("Lane\($0)", ["@Instantiated let den: any Den", "@Instantiated let next: Instantiator<\(typesOfLoop[$0 + 1])>"]) }.joined(separator: "\n"))
				\(type.type("West", ["@Instantiated let den: any Den", "@Instantiated let other: SendableInstantiator<East>"] + westBesideDen))
				// module: Rooms package: shop
				import Shapes
				\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated\(isWindowRequired ? "" : "(onlyIfAvailable: true)") let window: \(window)"]))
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
