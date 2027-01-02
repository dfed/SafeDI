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

/// Later rounds of a library’s loop that closes through more than one of its types: a frame around the place, a hall that
/// forwards the pass, or a fill that is a library type itself. Each app is judged by its rooms, each opened with a pass of
/// its own, against the same types in one module.
struct SafeDIToolLibraryLaterRoundThroughFrameTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsRoom_whenFillOfFrameWithAPassOfItsOwnIsALibraryTypeThatOpensTheNextRoom(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.doorFillsPanelText,
			openedValues: """
			{
				let passes = [Pass(), Pass(), Pass()]
				var guests = [Root().roomBuilder.instantiate(passes[0]).guest.instance as! LiveGuest]
				for pass in passes.dropFirst() {
					let door = guests[guests.count - 1].frame.panel.instance as! Door
					guests.append(door.roomBuilder.instantiate(pass).guest.instance as! LiveGuest)
				}
				return zip(guests, passes).map { $0.pass === $1 }
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsGuestThePassOfItsHall_whenAnotherFillBuildsTheRoomWithAPassOfItsOwn(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.atticBuildsRoomText,
			openedValues: """
			{
				let (root, first, second) = (Root(), Pass(), Pass())
				func pass(in room: Room) -> Pass { (room.guest.instance as! LiveGuest).pass }
				func roomOfHall(behind room: Room, with pass: Pass) -> Room {
					(room.host.instance as! LiveHost).door.hallBuilder.instantiate(pass).room
				}
				let attic = root.room.atticBuilder.instantiate() as! LiveAttic
				let nextRoom = roomOfHall(behind: attic.room, with: second)
				return [
					pass(in: root.room) === root.pass,
					pass(in: attic.room) === attic.pass,
					pass(in: roomOfHall(behind: root.room, with: first)) === first,
					pass(in: nextRoom) === second,
					pass(in: nextRoom) === attic.pass,
				]
			}()
			""",
			reversed: reversed,
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsTypeInFrameThePassOfItsRoom_whenFrameDeclaresNoPass(reversed: Bool) async throws {
		try await expectSameValuesAsOneModule(
			text: Self.framePassesOnText,
			openedValues: """
			{
				let passes = [Pass(), Pass(), Pass()]
				var guests = [Root().roomBuilder.instantiate(passes[0]).guest.instance as! LiveGuest]
				for pass in passes.dropFirst() {
					let door = (guests[guests.count - 1].frame.inner.panel.instance as! LivePanel).door
					guests.append(door.roomBuilder.instantiate(pass).guest.instance as! LiveGuest)
				}
				return zip(guests, passes).flatMap { [$0.pass === $1, $0.frame.inner.pass === $1] }
			}()
			""",
			reversed: reversed,
		)
	}

	// MARK: Apps

	/// `Door`, a library type, fills the panel of the `Frame` in which the guest stands, and builds the next room.
	private static let doorFillsPanelText = """
	// module: Base package: shop
	public protocol Guest: Sendable {}
	public protocol Panel: Sendable {}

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
	public final class Frame: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, panel: SendableLazilyInstantiated<any Panel>) {
	        self.pass = pass
	        self.panel = panel
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let panel: SendableLazilyInstantiated<any Panel>
	}

	// module: Feature package: shop
	import Base

	@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Panel).self])
	public final class Door: Instantiable, Panel, @unchecked Sendable {
	    public init(roomBuilder: SendableInstantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: SendableInstantiator<Room>
	}

	// module: App package: shop
	import Base
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Guest).self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass, frame: Frame) {
	        self.pass = pass
	        self.frame = frame
	    }

	    @Received public let pass: Pass
	    @Instantiated public let frame: Frame
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: SendableInstantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: SendableInstantiator<Room>
	}
	"""

	/// `LiveAttic`, which fills a third place of the room, holds a pass of its own and builds a room outside the loop of halls.
	private static let atticBuildsRoomText = """
	// module: Base package: shop
	public protocol Guest: Sendable {}
	public protocol Host: Sendable {}
	public protocol Attic: Sendable {}

	@Instantiable
	public final class Pass: Instantiable, @unchecked Sendable {
	    public init() {}
	}

	@Instantiable(generateDependencyTree: true)
	public final class Room: Instantiable, @unchecked Sendable {
	    public init(guest: SendableLazilyInstantiated<any Guest>, host: SendableLazilyInstantiated<any Host>, atticBuilder: SendableErasedInstantiator<(), any Attic>) {
	        self.guest = guest
	        self.host = host
	        self.atticBuilder = atticBuilder
	    }

	    @Instantiated public let guest: SendableLazilyInstantiated<any Guest>
	    @Instantiated public let host: SendableLazilyInstantiated<any Host>
	    @Instantiated(fulfilledByType: "LiveAttic") public let atticBuilder: SendableErasedInstantiator<(), any Attic>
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

	// module: Feature package: shop
	import Base

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(hallBuilder: SendableInstantiator<Hall>) {
	        self.hallBuilder = hallBuilder
	    }

	    @Instantiated public let hallBuilder: SendableInstantiator<Hall>
	}

	// module: App package: shop
	import Base
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Guest).self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass) {
	        self.pass = pass
	    }

	    @Received public let pass: Pass
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Host).self])
	public final class LiveHost: Instantiable, Host, @unchecked Sendable {
	    public init(door: Door) {
	        self.door = door
	    }

	    @Instantiated public let door: Door
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Attic).self])
	public final class LiveAttic: Instantiable, Attic, @unchecked Sendable {
	    public init(pass: Pass, room: Room) {
	        self.pass = pass
	        self.room = room
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let room: Room
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, room: Room) {
	        self.pass = pass
	        self.room = room
	    }

	    @Instantiated public let pass: Pass
	    @Instantiated public let room: Room
	}
	"""

	/// `Inner` reads the room’s pass inside `Frame`, which declares none.
	private static let framePassesOnText = """
	// module: Base package: shop
	public protocol Guest: Sendable {}
	public protocol Panel: Sendable {}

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

	@Instantiable
	public final class Inner: Instantiable, @unchecked Sendable {
	    public init(pass: Pass, panel: SendableLazilyInstantiated<any Panel>) {
	        self.pass = pass
	        self.panel = panel
	    }

	    @Received public let pass: Pass
	    @Instantiated public let panel: SendableLazilyInstantiated<any Panel>
	}

	@Instantiable(generateDependencyTree: true)
	public final class Frame: Instantiable, @unchecked Sendable {
	    public init(inner: Inner) {
	        self.inner = inner
	    }

	    @Instantiated public let inner: Inner
	}

	// module: Feature package: shop
	import Base

	@Instantiable(generateDependencyTree: true)
	public final class Door: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: SendableInstantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: SendableInstantiator<Room>
	}

	// module: App package: shop
	import Base
	import Feature

	@Instantiable(fulfillingAdditionalTypes: [(any Guest).self])
	public final class LiveGuest: Instantiable, Guest, @unchecked Sendable {
	    public init(pass: Pass, frame: Frame) {
	        self.pass = pass
	        self.frame = frame
	    }

	    @Received public let pass: Pass
	    @Instantiated public let frame: Frame
	}

	@Instantiable(fulfillingAdditionalTypes: [(any Panel).self])
	public final class LivePanel: Instantiable, Panel, @unchecked Sendable {
	    public init(door: Door) {
	        self.door = door
	    }

	    @Instantiated public let door: Door
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(roomBuilder: SendableInstantiator<Room>) {
	        self.roomBuilder = roomBuilder
	    }

	    @Instantiated public let roomBuilder: SendableInstantiator<Room>
	}
	"""

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectSameValuesAsOneModule(text: String, openedValues: String?, reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "later-round-through-frame", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil, openedValues: openedValues)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}
}
