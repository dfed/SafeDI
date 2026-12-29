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

/// Whether SafeDI builds an app doesn’t depend on the order of a type’s properties: each app here builds in both orders, with the
/// objects that its types build in one module.
struct SafeDIToolLibraryAppInEitherPropertyOrderTests: ~Copyable {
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

	/// `Host` calls `Top`, whose places it fills with `Porch` and `Shelf`. `Porch` opens `Hall`, a library type that takes `Shelf`
	/// too, before or after it builds the `Lamp` that the app’s `Pane` on that `Shelf` reads.
	@Test(arguments: ["@Received let lamp: Lamp", "@Received(onlyIfAvailable: true) let lamp: Lamp?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsPorch_whenPorchOpensLibraryBesideItsLamp(lamp: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "builder-beside-lamp", """
		// module: Halls package: shop
		public protocol Entry: Sendable {}
		public protocol Alcove: Sendable {}
		\(Loops.type("Lamp", []))
		\(Loops.type("Hall", isLibraryType: true, ["@Instantiated let alcove: any Alcove"]))
		\(Loops.type("Top", isLibraryType: true, ["@Instantiated let entry: any Entry", "@Instantiated let hall: Hall"]))
		// module: Houses package: shop
		import Halls
		public protocol Window: Sendable {}
		\(Loops.type("Porch", conformance: "Entry", fulfilling: "Entry", ["@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let lamp: Lamp"]))
		\(Loops.type("Shelf", conformance: "Alcove", fulfilling: "Alcove", ["@Instantiated let window: any Window"]))
		\(Loops.type("Host", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let top: Top"]))
		// module: App package: shop
		import Halls
		import Houses
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", [lamp]))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let host: Host"]))
		"""), reversed: reversed)
	}

	/// `Host` fills both places of `Top` with types that build `Hall`, a library type that `Top` builds too, before or after the
	/// `Lamp` that the app’s `Pane` in it reads.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsCaller_whenTwoFillsBuildTheLibraryTypeBesideTheirLamps(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "two-fills-beside-their-lamps", """
		// module: Halls package: shop
		public protocol Entry: Sendable {}
		public protocol Exit: Sendable {}
		public protocol Alcove: Sendable {}
		\(Loops.type("Lamp", []))
		\(Loops.type("Hall", isLibraryType: true, ["@Instantiated let alcove: any Alcove"]))
		\(Loops.type("Front", isLibraryType: true, ["@Instantiated let entry: any Entry"]))
		\(Loops.type("Back", isLibraryType: true, ["@Instantiated let exit: any Exit"]))
		\(Loops.type("Top", isLibraryType: true, ["@Instantiated let front: Front", "@Instantiated let back: Back", "@Instantiated let hall: Hall"]))
		// module: Houses package: shop
		import Halls
		public protocol Window: Sendable {}
		\(Loops.type("Porch", conformance: "Entry", fulfilling: "Entry", ["@Instantiated let hall: Hall", "@Instantiated let lamp: Lamp"]))
		\(Loops.type("Yard", conformance: "Exit", fulfilling: "Exit", ["@Instantiated let hall: Hall", "@Instantiated let lamp: Lamp"]))
		\(Loops.type("Shelf", conformance: "Alcove", fulfilling: "Alcove", ["@Instantiated let window: any Window"]))
		\(Loops.type("Host", isLibraryType: true, ["@Instantiated let top: Top"]))
		// module: App package: shop
		import Halls
		import Houses
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let host: Host"]))
		"""), reversed: reversed)
	}

	/// `Nook` fills `Room`’s place and builds `Room` again. `Hall` opens a `Room` without a fill too, but every way from `Nook`’s
	/// builder to `Nook`’s own open place comes back through `Nook`, so the builder is there for `Pane` in both orders.
	@Test(arguments: ["@Received let roomBuilder: SendableInstantiator<Room>", "@Received(onlyIfAvailable: true) let roomBuilder: SendableInstantiator<Room>?"], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheBuilderBesideIt_whenFillBuildsTheTypeWhosePlaceItFills(roomBuilder: String, reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "builder-beside-window", """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		public protocol Alcove: Sendable {}
		\(Loops.type("Hall", isLibraryType: true, ["@Instantiated let post: any Post", "@Instantiated let roomBuilder: Instantiator<Room>"]))
		\(Loops.type("Room", ["@Instantiated let alcove: any Alcove", "@Received(onlyIfAvailable: true) let hall: SendableInstantiator<Hall>?"]))
		// module: Houses package: shop
		import Porches
		public protocol Window: Sendable {}
		\(Loops.type("House", isLibraryType: true, ["@Instantiated let roomBuilder: Instantiator<Room>", "@Instantiated let hall: SendableInstantiator<Hall>"]))
		\(Loops.type("Nook", conformance: "Alcove", fulfilling: "Alcove", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let roomBuilder: SendableInstantiator<Room>"]))
		\(Loops.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let hallBuilder: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		import Porches
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", [roomBuilder]))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""), reversed: reversed)
	}

	/// `Case` fills a place of `Room` and builds `Relay`, a library type that builds `Hall` again, before or after the `Lamp` that
	/// the app’s `Pane` in that `Hall` reads.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsCase_whenCaseOpensLibraryLoopBesideItsLamp(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "loop-opened-beside-lamp", """
		// module: Halls package: shop
		public protocol Entry: Sendable {}
		public protocol Alcove: Sendable {}
		\(Loops.type("Lamp", []))
		\(Loops.type("Hall", isLibraryType: true, ["@Instantiated let alcove: any Alcove"]))
		\(Loops.type("Relay", isLibraryType: true, ["@Instantiated let hall: Hall"]))
		\(Loops.type("Room", isLibraryType: true, ["@Instantiated let entry: any Entry"]))
		\(Loops.type("Top", isLibraryType: true, ["@Instantiated let room: Room", "@Instantiated let hall: Hall"]))
		// module: Houses package: shop
		import Halls
		public protocol Window: Sendable {}
		\(Loops.type("Case", conformance: "Entry", fulfilling: "Entry", ["@Instantiated let lamp: Lamp", "@Instantiated let relayBuilder: Instantiator<Relay>"]))
		\(Loops.type("Shelf", conformance: "Alcove", fulfilling: "Alcove", ["@Instantiated let window: any Window"]))
		\(Loops.type("Host", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let top: Top"]))
		// module: App package: shop
		import Halls
		import Houses
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let host: Host"]))
		"""), reversed: reversed)
	}

	/// The loop of `Room`, `Hall`, `Attic` and `Shelf` closes on `Hall`, whether `House`’s way in reaches `Attic` first through
	/// `Nook`’s `@Sendable` function or first beside it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsLamp_whenLoopRunsBesideAndThroughSendableBuilder(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "loop-beside-and-through-sendable-builder", """
		// module: Houses package: shop
		public protocol Window: Sendable {}
		\(Loops.type("Lamp", []))
		\(Loops.type("Room", ["@Instantiated let hallBuilder: Instantiator<Hall>", "@Instantiated let window: any Window"]))
		\(Loops.type("Hall", ["@Instantiated let nookBuilder: Instantiator<Nook>", "@Instantiated let atticBuilder: Instantiator<Attic>"]))
		\(Loops.type("Nook", ["@Instantiated let nooksAttic: SendableInstantiator<Attic>"]))
		\(Loops.type("Attic", ["@Instantiated let shelfBuilder: Instantiator<Shelf>", "@Instantiated let lamp: Lamp"]))
		\(Loops.type("Shelf", ["@Instantiated let roomBuilder: Instantiator<Room>", "@Received let lamp: Lamp"]))
		\(Loops.type("House", isLibraryType: true, ["@Instantiated let entry: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received let lamp: Lamp"]))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""), reversed: reversed)
	}

	/// `Pole` fills the place of the `Frame` in both `Gate` and `Door`, and opens the `Room` that holds them. The `Pole` beneath
	/// `outer` reads that `Room`’s `inner`, so `Room` builds `inner` first in either order, and `outer`’s builder hands it on.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPoleTheGateOfItsRoom_whenRoomHoldsTwoLibraryTypesThatLeadBackToIt(reversed: Bool) async throws {
		try await compareWithOneModule(Self.app(named: "gates-that-lead-back", """
		// module: Porches package: shop
		public protocol Post: Sendable {}
		\(Loops.type("Frame", isLibraryType: true, ["@Instantiated let post: any Post"]))
		\(Loops.type("Gate", isLibraryType: true, ["@Instantiated let frame: Frame"]))
		\(Loops.type("Door", isLibraryType: true, ["@Instantiated let frame: Frame"]))
		// module: Houses package: shop
		import Porches
		public protocol Window: Sendable {}
		\(Loops.type("Room", ["@Instantiated let outer: Instantiator<Gate>", "@Instantiated let inner: Door"]))
		\(Loops.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room: Instantiator<Room>", "@Received(onlyIfAvailable: true) let inner: Door?", "@Instantiated let window: any Window"]))
		\(Loops.type("House", isLibraryType: true, ["@Instantiated let inner: Door"]))
		// module: App package: shop
		import Houses
		import Porches
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""), reversed: reversed)
	}

	/// `Room` builds a window and two gates, and `Cabin` opens one of the gates too, under the name that `Room` gives it. What the
	/// signature lists for the places behind that gate is what the code has made by then, in whichever order `Room` declares them.
	@Test(arguments: [
		["window", "first", "second"],
		["window", "second", "first"],
		["first", "window", "second"],
		["first", "second", "window"],
		["second", "window", "first"],
		["second", "first", "window"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsRoomAsOneModuleDoes_whenAnotherLibraryTypeOpensOneOfItsGates(order: [String]) async throws {
		try await compareWithOneModule(Self.roomWithTwoGates(declaring: order), reversed: false)
	}

	/// The same with a `Lamp` in `Room` that `Pane` reads only if available: handed as `nil`, it would compile and go unnoticed.
	@Test(arguments: [
		["window", "first", "second", "lamp"],
		["window", "first", "lamp", "second"],
		["window", "second", "first", "lamp"],
		["window", "second", "lamp", "first"],
		["window", "lamp", "first", "second"],
		["window", "lamp", "second", "first"],
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPaneTheLampOfItsRoom_whenAnotherLibraryTypeOpensOneOfTheRoomsGates(order: [String]) async throws {
		try await compareWithOneModule(Self.roomWithTwoGates(declaring: order), reversed: false)
	}

	/// `Pole`, behind each of the gates, reads the second one only if available.
	@Test(arguments: [["window", "first", "second"], ["window", "second", "first"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPoleTheSecondGateOfItsRoom_whenAnotherLibraryTypeOpensTheFirst(order: [String]) async throws {
		try await compareWithOneModule(Self.roomWithTwoGates(declaring: order, poleReads: ["@Received(onlyIfAvailable: true) let second: Instantiator<SecondGate>?"]), reversed: false)
	}

	// MARK: Private

	/// `Pole` reads the gate that `Cabin` opens too, only if available, so `Room` makes that one before the other wherever it declares it.
	@Test(arguments: [["window", "first", "second"], ["window", "second", "first"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPoleTheFirstGateOfItsRoom_whenAnotherLibraryTypeOpensThatGate(order: [String]) async throws {
		try await compareWithOneModule(Self.roomWithTwoGates(declaring: order, poleReads: ["@Received(onlyIfAvailable: true) let first: Instantiator<FirstGate>?"]), reversed: false)
	}

	private static func roomWithTwoGates(declaring labels: [String], poleReads: [String] = []) -> LibraryOwnTreeApp {
		let declarations = [
			"window": "@Instantiated let window: any Window",
			"first": "@Instantiated let first: Instantiator<FirstGate>",
			"second": "@Instantiated let second: Instantiator<SecondGate>",
			"lamp": "@Instantiated(onlyIfAvailable: true) let lamp: (any Lamp)?",
		]
		let hasLamp = labels.contains("lamp")
		return app(named: "room-with-two-gates", """
		// module: Gates package: shop
		public protocol Post: Sendable {}
		\(Loops.type("FirstGate", isLibraryType: true, ["@Instantiated let post: any Post"]))
		\(Loops.type("SecondGate", isLibraryType: true, ["@Instantiated let post: any Post"]))
		// module: Houses package: shop
		import Gates
		public protocol Window: Sendable {}
		public protocol Lamp: Sendable {}
		\(Loops.type("Glow", conformance: "Lamp", fulfilling: "Lamp", []))
		\(Loops.type("Room", labels.compactMap { declarations[$0] }))
		\(Loops.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let room: Instantiator<Room>"] + poleReads))
		\(Loops.type("House", isLibraryType: true, ["@Instantiated let room: Instantiator<Room>"]))
		\(Loops.type("Cabin", isLibraryType: true, ["@Instantiated let first: Instantiator<FirstGate>"]))
		// module: App package: shop
		import Gates
		import Houses
		\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", hasLamp ? ["@Received(onlyIfAvailable: true) let lamp: (any Lamp)?"] : []))
		\(Loops.type("Root", isRoot: true, ["@Instantiated let house: House", "@Instantiated let cabin: Cabin"]))
		""")
	}

	private typealias Loops = SafeDIToolLibraryLoopInsideLoopTests.Loops

	private var filesToDelete: [URL]

	private static func app(named name: String, _ text: String) -> LibraryOwnTreeApp {
		LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
