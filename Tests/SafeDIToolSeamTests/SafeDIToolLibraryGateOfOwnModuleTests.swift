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

/// `Block` leaves a home open, which `House` fills, and `House` opens the next `Block` through a `Sendable` door and leaves a
/// `Den` open. `Street` holds a `Gate`, a library type of its own module, which holds the first `Block`: so the level that a
/// later round takes is a member of `Gate`’s, and stands around a level of the called libraries.
struct SafeDIToolLibraryGateOfOwnModuleTests: ~Copyable {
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

	@Test(arguments: Town.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenLibraryTypeOfOwnModuleLeadsIntoTheLoop(town: Town, reversed: Bool) async throws {
		let app = town.app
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

	// MARK: Town

	struct Town: CustomTestStringConvertible, Sendable {
		let testDescription: String
		/// How `Block` holds its home, `House` the next `Block`, and `House` its den.
		let home: String
		let block: String
		let den: String
		let streetHoldsHouse: Bool

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Plans package: town
			public protocol Home: Sendable {}
			public protocol Den: Sendable {}
			public protocol Window: Sendable {}
			\(type.type("Block", isLibraryType: true, [home]))
			// module: Houses package: town
			import Plans
			\(type.type("House", isLibraryType: true, conformance: "Home", fulfilling: "Home", [block, den]))
			// module: Streets package: town
			import Houses
			import Plans
			\(type.type("Gate", isLibraryType: true, ["@Instantiated let block: Block"]))
			\(type.type("Room", isLibraryType: true, conformance: "Den", fulfilling: "Den", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]))
			\(type.type("Street", isLibraryType: true, (streetHoldsHouse ? ["@Instantiated let house: House"] : []) + ["@Instantiated let gate: Gate"]))
			// module: App package: town
			import Houses
			import Plans
			import Streets
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(type.type("Root", isRoot: true, ["@Instantiated let street: Street"]))
			"""
			return LibraryOwnTreeApp(name: "library-gate-of-own-module", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		static let all = [
			Town(
				testDescription: "a lazy home, and a Sendable builder for the next block",
				home: "@Instantiated let home: LazilyInstantiated<any Home>",
				block: "@Instantiated let block: SendableInstantiator<Block>",
				den: "@Instantiated let den: any Den",
				streetHoldsHouse: false,
			),
			Town(
				testDescription: "builders for home and den, a lazy next block, and a house on the street",
				home: "@Instantiated(fulfilledByType: \"House\") let houseBuilder: ErasedInstantiator<(), any Home>",
				block: "@Instantiated let block: SendableLazilyInstantiated<Block>",
				den: "@Instantiated(fulfilledByType: \"Room\") let denBuilder: ErasedInstantiator<(), any Den>",
				streetHoldsHouse: true,
			),
		]
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
