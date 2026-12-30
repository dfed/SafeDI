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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// `House`, a library type, has three rooms that each lead to one `Shelf`, whose `Light` another library fills. One room makes a
/// `Lock` and hands it to that place, the others don’t. `Shop` opens `House` itself, and `Hall`, which makes a `Lock`, opens it as
/// well: in the rooms without a `Lock`, `Shade` would be without the one of `Hall`. The two ways to `House` hand the place the same
/// `Lock` of the one room, and only what stands behind that tells them apart.
struct SafeDIToolLibraryValueBehindFieldTests: ~Copyable {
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

	/// `Shop` builds `House` in line and opens `Hall` through a `Sendable` builder.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationOutsideSendableFunction_whenOneRoomMakesTheValueAndOnlyOneWayToTheLibraryTypeStandsBeneathAnother(reversed: Bool) async {
		await assertHallsLockIsLost(in: Self.houseBuiltInLine.modules(reversed: reversed))
	}

	/// `Shop` opens both through builders that aren’t `Sendable`, and `Hall` opens `House` through one that is.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationOutsideSendableFunction_whenOneRoomMakesTheValueAndBothWaysToTheLibraryTypeAreBuilders(reversed: Bool) async {
		await assertHallsLockIsLost(in: Self.houseOpened.modules(reversed: reversed))
	}

	// MARK: Private

	private mutating func assertHallsLockIsLost(in modules: [ModuleFixture]) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Hall` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Move `Shade` to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.
			\(fixtures["Feature"]!.compilerPath(of: "Feature.swift")):\(Self.line(of: "@Instantiated public let lock: Lock", in: "Feature", of: modules)):2: note: `Hall` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	private static let houseBuiltInLine = LibraryOwnTreeApp(
		name: "value-behind-field-in-line",
		text: """
		// module: Kit package: kitpackage
		import SafeDI
		public protocol Light: AnyObject, Sendable {}
		@Instantiable
		public final class Lock: Instantiable, @unchecked Sendable {
			public init() {  }
		}
		@Instantiable
		public final class Shelf: Instantiable, @unchecked Sendable {
			public init(light: any Light) { self.light = light }
			@Instantiated public let light: any Light
		}
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
			public init(lock: Lock, shelf: Shelf) { self.lock = lock; self.shelf = shelf }
			@Instantiated public let lock: Lock
			@Instantiated public let shelf: Shelf
		}
		@Instantiable
		public final class Cellar: Instantiable, @unchecked Sendable {
			public init(shelf: Shelf) { self.shelf = shelf }
			@Instantiated public let shelf: Shelf
		}
		@Instantiable
		public final class Study: Instantiable, @unchecked Sendable {
			public init(shelf: Shelf) { self.shelf = shelf }
			@Instantiated public let shelf: Shelf
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
			public init(atticBuilder: SendableInstantiator<Attic>, cellarBuilder: SendableInstantiator<Cellar>, studyBuilder: SendableInstantiator<Study>) { self.atticBuilder = atticBuilder; self.cellarBuilder = cellarBuilder; self.studyBuilder = studyBuilder }
			@Instantiated public let atticBuilder: SendableInstantiator<Attic>
			@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>
			@Instantiated public let studyBuilder: SendableInstantiator<Study>
		}
		public protocol Glow: AnyObject, Sendable {}
		@Instantiable
		public final class Nook: Instantiable, @unchecked Sendable {
			public init(glow: any Glow) { self.glow = glow }
			@Instantiated public let glow: any Glow
		}
		@Instantiable(generateDependencyTree: true)
		public final class Barn: Instantiable, @unchecked Sendable {
			public init(nookBuilder: Instantiator<Nook>) { self.nookBuilder = nookBuilder }
			@Instantiated public let nookBuilder: Instantiator<Nook>
		}

		// module: Feature package: featurepackage
		import Kit
		import SafeDI
		public protocol Shading: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [(any Light).self])
		public final class Lamp: Instantiable, Light, @unchecked Sendable {
			public init(shade: any Shading) { self.shade = shade }
			@Instantiated public let shade: any Shading
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
			public init(houseBuilder: Instantiator<House>, lock: Lock) { self.houseBuilder = houseBuilder; self.lock = lock }
			@Instantiated public let houseBuilder: Instantiator<House>
			@Instantiated public let lock: Lock
		}
		public protocol Tint: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])
		public final class Glower: Instantiable, Glow, @unchecked Sendable {
			public init(tint: any Tint) { self.tint = tint }
			@Instantiated public let tint: any Tint
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable, @unchecked Sendable {
			public init(house: House, hallBuilder: SendableInstantiator<Hall>) { self.house = house; self.hallBuilder = hallBuilder }
			@Instantiated public let house: House
			@Instantiated public let hallBuilder: SendableInstantiator<Hall>
		}

		// module: App package: apppackage
		import Feature
		import Kit
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])
		public final class Shade: Instantiable, Shading, @unchecked Sendable {
			public init(lock: Lock?) { self.lock = lock }
			@Received(onlyIfAvailable: true) public let lock: Lock?
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Tint).self])
		public final class Tinter: Instantiable, Tint, @unchecked Sendable {
			public init(lock: Lock?) { self.lock = lock }
			@Received(onlyIfAvailable: true) public let lock: Lock?
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		""",
		openAsWrittenUntil: nil,
		openReversedUntil: nil,
		rejection: nil,
		reversedRejection: nil,
	)

	private static let houseOpened = LibraryOwnTreeApp(
		name: "value-behind-field-opened",
		text: """
		// module: Kit package: kitpackage
		import SafeDI
		public protocol Light: AnyObject, Sendable {}
		@Instantiable
		public final class Lock: Instantiable, @unchecked Sendable {
			public init() {  }
		}
		@Instantiable
		public final class Shelf: Instantiable, @unchecked Sendable {
			public init(light: any Light) { self.light = light }
			@Instantiated public let light: any Light
		}
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
			public init(shelf: Shelf) { self.shelf = shelf }
			@Instantiated public let shelf: Shelf
		}
		@Instantiable
		public final class Cellar: Instantiable, @unchecked Sendable {
			public init(shelf: Shelf) { self.shelf = shelf }
			@Instantiated public let shelf: Shelf
		}
		@Instantiable
		public final class Study: Instantiable, @unchecked Sendable {
			public init(lock: Lock, shelf: Shelf) { self.lock = lock; self.shelf = shelf }
			@Instantiated public let lock: Lock
			@Instantiated public let shelf: Shelf
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
			public init(atticBuilder: SendableInstantiator<Attic>, cellarBuilder: SendableInstantiator<Cellar>, studyBuilder: SendableInstantiator<Study>) { self.atticBuilder = atticBuilder; self.cellarBuilder = cellarBuilder; self.studyBuilder = studyBuilder }
			@Instantiated public let atticBuilder: SendableInstantiator<Attic>
			@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>
			@Instantiated public let studyBuilder: SendableInstantiator<Study>
		}
		public protocol Glow: AnyObject, Sendable {}
		@Instantiable
		public final class Nook: Instantiable, @unchecked Sendable {
			public init(glow: any Glow, lock: Lock) { self.glow = glow; self.lock = lock }
			@Instantiated public let glow: any Glow
			@Instantiated public let lock: Lock
		}
		@Instantiable(generateDependencyTree: true)
		public final class Barn: Instantiable, @unchecked Sendable {
			public init(glow: any Glow) { self.glow = glow }
			@Instantiated public let glow: any Glow
		}

		// module: Feature package: featurepackage
		import Kit
		import SafeDI
		public protocol Shading: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [(any Light).self])
		public final class Lamp: Instantiable, Light, @unchecked Sendable {
			public init(shade: any Shading) { self.shade = shade }
			@Instantiated public let shade: any Shading
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
			public init(houseBuilder: SendableInstantiator<House>, lock: Lock) { self.houseBuilder = houseBuilder; self.lock = lock }
			@Instantiated public let houseBuilder: SendableInstantiator<House>
			@Instantiated public let lock: Lock
		}
		public protocol Tint: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [(any Glow).self])
		public final class Glower: Instantiable, Glow, @unchecked Sendable {
			public init(tint: any Tint) { self.tint = tint }
			@Instantiated public let tint: any Tint
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable, @unchecked Sendable {
			public init(houseBuilder: Instantiator<House>, hallBuilder: Instantiator<Hall>) { self.houseBuilder = houseBuilder; self.hallBuilder = hallBuilder }
			@Instantiated public let houseBuilder: Instantiator<House>
			@Instantiated public let hallBuilder: Instantiator<Hall>
		}

		// module: App package: apppackage
		import Feature
		import Kit
		import SafeDI
		@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])
		public final class Shade: Instantiable, Shading, @unchecked Sendable {
			public init(lock: Lock?) { self.lock = lock }
			@Received(onlyIfAvailable: true) public let lock: Lock?
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Tint).self])
		public final class Tinter: Instantiable, Tint, @unchecked Sendable {
			public init(lock: Lock?) { self.lock = lock }
			@Received(onlyIfAvailable: true) public let lock: Lock?
		}
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(shop: Shop) { self.shop = shop }
			@Instantiated public let shop: Shop
		}
		""",
		openAsWrittenUntil: nil,
		openReversedUntil: nil,
		rejection: nil,
		reversedRejection: nil,
	)

	/// The number of the first line of `moduleName`’s file that holds `declaration`.
	private static func line(of declaration: String, in moduleName: String, of modules: [ModuleFixture]) -> Int {
		let content = modules.first { $0.name == moduleName }!.swiftFileContentByFilePath["\(moduleName).swift"]!
		return content.split(separator: "\n", omittingEmptySubsequences: false).firstIndex { $0.contains(declaration) }! + 1
	}

	private var filesToDelete: [URL]
}
