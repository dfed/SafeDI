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

/// A library’s loop goes on past another library whose place it fills. A type of the loop leads to the app’s place with a plain
/// builder and with a `Sendable` one, and what a thread-safe function builds reads the one of its own round.
struct SafeDIToolLibraryLoopThroughOwnSendableLevelTests: ~Copyable {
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

	/// Where `Shop` opens its `Hall` with a plain builder and the `Lamp` opens the next one before it holds the shade, no level of
	/// the lamp leads on to that `Hall`. It is handed the one that `Shop` was, which knows of no `Attic`, so the shade beneath the
	/// next `Cellar` would get `nil`, or the lock of `Root`, in place of the lock of the `Attic` around it.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenPlainBuildersOpenTheHallBeforeTheShade(lockType: String, reversed: Bool) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Shade` receives `lock: \(lockType)`, which `Attic` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Shading` in module `Feature` or a module it lists among its SafeDI dependencies.
			\(fixtures["Kit"]!["Kit.swift"]):\(reversed ? 16 : 15):2: note: `Attic` declares `lock: Lock` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(lockType: lockType, hallOfShop: "hallBuilder: Instantiator<Hall>", opensHallBeforeShade: true).modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A type of the loop reads the level of its own round where it stands in a thread-safe function too, though `Shop` was handed a
	/// `Sendable` one for it: the `Hall` inside a `Lamp` hands the shade beneath the next `Cellar` the lock of the `Attic` around it.
	///
	/// As with SafeDI 2.4.6, the house’s `atticBuilder` keeps the root’s lock alive, which one module’s doesn’t.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenShopHoldsTheHall(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType), judgesRetention: lockType == "Lock?", reversed: reversed)
	}

	/// The same where the `Hall` opens its `House` with a builder.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenTheHallOpensItsHouseWithABuilder(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, houseOfHall: "houseBuilder: Instantiator<House>"), reversed: reversed)
	}

	/// The same with a `Sendable` builder of the `Hall` further in, in a `Wing` beside it. The house’s `atticBuilder` keeps the root’s
	/// lock here too.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenAWingOpensTheHallWithASendableBuilder(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, hasWing: true), judgesRetention: lockType == "Lock?", reversed: reversed)
	}

	/// The same where `Shop` enters the loop at the `House` with a plain builder, and at the `Hall` with a `Sendable` one.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenShopOpensTheHouseBesideTheHall(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, hallOfShop: "hallBuilder: SendableInstantiator<Hall>", opensHallBeforeShade: true, shopOpensHouse: true), reversed: reversed)
	}

	/// A `Hall` that `Shop` opens with a `Sendable` builder is built in a thread-safe function, which is handed the level of the
	/// `Lamp` around it.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenShopOpensTheHallWithASendableBuilder(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, hallOfShop: "hallBuilder: SendableInstantiator<Hall>", opensHallBeforeShade: true), reversed: reversed)
	}

	/// What the error advises: `Feature` declares the shade itself.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenTheLibraryOfTheLampDeclaresTheShade(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, declaresShadeInFeature: true, hallOfShop: "hallBuilder: Instantiator<Hall>", opensHallBeforeShade: true), reversed: reversed)
	}

	/// Without a thread-safe function in the loop, every `Hall` is handed the level of the `Lamp` around it.
	@Test(arguments: ["Lock", "Lock?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryShadeTheLockAroundIt_whenHouseOpensItsRoomsWithPlainBuilders(lockType: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(lockType: lockType, roomBuilder: "Instantiator"), reversed: reversed)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, judgesRetention: Bool = true, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops, judgesRetention: judgesRetention, filesToDelete: &files)
	}

	/// `House` of `Kit` opens an `Attic`, which makes a lock, and a `Cellar`, which makes none. Both hold a shelf with a light. `Lamp`
	/// of `Feature` is that light, holds the app’s shade and opens a `Hall` with another `House`.
	private static func app(lockType: String, roomBuilder: String = "SendableInstantiator", declaresShadeInFeature: Bool = false, hallOfShop: String = "hall: Hall", opensHallBeforeShade: Bool = false, houseOfHall: String = "house: House", hasWing: Bool = false, shopOpensHouse: Bool = false) -> LibraryOwnTreeApp {
		let shadeAndHall = ["@Instantiated public let shade: any Shading", "@Instantiated public let hallBuilder: Instantiator<Hall>"]
		let shelf = "@Instantiated public let shelf: Shelf"
		let lock = "@Instantiated public let lock: Lock"
		let shade = type("Shade", arguments: "fulfillingAdditionalTypes: [Shading.self]", conformance: "Shading", [lockType == "Lock" ? "@Received public let lock: Lock" : "@Received(onlyIfAvailable: true) public let lock: Lock?"])
		return LibraryOwnTreeApp(name: "loop-through-own-sendable-level", text: """
		// module: Kit package: Kit
		public protocol Light: AnyObject, Sendable {}
		\(type("Lock", []))
		\(type("Shelf", ["@Instantiated public let light: any Light"]))
		\(type("Attic", [lock, shelf]))
		\(type("Cellar", [shelf]))
		\(type("House", arguments: "generateDependencyTree: true", ["@Instantiated public let atticBuilder: \(roomBuilder)<Attic>", "@Instantiated public let cellarBuilder: \(roomBuilder)<Cellar>"]))
		// module: Feature package: Feature
		import Kit
		public protocol Shading: AnyObject, Sendable {}
		\(declaresShadeInFeature ? shade + "\n" : "")\(type("Lamp", arguments: "fulfillingAdditionalTypes: [Light.self]", conformance: "Light", opensHallBeforeShade ? shadeAndHall.reversed() : shadeAndHall))
		\(type("Hall", ["@Instantiated public let \(houseOfHall)"]))
		\(hasWing ? type("Wing", ["@Instantiated public let hallBuilder: SendableInstantiator<Hall>"]) + "\n" : "")\(type("Shop", arguments: "generateDependencyTree: true", (shopOpensHouse ? ["@Instantiated public let houseBuilder: Instantiator<House>"] : []) + ["@Instantiated public let \(hallOfShop)"] + (hasWing ? ["@Instantiated public let wing: Wing"] : [])))
		// module: App package: App
		import Feature
		import Kit
		\(declaresShadeInFeature ? "" : shade + "\n")\(type("Root", arguments: "isRoot: true", (lockType == "Lock" ? [lock] : []) + ["@Instantiated public let shop: Shop"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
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
