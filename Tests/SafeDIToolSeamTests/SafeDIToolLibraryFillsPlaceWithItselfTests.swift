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

/// `Loft`, `Office` and `Salon`, library types of three modules, open one another in a ring. `Lofts` lists `Offices` alone, so its
/// run sees no loop: `Salon` is of a module it isn’t told of, and `Loft` fills `Office`’s place for a `LoftScreen` with itself.
/// In a second ring `Lofts` declares `Attic` too, which stands between `Salon` and `Loft`: there `Loft` fills `Office`’s place with
/// `Attic`, and `Attic` opens `Loft`.
struct SafeDIToolLibraryFillsPlaceWithItselfTests: ~Copyable {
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

	/// Every later `Loft` got a `nil` window.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenLibrarysModuleIsNotToldOfModuleThatClosesTheLoop(windowIsOptional: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.threeScreensInALoop(windowIsOptional: windowIsOptional), reversed: reversed, modulesBeneath: nil)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenLibrarysModuleIsToldOfEveryModuleBeneath(windowIsOptional: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.threeScreensInALoop(windowIsOptional: windowIsOptional), reversed: reversed, modulesBeneath: { $0 })
	}

	/// With the window on `Attic`, `Loft`’s code passed `nil` where a builder has to be; with it on `Loft`, SafeDI refused the app. An
	/// optional window was `nil` from the second round on.
	@Test(arguments: [("Loft", false), ("Loft", true), ("Attic", false), ("Attic", true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenLoopComesBackAtAnotherTypeOfTheModule(place: (screen: String, isOptional: Bool), reversed: Bool) async throws {
		try await compareWithOneModule(Self.fourScreensInALoop(screenWithWindow: place.screen, windowIsOptional: place.isOptional), reversed: reversed, modulesBeneath: nil)
	}

	/// `Lobby` hands on more values than a call lists one by one, and `Lofts` isn’t told of it. The app’s code read a value from a struct
	/// that doesn’t have it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenScreenOfModuleThatLibraryIsNotToldOfHandsOnManyValues(windowIsOptional: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(Self.screenOfManyValuesInALoop(windowIsOptional: windowIsOptional), reversed: reversed, modulesBeneath: nil)
	}

	/// `Screen0` settles its signature in two passes however many screens the ring has, and each other screen in one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_worksInProportionToTheRing_whenEachModuleListsOnlyTheNext() async throws {
		var steps = [Int]()
		for count in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.ring(ofScreens: count), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $0 + $1.elementCount })
		}
		// Twice the screens take no more than twice the work.
		#expect(steps[1] <= 2 * steps[0])
		#expect(steps[2] <= 2 * steps[1])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Library types of `count` modules, each of which opens the next and lists its module alone. The last opens the first.
	private static func ring(ofScreens count: Int) -> [ModuleFixture] {
		let base = ModuleFixture(name: "Base", packageName: "shop", swiftFileContentByFilePath: ["Base.swift": """
		\((0..<count).map { "public protocol Page\($0): AnyObject, Sendable {}" }.joined(separator: "\n"))
		public protocol Window: AnyObject, Sendable {}
		"""])
		return [base] + (0..<count).reversed().map { index in
			let isFirst = index == 0
			let isLast = index == count - 1
			let next = isLast ? 0 : index + 1
			let builder = "\(isFirst ? "" : "Sendable")ErasedInstantiator<(), any Page\(next)>"
			return ModuleFixture(name: "Screens\(index)", packageName: "shop", swiftFileContentByFilePath: ["Screen\(index).swift": """
			import Base
			import SafeDI
			\(isLast ? "" : "import Screens\(next)")
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Page\(index)).self])
			public final class Screen\(index): Instantiable, Page\(index), @unchecked Sendable {
			    public init(next: \(builder)\(isFirst ? ", window: (any Window)?" : "")) {
			        self.next = next
			        \(isFirst ? "self.window = window" : "")
			    }
			    @Instantiated(fulfilledByType: "Screen\(next)") public let next: \(builder)
			    \(isFirst ? "@Instantiated(onlyIfAvailable: true) public let window: (any Window)?" : "")
			}
			"""], dependencies: isLast ? ["Base"] : ["Base", "Screens\(next)"])
		}
	}

	/// `Loft` opens `Office`, which opens `Salon`, which opens `Loft`, and each module imports only the one of the screen it opens.
	private static func threeScreensInALoop(windowIsOptional: Bool) -> LibraryOwnTreeApp {
		let window = windowIsOptional ? "(any Window)?" : "any Window"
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
		    public init(office: ErasedInstantiator<(), any OfficeScreen>, window: \(window)) { self.office = office; self.window = window }
		    @Instantiated(fulfilledByType: "Office") public let office: ErasedInstantiator<(), any OfficeScreen>
		    @Instantiated\(windowIsOptional ? "(onlyIfAvailable: true)" : "") public let window: \(window)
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

	/// `Lobby` opens `Loft`, which opens `Office`, which opens `Lobby`. `Offices` imports `Lobbies`, and `Lofts` imports `Offices` alone.
	/// `Lobby` hands on the `Account` it receives, its window and eight values of its own.
	private static func screenOfManyValuesInALoop(windowIsOptional: Bool) -> LibraryOwnTreeApp {
		let window = windowIsOptional ? "(any Window)?" : "any Window"
		let lamps = (0..<8).map { "Lamp\($0)" }
		var app = LibraryOwnTreeApp(name: "screen-of-many-values-in-a-loop", text: """
		// module: Base package: shop
		import SafeDI
		@Instantiable
		public final class Account: Instantiable {
		    public init() {}
		}
		public protocol LoftScreen: AnyObject {}
		public protocol GarageScreen: AnyObject {}
		public protocol Window: AnyObject {}
		// module: Lobbies package: shop
		import Base
		import SafeDI
		\(lamps.map { """
		@Instantiable
		public final class \($0): Instantiable {
		    public init() {}
		}
		""" }.joined(separator: "\n"))
		@Instantiable(generateDependencyTree: true)
		public final class Lobby: Instantiable {
		    public init(account: Account, \(lamps.map { "\($0.lowercased()): \($0)" }.joined(separator: ", ")), window: \(window), loft: ErasedInstantiator<(), any LoftScreen>, garage: ErasedInstantiator<(), any GarageScreen>) {
		        self.account = account
		        \(lamps.map { "self.\($0.lowercased()) = \($0.lowercased())" }.joined(separator: "; "))
		        self.window = window
		        self.loft = loft
		        self.garage = garage
		    }
		    @Received public let account: Account
		\(lamps.map { "    @Instantiated public let \($0.lowercased()): \($0)" }.joined(separator: "\n"))
		    @Instantiated\(windowIsOptional ? "(onlyIfAvailable: true)" : "") public let window: \(window)
		    @Instantiated(fulfilledByType: "Loft") public let loft: ErasedInstantiator<(), any LoftScreen>
		    @Instantiated(fulfilledByType: "Garage") public let garage: ErasedInstantiator<(), any GarageScreen>
		}
		// module: Offices package: shop
		import Base
		import Lobbies
		import SafeDI
		@Instantiable(generateDependencyTree: true)
		public final class Office: Instantiable {
		    public init(account: Account, lobby: Instantiator<Lobby>) { self.account = account; self.lobby = lobby }
		    @Received public let account: Account
		    @Instantiated public let lobby: Instantiator<Lobby>
		}
		// module: Lofts package: shop
		import Base
		import Offices
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any LoftScreen).self])
		public final class Loft: Instantiable, LoftScreen {
		    public init(account: Account, office: Instantiator<Office>) { self.account = account; self.office = office }
		    @Received public let account: Account
		    @Instantiated public let office: Instantiator<Office>
		}
		// module: Garages package: shop
		import Base
		import SafeDI
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any GarageScreen).self])
		public final class Garage: Instantiable, GarageScreen {
		    public init(account: Account) { self.account = account }
		    @Received public let account: Account
		}
		// module: App package: shop
		import Base
		import Garages
		import Lobbies
		import Lofts
		import Offices
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window {
		    public init(account: Account) { self.account = account }
		    @Received public let account: Account
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(account: Account, lobby: Instantiator<Lobby>) { self.account = account; self.lobby = lobby }
		    @Instantiated public let account: Account
		    @Instantiated public let lobby: Instantiator<Lobby>
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `Loft` opens `Office`, which opens `Salon`, which opens `Attic`, which opens `Loft`. `Lofts` declares the first and the last.
	private static func fourScreensInALoop(screenWithWindow: String, windowIsOptional: Bool) -> LibraryOwnTreeApp {
		let window = windowIsOptional ? "(any Window)?" : "any Window"
		func screen(_ name: String, opening next: String, sendable: Bool = true) -> String {
			let builder = "\(sendable ? "Sendable" : "")ErasedInstantiator<(), any \(next)Screen>"
			let hasWindow = name == screenWithWindow
			return """
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(name)Screen).self])
			public final class \(name): Instantiable, \(name)Screen, @unchecked Sendable {
			    public init(next: \(builder)\(hasWindow ? ", window: \(window)" : "")) { self.next = next\(hasWindow ? "; self.window = window" : "") }
			    @Instantiated(fulfilledByType: "\(next)") public let next: \(builder)
			\(hasWindow ? "    @Instantiated\(windowIsOptional ? "(onlyIfAvailable: true)" : "") public let window: \(window)\n}" : "}")
			"""
		}
		var app = LibraryOwnTreeApp(name: "four-screens-in-a-loop", text: """
		// module: Base package: shop
		import SafeDI
		public protocol LoftScreen: AnyObject, Sendable {}
		public protocol OfficeScreen: AnyObject, Sendable {}
		public protocol SalonScreen: AnyObject, Sendable {}
		public protocol AtticScreen: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		// module: Salons package: shop
		import Base
		import SafeDI
		\(screen("Salon", opening: "Attic"))
		// module: Offices package: shop
		import Base
		import SafeDI
		import Salons
		\(screen("Office", opening: "Salon"))
		// module: Lofts package: shop
		import Base
		import Offices
		import SafeDI
		\(screen("Loft", opening: "Office", sendable: false))
		\(screen("Attic", opening: "Loft"))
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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool, modulesBeneath: ((_ moduleNames: [String]) -> [String])?) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, modulesBeneath: modulesBeneath, filesToDelete: &files)
	}
}
