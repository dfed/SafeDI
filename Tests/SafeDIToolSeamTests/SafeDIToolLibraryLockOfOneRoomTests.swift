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

/// `House`, a library type, builds an `Attic`, which makes a `Lock` before its `Light`, and a `Cellar`, which makes none. The `Light` that
/// another library fills leads back to `House`, and the app’s `Shade` in it reads the `Lock` only if available.
struct SafeDIToolLibraryLockOfOneRoomTests: ~Copyable {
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

	/// The `Lock` of `Attic` stands outside the `@Sendable` function that builds the `Light`, so `Shade` would silently get `nil`.
	/// The error needs the check that asks whether every way to a place makes a value (`SafeDIToolLibraryValueMadeOnSomeWaysTests`); on a branch
	/// without it, the app builds as written and this test fails.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationOutsideSendableFunction_whenOnlyOneRoomOfLibraryTypeMakesTheValue(reversed: Bool) async {
		let modules = Self.app.modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			let atticsLockIsLost = """
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Attic` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Kit"]!.compilerPath(of: "Kit.swift")):\(Self.line(of: "@Instantiated public let lock: Lock", in: "Kit", of: modules)):2: note: `Attic` declares `lock: Lock` here.
			"""
			let loftsLockIsLost = """
			\(fixtures["App"]!.compilerPath(of: "App.swift")):\(Self.line(of: "public let lock: Lock?", in: "App", of: modules)):2: error: `Shade` receives `lock: Lock?`, which `Loft` declares between the builder for `Attic`’s `light: any Light` (`light` of `lightSendableBuilder`) and `Cellar`’s `light: any Light` (`light` of `lightSendableBuilder`) and the call by which `Hall` instantiates `House` again (`house`), but that call passes the builder on as module `Feature` fills it, which cannot hand it `Loft`’s values. SafeDI hands the builder for `Attic`’s `light: any Light` (`light` of `lightSendableBuilder`) and `Cellar`’s `light: any Light` (`light` of `lightSendableBuilder`) only what a `@Sendable` function binds, so no value `House` receives reaches it: declare an @Instantiable type that fulfills `Light` in module `Kit` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!.compilerPath(of: "Feature.swift")):\(Self.line(of: "@Instantiated public let lock: Lock", in: "Feature", of: modules)):2: note: `Loft` declares `lock: Lock` here.
			"""
			return reversed ? loftsLockIsLost + "\n" + atticsLockIsLost : atticsLockIsLost
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private static let app = LibraryOwnTreeApp(
		name: "lock-of-one-room",
		text: """
		// module: Kit package: kitpackage
		import SafeDI
		public protocol Light: AnyObject, Sendable {}
		@Instantiable
		public final class Lock: Instantiable, @unchecked Sendable {
			public init() {  }
		}
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
			public init(lock: Lock, light: any Light) { self.lock = lock; self.light = light }
			@Instantiated public let lock: Lock
			@Instantiated public let light: any Light
		}
		@Instantiable
		public final class Cellar: Instantiable, @unchecked Sendable {
			public init(light: any Light) { self.light = light }
			@Instantiated public let light: any Light
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
			public init(atticBuilder: SendableInstantiator<Attic>, cellarBuilder: SendableInstantiator<Cellar>) { self.atticBuilder = atticBuilder; self.cellarBuilder = cellarBuilder }
			@Instantiated public let atticBuilder: SendableInstantiator<Attic>
			@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>
		}

		// module: Feature package: featurepackage
		import Kit
		import SafeDI
		public protocol Shading: AnyObject, Sendable {}
		@Instantiable(fulfillingAdditionalTypes: [(any Light).self])
		public final class Lamp: Instantiable, Light, @unchecked Sendable {
			public init(hallBuilder: SendableInstantiator<Hall>, shade: any Shading, loftBuilder: SendableInstantiator<Loft>) { self.hallBuilder = hallBuilder; self.shade = shade; self.loftBuilder = loftBuilder }
			@Instantiated public let hallBuilder: SendableInstantiator<Hall>
			@Instantiated public let shade: any Shading
			@Instantiated public let loftBuilder: SendableInstantiator<Loft>
		}
		@Instantiable
		public final class Loft: Instantiable, @unchecked Sendable {
			public init(lock: Lock, hallBuilder: Instantiator<Hall>) { self.lock = lock; self.hallBuilder = hallBuilder }
			@Instantiated public let lock: Lock
			@Instantiated public let hallBuilder: Instantiator<Hall>
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
			public init(house: House) { self.house = house }
			@Instantiated public let house: House
		}
		@Instantiable(generateDependencyTree: true)
		public final class Shop: Instantiable, @unchecked Sendable {
			public init(houseBuilder: SendableInstantiator<House>) { self.houseBuilder = houseBuilder }
			@Instantiated public let houseBuilder: SendableInstantiator<House>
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
