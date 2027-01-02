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

/// A library type's generated initializer takes a value as an autoclosure, and holds it in a `LazilyInstantiated` for the code
/// that reads it. Where no code does, Swift warns of the constant, and a team that treats warnings as errors can't build.
struct SafeDIToolSeamUnreadParameterTests: ~Copyable {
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

	/// The `Room` is handed the `Leaf` that the `House` is forwarded, so nothing reads the `Leaf` that the `Town` is handed.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoWrapper_whenEveryReaderIsHandedValueOfAnotherDeclaration(reversed: Bool) async throws {
		#expect(try await linesNamingLazilyInstantiatedLeaf(in: Self.app(townBuildsDesk: false), reversed: reversed) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesWrapper_whenTypeBuiltByLibraryItselfReadsValueToo(reversed: Bool) async throws {
		#expect(try await linesNamingLazilyInstantiatedLeaf(in: Self.app(townBuildsDesk: true), reversed: reversed) == [
			"let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf)",
		])
	}

	/// The fill that reads the `Leaf` closes a cycle in the library `Room` of another module, so its place stays `nil`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoWrapper_whenOnlyReaderIsInFillLeftNil(reversed: Bool) async throws {
		#expect(try await linesNamingLazilyInstantiatedLeaf(in: Self.appWithFillLeftNil().withLibraryTypesForRoots, reversed: reversed) == [])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The lines of the generated initializer of the library `Town` that make a wrapper of a `Leaf`. The compiler checks the code.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func linesNamingLazilyInstantiatedLeaf(in app: LibraryOwnTreeApp, reversed: Bool) async throws -> [String] {
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, filesToDelete: &filesToDelete)
		let code = try #require(output.modules["Towns"]?.generatedFiles["Towns.swift"])
		return code.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains("LazilyInstantiated<Leaf>(") }
	}

	/// `Street` builds the `House` through a `Sendable` builder. `Pane`, which fills the place of the `Room` beneath it, reads the
	/// `Leaf` and builds the `Room` again.
	private static func app(townBuildsDesk: Bool) -> LibraryOwnTreeApp {
		let text = """
		// module: Rooms package: Town
		public protocol Window: AnyObject, Sendable {}
		@Instantiable
		public final class Leaf: Instantiable, @unchecked Sendable {
			public init() {  }
		}
		@Instantiable
		public final class Shelf: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf) { self.leaf = leaf }
			@Received public let leaf: Leaf
		}
		@Instantiable(generateDependencyTree: true)
		public final class Room: Instantiable, @unchecked Sendable {
			public init(window: SendableLazilyInstantiated<any Window>, shelf: Shelf) { self.window = window; self.shelf = shelf }
			@Instantiated public let window: SendableLazilyInstantiated<any Window>
			@Instantiated public let shelf: Shelf
		}
		// module: Houses package: Town
		import Rooms
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf, roomBuilder: Instantiator<Room>) { self.leaf = leaf; self.roomBuilder = roomBuilder }
			@Forwarded public let leaf: Leaf
			@Instantiated public let roomBuilder: Instantiator<Room>
		}
		// module: Streets package: Town
		import Rooms
		import Houses
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(houseBuilder: SendableInstantiator<House>) { self.houseBuilder = houseBuilder }
			@Instantiated public let houseBuilder: SendableInstantiator<House>
		}
		// module: Towns package: Town
		import Rooms
		import Houses
		import Streets
		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
			public init(street: Street\(townBuildsDesk ? ", deskBuilder: SendableInstantiator<Desk>" : "")) { self.street = street\(townBuildsDesk ? "; self.deskBuilder = deskBuilder" : "") }
			@Instantiated public let street: Street
			\(townBuildsDesk ? "@Instantiated public let deskBuilder: SendableInstantiator<Desk>" : "")
		}
		@Instantiable
		public final class Desk: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf) { self.leaf = leaf }
			@Received public let leaf: Leaf
		}
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
			public init(renamed: Leaf, roomBuilder: Instantiator<Room>) { self.renamed = renamed; self.roomBuilder = roomBuilder }
			@Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) public let renamed: Leaf
			@Instantiated public let roomBuilder: Instantiator<Room>
		}
		// module: App package: Town
		import Rooms
		import Houses
		import Streets
		import Towns
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf, town: Town) { self.leaf = leaf; self.town = town }
			@Instantiated public let leaf: Leaf
			@Instantiated public let town: Town
		}
		"""
		return LibraryOwnTreeApp(name: "unread-parameter-hidden", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}

	/// `Pane` reads the `Leaf` and builds the `Shell` again, whose place it fills.
	private static func appWithFillLeftNil() -> LibraryOwnTreeApp {
		let text = """
		// module: Plans package: Town
		public protocol Window: Sendable {}
		public protocol Home: Sendable {}
		public protocol Den: Sendable {}
		@Instantiable
		public final class Leaf: Instantiable, @unchecked Sendable {
			public init() {  }
		}
		@Instantiable(generateDependencyTree: true)
		public final class Block: Instantiable, @unchecked Sendable {
			public init(houseBuilder: ErasedInstantiator<(), any Home>) { self.houseBuilder = houseBuilder }
			@Instantiated(fulfilledByType: "House") public let houseBuilder: ErasedInstantiator<(), any Home>
		}
		// module: Houses package: Town
		import Plans
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Home).self])
		public final class House: Instantiable, Home, @unchecked Sendable {
			public init(den: any Den) { self.den = den }
			@Instantiated public let den: any Den
		}
		// module: Rooms package: Town
		import Plans
		@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Den).self])
		public final class Room: Instantiable, Den, @unchecked Sendable {
			public init(shellBuilder: Instantiator<Shell>) { self.shellBuilder = shellBuilder }
			@Instantiated public let shellBuilder: Instantiator<Shell>
		}
		@Instantiable
		public final class Shell: Instantiable, @unchecked Sendable {
			public init(window: (any Window)?) { self.window = window }
			@Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		}
		// module: Streets package: Town
		import Houses
		import Plans
		import Rooms
		@Instantiable(generateDependencyTree: true)
		public final class Street: Instantiable, @unchecked Sendable {
			public init(block: Block) { self.block = block }
			@Instantiated public let block: Block
		}
		// module: Towns package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		@Instantiable(fulfillingAdditionalTypes: [(any Window).self])
		public final class Pane: Instantiable, Window, @unchecked Sendable {
			public init(leaf: Leaf, shellBuilder: Instantiator<Shell>) { self.leaf = leaf; self.shellBuilder = shellBuilder }
			@Received public let leaf: Leaf
			@Instantiated public let shellBuilder: Instantiator<Shell>
		}
		@Instantiable(generateDependencyTree: true)
		public final class Town: Instantiable, @unchecked Sendable {
			public init(street: Street) { self.street = street }
			@Instantiated public let street: Street
		}
		// module: App package: Town
		import Houses
		import Plans
		import Rooms
		import Streets
		import Towns
		@Instantiable(isRoot: true)
		public final class Root: Instantiable, @unchecked Sendable {
			public init(leaf: Leaf, town: Town) { self.leaf = leaf; self.town = town }
			@Instantiated public let leaf: Leaf
			@Instantiated public let town: Town
		}
		"""
		return LibraryOwnTreeApp(name: "unread-parameter-of-fill-left-nil", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
