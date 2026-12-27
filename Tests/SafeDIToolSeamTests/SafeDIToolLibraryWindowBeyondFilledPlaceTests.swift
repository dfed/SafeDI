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

/// `Pole` fills the place of the library type `Porch`, which `Passage` opens by a `Sendable` builder, and opens the next `Passage`
/// again, by itself and through a `Hall`. In each round `Passage` opens a `Door`, whose `window` only the app can fill.
///
/// `House` can’t name every way round to a `window` in its levels, so the library notes for which rounds a place would stay `nil`.
struct SafeDIToolLibraryWindowBeyondFilledPlaceTests: ~Copyable {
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

	/// SafeDI 2.4.6 refuses the app.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundTheAppsWindow_whenLoopComesBackThroughFilledPlaceByTwoWays(reversed: Bool) async throws {
		let app = Self.app()
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app() -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "window-beyond-filled-place", text: """
		// module: Doors package: shop
		public protocol Window: Sendable {}
		public protocol Hook: Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Door", isLibraryType: true, ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
		\(type.type("Porch", isLibraryType: true, ["@Instantiated let hook: any Hook"]))
		// module: Houses package: shop
		import Doors
		\(type.type("Passage", ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let door: SendableInstantiator<Door>", "@Instantiated let lamp: Lamp"]))
		\(type.type("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]))
		\(type.type("Pole", conformance: "Hook", fulfilling: "(any Hook)", ["@Received let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>", "@Instantiated let hall: Instantiator<Hall>"]))
		\(type.type("House", isLibraryType: true, ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]))
		// module: App package: shop
		import Doors
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "(any Window)", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
