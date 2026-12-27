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

/// What a library type hands the type that fills another library’s place, where a loop with a `Sendable` builder builds that
/// type again: a shop’s lamp opens a room again whose place it fills.
struct SafeDIToolLibraryFillInSendableLoopTests: ~Copyable {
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

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsPlaceOfFillWithSendableBuilderInEveryRound_whenFillOpensItsLibraryAgain(onlyIfAvailable: Bool, reversed: Bool) async throws {
		let printed = try await printedRounds(ofShopWith: "Instantiator<House>", onlyIfAvailable: onlyIfAvailable, reversed: reversed)

		if let printed {
			#expect(printed == "shade 1, shade 2, shade 3, shade 4\n")
		}
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_buildsPlaceOfFillInEveryRound_whenSendableBuilderOpensTheLibraryToo(onlyIfAvailable: Bool, reversed: Bool) async throws {
		let printed = try await printedRounds(ofShopWith: "SendableInstantiator<House>", onlyIfAvailable: onlyIfAvailable, reversed: reversed)

		if let printed {
			#expect(printed == "shade 1, shade 2, shade 3, shade 4\n")
		}
	}

	/// The way back leads through the library type itself, which binds a lock again in each round.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillWhatTheLibraryBindsInThatRound_whenFillCallsTheLibraryAgain(reversed: Bool) async throws {
		func ordered(_ declarations: String...) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ordered(
					"@Instantiated public let lock: Lock",
					"@Instantiated(fulfilledByType: \"Lamp\") public let light: LazilyInstantiated<any Light>",
				), conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ordered(
					"@Instantiated public let houseBuilder: SendableInstantiator<House>",
					"@Instantiated public let shade: any Shading",
				), conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let houseBuilder: Instantiator<House>"], conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				"""
				@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])
				public final class Shade: Instantiable, Shading {
				    public init(lock: Lock?) {
				        self.lock = lock
				    }

				    @Received(onlyIfAvailable: true) public let lock: Lock?
				}
				""",
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(shop: Shop) {
				        self.shop = shop
				    }

				    @Instantiated public let shop: Shop
				}
				""",
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var house = Root().shop.houseBuilder.instantiate()
		    var rounds = [String]()
		    for _ in 0..<4 {
		        guard let lamp = house.light.instance as? Lamp, let shade = lamp.shade as? Shade else { return }
		        rounds.append(shade.lock === house.lock ? "its own house’s lock" : shade.lock == nil ? "none" : "another lock")
		        house = lamp.houseBuilder.instantiate()
		    }
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "its own house’s lock, its own house’s lock, its own house’s lock, its own house’s lock\n")
		}
	}

	/// A plain builder leads back through the library beside the `Sendable` one, so the lamp is entered twice on one route.
	/// The function that makes it takes the lock it receives, which each room binds or is handed anew.
	@Test(arguments: [("@Instantiated", false, false), ("@Instantiated", true, false), ("@Instantiated", true, true), ("@Forwarded", false, false), ("@Forwarded", true, false)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenFillReceivesItAndLeadsBackTwoWays(source: (rawValue: String, onlyIfAvailable: Bool, isWayBackThroughChild: Bool), reversed: Bool) async throws {
		let lock = source.rawValue == "@Forwarded" ? "Lock()" : ""
		let printed = try await printedLocks(
			ofRoomDeclaring: "\(source.rawValue) public let lock: Lock",
			lamp: [source.isWayBackThroughChild ? "@Instantiated public let hall: Hall" : "@Instantiated public let houseBuilder: Instantiator<House>", "@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
			receive: source.onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock",
			lampReceivesLock: true,
			opening: ["lamp.roomBuilder.instantiate(\(lock))", "lamp\(source.isWayBackThroughChild ? ".hall" : "").houseBuilder.instantiate().roomBuilder.instantiate(\(lock))"],
			lock: lock,
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock\n")
		}
	}

	/// The shop opens a room of its own beside the library, so a lamp stands above the library’s place on one way and not on the
	/// other. One function makes the lamp on both, and takes the lock.
	@Test(arguments: [("@Instantiated", false), ("@Instantiated", true), ("@Forwarded", false), ("@Forwarded", true)], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenShopOpensRoomBesideTheLibrary(source: (rawValue: String, onlyIfAvailable: Bool), reversed: Bool) async throws {
		let lock = source.rawValue == "@Forwarded" ? "Lock()" : ""
		let printed = try await printedLocks(
			ofRoomDeclaring: "\(source.rawValue) public let lock: Lock",
			lamp: ["@Instantiated public let houseBuilder: Instantiator<House>", "@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
			receive: source.onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock",
			lampReceivesLock: true,
			shopsRoomBuilder: "Instantiator<Room>",
			opening: ["lamp.roomBuilder.instantiate(\(lock))", "lamp.houseBuilder.instantiate().roomBuilder.instantiate(\(lock))"],
			lock: lock,
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock\n")
		}
	}

	/// The shop’s own builder of rooms is `Sendable` and the library’s place stands behind a plain one, so what the lamp’s plain
	/// way back needs of the level above it crosses a `@Sendable` function.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenShopOpensRoomWithSendableBuilderBesideTheLibrary(onlyIfAvailable: Bool, reversed: Bool) async throws {
		let printed = try await printedLocks(
			ofRoomDeclaring: "@Instantiated public let lock: Lock",
			lamp: ["@Received public let lock: Lock", "@Instantiated public let hall: Hall", "@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
			receive: onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock",
			lampReceivesLock: false,
			shopsRoomBuilder: "SendableInstantiator<Room>",
			opening: ["lamp.roomBuilder.instantiate()", "lamp.hall.houseBuilder.instantiate().roomBuilder.instantiate()"],
			lock: "",
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock\n")
		}
	}

	/// The lamp that the lamp’s own `Sendable` builder makes and the one beneath the shop’s read the same values, but only the
	/// first’s function is `@Sendable`. Where the lamp receives the lock only if available, the second’s was taken for it, and
	/// SafeDI refused the app.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenFillReceivesItAndShopOpensRoomWithSendableBuilder(onlyIfAvailable: Bool, reversed: Bool) async throws {
		let printed = try await printedLocks(
			ofRoomDeclaring: "@Instantiated public let lock: Lock",
			lamp: ["@Instantiated public let houseBuilder: Instantiator<House>", "@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
			receive: onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock",
			lampReceivesLock: true,
			shopsRoomBuilder: "SendableInstantiator<Room>",
			opening: ["lamp.roomBuilder.instantiate()", "lamp.houseBuilder.instantiate().roomBuilder.instantiate()"],
			lock: "",
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock\n")
		}
	}

	/// The shop holds a lamp of its own beside its `Sendable` builder of rooms. That lamp’s function is plain, and the lamps
	/// that fill the rooms of its plain way back are built in it too. It has no room, so its shade reads no lock.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenShopHoldsTypeThatFillsRoomsToo(reversed: Bool) async throws {
		let printed = try await printedLocks(
			ofRoomDeclaring: "@Instantiated public let lock: Lock",
			lamp: ["@Instantiated public let houseBuilder: Instantiator<House>", "@Instantiated public let roomBuilder: SendableInstantiator<Room>"],
			receive: "@Received(onlyIfAvailable: true) public let lock: Lock?",
			lampReceivesLock: true,
			shopsRoomBuilder: "SendableInstantiator<Room>",
			shopHoldsLamp: true,
			opening: ["lamp.roomBuilder.instantiate()", "lamp.houseBuilder.instantiate().roomBuilder.instantiate()"],
			lock: "",
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "none, " + Array(repeating: "its own room’s lock", count: 16).joined(separator: ", ") + "\n")
		}
	}

	/// Each room of the second library binds a lock, so the lamp built again reads its own though a `@Sendable` function builds it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenFillLeadsBackThroughSecondLibrary(onlyIfAvailable: Bool, reversed: Bool) async throws {
		let printed = try await printedLocks(
			ofRoomDeclaring: "@Instantiated public let lock: Lock",
			lamp: ["@Instantiated public let cabinBuilder: SendableInstantiator<Cabin>"],
			receive: onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock",
			lampReceivesLock: false,
			opening: ["lamp.cabinBuilder.instantiate().roomBuilder.instantiate()"],
			lock: "",
			reversed: reversed,
		)

		if let printed {
			#expect(printed == "its own room’s lock, its own room’s lock, its own room’s lock, its own room’s lock\n")
		}
	}

	/// `Cabin` opens a room without the lock that `House` or `Shop` binds, in a `@Sendable` function that can’t capture it: the
	/// first lamp’s shade could read it, and no later one.
	@Test(arguments: ["House", "Shop"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenFillLeadsBackThroughSecondLibrary(declaringType: String, reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received(onlyIfAvailable: true) public let lock: Lock?", declaredBy: declaringType, opening: "@Instantiated public let cabinBuilder: SendableInstantiator<Cabin>", reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock?`, which `\(declaringType)` declares outside the `@Sendable` function that builds `light: LazilyInstantiated<any Light>`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingBuilder`) only what that function binds. \(declaringType == "Shop" ? "Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or declare" : "Declare") an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// The later rounds build the lamp in a `@Sendable` function, which can’t capture a lock that needn’t be `Sendable`.
	@Test(arguments: ["House", "Shop"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenPlaceOfFillReadsItOnlyIfAvailable(declaringType: String, reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received(onlyIfAvailable: true) public let lock: Lock?", declaredBy: declaringType, reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock?`, which `\(declaringType)` declares outside the `@Sendable` function that builds `light: LazilyInstantiated<any Light>`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. \(declaringType == "Shop" ? "Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or declare" : "Declare") an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	@Test(arguments: ["House", "Shop"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenPlaceOfFillRequiresIt(declaringType: String, reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received public let lock: Lock", declaredBy: declaringType, reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock`, which `\(declaringType)` declares outside the `@Sendable` function that builds `light: LazilyInstantiated<any Light>`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. \(declaringType == "Shop" ? "Instantiate `lock` outside `Shop` and declare `@Received let lock: Lock` on `Shop`, so the builder’s caller reads its own, or declare" : "Declare") an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// The lamp’s function takes the lock that the lamp or its vault requires, but the shade’s builder is handed only what the
	/// function itself binds.
	@Test(arguments: [("Lamp", "@Received(onlyIfAvailable: true) public let lock: Lock?"), ("Lamp", "@Received public let lock: Lock"), ("Vault", "@Received(onlyIfAvailable: true) public let lock: Lock?"), ("Vault", "@Received public let lock: Lock")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenFillRequiresItToo(app: (requiringType: String, receive: String), reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: app.receive, declaredBy: "House", waysBack: [app.requiringType == "Lamp" ? "@Received public let lock: Lock" : "@Instantiated public let vault: Vault"], reversed: reversed)

		#expect(diagnostics == "`Shade` receives `\(app.receive.replacingOccurrences(of: "@Received(onlyIfAvailable: true) public let ", with: "").replacingOccurrences(of: "@Received public let ", with: ""))`, which `House` declares outside the `@Sendable` function that builds `light: LazilyInstantiated<any Light>`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// Only an instantiator is passed forwarded values, so the lamp can take the lock that way here.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsAdviceToForwardValue_whenInstantiatorBuildsFillInSendableFunction(reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received(onlyIfAvailable: true) public let lock: Lock?", declaredBy: "House", light: "ErasedInstantiator<(), any Light>", reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock?`, which `House` declares outside the `@Sendable` function that builds `light: ErasedInstantiator<(), any Light>`, and SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) only what that function binds. Declare `@Forwarded let lock: Lock` on `Lamp`, so that function binds it, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// Each round makes a room with a lock of its own, which the lamp can receive and hand on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredInLoop_whenPlaceOfFillReadsItOnlyIfAvailable(reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received(onlyIfAvailable: true) public let lock: Lock?", declaredBy: "Room", reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock?`, which `Room` declares between where `Room` instantiates `light: LazilyInstantiated<any Light>` and where `Room` instantiates it again. Inline, the `Lamp` built again receives `Room`’s `lock`, but SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let lock: Lock?` on `Lamp`, so each `Lamp` receives the `lock` of its own level and hands it on, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredInLoop_whenPlaceOfFillRequiresIt(reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received public let lock: Lock", declaredBy: "Room", reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock`, which `Room` declares between where `Room` instantiates `light: LazilyInstantiated<any Light>` and where `Room` instantiates it again. Inline, the `Lamp` built again receives `Room`’s `lock`, but SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) the same values at every level of that cycle. Declare `@Received let lock: Lock` on `Lamp`, so each `Lamp` receives the `lock` of its own level and hands it on, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// The way back through the library enters the lamp a second time, which is no second reason to refuse the read.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsOneErrorForValueDeclaredInLoop_whenFillLeadsBackThroughTheLibraryToo(reversed: Bool) async throws {
		let diagnostics = try await diagnosticsOfShade(receiving: "@Received public let lock: Lock", declaredBy: "Room", waysBack: ["@Instantiated public let houseBuilder: Instantiator<House>"], reversed: reversed)

		#expect(diagnostics == "`Shade` receives `lock: Lock`, which `Room` declares between where `Room` instantiates `light: LazilyInstantiated<any Light>` and where `Room` instantiates it again. Inline, the `Lamp` built again receives `Room`’s `lock`, but SafeDI hands the builder for `Lamp`’s `shade: any Shading` (`shade` of `shadingSendableBuilder`) the same values at every level of that cycle. Declare `@Received let lock: Lock` on `Lamp`, so each `Lamp` receives the `lock` of its own level and hands it on, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// The hall’s own later rounds, through the vault, and those that the basket opens build it in a `@Sendable` function that the
	/// vault’s lock stays outside of. The basket’s rounds reach no place of their own that the shop’s builders ask for, so what they
	/// bind anew is no error that could stand in for this one.
	@Test(arguments: [("@Received(onlyIfAvailable: true) public let lock: Lock?", "Lock?"), ("@Received public let lock: Lock", "Lock")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenFillInsideLoopEntersItAgain(receive: (declaration: String, type: String), reversed: Bool) async throws {
		func ordered(_ declarations: String...) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Goods: Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Basket\") public let goods: any Goods"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: Sendable {}",
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: ordered(
					"@Instantiated(fulfilledByType: \"Shade\") public let shade: any Shading",
					"@Received public let lock: Lock",
					"@Instantiated public let roomBuilder: SendableInstantiator<Room>",
					"@Instantiated public let shelfBuilder: SendableInstantiator<Shelf>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered(
					"@Received public let lock: Lock",
					"@Instantiated public let vaultBuilder: SendableInstantiator<Vault>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Vault", isFinalClass: true, declarations: ordered(
					"@Instantiated public let lock: Lock",
					"@Instantiated public let hallBuilder: SendableInstantiator<Hall>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Basket", isFinalClass: true, declarations: ["@Instantiated public let returnBuilder: SendableInstantiator<Vault>"], conformances: ", Goods, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Goods).self])"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ordered(
					"@Instantiated public let room: Room",
					"@Instantiated public let lock: Lock",
				), conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive.declaration], conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]

		let diagnostics = try await diagnostics(of: modules)

		#expect(diagnostics == "`Shade` receives `lock: \(receive.type)`, which `Vault` declares outside the `@Sendable` function that builds `hallBuilder: SendableInstantiator<Hall>`, and SafeDI hands the builder for `Hall`’s `shade: any Shading` (`shade` of `shade_ShadingSendableBuilder`) only what that function binds. Declare `@Forwarded let lock: Lock` on `Hall`, so that function binds it, or declare an @Instantiable type that fulfills `Shade` in module `Store` or a module it lists among its SafeDI dependencies.")
	}

	/// Each layer builds both types of the next, so the ways from the lamp back to its place double with each.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosingsBeneathFillInWorkThatGrowsWithLayers_whenLayersDoubleTheWaysBack() async throws {
		var workByLayerCount = [Int]()
		for layerCount in [4, 6, 8, 10] {
			func buildersOfLayer(_ layer: Int) -> [String] {
				layer == layerCount
					? ["@Instantiated public let roomBuilder: SendableInstantiator<Room>"]
					: ["@Instantiated public let left: Instantiator<Left\(layer)>", "@Instantiated public let right: Instantiator<Right\(layer)>"]
			}
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				lamp: buildersOfLayer(0) + ["@Instantiated public let shade: any Shading"],
				beneathLamp: (0..<layerCount).flatMap { layer in
					["Left\(layer)", "Right\(layer)"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: buildersOfLayer(layer + 1), conformances: ", @unchecked Sendable") }
				},
			)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByLayerCount.append(totals.recorded.filter { $0.step == .findingSeamRouteChildren }.reduce(0) { $0 + $1.elementCount })
		}

		// Each two layers add four types and eight builders, so the same amount of work, done once for what the library’s
		// places can read and for its code.
		#expect(workByLayerCount == [76, 108, 140, 172])
	}

	/// The lamp leads back through layers that each build both types of the next, and the last opens a room through a second
	/// library.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsValuesOutsideLaterRoundsInWorkThatGrowsWithLayers_whenLayersDoubleTheWaysToSecondLibrary() async throws {
		var workByLayerCount = [Int]()
		for layerCount in [4, 6, 8, 10] {
			func buildersOfLayer(_ layer: Int) -> [String] {
				layer == layerCount
					? ["@Instantiated public let cabinBuilder: SendableInstantiator<Cabin>"]
					: ["@Instantiated public let left: Instantiator<Left\(layer)>", "@Instantiated public let right: Instantiator<Right\(layer)>"]
			}
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				lamp: buildersOfLayer(0) + ["@Instantiated public let shade: any Shading"],
				besideHouse: [seamFixtureType(named: "Cabin", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable")],
				beneathLamp: (0..<layerCount).flatMap { layer in
					["Left\(layer)", "Right\(layer)"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: buildersOfLayer(layer + 1), conformances: ", @unchecked Sendable") }
				},
			)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByLayerCount.append(totals.recorded.filter { $0.step == .findingValuesOfLaterRounds }.reduce(0) { $0 + $1.elementCount })
		}

		#expect(workByLayerCount == [264, 328, 392, 456])
	}

	/// The lamp leads back to the library through layers that each build both types of the next, beside a builder of its room, and
	/// the shop opens a room itself, so the layers stand beneath rooms that a function makes and beneath the shop alone. The
	/// lamp reads a value of its room, so the functions are solved for their parameters.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksCycleFunctionBodiesInWorkThatGrowsWithLayers_whenLayersDoubleTheWaysBackIntoFill() async throws {
		var workByLayerCount = [Int]()
		var entriesByLayerCount = [Int]()
		for layerCount in [4, 6, 8, 10] {
			func buildersOfLayer(_ layer: Int) -> [String] {
				layer == layerCount
					? ["@Instantiated public let houseBuilder: Instantiator<House>"]
					: ["@Instantiated public let left: Instantiator<Left\(layer)>", "@Instantiated public let right: Instantiator<Right\(layer)>"]
			}
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				shopsRoomBuilder: "SendableInstantiator<Room>",
				lamp: ["@Received public let note: Note"] + buildersOfLayer(0) + ["@Instantiated public let roomBuilder: SendableInstantiator<Room>", "@Instantiated public let shade: any Shading"],
				room: ["@Instantiated public let note: Note"],
				besideHouse: [seamFixtureType(named: "Note", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable")],
				beneathLamp: (0..<layerCount).flatMap { layer in
					["Left\(layer)", "Right\(layer)"].map { seamFixtureType(named: $0, isFinalClass: true, declarations: buildersOfLayer(layer + 1), conformances: ", @unchecked Sendable") }
				},
			)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByLayerCount.append(totals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.reduce(0) { $0 + $1.elementCount })
			entriesByLayerCount.append(totals.recorded.filter { $0.step == .findingEntriesOfGroupsJoinedByTwins }.reduce(0) { $0 + $1.elementCount })
		}

		#expect(workByLayerCount == [378, 498, 618, 738])
		#expect(entriesByLayerCount == [72, 96, 120, 144])
	}

	/// The shop holds a lamp and a plain builder of rooms, whose lamps open rooms again with a `Sendable` one. On the way through
	/// the shop’s own lamp, the first loop closes on the room, whose `@Sendable` function makes the lock and hands it to the
	/// lamp’s. SafeDI took that lock for one outside the lamp’s function and refused the app.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsLock_whenShopHoldsLampBesideBuilderOfRooms(houseBuilderIsSendable: Bool, reversed: Bool) async throws {
		let modules = Self.modulesOfShopHoldingLamp(houseBuilderIsSendable: houseBuilderIsSendable, shadeReadsKey: false, reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func locks(from lamp: Lamp, rounds: Int) -> [String] {
		    guard rounds > 0 else { return [] }
		    return [lamp.roomBuilder.instantiate(), lamp.houseBuilder.instantiate().roomBuilder.instantiate()].flatMap { room -> [String] in
		        guard let next = room.light as? Lamp else { return ["no lamp"] }
		        return [(next.shade as? Shade)?.lock === room.lock ? "own" : "other"] + locks(from: next, rounds: rounds - 1)
		    }
		}
		func walk() {
		    let shop = Root().shop
		    let room = shop.roomBuilder.instantiate()
		    guard let shade = shop.lamp.shade as? Shade, let lamp = room.light as? Lamp else { return }
		    print(shade.lock == nil ? "none" : "a lock", (lamp.shade as? Shade)?.lock === room.lock ? "own" : "other")
		    print(Set(locks(from: shop.lamp, rounds: 3) + locks(from: lamp, rounds: 3)).sorted())
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "none own\n[\"own\"]\n")
		}
	}

	/// The key stands outside every `@Sendable` function that makes a lamp, and no call of the loop hands it on, so a shade in
	/// a room can’t read it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenShadeReadsKeyOfShopHoldingLamp(houseBuilderIsSendable: Bool, reversed: Bool) async {
		let modules = Self.modulesOfShopHoldingLamp(houseBuilderIsSendable: houseBuilderIsSendable, shadeReadsKey: true, reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["Shade.swift"]):12:5: error: `Shade` receives `key: Key?`, which `Shop` declares outside the `@Sendable` function that builds `light: any Light`, and SafeDI hands the builder for `Lamp`’s `shade: (any Shading)?` (`shade` of `shadingOptionalSendableBuilder`) only what that function binds. Instantiate `key` outside `Shop` and declare `@Received let key: Key` on `Shop`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.
			\(fixtures["Store"]!["Shop.swift"]):\(reversed ? 11 : 13):5: note: `Shop` declares `key: Key` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each lamp fills the place of a library of its own and opens the next, and the last opens the first room again from a
	/// `@Sendable` function, so the places stand beneath more and more fills that a later round enters again.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsDeclarationsOutsideLaterRoundsInProportionToWhatStandsAroundThePlaces_whenFillsNest(everyLampHoldsPlace: Bool) async throws {
		var workByFillCount = [Int]()
		for fillCount in [4, 8, 16] {
			let indices = 0..<fillCount
			let feature = indices.flatMap { index in
				[
					"public protocol Light\(index): Sendable {}",
					seamFixtureType(named: "Lock\(index)", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
					seamFixtureType(named: "Room\(index)", isFinalClass: true, declarations: ["@Instantiated public let lock\(index): Lock\(index)", "@Instantiated(fulfilledByType: \"Lamp\(index)\") public let light\(index): any Light\(index)"], conformances: ", @unchecked Sendable"),
					seamFixtureType(named: "House\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let room\(index)Builder: Instantiator<Room\(index)>"], conformances: ", @unchecked Sendable"),
				]
			}
			let lamps = indices.map { index in
				let next = index == fillCount - 1
					? ["@Instantiated public let house0Builder: Instantiator<House0>", "@Instantiated public let room0Builder: SendableInstantiator<Room0>"]
					: ["@Instantiated public let house\(index + 1)Builder: Instantiator<House\(index + 1)>"]
				let place = everyLampHoldsPlace || index == fillCount - 1 ? ["@Instantiated public let shade\(index): any Shading"] : []
				return seamFixtureType(named: "Lamp\(index)", isFinalClass: true, declarations: next + place, conformances: ", Light\(index), @unchecked Sendable")
			}
			let modules = [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: feature),
				ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
					"public protocol Shading: Sendable {}",
					seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let house0Builder: Instantiator<House0>"], conformances: ", @unchecked Sendable"),
				] + lamps).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByFillCount.append(totals.recorded.filter { $0.step == .findingValuesOfLaterRounds }.reduce(0) { $0 + $1.elementCount })
		}

		#expect(workByFillCount == [48, 96, 192])
	}

	/// One library, whose shop opens the loop at its room and holds a lamp of its own. On the way through that lamp the loop
	/// closes on the lamp, whose function takes the room’s lock.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceItsOwnRoomsLock_whenShopOpensLoopAtTwoTypes(reversed: Bool) async throws {
		func ordered(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let receive = "@Received(onlyIfAvailable: true) public let lock: Lock?"
		let modules = [
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered(["@Instantiated public let lock: Lock", "@Instantiated public let lamp: Lamp"]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ordered([receive, "@Instantiated public let nook: Nook", "@Instantiated(onlyIfAvailable: true) public let shade: (any Shading)?"]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Nook", isFinalClass: true, declarations: ordered(["@Instantiated public let lock: Lock", "@Instantiated public let bulbBuilder: SendableInstantiator<Bulb>"]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Bulb", isFinalClass: true, declarations: ordered([receive, "@Instantiated public let roomBuilder: Instantiator<Room>"]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ordered(["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let lamp: Lamp"]), conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Store\n\n" + $0 }, dependencies: ["Store"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func locks(from lamp: Lamp, rounds: Int) -> [String] {
		    guard rounds > 0 else { return [] }
		    let room = lamp.nook.bulbBuilder.instantiate().roomBuilder.instantiate()
		    return [(room.lamp.shade as? Shade)?.lock === room.lock ? "own" : "other"] + locks(from: room.lamp, rounds: rounds - 1)
		}
		func walk() {
		    let shop = Root().shop
		    let room = shop.roomBuilder.instantiate()
		    guard let shade = shop.lamp.shade as? Shade else { return }
		    print(shade.lock == nil ? "none" : "a lock", (room.lamp.shade as? Shade)?.lock === room.lock ? "own" : "other")
		    print(locks(from: shop.lamp, rounds: 2) + locks(from: room.lamp, rounds: 2))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "none own\n[\"own\", \"own\", \"own\", \"own\"]\n")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A shop that holds a lamp beside a plain builder of the rooms whose place the lamp fills. The app’s shade stands in each
	/// lamp and reads its room’s lock, and a key of the shop’s where `shadeReadsKey`.
	private static func modulesOfShopHoldingLamp(houseBuilderIsSendable: Bool, shadeReadsKey: Bool, reversed: Bool) -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let receive = "@Received(onlyIfAvailable: true) public let lock: Lock?"
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				"public protocol Shading: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Key", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered(["@Instantiated public let light: any Light", "@Instantiated public let lock: Lock"]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ordered([
					receive,
					"@Instantiated public let houseBuilder: \(houseBuilderIsSendable ? "Sendable" : "")Instantiator<House>",
					"@Instantiated public let roomBuilder: SendableInstantiator<Room>",
					"@Instantiated(onlyIfAvailable: true) public let shade: (any Shading)?",
				]), conformances: ", Light, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Light).self])"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ordered(["@Instantiated public let roomBuilder: Instantiator<Room>", "@Instantiated public let lamp: Lamp"] + (shadeReadsKey ? ["@Instantiated public let key: Key"] : [])), conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive] + (shadeReadsKey ? ["@Received(onlyIfAvailable: true) public let key: Key?"] : []), conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
	}

	/// The shades of four rooms that open one another, each new one under the next number, as printed by code beside a shop
	/// whose initializer is handed one `Sendable` builder, as SafeDI 2.4.6 declares it.
	private mutating func printedRounds(ofShopWith houseBuilder: String, onlyIfAvailable: Bool, reversed: Bool) async throws -> String? {
		let lamp = [
			"@Instantiated public let roomBuilder: SendableInstantiator<Room>",
			onlyIfAvailable ? "@Instantiated(onlyIfAvailable: true) public let shade: (any Shading)?" : "@Instantiated public let shade: any Shading",
		]
		let modules = Self.modules(ofShopWith: houseBuilder, lamp: reversed ? lamp.reversed() : lamp)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		return try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		final class Shade: Shading {}

		func walk() {
		    let shop = Shop(\(onlyIfAvailable ? "shadingOptionalSendableBuilder" : "shadingSendableBuilder"): { Shade() })
		    var room = shop.houseBuilder.instantiate().roomBuilder.instantiate()
		    var shades = [Shade]()
		    var rounds = [String]()
		    for _ in 0..<4 {
		        guard let lamp = room.light.instance as? Lamp else { return }
		        let shade: (any Shading)? = lamp.shade
		        if let shade = shade as? Shade {
		            if !shades.contains(where: { $0 === shade }) {
		                shades.append(shade)
		            }
		            rounds.append("shade \\(shades.count)")
		        } else {
		            rounds.append("none")
		        }
		        room = lamp.roomBuilder.instantiate()
		    }
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)
	}

	/// Whose lock the shades of four rooms read, each room opened from the lamp before by each of `opening` in turn, where a
	/// room declares `room`, a lamp `lamp`, and the shade `receive`, as the lamp does where `lampReceivesLock`; `lock` is what a room
	/// is forwarded. Where the shop holds a `shopsRoomBuilder`, the first four rooms follow one that the shop opens itself, and four more one that
	/// the house opens. Where the shop holds a lamp, the lock of its shade comes first, and four rooms more follow each room that
	/// this lamp opens.
	private mutating func printedLocks(ofRoomDeclaring room: String, lamp: [String], receive: String, lampReceivesLock: Bool, shopsRoomBuilder: String? = nil, shopHoldsLamp: Bool = false, opening: [String], lock: String, reversed: Bool) async throws -> String? {
		func ordered(_ declarations: [String]) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let wayBack = "@Instantiated public let houseBuilder: Instantiator<House>"
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: ordered([
					room,
					"@Instantiated(fulfilledByType: \"Lamp\") public let light: any Light",
				]), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Cabin", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ordered((lampReceivesLock ? [receive] : []) + lamp + ["@Instantiated public let shade: any Shading"]), conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: [wayBack], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ordered([wayBack] + (shopsRoomBuilder.map { ["@Instantiated public let roomBuilder: \($0)"] } ?? []) + (shopHoldsLamp ? ["@Instantiated public let lamp: Lamp"] : [])), conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		return try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    let shop = Root().shop
		    var rounds = [String]()
		    \(shopHoldsLamp ? "rounds.append((shop.lamp.shade as? Shade)?.lock == nil ? \"none\" : \"a lock\")" : "")
		    for firstRoom in [\(shopHoldsLamp ? "shop.lamp.houseBuilder.instantiate().roomBuilder.instantiate(), shop.lamp.roomBuilder.instantiate(), " : "")\(shopsRoomBuilder == nil ? "" : "shop.roomBuilder.instantiate(\(lock)), ")shop.houseBuilder.instantiate().roomBuilder.instantiate(\(lock))] {
		        var room = firstRoom
		        for round in 0..<4 {
		            guard let lamp = room.light as? Lamp, let shade = lamp.shade as? Shade else { return }
		            rounds.append(shade.lock === room.lock ? "its own room’s lock" : shade.lock as Lock? == nil ? "none" : "another lock")
		            room = \(opening.count == 1 ? opening[0] : "round.isMultiple(of: 2) ? " + opening.joined(separator: " : "))
		        }
		    }
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)
	}

	/// The errors SafeDI refuses an app with whose `Shade` fills the lamp’s place and declares `receive`, where
	/// `declaringType` instantiates the lock and whose lamp declares `opening` and `waysBack`, a line each, without the folder of its
	/// file; `nil` where SafeDI accepts the app.
	private mutating func diagnosticsOfShade(receiving receive: String, declaredBy declaringType: String, light: String = "LazilyInstantiated<any Light>", opening: String = "@Instantiated public let roomBuilder: SendableInstantiator<Room>", waysBack: [String] = [], reversed: Bool) async throws -> String? {
		func declarations(of type: String, _ declarations: String...) -> [String] {
			let all = declarations + (type == "Lamp" ? waysBack : []) + (type == declaringType ? ["@Instantiated public let lock: Lock"] : [])
			return reversed ? all.reversed() : all
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Room", isFinalClass: true, declarations: declarations(of: "Room", "@Instantiated(fulfilledByType: \"Lamp\") public let light: \(light)"), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: declarations(of: "House", "@Instantiated public let roomBuilder: Instantiator<Room>"), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Cabin", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: declarations(of: "Lamp", opening, "@Instantiated public let shade: any Shading"), conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Vault", isFinalClass: true, declarations: ["@Received public let lock: Lock"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: declarations(of: "Shop", "@Instantiated public let houseBuilder: Instantiator<House>"), conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(shop: Shop) {
				        self.shop = shop
				    }

				    @Instantiated public let shop: Shop
				}
				""",
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
		return try await diagnostics(of: modules)
	}

	/// The errors SafeDI refuses the app of `modules` with, a line each, without the folder of its file; `nil` where SafeDI
	/// accepts the app.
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

	/// A library type `Shop` that fills the place of `House`’s rooms with a `Lamp` that declares `lamp`, and the types that the
	/// lamp opens a room again through, in `House`’s module and in `Shop`’s.
	private static func modules(ofShopWith houseBuilder: String, shopsRoomBuilder: String? = nil, lamp: [String], room: [String] = [], besideHouse: [String] = [], beneathLamp: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: Sendable {}",
				seamFixtureType(named: "Room", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Lamp\") public let light: LazilyInstantiated<any Light>"] + room, conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
			] + besideHouse),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
				"#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)",
				"public protocol Shading: Sendable {}",
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: lamp, conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let houseBuilder: \(houseBuilder)"] + (shopsRoomBuilder.map { ["@Instantiated public let roomBuilder: \($0)"] } ?? []), conformances: ", @unchecked Sendable"),
			] + beneathLamp).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
		]
	}
}
