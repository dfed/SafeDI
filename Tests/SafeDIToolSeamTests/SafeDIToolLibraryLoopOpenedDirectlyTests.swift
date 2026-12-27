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

/// `House` opens `Hall` directly and through `Passage`. `Hall` holds `Porch`, a library type of another module, whose place `Pole`
/// fills, and `Pole` opens `Hall` again. Where `Pole` opens `Porch` again too, through a `Sendable` builder, `House`’s direct way
/// needs a member for the plain level of `Hall` as the way through `Passage` does.
struct SafeDIToolLibraryLoopOpenedDirectlyTests: ~Copyable {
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

	@Test(arguments: Loop.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenHouseOpensLoopDirectlyAndThroughPassage(loop: Loop, reversed: Bool) async throws {
		let app = loop.app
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

	/// `House` opens `Hall` under many labels. Each gets its member for the plain level once, when the first way through `Passage`
	/// shows that `Hall` has one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToTheirNumber_whenHouseOpensLoopUnderManyLabels() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			var loop = Loop(testDescription: "\(count) labels")
			loop.house += (0..<count).map { "@Instantiated let hall\($0): Hall" }
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .readingPlacesOfEveryHoleType ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [662, 1_078, 1_910])
	}

	/// `House` opens a loop at each of its types, so the app’s call of `House` has a level for each, and a level holds a field for
	/// each value that `House` makes before it: the fields grow with the square of the types, and so does the work.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFieldsOfLibrarysPlaceInProportionToTheSquareOfItsTypes_whenHouseOpensLoopAtEveryType() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			try await steps.append(work(by: .bindingTypeBodies, whenHouseOpensLoopAtEachOf: count))
		}
		#expect(steps == [319, 763, 2_227])
	}

	/// Each reader of a place’s fields makes their list anew. The app’s call of `House` asks two things of it for each level,
	/// where a field is declared and whether it is the library’s parameter, and makes it once for both.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsFieldsOfPlaceOnceForEachReader_whenHouseHasOnePlace() async throws {
		let listed = try await work(by: .listingFieldsOfEveryWay, whenHouseOpensLoopAtEachOf: 1)
		#expect(listed == 9)
	}

	// MARK: Loop

	/// The app’s `Pane` fills the window.
	struct Loop: CustomTestStringConvertible {
		let testDescription: String
		var passage = ["@Instantiated let hall: Instantiator<Hall>"]
		var house = ["@Instantiated let hall: Hall", "@Instantiated let passage: Passage"]
		var pane = [String]()

		static let all = [
			Loop(testDescription: "Hall as a value"),
			Loop(
				testDescription: "Passage needs a window and opens itself again",
				passage: ["@Instantiated let window: any Window", "@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"],
			),
			Loop(
				testDescription: "Hall through a Sendable builder",
				house: ["@Instantiated let hall: SendableInstantiator<Hall>", "@Instantiated let passage: Passage"],
			),
			Loop(
				testDescription: "Hall through a builder, and a window that reads the lamp",
				house: ["@Instantiated let hall: Instantiator<Hall>", "@Instantiated let passage: Instantiator<Passage>"],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
		]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Porches package: shop
			public protocol Post: Sendable {}
			\(type.type("Porch", isLibraryType: true, ["@Instantiated let post: any Post"]))
			// module: Houses package: shop
			import Porches
			public protocol Window: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Passage", passage))
			\(type.type("Hall", ["@Instantiated let porch: Porch"]))
			\(type.type("Pole", conformance: "Post", fulfilling: "Post", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>", "@Instantiated let porch: SendableInstantiator<Porch>"]))
			\(type.type("House", isLibraryType: true, house))
			// module: App package: shop
			import Houses
			import Porches
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			"""
			return LibraryOwnTreeApp(name: "loop-opened-directly", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	/// The work of `step` for an app whose library `House` opens a loop at each of `count` types.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func work(by step: GenerationWork.Step, whenHouseOpensLoopAtEachOf count: Int) async throws -> Int {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let steppingStones = (0..<count).map { stone in
			type.type("Stone\(stone)", [stone == count - 1 ? "@Instantiated let hall: Hall" : "@Instantiated let stone\(stone + 1): Stone\(stone + 1)"])
		}
		let text = """
		// module: Houses package: shop
		public protocol Window: Sendable {}
		\(type.type("Lamp", []))
		\(type.type("Passage", ["@Instantiated let stone0: Stone0", "@Instantiated let lamp: Lamp"]))
		\(type.type("Hall", ["@Instantiated let window: any Window", "@Instantiated let passage: Instantiator<Passage>"]))
		\(steppingStones.joined(separator: "\n"))
		\(type.type("House", isLibraryType: true, ["@Instantiated let lamp: Lamp", "@Instantiated let passage: Passage"] + (0..<count).map { "@Instantiated let stone\($0): Stone\($0)" }))
		// module: App package: shop
		import Houses
		\(type.type("Pane", conformance: "Window", fulfilling: "Window", []))
		\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
		"""
		let app = LibraryOwnTreeApp(name: "loop-opened-at-every-type", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
	}

	private var filesToDelete: [URL]
}
