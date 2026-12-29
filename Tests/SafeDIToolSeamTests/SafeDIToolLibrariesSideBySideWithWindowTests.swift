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

/// `Room1` opens `Room2`, and so on until the last one opens `Room1` again. Each is a library type of a module of its own that sees
/// none of the others, and one of them has a place, `window`, that the app fills. `Front` stands in the first module that sees them
/// all, so its tree alone can lead from one round of the loop to the next.
///
/// A type that builds `window` before its builder hands the window to whatever its builder opens. SafeDI took the level of
/// the next round for lost there, as `Front` has no window to hand on, and refused the app, or left the window `nil` where it is
/// built only if available. With the builder first the same app was right.
struct SafeDIToolLibrariesSideBySideWithWindowTests: ~Copyable {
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

	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenRoomsOpenEachOtherThroughBuilders(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app([.instantiator, .instantiator], window: window), reversed: reversed)
	}

	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenRoomWithWindowOpensTheOtherLazily(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app([.lazy, .instantiator], window: window), reversed: reversed)
	}

	@Test(arguments: [1, 2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenThreeRoomsOpenEachOther(roomOfWindow: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app([.instantiator, .instantiator, .instantiator], window: .required, ofRoom: roomOfWindow), reversed: reversed)
	}

	/// The window of a later round reads the `Lamp` of its own round, not the one before.
	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsWindowTheLampOfItsRound_whenItsRoomMakesOne(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.app([.instantiator, .instantiator], window: window, makesLamp: true), reversed: reversed)
	}

	/// Each room has a window of its own, so what the first room hands on goes through several places before the loop closes.
	@Test(arguments: [2, 3], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindows_whenEveryRoomHasOne(rooms: Int, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appWithWindowInEveryRoom(rooms), reversed: reversed)
	}

	/// What `Front` hands on is looked for once for the whole way round the loop, not once for each room on it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_looksForLevelsInProportionToRooms_whenTheyOpenEachOther() async throws {
		try await expectStepsGrowNoFasterThanSizes { Self.app(Array(repeating: .instantiator, count: $0), window: .required) }
	}

	/// `Loft` calls `Den`, so the level that `Loft` is handed holds the one whose place takes the builder `Den` makes before it.
	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenOneRoomCallsAnother(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appWithRoomThatCallsAnother(window: window, sendableRoom: "Den"), reversed: reversed)
	}

	/// The builder that `Den` makes first is a plain one here, so the level that reaches the window holds itself.
	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenRoomWithWindowOpensOneThatCallsAnotherInSendableFunction(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appWithRoomThatCallsAnother(window: window, sendableRoom: "Workshop"), reversed: reversed)
	}

	/// `Loft` calls `Den` from a type of its own, whose scope lies within the level that `Loft` is handed.
	@Test(arguments: Window.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenTypeOfOneRoomCallsAnother(window: Window, reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(Self.appWithRoomThatCallsAnother(window: window, sendableRoom: "Workshop", halls: 1), reversed: reversed)
	}

	/// Each scope of the level that `Loft` is handed is made once, however many of them lie within one another.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_makesLevelsInProportionToTheirScopes_whenRoomCallsAnotherBeneathManyTypes() async throws {
		try await expectStepsGrowNoFasterThanSizes { Self.appWithRoomThatCallsAnother(window: .required, sendableRoom: "Workshop", halls: $0) }
	}

	enum Window: String, CaseIterable {
		case required = "@Instantiated let window: any Window"
		case onlyIfAvailable = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
	}

	// MARK: Private

	private enum Opening {
		case instantiator
		case lazy
	}

	private var filesToDelete: [URL]

	/// The app whose rooms open the next one by `openings`.
	private static func app(_ openings: [Opening], window: Window, ofRoom roomOfWindow: Int = 1, makesLamp: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let rooms = openings.enumerated().map { index, opening in
			let number = index + 1
			let next = number % openings.count + 1
			let property = switch opening {
			case .instantiator: "@Instantiated(fulfilledByType: \"Room\(next)\") let door\(next): ErasedInstantiator<(), any Door\(next)>"
			case .lazy: "@Instantiated let door\(next): LazilyInstantiated<any Door\(next)>"
			}
			return """
			// module: Rooms\(number) package: shop
			import Base
			\(type.type("Room\(number)", isLibraryType: true, conformance: "Door\(number)", fulfilling: "Door\(number)", (number == roomOfWindow ? (makesLamp ? ["@Instantiated let lamp: Lamp"] : []) + [window.rawValue] : []) + [property]))
			"""
		}
		return LibraryOwnTreeApp(name: "libraries-side-by-side", text: """
		// module: Base package: shop
		\(openings.indices.map { "public protocol Door\($0 + 1): AnyObject, Sendable {}" }.joined(separator: "\n"))
		public protocol Window: Sendable {}
		\(type.type("Lamp", []))
		\(rooms.joined(separator: "\n"))
		// module: House package: shop
		import Base
		\(openings.indices.map { "import Rooms\($0 + 1)" }.joined(separator: "\n"))
		\(type.type("Front", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Room1\") let door1: ErasedInstantiator<(), any Door1>"]))
		// module: App package: shop
		import Base
		import House
		\(openings.indices.map { "import Rooms\($0 + 1)" }.joined(separator: "\n"))
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", makesLamp ? ["@Received let lamp: Lamp"] : []))
		\(type.type("Root", isRoot: true, ["@Instantiated let front: Front"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	/// `rooms` rooms, each with a window of its own that the app fills, and each opening the next one.
	private static func appWithWindowInEveryRoom(_ rooms: Int) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let numbers = 1...rooms
		let roomModules = numbers.map { number in
			let next = number % rooms + 1
			return """
			// module: Rooms\(number) package: shop
			import Base
			\(type.type("Room\(number)", isLibraryType: true, conformance: "Door\(number)", fulfilling: "Door\(number)", ["@Instantiated let window\(number): any Window\(number)", "@Instantiated(fulfilledByType: \"Room\(next)\") let door\(next): ErasedInstantiator<(), any Door\(next)>"]))
			"""
		}
		let importedRooms = numbers.map { "import Rooms\($0)" }.joined(separator: "\n")
		return LibraryOwnTreeApp(name: "libraries-side-by-side", text: """
		// module: Base package: shop
		\(numbers.map { "public protocol Door\($0): AnyObject, Sendable {}\npublic protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
		\(roomModules.joined(separator: "\n"))
		// module: House package: shop
		import Base
		\(importedRooms)
		\(type.type("Front", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Room1\") let door1: ErasedInstantiator<(), any Door1>"]))
		// module: App package: shop
		import Base
		import House
		\(importedRooms)
		\(numbers.map { type.type("Pane\($0)", conformance: "Window\($0)", fulfilling: "Window\($0)", []) }.joined(separator: "\n"))
		\(type.type("Root", isRoot: true, ["@Instantiated let front: Front"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	/// `Den` opens `Loft`, and `Pantry`, which opens `Workshop`. `Workshop` has the window and opens `Loft`, whose module alone
	/// sees another room: `Den`, which it opens again. `sendableRoom` opens `Loft` in a `@Sendable` function. `halls` types of
	/// `Loft`’s module, one within the other, stand between it and `Den`.
	private static func appWithRoomThatCallsAnother(window: Window, sendableRoom: String, halls: Int = 0) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		func latchBuilder(of room: String) -> String {
			"@Instantiated(fulfilledByType: \"Loft\") let latchBuilder: \(room == sendableRoom ? "SendableErasedInstantiator" : "ErasedInstantiator")<(), any Latch>"
		}
		let gateBuilder = "@Instantiated(fulfilledByType: \"Den\") let gateBuilder: ErasedInstantiator<(), any Gate>"
		let lofts = [type.type("Loft", isLibraryType: true, conformance: "Latch", fulfilling: "Latch", [halls == 0 ? gateBuilder : "@Instantiated let hall1: Hall1"])] + (1..<(halls + 1)).map { hall in
			type.type("Hall\(hall)", [hall == halls ? gateBuilder : "@Instantiated let hall\(hall + 1): Hall\(hall + 1)"])
		}
		return LibraryOwnTreeApp(name: "libraries-side-by-side", text: """
		// module: Base package: shop
		public protocol Gate: AnyObject, Sendable {}
		public protocol Stair: AnyObject, Sendable {}
		public protocol Porch: AnyObject, Sendable {}
		public protocol Latch: AnyObject, Sendable {}
		public protocol Window: Sendable {}
		// module: Dens package: shop
		import Base
		\(type.type("Den", isLibraryType: true, conformance: "Gate", fulfilling: "Gate", [latchBuilder(of: "Den"), "@Instantiated(fulfilledByType: \"Pantry\") let stairBuilder: ErasedInstantiator<(), any Stair>"]))
		// module: Pantries package: shop
		import Base
		\(type.type("Pantry", isLibraryType: true, conformance: "Stair", fulfilling: "Stair", ["@Instantiated(fulfilledByType: \"Workshop\") let porchBuilder: ErasedInstantiator<(), any Porch>"]))
		// module: Workshops package: shop
		import Base
		\(type.type("Workshop", isLibraryType: true, conformance: "Porch", fulfilling: "Porch", [latchBuilder(of: "Workshop"), window.rawValue]))
		// module: Lofts package: shop
		import Base
		import Dens
		\(lofts.joined(separator: "\n"))
		// module: House package: shop
		import Base
		import Dens
		import Pantries
		import Workshops
		import Lofts
		\(type.type("Front", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Den\") let gateBuilder: ErasedInstantiator<(), any Gate>"]))
		// module: App package: shop
		import Base
		import House
		import Dens
		import Pantries
		import Workshops
		import Lofts
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let front: Front"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, dependsOnlyOnImports: true)
	}

	/// Doubles the size of `app` twice, and expects the levels handed on to take no more than twice the further steps each time.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func expectStepsGrowNoFasterThanSizes(_ app: (Int) -> LibraryOwnTreeApp) async throws {
		var counts = [Int]()
		for size in [4, 8, 16] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: app(size).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			counts.append(work.recorded.first { $0.step == .answeringReadsFromAbove }?.elementCount ?? 0)
		}
		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] <= 2 * (counts[1] - counts[0]), "\(counts)")
	}

	/// Compiles `app` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(_ app: LibraryOwnTreeApp, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			filesToDelete: &files,
		)
	}
}
