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

/// Which rounds of a dependency loop get the value a test sets in `safeDIOverrides`, where the readers receive it only if
/// available and a type of the loop needs the same label in another form. Going down from the mocked type, a reader gets the
/// entry unless a type on the way needs the label in another form, and where the way comes back to a place it is already in,
/// the same type under the same label in the same kind of property, everything is again as it was there. A type that declares
/// the label itself hides the entry for good from what it builds before its own value, as in an app.
///
/// Each test compiles a fixture and its generated mock with a program that prints what the readers hold, and compares the
/// print with published SafeDI 2.4.6’s, or with an app’s where a test says that 2.4.6 differs, in both Swift language modes
/// and both orders of each type’s properties. Under `SAFEDI_SKIP_COMPILE_CHECK` nothing is compiled and every test passes
/// without judging.
struct SafeDIToolMockLoopEntryReleasedValueTests: ~Copyable {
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

	/// `Annex` stands beside the loop that keeps the lamp, and its `Nook` is made where `Annex` is.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryToReaderBesideLoop_whenTypeOutsideLoopBuildsReader(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated", "annex", "Annex"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Annex", properties: [
					("@Instantiated", "nook", "Nook"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let hall = screen.hallBuilder.instantiate()
			let page = hall.pageBuilder.instantiate()
			print(name(screen.annex.nook), name(hall.nook), name(page.nook), name(page.hallBuilder.instantiate().nook))
			"""#,
			printed: """
			set nil nil nil
			""",
		)
	}

	/// A way round this loop enters more than 16 places, so the mocks declare the longer form of the types that hold them, here for
	/// `Sendable` builders. `Hall` builds a `Lantern` of its own, which hides the one that a test sets from what `Hall` builds. So
	/// only the first `Den` reads the set one, and those of later rounds have `nil`, as in an app that opens the same loop.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderTheSetValueInFirstRoundOnly_whenLoopOfSendableBuildersHasManyPlaces(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		let roomCount = 16
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("House", arguments: "generateMock: .public", properties: [("@Instantiated", "den", "Den")]),
				FixtureType("Den", properties: [
					("@Received(fulfilledByDependencyNamed: \"lantern\", ofType: Lantern.self, onlyIfAvailable: true)", "shade", "Lantern?"),
					("@Instantiated", "next", "SendableInstantiator<Room1>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "lantern", "Lantern"),
					("@Instantiated", "den", "Den"),
				]),
				FixtureType("Lantern", properties: [("@Received", "den", "Den")]),
			] + (1...roomCount).map { room in
				FixtureType("Room\(room)", properties: [("@Instantiated", "next", "SendableInstantiator<\(room == roomCount ? "Hall" : "Room\(room + 1)")>")])
			},
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: """
			let set = Lantern(den: House.mock().den)
			for house in [House.mock(), House.mock(lantern: set)] {
				var den = house.den
				for _ in 0..<3 {
					let hall = den\(String(repeating: ".next.instantiate()", count: roomCount + 1))
					print(den.shade.map { $0 === set ? "set" : "another" } ?? "nil", hall.lantern === set, hall.lantern.den === hall.den)
					den = hall.den
				}
			}
			""",
			printed: """
			nil false true
			nil false true
			nil false true
			set false true
			nil false true
			nil false true
			""",
		)
	}

	/// Each `Door` builds an `Attic` of its own, which hides the one that a test sets for good: the way comes back to the
	/// `roomMaker` that the mocked `Attic` opened, and the `Room` there gets nothing.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenTypeOfLoopBuildsTheSetValueItselfOnTheWayBack(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Attic", arguments: "generateMock: .public", properties: [
					("@Received(onlyIfAvailable: true)", "room", "Room?"),
					("@Instantiated", "roomMaker", "LazilyInstantiated<Room>"),
				]),
				FixtureType("Room", properties: [
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
					("@Received(onlyIfAvailable: true)", "attic", "Attic?"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "attic", "Attic"),
					("@Instantiated", "room", "LazilyInstantiated<Room>"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let set = Attic.mock()
			func name(_ room: Room, whereSet set: Attic) -> String { room.attic.map { $0 === set ? "set" : "another" } ?? "nil" }
			let room = Attic.mock(attic: set).roomMaker.instance
			print(name(room, whereSet: set), name(room.doorBuilder.instantiate().attic.roomMaker.instance, whereSet: set))
			"""#,
			printed: """
			set nil
			""",
		)
	}

	/// `Panel` builds the `Pane` that a test may set, and the loop goes on from it: every `Card` from there on gets nothing, also
	/// where the way comes back to the `cardBuilder` that `Card` opened before. An app gives none of them the `Pane` either.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenLoopComesBackThroughValueItReads(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Feed", arguments: "generateMock: true", properties: [
					("@Instantiated", "panel", "Panel"),
				]),
				FixtureType("Panel", arguments: "generateMock: true", properties: [
					("@Instantiated", "pane", "Pane"),
				]),
				FixtureType("Pane", arguments: "generateMock: true", properties: [
					("@Instantiated", "cardBuilder", "Instantiator<Card>"),
				]),
				FixtureType("Card", arguments: "generateMock: true", properties: [
					("@Instantiated", "feedBuilder", "Instantiator<Feed>"),
					("@Instantiated", "cardBuilder", "Instantiator<Card>"),
					("@Received(onlyIfAvailable: true)", "pane", "Pane?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let set = Pane.mock()
			@MainActor func name(_ card: Card) -> String { card.pane == nil ? "nil" : card.pane === set ? "set" : "another" }
			let card = Card.mock(safeDIOverrides: .init(pane: set))
			let inner = card.cardBuilder.instantiate()
			let beyond = inner.feedBuilder.instantiate().panel.pane.cardBuilder.instantiate()
			print(name(card), name(inner), name(inner.cardBuilder.instantiate()))
			print(name(card.feedBuilder.instantiate().panel.pane.cardBuilder.instantiate()), name(beyond), name(beyond.cardBuilder.instantiate()))
			"""#,
			printed: """
			set set set
			nil nil nil
			""",
		)
	}

	/// The same with a `Pane` that `Panel` makes lazily.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenLoopComesBackThroughValueMadeLazily(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Panel", arguments: "generateMock: true", properties: [
					("@Instantiated", "pane", "LazilyInstantiated<Pane>"),
				]),
				FixtureType("Pane", arguments: "generateMock: true", properties: [
					("@Instantiated", "panelBuilder", "Instantiator<Panel>"),
					("@Instantiated", "paneBuilder", "Instantiator<Pane>"),
					("@Received(onlyIfAvailable: true)", "pane", "Pane?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let set = Pane.mock()
			@MainActor func name(_ pane: Pane) -> String { pane.pane == nil ? "nil" : pane.pane === set ? "set" : "another" }
			let pane = Pane.mock(safeDIOverrides: .init(pane: set))
			let inner = pane.paneBuilder.instantiate()
			let beyond = inner.panelBuilder.instantiate().pane.instance
			print(name(pane), name(inner), name(inner.paneBuilder.instantiate()), name(beyond), name(beyond.paneBuilder.instantiate()))
			"""#,
			printed: """
			set set set nil nil
			""",
		)
	}

	/// Each `Panel` makes the `Pane` that the `Pane` beneath it reads, so no function hands on the one of the mocked `Panel`, which
	/// the `@Sendable` function of its builder couldn’t capture.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenEveryWayIntoLoopMakesValueItReads(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Panel", arguments: "generateMock: true", properties: [
					("@Instantiated", "panelBuilder", "SendableInstantiator<Panel>"),
					("@Instantiated", "pane", "LazilyInstantiated<Pane>"),
				]),
				FixtureType("Pane", arguments: "generateMock: true", properties: [
					("@Instantiated", "panelBuilder", "Instantiator<Panel>"),
					("@Received(onlyIfAvailable: true)", "pane", "Pane?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ pane: Pane) -> String { pane.pane == nil ? "nil" : "a pane" }
			let panel = Panel.mock()
			let second = panel.panelBuilder.instantiate()
			print(name(panel.pane.instance), name(second.pane.instance), name(panel.pane.instance.panelBuilder.instantiate().pane.instance), name(second.panelBuilder.instantiate().pane.instance))
			"""#,
			printed: """
			nil nil nil nil
			""",
		)
	}

	/// `Side` makes a `Tone` of its own, which needs the `panel` made before it. So it hides the mocked type’s `tone` from what
	/// `panel` leads to, also where the way comes back to the `harborBuilder` opened before, and hands on nothing in its place. The
	/// app gives those readers nothing either.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenTypeOfLoopBindsItsOwnValueLater(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Home", arguments: "generateMock: true", properties: [
					("@Forwarded", "tone", "Tone"),
					("@Instantiated", "harborBuilder", "Instantiator<Harbor>"),
				]),
				FixtureType("Harbor", properties: [
					("@Instantiated", "live", "Live"),
					("@Instantiated", "sideBuilder", "Instantiator<Side>"),
				]),
				FixtureType("Side", properties: [
					("@Instantiated", "panel", "Panel"),
					("@Instantiated", "tone", "Tone"),
				]),
				FixtureType("Panel", properties: [
					("@Instantiated", "harborBuilder", "Instantiator<Harbor>"),
				]),
				FixtureType("Tone", properties: [
					("@Received", "panel", "Panel"),
				]),
				FixtureType("Live", properties: [
					("@Received(onlyIfAvailable: true)", "tone", "Tone?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let tone = Tone(panel: Panel(harborBuilder: Instantiator { fatalError() }))
			@MainActor func name(_ harbor: Harbor) -> String { harbor.live.tone == nil ? "nil" : harbor.live.tone === tone ? "home’s" : "another" }
			let harbor = Home.mock(tone: tone).harborBuilder.instantiate()
			let second = harbor.sideBuilder.instantiate().panel.harborBuilder.instantiate()
			print(name(harbor), name(second), name(second.sideBuilder.instantiate().panel.harborBuilder.instantiate()))
			"""#,
			printed: """
			home’s nil nil
			""",
		)
	}

	/// `Hall` needs a `Shade` under the label, so the `Nook` of each later `Screen` gets nothing.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderOfMockedTypeNil_whenTypeInLoopNeedsLabelInAnotherForm(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", arguments: "generateMock: true", properties: [
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let second = screen.hallBuilder.instantiate().pageBuilder.instantiate().screenBuilder.instantiate()
			let third = second.hallBuilder.instantiate().pageBuilder.instantiate().screenBuilder.instantiate()
			print(name(screen.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// The mock of `Page` enters the loop beyond `Hall`, so its first `Screen` gets the entry and the way back to that place
	/// does too. The mock of `Screen` doesn’t reach its second `Screen` by a way that leaves `Hall` out.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenAnotherMockOfItsLoopHandsItEverywhere(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Received", "lamp", "Shade"),
				]),
				FixtureType("Page", arguments: "generateMock: true", properties: [
					("@Instantiated", "nextBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let second = screen.hallBuilder.instantiate().pageBuilder.instantiate().nextBuilder.instantiate()
			print(name(screen.nook), name(second.nook))
			let page = Page.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let first = page.nextBuilder.instantiate()
			print(name(first.nook), name(first.hallBuilder.instantiate().pageBuilder.instantiate().nextBuilder.instantiate().nook))
			"""#,
			printed: """
			set nil
			set set
			""",
		)
	}

	/// `Page` reads the lamp itself, outside every builder of the loop.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNilInLaterRounds_whenMockedTypeBuildsReaderItself(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Page", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "nextBuilder", "Instantiator<Den>"),
					("@Received", "lamp", "Shade"),
				]),
				FixtureType("Den", arguments: "generateMock: true", properties: [
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let den = screen.hallBuilder.instantiate().nextBuilder.instantiate()
			print(screen.page.lamp?.name ?? "nil", den.screenBuilder.instantiate().page.lamp?.name ?? "nil")
			"""#,
			printed: """
			set nil
			""",
		)
	}

	/// `Hall` builds `Page` under the label and in the form that `Screen` does: the way is back in a place it is already in,
	/// where everything is again as it was there.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenLoopReturnsToPlaceItIsIn(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.pageBuilder.instantiate()
			let second = page.hallBuilder.instantiate().pageBuilder.instantiate()
			let third = second.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set set set
			""",
		)
	}

	/// `Hall` builds `Page` under another label than `Screen` does, which is another place.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesLaterRoundsNil_whenLoopReturnsThroughAnotherLabel(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "nextBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.pageBuilder.instantiate()
			let second = page.hallBuilder.instantiate().nextBuilder.instantiate()
			let third = second.hallBuilder.instantiate().nextBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// `Screen` holds a `Page`, and `Hall` builds the next one under another label.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesLaterRoundsNil_whenMockedTypeHoldsWhatLoopBuildsUnderAnotherLabel(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "nextBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.page
			let second = page.hallBuilder.instantiate().nextBuilder.instantiate()
			let third = second.hallBuilder.instantiate().nextBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// A `SendableInstantiator` is another place than an `Instantiator` of the same label.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesLaterRoundsNil_whenOnlyLoopsOwnBuilderIsSendable(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.pageBuilder.instantiate()
			let second = page.hallBuilder.instantiate().pageBuilder.instantiate()
			let third = second.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// The same the other way round.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesLaterRoundsNil_whenOnlyMockedTypesBuilderIsSendable(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.pageBuilder.instantiate()
			let second = page.hallBuilder.instantiate().pageBuilder.instantiate()
			let third = second.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// A value and a lazy value of one label are one place.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenLoopReturnsLazilyToValueOfSameLabel(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "Page"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "page", "LazilyInstantiated<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.page
			let second = page.hallBuilder.instantiate().page.instance
			let third = second.hallBuilder.instantiate().page.instance
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set set set
			""",
		)
	}

	/// A lazy value is a place as a value is.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenLoopReturnsToSameLazyValue(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "page", "LazilyInstantiated<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "page", "LazilyInstantiated<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.page.instance
			let second = page.hallBuilder.instantiate().page.instance
			let third = second.hallBuilder.instantiate().page.instance
			print(name(page.nook), name(second.nook), name(third.nook))
			"""#,
			printed: """
			set set set
			""",
		)
	}

	/// `Screen` opens `Page` itself and through `Hall`, which needs a `Shade` under the label. Each round of the loop keeps
	/// what it was entered with.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryOnlyOnWayPastNoOtherForm_whenLoopIsEnteredTwice(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Door", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "entryBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "entryBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let page = screen.pageBuilder.instantiate()
			let hidden = screen.hallBuilder.instantiate().entryBuilder.instantiate()
			for page in [page, hidden] {
			    let door = page.doorBuilder.instantiate()
			    let later = door.entryBuilder.instantiate()
			    print(name(page.nook), name(door.nook), name(later.nook), name(later.doorBuilder.instantiate().nook))
			}
			"""#,
			printed: """
			set set set set
			nil nil nil nil
			""",
		)
	}

	/// `Hall` hides the lamp and `Door` the bell, each until the way is back in a place from before.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_hidesEachValueApart_whenTwoTypesOfLoopEachNeedOneLabelInAnotherForm(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Door", properties: [
					("@Received", "bell", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated", "doorBuilder", "Instantiator<Door>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Received(onlyIfAvailable: true)", "bell", "Bell?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			func names(_ nook: Nook) -> String { "\(nook.lamp?.name ?? "nil")/\(nook.bell?.name ?? "nil")" }
			let screen = Screen.mock(safeDIOverrides: .init(bell_Bell: Bell("bell"), lamp_Lamp: Lamp("lamp")))
			let hall = screen.hallBuilder.instantiate().pageBuilder.instantiate()
			let door = screen.doorBuilder.instantiate().pageBuilder.instantiate()
			print(names(screen.nook), names(hall.nook), names(door.nook))
			print(names(hall.doorBuilder.instantiate().pageBuilder.instantiate().nook), names(door.hallBuilder.instantiate().pageBuilder.instantiate().nook), names(hall.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			lamp/bell nil/bell lamp/nil
			nil/bell lamp/nil nil/bell
			""",
		)
	}

	/// `Screen` builds both types of the loop, so each way through `Hall` comes back to a `Page` that `Screen` builds too: SafeDI
	/// 2.4.6 called that `Page`’s function there.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenMockedTypeBuildsBothTypesOfLoop(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp == nil ? "nil" : "set" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("x")))
			let page = screen.pageBuilder.instantiate()
			let later = page.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(screen.nook), name(page.nook), name(later.nook), name(later.hallBuilder.instantiate().pageBuilder.instantiate().nook),
			name(screen.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			set set set set set
			""",
		)
	}

	/// As above, with a `Den` beside the loop that builds both of its types as well. SafeDI 2.4.6 gave these values where `Den` is
	/// declared last, and `nil` beyond each `Hall` where it is declared first.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenTypeBesideLoopBuildsBothItsTypesToo(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
					("@Instantiated", "den", "Den"),
				]),
				FixtureType("Den", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp == nil ? "nil" : "set" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("x")))
			let page = screen.pageBuilder.instantiate()
			let beyond = screen.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(page.hallBuilder.instantiate().pageBuilder.instantiate().nook), name(beyond.nook), name(beyond.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			print(name(screen.den.pageBuilder.instantiate().nook), name(screen.den.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			set set set set
			set set
			""",
		)
	}

	/// `Hall` and `Page` both build a `Nook` under one label, and only `Hall` needs a `Shade`. SafeDI 2.4.6 gave the last three
	/// values where `Screen` builds `Page` first, and `nil` in their place where it builds `Hall` first.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsReaderBesideHiddenOne_whenTwoTypesOfLoopBuildReaderOfOneLabel(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "nookBuilder", "Instantiator<Nook>"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Received", "lamp", "Shade"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "nookBuilder", "Instantiator<Nook>"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp == nil ? "nil" : "set" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("x")))
			let page = screen.pageBuilder.instantiate()
			let hall = screen.hallBuilder.instantiate()
			let beyond = hall.pageBuilder.instantiate()
			print(name(page.nook), name(page.nookBuilder.instantiate()), name(page.hallBuilder.instantiate().nookBuilder.instantiate()))
			print(name(hall.nookBuilder.instantiate()), name(beyond.nook), name(beyond.nookBuilder.instantiate()), name(beyond.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			set set nil
			nil set set set
			""",
		)
	}

	/// `Hall` needs the builder of a `Cup`, and `Cup` isn’t `Sendable`, so no `@Sendable` function of the loop may capture the
	/// entry. None hands it on, and none asks at run time whether to.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesInSwift6_whenSendableLoopHidesValueThatIsNotSendable(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "cup", "SendableInstantiator<Cup>"),
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "cup", "Cup?"),
				]),
				FixtureType("Cup", properties: []),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.cup == nil ? "nil" : "set" }
			let screen = Screen.mock(safeDIOverrides: .init(cup_Cup: Cup()))
			let page = screen.pageBuilder.instantiate()
			let second = page.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(second.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			set nil nil
			""",
		)
	}

	/// The hidden value is itself a builder that isn’t `Sendable`, and the mocked type is part of the loop: no `@Sendable`
	/// function captures the entry, so SafeDI reports no capture either.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsLoopThroughMockedType_whenSendableLoopHidesBuilderThatIsNotSendable(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Page", arguments: "generateMock: .public", properties: [
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
					("@Instantiated", "nook", "Nook"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
					("@Received", "cup", "SendableInstantiator<Cup>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "cup", "Instantiator<Cup>?"),
				]),
				FixtureType("Cup", properties: []),
			],
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.cup == nil ? "nil" : "set" }
			let page = Page.mock()
			let second = page.hallBuilder.instantiate().pageBuilder.instantiate()
			print(name(page.nook), name(second.nook), name(second.hallBuilder.instantiate().pageBuilder.instantiate().nook))
			"""#,
			printed: """
			nil nil nil
			""",
		)
	}

	/// `Vault` declares `mark` itself, which nothing builds, and its loop hands another `mark` to `Hold` in between. The entry
	/// stands for what each `Vault` declares, so `Peek` gets it beside every one of them.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInEveryRound_whenMockedTypeOnLoopDeclaresValueThatNothingBuilds(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Vault", arguments: "generateMock: true", properties: [
					("@Instantiated(onlyIfAvailable: true)", "mark", "Mark?"),
					("@Instantiated", "holdBuilder", "Instantiator<Hold>"),
					("@Instantiated", "peek", "Peek"),
				]),
				FixtureType("Hold", properties: [
					("@Forwarded", "mark", "Mark"),
					("@Instantiated", "vaultBuilder", "Instantiator<Vault>"),
				]),
				FixtureType("Peek", properties: [
					("@Received(onlyIfAvailable: true)", "mark", "Mark?"),
				]),
			],
			otherDeclarations: "public final class Mark { public init(_ name: String) { self.name = name }; public let name: String }",
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func names(_ vault: Vault) -> String { "\(vault.mark?.name ?? "nil")/\(vault.peek.mark?.name ?? "nil")" }
			for vault in [Vault.mock(), Vault.mock(safeDIOverrides: .init(mark: Mark("set")))] {
			    let second = vault.holdBuilder.instantiate(Mark("handed")).vaultBuilder.instantiate()
			    let third = second.holdBuilder.instantiate(Mark("handed")).vaultBuilder.instantiate()
			    print(names(vault), names(second), names(third))
			}
			"""#,
			printed: """
			nil/nil nil/nil nil/nil
			set/set set/set set/set
			""",
		)
	}

	/// `Tray` builds a `Cup` of its own and a `Stand` that takes one only if available: `Cup` needs the `Stand`, so in an app
	/// the `Stand` that `Tray` builds comes before any cup and gets none. The mock hands an entry to the first `Stand` alone,
	/// where SafeDI 2.4.6 handed it to every one.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryInFirstRoundAlone_whenTypeOfSendableLoopBuildsValueOfSameLabel(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Shelf", arguments: "generateMock: true", properties: [
					("@Instantiated", "stand", "Stand"),
				]),
				FixtureType("Stand", properties: [
					("@Received(onlyIfAvailable: true)", "cup", "Cup?"),
					("@Instantiated", "trayBuilder", "SendableInstantiator<Tray>"),
				]),
				FixtureType("Tray", properties: [
					("@Instantiated", "cup", "Cup"),
					("@Instantiated", "stand", "Stand"),
				]),
				FixtureType("Cup", properties: [
					("@Received", "stand", "Stand"),
				]),
			],
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let made = Shelf.mock().stand.trayBuilder.instantiate()
			let set = made.cup
			func name(_ cup: Cup?, beside own: Cup?) -> String { cup == nil ? "nil" : cup === set ? "set" : cup === own ? "own" : "another" }
			for shelf in [Shelf.mock(), Shelf.mock(safeDIOverrides: .init(cup: set))] {
			    let tray = shelf.stand.trayBuilder.instantiate()
			    let second = tray.stand.trayBuilder.instantiate()
			    print(name(shelf.stand.cup, beside: nil), name(tray.stand.cup, beside: tray.cup), name(second.stand.cup, beside: second.cup))
			}
			"""#,
			printed: """
			nil nil nil
			set nil nil
			""",
		)
	}

	/// Every type is mocked, and two loops of `Sendable` builders cross in `Wing`. `Hall` alone needs a `Shade`.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEntryByPlace_whenFiveMockedTypesShareLoopsOfSendableBuilders(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "wingBuilder", "SendableInstantiator<Wing>"),
				]),
				FixtureType("Wing", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
					("@Instantiated", "hall", "Hall"),
					("@Instantiated", "deskBuilder", "SendableInstantiator<Desk>"),
				]),
				FixtureType("Desk", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Shade?"),
					("@Instantiated", "wingBuilder", "SendableInstantiator<Wing>"),
					("@Instantiated", "nookBuilder", "Instantiator<Nook>"),
					("@Instantiated", "hall", "Hall"),
				]),
				FixtureType("Hall", arguments: "generateMock: true", properties: [
					("@Instantiated", "nookBuilder", "SendableInstantiator<Nook>"),
					("@Instantiated", "nextBuilder", "Instantiator<Wing>"),
					("@Received", "lamp", "Shade"),
				]),
				FixtureType("Nook", arguments: "generateMock: true", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Lamp?"),
				]),
			],
			areSendable: true,
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.lamp?.name ?? "nil" }
			let screen = Screen.mock(safeDIOverrides: .init(lamp_Lamp: Lamp("set")))
			let wing = screen.wingBuilder.instantiate()
			let inner = wing.hall.nextBuilder.instantiate()
			let desk = wing.deskBuilder.instantiate()
			print(wing.lamp?.name ?? "nil", inner.lamp?.name ?? "nil", desk.wingBuilder.instantiate().lamp?.name ?? "nil")
			print(name(wing.hall.nookBuilder.instantiate()), name(desk.nookBuilder.instantiate()), name(inner.deskBuilder.instantiate().nookBuilder.instantiate()), name(inner.deskBuilder.instantiate().wingBuilder.instantiate().deskBuilder.instantiate().nookBuilder.instantiate()))
			"""#,
			printed: """
			nil nil nil
			nil set nil set
			""",
		)
	}

	/// The value itself is a builder that isn’t `Sendable`, and the loop is entered through a `Sendable` one, which can’t hold it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorAtReader_whenSendableLoopKeepsBuilderThatIsNotSendable(reversesProperties: Bool) async {
		let source = Self.source(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				]),
				FixtureType("Hall", properties: [
					("@Received", "lamp", "Shade"),
					("@Instantiated", "pageBuilder", "SendableInstantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "SendableInstantiator<Hall>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "lamp", "Instantiator<Tray>?"),
				]),
				FixtureType("Tray", properties: []),
			],
			areSendable: false,
			reversesProperties: reversesProperties,
		)
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Types.swift"]):46:5: error: @Received property `lamp: Instantiator<Tray>?` cannot be received inside a `@Sendable` function in chain: Screen -> Page -> Nook. SafeDI builds `pageBuilder: SendableInstantiator<Page>` on `Screen` in a `@Sendable` function, which cannot capture `lamp: Instantiator<Tray>?`, which the tree of `Screen` receives from outside it, because `Instantiator<Tray>` is not `Sendable`. Declare `lamp` as `SendableInstantiator<Tray>` where it is declared and where it is received as `Instantiator<Tray>` to fix. `SendableInstantiator<Tray>` builds `Tray` in a `@Sendable` function, so what the tree of `Tray` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Types.swift": source],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Hall` declares a lamp of its own, which needs the builder of `Page` and so comes after it. In an app the `Page` that
	/// this builder makes has no lamp, in no round, whatever lamp stands above the mocked type. SafeDI 2.4.6 handed the entry
	/// on again from the second round.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNilInEveryLaterRound_whenTypeOfLoopDeclaresLabelItselfAfterReadersBuilder(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Root", arguments: "isRoot: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
					("@Instantiated", "torch", "Torch"),
					("@Instantiated", "screen", "Screen"),
				]),
				FixtureType("Screen", arguments: "generateMock: true", properties: [
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "nook", "Nook"),
					("@Instantiated", "hallBuilder", "Instantiator<Hall>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "torch", "Torch"),
					("@Instantiated", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Torch", properties: [
					("@Received", "pageBuilder", "Instantiator<Page>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "torch", "Torch?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ nook: Nook) -> String { nook.torch == nil ? "nil" : "set" }
			func names(_ screen: Screen) -> String {
				let first = screen.pageBuilder.instantiate()
				let second = first.hallBuilder.instantiate().pageBuilder.instantiate()
				let third = second.hallBuilder.instantiate().pageBuilder.instantiate()
				return "\(name(first.nook)) \(name(second.nook)) \(name(third.nook))"
			}
			let root = Root()
			print(names(Screen.mock(safeDIOverrides: .init(torch: root.torch))))
			print(names(root.screen))
			"""#,
			printed: """
			set nil nil
			set nil nil
			""",
		)
	}

	/// 2.4.6 writes an ordinary mock with one function per property where every reader then gets one answer, and hands the
	/// entry on through it. It wrote a public mock out by place always, so there `Hall` hides the lamp from what it builds.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNilBeneathOtherForm_whenPublicMockBuildsBothTypesOfLoop(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: [
					("@Instantiated", "page", "Page"),
					("@Instantiated", "hall", "Hall"),
					("@Instantiated", "nook", "Nook"),
				]),
				FixtureType("Page", properties: [
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
				]),
				FixtureType("Hall", properties: [
					("@Instantiated", "screenBuilder", "Instantiator<Screen>"),
					("@Received", "shade", "LazilyInstantiated<Shade>"),
				]),
				FixtureType("Nook", properties: [
					("@Received(onlyIfAvailable: true)", "shade", "Instantiator<Shade>?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			func name(_ screen: Screen) -> String { screen.nook.shade == nil ? "nil" : "set" }
			let screen = Screen.mock(shade_Instantiator__Shade: Instantiator { Shade() })
			let beneathHall = screen.hall.screenBuilder.instantiate()
			let beneathPage = screen.page.screenBuilder.instantiate()
			print(name(screen), name(beneathHall), name(beneathPage))
			print(name(beneathHall.hall.screenBuilder.instantiate()), name(beneathHall.page.screenBuilder.instantiate()))
			"""#,
			printed: """
			set nil set
			nil nil
			""",
		)
	}

	/// `Screen` receives its desk under a second name, `table`, and `Tone` needs that one. The mock makes the desk before a tone, so
	/// the desk’s `Live` gets none, though the test passes one for `Screen`.
	@Test(arguments: ["5", "6"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_leavesReaderNil_whenPassedValueNeedsWhatBuildsReaderUnderSecondName(swiftLanguageMode: String, reversesProperties: Bool) async throws {
		try await expectReleasedPrint(
			ofTypes: [
				FixtureType("Screen", arguments: "generateMock: .public", properties: [
					("@Received", "tone", "Tone"),
					("@Received(fulfilledByDependencyNamed: \"desk\", ofType: Desk.self)", "table", "Desk"),
				]),
				FixtureType("Tone", properties: [
					("@Received", "table", "Desk"),
				]),
				FixtureType("Desk", properties: [
					("@Instantiated", "live", "Live"),
				]),
				FixtureType("Live", properties: [
					("@Received(onlyIfAvailable: true)", "tone", "Tone?"),
				]),
			],
			swiftLanguageMode: swiftLanguageMode,
			reversesProperties: reversesProperties,
			running: #"""
			let tone = Tone(table: Desk(live: Live(tone: nil)))
			let screen = Screen.mock(tone: tone)
			print(screen.tone === tone ? "set" : "another", screen.table.live.tone == nil ? "nil" : "a tone")
			"""#,
			printed: """
			set nil
			""",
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
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }
			\(properties.map { "    \($0.macro) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
	}

	private static func source(ofTypes types: [FixtureType], areSendable: Bool, reversesProperties: Bool) -> String {
		"""
		import SafeDI
		public final class Lamp: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}
		public final class Bell: Sendable {
		    public init(_ name: String) { self.name = name }
		    public let name: String
		}
		@Instantiable
		public final class Shade: Instantiable, Sendable {
		    public init() {}
		}

		""" + types.map { $0.source(isSendable: areSendable, reversesProperties: reversesProperties) }.joined()
	}

	/// Generates the code of `types`, compiles it with `program` as the `main.swift`, runs it, and expects it to print
	/// `expected`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectReleasedPrint(ofTypes types: [FixtureType], otherDeclarations: String = "", areSendable: Bool = false, swiftLanguageMode: String, reversesProperties: Bool, running program: String, printed expected: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let fixtureFiles = ["Types.swift": Self.source(ofTypes: types, areSendable: areSendable, reversesProperties: reversesProperties) + otherDeclarations]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: fixtureFiles,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(swiftLanguageMode: swiftLanguageMode),
		)
		let printed = try await DifferentialValueOracle.output(
			of: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: #require(output.generatedFiles, sourceLocation: sourceLocation), swiftLanguageMode: swiftLanguageMode),
			running: program,
			filesToDelete: &filesToDelete,
		)
		// Nothing is printed where compile verification is off.
		guard let printed else { return }
		#expect(printed == expected + "\n", sourceLocation: sourceLocation)
	}
}
