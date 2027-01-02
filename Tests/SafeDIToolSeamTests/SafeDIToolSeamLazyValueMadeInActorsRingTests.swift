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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// Libraries that open each other’s screens in a ring: an `Album` opens the actor `Editor`, which opens a `Share`, which opens the
/// next `Album`. The `Root` makes a `Lamp`, and each `Share` makes one of its own for what it opens. So the function that builds an
/// `Editor` is called with the `Root`’s `Lamp` in the first round and with a `Share`’s in every later one, and may capture neither.
struct SafeDIToolSeamLazyValueMadeInActorsRingTests: ~Copyable {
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

	@Test(arguments: Ring.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatOneModuleBuilds_whenEachShareOfTheActorsRingMakesItsOwnLamp(ring: Ring, reversed: Bool) async throws {
		let app = ring.libraryApp
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	// MARK: Private

	/// What a `Share` opens and what else the `Root` has, each module listing only those it imports.
	enum Ring: String, CaseIterable {
		/// It opens the next `Album` itself.
		case shareOpensAlbum
		/// It opens a `Frame` of another library, which opens the `Album`.
		case shareOpensFrame
		/// It opens the next `Album` itself. The `Root` also has a lazy `Torch` for its `Room`, whose `Hall` opens a `Room` again,
		/// and each `Porch` makes a `Torch` of its own for the rooms it opens.
		case rootHasAnotherLoop

		var libraryApp: LibraryOwnTreeApp {
			let shares = switch self {
			case .shareOpensAlbum, .rootHasAnotherLoop:
				"""
				// module: Shares package: Shop
				import Albums
				import Base
				import SafeDI
				@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Sheet).self])
				public final class Share: Instantiable, Sheet, @unchecked Sendable {
					public init(number: Int, album: ErasedInstantiator<Int, any Page>, lamp: Lamp) { self.number = number; self.album = album; self.lamp = lamp }
					@Forwarded public let number: Int
					@Instantiated(fulfilledByType: "Album") public let album: ErasedInstantiator<Int, any Page>
					@Instantiated public let lamp: Lamp
				}
				"""
			case .shareOpensFrame:
				"""
				// module: Shares package: Shop
				import Albums
				import Base
				import Frames
				import SafeDI
				@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Sheet).self])
				public final class Share: Instantiable, Sheet, @unchecked Sendable {
					public init(lamp: Lamp, frame: Instantiator<Frame>, number: Int) { self.lamp = lamp; self.frame = frame; self.number = number }
					@Instantiated public let lamp: Lamp
					@Instantiated public let frame: Instantiator<Frame>
					@Forwarded public let number: Int
				}
				"""
			}
			let root = switch self {
			case .shareOpensAlbum, .shareOpensFrame:
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable, @unchecked Sendable {
					public init(lamp: Lamp, album: ErasedInstantiator<Int, any Page>) { self.lamp = lamp; self.album = album }
					@Instantiated public let lamp: Lamp
					@Instantiated(fulfilledByType: "Album") public let album: ErasedInstantiator<Int, any Page>
				}
				"""
			case .rootHasAnotherLoop:
				"""
				@Instantiable
				public final class Torch: Instantiable, Sendable {
					public init() {}
				}
				@Instantiable
				public final class Room: Instantiable, @unchecked Sendable {
					public init(torch: Torch, hallBuilder: Instantiator<Hall>, porchBuilder: Instantiator<Porch>) { self.torch = torch; self.hallBuilder = hallBuilder; self.porchBuilder = porchBuilder }
					@Received public let torch: Torch
					@Instantiated public let hallBuilder: Instantiator<Hall>
					@Instantiated public let porchBuilder: Instantiator<Porch>
				}
				@Instantiable
				public final class Hall: Instantiable, @unchecked Sendable {
					public init(roomBuilder: SendableInstantiator<Room>) { self.roomBuilder = roomBuilder }
					@Instantiated public let roomBuilder: SendableInstantiator<Room>
				}
				@Instantiable
				public final class Porch: Instantiable, @unchecked Sendable {
					public init(torch: SendableLazilyInstantiated<Torch>, roomBuilder: SendableInstantiator<Room>) { self.torch = torch; self.roomBuilder = roomBuilder }
					@Instantiated public let torch: SendableLazilyInstantiated<Torch>
					@Instantiated public let roomBuilder: SendableInstantiator<Room>
				}
				@Instantiable(isRoot: true)
				public final class Root: Instantiable, @unchecked Sendable {
					public init(lamp: Lamp, album: ErasedInstantiator<Int, any Page>, torch: LazilyInstantiated<Torch>, room: Room) { self.lamp = lamp; self.album = album; self.torch = torch; self.room = room }
					@Instantiated public let lamp: Lamp
					@Instantiated(fulfilledByType: "Album") public let album: ErasedInstantiator<Int, any Page>
					@Instantiated public let torch: LazilyInstantiated<Torch>
					@Instantiated public let room: Room
				}
				"""
			}
			var app = LibraryOwnTreeApp(name: rawValue, text: """
			// module: Base package: Shop
			import SafeDI
			@Instantiable
			public final class Lamp: Instantiable, Sendable {
				public init() {}
			}
			public protocol Page: AnyObject, Sendable {}
			public protocol Tool: AnyObject, Sendable {}
			public protocol Sheet: AnyObject, Sendable {}
			public protocol Text: AnyObject, Sendable {}
			// module: Frames package: Shop
			import Base
			import SafeDI
			@Instantiable(generateDependencyTree: true)
			public final class Frame: Instantiable, @unchecked Sendable {
				public init(album: ErasedInstantiator<Int, any Page>) { self.album = album }
				@Instantiated(fulfilledByType: "Album") public let album: ErasedInstantiator<Int, any Page>
			}
			// module: Captions package: Shop
			import Base
			import SafeDI
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Text).self])
			public final class Caption: Instantiable, Text, @unchecked Sendable {
				public init(lamp: Lamp) { self.lamp = lamp }
				@Received public let lamp: Lamp
			}
			// module: Albums package: Shop
			import Base
			import Captions
			import SafeDI
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Page).self])
			public final class Album: Instantiable, Page, @unchecked Sendable {
				public init(number: Int, editor: LazilyInstantiated<any Tool>, caption: any Text) { self.number = number; self.editor = editor; self.caption = caption }
				@Forwarded public let number: Int
				@Instantiated public let editor: LazilyInstantiated<any Tool>
				@Instantiated public let caption: any Text
			}
			// module: Editors package: Shop
			import Base
			import SafeDI
			@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Tool).self])
			public actor Editor: Instantiable, Tool {
				public init(lamp: Lamp, share: ErasedInstantiator<Int, any Sheet>) { self.lamp = lamp; self.share = share }
				@Received public let lamp: Lamp
				@Instantiated(fulfilledByType: "Share") public let share: ErasedInstantiator<Int, any Sheet>
			}
			\(shares)
			// module: App package: App
			import Albums
			import Base
			import Captions
			import Editors
			import Shares
			import Frames
			import SafeDI
			\(root)
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
			app.dependsOnlyOnImports = true
			app.swiftLanguageMode = "6"
			return app
		}
	}

	private var filesToDelete: [URL]
}
