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

	/// `Room` opens a shelf, whose light the shop’s `Lamp` fills, by a plain builder. The lamp opens a room again, and that room’s
	/// porch, which makes a lock, stands in a `Sendable` builder. One function so fills the light in each round, inside the
	/// `Sendable` builder and outside it, and is handed the lock that the room was opened with.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillTheLockOfItsRound_whenOnlyOtherPlaceOfTheRoomIsSendableBuilder(reversed: Bool) async throws {
		func ordered(_ declarations: String...) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Light: AnyObject, Sendable {}\npublic protocol Entry: AnyObject, Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Room", isSeam: true, isFinalClass: true, declarations: ordered(
					"@Instantiated(fulfilledByType: \"Porch\") public let entryBuilder: SendableErasedInstantiator<(), any Entry>",
					"@Instantiated public let shelfBuilder: Instantiator<Shelf>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shelf", isFinalClass: true, declarations: ["@Received public let lock: Lock", "@Instantiated(fulfilledByType: \"Lamp\") public let light: any Light"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: [
				"public protocol Shading: AnyObject, Sendable {}",
				seamFixtureType(named: "Porch", isFinalClass: true, declarations: ordered("@Instantiated public let lock: Lock", "@Instantiated public let roomBuilder: Instantiator<Room>"), conformances: ", Entry, @unchecked Sendable"),
				seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ordered("@Instantiated(fulfilledByType: \"Shade\") public let shade: any Shading", "@Instantiated public let atticBuilder: Instantiator<Attic>"), conformances: ", Light, @unchecked Sendable"),
				seamFixtureType(named: "Attic", isFinalClass: true, declarations: ["@Instantiated public let room: Room"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room>"], conformances: ", @unchecked Sendable"),
			].map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: ["@Received public let lock: Lock"], conformances: ", Shading, @unchecked Sendable"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let lock: Lock", "@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var room = Root().shop.roomBuilder.instantiate()
		    var rounds = [String]()
		    for _ in 0..<4 {
		        guard let porch = room.entryBuilder.instantiate() as? Porch else { return }
		        let inPorch = porch.roomBuilder.instantiate()
		        guard let lamp = inPorch.shelfBuilder.instantiate().light as? Lamp, let shade = lamp.shade as? Shade else { return }
		        rounds.append(shade.lock === porch.lock ? "its own porch’s lock" : "another lock")
		        room = lamp.atticBuilder.instantiate().room
		        guard let lampBeneath = room.shelfBuilder.instantiate().light as? Lamp, let shadeBeneath = lampBeneath.shade as? Shade else { return }
		        rounds.append(shadeBeneath.lock === porch.lock ? "the same" : "another lock")
		    }
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "its own porch’s lock, the same, its own porch’s lock, the same, its own porch’s lock, the same, its own porch’s lock, the same\n")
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

	/// The library fills a second library’s place with a gate, which leads back to the house beside the loop through the porch and
	/// the hall. The house beneath the gate has a loop of its own, whose porch takes the lock too. Where the house declares its
	/// porch before the garden, SafeDI missed that porch and refused the app.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceTheLockOfItsOwnHouse_whenLibraryLeadsBackThroughItsOwnFillBesideTheLoop(onlyIfAvailable: Bool, reversed: Bool) async throws {
		func ordered(_ declarations: String...) -> [String] {
			reversed ? declarations.reversed() : declarations
		}
		let modules = [
			ModuleFixture(name: "Garden", packageName: "Shop", swiftFileContent: [
				"public protocol Entrance: Sendable {}",
				seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Garden", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Gate\") public let entrance: any Entrance"], conformances: ", @unchecked Sendable"),
			]),
			ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: [
				"public protocol Window: Sendable {}",
				seamFixtureType(named: "House", isFinalClass: true, declarations: ordered(
					"@Instantiated public let lock: Lock",
					"@Instantiated public let porch: Porch",
					"@Instantiated public let gardenBuilder: Instantiator<Garden>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Porch", isFinalClass: true, declarations: ["@Instantiated public let hall: Hall"], conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Hall", isFinalClass: true, declarations: ordered(
					"@Instantiated(fulfilledByType: \"Pane\") public let window: any Window",
					"@Received public let lock: Lock",
					"@Instantiated public let houseBuilder: SendableInstantiator<House>",
				), conformances: ", @unchecked Sendable"),
				seamFixtureType(named: "Gate", isFinalClass: true, declarations: ["@Instantiated public let houseBuilder: SendableInstantiator<House>"], conformances: ", Entrance, @unchecked Sendable"),
				seamFixtureType(named: "Street", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let house: House"], conformances: ", @unchecked Sendable"),
			].map { "import Garden\n\n" + $0 }, dependencies: ["Garden"]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
				seamFixtureType(named: "Pane", isFinalClass: true, declarations: [onlyIfAvailable ? "@Received(onlyIfAvailable: true) public let lock: Lock?" : "@Received public let lock: Lock"], conformances: ", Window, @unchecked Sendable"),
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(street: Street) {
				        self.street = street
				    }

				    @Instantiated public let street: Street
				}
				""",
			].map { "import Garden\nimport Houses\n\n" + $0 }, dependencies: ["Garden", "Houses"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var rounds = [String]()
		    func visit(_ house: House, _ roundsLeft: Int) {
		        let hall = house.porch.hall
		        rounds.append((hall.window as? Pane)?.lock === house.lock ? "own" : "other")
		        guard roundsLeft > 0 else { return }
		        visit(hall.houseBuilder.instantiate(), roundsLeft - 1)
		        guard let gate = house.gardenBuilder.instantiate().entrance as? Gate else { return }
		        visit(gate.houseBuilder.instantiate(), roundsLeft - 1)
		    }
		    visit(Root().street.house, 3)
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "own, own, own, own, own, own, own, own, own, own, own, own, own, own, own\n")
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

	/// The app’s `Shade` opens a `Barn`, which binds a lock and calls the shop again, so SafeDI hands the shade’s own builder on
	/// to a library type that doesn’t carry its lock to the place. The place is handed the lock of the room it stands in there
	/// too, so the barn’s lock hides nothing, and the app is no error.
	@Test(arguments: [("@Received", "Lock"), ("@Received(onlyIfAvailable: true)", "Lock?")], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceOfFillItsOwnRoomsValue_whenCallInsideFillPassesItToLibraryThatBindsTheLabelToo(receive: (attribute: String, type: String), reversed: Bool) async throws {
		func type(_ name: String, isLibraryType: Bool = false, isRoot: Bool = false, conformance: String? = nil, fulfilling: String? = nil, _ declarations: String...) -> String {
			SafeDIToolLibraryLoopInsideLoopTests.Loops.type(name, isLibraryType: isLibraryType, isRoot: isRoot, conformance: conformance, fulfilling: fulfilling, declarations)
		}
		let receivedLock = "\(receive.attribute) let lock: \(receive.type)"
		let app = LibraryOwnTreeApp(
			name: "library-called-in-fill-binds-label",
			text: """
			// module: Feature package: shop
			public protocol Light: Sendable {}
			\(type("Lock"))
			\(type("Room", "@Instantiated let lock: Lock", "@Instantiated(fulfilledByType: \"Lamp\") let light: any Light"))
			\(type("House", isLibraryType: true, "@Instantiated let roomBuilder: Instantiator<Room>"))
			// module: Store package: shop
			import Feature
			public protocol Shading: Sendable {}
			\(type("Lamp", conformance: "Light", receivedLock, "@Instantiated let houseBuilder: Instantiator<House>", "@Instantiated let roomBuilder: SendableInstantiator<Room>", "@Instantiated let shade: any Shading"))
			\(type("Shop", isLibraryType: true, "@Instantiated let houseBuilder: Instantiator<House>", "@Instantiated let roomBuilder: SendableInstantiator<Room>"))
			\(type("Barn", isLibraryType: true, "@Instantiated let lock: Lock", "@Instantiated let shop: Shop"))
			// module: App package: shop
			import Feature
			import Store
			\(type("Shade", conformance: "Shading", fulfilling: "Shading", receivedLock, "@Instantiated let barnBuilder: Instantiator<Barn>"))
			\(type("Root", isRoot: true, "@Instantiated let shop: Shop"))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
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

	/// The hall’s own later rounds, through the vault, and those that the basket opens each make a hall in a `@Sendable` function,
	/// which takes the lock of the vault that opens it. SafeDI missed the function that the basket’s rounds call and refused the app.
	@Test(arguments: ["@Received(onlyIfAvailable: true) public let lock: Lock?", "@Received public let lock: Lock"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generatedCode_handsPlaceTheLockOfItsOwnVault_whenFillInsideLoopEntersItAgain(receive: String, reversed: Bool) async throws {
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
				seamFixtureType(named: "Shade", isFinalClass: true, declarations: [receive], conformances: ", Shading, @unchecked Sendable").replacingOccurrences(of: "@Instantiable", with: "@Instantiable(fulfillingAdditionalTypes: [(any Shading).self])"),
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shop: Shop"]),
			].map { "import Feature\nimport Store\n\n" + $0 }, dependencies: ["Feature", "Store"]),
		]

		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(of: DifferentialValuePath(output: output, modules: modules), running: """
		func walk() {
		    var rounds = [String]()
		    func visit(_ vault: Vault, _ roundsLeft: Int) {
		        let hall = vault.hallBuilder.instantiate()
		        rounds.append((hall.shade as? Shade)?.lock === vault.lock ? "own" : "other")
		        guard roundsLeft > 0 else { return }
		        visit(hall.roomBuilder.instantiate().vaultBuilder.instantiate(), roundsLeft - 1)
		        guard let basket = hall.shelfBuilder.instantiate().goods as? Basket else { return }
		        visit(basket.returnBuilder.instantiate(), roundsLeft - 1)
		    }
		    visit(Root().shop.room.vaultBuilder.instantiate(), 3)
		    print(rounds.joined(separator: ", "))
		}
		walk()
		""", filesToDelete: &filesToDelete)

		if let printed {
			#expect(printed == "own, own, own, own, own, own, own, own, own, own, own, own, own, own, own\n")
		}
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
		#expect(workByLayerCount == [66, 90, 114, 138])
	}

	/// The lamp opens a chain of steps whose last one opens each step again, so as many loops stand open there as the chain has
	/// steps.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosingsBeneathFillInWorkThatGrowsWithSteps_whenLastStepOpensEachStepAgain() async throws {
		var workByStepCount = [Int]()
		for stepCount in [4, 8, 16] {
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				lamp: ["@Instantiated public let stepBuilder: Instantiator<Step0>", "@Instantiated public let shade: any Shading"],
				beneathLamp: (0..<stepCount).map { step in
					let declarations = step == stepCount - 1
						? (0..<stepCount - 1).map { "@Instantiated public let builder\($0): SendableInstantiator<Step\($0)>" } + ["@Instantiated public let roomBuilder: SendableInstantiator<Room>"]
						: ["@Instantiated public let nextBuilder: Instantiator<Step\(step + 1)>"]
					return seamFixtureType(named: "Step\(step)", isFinalClass: true, declarations: declarations, conformances: ", @unchecked Sendable")
				},
			)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByStepCount.append(totals.recorded.filter { $0.step == .findingSeamRouteChildren }.reduce(0) { $0 + $1.elementCount })
		}

		// Each step adds a type and two builders, so the same amount of work, however many loops stand open.
		#expect(workByStepCount == [54, 94, 174])
	}

	/// Beside its way back the lamp opens layers that each build both types of the next, and the last builds both of the first
	/// again. No place lies beneath them, so the search for loops closed beneath the lamp enters none of them. The tool itself takes
	/// 14 steps, two of them for the library, and a test’s run looks at each module a second time.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosingsBeneathFillWithoutEnteringLayers_whenTheLayersLeadToNoPlace() async throws {
		var workByLayerCount = [Int]()
		for layerCount in [8, 12, 16] {
			func buildersOfLayer(_ layer: Int) -> [String] {
				["@Instantiated public let left: Instantiator<Left\(layer % layerCount)>", "@Instantiated public let right: Instantiator<Right\(layer % layerCount)>"]
			}
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				lamp: buildersOfLayer(0) + ["@Instantiated public let roomBuilder: SendableInstantiator<Room>", "@Instantiated public let shade: any Shading"],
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

		#expect(workByLayerCount == [28, 28, 28])
	}

	/// `Shop` opens N rooms and the N houses that build them. Each room’s lamp fills a place of `Feature`, opens its house and its
	/// room again, and reads the room’s lock only if available, so the lamp beneath the house and the one outside it are two
	/// variants of one function.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_sharesMarksInProportionToTheLoops_whenLampsReadTheLockOnlyIfAvailable() async throws {
		var work = [Int]()
		for loopCount in [1, 2, 4, 8, 16] {
			let modules = [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "Lock", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				] + (0..<loopCount).flatMap { loop in
					[
						"public protocol Light\(loop): AnyObject, Sendable {}",
						seamFixtureType(named: "Room\(loop)", isFinalClass: true, declarations: ["@Instantiated public let lock: Lock", "@Instantiated(fulfilledByType: \"Lamp\(loop)\") public let light: any Light\(loop)"], conformances: ", @unchecked Sendable"),
						seamFixtureType(named: "House\(loop)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room\(loop)>"], conformances: ", @unchecked Sendable"),
					]
				}),
				ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
					seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: (0..<loopCount).flatMap { ["@Instantiated public let houseBuilder\($0): Instantiator<House\($0)>", "@Instantiated public let roomBuilder\($0): SendableInstantiator<Room\($0)>"] }, conformances: ", @unchecked Sendable"),
				] + (0..<loopCount).map { loop in
					seamFixtureType(named: "Lamp\(loop)", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let lock: Lock?", "@Instantiated public let houseBuilder: Instantiator<House\(loop)>", "@Instantiated public let roomBuilder: SendableInstantiator<Room\(loop)>"], conformances: ", Light\(loop), @unchecked Sendable")
				}).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			work.append(totals.recorded.filter { $0.step == .sharingMarksOfOneFunction }.reduce(0) { $0 + $1.elementCount })
		}

		#expect(work == [10, 20, 40, 80, 160])
	}

	/// `Shop` opens N houses, whose lamps each lead back through a `Sendable` builder of their own and open one chain of N types
	/// that they share, which ends in a place. The search for a call that closes on the lamp ends at the first such call. A lamp
	/// builds its room’s builder before the chain’s in both property orders, since the room leads back to it, and the search goes
	/// down the chain first, so its work is 22 steps for each fill and 2 for each pair of a fill and a type of the chain.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsClosingsInWorkThatGrowsWithFills_whenFillsAndTheirSharedChainDoubleTogether(isChainOpenedFirst: Bool) async throws {
		var work = [[Int]]()
		for (fillCount, stepCount) in [(2, 2), (4, 2), (2, 4), (4, 4), (8, 8), (16, 16)] {
			let modules = [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: (0..<fillCount).flatMap { fill in
					[
						"public protocol Light\(fill): Sendable {}",
						seamFixtureType(named: "Room\(fill)", isFinalClass: true, declarations: ["@Instantiated public let light: any Light\(fill)"], conformances: ", @unchecked Sendable"),
						seamFixtureType(named: "House\(fill)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let roomBuilder: Instantiator<Room\(fill)>"], conformances: ", @unchecked Sendable"),
					]
				}),
				ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
					"public protocol Shading: Sendable {}",
					seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: (0..<fillCount).map { "@Instantiated public let houseBuilder\($0): Instantiator<House\($0)>" }, conformances: ", @unchecked Sendable"),
				] + (0..<fillCount).map { fill in
					let declarations = ["@Instantiated public let roomBuilder: SendableInstantiator<Room\(fill)>", "@Instantiated public let stepBuilder: Instantiator<Step0>"]
					return "@Instantiable(fulfillingAdditionalTypes: [(any Light\(fill)).self])" + seamFixtureType(named: "Lamp\(fill)", isFinalClass: true, declarations: isChainOpenedFirst ? declarations.reversed() : declarations, conformances: ", Light\(fill), @unchecked Sendable").dropFirst("@Instantiable".count)
				} + (0..<stepCount).map { step in
					seamFixtureType(named: "Step\(step)", isFinalClass: true, declarations: [step == stepCount - 1 ? "@Instantiated public let shade: any Shading" : "@Instantiated public let nextBuilder: Instantiator<Step\(step + 1)>"], conformances: ", @unchecked Sendable")
				}).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			work.append([fillCount, stepCount, totals.recorded.filter { $0.step == .findingSeamRouteChildren }.reduce(0) { $0 + $1.elementCount }])
		}

		#expect(work == [[2, 2, 52], [4, 2, 100], [2, 4, 64], [4, 4, 120], [8, 8, 304], [16, 16, 864]])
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

		// 104 for each further layer, though each doubles the ways: a straight line.
		#expect(workByLayerCount == [370, 474, 578, 682])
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

		#expect(workByLayerCount == [252, 332, 412, 492])
		#expect(entriesByLayerCount == [80, 112, 144, 176])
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

	/// The key stands outside every `@Sendable` function that makes a lamp, and no call of the loop hands it on, so no shade can
	/// read it, neither in a room nor in the shop’s own lamp, which the loop’s `@Sendable` function makes too.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueDeclaredOutsideSendableFunction_whenShadeReadsKeyOfShopHoldingLamp(houseBuilderIsSendable: Bool, reversed: Bool) async {
		let modules = Self.modulesOfShopHoldingLamp(houseBuilderIsSendable: houseBuilderIsSendable, shadeReadsKey: true, reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			// The places in the order in which the shop builds what leads to them.
			let places = [("light: any Light", "shadingOptionalSendableBuilder"), ("lamp: Lamp", "shadingOptionalBuilder")]
			return (reversed ? places.reversed() : places).map { built, builder in
				"""
				\(fixtures["App"]!["Shade.swift"]):12:5: error: `Shade` receives `key: Key?`, which `Shop` declares outside the `@Sendable` function that builds `\(built)`, and SafeDI hands the builder for `Lamp`’s `shade: (any Shading)?` (`shade` of `\(builder)`) only what that function binds. Instantiate `key` outside `Shop` and declare `@Received let key: Key` on `Shop`, so the builder’s caller reads its own, or declare an @Instantiable type that fulfills `Shading` in module `Store` or a module it lists among its SafeDI dependencies.
				\(fixtures["Store"]!["Shop.swift"]):\(reversed ? 11 : 13):5: note: `Shop` declares `key: Key` here.
				"""
			}.joined(separator: "\n")
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The lamp opens a loop of types that each open the next, a room and a chain of types that ends at the house, so every type of
	/// the chain stands beneath more and more of the loop's types.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_walksCycleFunctionBodiesInWorkThatGrowsWithLoopTimesChain_whenEveryTypeOfLoopOpensChainThatLeadsBackIntoFill() async throws {
		var workByLength = [Int]()
		for length in [2, 4, 8] {
			let modules = Self.modules(
				ofShopWith: "Instantiator<House>",
				shopsRoomBuilder: "SendableInstantiator<Room>",
				lamp: ["@Received public let note: Note", "@Instantiated public let stop0Builder: Instantiator<Stop0>", "@Instantiated public let shade: any Shading"],
				room: ["@Instantiated public let note: Note"],
				besideHouse: [seamFixtureType(named: "Note", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable")],
				beneathLamp: (0..<length).flatMap { index in
					let isLast = index == length - 1
					return [
						seamFixtureType(named: "Stop\(index)", isFinalClass: true, declarations: (isLast ? [] : ["@Instantiated public let stop\(index + 1)Builder: Instantiator<Stop\(index + 1)>"]) + ["@Instantiated public let roomBuilder: SendableInstantiator<Room>", "@Instantiated public let link0: Link0"], conformances: ", @unchecked Sendable"),
						seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: [isLast ? "@Instantiated public let houseBuilder: Instantiator<House>" : "@Instantiated public let link\(index + 1): Link\(index + 1)"], conformances: ", @unchecked Sendable"),
					]
				},
			)
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByLength.append(totals.recorded.filter { $0.step == .walkingCycleFunctionBodies }.reduce(0) { $0 + $1.elementCount })
		}

		// 4n² + 40n + 88: each type of the chain once per type of the loop above it, never once per way through them.
		#expect(workByLength == [184, 312, 664])
	}

	/// The lamp holds a chain of types that each open a house of their own, whose room the lamp lights and the shop opens too, so
	/// the chain and the rooms it leads back into grow together.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWaysBackIntoLoopInWorkThatGrowsWithTheRooms_whenEachTypeOfChainOpensRoomOfItsOwn() async throws {
		var workByRoomCount = [Int]()
		for roomCount in [2, 3, 4] {
			let indices = 0..<roomCount
			let modules = [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Light: Sendable {}",
					seamFixtureType(named: "Note", isFinalClass: true, declarations: [], conformances: ", @unchecked Sendable"),
				] + indices.flatMap { index in
					[
						seamFixtureType(named: "Room\(index)", isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Lamp\") public let light: LazilyInstantiated<any Light>", "@Instantiated public let note: Note"], conformances: ", @unchecked Sendable"),
						seamFixtureType(named: "House\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let room\(index)Builder: Instantiator<Room\(index)>"], conformances: ", @unchecked Sendable"),
					]
				}),
				ModuleFixture(name: "Store", packageName: "Shop", swiftFileContent: ([
					"public protocol Shading: Sendable {}",
					seamFixtureType(named: "Lamp", isFinalClass: true, declarations: ["@Received public let note: Note", "@Instantiated public let link0: Link0", "@Instantiated public let room0Builder: SendableInstantiator<Room0>", "@Instantiated public let shade: any Shading"], conformances: ", Light, @unchecked Sendable"),
					seamFixtureType(named: "Shop", isSeam: true, isFinalClass: true, declarations: indices.flatMap { ["@Instantiated public let house\($0)Builder: Instantiator<House\($0)>", "@Instantiated public let room\($0)Builder: SendableInstantiator<Room\($0)>"] }, conformances: ", @unchecked Sendable"),
				] + indices.map { index in
					seamFixtureType(named: "Link\(index)", isFinalClass: true, declarations: (index == roomCount - 1 ? [] : ["@Instantiated public let link\(index + 1): Link\(index + 1)"]) + ["@Instantiated public let house\(index)Builder: Instantiator<House\(index)>"], conformances: ", @unchecked Sendable")
				}).map { "import Feature\n\n" + $0 }, dependencies: ["Feature"]),
			]
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByRoomCount.append(totals.recorded.filter { $0.step == .findingEntriesOfGroupsJoinedByTwins }.reduce(0) { $0 + $1.elementCount })
		}

		// 32n − 8: the rooms found beneath each type are read once for the library, not once for each call.
		#expect(workByRoomCount == [56, 88, 120])
	}

	/// A later round enters the first library’s fill from a `@Sendable` function, so what each window reads outside it is asked
	/// of every fill around the window.
	@Test(arguments: [(everyPassageHasWindow: false, work: [760, 1_036, 1_588]), (everyPassageHasWindow: true, work: [1_044, 1_734, 3_570])])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsDeclarationsOutsideLaterRoundsInWorkThatGrowsWithPlacesTimesFillsAroundThem_whenFillsNest(app: (everyPassageHasWindow: Bool, work: [Int])) async throws {
		let workByFillCount = try await workOfNestedFills(of: .findingValuesOfLaterRounds, everyPassageHasWindow: app.everyPassageHasWindow)

		// Upper limits. Around one window they are a straight line, 138 more for each fill. With a window per fill they are a square,
		// where a straight line from the first two sizes would end at 3,114.
		#expect(zip(workByFillCount, app.work).allSatisfy { $0 <= $1 }, "\(workByFillCount) should be at most \(app.work)")
	}

	/// What the calls inside the fills around a window hide from it is asked of each of those fills, and the fills of the calls
	/// further in are the same for all of them.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesTheStatesInsideFillsOnce_whenEachNestedFillHasAWindow() async throws {
		let workByFillCount = try await workOfNestedFills(of: .makingStatesInsideFills, everyPassageHasWindow: true)

		// Each fill refers to the set of the fills around it, so a further one adds about as much, whatever the nesting: 2,112, 4,204
		// and 8,408 for 16, 32 and 64 fills. A list of the keys for each set was a square, 4n² + 56n + 124.
		#expect(workByFillCount == [204, 398, 808])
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

	/// How much of `step` a run of the tool records for 2, 4 and 8 fills in each other. The house holds a passage whose attic
	/// opens that passage’s own library again, and a chain of libraries whose passages each open the next, the last holding the
	/// attic too.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func workOfNestedFills(of step: GenerationWork.Step, everyPassageHasWindow: Bool) async throws -> [Int] {
		var workByFillCount = [Int]()
		for fillCount in [2, 4, 8] {
			let doors = (0...fillCount).flatMap { index in
				[
					"public protocol Hall\(index): Sendable {}",
					seamFixtureType(named: "Door\(index)", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"Passage\(index)\") public let hall\(index): any Hall\(index)"], conformances: ", @unchecked Sendable"),
				]
			}
			let passages = (0...fillCount).map { index in
				let beneath = index == 0 || index == fillCount
					? "@Instantiated public let attic: Attic"
					: "@Instantiated public let door\(index + 1)Builder: SendableInstantiator<Door\(index + 1)>"
				let window = everyPassageHasWindow || index == fillCount ? ["@Instantiated(onlyIfAvailable: true) public let window: (any Window)?"] : []
				return seamFixtureType(named: "Passage\(index)", isFinalClass: true, declarations: [beneath] + window, conformances: ", Hall\(index), @unchecked Sendable")
			}
			let modules = [
				ModuleFixture(name: "Doors", packageName: "Shop", swiftFileContent: doors),
				ModuleFixture(name: "Houses", packageName: "Shop", swiftFileContent: ([
					"public protocol Window: Sendable {}",
					seamFixtureType(named: "Attic", isFinalClass: true, declarations: ["@Instantiated public let door0Builder: SendableInstantiator<Door0>", "@Instantiated public let door1Builder: SendableInstantiator<Door1>"], conformances: ", @unchecked Sendable"),
					seamFixtureType(named: "House", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let passage0: Passage0"], conformances: ", @unchecked Sendable"),
				] + passages).map { "import Doors\n\n" + $0 }, dependencies: ["Doors"]),
			]
			let totals = GenerationWorkTotals()
			_ = try await GenerationWork.$observer.withValue(totals.observer) { [modules] in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			workByFillCount.append(totals.recorded.filter { $0.step == step }.reduce(0) { $0 + $1.elementCount })
		}
		return workByFillCount
	}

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
