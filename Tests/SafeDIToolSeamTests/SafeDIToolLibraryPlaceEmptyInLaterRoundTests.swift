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
@testable import SafeDIToolTestSupport

/// `Day` and `Event`, screens of two modules, open each other, and `Day` opens `Event` with a `Sendable` instantiator. `Frame`, a
/// library type beneath both, opens the first `Day`, and `Planner` holds a `Frame`. `Day` has a place for a `Skin`, built only if
/// available, which nothing on the way round the loop hands on.
struct SafeDIToolLibraryPlaceEmptyInLaterRoundTests: ~Copyable {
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

	/// Every later `Day` would get `nil` without a word, as it does with SafeDI 2.4.6.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenAppFillsPlaceThatLaterRoundFindsEmpty(integration: MultiModuleIntegration, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.appPath(in: fixtures, integration: integration)):6:1: error: SafeDI cannot hand every `Day` in `Planner`’s dependency tree what the caller of `Planner` builds for `skin: (any Skin)?`: the tree builds `Day` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Skin` in module `Joined` or a module it lists among its SafeDI dependencies, so `Planner`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingSkinIn: .app).modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app calls a library type of a fourth module, which passes the place up from the one that holds the loop.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenAnotherLibraryPassesTheEmptyPlaceUp(integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.appPath(in: fixtures, integration: integration)):7:1: error: SafeDI cannot hand every `Day` in `Planner`’s dependency tree what the caller of `Planner` builds for `skin: (any Skin)?`: the tree builds `Day` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Skin` in module `Joined` or a module it lists among its SafeDI dependencies, so `Planner`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingSkinIn: .app, throughHome: true).modules(reversed: false), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRound_whenNothingFillsThePlace(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(fillingSkinIn: nil), reversed: reversed)
	}

	/// What the error advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTheLibrarysModuleDeclaresItsType(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(fillingSkinIn: .joined), reversed: reversed)
	}

	/// `Lofts` isn’t told of `Salons`, whose screen closes the loop, so its run writes the later rounds without the window.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnreachableOpenPlace_whenLibrarysModuleIsNotToldOfModuleThatClosesTheLoop(reversed: Bool) async {
		await withKnownIssue("`Lofts` settles `Loft`’s signature after one pass, though `Loft` fills `Office`’s place with itself") {
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(fixtures["App"]!["App.swift"]):6:1: error: SafeDI cannot hand every `Loft` in `Loft`’s dependency tree what the caller of `Loft` builds for `window: (any Window)?`: the tree builds `Loft` again in a dependency loop through `Salon`, of a module that isn’t among the SafeDI dependencies of `Loft`’s module, where nothing on the way round hands it on. To fix this, use no `Sendable` instantiator in the loop, or list every module beneath `Loft`’s module among its SafeDI dependencies, so that `Loft` also builds what those modules declare for its places.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.threeScreensInALoop.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
		} matching: { issue in
			issue.comments.contains { $0.rawValue.hasPrefix("The confirming signature pass the tool skipped for Loft found another signature") }
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenLibrarysModuleIsToldOfEveryModuleBeneath(reversed: Bool) async throws {
		try await compareWithOneModule(Self.threeScreensInALoop, reversed: reversed)
	}

	/// The library’s module is asked once, however many of its places the app fills.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksLibrarysModuleOnce_whenAppFillsManyPlaces() async throws {
		var steps = [Int]()
		for placeCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observerOfAskedModules.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.appFillingPlacesOutsideLoop(count: placeCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .listingTypesBeneathLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [26, 42, 74])
	}

	// MARK: Apps

	private enum ModuleOfSkin {
		case joined
		case app
	}

	private static func app(fillingSkinIn skin: ModuleOfSkin?, throughHome: Bool = false) -> LibraryOwnTreeApp {
		let skinDeclaration = """
		@Instantiable(fulfillingAdditionalTypes: [(any Skin).self])
		public final class DarkSkin: Instantiable, Skin, @unchecked Sendable {
		    public init() {}
		}
		"""
		let library = throughHome ? "Home" : "Planner"
		let home = """
		// module: Homes package: shop
		import Base
		import Days
		import Events
		import Joined
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable, @unchecked Sendable {
		    public init(planner: Planner) { self.planner = planner }
		    @Instantiated public let planner: Planner
		}

		"""
		var app = LibraryOwnTreeApp(name: "place-empty-in-later-round", text: """
		// module: Base package: shop
		import SafeDI
		public protocol DayScreen: AnyObject, Sendable {}
		public protocol EventScreen: AnyObject, Sendable {}
		public protocol Skin: AnyObject, Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Frame: Instantiable, @unchecked Sendable {
		    public init(day: ErasedInstantiator<(), any DayScreen>) { self.day = day }
		    @Instantiated(fulfilledByType: "Day") public let day: ErasedInstantiator<(), any DayScreen>
		}
		// module: Days package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any DayScreen).self])
		public final class Day: Instantiable, DayScreen, @unchecked Sendable {
		    public init(skin: (any Skin)?, event: SendableErasedInstantiator<(), any EventScreen>) { self.skin = skin; self.event = event }
		    @Instantiated(onlyIfAvailable: true) public let skin: (any Skin)?
		    @Instantiated(fulfilledByType: "Event") public let event: SendableErasedInstantiator<(), any EventScreen>
		}
		// module: Events package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any EventScreen).self])
		public final class Event: Instantiable, EventScreen, @unchecked Sendable {
		    public init(day: ErasedInstantiator<(), any DayScreen>) { self.day = day }
		    @Instantiated(fulfilledByType: "Day") public let day: ErasedInstantiator<(), any DayScreen>
		}
		// module: Joined package: shop
		import Base
		import Days
		import Events
		import SafeDI
		\(skin == .joined ? skinDeclaration : "")
		@Instantiable(generateDependencyTree: true)
		public final class Planner: Instantiable, @unchecked Sendable {
		    public init(frame: Frame) { self.frame = frame }
		    @Instantiated public let frame: Frame
		}
		\(throughHome ? home : "")// module: App package: shop
		import Base
		import Days
		import Events
		\(throughHome ? "import Homes\n" : "")import Joined
		import SafeDI
		\(skin == .app ? skinDeclaration : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(library: \(library)) { self.library = library }
		    @Instantiated public let library: \(library)
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `Loft` opens `Office`, which opens `Salon`, which opens `Loft`, and each module imports only the one of the screen it opens.
	private static var threeScreensInALoop: LibraryOwnTreeApp {
		func builder(_ screen: String) -> String {
			"SendableErasedInstantiator<(), any \(screen)Screen>"
		}
		var app = LibraryOwnTreeApp(name: "three-screens-in-a-loop", text: """
		// module: Base package: shop
		import SafeDI
		public protocol LoftScreen: AnyObject, Sendable {}
		public protocol OfficeScreen: AnyObject, Sendable {}
		public protocol SalonScreen: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		// module: Salons package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any SalonScreen).self])
		public final class Salon: Instantiable, SalonScreen, @unchecked Sendable {
		    public init(loft: \(builder("Loft"))) { self.loft = loft }
		    @Instantiated(fulfilledByType: "Loft") public let loft: \(builder("Loft"))
		}
		// module: Offices package: shop
		import Base
		import SafeDI
		import Salons
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any OfficeScreen).self])
		public final class Office: Instantiable, OfficeScreen, @unchecked Sendable {
		    public init(salon: \(builder("Salon"))) { self.salon = salon }
		    @Instantiated(fulfilledByType: "Salon") public let salon: \(builder("Salon"))
		}
		// module: Lofts package: shop
		import Base
		import Offices
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any LoftScreen).self])
		public final class Loft: Instantiable, LoftScreen, @unchecked Sendable {
		    public init(office: ErasedInstantiator<(), any OfficeScreen>, window: (any Window)?) { self.office = office; self.window = window }
		    @Instantiated(fulfilledByType: "Office") public let office: ErasedInstantiator<(), any OfficeScreen>
		    @Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}
		// module: App package: shop
		import Base
		import Lofts
		import Offices
		import SafeDI
		import Salons
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
		    public init() {}
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(loft: ErasedInstantiator<(), any LoftScreen>) { self.loft = loft }
		    @Instantiated(fulfilledByType: "Loft") public let loft: ErasedInstantiator<(), any LoftScreen>
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `Room` builds itself again and has no place in the loop. `House` has `count` places beside it, all of which the app fills.
	private static func appFillingPlacesOutsideLoop(count: Int) -> [ModuleFixture] {
		let places = 0..<count
		let library = ModuleFixture(name: "Houses", packageName: "shop", swiftFileContentByFilePath: ["Houses.swift": """
		import SafeDI
		\(places.map { "public protocol Window\($0): AnyObject {}" }.joined(separator: "\n"))
		@Instantiable
		public final class Room: Instantiable {
		    public init(room: Instantiator<Room>) { self.room = room }
		    @Instantiated public let room: Instantiator<Room>
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable {
		    public init(room: Room, \(places.map { "window\($0): (any Window\($0))?" }.joined(separator: ", "))) {
		        self.room = room
		        \(places.map { "self.window\($0) = window\($0)" }.joined(separator: "\n        "))
		    }
		    @Instantiated public let room: Room
		    \(places.map { "@Instantiated(onlyIfAvailable: true) public let window\($0): (any Window\($0))?" }.joined(separator: "\n    "))
		}
		"""])
		return [library, ModuleFixture(name: "App", packageName: "shop", swiftFileContentByFilePath: ["App.swift": """
		import Houses
		import SafeDI
		\(places.map { "@Instantiable(fulfillingAdditionalTypes: [(any Window\($0)).self])\npublic final class Pane\($0): Instantiable, Window\($0) {\n    public init() {}\n}" }.joined(separator: "\n"))
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(house: House) { self.house = house }
		    @Instantiated public let house: House
		}
		"""], dependencies: ["Houses"])]
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The path at which `integration` names the app’s file in a diagnostic.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func appPath(in fixtures: [String: FixturePaths], integration: MultiModuleIntegration) -> String {
		switch integration {
		case .moduleInfo:
			fixtures["App"]!["App.swift"]
		case .swiftPackagePlugin:
			NormalizedFilePath(fixtures["App"]!.compilerPath(of: "App.swift")).path
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, modulesBeneath: { $0 }, filesToDelete: &files)
	}
}
