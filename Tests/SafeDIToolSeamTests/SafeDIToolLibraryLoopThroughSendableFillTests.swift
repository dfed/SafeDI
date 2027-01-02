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

/// The library type `House` builds each `Room` inside a `@Sendable` function, and a loop leads from `Room` through `Hall` back to
/// `Room`, and from `Hall` through `Porch`, whose place is filled in the module of `House`, to an `Attic` that is on the way to
/// the next `Hall`. The app has nothing for the optional `window` of `Room`.
struct SafeDIToolLibraryLoopThroughSendableFillTests: ~Copyable {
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

	/// SafeDI 2.4.6 reports an error for the library.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRoundsLampOn_whenLoopPassesPlaceFilledInItsModule(reversed: Bool) async throws {
		let app = LibraryOwnTreeApp(name: "loop-through-sendable-fill", text: """
		// module: Porches package: shop
		import SafeDI
		public protocol Post: Sendable {}
		@Instantiable(generateDependencyTree: true)
		public final class Porch: Instantiable, @unchecked Sendable {
		    public init(post: any Post) { self.post = post }
		    @Instantiated public let post: any Post
		}
		// module: Homes package: shop
		import Porches
		import SafeDI
		public protocol Window: Sendable {}
		@Instantiable
		public final class Lamp: Instantiable, @unchecked Sendable {
		    public init() {}
		}
		@Instantiable
		public final class Room: Instantiable, @unchecked Sendable {
		    public init(window: (any Window)?, attic: Attic) { self.window = window; self.attic = attic }
		    @Instantiated(onlyIfAvailable: true) public let window: (any Window)?
		    @Instantiated public let attic: Attic
		}
		@Instantiable
		public final class Attic: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, next: Instantiator<Hall>) { self.lamp = lamp; self.next = next }
		    @Received public let lamp: Lamp
		    @Instantiated public let next: Instantiator<Hall>
		}
		@Instantiable
		public final class Hall: Instantiable, @unchecked Sendable {
		    public init(lamp: Lamp, attic: Attic, next: Room, porch: SendableInstantiator<Porch>) { self.lamp = lamp; self.attic = attic; self.next = next; self.porch = porch }
		    @Instantiated public let lamp: Lamp
		    @Instantiated public let attic: Attic
		    @Instantiated public let next: Room
		    @Instantiated public let porch: SendableInstantiator<Porch>
		}
		@Instantiable(fulfillingAdditionalTypes: [Post.self])
		public final class Pole: Instantiable, Post, @unchecked Sendable {
		    public init(attic: Attic) { self.attic = attic }
		    @Instantiated public let attic: Attic
		}
		@Instantiable(generateDependencyTree: true)
		public final class House: Instantiable, @unchecked Sendable {
		    public init(room: SendableInstantiator<Room>) { self.room = room }
		    @Instantiated public let room: SendableInstantiator<Room>
		}
		// module: App package: shop
		import Homes
		import Porches
		import SafeDI
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(lamp: Lamp, house: House) { self.lamp = lamp; self.house = house }
		    @Instantiated public let lamp: Lamp
		    @Instantiated public let house: House
		}
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	/// `Pole`, which fills `Porch`’s place, opens `Hall` again in a `@Sendable` function, so `Pane` can’t have the `Lamp` that
	/// `Porch` makes on the way. The error names the type that declares the builder, not the library whose place it fills.
	@Test(arguments: [false, true])
	mutating func generate_throwsDeclarationBoundOnCycleReentryNamingFill_whenFillOpensLoopAgainInSendableFunction(reversed: Bool) async {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = LibraryOwnTreeApp(name: "fill-opens-loop-in-sendable-function", text: """
		// module: Porches package: shop
		public protocol Post: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Porch", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let post: any Post"]))
		// module: Houses package: shop
		import Porches
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Hall", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let porch: SendableInstantiator<Porch>"]))
		\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated let hall: SendableInstantiator<Hall>"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>"]))
		// module: App package: shop
		import Houses
		import Porches
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let lamp: Lamp?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):6:2: error: `Pane` receives `lamp: Lamp?`, which `Porch` declares between where `House` instantiates `hall: Instantiator<Hall>` and where `Pole` instantiates it again. Inline, the `Hall` built again receives `Porch`’s `lamp`, but SafeDI can hand the builder for `Hall`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`) the `lamp` of an earlier level of that cycle. Move `Pane` to module `Houses` or a module that `Houses` lists among its SafeDI dependencies.
			\(fixtures["Porches"]!["Porches.swift"]):\(reversed ? 11 : 10):2: note: `Porch` declares `lamp: Lamp` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
