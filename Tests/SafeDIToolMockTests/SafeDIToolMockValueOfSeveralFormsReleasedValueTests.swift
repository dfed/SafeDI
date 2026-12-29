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

/// Which value a mock hands a type that receives it only if available, where the mock holds the label in several forms or
/// takes it for another type, and whether a mock that reads a loop’s builder through a rename compiles. Each test compiles
/// a fixture and its generated mock with a program that prints what the types hold, and compares the print with published
/// SafeDI 2.4.6’s, unless the test says that 2.4.6 prints otherwise. Both orders of each type’s properties print the same. Under
/// `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes without judging.
struct SafeDIToolMockValueOfSeveralFormsReleasedValueTests: ~Copyable {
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

	/// `Door` and `Hall` build `Frame` under two labels on two loops of builders, and `Foyer` reads the builder of `Door`, which
	/// closes both, only under another name.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenMockedTypeReadsLoopsBuilderOnlyThroughRename(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Foyer", arguments: "generateMock: true", properties: [
					(#"@Received(fulfilledByDependencyNamed: "doorBuilder", ofType: Instantiator<Door>.self)"#, "entryBuilder", "Instantiator<Door>"),
					("@Received", "door", "Door"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "frameBuilder", "Instantiator<Frame>"),
				]),
				FixtureType("Frame", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
					("@Received", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "panelBuilder", "Instantiator<Frame>"),
					("@Received", "doorBuilder", "Instantiator<Door>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let foyer = Foyer.mock(safeDIOverrides: .init(doorBuilder: .init(name: "B"), hallBuilder: .init(panelBuilder: .init(name: "C"), name: "D"), door: .init(name: "A")))
			print(foyer.door.name, foyer.entryBuilder.instantiate().name)
			for frame in [foyer.door.frameBuilder.instantiate(), foyer.entryBuilder.instantiate().frameBuilder.instantiate()] {
			    let hall = frame.hallBuilder.instantiate()
			    print(frame.name, frame.doorBuilder.instantiate().name, hall.name, hall.panelBuilder.instantiate().name, hall.panelBuilder.instantiate().doorBuilder.instantiate().name, hall.doorBuilder.instantiate().name)
			}
			""",
			printed: #"""
			A B
			own A D C own B
			own B D C own B
			"""#,
		)
	}

	/// `Wing` declares the lamp that the mock takes, and every `Room` beneath a `Wing` gets it, also where a later round of the
	/// loop builds the `Room` and the `Wing` receives the builder of another. A `Room` beside every `Wing` gets the override.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadLoopMembersValue_whenMemberAlsoReceivesReadersBuilder(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Gallery", arguments: "generateMock: true", properties: [
					("@Instantiated", "wingBuilder", "Instantiator<Wing>"),
					("@Instantiated", "roomBuilder", "Instantiator<Room>"),
				]),
				FixtureType("Wing", properties: [
					("@Instantiated", "galleryBuilder", "Instantiator<Gallery>"),
					("@Instantiated", "lamp", "Lamp"),
					("@Received", "roomBuilder", "Instantiator<Room>"),
				]),
				FixtureType("Room", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for gallery in [Gallery.mock(lamp: Lamp("wing")), Gallery.mock(lamp: Lamp("wing"), safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    let wing = gallery.wingBuilder.instantiate()
			    let next = wing.galleryBuilder.instantiate()
			    let last = next.wingBuilder.instantiate()
			    print([gallery.roomBuilder.instantiate().lamp, wing.roomBuilder.instantiate().lamp, last.roomBuilder.instantiate().lamp, next.roomBuilder.instantiate().lamp, last.lamp, last.galleryBuilder.instantiate().roomBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "wing", "wing", "wing", "wing"]
			["override", "override", "wing", "wing", "wing", "wing"]
			"""#,
		)
	}

	/// The same where `Wing` receives nothing.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadLoopMembersValue_whenMemberReceivesNothing(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Gallery", arguments: "generateMock: true", properties: [
					("@Instantiated", "wingBuilder", "Instantiator<Wing>"),
					("@Instantiated", "roomBuilder", "Instantiator<Room>"),
				]),
				FixtureType("Wing", properties: [
					("@Instantiated", "galleryBuilder", "Instantiator<Gallery>"),
					("@Instantiated", "lamp", "Lamp"),
				]),
				FixtureType("Room", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for gallery in [Gallery.mock(lamp: Lamp("wing")), Gallery.mock(lamp: Lamp("wing"), safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    let wing = gallery.wingBuilder.instantiate()
			    let next = wing.galleryBuilder.instantiate()
			    let last = next.wingBuilder.instantiate()
			    print([gallery.roomBuilder.instantiate().lamp, next.roomBuilder.instantiate().lamp, last.lamp, last.galleryBuilder.instantiate().roomBuilder.instantiate().lamp].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "wing", "wing", "wing"]
			["override", "wing", "wing", "wing"]
			"""#,
		)
	}

	/// One function builds the `Stairs` beneath the `Wing` that declares a lamp and those beside it, and the `Cellar` in both
	/// declares one itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNearestDeclaringTypesValue_whenOneFunctionBuildsReaderBeneathAndBesideIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Tower", arguments: "generateMock: true", properties: [
					("@Instantiated", "wing", "Wing"),
					("@Instantiated", "stairs", "Stairs"),
				]),
				FixtureType("Wing", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "stairs", "Stairs"),
				]),
				FixtureType("Stairs", properties: [
					("@Instantiated", "room", "Room"),
					("@Instantiated", "cellar", "Cellar"),
				]),
				FixtureType("Cellar", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "room", "Room"),
				]),
				FixtureType("Room", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for tower in [Tower.mock(lamp: Lamp("wing")), Tower.mock(lamp: Lamp("wing"), safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    print([tower.stairs, tower.wing.stairs].flatMap { [$0.room.lamp, $0.cellar.lamp, $0.cellar.room.lamp] }.map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "wing", "wing", "wing", "wing", "wing"]
			["override", "wing", "wing", "wing", "wing", "wing"]
			"""#,
		)
	}

	/// `Tower` declares the lamp in a `Sendable` lazy wrapper and `Porch` reads it in the other lazy form, which only an override
	/// gives. The `Room` reads the lamp itself and gets the instance of the `Tower`’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadInstanceOfLazyWrapper_whenAnotherTypeReadsOtherWrapperBeneathSendableBuilders(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Tower", arguments: "generateMock: true", properties: [
					("@Instantiated", "wingBuilder", "SendableInstantiator<Wing>"),
					("@Instantiated", "lamp", "SendableLazilyInstantiated<Lamp>"),
					("@Received", "porch", "Porch"),
				]),
				FixtureType("Wing", properties: [
					("@Instantiated", "roomBuilder", "SendableInstantiator<Room>"),
				]),
				FixtureType("Porch", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<Lamp>?"),
				]),
				FixtureType("Room", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for tower in [Tower.mock(lamp: SendableLazilyInstantiated { Lamp("tower") }), Tower.mock(lamp: SendableLazilyInstantiated { Lamp("tower") }, safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    print(tower.wingBuilder.instantiate().roomBuilder.instantiate().lamp?.name ?? "nil", tower.porch.lamp?.instance.name ?? "nil")
			}
			""",
			printed: #"""
			tower nil
			tower override
			"""#,
		)
	}

	/// The same where `Tower` builds the `Room` itself. 2.4.6 hands that `Room` the override, or `nil` without one, though the
	/// `Tower` declares the lamp, as an app has it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadInstanceOfLazyWrapper_whenAnotherTypeReadsOtherWrapper(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Tower", arguments: "generateMock: true", properties: [
					("@Instantiated", "room", "Room"),
					("@Instantiated", "lamp", "SendableLazilyInstantiated<Lamp>"),
					("@Received", "porch", "Porch"),
				]),
				FixtureType("Porch", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<Lamp>?"),
				]),
				FixtureType("Room", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for tower in [Tower.mock(lamp: SendableLazilyInstantiated { Lamp("tower") }), Tower.mock(lamp: SendableLazilyInstantiated { Lamp("tower") }, safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    print(tower.room.lamp?.name ?? "nil", tower.porch.lamp?.instance.name ?? "nil")
			}
			""",
			printed: #"""
			tower nil
			tower override
			"""#,
		)
	}

	/// Nothing provides the value that the looping `Store` declares only if available, so only the test can set it, and every
	/// round of the loop reads what it set.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEveryRoundOfLoopItsUnprovidedValue_whenOverrideSetsIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Root", arguments: "generateMock: true", properties: [
					("@Instantiated", "storeBuilder", "Instantiator<Store>"),
				]),
				FixtureType("Store", properties: [
					("@Received", "storeBuilder", "Instantiator<Store>"),
					("@Instantiated(onlyIfAvailable: true)", "detecting", "(any Detecting)?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for root in [Root.mock(), Root.mock(safeDIOverrides: .init(detecting: Found()))] {
			    let store = root.storeBuilder.instantiate()
			    print(store.detecting is Found, store.storeBuilder.instantiate().detecting is Found)
			}
			""",
			printed: """
			false false
			true true
			""",
		)
	}

	/// The same without a loop.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypeItsUnprovidedValue_whenOverrideSetsIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Root", arguments: "generateMock: true", properties: [
					("@Instantiated", "store", "Store"),
				]),
				FixtureType("Store", properties: [
					("@Instantiated(onlyIfAvailable: true)", "detecting", "(any Detecting)?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for root in [Root.mock(), Root.mock(safeDIOverrides: .init(detecting: Found()))] {
			    print(root.store.detecting is Found)
			}
			""",
			printed: """
			false
			true
			""",
		)
	}

	/// `Cabinet` renames the lamp it requires to a protocol under the same label, so every `Shelf` beneath it reads the renamed
	/// lamp, however the `Drawer` between them is built.
	@Test(arguments: [false, true], ["Drawer", "Instantiator<Drawer>", "SendableInstantiator<Drawer>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadRenamedValue_whenRenameKeepsLabelOfTypeItReads(reversesProperties: Bool, drawerType: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("House", arguments: "generateMock: true", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					(#"@Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self)"#, "lamp", "any Glowing"),
					("@Instantiated", drawerType == "Drawer" ? "drawer" : "drawerBuilder", drawerType),
				]),
				FixtureType("Drawer", properties: [
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "(any Glowing)?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let house = House.mock(lamp: Lamp("house"))
			print(house.cabinet.lamp.name, house.cabinet.\(drawerType == "Drawer" ? "drawer" : "drawerBuilder.instantiate()").shelf.lamp?.name ?? "nil")
			""",
			printed: "house house",
		)
	}

	/// The same where the `Drawer` builds itself again, in every round.
	@Test(arguments: [false, true], ["Instantiator<Drawer>", "SendableInstantiator<Drawer>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEveryRoundOfLoopRenamedValue_whenRenameKeepsLabelOfTypeItReads(reversesProperties: Bool, drawerType: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("House", arguments: "generateMock: true", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					(#"@Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self)"#, "lamp", "any Glowing"),
					("@Instantiated", "drawerBuilder", drawerType),
				]),
				FixtureType("Drawer", properties: [
					("@Instantiated", "shelf", "Shelf"),
					("@Received", "drawerBuilder", drawerType),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "(any Glowing)?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let drawer = House.mock(lamp: Lamp("house")).cabinet.drawerBuilder.instantiate()
			print(drawer.shelf.lamp?.name ?? "nil", drawer.drawerBuilder.instantiate().shelf.lamp?.name ?? "nil")
			""",
			printed: "house house",
		)
	}

	/// `Screen` receives a lamp only if available, and `Row` beneath it instantiates one that nothing builds, so `mock()` takes
	/// that one for `Row`. `Store` stands beside `Screen`: it and its `Box` get what `Screen` gets, not the lamp of `Row`,
	/// which is the nearest for a `Screen` that `Row` builds again.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadOverride_whenTypeBesideItsReaderRequiresValueItself(reversesProperties: Bool, buildsScreenAgain: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "rowBuilder", "Instantiator<Row>"),
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Row", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Received", "store", "Store"),
				] + (buildsScreenAgain ? [("@Instantiated", "screenBuilder", "Instantiator<Screen>")] : [])),
				FixtureType("Store", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "box", "Box"),
				]),
				FixtureType("Box", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp_Lamp: Lamp("row")), Screen.mock(lamp_Lamp: Lamp("row"), safeDIOverrides: .init(lamp: Lamp("override")))] {
			    let row = screen.rowBuilder.instantiate()
			    print([screen.lamp, row.store.lamp, row.store.box.lamp, row.lamp].map { $0?.name ?? "nil" })
			\(buildsScreenAgain ? """
			    let next = row.screenBuilder.instantiate()
			    let last = next.rowBuilder.instantiate()
			    print([next.lamp, last.store.lamp, last.store.box.lamp, last.lamp].map { $0?.name ?? "nil" })
			""" : "")
			}
			""",
			printed: buildsScreenAgain
				? #"""
				["nil", "nil", "nil", "row"]
				["row", "nil", "nil", "row"]
				["override", "override", "override", "row"]
				["row", "override", "override", "row"]
				"""#
				: #"""
				["nil", "nil", "nil", "row"]
				["override", "override", "override", "row"]
				"""#,
		)
	}

	/// The mocked `Screen` reads the lamp only if available and builds `Row` in a `@Sendable` function, where `Row` requires the
	/// label as a protocol. `Store` declares the lamp itself, and nothing provides it, so it gets what the test sets.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypeItsUnprovidedValue_whenMockedTypeReadsItsLabelAndBuildsSendableRow(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received", "store", "Store"),
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "rowBuilder", "SendableInstantiator<Row>"),
				]),
				FixtureType("Row", properties: [
					("@Received", "lamp", "any Glowing"),
				]),
				FixtureType("Store", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp_Glowing: Lamp("row")), Screen.mock(lamp_Glowing: Lamp("row"), safeDIOverrides: .init(lamp: Lamp("override")))] {
			    print(screen.rowBuilder.instantiate().lamp.name, screen.store.lamp?.name ?? "nil")
			}
			""",
			printed: """
			row nil
			row override
			""",
		)
	}

	/// `Screen` and `Row` each instantiate a lamp that nothing builds, so `mock()` takes one for them. `Store` between them
	/// instantiates its own only if available: in every round it gets what the test sets, never the lamp of `Screen` or `Row`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypeItsUnprovidedValue_whenTypesAroundItRequireTheirOwn(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "storeBuilder", "Instantiator<Store>"),
				]),
				FixtureType("Store", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "rowBuilder", "Instantiator<Row>"),
				]),
				FixtureType("Row", properties: [
					("@Instantiated", "lamp", "Lamp"),
					("@Instantiated", "storeBuilder", "Instantiator<Store>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp_Lamp: Lamp("own")), Screen.mock(lamp_Lamp: Lamp("own"), safeDIOverrides: .init(lamp: Lamp("override")))] {
			    let store = screen.storeBuilder.instantiate()
			    let row = store.rowBuilder.instantiate()
			    print(screen.lamp.name, store.lamp?.name ?? "nil", row.lamp.name, row.storeBuilder.instantiate().lamp?.name ?? "nil")
			}
			""",
			printed: """
			own nil own nil
			own override own override
			""",
		)
	}

	/// `Shelf`, in the cabinet or beside it, requires the lamp, so the mock takes it and hands it to the cabinet too. `Alarm`
	/// in the cabinet instantiates another type under the label, and so needs nothing of it from above.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueMockTakes_whenTypeBeneathItInstantiatesAnotherTypeOfLabel(reversesProperties: Bool, isShelfInCabinet: Bool) async throws {
		let shelf = ("@Instantiated", "shelf", "Shelf")
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				] + (isShelfInCabinet ? [] : [shelf])),
				FixtureType("Cabinet", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "alarm", "Alarm"),
				] + (isShelfInCabinet ? [shelf] : [])),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Instantiated", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp: Lamp("shelf"), lamp_Detecting: Found())
			let cabinet = screen.cabinetBuilder.instantiate()
			print(cabinet.lamp?.name ?? "nil", \(isShelfInCabinet ? "cabinet" : "screen").shelf.lamp.name, cabinet.alarm.lamp is Found)
			""",
			printed: "shelf shelf true",
		)
	}

	/// The same, but `Alarm` receives the other type, so the declaration above the cabinet gives the label as that type.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNil_whenTypeBeneathItReceivesAnotherTypeOfLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				]),
				FixtureType("Cabinet", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let cabinet = Screen.mock(lamp_Lamp: Lamp("shelf"), lamp_Detecting: Found()).cabinetBuilder.instantiate()
			print(cabinet.lamp?.name ?? "nil", cabinet.shelf.lamp.name, cabinet.alarm.lamp is Found)
			""",
			printed: "nil shelf true",
		)
	}

	/// `Alarm` stands beside `Reader` and requires the label as another type, and `Shelf` requires it in the reader’s form.
	/// What a type beside the reader needs takes nothing from the reader, wherever `Shelf` stands above it or beside it.
	@Test(arguments: [false, true], ["Cabinet", "Screen"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueMockTakes_whenTypeBesideReaderReceivesAnotherTypeOfLabel(reversesProperties: Bool, typeThatBuildsShelf: String) async throws {
		let shelf = ("@Instantiated", "shelf", "Shelf")
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
				] + (typeThatBuildsShelf == "Screen" ? [shelf] : [])),
				FixtureType("Cabinet", properties: [
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "reader", "Reader"),
				] + (typeThatBuildsShelf == "Cabinet" ? [shelf] : [])),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp_Lamp: Lamp("shelf"), lamp_Detecting: Found())
			print(screen.cabinet.reader.lamp?.name ?? "nil", screen.\(typeThatBuildsShelf == "Screen" ? "" : "cabinet.")shelf.lamp.name)
			""",
			printed: "shelf shelf",
		)
	}

	/// The same, but `Reader` builds the cabinet again, so `Alarm` stands beneath the reader too and decides the label’s form.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNil_whenLoopLeadsFromReaderToReceiverOfAnotherType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let reader = Screen.mock(lamp_Lamp: Lamp("shelf"), lamp_Detecting: Found()).cabinet.reader
			let nextCabinet = reader.cabinetBuilder.instantiate()
			print(reader.lamp?.name ?? "nil", nextCabinet.reader.lamp?.name ?? "nil", nextCabinet.shelf.lamp.name)
			""",
			printed: "nil nil shelf",
		)
	}

	/// `Alarm` requires `part` as another protocol, which the mock takes as a parameter of its own. `Sign` beside it reads
	/// `part` only if available, by value or lazily, and gets the override in both forms.
	@Test(arguments: [false, true], ["(any Glowing)?", "LazilyInstantiated<any Glowing>?"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadOverride_whenSiblingRequiresLabelAsOtherProtocol(reversesProperties: Bool, signPartType: String) async throws {
		let isLazy = signPartType.hasPrefix("LazilyInstantiated")
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Street", arguments: "generateMock: true", properties: [
					("@Instantiated", "houseBuilder", "Instantiator<House>"),
				]),
				FixtureType("House", properties: [
					("@Instantiated", "alarm", "LazilyInstantiated<Alarm>"),
					("@Instantiated", "sign", "Sign"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "part", "(any Detecting)?"),
				]),
				FixtureType("Sign", properties: [
					("@Received(onlyIfAvailable: true)", "part", signPartType),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for street in [Street.mock(part_Detecting: Found()), Street.mock(part_Detecting: Found(), safeDIOverrides: .init(part: Lamp("override")))] {
			    let house = street.houseBuilder.instantiate()
			    print(house.alarm.instance.part is Found, house.sign.part?\(isLazy ? ".instance" : "").name ?? "nil")
			}
			""",
			printed: """
			true nil
			true override
			""",
		)
	}

	/// `Room` receives a `Folder` labeled `mark` through a rename, and the `Page` in the folder requires a `Mark` under the same
	/// label, which the mock builds. A `Card` that `Room` builds reads that `Mark`, which a test can set. The `Card` of its
	/// `Tray` stands beneath `Room`’s own declaration of the label, a `Folder`, and gets none.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueItBuilds_whenMockedTypeRenamesAnotherTypeOfItsLabel() async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Room", arguments: "generateMock: true", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Folder.self)"#, "folder", "Folder"),
					("@Instantiated", "card", "Card"),
					("@Instantiated", "tray", "Tray"),
				]),
				FixtureType("Folder", properties: [
					("@Instantiated", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Tray", properties: [
					("@Instantiated", "card", "Card"),
				]),
				FixtureType("Card", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
			],
			reversesProperties: false,
			running: """
			for room in [Room.mock(), Room.mock(safeDIOverrides: .init(mark_Mark: .init(name: "set")))] {
			    print(room.folder.page.mark.name, room.card.mark === room.folder.page.mark, room.tray.card.mark == nil)
			}
			""",
			printed: """
			own true true
			set true true
			""",
		)
	}

	/// `Screen` receives the label as a builder or as another type, and `Page` in the folder requires a `Mark`, which the mock
	/// builds. The folder reads that `Mark`, which a test can set.
	@Test(arguments: [false, true], ["Instantiator<Mark>", "Stamp"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueItBuilds_whenMockedTypeReceivesAnotherFormOfItsLabel(reversesProperties: Bool, formOfScreen: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received", "mark", formOfScreen),
					("@Instantiated", "folderBuilder", "Instantiator<Folder>"),
				]),
				FixtureType("Folder", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Received", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Stamp", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: .init(name: "set")))] {
			    let folder = screen.folderBuilder.instantiate()
			    print(folder.page.mark.name, folder.mark === folder.page.mark)
			}
			""",
			printed: """
			own true
			set true
			""",
		)
	}

	/// `Shelf` requires a lazy `Mark`, so the mock makes a wrapper, and `Alarm` requires another type under the label. `Folder`,
	/// which builds both, reads a `Mark` only if available: the wrapper’s instance is not what it asks for.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNil_whenMockBuildsValueOnlyInLazyWrapperBesideAnotherType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "folderBuilder", "Instantiator<Folder>"),
				]),
				FixtureType("Folder", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "shelf", "Shelf"),
					("@Instantiated", "alarm", "Alarm"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "mark", "LazilyInstantiated<Mark>"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "mark", "Stamp"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Stamp", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let folder = Screen.mock().folderBuilder.instantiate()
			print(folder.mark?.name ?? "nil", folder.shelf.mark.instance.name, folder.alarm.mark.name)
			""",
			printed: "nil own own",
		)
	}

	/// `Folder` stands beneath `Cabinet`, which the mocked type builds, and `Alarm` in the folder requires another type under
	/// the label. `Cabinet` gets the `Mark` that the mock builds for `Page`, where it reads one, and the folder gets none.
	/// So it is where the mock is public and takes the `Mark` as a parameter.
	@Test(arguments: [false, true], [(false, "true"), (true, "true"), (false, ".public"), (true, ".public")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNil_whenTypeBetweenBuildsReaderThatBuildsReceiverOfAnotherType(reversesProperties: Bool, form: (cabinetReadsMark: Bool, ofMock: String)) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: \(form.ofMock)", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: (form.cabinetReadsMark ? [("@Received(onlyIfAvailable: true)", "mark", "Mark?")] : []) + [
					("@Instantiated", "folder", "Folder"),
					("@Received", "page", "Page"),
				]),
				FixtureType("Folder", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "alarm", "Alarm"),
				]),
				FixtureType("Page", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "mark", "Stamp"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Stamp", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let cabinet = Screen.mock().cabinet
			print(\(form.cabinetReadsMark ? "cabinet.mark === cabinet.page.mark" : "true"), cabinet.folder.mark?.name ?? "nil", cabinet.folder.alarm.mark.name)
			""",
			printed: "true nil own",
		)
	}

	/// `Row` in the panel needs the label as a builder, so an app gives `Panel`, which receives a `Mark` only if available,
	/// `nil`. A public mock takes a `Mark` for `Badge`, beside the panel or in it, and hands it to no `Panel`, as published SafeDI
	/// 2.4.6. The mocked type builds the panel, or `Hall` beneath it does.
	@Test(arguments: [false, true], [(isBadgeInPanel: false, isPanelInHall: false), (true, false), (false, true), (true, true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNoValuePublicMockTakes_whenTypeBeneathItsReaderNeedsLabelAsBuilder(reversesProperties: Bool, form: (isBadgeInPanel: Bool, isPanelInHall: Bool)) async throws {
		let badge = [("@Instantiated", "badge", "Badge")]
		let panel = [("@Instantiated", "panel", "Panel")]
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: (form.isPanelInHall ? [("@Instantiated", "hall", "Hall")] : panel) + (form.isBadgeInPanel ? [] : badge)),
				FixtureType("Hall", properties: panel),
				FixtureType("Panel", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "row", "Row"),
				] + (form.isBadgeInPanel ? badge : [])),
				FixtureType("Row", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
				]),
				FixtureType("Badge", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let mark = Mark()
			let screen = Screen.mock(mark_Mark: mark)
			let panel = screen.\(form.isPanelInHall ? "hall." : "")panel
			print(panel.mark == nil, \(form.isBadgeInPanel ? "panel" : "screen").badge.mark === mark)
			""",
			printed: "true true",
		)
	}

	/// `Other` closes a loop and needs the label as a builder, so an app gives the reader beneath `Middle` `nil`. No type beneath
	/// the reader itself needs the builder, so a public mock hands the reader the `Mark` it takes in every round, as published
	/// SafeDI 2.4.6.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLaterRoundsValuePublicMockTakes_whenTypeInLoopNeedsLabelAsBuilder(reversesProperties: Bool, isRenamed: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: [
					("@Instantiated", "middle", "Middle"),
				]),
				FixtureType("Middle", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "other", "Other"),
				]),
				FixtureType("Reader", properties: [
					isRenamed
						? ("@Received(fulfilledByDependencyNamed: \"mark\", ofType: Mark.self, onlyIfAvailable: true)", "own", "Mark?")
						: ("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "screenBuilder", "SendableInstantiator<Screen>"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let mark = Mark()
			let screen = Screen.mock(mark_Mark: mark)
			let nextScreen = screen.middle.other.screenBuilder.instantiate()
			let lastScreen = nextScreen.middle.other.screenBuilder.instantiate()
			print([screen, nextScreen, lastScreen].map { $0.middle.reader.\(isRenamed ? "own" : "mark") === mark })
			""",
			printed: "[true, true, true]",
		)
	}

	/// In a loop of plain builders, `Ring1` or `Ring2` needs the label as a builder. A reader beneath that type gets `nil`, and one
	/// above it gets the `Mark` that the public mock takes. In a later round the type that the loop’s builder builds gives its
	/// own reader `nil`, and hands the `Mark` on to `Ring1`, which the mock hands it in the first round too. So does published
	/// SafeDI 2.4.6. That a type of the loop has a mock too changes none of it. `print` writes a word per round: the readers of
	/// `Screen`, `Ring1` and `Ring2`.
	@Test(arguments: [
		(needing: "Ring1", closedAt: "Screen", printed: "100 000 000"),
		(needing: "Ring1", closedAt: "Ring1", printed: "100 00 00"),
		(needing: "Ring2", closedAt: "Screen", printed: "110 010 010"),
		(needing: "Ring2", closedAt: "Ring1", printed: "110 00 00"),
	], [(false, nil), (true, nil), (false, "Ring1"), (true, "Ring2")] as [(reversesProperties: Bool, secondMock: String?)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderBeneathTypeNeedingLabelAsBuilderNothing_whenPlainBuilderClosesLoop(form: (needing: String, closedAt: String, printed: String), variant: (reversesProperties: Bool, secondMock: String?)) async throws {
		let reader = [("@Instantiated", "reader", "Reader")]
		func needed(by type: String) -> [(String, String, String)] {
			form.needing == type ? [("@Received", "mark", "Instantiator<Mark>")] : []
		}
		func mockArgument(of type: String) -> String {
			variant.secondMock == type ? "generateMock: true" : ""
		}
		let startsAtScreen = form.closedAt == "Screen"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: reader + [
					("@Instantiated", "ring1", "Ring1"),
				]),
				FixtureType("Ring1", arguments: mockArgument(of: "Ring1"), properties: needed(by: "Ring1") + reader + [
					("@Instantiated", "ring2", "Ring2"),
				]),
				FixtureType("Ring2", arguments: mockArgument(of: "Ring2"), properties: needed(by: "Ring2") + reader + [
					("@Instantiated", "againBuilder", "Instantiator<\(form.closedAt)>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: variant.reversesProperties,
			running: """
			let mark = Mark()
			let screen = Screen.mock(mark_Mark: mark)
			let next = screen.ring1.ring2.againBuilder.instantiate()
			let last = next.\(startsAtScreen ? "ring1." : "")ring2.againBuilder.instantiate()
			func marks(_ ring1: Ring1, _ mark: Mark) -> String {
				(ring1.reader.mark === mark ? "1" : "0") + (ring1.ring2.reader.mark === mark ? "1" : "0")
			}
			func marks(_ screen: Screen, _ mark: Mark) -> String {
				(screen.reader.mark === mark ? "1" : "0") + marks(screen.ring1, mark)
			}
			print(marks(screen, mark), marks(next, mark), marks(last, mark))
			""",
			printed: form.printed,
		)
	}

	/// The loop returns to a type above the one that needs the label as a builder. `Ring3`, beneath that one, has a mock of its
	/// own, which is handed the `Mark` that its readers read. It isn’t public, and the public mock of `Screen` gives the readers
	/// `nil` from there on, as published SafeDI 2.4.6 does. `print` writes a word per round: the readers of `Screen` and the rings.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderInLaterRoundNothing_whenLastTypeOfPublicMocksLoopHasMockToo(reversesProperties: Bool) async throws {
		let reader = [("@Instantiated", "reader", "Reader")]
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: reader + [
					("@Instantiated", "ring1", "Ring1"),
				]),
				FixtureType("Ring1", properties: reader + [
					("@Instantiated", "ring2", "Ring2"),
				]),
				FixtureType("Ring2", properties: [("@Received", "mark", "Instantiator<Mark>")] + reader + [
					("@Instantiated", "ring3", "Ring3"),
				]),
				FixtureType("Ring3", arguments: "generateMock: true", properties: reader + [
					("@Instantiated", "againBuilder", "Instantiator<Ring1>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let mark = Mark()
			let screen = Screen.mock(mark_Mark: mark)
			let next = screen.ring1.ring2.ring3.againBuilder.instantiate()
			let last = next.ring2.ring3.againBuilder.instantiate()
			func marks(_ ring: Ring1, _ mark: Mark) -> String {
				[ring.reader, ring.ring2.reader, ring.ring2.ring3.reader].map { $0.mark === mark ? "1" : "0" }.joined()
			}
			print((screen.reader.mark === mark ? "1" : "0") + marks(screen.ring1, mark), marks(next, mark), marks(last, mark))
			""",
			printed: "1100 000 000",
		)
	}

	/// The same, but `Alarm` stands beside the folder, which then needs nothing in another form and gets the `Mark`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueItBuilds_whenTypeBetweenBuildsReaderBesideReceiverOfAnotherType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "room", "Room"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					("@Instantiated", "folder", "Folder"),
					("@Instantiated", "alarm", "Alarm"),
					("@Received", "page", "Page"),
				]),
				FixtureType("Folder", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Page", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "mark", "Stamp"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Stamp", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let cabinet = Screen.mock().room.cabinet
			print(cabinet.folder.mark === cabinet.page.mark, cabinet.alarm.mark.name)
			""",
			printed: "true own",
		)
	}

	/// `Screen` instantiates a lamp only if available, and nothing provides it. The lamp that `mock()` takes is for `Shelf`,
	/// so `Screen` gets none. Published SafeDI 2.4.6’s mock compiles in one of the two orders.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsMockedTypeNil_whenItsUnprovidedValueHasLabelTypeBeneathRequires(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				]),
				FixtureType("Cabinet", properties: [
					("@Received", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp: Lamp("shelf"))
			print(screen.lamp?.name ?? "nil", screen.cabinetBuilder.instantiate().shelf.lamp.name)
			""",
			printed: "nil shelf",
		)
	}

	/// `Screen` is forwarded a lamp or none, and `Vault` declares one that nothing provides. The forwarded lamp isn’t `Vault`’s, so
	/// `Vault` and `Shelf`, which reads the lamp beneath it, get none. The override that `Reader` receives stands for `Vault`’s lamp
	/// too, and reaches both. Where a `@Sendable` function builds `Vault`, `Vault` gets `nil`, and so does `Shelf`, which should get
	/// the override: published SafeDI 2.4.6 hands it to `Shelf` in both forms, and `nil` to `Vault`. It hands `Reader` no forwarded
	/// lamp, though an app does.
	@Test(arguments: [false, true], ["Vault", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenMockedTypeIsForwardedValueOfItsLabel(reversesProperties: Bool, formOfVault: String) async throws {
		let isBuiltByScreen = formOfVault == "Vault"
		let valueOfVault = isBuiltByScreen ? "override" : "nil"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Forwarded", "lamp", "Lamp?"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", isBuiltByScreen ? "vault" : "vaultBuilder", formOfVault),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "lamp", ofType: Lamp.self, onlyIfAvailable: true)"#, "mine", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp: Lamp("forwarded")), Screen.mock(lamp: Lamp("forwarded"), safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    let vault = \(isBuiltByScreen ? "screen.vault" : "screen.vaultBuilder.instantiate()")
			    print([screen.reader.mine, vault.lamp, vault.shelf.lamp].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["forwarded", "nil", "nil"]
			["override", "\#(valueOfVault)", "override"]
			"""#,
			placesLeftNil: isBuiltByScreen ? [] : [5],
		)
	}

	/// `Cabinet` builds `Alarm`, which needs the label as another type, so `Cabinet` gets no lamp. `Holder` builds nothing that
	/// does, and gets the lamp that the mock takes for `Shelf`. A `Holder` that reads the lazy form reads another value than
	/// `Cabinet` does, which guards that the lamp `Cabinet` doesn’t get takes nothing from its neighbour.
	@Test(arguments: [false, true], ["Lamp", "LazilyInstantiated<Lamp>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueMockTakes_whenOnlyTypeThatBuildsItsReaderNeedsAnotherTypeOfLabel(reversesProperties: Bool, formOfLamp: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Cabinet", properties: [
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "holder", "Holder"),
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Holder", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "\(formOfLamp)?"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", formOfLamp),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let cabinet = Screen.mock(lamp_Lamp: Lamp("set"), lamp_Detecting: Found()).cabinet
			print(cabinet.lamp?.name ?? "nil", cabinet.holder.lamp?\(formOfLamp == "Lamp" ? "" : ".instance").name ?? "nil")
			""",
			printed: "nil set",
		)
	}

	/// `Screen` is forwarded a lazy lamp or none, and `Reader`, which builds another `Screen`, reads it only if available under
	/// another name. An override comes before the forwarded lamp, for `Screen` too. With no override published SafeDI 2.4.6
	/// hands `Screen` and `Reader` no lamp, though an app hands them the forwarded one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsForwardedLazyValue_whenNoOverrideIsSetAndReaderRenamesIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Forwarded", "lamp", "LazilyInstantiated<Lamp>?"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "lamp", ofType: LazilyInstantiated<Lamp>.self, onlyIfAvailable: true)"#, "mine", "LazilyInstantiated<Lamp>?"),
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp: nil), Screen.mock(lamp: LazilyInstantiated { Lamp("forwarded") }), Screen.mock(lamp: LazilyInstantiated { Lamp("forwarded") }, safeDIOverrides: .init(lamp_Lamp: Lamp("override")))] {
			    let next = screen.reader.screenBuilder.instantiate(LazilyInstantiated { Lamp("next") })
			    print([screen.lamp, screen.reader.mine, next.lamp, next.reader.mine].map { $0?.instance.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "next", "next"]
			["forwarded", "forwarded", "next", "next"]
			["override", "override", "next", "next"]
			"""#,
		)
	}

	/// `Pinned` makes the mock build a `Mark`, and `Other`, beneath `Owner`, needs the label as a builder. Then `Owner` gets the
	/// mark under its own label, and none where it renames it, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsRenamedOptionalReadNil_whenTypeBeneathItsReaderNeedsLabelInAnotherForm(reversesProperties: Bool, isRenamed: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					isRenamed ? (#"@Received(fulfilledByDependencyNamed: "mark", ofType: Mark.self, onlyIfAvailable: true)"#, "mine", "Mark?") : ("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "pinned", "Pinned"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "other", "Other"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "Instantiator<Mark>"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let owner = Screen.mock().owner
			print(owner.\(isRenamed ? "mine" : "mark")?.name ?? "nil", owner.reader.mark?.name ?? "nil", owner.pinned.mark.name)
			""",
			printed: isRenamed ? "nil nil own" : "own nil own",
		)
	}

	/// The label also names a `Sendable` builder of `Owner`, which `Pinned` needs. A `@Sendable` function that captured the
	/// `Mark`, or a lazy wrapper around it, wouldn’t compile, so the `Reader` of an `Owner` that this builder makes gets none,
	/// as from published SafeDI 2.4.6. The `Reader` of the first `Owner` gets it, where the mock makes it for `Vault` and
	/// where only a test that sets the override gives it.
	@Test(arguments: [false, true], [("Mark", false), ("Mark", true), ("LazilyInstantiated<Mark>", false), ("LazilyInstantiated<Mark>", true)])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNothing_whenSendableBuilderOfSameLabelMakesItsOwner(reversesProperties: Bool, form: (ofReader: String, isMadeByMock: Bool)) async throws {
		let (formOfReader, isMadeByMock) = form
		let access = formOfReader == "Mark" ? "mark?.name" : "mark?.instance.name"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "pinned", "Pinned"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "\(formOfReader)?"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "mark", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Vault", properties: [
					isMadeByMock ? ("@Received", "mark", "LazilyInstantiated<Mark>") : ("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: \(isMadeByMock ? #".init(name: "set")"# : #"Mark(name: "set")"#)))] {
			    print(screen.owner.reader.\(access) ?? "nil", screen.owner.pinned.mark.instantiate().reader.\(access) ?? "nil")
			}
			""",
			printed: """
			\(isMadeByMock ? "own" : "nil") nil
			set nil
			""",
		)
	}

	/// The label also names a `Sendable` builder of `Screen`, which `Shelf` needs. The function that makes each `Panel` is
	/// `@Sendable` whichever builder opens it, and takes the override for the `Reader` of the first. So a test’s `Lamp` has to
	/// be `Sendable` anyway, and it reaches the `Reader` in every round, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToEveryRound_whenSendableBuilderOfSameLabelReopensLoopWhoseSendableFunctionTakesIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "panelBuilder", "SendableInstantiator<Panel>"),
				]),
				FixtureType("Panel", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "SendableInstantiator<Screen>"),
					("@Instantiated", "nextBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))] {
			    let panel = screen.panelBuilder.instantiate()
			    let shelf = panel.shelfBuilder.instantiate()
			    let panels = [panel, shelf.lamp.instantiate().panelBuilder.instantiate(), shelf.nextBuilder.instantiate().panelBuilder.instantiate()]
			    print(panels.map { $0.reader.lamp?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil"]
			["set", "set", "set"]
			"""#,
		)
	}

	/// The label also names a `Sendable` builder of `Owner`, which `Pinned` needs. The `@Sendable` function that makes `Other`
	/// takes the override for its own `Reader`, so a test’s `Lamp` has to be `Sendable` anyway, and it reaches the `Reader` of
	/// an `Owner` that the label’s builder makes, as from published SafeDI 2.4.6. That release writes the `Reader` of both types
	/// once, so the `Owner`’s gets the override also where `Other` needs the builder itself, and so has none for its own.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeMadeBySendableBuilderOfSameLabel_whenSendableFunctionBuildsSameReader(otherNeedsBuilder: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "pinned", "Pinned"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "lamp", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Other", properties: [
					("@Instantiated", "reader", "Reader"),
				] + (otherNeedsBuilder ? [("@Received", "lamp", "SendableInstantiator<Owner>")] : [])),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))] {
			    let readers = [screen.owner.reader, screen.otherBuilder.instantiate().reader, screen.owner.pinned.lamp.instantiate().reader]
			    print(readers.map { $0.lamp?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil"]
			["set", "\#(otherNeedsBuilder ? "nil" : "set")", "set"]
			"""#,
		)
	}

	/// As above, but in a public mock, where published SafeDI 2.4.6 writes the `Reader` of `Owner` and of `Other` apart. The
	/// `@Sendable` function that makes the label’s `Owner` builds its `Reader` without the value, since `Other`, which needs the
	/// builder itself, has none for its own either. So the mock also compiles with a value that isn’t `Sendable`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValuePublicMockTakesToTypeMadeBySendableBuilderOfSameLabel_whenSendableFunctionBuildsSameReader(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: [
					("@Instantiated", "owner", "Owner"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "pinned", "Pinned"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "lamp", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Other", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Received", "lamp", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(lamp_Lamp: Lamp("set"))] {
			    let readers = [screen.owner.reader, screen.otherBuilder.instantiate().reader, screen.owner.pinned.lamp.instantiate().reader]
			    print(readers.map { $0.lamp?.name ?? "nil" })
			}
			""",
			printed: """
			["nil", "nil", "nil"]
			["set", "nil", "nil"]
			""",
		)
	}

	/// `Other` builds its `Reader` under another label than `Owner` does, so published SafeDI 2.4.6 writes the two apart and
	/// gives the `Reader` of an `Owner` that the label’s builder makes `nil`, though a test set the value. The function that
	/// makes `Other` takes the override there too, so a mock that hands it on asks nothing more of `Lamp`, and does.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeMadeBySendableBuilderOfSameLabel_whenSendableFunctionBuildsReaderUnderAnotherLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "pinned", "Pinned"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "lamp", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Other", properties: [
					("@Instantiated", "peek", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))] {
			    let readers = [screen.owner.reader, screen.otherBuilder.instantiate().peek, screen.owner.pinned.lamp.instantiate().reader]
			    print(readers.map { $0.lamp?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil"]
			["set", "set", "set"]
			"""#,
		)
	}

	/// `Owner`, `Other` and the `Sendable` builder form a loop, and `Other` needs the label as a builder. A `@Sendable` function
	/// that captured the override would not compile with a `Mark` that isn’t `Sendable`, which SafeDI can’t see, so later rounds
	/// get none. The first `Owner` gets none either, since `Other` beneath it needs the label in another form, and its `Reader`
	/// gets it. All as from published SafeDI 2.4.6.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToLaterRounds_whenSendableBuilderInLoopCapturesIt(reversesProperties: Bool, areSendable: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "backBuilder", "Instantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: areSendable,
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    let back = screen.owner.otherBuilder.instantiate().backBuilder.instantiate()
			    print([screen.owner.mark?.name, screen.owner.reader.mark?.name, back.mark?.name, back.reader.mark?.name].map { $0 ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil", "nil"]
			["nil", "set", "nil", "nil"]
			"""#,
		)
	}

	/// `Middle` stands between the mocked type and the `Sendable` builder of `Feed`, and `Client` beneath `Feed` needs the
	/// label as a value. The `@Sendable` function that makes `Feed` can’t capture the override of the builder, which isn’t
	/// `Sendable`, so `Feed` gets none, as from published SafeDI 2.4.6, and `Badge` gets it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoBuilderToTypeBuiltInSendableFunction_whenAnotherTypeBuildsItAndTypeBeneathNeedsValue(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "middle", "Middle"),
					("@Instantiated", "badge", "Badge"),
				]),
				FixtureType("Middle", properties: [
					("@Instantiated", "feedBuilder", "SendableInstantiator<Feed>"),
				]),
				FixtureType("Feed", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Instantiator<Mark>?"),
					("@Instantiated", "client", "Client"),
				]),
				FixtureType("Client", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Badge", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Instantiator<Mark>?"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Instantiator__Mark: .init { Mark(name: "set") }))] {
			    let feed = screen.middle.feedBuilder.instantiate()
			    print(screen.badge.mark?.instantiate().name ?? "nil", feed.mark?.instantiate().name ?? "nil", feed.client.mark.name)
			}
			""",
			printed: """
			nil nil own
			set nil own
			""",
		)
	}

	/// `Badge` reads the lazy form of a value that only an override gives, and `Client`, which needs the label as a builder,
	/// builds `Feed` again. The `Badge` of the `Feed` that `Client` builds gets a set value only where `Client` builds it by the
	/// property `Screen` builds it by, as from published SafeDI 2.4.6. The `Badge` that `Client` builds itself gets `nil`.
	@Test(arguments: [false, true], [(label: "feedBuilder", valueOfLaterRound: "set"), (label: "backBuilder", valueOfLaterRound: "nil")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToLazyReadInLaterRounds_onlyWhenLoopIsEnteredByPropertyThatClosesIt(reversesProperties: Bool, closing: (label: String, valueOfLaterRound: String)) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "feedBuilder", "Instantiator<Feed>"),
				]),
				FixtureType("Feed", properties: [
					("@Instantiated", "badge", "Badge"),
					("@Instantiated", "client", "Client"),
				]),
				FixtureType("Client", properties: [
					("@Received", "mark", "Instantiator<Mark>"),
					("@Instantiated", closing.label, "Instantiator<Feed>"),
					("@Instantiated", "badge", "Badge"),
				]),
				FixtureType("Badge", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "LazilyInstantiated<Mark>?"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    let feed = screen.feedBuilder.instantiate()
			    let back = feed.client.\(closing.label).instantiate()
			    print([feed.badge, feed.client.badge, back.badge, back.client.badge].map { $0.mark?.instance.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil", "nil"]
			["set", "nil", "\#(closing.valueOfLaterRound)", "nil"]
			"""#,
		)
	}

	/// `Screen` and `Other` build `Owner` through a property of one label. Its `Reader` gets a set value in every round where
	/// the two are of one form, and only in the first where `Screen` builds it lazily, as from published SafeDI 2.4.6: `Other`
	/// needs the label as a builder, and nothing enters the loop again behind it.
	@Test(arguments: [false, true], ["SendableInstantiator<Owner>", "LazilyInstantiated<Owner>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToLaterRounds_whenLoopIsEnteredAgainThroughPropertyThatStartsIt(reversesProperties: Bool, formOfOwner: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", formOfOwner),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "other", "Other"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Mark.self, onlyIfAvailable: true)"#, "mine", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "owner", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    let owner = screen.owner.\(formOfOwner == "LazilyInstantiated<Owner>" ? "instance" : "instantiate()")
			    print([owner.reader.mine?.name, owner.other.owner.instantiate().reader.mine?.name].map { $0 ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil"]
			["set", \#(formOfOwner == "LazilyInstantiated<Owner>" ? #""nil""# : #""set""#)]
			"""#,
		)
	}

	/// `Cabinet` stands beneath `Room`, which another type than the mocked one builds it in. Its `Holder` gets the lamp that the
	/// mock takes for `Shelf`, as where `Screen` builds the cabinet itself.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadValueMockTakes_whenTypeBetweenBuildsReceiverOfAnotherType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "room", "Room"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "holder", "Holder"),
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Holder", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let cabinet = Screen.mock(lamp_Lamp: Lamp("set"), lamp_Detecting: Found()).room.cabinet
			print(cabinet.lamp?.name ?? "nil", cabinet.holder.lamp?.name ?? "nil")
			""",
			printed: #"""
			nil set
			"""#,
		)
	}

	/// `Vault` declares the lamp only if available, and `Reader` receives it from the mock. `Vault`’s `Shelf` gets `Vault`’s own
	/// lamp, whatever a test sets for the mock: a type that builds the label itself stands nearer. Published SafeDI 2.4.6 hands
	/// `Shelf` the mock’s lamp, or `nil`, where `Reader` renames it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypesBeneathOwnOptionalProperty_whenTestSetsValueFurtherOut(isRenamed: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "alarm", "Alarm"),
				]),
				FixtureType("Reader", properties: [
					isRenamed
						? ("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Mark.self, onlyIfAvailable: true)", "found", "Mark?")
						: ("@Received(onlyIfAvailable: true)", "lamp", "Mark?"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "(any Detecting)?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Mark?"),
					("@Instantiated", "shelf", "Shelf"),
					("@Instantiated", "shelfBuilder", "SendableInstantiator<Shelf>"),
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				]),
				FixtureType("Cabinet", properties: [
					("@Forwarded", "lamp", "Mark?"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let near = Vault.SafeDIMockConfiguration(lamp: .init({ _ in Mark(name: "near") }))
			for overrides in [Screen.SafeDIOverrides(), .init(lamp_Mark: Mark(name: "far")), .init(vault: near), .init(vault: near, lamp_Mark: Mark(name: "far"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault
			    print([screen.reader.\(isRenamed ? "found" : "lamp"), vault.shelf.lamp, vault.shelfBuilder.instantiate().lamp, vault.cabinetBuilder.instantiate(Mark(name: "cabinet")).shelf.lamp].map { $0?.name ?? "nil" })
			}
			""",
			printed: """
			["nil", "own", "own", "cabinet"]
			["far", "own", "own", "cabinet"]
			["nil", "near", "near", "cabinet"]
			["far", "near", "near", "cabinet"]
			""",
		)
	}

	/// `Peek` reads the lamp under a rename and lazily in a `Sendable` builder of `Vault`, which declares its own only if
	/// available. `Alarm` reads the mock’s lamp lazily, and no type beneath the mock renames it, so `Peek` gets `Vault`’s and the
	/// `@Sendable` function captures no override, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesNoOverrideInSendableFunction_whenReaderSharesOwnOptionalPropertyOfItsOwner(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "middle", "Middle"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "rowBuilder", "Instantiator<Owner>"),
				]),
				FixtureType("Middle", properties: [
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Mark?"),
					("@Instantiated", "peek", "LazilyInstantiated<Peek>"),
				]),
				FixtureType("Peek", properties: [
					("@Received(fulfilledByDependencyNamed: \"lamp\", ofType: Mark.self, onlyIfAvailable: true)", "found", "Mark?"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<Mark>?"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received", "lamp", "Instantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(lamp_Mark: Mark(name: "set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.middle.vaultBuilder.instantiate()
			    print(screen.alarm.lamp?.instance.name ?? "nil", vault.lamp?.name ?? "nil", vault.peek.instance.found?.name ?? "nil")
			}
			""",
			printed: """
			nil own own
			set own own
			""",
		)
	}

	/// The mock builds a `Mark` for `Pinned`. `Shelf` shares `Vault`’s own one, also where a test sets the one the mock builds.
	/// Published SafeDI 2.4.6 hands `Shelf` `Pinned`’s where `Pinned` is built first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypeBeneathOwnOptionalProperty_whenMockBuildsValueOfItsLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pinned", "Pinned"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "lamp", "Mark"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "Badge"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "lamp", "Mark?"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Badge", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(lamp_Mark: .init({ _ in Mark(name: "set") }))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    print(screen.pinned.lamp.name, screen.vault.lamp?.name ?? "nil", screen.vault.shelf.lamp?.name ?? "nil", screen.vault.shelf.lamp === screen.vault.lamp)
			}
			""",
			printed: """
			own own own true
			set own own true
			""",
		)
	}

	/// Nothing in the module builds `Lamp`, so `Vault`, which builds one only if available, has `nil`. `mock()` takes the one that
	/// `Need` requires under the label itself, since no type asks for the label as another type. `Vault`’s `nil` hides it from
	/// `Peek` and `Finder`, as in published SafeDI 2.4.6 and in an app whose `Screen` is forwarded the `Lamp`.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueMockTakesPastTypeThatCannotBuildIt_whenLabelHasOneType(reversesProperties: Bool, formOfVault: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", formOfVault),
					("@Instantiated", "need", "Need"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "Lamp"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(mark: Lamp("set"))
			let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			print(screen.need.mark.name, vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil", vault.finder.found?.name ?? "nil")
			""",
			printed: """
			set nil nil nil
			""",
		)
	}

	/// Nothing in the module builds the `Lamp` that `Screen` instantiates, so `mock()` takes it, under the label itself. The
	/// `nil` of `Vault`, which builds one only if available, hides it from `Peek` in every round of the loop, directly beneath
	/// `Screen` and further down, as in published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueItTakesForMockedTypePastTypeThatCannotBuildIt_whenLabelHasOneType(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "middle", "Middle"),
					("@Instantiated", "loop", "Loop"),
				]),
				FixtureType("Middle", properties: [
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Loop", properties: [
					("@Instantiated", "backBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let first = Screen.mock(mark: Lamp("set"))
			for screen in [first, first.loop.backBuilder.instantiate()] {
			    print(screen.mark.name, screen.vault.mark?.name ?? "nil", screen.vault.peek.mark?.name ?? "nil", screen.middle.vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			set nil nil nil
			set nil nil nil
			""",
		)
	}

	/// `mock()` takes the `Lamp` that `Screen` instantiates as `mark_Lamp`, apart from the entry of the optional `mark` that nothing
	/// builds. `Vault` builds one only if available and has `nil`, so `Peek` beneath it gets `nil` in every round of the loop, as
	/// in an app. Published SafeDI 2.4.6 hands `Peek` the lamp that a test passes.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueItTakesForMockedTypePastTypeThatCannotBuildIt_whenParameterIsNamedApart(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "middle", "Middle"),
					("@Instantiated", "ownerBuilder", "Instantiator<Owner>"),
				]),
				FixtureType("Middle", properties: [
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Owner", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "need", "Need"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
					("@Instantiated", "backBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "Lamp"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let first = Screen.mock(mark_Lamp: Lamp("set"))
			for screen in [first, first.ownerBuilder.instantiate().reader.backBuilder.instantiate()] {
			    print(screen.mark.name, screen.vault.mark?.name ?? "nil", screen.vault.peek.mark?.name ?? "nil", screen.middle.vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			set nil nil nil
			set nil nil nil
			""",
		)
	}

	/// `mock()` takes `mark_Lamp` as a closure and evaluates it for each `Screen`, since a loop with a `Sendable` builder makes
	/// new ones. `Peek`, beneath a `Vault` that can’t build the `Lamp`, gets `nil` in every round, as in an app. Published SafeDI
	/// 2.4.6 hands it that of the `Screen` around it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoRoundsValuePastTypeThatCannotBuildIt_whenLoopHasSendableBuilder(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "pinned", "Pinned"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Pinned", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "Lamp"),
					("@Instantiated", "backBuilder", "SendableInstantiator<Screen>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let first = Screen.mock(mark_Lamp: Lamp("set"))
			let second = first.otherBuilder.instantiate().backBuilder.instantiate()
			print(first.mark === second.mark)
			for screen in [first, second] {
			    print(screen.vault.mark?.name ?? "nil", screen.vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			false
			nil nil
			nil nil
			""",
		)
	}

	/// The first `Screen` is built by a plain builder and each later one by a thread-safe one. The thread-safe `Vault` that
	/// can’t build the `Lamp` has `nil` in both, and so has its `Peek`, as in an app.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoRoundsValuePastTypeThatCannotBuildIt_whenPlainBuilderBuildsFirstRound(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Hall", arguments: "generateMock: true", properties: [
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Screen", properties: [
					("@Instantiated", "mark", "Lamp"),
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "Lamp"),
					("@Instantiated", "backBuilder", "SendableInstantiator<Screen>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let first = Hall.mock(mark_Lamp: Lamp("set")).screenBuilder.instantiate()
			let second = first.otherBuilder.instantiate().backBuilder.instantiate()
			print(first.mark === second.mark)
			for screen in [first, second] {
			    let vault = screen.vaultBuilder.instantiate()
			    print(vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			false
			nil nil
			nil nil
			""",
		)
	}

	/// `Side` stands beside `Screen`, so the `Lamp` that `mock()` takes for `Side` is not `Peek`’s: `Screen` declares the label
	/// nearer, and `Vault`, which can’t build it, hides that one. `Peek` gets `nil`, as an app and published SafeDI 2.4.6 give
	/// it.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueOfTypeBesideReadersOwner_whenTypeBetweenCannotBuildValue(closesLoop: Bool, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Hall", arguments: "generateMock: true", properties: [
					("@Instantiated", "screen", "Screen"),
					("@Instantiated", "side", "Side"),
				]),
				FixtureType("Side", properties: [
					("@Received", "mark", "Lamp"),
				]),
				FixtureType("Screen", properties: [
					("@Instantiated", "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
				] + (closesLoop ? [("@Instantiated", "otherBuilder", "Instantiator<Other>")] : [])),
			] + (closesLoop ? [FixtureType("Other", properties: [
				("@Instantiated", "backBuilder", "Instantiator<Screen>"),
			])] : []) + [
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let hall = Hall.mock(mark_Lamp: Lamp("side"), mark: Lamp("own"))
			for screen in [hall.screen\(closesLoop ? ", hall.screen.otherBuilder.instantiate().backBuilder.instantiate()" : "")] {
			    print(hall.side.mark.name, screen.mark.name, screen.vault.mark?.name ?? "nil", screen.vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: closesLoop ? """
			side own nil nil
			side own nil nil
			""" : "side own nil nil",
		)
	}

	/// Nothing in the module builds `Mark`, so `Vault`, which builds one only if available, has `nil`. `Need` requires one, which
	/// a test passes to `mock()`, and `Vault`’s `Peek` and `Finder` get `nil`, as in an app. Published SafeDI 2.4.6 hands them the
	/// one that a test passes.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueMockTakesPastTypeThatCannotBuildIt_whenAnotherTypeRequiresIt(reversesProperties: Bool, formOfVault: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", formOfVault),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "need", "Need"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "Lamp"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(mark_Lamp: Lamp("set"))
			let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			print(vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil", vault.finder.found?.name ?? "nil")
			""",
			printed: """
			nil nil nil
			""",
		)
	}

	/// Nothing in the module builds `Lamp`, and `Vault` is built in a `@Sendable` function. Where `Wish` reads the lamp under a
	/// rename, the override that a test sets reaches `Vault`’s `Peek` and `Finder` too, as from published SafeDI 2.4.6. `Vault` should
	/// get it as well, and gets `nil`, as from 2.4.6. Where `Wish` reads it under its own label, none of the three gets it, so a mock
	/// whose `Lamp` isn’t `Sendable` compiles.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToReadersInSendableFunction_onlyWhenTypeOutsideReadsItUnderRename(reversesProperties: Bool, isRenamed: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "wish", "Wish"),
				]),
				FixtureType("Wish", properties: [
					isRenamed
						? (#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "wanted", "Lamp?")
						: ("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark_Lamp: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vaultBuilder.instantiate()
			    print(screen.wish.\(isRenamed ? "wanted" : "mark")?.name ?? "nil", vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil", vault.finder.found?.name ?? "nil")
			}
			""",
			printed: """
			nil nil nil nil
			\(isRenamed ? "set set set set" : "set nil nil nil")
			""",
			placesLeftNil: isRenamed ? [5] : [],
		)
	}

	/// Nothing in the module builds `Lamp`, so `Vault`, which builds one only if available, has `nil` where a test sets nothing. An
	/// override that `Reader` receives reaches `Vault` and its `Peek` too, as an app that declares the type gives them one, but not
	/// where a `@Sendable` function builds `Vault`. Published SafeDI 2.4.6 gives the two `nil`.
	@Test(arguments: [false, true], [(false, "Vault"), (false, "Instantiator<Vault>"), (false, "SendableInstantiator<Vault>"), (true, "Vault"), (true, "Instantiator<Vault>"), (true, "SendableInstantiator<Vault>")])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenAnotherTypeReceivesIt(reversesProperties: Bool, form: (isRenamed: Bool, ofVault: String)) async throws {
		let valueOfVault = form.ofVault.hasPrefix("Sendable") ? "nil" : "set"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", form.ofVault),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					form.isRenamed
						? (#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?")
						: ("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault\(form.ofVault == "Vault" ? "" : ".instantiate()")
			    print(screen.reader.\(form.isRenamed ? "found" : "mark")?.name ?? "nil", vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil nil
			set \(valueOfVault) \(valueOfVault)
			""",
		)
	}

	/// Nothing in the module builds the `Vault`’s mark. `Vault` and `Peek`, which requires an optional mark, get the override that
	/// `Reader` receives. It isn’t `Sendable`, so no `@Sendable` function that builds `Vault` could capture it, and there they get
	/// `nil`. Published SafeDI 2.4.6 gives the two `nil`.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToRequiredOptional_whenTypeAboveItCannotBuildIt(reversesProperties: Bool, formOfVault: String) async throws {
		let valueOfVault = formOfVault.hasPrefix("Sendable") ? "nil" : "set"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", formOfVault),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received", "mark", "(any Detecting)?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Found())] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			    print([screen.reader.mark, vault.mark, vault.peek.mark].map { $0 == nil ? "nil" : "set" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil"]
			["set", "\#(valueOfVault)", "\#(valueOfVault)"]
			"""#,
		)
	}

	/// `Peek` reads the lamp under a rename, spelled as an optional or not. The override that `Reader` receives reaches `Vault`,
	/// which can’t build one, and `Peek` beneath it. Published SafeDI 2.4.6 gives the two `nil`.
	@Test(arguments: [false, true], ["Lamp", "Lamp?"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToRename_whenTypeAboveItCannotBuildValue(reversesProperties: Bool, typeOfLabel: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(fulfilledByDependencyNamed: \"mark\", ofType: \(typeOfLabel).self, onlyIfAvailable: true)", "found", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    print([screen.reader.mark, screen.vault.mark, screen.vault.peek.found].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "nil"]
			["set", "set", "set"]
			"""#,
		)
	}

	/// `Cabinet` stands between `Vault`, which can’t build a lamp, and `Peek`, and is forwarded one. `Peek` gets that, whatever a
	/// test sets, as from published SafeDI 2.4.6. What the test sets reaches `Vault`, which gets `nil` from 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsForwardedValue_whenTypeAboveForwardingTypeCannotBuildIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", "Vault"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "cabinetBuilder", "Instantiator<Cabinet>"),
				]),
				FixtureType("Cabinet", properties: [
					("@Forwarded", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let cabinet = screen.vault.cabinetBuilder.instantiate(Lamp("forwarded"))
			    print([screen.reader.mark, screen.vault.mark, cabinet.peek.mark].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["nil", "nil", "forwarded"]
			["set", "set", "forwarded"]
			"""#,
		)
	}

	/// Only `Vault` and its `Peek` ask for a `Lamp`, which nothing in the module builds, so the override that a test sets reaches
	/// both, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenNoOtherTypeReceivesIt(reversesProperties: Bool, formOfVault: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vault", formOfVault),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			    print(vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set set
			""",
		)
	}

	/// `Screen` itself instantiates the `Lamp` that nothing in the module builds, so an override that a test sets reaches every type,
	/// as from published SafeDI 2.4.6.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenMockedTypeInstantiatesItToo(reversesProperties: Bool, formOfVault: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "vault", formOfVault),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			    print(screen.mark?.name ?? "nil", screen.reader.mark?.name ?? "nil", vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil nil nil
			set set set set
			""",
		)
	}

	/// `Screen` receives the `Lamp` that `Vault` can’t build, so the override that a test sets reaches `Vault` and its `Peek`, but
	/// not where a `@Sendable` function builds `Vault`. Published SafeDI 2.4.6 gives the two `nil`.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenMockedTypeReceivesIt(reversesProperties: Bool, formOfVault: String) async throws {
		let valueOfVault = formOfVault.hasPrefix("Sendable") ? "nil" : "set"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "vault", formOfVault),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			    print(screen.mark?.name ?? "nil", vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil nil
			set \(valueOfVault) \(valueOfVault)
			""",
		)
	}

	/// `Middle` requires the label as another type, so `Screen` and `Reader`, which receive a `Lamp` only if available, get `nil`. No
	/// type but `Vault` and its `Peek` receives the override then, and both get it, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenEveryReceiverIsPassedNil(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "middleBuilder", "SendableInstantiator<Middle>"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Middle", properties: [
					("@Received", "mark", "any Glowing"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(mark_Glowing: Lamp("glow"), safeDIOverrides: overrides)
			    print(screen.mark?.name ?? "nil", screen.middleBuilder.instantiate().reader.mark?.name ?? "nil", screen.vault.mark?.name ?? "nil", screen.vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil nil nil
			nil nil set set
			""",
		)
	}

	/// `Screen` is forwarded a `Lamp`, and `Reader` renames one, so the mock names the override apart as `mark_Lamp`. It reaches
	/// `Reader`, `Vault` and `Peek`. Where a `@Sendable` function builds `Vault`, `Vault` gets `nil`, and so does `Peek`, which should
	/// get the override: published SafeDI 2.4.6 hands it to `Reader` and `Peek` in all three forms, and `nil` to `Vault`.
	@Test(arguments: [false, true], ["Vault", "Instantiator<Vault>", "SendableInstantiator<Vault>"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideNamedApartToTypeThatCannotBuildIt_whenAnotherTypeReceivesIt(reversesProperties: Bool, formOfVault: String) async throws {
		let valueOfVault = formOfVault.hasPrefix("Sendable") ? "nil" : "set"
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Forwarded", "mark", "Lamp?"),
					("@Instantiated", "vault", formOfVault),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark_Lamp: Lamp("set"))] {
			    let screen = Screen.mock(mark: Lamp("given"), safeDIOverrides: overrides)
			    let vault = screen.vault\(formOfVault == "Vault" ? "" : ".instantiate()")
			    print(screen.mark?.name ?? "nil", screen.reader.found?.name ?? "nil", vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			given given nil nil
			given set \(valueOfVault) set
			""",
			placesLeftNil: valueOfVault == "nil" ? [7] : [],
		)
	}

	/// `Reader` gets the override in each round of the loop, and so should `Vault`, which the same function builds and which can’t
	/// build a `Lamp`, with its `Peek`. In the round that a `@Sendable` function builds the two still get `nil`, as they get from
	/// published SafeDI 2.4.6 in both.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenLoopHandsItToLaterRounds(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(safeDIOverrides: overrides)
			    for owner in [screen.owner, screen.owner.reader.ownerBuilder.instantiate()] {
			        print(owner.reader.found?.name ?? "nil", owner.vault.mark?.name ?? "nil", owner.vault.peek.mark?.name ?? "nil")
			    }
			}
			""",
			printed: """
			nil nil nil
			nil nil nil
			set set set
			set set set
			""",
			placesLeftNil: [10, 11],
		)
	}

	/// `Reader` renames the label, and the `Need` it builds asks for it in another form, so a `Sendable` builder of the loop hands
	/// it nothing. The override stands in for `Vault`’s own `Lamp` in the first round, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenLoopHandsItToNoReader(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
					("@Instantiated", "need", "Need"),
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "any Glowing"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(mark_Glowing: Lamp("glow"), safeDIOverrides: overrides)
			    for owner in [screen.owner, screen.owner.reader.ownerBuilder.instantiate()] {
			        print(owner.reader.found?.name ?? "nil", owner.vault.mark?.name ?? "nil", owner.vault.peek.mark?.name ?? "nil")
			    }
			}
			""",
			printed: """
			nil nil nil
			nil nil nil
			nil set set
			nil nil nil
			""",
		)
	}

	/// `Shelf` and the `Need` it builds ask for the label in two forms, and a `Sendable` builder in the loop would capture the override.
	/// `any Detecting` isn’t `Sendable`, so the mock compiles only because `Shelf` gets `nil`, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenSendableBuilderInLoopWouldCaptureOverrideOfHiddenReader(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "room", "Room"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "shelfBuilder", "Instantiator<Shelf>"),
				]),
				FixtureType("Shelf", properties: [
					("@Instantiated", "need", "Need"),
					("@Instantiated", "roomBuilder", "SendableInstantiator<Room>"),
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Found())] {
			    let screen = Screen.mock(mark_Lamp: Lamp("lamp"), safeDIOverrides: overrides)
			    let shelf = screen.room.shelfBuilder.instantiate()
			    print(screen.reader.mark == nil, shelf.mark == nil, shelf.roomBuilder.instantiate().shelfBuilder.instantiate().mark == nil)
			}
			""",
			printed: """
			true true true
			false true true
			""",
		)
	}

	/// `Shelf` reads the label under a rename, and the `Need` it builds asks for it in another form. A `Sendable` builder in the
	/// loop would capture the override. `any Detecting` isn’t `Sendable`, so the mock compiles only because `Shelf` gets `nil`, as
	/// from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenSendableBuilderInLoopWouldCaptureOverrideOfHiddenRename(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "room", "Room"),
					("@Instantiated", "reader", "Reader"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "shelfBuilder", "Instantiator<Shelf>"),
				]),
				FixtureType("Shelf", properties: [
					("@Instantiated", "need", "Need"),
					("@Instantiated", "roomBuilder", "SendableInstantiator<Room>"),
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: (any Detecting)?.self, onlyIfAvailable: true)"#, "found", "(any Detecting)?"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Found())] {
			    let screen = Screen.mock(mark_Lamp: Lamp("lamp"), safeDIOverrides: overrides)
			    let shelf = screen.room.shelfBuilder.instantiate()
			    print(screen.reader.mark == nil, shelf.found == nil, shelf.roomBuilder.instantiate().shelfBuilder.instantiate().found == nil)
			}
			""",
			printed: """
			true true true
			false true true
			""",
		)
	}

	/// `Owner` receives the label, and the `Need` it builds asks for it in another form. `Visit`, in a loop of `Sendable` builders
	/// with `Owner`, builds a `Reader` that gets what the test sets in every round. `Owner` gets `nil` in every round, as from
	/// published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoOverrideToHiddenReader_whenSendableBuilderInLoopHandsItToTypeBeneath(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Owner", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "need", "Need"),
					("@Instantiated", "visitBuilder", "SendableInstantiator<Visit>"),
				]),
				FixtureType("Visit", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "any Glowing"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    var owner = Screen.mock(mark_Glowing: Lamp("glow"), safeDIOverrides: overrides).ownerBuilder.instantiate()
			    for _ in 0 ..< 3 {
			        let visit = owner.visitBuilder.instantiate()
			        print(owner.mark?.name ?? "nil", visit.reader.mark?.name ?? "nil")
			        owner = visit.ownerBuilder.instantiate()
			    }
			}
			""",
			printed: """
			nil nil
			nil nil
			nil nil
			nil set
			nil set
			nil set
			""",
		)
	}

	/// `Need` requires the label in another form and builds an `Owner` again, whose `Reader` the first round hands the override to in
	/// a `@Sendable` function. Later rounds hand it on too, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToLaterRounds_whenSendableBuilderCapturesItInFirstRound(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "needBuilder", "SendableInstantiator<Need>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "any Glowing"),
					("@Instantiated", "ownerBuilder", "SendableInstantiator<Owner>"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let screen = Screen.mock(mark_Glowing: Lamp("glow"), safeDIOverrides: overrides)
			    let owner = screen.ownerBuilder.instantiate()
			    print(owner.reader.mark?.name ?? "nil", owner.needBuilder.instantiate().ownerBuilder.instantiate().reader.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set set
			""",
		)
	}

	/// Nothing in the module builds `Lamp`. `Screen` receives one itself, or is forwarded one, and nothing hands it past `Vault`,
	/// which builds one only if available, as in an app and as from published SafeDI 2.4.6.
	@Test(arguments: [false, true], ["@Received", "@Forwarded"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsNoValueOfMockedTypePastTypeThatCannotBuildIt_whenNothingIsSet(reversesProperties: Bool, macro: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					(macro, "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let vault = Screen.mock(mark: Lamp("given")).vault
			print(vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil", vault.finder.found?.name ?? "nil")
			""",
			printed: """
			nil nil nil
			""",
		)
	}

	/// `Hold` is forwarded a `Lamp` and builds a `Vault`, which builds one only if available, though nothing in the module does.
	/// `Vault`’s `Peek` and `Finder` read `Vault`’s lamp, not the one of `Hold`, so they get what the test sets, as an app that
	/// declares the type gives them `Vault`’s. Published SafeDI 2.4.6 gives them `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideBeneathTypeThatIsForwardedTheValue_whenTypeThatCannotBuildItIsNearer(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "holdBuilder", "Instantiator<Hold>"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "wish", "Wish"),
				]),
				FixtureType("Wish", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "wanted", "Lamp?"),
				]),
				FixtureType("Hold", properties: [
					("@Forwarded", "mark", "Lamp"),
					("@Instantiated", "vault", "Vault"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Lamp.self, onlyIfAvailable: true)"#, "found", "Lamp?"),
				]),
				FixtureType("Alarm", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "(any Detecting)?"),
				]),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark_Lamp: Lamp("set"))] {
			    let vault = Screen.mock(safeDIOverrides: overrides).holdBuilder.instantiate(Lamp("held")).vault
			    print(vault.peek.mark?.name ?? "nil", vault.finder.found?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set set
			""",
		)
	}

	/// `Vault` builds a `Lamp` only if available, though nothing in the module does, and builds a `Hold` again, which is forwarded
	/// one. No other type asks for the override, so it stands in for `Vault`’s own `Lamp` in every round, and its `Peek` gets it
	/// too. What `Hold` is forwarded reaches neither, as in an app. `Vault`’s own mock prints the same from published SafeDI 2.4.6;
	/// `Screen`’s hands both what `Hold` is forwarded there.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenTypeBetweenIsForwardedItsLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "holdBuilder", "Instantiator<Hold>"),
				]),
				FixtureType("Hold", properties: [
					("@Forwarded", "mark", "Lamp"),
					("@Instantiated", "vaultBuilder", "Instantiator<Vault>"),
				]),
				FixtureType("Vault", arguments: "generateMock: true", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "holdBuilder", "Instantiator<Hold>"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			func printRounds(from vault: Vault) {
			    let next = vault.holdBuilder.instantiate(Lamp("held")).vaultBuilder.instantiate()
			    print(vault.mark?.name ?? "nil", vault.peek.mark?.name ?? "nil", next.mark?.name ?? "nil", next.peek.mark?.name ?? "nil")
			}
			printRounds(from: Vault.mock())
			printRounds(from: Vault.mock(safeDIOverrides: .init(mark: Lamp("set"))))
			printRounds(from: Screen.mock().holdBuilder.instantiate(Lamp("held")).vaultBuilder.instantiate())
			printRounds(from: Screen.mock(safeDIOverrides: .init(mark: Lamp("set"))).holdBuilder.instantiate(Lamp("held")).vaultBuilder.instantiate())
			""",
			printed: """
			nil nil nil nil
			set set set set
			nil nil nil nil
			set set set set
			""",
		)
	}

	/// `Basket` instantiates a `Lamp` only if available, though nothing in the module does. `Reader` receives the label too, but the
	/// `Need` it builds asks for it in another form, so it isn’t counted among the types that receive the override. The override
	/// stands in for `Basket`’s own `Lamp`, and `Basket`’s `Peek` gets it, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToTypeThatCannotBuildIt_whenReaderNeedsItsLabelInAnotherForm(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "basket", "Basket"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "need", "Need"),
				]),
				FixtureType("Need", properties: [
					("@Received", "mark", "any Glowing"),
				]),
				FixtureType("Basket", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Lamp?"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Screen.SafeDIOverrides(), .init(mark: Lamp("set"))] {
			    let basket = Screen.mock(mark_Glowing: Lamp("glow"), safeDIOverrides: overrides).basket
			    print(basket.mark?.name ?? "nil", basket.peek.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set set
			""",
		)
	}

	/// `Cabinet` and `Alarm` need the label as another type, so `Cabinet`’s `Holder` gets no lamp from `Panel`’s mock, also where
	/// `Screen`, which builds a `Cabinet` too, has a mock in the module, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalReadNil_whenAnotherMockBuildsTypeThatHidesItsLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "shelf", "Shelf"),
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Panel", arguments: "generateMock: true", properties: [
					("@Received", "lamp", "any Detecting"),
					("@Received", "shelf", "Shelf"),
					("@Instantiated", "cabinet", "Cabinet"),
				]),
				FixtureType("Cabinet", properties: [
					("@Received", "shelf", "Shelf"),
					("@Received(onlyIfAvailable: true)", "lamp", "Mark?"),
					("@Instantiated", "alarm", "Alarm"),
					("@Instantiated", "holder", "Holder"),
				]),
				FixtureType("Alarm", properties: [
					("@Received", "lamp", "any Detecting"),
				]),
				FixtureType("Holder", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Mark?"),
				]),
				FixtureType("Shelf", properties: [
					("@Received", "lamp", "LazilyInstantiated<Mark>"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for overrides in [Panel.SafeDIOverrides(), .init(lamp: .init({ _ in Mark(name: "set") }))] {
			    let panel = Panel.mock(lamp_Detecting: Found(), safeDIOverrides: overrides)
			    print(panel.cabinet.lamp?.name ?? "nil", panel.cabinet.holder.lamp?.name ?? "nil", panel.shelf.lamp.instance.name)
			}
			""",
			printed: """
			nil nil own
			nil nil set
			""",
		)
	}

	/// `Owner` receives the mark and reads it under a rename too, and its `Other` needs the label as a builder. The mock builds a
	/// `Mark` for `Pinned`, which reaches the receive where `Pinned` is built first, and never the rename, as from published
	/// SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsValueItBuildsToReceiveAndNotToRename_whenTypeBeneathNeedsLabelAsBuilder(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
					("@Instantiated", "pinned", "Pinned"),
				]),
				FixtureType("Pinned", properties: [
					("@Received", "mark", "Mark"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "Instantiator<Mark>"),
				]),
				FixtureType("Owner", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Mark.self, onlyIfAvailable: true)"#, "mine", "Mark?"),
					("@Instantiated", "other", "Other"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let owner = Screen.mock().owner
			print(owner.mark?.name ?? "nil", owner.mine?.name ?? "nil")
			""",
			printed: """
			\(reversesProperties ? "own" : "nil") nil
			""",
		)
	}

	/// `Screen` builds `Owner` lazily and enters the loop at `Page` through it, by the property that the loop builds `Page` through
	/// again. The `Reader` of each `Page` gets a set value, though `Other` needs the label as a builder, as from published SafeDI
	/// 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToLaterRounds_whenTypeBuiltLazilyEntersLoopThroughItsOwnProperty(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "LazilyInstantiated<Owner>"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "otherBuilder", "Instantiator<Other>"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Mark.self, onlyIfAvailable: true)"#, "mine", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "owner", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			],
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    let page = screen.owner.instance.page
			    print(page.reader.mine?.name ?? "nil", page.otherBuilder.instantiate().owner.instantiate().page.reader.mine?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set set
			""",
		)
	}

	/// A loop enters `Owner` again through another property than the mock did, so its later rounds get no set value, as from
	/// published SafeDI 2.4.6. The `@Sendable` function of `Other`, which `Extra` builds through a property of the same label, doesn’t
	/// capture the mark, which isn’t `Sendable`.
	@Test(arguments: [false, true], ["Screen", "Owner"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesNoOverrideInLaterRounds_whenAnotherTypeBuildsTypeOfLoopUnderSameLabel(reversesProperties: Bool, builderOfExtra: String) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
				] + (builderOfExtra == "Screen" ? [("@Instantiated", "extra", "Extra")] : [])),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				] + (builderOfExtra == "Owner" ? [("@Instantiated", "extra", "Extra")] : [])),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "backBuilder", "Instantiator<Owner>"),
				]),
				FixtureType("Extra", properties: [
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    print(screen.owner.reader.mark?.name ?? "nil", screen.owner.otherBuilder.instantiate().backBuilder.instantiate().reader.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set nil
			""",
		)
	}

	/// `Screen` builds `Owner` itself, and the loop builds it again through a property of the same label that holds a `Sendable`
	/// builder. Later rounds get no set value, as from published SafeDI 2.4.6, and the builder’s function captures no mark, which
	/// isn’t `Sendable`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesNoOverrideInLaterRounds_whenLoopBuildsTypeUnderSameLabelInAnotherForm(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "other", "Other"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "mark", ofType: Mark.self, onlyIfAvailable: true)"#, "mine", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "owner", "SendableInstantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))] {
			    print(screen.owner.reader.mine?.name ?? "nil", screen.owner.other.owner.instantiate().reader.mine?.name ?? "nil")
			}
			""",
			printed: """
			nil nil
			set nil
			""",
		)
	}

	/// `mock()` takes a lamp for `Page` beside the lazy one of `Screen`, and each gets its own.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachPropertyItsArgument_whenMockTakesValueAndLazyWrapperOfOneLabel(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "mark", "LazilyInstantiated<Lamp>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "mark", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(mark_LazilyInstantiated__Lamp: .init { Lamp("lazy") }, mark_Lamp: Lamp("plain"))
			print(screen.page.mark.name, screen.mark.instance.name)
			""",
			printed: """
			plain lazy
			""",
		)
	}

	/// Nothing builds the lamp. `mock()` takes a lazy one for `Page`, which instantiates it, and a lamp for `Banner`, which
	/// receives it. `Drawer` is beneath `Page` and gets that one’s.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachTypeItsOwnLazyValue_whenTypeBesideReaderInstantiatesIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "banner", "Banner"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"),
					("@Instantiated", "drawer", "Drawer"),
				]),
				FixtureType("Drawer", properties: [
					("@Received", "lamp", "LazilyInstantiated<Lamp>"),
				]),
				FixtureType("Banner", properties: [
					("@Received", "lamp", "LazilyInstantiated<Lamp>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp_Lamp: Lamp("received"), lamp: .init { Lamp("instantiated") })
			print(screen.page.lamp.instance.name, screen.page.drawer.lamp.instance.name, screen.banner.lamp.instance.name)
			""",
			printed: """
			instantiated instantiated received
			""",
		)
	}

	/// `Drawer` receives the lamp itself, and gets that of the lazy one its owner `Page` declares, as in an app. 2.4.6 hands it
	/// what the mock takes for `Banner`, which `Page` hides.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsTypeBeneathInstanceOfNearestLazyValue_whenMockTakesLampForOthersToo(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "banner", "Banner"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"),
					("@Instantiated", "drawer", "Drawer"),
				]),
				FixtureType("Drawer", properties: [
					("@Received", "lamp", "Lamp"),
				]),
				FixtureType("Banner", properties: [
					("@Received", "lamp", "LazilyInstantiated<Lamp>"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp_Lamp: Lamp("received"), lamp: .init { Lamp("instantiated") })
			print(screen.page.lamp.instance.name, screen.page.drawer.lamp.name, screen.banner.lamp.instance.name)
			""",
			printed: """
			instantiated instantiated received
			""",
		)
	}

	/// `Screen` receives the lazy lamp that `Page` instantiates under the same label. What `Screen` builds beside `Page` reads
	/// that of `Screen`, lazily or not.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderValueOfMockedType_whenTypeBesideItInstantiatesSameLazyValue(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Received", "lamp", "LazilyInstantiated<Lamp>"),
					("@Instantiated", "page", "Page"),
					("@Instantiated", "banner", "Banner"),
					("@Instantiated", "footer", "Footer"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"),
				]),
				FixtureType("Banner", properties: [
					("@Received", "lamp", "LazilyInstantiated<Lamp>"),
				]),
				FixtureType("Footer", properties: [
					("@Received", "lamp", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp: Lamp("received"), lamp_LazilyInstantiated__Lamp: .init { Lamp("instantiated") })
			print(screen.lamp.instance.name, screen.page.lamp.instance.name, screen.banner.lamp.instance.name, screen.footer.lamp.name)
			""",
			printed: """
			received instantiated received received
			""",
		)
	}

	/// `Banner` reads the lazy lamp only if available. The lamp that `Footer` receives is available to it, and the lazy one of
	/// `Page` is not.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalLazyReadValueOthersReceive_whenTypeBesideItInstantiatesLazyValue(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "banner", "Banner"),
					("@Instantiated", "footer", "Footer"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "lamp", "LazilyInstantiated<Lamp>"),
				]),
				FixtureType("Banner", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<Lamp>?"),
				]),
				FixtureType("Footer", properties: [
					("@Received", "lamp", "Lamp"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(lamp_Lamp: Lamp("received"), lamp: .init { Lamp("instantiated") })
			print(screen.page.lamp.instance.name, screen.banner.lamp?.instance.name ?? "nil", screen.footer.lamp.name)
			""",
			printed: """
			instantiated received received
			""",
		)
	}

	/// `Screen` is forwarded an optional lamp, which `Footer` requires. `Banner`, which the mock builds too, reads the lamp lazily
	/// only if available, and gets the one a test sets for it and never the forwarded one.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOptionalLazyReadOverrideAlone_whenMockedTypeIsForwardedOptionalLamp(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Forwarded", "lamp", "Lamp?"),
					("@Received", "banner", "Banner"),
					("@Received", "footer", "Footer"),
				]),
				FixtureType("Banner", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "LazilyInstantiated<Lamp>?"),
				]),
				FixtureType("Footer", properties: [
					("@Received", "lamp", "Lamp?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(lamp: Lamp("forwarded")), Screen.mock(lamp: nil, safeDIOverrides: .init(lamp_LazilyInstantiated__Lamp: Lamp("set"))), Screen.mock(lamp: Lamp("forwarded"), safeDIOverrides: .init(lamp_LazilyInstantiated__Lamp: Lamp("set")))] {
			    print([screen.lamp, screen.banner.lamp?.instance, screen.footer.lamp].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["forwarded", "nil", "forwarded"]
			["nil", "set", "nil"]
			["forwarded", "set", "forwarded"]
			"""#,
		)
	}

	/// `Screen` instantiates an optional bulb, which `Banner` receives, and the mock builds another for `Footer`, which receives
	/// it as it is. The mock offers an override for each.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesOverridesOfBothForms_whenPublicMocksTypeInstantiatesOptionalFormOfReceivedValue(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: [
					("@Instantiated(onlyIfAvailable: true)", "bulb", "Bulb?"),
					("@Received", "banner", "Banner"),
					("@Received", "footer", "Footer"),
				]),
				FixtureType("Banner", properties: [
					("@Received", "bulb", "Bulb?"),
				]),
				FixtureType("Footer", properties: [
					("@Received", "bulb", "Bulb"),
				]),
				FixtureType("Bulb", properties: [
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(bulb_Bulb_Optional: .init(name: "optional"))), Screen.mock(safeDIOverrides: .init(bulb_Bulb: .init(name: "required")))] {
			    print([screen.bulb, screen.banner.bulb, screen.footer.bulb].map { $0?.name ?? "nil" })
			}
			""",
			printed: #"""
			["own", "own", "own"]
			["optional", "optional", "own"]
			["own", "own", "required"]
			"""#,
		)
	}

	/// Nothing in the module builds `Found`, which isn’t `Sendable`. `Wish` receives the one a test sets, and the `@Sendable`
	/// functions that build `Vault` and what it builds don’t capture it, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesNoOverrideInSendableFunction_whenAnotherTypeReceivesValueThatNothingBuilds(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
					("@Instantiated", "wish", "Wish"),
				]),
				FixtureType("Wish", properties: [
					("@Received(onlyIfAvailable: true)", "found", "Found?"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "found", "Found?"),
					("@Instantiated", "peek", "Peek"),
					("@Instantiated", "finder", "Finder"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "found", "Found?"),
				]),
				FixtureType("Finder", properties: [
					(#"@Received(fulfilledByDependencyNamed: "found", ofType: Found.self, onlyIfAvailable: true)"#, "mine", "Found?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			for screen in [Screen.mock(), Screen.mock(safeDIOverrides: .init(found: Found()))] {
			    let vault = screen.vaultBuilder.instantiate()
			    print([screen.wish.found, vault.found, vault.peek.found, vault.finder.mine].map { $0 == nil })
			}
			""",
			printed: """
			[true, true, true, true]
			[false, true, true, true]
			""",
		)
	}

	/// The mocked `Folder` alone reads the label, and `Page` beneath it builds a `Stamp` of its own under it. The `Mark` that a
	/// test sets reaches the `Folder`, as from published SafeDI 2.4.6.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideToMockedType_whenNothingBeneathReadsIt(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Folder", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "mark", "Stamp"),
				]),
				FixtureType("Mark", properties: []),
				FixtureType("Stamp", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			for folder in [Folder.mock(), Folder.mock(safeDIOverrides: .init(mark: Mark(name: "set")))] {
			    print(folder.mark?.name ?? "nil")
			}
			""",
			printed: """
			nil
			set
			""",
		)
	}

	/// `Hall` needs the label as a builder, so an app gives the `Reader` of no type beneath it a `Mark`. The mock of `Screen`,
	/// outside the loop, enters it at `Attic` by a constant, and the loop comes back to `Attic` by a builder. So the `Reader` of
	/// the first round alone gets what a test sets, as from published SafeDI 2.4.6, and as in the mock of `Attic` itself.
	@Test(arguments: [false, true], [["Screen"], ["Attic"], ["Attic", "Screen"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideInFirstRoundAlone_whenLoopIsEnteredByAnotherPropertyThanItIsClosedBy(reversesProperties: Bool, mocked: [String]) async throws {
		try await expectRoundsOfAttic(
			enteredBy: ("attic", "Attic", "attic"),
			mocked: mocked,
			reversesProperties: reversesProperties,
			printing: ["Attic": "Attic: 10 00 00", "Screen": "Screen: 10 00 00"],
		)
	}

	/// As above, but `Screen` enters the loop by a property of the label and form that also closes it. Published SafeDI 2.4.6
	/// builds `Attic` through one function for both, so its `Reader` gets what a test sets in every round. The mock of `Attic`,
	/// a type of the loop, still hands it in the first round alone, and neither mock changes the other’s values.
	@Test(arguments: [false, true], [["Screen"], ["Attic"], ["Attic", "Screen"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsOverrideInEveryRound_whenLoopIsEnteredByPropertyThatClosesIt(reversesProperties: Bool, mocked: [String]) async throws {
		try await expectRoundsOfAttic(
			enteredBy: ("atticBuilder", "Instantiator<Attic>", "atticBuilder.instantiate()"),
			mocked: mocked,
			reversesProperties: reversesProperties,
			printing: ["Attic": "Attic: 10 00 00", "Screen": "Screen: 10 10 10"],
		)
	}

	/// Checks which `Reader` of a loop of `Attic`, `Hall` and `Den` gets the `Mark` that a test sets, three rounds long. Each word
	/// stands for a round: the `Reader` of `Attic`, and that of `Den`, which `Hall` builds and which never gets it.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRoundsOfAttic(enteredBy entry: (label: String, type: String, read: String), mocked: [String], reversesProperties: Bool, printing prints: [String: String]) async throws {
		func arguments(_ type: String) -> String {
			mocked.contains(type) ? "generateMock: true" : ""
		}
		let programs = [
			"Attic": #"print("Attic:", rounds(from: Attic.mock(safeDIOverrides: .init(mark_Mark: mark)), mark))"#,
			"Screen": #"print("Screen:", rounds(from: Screen.mock(safeDIOverrides: .init(mark_Mark: mark)).\#(entry.read), mark))"#,
		]
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: arguments("Screen"), properties: [
					("@Instantiated", entry.label, entry.type),
				]),
				FixtureType("Attic", arguments: arguments("Attic"), properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "mark", "Instantiator<Mark>"),
					("@Instantiated", "den", "Den"),
				]),
				FixtureType("Den", properties: [
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "atticBuilder", "Instantiator<Attic>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Mark", properties: []),
			],
			reversesProperties: reversesProperties,
			running: """
			let mark = Mark()
			func rounds(from first: Attic, _ mark: Mark) -> String {
			    var attic = first
			    return (1...3).map { _ in
			        let den = attic.hallBuilder.instantiate().den
			        defer { attic = den.atticBuilder.instantiate() }
			        return [attic.reader, den.reader].map { $0.mark === mark ? "1" : "0" }.joined()
			    }.joined(separator: " ")
			}
			\(mocked.compactMap { programs[$0] }.joined(separator: "\n"))
			""",
			printed: mocked.compactMap { prints[$0] }.joined(separator: "\n"),
		)
	}

	/// `Second`’s mock enters `Screen`’s loop by the property that goes on around it, so that the `@Sendable` function which both
	/// mocks share captures what a test sets, and `Screen`’s mock hands it to the `Reader` of later rounds too. Published SafeDI
	/// 2.4.6 hands it to the first `Reader` alone, with `Second` and without. No `Owner` gets it, here nor there.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_losesNoValue_whenAnotherMockEntersItsLoop(reversesProperties: Bool, hasSecondMock: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "owner", "Owner"),
				]),
				FixtureType("Owner", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "otherBuilder", "SendableInstantiator<Other>"),
				]),
				FixtureType("Reader", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
				FixtureType("Other", properties: [
					("@Received", "mark", "SendableInstantiator<Mark>"),
					("@Instantiated", "backBuilder", "Instantiator<Owner>"),
				]),
				FixtureType("Mark", properties: []),
			] + (hasSecondMock ? [
				FixtureType("Second", arguments: "generateMock: true", properties: [
					("@Instantiated", "backBuilder", "Instantiator<Owner>"),
				]),
			] : []),
			areSendable: true,
			reversesProperties: reversesProperties,
			running: """
			let screen = Screen.mock(safeDIOverrides: .init(mark_Mark: Mark(name: "set")))
			for owner in [screen.owner, screen.owner.otherBuilder.instantiate().backBuilder.instantiate()] {
			    print(owner.mark?.name ?? "nil", owner.reader.mark?.name ?? "nil")
			}
			""",
			printed: hasSecondMock ? """
			nil set
			nil set
			""" : """
			nil set
			nil nil
			""",
		)
	}

	/// Two types build `Vault`, whose lamp nothing provides and nothing beneath reads. An `Attic` mock beside it, whose `Locker`
	/// hands such a value on, makes no function of `Screen`’s mock capture the override, which isn’t `Sendable`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_capturesNoOverride_whenOnlyAnotherMockHandsUnprovidedValueOn(reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Forwarded", "found", "(any Detecting)?"),
					("@Instantiated", "reader", "Reader"),
					("@Instantiated", "hall", "Hall"),
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
				]),
				FixtureType("Reader", properties: [
					(#"@Received(fulfilledByDependencyNamed: "found", ofType: (any Detecting).self, onlyIfAvailable: true)"#, "mine", "(any Detecting)?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "vaultBuilder", "SendableInstantiator<Vault>"),
				]),
				FixtureType("Vault", properties: [
					("@Instantiated(onlyIfAvailable: true)", "found", "(any Detecting)?"),
				]),
				FixtureType("Attic", arguments: "generateMock: true", properties: [
					("@Instantiated", "lockerBuilder", "SendableInstantiator<Locker>"),
				]),
				FixtureType("Locker", properties: [
					("@Instantiated(onlyIfAvailable: true)", "found", "(any Detecting)?"),
					("@Instantiated", "shelf", "Shelf"),
				]),
				FixtureType("Shelf", properties: [
					("@Received(onlyIfAvailable: true)", "found", "(any Detecting)?"),
				]),
			],
			reversesProperties: reversesProperties,
			running: """
			print(Screen.mock(found: nil).reader.mine == nil, Screen.mock(found: nil, safeDIOverrides: .init(found_Detecting: Found())).reader.mine == nil)
			""",
			printed: #"""
			true false
			"""#,
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// One type of a fixture: its `@Instantiable` arguments and its properties, each its macro, label and type.
	private struct FixtureType {
		init(_ name: String, arguments: String = "", properties: [(macro: String, label: String, type: String)]) {
			self.name = name
			self.arguments = arguments
			self.properties = properties
		}

		let name: String
		let arguments: String
		let properties: [(macro: String, label: String, type: String)]

		func source(isSendable: Bool, reversesProperties: Bool) -> String {
			let properties = reversesProperties ? properties.reversed() : properties
			return """
			@Instantiable\(arguments.isEmpty ? "" : "(\(arguments))")
			public final class \(name): Instantiable\(isSendable ? ", @unchecked Sendable" : "") {
			    public init(\((properties.map { "\($0.label): \($0.type)" } + [#"name: String = "own""#]).joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())        self.name = name
			    }
			\(properties.map { "    \($0.macro) public let \($0.label): \($0.type)\n" }.joined())    public let name: String
			}

			"""
		}
	}

	/// Generates the code of `types`, compiles it with `program` as the `main.swift`, runs it, and expects it to print
	/// `expected`. At each of `placesLeftNil`, which count the printed values from 0, `expected` holds what is right and the
	/// program prints `nil`, which is a known issue.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(ofTypes types: [FixtureType], areSendable: Bool = false, reversesProperties: Bool, running program: String, printed expected: String, placesLeftNil: [Int] = [], sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": """
		import SafeDI
		public protocol Glowing: Sendable {
		    var name: String { get }
		}
		public final class Lamp: Glowing, @unchecked Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}
		public protocol Detecting {}
		public struct Found: Detecting {
		    public init() {}
		}

		""" + types.map { $0.source(isSendable: areSendable, reversesProperties: reversesProperties) }.joined()]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation)),
			running: program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		guard !placesLeftNil.isEmpty else {
			#expect(printed == expected + "\n", sourceLocation: sourceLocation)
			return
		}
		var values = printed.split(whereSeparator: \.isWhitespace)
		let expectedValues = expected.split(whereSeparator: \.isWhitespace)
		try #require(values.count == expectedValues.count, "\(printed)", sourceLocation: sourceLocation)
		for place in placesLeftNil {
			let value = values[place]
			withKnownIssue("A type that a `@Sendable` function builds gets `nil` in place of what the test sets.") {
				#expect(value == expectedValues[place], sourceLocation: sourceLocation)
			} matching: { _ in
				value.contains("nil")
			}
			values[place] = expectedValues[place]
		}
		#expect(values == expectedValues, sourceLocation: sourceLocation)
	}
}
