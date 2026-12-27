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

	// MARK: Private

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
