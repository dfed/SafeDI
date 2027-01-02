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

/// A library’s loop that forwards a pass to each room, and an app whose guest in the room reads it, in every order of every
/// type’s properties: which value a later round hands on never follows which property a type declares first. Each app is
/// judged by its first two rooms, each opened with a pass of its own, against the same types in one module.
struct SafeDIToolLibraryLaterRoundEveryOrderTests: ~Copyable {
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

	@Test(arguments: everyOrder(ofPropertiesIn: guestReadsPassText))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsRoom_whenGuestReadsTheRoomsPassAndOpensTheNextRoom(app: OrderedApp) async throws {
		try await expectSameValuesAsOneModule(
			text: app.text,
			openedValues: """
			{
				let (root, first, second) = (Root(), Pass(), Pass())
				let guest = root.roomBuilder.instantiate(first).guest.instance as! LiveGuest
				let nextGuest = guest.door.roomBuilder.instantiate(second).guest.instance as! LiveGuest
				return [guest.pass === first, nextGuest.pass === second]
			}()
			""",
			reversed: false,
		)
	}

	@Test(arguments: everyOrder(ofPropertiesIn: guestReadsErasedPassText))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsRoom_whenGuestReadsTheRoomsPassUnderAnotherType(app: OrderedApp) async throws {
		try await expectSameValuesAsOneModule(
			text: app.text,
			openedValues: """
			{
				let (root, first, second) = (Root(), Pass(), Pass())
				let guest = root.door.roomBuilder.instantiate(first).guest.instance as! LiveGuest
				let nextGuest = guest.door.roomBuilder.instantiate(second).guest.instance as! LiveGuest
				return [guest.pass.value === first, nextGuest.pass.value === second]
			}()
			""",
			reversed: false,
		)
	}

	@Test(arguments: everyOrder(ofPropertiesIn: hallForwardsPassText))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsRoom_whenGuestReadsThePassOfTheHallAroundTheRoom(app: OrderedApp) async throws {
		try await expectSameValuesAsOneModule(
			text: app.text,
			openedValues: """
			{
				let (root, first, second) = (Root(), Pass(), Pass())
				let guest = root.hallBuilder.instantiate(first).room.guest.instance as! LiveGuest
				let nextGuest = guest.door.hallBuilder.instantiate(second).room.guest.instance as! LiveGuest
				return [guest.pass.value === first, nextGuest.pass.value === second]
			}()
			""",
			reversed: false,
		)
	}

	@Test(arguments: everyOrder(ofPropertiesIn: hostBesideGuestText))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsRoom_whenGuestReadsThePassBesideAPlaceWithAPassOfItsOwn(app: OrderedApp) async throws {
		try await expectSameValuesAsOneModule(
			text: app.text,
			openedValues: """
			{
				let (root, first, second) = (Root(), Pass(), Pass())
				let room = root.roomBuilder.instantiate(first)
				let host = room.host.instance as! LiveHost
				let nextGuest = host.door.roomBuilder.instantiate(second).guest.instance as! LiveGuest
				return [(room.guest.instance as! LiveGuest).pass === first, nextGuest.pass === second, nextGuest.pass === host.pass]
			}()
			""",
			reversed: false,
		)
	}

	// MARK: Apps

	/// An app in one order of its types’ properties, told apart by the order’s number.
	struct OrderedApp: CustomTestStringConvertible {
		let number: Int
		let text: String

		var testDescription: String {
			"order \(number)"
		}
	}

	/// `LiveGuest`, which the app builds in a room, reads the pass that the room forwards and opens the door to the next room.
	private static let guestReadsPassText = """
	// module: Feature package: shop
	public protocol Guest: AnyObject, Sendable {}

	@Instantiable
	public final class Pass: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>) {
	        self.pass = pass
	        self.guest = guest
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Guest.self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass, door: Door) {
	        self.pass = pass
	        self.door = door
	    }

	    @Received public let pass: Pass
	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	"""

	/// Like `guestReadsPassText`, with the pass read under a type that hides its own, and a pass of the root’s.
	private static let guestReadsErasedPassText = """
	// module: Feature package: shop
	public protocol Guest: AnyObject, Sendable {}

	public final class AnyPass: @unchecked Sendable {
	    public init(_ value: Pass) {
	        self.value = value
	    }

	    public let value: Pass
	}

	@Instantiable
	public final class Pass: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>) {
	        self.pass = pass
	        self.guest = guest
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Guest.self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: AnyPass, door: Door) {
	        self.pass = pass
	        self.door = door
	    }

	    @Received(fulfilledByDependencyNamed: "pass", ofType: Pass.self, erasedToConcreteExistential: true) public let pass: AnyPass
	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, door: Door) {
	        self.pass = pass
	        self.door = door
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let door: Door
	}
	"""

	/// The pass is forwarded by the `Hall` around the room, which only receives it.
	private static let hallForwardsPassText = """
	// module: Feature package: shop
	public protocol Guest: AnyObject, Sendable {}

	public final class AnyPass: @unchecked Sendable {
	    public init(_ value: Pass) {
	        self.value = value
	    }

	    public let value: Pass
	}

	@Instantiable
	public final class Pass: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>) {
	        self.pass = pass
	        self.guest = guest
	    }

	    @Received public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Hall: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, room: Room) {
	        self.pass = pass
	        self.room = room
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let room: Room
	}

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(hallBuilder: Instantiator<Hall>) {
	        self.hallBuilder = hallBuilder
	    }

	    @Instantiated public let hallBuilder: Instantiator<Hall>
	}
	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Guest.self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: AnyPass, door: Door) {
	        self.pass = pass
	        self.door = door
	    }

	    @Received(fulfilledByDependencyNamed: "pass", ofType: Pass.self, erasedToConcreteExistential: true) public let pass: AnyPass
	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(hallBuilder: Instantiator<Hall>) {
	        self.hallBuilder = hallBuilder
	    }

	    @Instantiated public let hallBuilder: Instantiator<Hall>
	}
	"""

	/// `LiveHost` opens the door to the next room and holds a pass of its own, which `LiveGuest`, the other place’s, never reads.
	private static let hostBesideGuestText = """
	// module: Feature package: shop
	public protocol Guest: AnyObject, Sendable {}
	public protocol Host: AnyObject, Sendable {}

	@Instantiable
	public final class Pass: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, guest: SendableLazilyInstantiated<any Guest>, host: SendableLazilyInstantiated<any Host>) {
	        self.pass = pass
	        self.guest = guest
	        self.host = host
	    }

	    @Forwarded public let pass: Pass
	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	    @Instantiated public let host: SendableLazilyInstantiated<any Host>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	// module: App package: shop
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [Guest.self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass) {
	        self.pass = pass
	    }

	    @Received public let pass: Pass
	}

	@Instantiable(fulfillingAdditionalTypes: [Host.self])
	public final class LiveHost: Instantiable, Host, @unchecked Sendable {
	    public init(pass: Pass, door: Door) {
	        self.pass = pass
	        self.door = door
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: Instantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: Instantiator<Room>
	}
	"""

	/// `text` in every order of each run of its property declarations.
	private static func everyOrder(ofPropertiesIn text: String) -> [OrderedApp] {
		var orders = [[String]()]
		var run = [String]()
		for line in text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
			if line.hasPrefix("    @") {
				run.append(line)
			} else {
				let runInEveryOrder = everyOrder(of: run)
				orders = orders.flatMap { order in runInEveryOrder.map { order + $0 + [line] } }
				run = []
			}
		}
		return orders.enumerated().map { OrderedApp(number: $0.offset, text: $0.element.joined(separator: "\n")) }
	}

	private static func everyOrder(of lines: [String]) -> [[String]] {
		guard !lines.isEmpty else { return [[]] }
		return lines.indices.flatMap { index in
			var rest = lines
			let first = rest.remove(at: index)
			return everyOrder(of: rest).map { [first] + $0 }
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: String, openedValues: String?, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "later-round-every-order", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
