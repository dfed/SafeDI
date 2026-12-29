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

/// `House` of `Kit` makes a lock on only one of the ways to its light, or its caller makes one that a loop comes past. `Lamp` of
/// `Feature` is that light and leads to the app’s shade, which receives the lock around it.
struct SafeDIToolLibraryValueMadeOnSomeWaysTests: ~Copyable {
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

	/// The shade beneath the next `Cellar` would get the lock of `Root` in place of the lock of the `Attic` around it.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	mutating func generate_throwsValueDeclaredInLoop_whenOneOfTwoPlainWaysMakesTheLock(lockType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Shade` receives `lock: \(lockType)`, which `Attic` declares between where `Shop` instantiates `hallBuilder: Instantiator<Hall>` and where `House` instantiates it again. Inline, the `Hall` built again receives `Attic`’s `lock`, but SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(reversed ? 15 : 16):2: note: `Attic` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.plainWays, lockType: lockType).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The `Cellar` that the `Loft` leads to is built in a `@Sendable` function, which is handed the level of its own round. The
	/// `Loft` makes that level, so it knows of the lock.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenTheLoftMakesTheLockBeforeASendableWay(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(.loft, lockType: lockType), reversed: reversed)
	}

	/// The `Lamp` also opens a `House` in a `@Sendable` function, whose level knows of no `Hall` further out.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	mutating func generate_throwsValueDeclaredInLoop_whenTheHallMakesTheLockBeforeASendableWay(lockType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Shade` receives `lock: \(lockType)`, which `Hall` declares between where `Cellar` instantiates `light: any Light` and where `House` instantiates it again. Inline, the `Lamp` built again receives `Hall`’s `lock`, but SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) the same values at every level of that cycle. Declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Feature.swift"]):\(reversed ? 14 : 13):2: note: `Hall` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.hall, lockType: lockType).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The lock of the `Cellar` hides nothing from the `Attic`, whose shade receives the lock that `Shop` makes outside the
	/// `@Sendable` function.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenOneOfTwoWaysInsideMakesTheLockAgain(lockType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Shade` receives `lock: \(lockType)`, which `Shop` declares outside the `@Sendable` function that builds `houseBuilder: SendableInstantiator<House>`, and SafeDI hands the builder for `Box`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Feature"]!["Feature.swift"]):\(reversed ? 17 : 16):2: note: `Shop` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(.outsideSendableFunction, lockType: lockType).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// What each of the errors advises: `Feature` declares the shade itself.
	@Test(arguments: Shape.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenTheLibraryOfTheLampDeclaresTheShade(shape: Shape, reversed: Bool) async throws {
		for lockType in ["Lock", "Lock?"] {
			try await compareWithOneModule(Self.app(shape, lockType: lockType, declaresShadeInFeature: true), reversed: reversed)
		}
	}

	/// What the error for the lock outside the `@Sendable` function advises first: `Shop` receives the lock.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenShopReceivesTheLock(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(.outsideSendableFunction, lockType: lockType, shopReceivesLock: true), reversed: reversed)
	}

	/// Where `Kit` makes the lock on every way to the light, no shade misses the lock around it.
	@Test(arguments: Shape.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenEveryWayMakesTheLock(shape: Shape, reversed: Bool) async throws {
		for lockType in ["Lock", "Lock?"] {
			try await compareWithOneModule(Self.app(shape, lockType: lockType, makesLockOnEveryWay: true), reversed: reversed)
		}
	}

	/// Each `Loft` of the loop makes a lock of its own, and the level of the `Cellar` behind them all is made anew. What they bind is
	/// read once for each type that the loop comes back to.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsWhatTheLoopBindsOnceForEachOfItsTypes_whenEveryLoftMakesALock() async throws {
		var steps = [[Int]]()
		for (loftCount, placeCount) in [(4, 4), (8, 4), (4, 8), (8, 8), (16, 16)] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Self.lofts(loftCount, places: placeCount), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append([GenerationWork.Step.findingValuesMadeAnew, .findingValuesOfLaterRounds].map { step in
				work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
			})
		}
		// Twice the lofts and the places take less than two and a half times the steps.
		#expect(steps == [[610, 374], [802, 614], [1_058, 538], [1_250, 778], [2_914, 1_874]])
	}

	// MARK: Shape

	/// Which type makes a lock, and how the loop or the `@Sendable` function comes past it.
	enum Shape: CaseIterable {
		/// `Attic` makes the lock and `Cellar` doesn’t. All builders are plain.
		case plainWays
		/// `Loft`, which `Lamp` opens, makes the lock and leads to the next `House`.
		case loft
		/// `Hall`, which `Lamp` opens, makes the lock. `Lamp` also opens a `House` without it.
		case hall
		/// `Shop` makes the lock and opens a `House` in a `@Sendable` function, whose `Cellar` makes it again.
		case outsideSendableFunction
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, filesToDelete: &files)
	}

	private static func app(_ shape: Shape, lockType: String, declaresShadeInFeature: Bool = false, shopReceivesLock: Bool = false, makesLockOnEveryWay: Bool = false) -> LibraryOwnTreeApp {
		let light = "@Instantiated public let light: any Light"
		let shelf = "@Instantiated public let shelf: Shelf"
		let lock = "@Instantiated public let lock: Lock"
		let shadeProperty = "@Instantiated public let shade: any Shading"
		let house = "@Instantiated public let house: House"
		let hallBuilder = "@Instantiated public let hallBuilder: Instantiator<Hall>"
		let lockOnEveryWay = makesLockOnEveryWay ? [lock] : []
		let twoWays = "@Instantiated public let atticBuilder: Instantiator<Attic>"
		let (kit, feature): ([String], [String]) = switch shape {
		case .plainWays:
			([
				type("Shelf", [light]),
				type("Attic", [shelf, lock]),
				type("Cellar", [shelf] + lockOnEveryWay),
				type("House", arguments: "generateDependencyTree: true", [twoWays, "@Instantiated public let cellarBuilder: Instantiator<Cellar>"]),
			], [
				lamp([hallBuilder, shadeProperty]),
				type("Hall", [house]),
				type("Shop", arguments: "generateDependencyTree: true", [hallBuilder]),
			])
		case .loft:
			([
				type("Cellar", [light] + lockOnEveryWay),
				type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>"]),
			], [
				lamp([shadeProperty, "@Instantiated public let loftBuilder: Instantiator<Loft>"]),
				type("Loft", [lock, hallBuilder]),
				type("Hall", [house]),
				type("Shop", arguments: "generateDependencyTree: true", [house, hallBuilder]),
			])
		case .hall:
			([
				type("Cellar", [light] + lockOnEveryWay),
				type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let cellarBuilder: Instantiator<Cellar>"]),
			], [
				lamp([shadeProperty, "@Instantiated public let houseBuilder: SendableInstantiator<House>", hallBuilder]),
				type("Hall", [lock, house]),
				type("Shop", arguments: "generateDependencyTree: true", [house]),
			])
		case .outsideSendableFunction:
			([
				type("Shelf", [light]),
				type("Attic", [shelf] + lockOnEveryWay),
				type("Cellar", [shelf, lock]),
				type("House", arguments: "generateDependencyTree: true", [twoWays, "@Instantiated public let cellarBuilder: Instantiator<Cellar>"]),
			], [
				lamp(["@Instantiated public let box: Box"]),
				type("Box", [shadeProperty]),
				type("Shop", arguments: "generateDependencyTree: true", [shopReceivesLock ? "@Received public let lock: Lock" : lock, "@Instantiated public let houseBuilder: SendableInstantiator<House>"]),
			])
		}
		let shade = type("Shade", arguments: "fulfillingAdditionalTypes: [Shading.self]", conformance: "Shading", [lockType == "Lock" ? "@Received public let lock: Lock" : "@Received(onlyIfAvailable: true) public let lock: Lock?"])
		return LibraryOwnTreeApp(name: "value-made-on-some-ways", text: """
		// module: Kit package: Kit
		public protocol Light: AnyObject, Sendable {}
		\(([type("Lock", [])] + kit).joined(separator: "\n"))
		// module: Feature package: Feature
		import Kit
		public protocol Shading: AnyObject, Sendable {}
		\(((declaresShadeInFeature ? [shade] : []) + feature).joined(separator: "\n"))
		// module: App package: App
		import Feature
		import Kit
		\(declaresShadeInFeature ? "" : shade + "\n")\(type("Root", arguments: "isRoot: true", (lockType == "Lock" || shopReceivesLock ? [lock] : []) + ["@Instantiated public let shop: Shop"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `loftCount` types that each make a lock and open the next, the last of which leads to the next `House`, with `placeCount` types
	/// beneath `Lamp` that each leave a shade open.
	private static func lofts(_ loftCount: Int, places placeCount: Int) -> [ModuleFixture] {
		let kit = (0..<loftCount).map { type("Lock\($0)", []) } + [
			type("Cellar", ["@Instantiated public let light: any Light"]),
			type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>"]),
		]
		let lofts = (0..<loftCount).map { index in
			type("Loft\(index)", ["@Instantiated public let lock\(index): Lock\(index)", index + 1 < loftCount ? "@Instantiated public let loftBuilder: Instantiator<Loft\(index + 1)>" : "@Instantiated public let house: House"])
		}
		let boxes = (0..<placeCount).map { type("Box\($0)", ["@Instantiated public let shade\($0): any Shading"]) }
		let feature = [
			lamp((0..<placeCount).map { "@Instantiated public let box\($0): Box\($0)" } + ["@Instantiated public let loftBuilder: Instantiator<Loft0>"]),
			type("Shop", arguments: "generateDependencyTree: true", ["@Instantiated public let house: House"]),
		]
		return LibraryOwnTreeApp(name: "value-made-on-some-ways", text: """
		// module: Kit package: Kit
		public protocol Light: AnyObject, Sendable {}
		\(kit.joined(separator: "\n"))
		// module: Feature package: Feature
		import Kit
		public protocol Shading: AnyObject, Sendable {}
		\((feature + lofts + boxes).joined(separator: "\n"))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil).modules(reversed: false)
	}

	private static func lamp(_ declarations: [String]) -> String {
		type("Lamp", arguments: "fulfillingAdditionalTypes: [Light.self]", conformance: "Light", declarations)
	}
}

/// The declaration of a class whose initializer takes `declarations`.
private func type(_ name: String, arguments: String = "", conformance: String? = nil, _ declarations: [String]) -> String {
	let properties = declarations.map { $0.components(separatedBy: " let ")[1].components(separatedBy: ": ") }
	return """
	@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
	public final class \(name): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		public init(\(properties.map { "\($0[0]): \($0[1])" }.joined(separator: ", "))) { \(properties.map { "self.\($0[0]) = \($0[0])" }.joined(separator: "; ")) }
	\(declarations.map { "\t\($0)" }.joined(separator: "\n"))
	}
	"""
}
