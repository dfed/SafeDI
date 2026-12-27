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

/// A library builds `Hall`, a library type of another module, in a loop that leads back to `Hall` through the type that fills
/// its place. That type, or `Hall` itself, reads `Flame` only if available, and the module above the library alone declares a
/// type for it. Each round of the loop has to be handed the `Flame`, or SafeDI has to say that it can’t be: a round that got
/// `nil` without a word would leave out a value the first round has.
struct SafeDIToolLibraryLoopReadsCallersPlaceTests: ~Copyable {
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

	/// `House` and `Hall` both hold the loop behind a `Sendable` builder, whose function can’t capture the plain level that holds
	/// the `Flame`.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnhandedPlace_whenHallReadsPlaceAndLoopComesBackInSendableFunction(reversed: Bool) async {
		let modules = Self.app(
			name: "hall-reads-flame",
			hall: ["@Instantiated let stairBuilder: SendableInstantiator<Stair>", "@Instantiated let lamp: any Lamp", Self.optionalFlame],
			stair: ["@Instantiated let hallBuilder: Instantiator<Hall>"],
			candle: ["@Instantiated let stairBuilder: Instantiator<Stair>"],
			house: ["@Instantiated let stairBuilder: SendableInstantiator<Stair>"],
		).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):5:2: error: SafeDI cannot hand every `Hall` in `Hall`’s dependency tree what the caller of `Hall` builds for `flame: (any Flame)?`: the tree builds `Hall` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Flame` in module `Houses` or a module it lists among its SafeDI dependencies, so `Hall`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The type that fills `Hall`’s place reads the `Flame`, and opens the next `Hall` in a `@Sendable` function.
	@Test(arguments: [false, true])
	mutating func generate_throwsUnhandedPlace_whenFillReadsPlaceAndOpensNextRoundInSendableFunction(reversed: Bool) async {
		let modules = Self.app(
			name: "candle-reads-flame",
			hall: ["@Instantiated let stairBuilder: SendableInstantiator<Stair>", "@Instantiated let lamp: any Lamp"],
			stair: ["@Instantiated let hallBuilder: Instantiator<Hall>"],
			candle: ["@Instantiated let hallBuilder: SendableInstantiator<Hall>", Self.optionalFlame],
			house: ["@Instantiated let stairBuilder: Instantiator<Stair>"],
		).modules(reversed: reversed)
		await assertThrowsMultiModuleError(inModule: "Houses", diagnostics: { fixtures in
			"""
			\(fixtures["Houses"]!["Houses.swift"]):\(reversed ? 10 : 11):2: error: SafeDI cannot hand every `Candle` in `House`’s dependency tree what the caller of `House` builds for `flame: (any Flame)?`: the tree builds `Candle` again inside a `@Sendable` function, which cannot read it. To fix this, declare an @Instantiable type that fulfills `Flame` in module `Houses` or a module it lists among its SafeDI dependencies, so `House`’s tree builds it.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Landing` builds a `Hall` beside the loop, which hands each round what it is handed itself.
	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsFlame_whenHallStandsBesideLoop(flameIsRequired: Bool, reversed: Bool) async throws {
		let app = Self.app(
			name: "hall-beside-loop",
			hall: ["@Instantiated let stair: Stair", "@Received(onlyIfAvailable: true) let upperHall: Hall?"],
			stair: ["@Instantiated(fulfilledByType: \"Candle\") let lamp: any Lamp", "@Instantiated let hallBuilder: SendableInstantiator<Hall>"],
			candle: [
				"@Instantiated(fulfilledByType: \"Hall\", erasedToConcreteExistential: true) let hallBuilder: ErasedInstantiator<(), AnyHall>",
				flameIsRequired ? "@Instantiated let flame: any Flame" : Self.optionalFlame,
			],
			house: ["@Instantiated let landing: Landing"],
			landing: ["@Instantiated let upperHall: Hall", "@Instantiated let stairBuilder: Instantiator<Stair>"],
		)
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

	private static let optionalFlame = "@Instantiated(onlyIfAvailable: true) let flame: (any Flame)?"

	private static func app(name: String, hall: [String], stair: [String], candle: [String], house: [String], landing: [String]? = nil) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let text = """
		// module: Halls package: shop
		public protocol Lamp: Sendable {}
		public protocol Flame: Sendable {}
		\(type.type("Hall", isLibraryType: true, hall))
		\(type.type("Stair", stair))
		public final class AnyHall: @unchecked Sendable {
			public init(_ hall: Hall) { self.hall = hall }
			public let hall: Hall
		}
		// module: Houses package: shop
		import Halls
		\(type.type("House", isLibraryType: true, house))
		\(type.type("Candle", conformance: "Lamp", fulfilling: "Lamp", candle))
		\(landing.map { type.type("Landing", $0) } ?? "")
		// module: App package: shop
		import Halls
		import Houses
		\(type.type("Match", conformance: "Flame", fulfilling: "Flame", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""
		return LibraryOwnTreeApp(name: name, text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
	}
}
