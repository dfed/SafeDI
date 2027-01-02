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

/// A loop of the library type `Harbor` makes a `lantern` twice in each round, by value only if available at `Boat` and as a
/// lazy value at `Crane`, and `Keeper` beside the loop reads the app’s `lantern`, which is a lazy value too. The loop opens
/// at a lazy value and at a builder, and beneath it only the app can build `Engine`.
struct SafeDIToolLibraryLabelInManyFormsTests: ~Copyable {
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
	mutating func generate_handsEachReaderItsLantern_whenLoopMakesLabelInManyFormsBeneathTheAppsOwn(reversed: Bool) async throws {
		let app = Self.app()
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &files)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app() -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(name: "lantern-in-many-forms", text: """
		// module: Harbors package: shop
		\(type.type("Token", []))
		\(type.type("Lantern", ["@Received let token: Token"]))
		public final class Engine: Sendable {
			public init() {}
		}
		\(type.type("Pump", ["@Instantiated let engine: Engine"]))
		\(type.type("Dock", ["@Instantiated let boatBuilder: SendableInstantiator<Boat>", "@Instantiated let pump: Pump"]))
		\(type.type("Boat", ["@Instantiated let token: Token", "@Instantiated(onlyIfAvailable: true) let lantern: Lantern?", "@Instantiated let craneBuilder: SendableInstantiator<Crane>", "@Instantiated let dock: Dock", "@Instantiated let mast: Mast"]))
		\(type.type("Crane", ["@Instantiated let lantern: SendableLazilyInstantiated<Lantern>", "@Instantiated let dock: Dock"]))
		\(type.type("Mast", ["@Received(onlyIfAvailable: true) let lantern: Lantern?"]))
		\(type.type("Keeper", ["@Received(onlyIfAvailable: true) let lantern: SendableLazilyInstantiated<Lantern>?"]))
		\(type.type("Pier", ["@Instantiated let dock: LazilyInstantiated<Dock>", "@Instantiated let dockBuilder: Instantiator<Dock>", "@Instantiated let keeper: Keeper"]))
		\(type.type("Harbor", isLibraryType: true, ["@Instantiated let token: Token", "@Instantiated let pierBuilder: Instantiator<Pier>"]))
		// module: App package: shop
		import Harbors
		@Instantiable
		extension Engine: Instantiable {
			public static func instantiate() -> Engine { Engine() }
		}
		\(type.type("Root", isRoot: true, ["@Instantiated let lantern: SendableLazilyInstantiated<Lantern>", "@Instantiated let token: Token", "@Instantiated let harbor: Harbor"]))
		""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
