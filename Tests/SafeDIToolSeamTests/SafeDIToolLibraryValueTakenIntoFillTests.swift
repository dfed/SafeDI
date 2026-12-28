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

/// A value that a library type’s call of another library type takes along into a `@Sendable` function of that type. `House`
/// builds its `Attic` and its `Cellar` in such functions, each with a `Shelf` whose light another library’s `Lamp` is. The lamp
/// opens a `Hall` that holds a house again, so the shade of a lamp in a later cellar reads the lock bound around that house’s
/// call: the hall’s, or that of the attic further out.
struct SafeDIToolLibraryValueTakenIntoFillTests: ~Copyable {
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

	/// SafeDI once refused these apps for the cellar’s function, which the hall’s lock is declared outside of.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(receive: "@Received(onlyIfAvailable: true) public let lock: Lock?", rounds: "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall"),
		(receive: "@Received public let lock: Lock", rounds: "attic, attic, attic, hall, hall, attic, hall, root, attic, attic, hall, hall, attic, hall"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheHallsLock_whenTheHallsCallOfTheHouseTakesItIntoTheCellar(app: (receive: String, rounds: String), isCellarOpenedFirst: Bool) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				hall: ["@Instantiated public let lock: Lock", "@Instantiated public let house: House"],
				hallBuilder: "SendableInstantiator<Hall>",
				receive: app.receive,
				isCellarOpenedFirst: isCellarOpenedFirst,
			),
			lockOfHall: "hall.lock",
		)

		#expect(printed == app.rounds + "\n")
	}

	/// The hall makes no lock, so the house’s call takes along that of the attic around the lamp. SafeDI once refused these apps too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(receive: "@Received(onlyIfAvailable: true) public let lock: Lock?", rounds: "attic, attic, attic, attic, attic, attic, attic, none, attic, attic, attic, none, attic, none"),
		(receive: "@Received public let lock: Lock", rounds: "attic, attic, attic, attic, attic, attic, attic, root, attic, attic, attic, root, attic, root"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheLockOfTheAtticAround_whenTheLampsPlainHallTakesItIntoTheCellar(app: (receive: String, rounds: String)) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				hall: ["@Instantiated public let house: House"],
				hallBuilder: "Instantiator<Hall>",
				receive: app.receive,
				isCellarOpenedFirst: false,
			),
			lockOfHall: nil,
		)

		#expect(printed == app.rounds + "\n")
	}

	/// A lock, or what a `@Sendable` function can capture and make one with, is taken along by the house’s call.
	@Test(arguments: ["Lock", "SendableInstantiator<Lock>", "SendableErasedInstantiator<(), any Sendable>", "SendableLazilyInstantiated<Lock>"], [false, true])
	mutating func generate_acceptsTheApp_whenTheHallsLockCanBeTakenIntoTheCellar(lock: String, isLockRequired: Bool) async throws {
		let attribute = lock.contains("Erased") ? "@Instantiated(fulfilledByType: \"Lock\")" : "@Instantiated"
		let message = try await diagnostics(of: Self.modules(
			lock: "\(attribute) public let lock: \(lock)",
			hall: ["\(attribute) public let lock: \(lock)", "@Instantiated public let house: House"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: isLockRequired ? "@Received public let lock: \(lock)" : "@Received(onlyIfAvailable: true) public let lock: \(lock)?",
			isCellarOpenedFirst: false,
		))

		#expect(message == nil)
	}

	/// A `@Sendable` function can’t capture a plain builder or a plain lazy wrapper, so the cellar’s function has none to hand on.
	@Test(arguments: ["Instantiator<Lock>", "LazilyInstantiated<Lock>"], [false, true])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenTheHallsWrapperIsNotSendable(lock: String, isCellarOpenedFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modules(
			lock: "@Instantiated public let lock: \(lock)",
			hall: ["@Instantiated public let lock: \(lock)", "@Instantiated public let house: House"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: \(lock)?",
			isCellarOpenedFirst: isCellarOpenedFirst,
		))

		#expect(message == Self.refusalOfAtticsLock.replacingOccurrences(of: "`lock: Lock?`", with: "`lock: \(lock)?`"))
	}

	/// The house’s call can’t take along a lock that the hall makes after it.
	@Test
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenTheHallMakesItsLockAfterTheHouse() async throws {
		let message = try await diagnostics(of: Self.modules(
			hall: ["@Instantiated public let house: House", "@Instantiated public let lock: Lock"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: false,
		))

		#expect(message == Self.refusalOfAtticsLock)
	}

	/// The shop builds a hall too, outside every lamp, so the hall’s call of the house closes no loop on that way. A lamp’s hall
	/// runs the same code, which reads the level made outside, without the attic’s lock.
	@Test(arguments: ["@Instantiated public let hall: Hall", "@Instantiated public let hallBuilder: Instantiator<Hall>"])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenTheShopBuildsAHallToo(shop: String) async throws {
		let message = try await diagnostics(of: Self.modules(
			shop: shop,
			hall: ["@Instantiated public let house: House"],
			hallBuilder: "Instantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: false,
		))

		#expect(message == Self.refusalOfAtticsLock)
	}

	/// A `@Sendable` function of the lamp’s own library stands between the lock and the house’s call, and captures no lock.
	@Test
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenOnlyTheAtticAroundTheHallMakesTheLock() async throws {
		let message = try await diagnostics(of: Self.modules(
			hall: ["@Instantiated public let house: House"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: false,
		))

		#expect(message == Self.refusalOfAtticsLock)
	}

	/// No library type is called again beneath its own fill, so no call is handed a level: the lamp is a library type that fills
	/// the house’s place itself.
	@Test
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenNoCallClosesLoop() async throws {
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, isRoot: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				type("House", ["@Instantiated(fulfilledByType: \"Lamp\") public let light: any Light"], isSeam: true),
			]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
				"public protocol Glow: AnyObject, Sendable {}",
				type("Lock", []),
				type("Lamp", ["@Instantiated(fulfilledByType: \"Glower\") public let glowBuilder: SendableErasedInstantiator<(), any Glow>"], isSeam: true, conformances: ", Light"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Tint: AnyObject, Sendable {}",
				type("Glower", ["@Instantiated(fulfilledByType: \"Shade\") public let tint: any Tint"], conformances: ", Glow"),
				type("Shop", ["@Instantiated public let lock: Lock", "@Instantiated public let house: House"], isSeam: true),
			].map { "import Feature\nimport Middle\n\n" + $0 }, dependencies: ["Feature", "Middle"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				type("Shade", ["@Received(onlyIfAvailable: true) public let lock: Lock?"], conformances: ", Tint"),
				type("Root", ["@Instantiated public let shop: Shop"], isRoot: true),
			].map { "import Feature\nimport Middle\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Middle", "Store"]),
		]

		let message = try await diagnostics(of: modules)

		#expect(message == "`Shade` receives `lock: Lock?`, which `Shop` declares outside the `@Sendable` function that builds `glowBuilder: SendableErasedInstantiator<(), any Glow>`, and SafeDI hands the builder for `Glower`’s `tint: any Tint` (`tint` of `shade_TintSendableBuilder`) only what that function binds. Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Shade` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// The lamps of N separate houses read the same two locks each. The search reads what each house’s own part of the tree
	/// holds, 116 steps for each, and walks for no house, since nothing in a loop binds one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesTakenIntoFillsInProportionToTheHouses_whenTheLocksStay() async throws {
		let work = try await stepsFindingValues(ofSizes: [(houses: 2, locks: 2), (houses: 4, locks: 2), (houses: 8, locks: 2)])

		#expect(work == [168, 400, 864])
	}

	/// The lamps of two houses read N locks each. Every lock is looked for on the few edges that lead to those lamps, 20 steps
	/// for each, and not among the other locks.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesTakenIntoFillsInProportionToTheLocks_whenTheHousesStay() async throws {
		let work = try await stepsFindingValues(ofSizes: [(houses: 2, locks: 2), (houses: 2, locks: 4), (houses: 2, locks: 8)])

		#expect(work == [168, 208, 288])
	}

	// MARK: Private

	private static let refusalOfAtticsLock = "`Shade` receives `lock: Lock?`, which `Attic` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shade_ShadingSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Shade` in module `Store` or a module it lists among its SafeDI dependencies."

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFindingValues(ofSizes sizes: [(houses: Int, locks: Int)]) async throws -> [Int] {
		var work = [Int]()
		for size in sizes {
			let modules = Self.modules(houseCount: size.houses, lockCount: size.locks)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			work.append(totals.recorded.filter { $0.step == .findingValuesTakenIntoFills }.reduce(0) { $0 + $1.elementCount })
		}
		return work
	}

	private mutating func diagnostics(of modules: [ModuleFixture]) async throws -> String? {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return nil
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").compactMap { line in
				line.range(of: ": error: ").map { String(line[$0.upperBound...]) }
			}.joined(separator: "\n")
		}
	}

	/// Whose lock each shade holds, the attic’s before the cellar’s of each house, over three rounds: `other` for one that isn’t the
	/// nearest that a walk from the root met.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func printedRounds(of modules: [ModuleFixture], lockOfHall: String?) async throws -> String? {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let nearest = lockOfHall.map { "(\($0), \"hall\")" } ?? "nearest"
		return try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var rounds = [String]()
		    func visit(_ house: House, _ outer: (lock: Lock?, name: String), _ roundsLeft: Int) {
		        let attic = house.atticBuilder.instantiate()
		        let shelves: [(Shelf, (lock: Lock?, name: String))] = [(attic.shelf, (attic.lock, "attic")), (house.cellarBuilder.instantiate().shelf, outer)]
		        for (shelf, nearest) in shelves {
		            guard let lamp = shelf.light as? Lamp, let shade = lamp.shade as? Shade else { return }
		            rounds.append(shade.lock === nearest.lock ? nearest.name : "other")
		            guard roundsLeft > 0 else { continue }
		            let hall = lamp.hallBuilder.instantiate()
		            visit(hall.house, \(nearest), roundsLeft - 1)
		        }
		    }
		    let root = Root()
		    let children = Mirror(reflecting: root).children
		    let lock = children.compactMap { $0.value as? Lock }.first
		    visit(root.shop.house, (lock, lock == nil ? "none" : "root"), 2)
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)
	}

	private static func modules(shop: String = "@Instantiated public let house: House", lock: String = "@Instantiated public let lock: Lock", hall: [String], hallBuilder: String, receive: String, isCellarOpenedFirst: Bool) -> [ModuleFixture] {
		let builders = ["@Instantiated public let atticBuilder: SendableInstantiator<Attic>", "@Instantiated public let cellarBuilder: SendableInstantiator<Cellar>"]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Lamp\") public let light: any Light"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Attic", isFinalClass: true, declarations: [lock, "@Instantiated public let shelf: Shelf"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Cellar", isFinalClass: true, declarations: ["@Instantiated public let shelf: Shelf"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: isCellarOpenedFirst ? builders.reversed() : builders, conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: AnyObject, Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Shade\") public let shade: any Shading", "@Instantiated public let hallBuilder: \(hallBuilder)"], conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: hall, conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: [shop], conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (receive.contains("onlyIfAvailable") ? [] : [lock]) + ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
	}

	private static func modules(houseCount: Int, lockCount: Int) -> [ModuleFixture] {
		let locks = (0..<lockCount).map { "@Instantiated public let lock\($0): Lock\($0)" }
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		var feature = (0..<lockCount).map { type("Lock\($0)", []) }
		var store = [type("Shop", (0..<houseCount).map { "@Instantiated public let house\($0): House\($0)" }, isSeam: true)]
		for house in 0..<houseCount {
			feature += [
				"public protocol Light\(house): AnyObject, Sendable {}",
				type("Shelf\(house)", ["@Instantiated(fulfilledByType: \"Lamp\(house)\") public let light: any Light\(house)"]),
				type("Attic\(house)", locks + ["@Instantiated public let shelf: Shelf\(house)"]),
				type("Cellar\(house)", ["@Instantiated public let shelf: Shelf\(house)"]),
				type("House\(house)", ["@Instantiated public let atticBuilder: SendableInstantiator<Attic\(house)>", "@Instantiated public let cellarBuilder: SendableInstantiator<Cellar\(house)>"], isSeam: true),
			]
			store += [
				"public protocol Shading\(house): AnyObject, Sendable {}",
				type("Lamp\(house)", ["@Instantiated(fulfilledByType: \"Shade\(house)\") public let shade: any Shading\(house)", "@Instantiated public let hallBuilder: SendableInstantiator<Hall\(house)>"], conformances: ", Light\(house)"),
				type("Hall\(house)", locks + ["@Instantiated public let house: House\(house)"]),
			]
		}
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: store.map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}
}
