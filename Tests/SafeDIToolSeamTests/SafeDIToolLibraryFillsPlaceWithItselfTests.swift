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
@testable import SafeDIToolTestSupport

/// `Loft`, `Office` and `Salon`, library types of three modules, open one another in a ring. `Lofts` lists `Offices` alone, so its
/// run sees no loop: `Salon` is of a module it isn’t told of, and `Loft` fills `Office`’s place for a `LoftScreen` with itself.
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
		try await compareWithOneModule(windowIsOptional: windowIsOptional, reversed: reversed, modulesBeneath: nil)
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsThePlaceInEveryRound_whenLibrarysModuleIsToldOfEveryModuleBeneath(windowIsOptional: Bool, reversed: Bool) async throws {
		try await compareWithOneModule(windowIsOptional: windowIsOptional, reversed: reversed, modulesBeneath: { $0 })
	}

	// MARK: Private

	private var filesToDelete: [URL]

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

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(windowIsOptional: Bool, reversed: Bool, modulesBeneath: ((_ moduleNames: [String]) -> [String])?) async throws {
		let app = Self.threeScreensInALoop(windowIsOptional: windowIsOptional)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, modulesBeneath: modulesBeneath, filesToDelete: &files)
	}
}
