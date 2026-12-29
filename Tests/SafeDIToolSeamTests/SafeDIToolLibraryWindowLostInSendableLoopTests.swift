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

/// `Room`, a library type, opens a loop of `Hall` and `Nook` through `SendableInstantiator`s, and each `Nook` makes a `Lamp`. The
/// app’s `Pane` fills `Hall`’s window and reads the `Lamp` only if available. One module hands each `Pane` the `Lamp` of the
/// `Nook` above it, which the library’s `@Sendable` builder can’t. SafeDI 2.4.6 gives the same error where `Block`, another
/// library type, doesn’t leave open the place that leads to `Room`.
struct SafeDIToolLibraryWindowLostInSendableLoopTests: ~Copyable {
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

	/// SafeDI 2.4.6 leaves every `Hall`’s window empty without a word.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsErrorNamingTheLineThatHandsLampOn_whenNookMakesItBehindSendableBuilder(reversed: Bool) async throws {
		let app = Self.app(hallReceivesLamp: false)
		var files = [URL]()
		defer { filesToDelete += files }
		let error = await #expect(throws: SafeDIToolMultiModuleTestError.self) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		let message = try "\(#require(error).underlyingError)"
		#expect(try message[#require(message.range(of: "error: ")).lowerBound...].components(separatedBy: "\n").first == "error: `Pane` receives `item: Lamp?`, which `Nook` declares between where `Nook` instantiates `next: SendableInstantiator<Hall>` and where `Nook` instantiates it again. Inline, the `Hall` built again receives `Nook`’s `item`, but SafeDI hands the builder for `Hall`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) the same values at every level of that cycle. Declare `@Received(onlyIfAvailable: true) let item: Lamp?` on `Hall`, so each `Hall` receives the `item` of its own level and hands it on, or declare an @Instantiable type that fulfills `Window` in module `Rooms` or a module it lists among its SafeDI dependencies.")
	}

	/// The line that the error asks for: every round’s window then holds the `Lamp` that one module gives it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachWindowTheLampOfItsRound_whenHallReceivesItAsTheErrorAsks(reversed: Bool) async throws {
		let app = Self.app(hallReceivesLamp: true)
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

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app(hallReceivesLamp: Bool) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		let text = """
		// module: Shapes package: shop
		public protocol Home: AnyObject, Sendable {}
		public protocol Den: AnyObject, Sendable {}
		public protocol Window: AnyObject, Sendable {}
		\(type.type("Lamp", []))
		// module: Plans package: shop
		import Shapes
		\(type.type("Block", isLibraryType: true, ["@Instantiated let home: any Home"]))
		// module: Houses package: shop
		import Shapes
		\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", ["@Instantiated let den: any Den"]))
		// module: Rooms package: shop
		import Shapes
		\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let nook: SendableInstantiator<Nook>"]))
		\(type.type("Hall", (hallReceivesLamp ? ["@Received(onlyIfAvailable: true) let item: Lamp?"] : []) + ["@Instantiated let next: SendableInstantiator<Nook>", window]))
		\(type.type("Nook", ["@Instantiated let item: Lamp", "@Instantiated let next: SendableInstantiator<Hall>"]))
		// module: Streets package: shop
		import Shapes
		import Plans
		import Houses
		import Rooms
		\(type.type("Street", isLibraryType: true, ["@Instantiated let block: Block"]))
		// module: App package: shop
		import Shapes
		import Plans
		import Houses
		import Rooms
		import Streets
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", ["@Received(onlyIfAvailable: true) let item: Lamp?"]))
		\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
		"""
		return LibraryOwnTreeApp(name: "window-lost-in-sendable-loop", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
