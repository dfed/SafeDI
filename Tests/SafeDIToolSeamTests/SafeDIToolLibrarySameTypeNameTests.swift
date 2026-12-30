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

/// Apps in which a library’s `internal` type shares its name with a library type of a module that the library doesn’t depend on.
/// A module that calls both works out each library’s initializers from what that library sees, so the two are never mixed up.
/// Under the SwiftPM plugin every module works them out, and with module info files a run that found an error does.
struct SafeDIToolLibrarySameTypeNameTests: ~Copyable {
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

	/// The `Nook` of `Rooms` builds a lamp and holds a library type with a place, and `Core` or `Zoo` declares a library type
	/// `Nook` that nothing opens. The modules’ names decide which of the two is looked at first.
	@Test(arguments: ["Core", "Zoo"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenLibrarysInternalTypeSharesNameOfLibraryTypeItDoesNotSee(otherLibrary: String, isOpenedByThirdLibrary: Bool) async throws {
		for integration in MultiModuleIntegration.allCases {
			for reversed in [false, true] {
				var files = [URL]()
				defer { filesToDelete += files }
				try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
					name: "same-name",
					modules: Self.app(text: Self.textOfRoom(otherLibrary: otherLibrary, libraryType: "Nook", isOpenedByThirdLibrary: isOpenedByThirdLibrary)).modules(reversed: reversed),
					integration: integration,
					oneModule: Self.app(text: Self.textOfRoom(otherLibrary: otherLibrary, libraryType: "Cellar", isOpenedByThirdLibrary: isOpenedByThirdLibrary)).oneModule(reversed: reversed),
					probe: "Root()",
					filesToDelete: &files,
				)
			}
		}
	}

	/// The public mock of `Towns` calls that of `Rooms`, which holds the `internal` type.
	@Test(arguments: ["Core", "Zoo"], MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsPublicMockAsItsModuleGeneratedIt_whenLibrarysInternalTypeSharesNameOfPublicMockItDoesNotSee(otherLibrary: String, integration: MultiModuleIntegration) async throws {
		for reversed in [false, true] {
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: Self.app(text: Self.textOfRoom(otherLibrary: otherLibrary, libraryType: "Nook", isOpenedByThirdLibrary: true, hasPublicMocks: true)).modules(reversed: reversed),
				integration: integration,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Core`’s `Nook` opens a `Room`, whose own `internal` type builds a lamp above the `Corner` that `Room` passes on to its
	/// caller. The app’s fill of the corner reads the nearest lamp, which `Room` can’t hand out, whatever the type is called.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsFillReadsLampLibraryKeepsToItself_whenInternalTypeThatBuildsItSharesNameOfLibraryTypeAbove(integration: MultiModuleIntegration, reversed: Bool) async {
		for internalType in ["Nook", "Recess"] {
			let modules = Self.app(text: Self.textOfDen(libraryType: "Nook", internalType: internalType, internalTypeBuildsLamp: true)).modules(reversed: reversed)
			await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
				"""
				\(Self.path(of: "App", in: fixtures, integration)):\(Self.line(of: "@Received public let lamp: Lamp", in: "App", of: modules)):5: error: `Picture` receives `lamp: Lamp`, which `\(internalType)` builds above `Room`’s call of `Corner`, but `Room` passes the builder for `Corner`’s `viewBuilder: ErasedInstantiator<(), any Viewing>` (`viewBuilder` of `view_ViewingBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let lamp: Lamp` on `Corner`, so SafeDI hands it to the builder, or move `View` and the types it instantiates to module `Rooms` or a module that `Rooms` lists among its SafeDI dependencies, so `Room` fills the builder itself.
				\(Self.path(of: "Rooms", in: fixtures, integration)):\(Self.line(of: "@Instantiated let lamp: Lamp", in: "Rooms", of: modules)):5: note: `\(internalType)` declares `lamp: Lamp` here.
				"""
			}) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: integration, filesToDelete: &filesToDelete)
			}
		}
	}

	/// Without a lamp of the `internal` type’s own, the fill reads the one that `Room` is forwarded.
	@Test(arguments: MultiModuleIntegration.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillLampForwardedToRoom_whenInternalTypeBeneathRoomSharesNameOfLibraryTypeAbove(integration: MultiModuleIntegration, reversed: Bool) async throws {
		let probe = """
		{
			let root = Root()
			let nook = root.town.houseBuilder.instantiate().nook
			let lamp = Lamp()
			let room = nook.denBuilder.instantiate(lamp) as! Room
			let view = room.openCorner().viewBuilder.instantiate() as! View
			let picture = view.hallBuilder.instantiate().wallBuilder.instantiate() as! Picture
			return [root.lamp, nook.lamp, lamp, picture.lamp]
		}()
		"""
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "same-name-on-the-way",
			modules: Self.app(text: Self.textOfDen(libraryType: "Nook", internalType: "Nook", internalTypeBuildsLamp: false)).modules(reversed: reversed),
			integration: integration,
			oneModule: Self.app(text: Self.textOfDen(libraryType: "Nook", internalType: "Recess", internalTypeBuildsLamp: false)).oneModule(reversed: reversed),
			probe: probe,
			filesToDelete: &files,
		)
	}

	/// `count` libraries that don’t depend on each other, each with a library type that the app’s root opens: the app works out the
	/// initializer of each from that library’s own types alone, never from those of its neighbors.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsLibraryTypesOfNoNeighbor_whenAppOpensMoreLibraries() async throws {
		var counts = [Int]()
		for count in [4, 8, 16] {
			let libraries = (0..<count).map { index in
				"""
				// module: Kit\(index) package: Shop
				public protocol Badge\(index) {}
				@Instantiable(generateDependencyTree: true)
				public final class Page\(index): Instantiable {
					public init(badge: (any Badge\(index))?) { self.badge = badge }
					@Instantiated(onlyIfAvailable: true) public let badge: (any Badge\(index))?
				}
				"""
			}
			let properties = (0..<count).map { "@Instantiated public let page\($0): Page\($0)" }
			let app = """
			// module: App package: Shop
			\((0..<count).map { "import Kit\($0)" }.joined(separator: "\n"))
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(\((0..<count).map { "page\($0): Page\($0)" }.joined(separator: ", "))) {
					\((0..<count).map { "self.page\($0) = page\($0)" }.joined(separator: "\n\t\t"))
				}
				\(properties.joined(separator: "\n\t"))
			}
			"""
			let modules = Self.app(text: (libraries + [app]).joined(separator: "\n")).modules(reversed: false)
			let work = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, compileVerification: .skipped, checksEveryWorldReport: false, filesToDelete: &filesToDelete)
			}
			counts.append(work.recorded.filter { $0.step == .listingLibraryTypesAModuleSees }.reduce(0) { $0 + $1.elementCount })
		}
		#expect(counts[0] > 0)
		#expect(counts == counts.indices.map { counts[0] << $0 })
	}

	// MARK: Private

	private var filesToDelete: [URL]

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

	/// The app of `text`, whose modules each depend on what they import: `Rooms` doesn’t see the other library.
	private static func app(text: String) -> LibraryOwnTreeApp {
		var app = LibraryOwnTreeApp(name: "same-name", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		app.dependsOnlyOnImports = true
		return app
	}

	/// `Room` holds the `internal` type `Nook` of its module, and `otherLibrary` declares the library type `libraryType`. The app
	/// opens the room itself or through `Town`.
	private static func textOfRoom(otherLibrary: String, libraryType: String, isOpenedByThirdLibrary: Bool, hasPublicMocks: Bool = false) -> String {
		let mocks = hasPublicMocks ? ", generateMock: .public" : ""
		let caller = isOpenedByThirdLibrary ? """
		// module: Towns package: shop
		import Base
		import \(otherLibrary)
		import Rooms

		@Instantiable(generateDependencyTree: true\(mocks))
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(house: House, room: Room) {
		        self.house = house
		        self.room = room
		    }

		    @Instantiated public let house: House
		    @Instantiated public let room: Room
		}

		// module: App package: shop
		import Base
		import \(otherLibrary)
		import Rooms
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(town: Town) {
		        self.town = town
		    }

		    @Instantiated public let town: Town
		}
		""" : """
		// module: App package: shop
		import Base
		import \(otherLibrary)
		import Rooms

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init() {}
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(house: House, room: Room) {
		        self.house = house
		        self.room = room
		    }

		    @Instantiated public let house: House
		    @Instantiated public let room: Room
		}
		"""
		return """
		// module: Base package: shop
		public protocol Viewing: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, @unchecked Sendable {
		    public init() {}
		}

		// module: \(otherLibrary) package: shop
		import Base

		@Instantiable(generateDependencyTree: true\(mocks))
		public final class \(libraryType): Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Instantiated public let lamp: Lamp
		}

		@Instantiable(generateDependencyTree: true\(mocks))
		public final class House: Instantiable, @unchecked Sendable {
		    public init() {}
		}

		// module: Rooms package: shop
		import Base

		@Instantiable(generateDependencyTree: true\(mocks))
		public final class Corner: Instantiable, @unchecked Sendable {
		    public init(viewBuilder: ErasedInstantiator<(), any Viewing>) {
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: ErasedInstantiator<(), any Viewing>
		}

		@Instantiable
		final class Nook: Instantiable, @unchecked Sendable {
		    init(lamp: Lamp, corner: Corner) {
		        self.lamp = lamp
		        self.corner = corner
		    }

		    @Instantiated let lamp: Lamp
		    @Instantiated let corner: Corner
		}

		@Instantiable(generateDependencyTree: true\(mocks))
		public final class Room: Instantiable, @unchecked Sendable {
		    init(recess: Nook) {
		        self.recess = recess
		    }

		    @Instantiated let recess: Nook
		}
		\(caller)
		"""
	}

	/// `House` opens `libraryType`, which builds a lamp and opens a `Room` that is forwarded another. `Room` holds `Rooms`’ own
	/// `internalType`, which leads to a `Corner` with a place that the app’s `View` fills. `View` opens a `Hall`, whose place
	/// `Picture` fills, which receives the lamp.
	private static func textOfDen(libraryType: String, internalType: String, internalTypeBuildsLamp: Bool) -> String {
		let recess = internalTypeBuildsLamp ? """
		@Instantiable
		final class \(internalType): Instantiable, @unchecked Sendable {
		    init(lamp: Lamp, cornerBuilder: Instantiator<Corner>) {
		        self.lamp = lamp
		        self.cornerBuilder = cornerBuilder
		    }

		    @Instantiated let lamp: Lamp
		    @Instantiated let cornerBuilder: Instantiator<Corner>
		}
		""" : """
		@Instantiable
		final class \(internalType): Instantiable, @unchecked Sendable {
		    init(cornerBuilder: Instantiator<Corner>) {
		        self.cornerBuilder = cornerBuilder
		    }

		    @Instantiated let cornerBuilder: Instantiator<Corner>
		}
		"""
		return """
		// module: Base package: shop
		public protocol Resting: AnyObject, Sendable {}
		public protocol Viewing: AnyObject, Sendable {}
		public protocol Hanging: AnyObject, Sendable {}

		@Instantiable
		public final class Lamp: Instantiable, @unchecked Sendable {
		    public init() {}
		}

		// module: Core package: shop
		import Base

		@Instantiable(generateDependencyTree: true)
		public final class \(libraryType): Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, denBuilder: ErasedInstantiator<Lamp, any Resting>) {
		        self.lamp = lamp
		        self.denBuilder = denBuilder
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated(fulfilledByType: "Room") public let denBuilder: ErasedInstantiator<Lamp, any Resting>
		}

		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(nook: \(libraryType)) {
		        self.nook = nook
		    }

		    @Instantiated public let nook: \(libraryType)
		}

		@Instantiable(generateDependencyTree: true)
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(wallBuilder: ErasedInstantiator<(), any Hanging>) {
		        self.wallBuilder = wallBuilder
		    }

		    @Instantiated(fulfilledByType: "Picture") public let wallBuilder: ErasedInstantiator<(), any Hanging>
		}

		// module: Rooms package: shop
		import Base

		@Instantiable(generateDependencyTree: true)
		public final class Corner: Instantiable, @unchecked Sendable {
		    public init(viewBuilder: ErasedInstantiator<(), any Viewing>) {
		        self.viewBuilder = viewBuilder
		    }

		    @Instantiated(fulfilledByType: "View") public let viewBuilder: ErasedInstantiator<(), any Viewing>
		}

		\(recess)

		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Resting.self])
		public final class Room: Instantiable, Resting, @unchecked Sendable {
		    init(lamp: Lamp, recess: \(internalType)) {
		        self.lamp = lamp
		        self.recess = recess
		    }

		    @Forwarded let lamp: Lamp
		    @Instantiated let recess: \(internalType)

		    public func openCorner() -> Corner {
		        recess.cornerBuilder.instantiate()
		    }
		}

		// module: Towns package: shop
		import Base
		import Core
		import Rooms

		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
		    public init(houseBuilder: Instantiator<House>, hallBuilder: Instantiator<Hall>) {
		        self.houseBuilder = houseBuilder
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let houseBuilder: Instantiator<House>
		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		// module: App package: shop
		import Base
		import Core
		import Rooms
		import Towns

		@Instantiable(fulfillingAdditionalTypes: [Hanging.self])
		public final class Picture: Instantiable, Hanging, @unchecked Sendable {
		    public init(lamp: Lamp) {
		        self.lamp = lamp
		    }

		    @Received public let lamp: Lamp
		}

		@Instantiable(fulfillingAdditionalTypes: [Viewing.self])
		public final class View: Instantiable, Viewing, @unchecked Sendable {
		    public init(hallBuilder: Instantiator<Hall>) {
		        self.hallBuilder = hallBuilder
		    }

		    @Instantiated public let hallBuilder: Instantiator<Hall>
		}

		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, town: Town) {
		        self.lamp = lamp
		        self.town = town
		    }

		    @Instantiated public let lamp: Lamp
		    @Instantiated public let town: Town
		}
		"""
	}
}
