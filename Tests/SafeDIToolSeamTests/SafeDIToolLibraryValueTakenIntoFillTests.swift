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

	/// SafeDI once refused these apps for the cellar’s function, which the hall’s lock is declared outside of. A hall that declares its
	/// lock last makes it first all the same, since the house’s call takes along only what is bound before it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(receive: "@Received(onlyIfAvailable: true) public let lock: Lock?", rounds: "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall"),
		(receive: "@Received public let lock: Lock", rounds: "attic, attic, attic, hall, hall, attic, hall, root, attic, attic, hall, hall, attic, hall"),
	], [
		(isCellarOpenedFirst: false, isHallsLockLast: false),
		(isCellarOpenedFirst: false, isHallsLockLast: true),
		(isCellarOpenedFirst: true, isHallsLockLast: false),
		(isCellarOpenedFirst: true, isHallsLockLast: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheHallsLock_whenTheHallsCallOfTheHouseTakesItIntoTheCellar(app: (receive: String, rounds: String), order: (isCellarOpenedFirst: Bool, isHallsLockLast: Bool)) async throws {
		let hall = ["@Instantiated public let lock: Lock", "@Instantiated public let house: House"]
		let printed = try await printedRounds(
			of: Self.modules(
				hall: order.isHallsLockLast ? hall.reversed() : hall,
				hallBuilder: "SendableInstantiator<Hall>",
				receive: app.receive,
				isCellarOpenedFirst: order.isCellarOpenedFirst,
			),
			lockOfHall: "hall.lock",
		)

		#expect(printed == app.rounds + "\n")
	}

	/// The hall holds the house in a porch, by value or behind a builder, and makes its lock before the porch in either order.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(porch: "@Instantiated public let porch: Porch", house: "hall.porch.house"),
		(porch: "@Instantiated public let porchBuilder: Instantiator<Porch>", house: "hall.porchBuilder.instantiate().house"),
	], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheHallsLock_whenThePorchThatTheHallHoldsCallsTheHouse(form: (porch: String, house: String), isHallsLockLast: Bool) async throws {
		let hall = ["@Instantiated public let lock: Lock", form.porch]
		let printed = try await printedRounds(
			of: Self.modules(
				hall: isHallsLockLast ? hall.reversed() : hall,
				porch: ["@Instantiated public let house: House"],
				hallBuilder: "SendableInstantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
				isCellarOpenedFirst: false,
			),
			lockOfHall: "hall.lock",
			houseOfHall: form.house,
		)

		#expect(printed == "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall\n")
	}

	/// The attic’s lazy lock stays in the function that makes it, and the hall’s plain one goes along: what a call can take depends on
	/// each declaration.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheHallsLock_whenTheAtticMakesItsLockLazily(isHallsLockLast: Bool) async throws {
		let hall = ["@Instantiated public let lock: Lock", "@Instantiated public let house: House"]
		let printed = try await printedRounds(
			of: Self.modules(
				lock: "@Instantiated public let lock: LazilyInstantiated<Lock>",
				hall: isHallsLockLast ? hall.reversed() : hall,
				hallBuilder: "SendableInstantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
				isCellarOpenedFirst: false,
			),
			lockOfAttic: "attic.lock.instance",
			lockOfHall: "hall.lock",
		)

		#expect(printed == "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall\n")
	}

	/// The other way round: no `@Sendable` function can capture the hall’s lazy lock, so the shade of a later cellar would miss it.
	@Test(arguments: [false, true])
	mutating func generate_throwsWrapperNoSendableFunctionCaptures_whenOnlyTheHallMakesItsLockLazily(isHallsLockLast: Bool) async throws {
		let hall = ["@Instantiated public let lock: LazilyInstantiated<Lock>", "@Instantiated public let house: House"]
		let message = try await diagnostics(of: Self.modules(
			hall: isHallsLockLast ? hall.reversed() : hall,
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: false,
		))

		#expect(message == "@Received property `lock: Lock?` cannot be received inside a `@Sendable` function in chain: Root -> Shop -> Shade. `Shop`’s tree builds `shade: any Shading` on `Lamp` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `lock: LazilyInstantiated<Lock>` on `Hall`, because `LazilyInstantiated<Lock>` is not `Sendable`. Declare `lock` on `Hall` as `SendableLazilyInstantiated<Lock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Lock`, to be `Sendable`.")
	}

	/// `Hall` declares its lock after its house, and builds them so in a plain loop and where no place is left to the app. Where one
	/// stands beneath a `@Sendable` function on the loop, the lock is made first, since that function captures only what stands
	/// before the house’s call.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(hallBuilder: "Instantiator<Hall>", isShadeLeftToApp: true, created: "house, lock, hall"),
		(hallBuilder: "SendableInstantiator<Hall>", isShadeLeftToApp: false, created: "house, lock, hall"),
		(hallBuilder: "SendableInstantiator<Hall>", isShadeLeftToApp: true, created: "lock, house, hall"),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_makesTheHallsLockBeforeItsHouse_onlyWhenPlaceStandsBeneathSendableFunctionOnTheLoop(app: (hallBuilder: String, isShadeLeftToApp: Bool, created: String)) async throws {
		func type(_ name: String, _ properties: [(label: String, type: String)], macro: String = "@Instantiable", conformances: String = "", prints: Bool = false) -> String {
			"""
			\(macro)
			public final class \(name): Instantiable\(conformances), @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(prints ? "        print(\"\(name.lowercased())\", terminator: \", \")\n" : "")    }

			\(properties.map { "    @Instantiated public let \($0.label): \($0.type)\n" }.joined())}
			"""
		}
		let seam = "@Instantiable(generateDependencyTree: true)"
		let shade = type("Shade", [], macro: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])", conformances: ", Shading")
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				type("House", [("light", "any Light")], macro: seam, prints: true),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
				"public protocol Shading: AnyObject, Sendable {}",
				type("Lock", [], prints: true),
				type("Hall", [("house", "House"), ("lock", "Lock")], prints: true),
				type("Lamp", [("shade", "any Shading"), ("hallBuilder", app.hallBuilder)], macro: "@Instantiable(fulfillingAdditionalTypes: [(any Light).self])", conformances: ", Light"),
				type("Shop", [("house", "House")], macro: seam),
			] + (app.isShadeLeftToApp ? [] : [shade])).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ([
				type("Root", [("shop", "Shop")], macro: "@Instantiable(isRoot: true)"),
			] + (app.isShadeLeftToApp ? [shade] : [])).map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]

		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		_ = (Root().shop.house.light as! Lamp).hallBuilder.instantiate()
		""", filesToDelete: &filesToDelete)

		// The first house is the root’s.
		#expect(printed == "house, \(app.created), ")
	}

	/// The hall makes no lock, so the house’s call takes along that of the attic around the lamp. SafeDI once refused these apps too.
	/// Without a shelf the attic’s and the cellar’s place are two, and the lamp fills both.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		(receive: "@Received(onlyIfAvailable: true) public let lock: Lock?", rounds: "attic, attic, attic, attic, attic, attic, attic, none, attic, attic, attic, none, attic, none"),
		(receive: "@Received public let lock: Lock", rounds: "attic, attic, attic, attic, attic, attic, attic, root, attic, attic, attic, root, attic, root"),
	], [
		(isCellarOpenedFirst: false, hasShelf: true),
		(isCellarOpenedFirst: true, hasShelf: true),
		(isCellarOpenedFirst: false, hasShelf: false),
		(isCellarOpenedFirst: true, hasShelf: false),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheLockOfTheAtticAround_whenTheLampsPlainHallTakesItIntoTheCellar(app: (receive: String, rounds: String), house: (isCellarOpenedFirst: Bool, hasShelf: Bool)) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				hall: ["@Instantiated public let house: House"],
				hallBuilder: "Instantiator<Hall>",
				receive: app.receive,
				isCellarOpenedFirst: house.isCellarOpenedFirst,
				hasShelf: house.hasShelf,
			),
			lockOfHall: nil,
			hasShelf: house.hasShelf,
		)

		#expect(printed == app.rounds + "\n")
	}

	/// A `@Sendable` function captures a `Sendable` lazy wrapper, so the house’s call takes along the one that makes the hall’s lock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheHallsLazyLock_whenTheHousesCallTakesItIntoTheCellar(isHallsLockLast: Bool) async throws {
		let lock = "@Instantiated public let lock: SendableLazilyInstantiated<Lock>"
		let hall = [lock, "@Instantiated public let house: House"]
		let printed = try await printedRounds(
			of: Self.modules(
				lock: lock,
				hall: isHallsLockLast ? hall.reversed() : hall,
				hallBuilder: "SendableInstantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: SendableLazilyInstantiated<Lock>?",
				isCellarOpenedFirst: false,
			),
			lockOfAttic: "attic.lock.instance",
			lockOfHall: "hall.lock.instance",
			lockOfShade: "shade.lock?.instance",
		)

		#expect(printed == "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall\n")
	}

	/// The builder of the hall’s lock goes along where it’s `Sendable`. Each call of a builder makes another lock, so the shades of
	/// later cellars are asked only whether they have one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [
		"@Instantiated public let lock: SendableInstantiator<Lock>",
		"@Instantiated(fulfilledByType: \"Lock\") public let lock: SendableErasedInstantiator<(), any Sendable>",
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeABuilderOfTheLock_whenTheHousesCallTakesItIntoTheCellar(lock: String) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				lock: lock,
				hall: [lock, "@Instantiated public let house: House"],
				hallBuilder: "SendableInstantiator<Hall>",
				receive: lock.contains("Erased") ? "@Received(onlyIfAvailable: true) public let lock: SendableErasedInstantiator<(), any Sendable>?" : "@Received(onlyIfAvailable: true) public let lock: SendableInstantiator<Lock>?",
				isCellarOpenedFirst: false,
			),
			lockOfAttic: "root",
			lockOfHall: "root",
			lockOfShade: "(shade.lock == nil ? nil : root)",
		)

		#expect(printed == "attic, attic, attic, hall, hall, attic, hall, none, attic, attic, hall, hall, attic, hall\n")
	}

	/// A `@Sendable` function can’t capture a plain builder or a plain lazy wrapper, so the cellar’s function has none to hand on.
	@Test(arguments: [
		(lock: "Instantiator<Lock>", advice: "`SendableInstantiator<Lock>` to fix. `SendableInstantiator<Lock>` builds `Lock` in a `@Sendable` function, so what the tree of `Lock` receives from outside that function must be `Sendable` too."),
		(lock: "LazilyInstantiated<Lock>", advice: "`SendableLazilyInstantiated<Lock>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Lock`, to be `Sendable`."),
	], [false, true])
	mutating func generate_throwsWrapperNoSendableFunctionCaptures_whenTheHallsWrapperIsNotSendable(app: (lock: String, advice: String), isCellarOpenedFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modules(
			lock: "@Instantiated public let lock: \(app.lock)",
			hall: ["@Instantiated public let lock: \(app.lock)", "@Instantiated public let house: House"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: \(app.lock)?",
			isCellarOpenedFirst: isCellarOpenedFirst,
		))

		#expect(message == "@Received property `lock: \(app.lock)?` cannot be received inside a `@Sendable` function in chain: Root -> Shop -> Shade. `Shop`’s tree builds `shade: any Shading` on `Lamp` inside a `@Sendable` function, so the function SafeDI generates to fill its builder is `@Sendable` too, and it cannot capture `lock: \(app.lock)` on `Hall`, because `\(app.lock)` is not `Sendable`. Declare `lock` on `Attic` and `Hall`, and this property, as \(app.advice)")
	}

	/// The shop holds a hall, outside every lamp. A lamp’s hall runs the same code, and is handed the level that the lamp’s fill made
	/// with the attic’s lock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheLockOfTheAtticAround_whenTheShopHoldsAHall(isCellarOpenedFirst: Bool) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				shop: "@Instantiated public let hall: Hall",
				hall: ["@Instantiated public let house: House"],
				hallBuilder: "Instantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
				isCellarOpenedFirst: isCellarOpenedFirst,
			),
			lockOfHall: nil,
			houseOfShop: "hall.house",
		)

		#expect(printed == "attic, attic, attic, attic, attic, attic, attic, none, attic, attic, attic, none, attic, none\n")
	}

	/// The shop opens a hall too, outside every lamp, so the hall’s call of the house closes no loop on that way. A lamp’s hall
	/// runs the same code, which reads the level made outside, without the attic’s lock.
	@Test
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenTheShopOpensAHallToo() async throws {
		let message = try await diagnostics(of: Self.modules(
			shop: "@Instantiated public let hallBuilder: Instantiator<Hall>",
			hall: ["@Instantiated public let house: House"],
			hallBuilder: "Instantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: false,
		))

		#expect(message == Self.refusalOfAtticsLock)
	}

	/// A `@Sendable` function of the lamp’s own library stands between the lock and the house’s call, and captures no lock, so a lamp
	/// that a later cellar builds would miss the attic’s.
	@Test(arguments: [false, true])
	mutating func generate_throwsFieldOfReenteringPlace_whenOnlyTheAtticAroundTheHallMakesTheLock(isCellarOpenedFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modules(
			hall: ["@Instantiated public let house: House"],
			hallBuilder: "SendableInstantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			isCellarOpenedFirst: isCellarOpenedFirst,
		))

		#expect(message == "`Shade` receives `lock: Lock?`, which the builder for `Shelf`’s `light: any Light` (`light` of `lamp_LightSendableBuilder`) carries from `Attic`, and that builder’s fill instantiates `House` again (`house`). Inline, `Shade` would read `Attic`’s `lock` inside that `House`, but the call passes the builder on as module `Store` fills it, whose scope there does not carry `lock`, so `Shade` would get `nil` or another value. SafeDI hands the builder for `Shelf`’s `light: any Light` (`light` of `lamp_LightSendableBuilder`) only what a `@Sendable` function binds, so no value `House` receives reaches it: move the type that fulfills `Lamp`, and the types it instantiates, to module `Feature` or a module that `Feature` lists among its SafeDI dependencies.")
	}

	/// The cellar’s plain builder calls the function that is `@Sendable` for the attic alone, and that function can’t capture the
	/// lock of the attic around the hall. The error names the way on which the shelf’s lamp opens the house again.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueSendableFunctionCannotRead_whenPlainBuilderOpensTheCellar(isCellarOpenedFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modules(
			hall: ["@Instantiated public let house: House"],
			hallBuilder: "Instantiator<Hall>",
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			cellarBuilder: "Instantiator<Cellar>",
			isCellarOpenedFirst: isCellarOpenedFirst,
			hasShelf: true,
		))

		#expect(message == Self.refusalOfAtticsLockInItsCycle)
	}

	/// The cellar’s plain builder calls the function that is `@Sendable` for the attic alone, and that function is handed the lock of the
	/// attic around the hall. SafeDI once handed the cellar’s shade no lock.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheLockOfTheAtticAround_whenPlainBuilderOpensTheCellarWithoutShelf(isCellarOpenedFirst: Bool) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				hall: ["@Instantiated public let house: House"],
				hallBuilder: "Instantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
				cellarBuilder: "Instantiator<Cellar>",
				isCellarOpenedFirst: isCellarOpenedFirst,
				hasShelf: false,
			),
			lockOfHall: nil,
			hasShelf: false,
		)

		#expect(printed == "attic, attic, attic, attic, attic, attic, attic, none, attic, attic, attic, none, attic, none\n")
	}

	/// Follows the advice of the error above for a house with a shelf: the library’s module declares the `Shade`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles Swift only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsShadeTheLockOfTheAtticAround_whenTheShopsModuleDeclaresTheShade(isCellarOpenedFirst: Bool) async throws {
		let printed = try await printedRounds(
			of: Self.modules(
				hall: ["@Instantiated public let house: House"],
				hallBuilder: "Instantiator<Hall>",
				receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
				cellarBuilder: "Instantiator<Cellar>",
				isCellarOpenedFirst: isCellarOpenedFirst,
				isShadeOfTheShopsModule: true,
			),
			lockOfHall: nil,
		)

		#expect(printed == "attic, attic, attic, attic, attic, attic, attic, none, attic, attic, attic, none, attic, none\n")
	}

	/// The room’s place `hat` is a `Sendable` builder itself, so the level that its place `vent` reads is made inside that builder’s
	/// function, which reads nothing bound outside it. SafeDI once built these apps, and handed the vent of a room that a `CapFill`
	/// opens no rope, or the root’s.
	@Test(arguments: [("@Received(onlyIfAvailable: true)", "Rope?"), ("@Received", "Rope")], [false, true])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenPlaceThatTheCallFillsIsSendableBuilder(receive: (attribute: String, type: String), isCapFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modulesOfRoomsFilledByTheCall(hat: "hatBuilder: SendableErasedInstantiator<(), any Hat>", receive: receive, isCapFirst: isCapFirst))

		#expect(message == """
		`VentFill` receives `rope: \(receive.type)`, which `CapFill` declares outside the `@Sendable` function that builds `hatBuilder: SendableErasedInstantiator<(), any Hat>`, and SafeDI hands the builder for `HatFill`’s `vent: (any Vent)?` (`vent` of `ventFill_VentOptionalSendableBuilder`) only what that function binds. Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
		`VentFill` receives `rope: \(receive.type)`, which `CapFill` declares between the builder for `Room`’s `capBuilder: SendableErasedInstantiator<(), any Cap>` (`capBuilder` of `capFill_CapSendableBuilder`) and the call by which `CapFill` instantiates `Room` again (`roomBuilder`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `CapFill`’s values. SafeDI hands the builder for `Room`’s `hatBuilder: SendableErasedInstantiator<(), any Hat>` (`hatBuilder` of `hatFill_HatSendableBuilder`) only what a `@Sendable` function binds, so no value `Room` receives reaches it: move the type that fulfills `HatFill`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
		""")
	}

	/// The same rooms with a place that is made later, in a `@Sendable` function too.
	@Test(arguments: [false, true])
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenPlaceThatTheCallFillsIsLazyAndSendable(isCapFirst: Bool) async throws {
		let message = try await diagnostics(of: Self.modulesOfRoomsFilledByTheCall(hat: "hat: SendableLazilyInstantiated<any Hat>", receive: ("@Received(onlyIfAvailable: true)", "Rope?"), isCapFirst: isCapFirst))

		#expect(message == """
		`VentFill` receives `rope: Rope?`, which `CapFill` declares outside the `@Sendable` function that builds `hat: SendableLazilyInstantiated<any Hat>`, and SafeDI hands the builder for `HatFill`’s `vent: (any Vent)?` (`vent` of `ventFill_VentOptionalSendableBuilder`) only what that function binds. Move `VentFill` to module `Middle` or a module that `Middle` lists among its SafeDI dependencies.
		`VentFill` receives `rope: Rope?`, which `CapFill` declares between the builder for `Room`’s `capBuilder: SendableErasedInstantiator<(), any Cap>` (`capBuilder` of `capFill_CapSendableBuilder`) and the call by which `CapFill` instantiates `Room` again (`roomBuilder`), but that call passes the builder on as module `Middle` fills it, which cannot hand it `CapFill`’s values. SafeDI hands the builder for `Room`’s `hat: SendableLazilyInstantiated<any Hat>` (`hat` of `hatFill_HatSendableBuilder`) only what a `@Sendable` function binds, so no value `Room` receives reaches it: move the type that fulfills `HatFill`, and the types it instantiates, to module `Kit` or a module that `Kit` lists among its SafeDI dependencies.
		""")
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

		#expect(message == "`Shade` receives `lock: Lock?`, which `Shop` declares outside the `@Sendable` function that builds `glowBuilder: SendableErasedInstantiator<(), any Glow>`, and SafeDI hands the builder for `Glower`’s `tint: any Tint` (`tint` of `shade_TintSendableBuilder`) only what that function binds. Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or move `Shade` to module `Store` or a module that `Store` lists among its SafeDI dependencies.")
	}

	/// The lamps of N separate houses read the same two locks each. The search reads what each house’s own part of the tree
	/// holds, 116 steps for each, and walks for no house, since nothing in a loop binds one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesTakenIntoFillsInProportionToTheHouses_whenTheLocksStay() async throws {
		let work = try await stepsFindingValues(of: [2, 4, 8].map { Self.modules(houseCount: $0, lockCount: 2) })

		#expect(work == [168, 400, 864])
	}

	/// The lamps of two houses read N locks each. Every lock is looked for on the few edges that lead to those lamps, 20 steps
	/// for each, and not among the other locks.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesTakenIntoFillsInProportionToTheLocks_whenTheHousesStay() async throws {
		let work = try await stepsFindingValues(of: [2, 4, 8].map { Self.modules(houseCount: 2, lockCount: $0) })

		#expect(work == [168, 208, 288])
	}

	/// N halls stand in one loop, each with a lock of its own that a house’s call takes along: hall n’s lamp opens hall n + 1 and the
	/// last one’s the first. Each lock is looked for on the ways of the whole loop, eight steps for each pair of a lock and a hall
	/// beside 74 for each hall.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesTakenIntoFillsOnceForEachLockAndHall_whenEachHallOfOneLoopMakesALock() async throws {
		let work = try await stepsFindingValues(of: [2, 4, 8].map(Self.modules(hallCountOfLoop:)))

		#expect(work == [192, 436, 1_116])
	}

	// MARK: Private

	private static let refusalOfAtticsLock = "`Shade` receives `lock: Lock?`, which `Attic` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shade_ShadingSendableBuilder`) only what that function binds. Move `Shade` to module `Store` or a module that `Store` lists among its SafeDI dependencies."
	private static let refusalOfAtticsLockInItsCycle = "`Shade` receives `lock: Lock?`, which `Attic` declares between where `Shelf` instantiates `light: any Light` and where `House` instantiates it again. Inline, the `Lamp` built again receives `Attic`’s `lock`, but SafeDI can hand the builder for `Lamp`’s `shade: any Shading` (`shade` of `shade_ShadingSendableBuilder`) the `lock` of an earlier level of that cycle. Move `Shade` to module `Store` or a module that `Store` lists among its SafeDI dependencies."

	private var filesToDelete: [URL]

	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFindingValues(of apps: [[ModuleFixture]]) async throws -> [Int] {
		var work = [Int]()
		for modules in apps {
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
	private mutating func printedRounds(of modules: [ModuleFixture], lockOfAttic: String = "attic.lock", lockOfHall: String?, lockOfShade: String = "shade.lock", houseOfHall: String = "hall.house", houseOfShop: String = "house", hasShelf: Bool = true) async throws -> String? {
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let place = hasShelf ? "shelf.light" : "light"
		let nearest = lockOfHall.map { "(\($0), \"hall\")" } ?? "nearest"
		return try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var rounds = [String]()
		    func visit(_ house: House, _ outer: (lock: AnyObject?, name: String), _ roundsLeft: Int) {
		        let attic = house.atticBuilder.instantiate()
		        let lights: [(any Light, (lock: AnyObject?, name: String))] = [(attic.\(place), (\(lockOfAttic), "attic")), (house.cellarBuilder.instantiate().\(place), outer)]
		        for (light, nearest) in lights {
		            guard let lamp = light as? Lamp, let shade = lamp.shade as? Shade else { return }
		            rounds.append(\(lockOfShade) === nearest.lock ? nearest.name : "other")
		            guard roundsLeft > 0 else { continue }
		            let hall = lamp.hallBuilder.instantiate()
		            visit(\(houseOfHall), \(nearest), roundsLeft - 1)
		        }
		    }
		    let root = Root()
		    let children = Mirror(reflecting: root).children
		    let lock = children.compactMap { $0.value as? Lock }.first
		    visit(root.shop.\(houseOfShop), (lock, lock == nil ? "none" : "root"), 2)
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)
	}

	/// `Room` opens two places, `hat` as its property says and `cap` by a `Sendable` builder, whose fill makes a rope and opens the
	/// next `Room`. What the app puts in the place of `hat`’s fill reads the rope.
	private static func modulesOfRoomsFilledByTheCall(hat: String, receive: (attribute: String, type: String), isCapFirst: Bool) -> [ModuleFixture] {
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, isRoot: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isRoot: isRoot, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let places = [
			"@Instantiated(fulfilledByType: \"HatFill\") public let \(hat)",
			"@Instantiated(fulfilledByType: \"CapFill\") public let capBuilder: SendableErasedInstantiator<(), any Cap>",
		]
		let rope = "@Instantiated public let rope: Rope"
		return [
			ModuleFixture(name: "Kit", packageName: "Shop", swiftFileContent: [
				"public protocol Cap: AnyObject, Sendable {}\npublic protocol Hat: AnyObject, Sendable {}\npublic protocol Vent: AnyObject, Sendable {}",
				type("Rope", []),
				type("Room", isCapFirst ? places.reversed() : places, isSeam: true),
			]),
			ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
				type("House", ["@Instantiated public let roomBuilder: Instantiator<Room>"], isSeam: true),
				type("CapFill", [rope, "@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", Cap"),
				type("HatFill", ["@Instantiated(fulfilledByType: \"VentFill\", onlyIfAvailable: true) public let vent: (any Vent)?"], conformances: ", Hat"),
			].map { "import Kit\n\n" + $0 }, dependencies: ["Kit"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				type("VentFill", ["\(receive.attribute) public let rope: \(receive.type)"], conformances: ", Vent"),
				type("Root", (receive.type == "Rope" ? [rope] : []) + ["@Instantiated public let houseBuilder: Instantiator<House>"], isRoot: true),
			].map { "import Kit\nimport Middle\n\n" + $0 }, dependencies: ["Kit", "Middle"]),
		]
	}

	private static func modules(shop: String = "@Instantiated public let house: House", lock: String = "@Instantiated public let lock: Lock", hall: [String], porch: [String]? = nil, hallBuilder: String, receive: String, cellarBuilder: String = "SendableInstantiator<Cellar>", isCellarOpenedFirst: Bool, hasShelf: Bool = true, isShadeOfTheShopsModule: Bool = false) -> [ModuleFixture] {
		let shade = [seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable")]
		let builders = ["@Instantiated public let atticBuilder: SendableInstantiator<Attic>", "@Instantiated public let cellarBuilder: \(cellarBuilder)"]
		let light = "@Instantiated(fulfilledByType: \"Lamp\") public let light: any Light"
		let place = hasShelf ? "@Instantiated public let shelf: Shelf" : light
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Attic", isFinalClass: true, declarations: [lock, place], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Cellar", isFinalClass: true, declarations: [place], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: isCellarOpenedFirst ? builders.reversed() : builders, conformances: ", @unchecked Sendable"),
			] + (hasShelf ? [seamFixtureType(named: "Shelf", isFinalClass: true, declarations: [light], conformances: ", @unchecked Sendable")] : [])),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
				"public protocol Shading: AnyObject, Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Shade\") public let shade: any Shading", "@Instantiated public let hallBuilder: \(hallBuilder)"], conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: hall, conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: [shop], conformances: ", @unchecked Sendable"),
			] + (porch.map { [seamFixtureType(named: "Porch", isFinalClass: true, declarations: $0, conformances: ", @unchecked Sendable")] } ?? []) + (isShadeOfTheShopsModule ? shade : [])).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: ((isShadeOfTheShopsModule ? [] : shade) + [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (receive.contains("onlyIfAvailable") ? [] : [lock]) + ["@Instantiated public let shop: Shop"]),
			]).map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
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

	private static func modules(hallCountOfLoop hallCount: Int) -> [ModuleFixture] {
		func type(_ name: String, _ declarations: [String], isSeam: Bool = false, conformances: String = "") -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: declarations, conformances: conformances + ", @unchecked Sendable")
		}
		let halls = 0..<hallCount
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: halls.flatMap { hall in
				[
					"public protocol Light\(hall): AnyObject, Sendable {}",
					type("Lock\(hall)", []),
					type("Attic\(hall)", ["@Instantiated public let lock\(hall): Lock\(hall)", "@Instantiated(fulfilledByType: \"Lamp\(hall)\") public let light: any Light\(hall)"]),
					type("Cellar\(hall)", ["@Instantiated(fulfilledByType: \"Lamp\(hall)\") public let light: any Light\(hall)"]),
					type("House\(hall)", ["@Instantiated public let atticBuilder: SendableInstantiator<Attic\(hall)>", "@Instantiated public let cellarBuilder: SendableInstantiator<Cellar\(hall)>"], isSeam: true),
				]
			}),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: (halls.flatMap { hall in
				[
					"public protocol Shading\(hall): AnyObject, Sendable {}",
					type("Lamp\(hall)", ["@Instantiated(fulfilledByType: \"Shade\(hall)\") public let shade: any Shading\(hall)", "@Instantiated public let hallBuilder: SendableInstantiator<Hall\((hall + 1) % hallCount)>"], conformances: ", Light\(hall)"),
					type("Hall\(hall)", ["@Instantiated public let lock\(hall): Lock\(hall)", "@Instantiated public let house: House\(hall)"]),
				]
			} + [type("Shop", ["@Instantiated public let house: House0"], isSeam: true)]).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}
}
