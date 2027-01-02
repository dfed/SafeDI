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

/// `Library`, `Attic`, `Parlor` and `Terrace` are screens of four modules. `Library` opens `Attic`, which holds a `Parlor`, and that
/// opens `Terrace`, which opens `Library` again. `Entry` opens the first `Library`. Both `Entry` and `Terrace` see the modules of
/// `Library` and `Attic` and leave `Library`’s place for a `Ramp` to their callers. `Attic` has a place for a `Window`, built only if
/// available, which nothing on the way round the loop hands on. SafeDI 2.4.6 refused the module that joins them for the lamp that
/// `Parlor` receives.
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

	/// Every later `Attic` would get `nil` without a word.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenAppFillsPlaceThatLaterRoundFindsEmpty(integration: MultiModuleIntegration, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.appPath(in: fixtures, integration: integration)):9:1: error: SafeDI cannot hand every `Attic` in `House`’s dependency tree what the caller of `House` builds for `window: (any Window)?`: the tree builds `Attic` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingWindowIn: .app).modules(reversed: reversed), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The library’s module holds a `Shed` as well, whose `Barn` lies in a module that the app doesn’t list, as nothing in the app
	/// leads there: the app’s module works out what `Barn` takes only to ask the library’s module.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenLibrarysModuleCallsLibraryTypeThatAppNeverReaches(reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.appPath(in: fixtures, integration: .moduleInfo)):9:1: error: SafeDI cannot hand every `Attic` in `House`’s dependency tree what the caller of `House` builds for `window: (any Window)?`: the tree builds `Attic` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingWindowIn: .app, holdsShed: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The app calls a library type of a further module, which passes the place up from the one that holds the loop.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsUnreachableOpenPlace_whenAnotherLibraryPassesTheEmptyPlaceUp(integration: MultiModuleIntegration) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(Self.appPath(in: fixtures, integration: integration)):10:1: error: SafeDI cannot hand every `Attic` in `House`’s dependency tree what the caller of `House` builds for `window: (any Window)?`: the tree builds `Attic` again in a dependency loop, where nothing on the way round hands it on. To fix this, declare an @Instantiable type that fulfills `Window` in module `Joined` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingWindowIn: .app, throughStreet: true).modules(reversed: false), integration: integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// SafeDI 2.4.6 built this app, and left the place `nil` in later rounds.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_fillsPlaceInEveryRound_whenEarlierVersionLeftItNilInLaterRounds(reversed: Bool) async throws {
		try await compareWithOneModule(Self.appBuiltBefore(), reversed: reversed)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsEveryRound_whenNothingFillsThePlace(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(fillingWindowIn: nil), reversed: reversed)
	}

	/// What the error advises.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenTheLibrarysModuleDeclaresItsType(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(fillingWindowIn: .joined), reversed: reversed)
	}

	/// Where the app reads the library’s sources, it works the library’s module out once, however many of its places it fills. A run
	/// that reads the library’s file does so only once it has an error, which it reports after reading all anew. Either stops before the
	/// app’s own tree is worked out, so only the library’s types count.
	@Test(arguments: [(MultiModuleIntegration.swiftPackagePlugin, [26, 30, 38]), (.moduleInfo, [52, 60, 76])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksLibrarysModuleOnceAtMost_whenAppFillsManyPlaces(integration: MultiModuleIntegration, expectedSteps: [Int]) async {
		var steps = [Int]()
		for doorCount in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = await GenerationWork.$observerOfAskedModules.withValue(work.observer) {
				try? await executeSafeDIToolMultiModuleTest(modules: Self.app(fillingWindowIn: nil, doorCount: doorCount).modules(reversed: false), integration: integration, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .listingTypesBeneathLibraryTypes ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == expectedSteps)
	}

	/// The app fills a place that each of many modules passes up. SafeDI 2.4.6 built it, so none of those modules is asked what its
	/// types lead to: what filling the place adds grows with the modules.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_asksNoLibrarysModule_whenEarlierVersionBuiltAppThatFillsPlaceOfManyModules() async throws {
		var steps = [Int]()
		for streetCount in [4, 8, 16] {
			var stepsByFilling = [Int]()
			for fillsPlace in [false, true] {
				let work = GenerationWorkTotals()
				var files = [URL]()
				defer { filesToDelete += files }
				_ = try await GenerationWork.$observer.withValue(work.observer) {
					try await executeSafeDIToolMultiModuleTest(modules: Self.appBuiltBefore(fillsPlace: fillsPlace, streetCount: streetCount).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
				}
				stepsByFilling.append(work.recorded.reduce(0) { $1.step == .listingTypesBeneathLibraryTypes ? $0 + $1.elementCount : $0 })
			}
			steps.append(stepsByFilling[1] - stepsByFilling[0])
		}
		#expect(steps == [10, 14, 22])
	}

	// MARK: Apps

	private enum ModuleOfWindow {
		case joined
		case app
	}

	/// - Parameters:
	///   - holdsShed: Whether the module of `House` declares a `Shed` that holds a `Barn` of a further module.
	///   - doorCount: How many more places `Attic` has, all of which the app fills.
	private static func app(fillingWindowIn window: ModuleOfWindow?, throughStreet: Bool = false, holdsShed: Bool = false, doorCount: Int = 0) -> LibraryOwnTreeApp {
		let pane = """
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
		    public init() {}
		}
		"""
		let library = throughStreet ? "Street" : "House"
		let street = """
		// module: Streets package: shop
		import Base
		import Attics
		import Libraries
		import Parlors
		import Terraces
		import Entries
		import Joined
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
		    public init(house: House) { self.house = house }
		    @Instantiated public let house: House
		}

		"""
		let barns = """
		// module: Barns package: shop
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Barn: Instantiable, @unchecked Sendable {
		    public init() {}
		}

		"""
		let shed = """
		@Instantiable(generateDependencyTree: true)
		public final class Shed: Instantiable, @unchecked Sendable {
		    public init(barn: Barn) { self.barn = barn }
		    @Instantiated public let barn: Barn
		}
		"""
		let doors = 0..<doorCount
		var app = LibraryOwnTreeApp(name: "place-empty-in-later-round", text: """
		// module: Base package: shop
		import SafeDI
		public protocol Lane: AnyObject, Sendable {}
		public protocol Bridge: AnyObject, Sendable {}
		public protocol Ramp: AnyObject, Sendable {}
		public protocol Step: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(doors.map { "public protocol Door\($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
		@Instantiable
		public final class Lamp: Instantiable, @unchecked Sendable {
		    public init() {}
		}
		// module: Attics package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Lane).self])
		public final class Attic: Instantiable, Lane, @unchecked Sendable {
		    public init(\((["ramp: any Ramp", "window: (any Window)?"] + doors.map { "door\($0): (any Door\($0))?" }).joined(separator: ", "))) {
		        self.ramp = ramp
		        self.window = window
		        \(doors.map { "self.door\($0) = door\($0)" }.joined(separator: "\n        "))
		    }
		    @Instantiated public let ramp: any Ramp
		    @Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		    \(doors.map { "@Instantiated(onlyIfAvailable: true) public let door\($0): (any Door\($0))?" }.joined(separator: "\n    "))
		}
		// module: Libraries package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Bridge).self])
		public final class Library: Instantiable, Bridge, @unchecked Sendable {
		    public init(up: ErasedInstantiator<(), any Lane>, beneath: ErasedInstantiator<(), any Ramp>) { self.up = up; self.beneath = beneath }
		    @Instantiated(fulfilledByType: "Attic") public let up: ErasedInstantiator<(), any Lane>
		    @Instantiated(fulfilledByType: "Parlor") public let beneath: ErasedInstantiator<(), any Ramp>
		}
		// module: Parlors package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Ramp).self])
		public final class Parlor: Instantiable, Ramp, @unchecked Sendable {
		    public init(lamp: Lamp, down: ErasedInstantiator<(), any Step>) { self.lamp = lamp; self.down = down }
		    @Received public let lamp: Lamp
		    @Instantiated(fulfilledByType: "Terrace") public let down: ErasedInstantiator<(), any Step>
		}
		// module: Terraces package: shop
		import Base
		import Attics
		import Libraries
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Step).self])
		public final class Terrace: Instantiable, Step, @unchecked Sendable {
		    public init(across: ErasedInstantiator<(), any Bridge>) { self.across = across }
		    @Instantiated(fulfilledByType: "Library") public let across: ErasedInstantiator<(), any Bridge>
		}
		// module: Entries package: shop
		import Base
		import Attics
		import Libraries
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Entry: Instantiable, @unchecked Sendable {
		    public init(outside: ErasedInstantiator<(), any Bridge>) { self.outside = outside }
		    @Instantiated(fulfilledByType: "Library") public let outside: ErasedInstantiator<(), any Bridge>
		}
		\(holdsShed ? barns : "")// module: Joined package: shop
		\(holdsShed ? "import Barns\n" : "")import Base
		import Attics
		import Libraries
		import Parlors
		import Terraces
		import Entries
		import SafeDI
		\(holdsShed ? shed : "")
		\(window == .joined ? pane : "")
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(entry: Entry) { self.entry = entry }
		    @Instantiated public let entry: Entry
		}
		\(throughStreet ? street : "")// module: App package: shop
		import Base
		import Attics
		import Libraries
		import Parlors
		import Terraces
		import Entries
		\(throughStreet ? "import Streets\n" : "")import Joined
		import SafeDI
		\(window == .app ? pane : "")
		\(doors.map { "@Instantiable(fulfillingAdditionalTypes: [(any Door\($0)).self])\npublic final class Gate\($0): Instantiable, Door\($0), @unchecked Sendable {\n    public init() {}\n}" }.joined(separator: "\n"))
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(lamp: Lamp, library: \(library)) { self.lamp = lamp; self.library = library }
		    @Instantiated public let lamp: Lamp
		    @Instantiated public let library: \(library)
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `Day` and `Event`, screens of two modules, open each other, and `Day` opens `Event` with a `Sendable` instantiator. `Frame`, a
	/// library type beneath both, opens the first `Day`, and `Planner` holds a `Frame`. The app fills `Day`’s place for a `Skin`.
	/// - Parameter streetCount: How many modules pass the place up, each with a `Street` that holds the one before it.
	private static func appBuiltBefore(fillsPlace: Bool = true, streetCount: Int = 0) -> LibraryOwnTreeApp {
		let streets = 0..<streetCount
		let modulesOfStreets = streets.map { index in
			let below = index == 0 ? "Planner" : "Street\(index - 1)"
			return """
			// module: Streets\(index) package: shop
			import Base
			import Days
			import Events
			import Joined
			\(streets.prefix(index).map { "import Streets\($0)\n" }.joined())import SafeDI
			@Instantiable(generateDependencyTree: true)
			public final class Street\(index): Instantiable, @unchecked Sendable {
			    public init(below: \(below)) { self.below = below }
			    @Instantiated public let below: \(below)
			}

			"""
		}.joined()
		let skin = """
		@Instantiable(fulfillingAdditionalTypes: [(any Skin).self])
		public final class DarkSkin: Instantiable, Skin, @unchecked Sendable {
		    public init() {}
		}
		"""
		let library = streets.last.map { "Street\($0)" } ?? "Planner"
		var app = LibraryOwnTreeApp(name: "place-empty-in-later-round-before", text: """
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
		@Instantiable(generateDependencyTree: true)
		public final class Planner: Instantiable, @unchecked Sendable {
		    public init(frame: Frame) { self.frame = frame }
		    @Instantiated public let frame: Frame
		}
		\(modulesOfStreets)// module: App package: shop
		import Base
		import Days
		import Events
		import Joined
		\(streets.map { "import Streets\($0)\n" }.joined())import SafeDI
		\(fillsPlace ? skin : "")
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(library: \(library)) { self.library = library }
		    @Instantiated public let library: \(library)
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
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
