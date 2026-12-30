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

/// `House`, a library type, builds `Loft`, which holds an open place, `window`, beside builders of `Gate` and `Porch`, library
/// types of another module that open `Shed`. `House` fills the place of `Shed` with `Pole`, whose `Room` opens `Gate` again. The
/// app’s `Pane` fills `window` and receives the builder of `Gate` beside it.
struct SafeDIToolLibraryBuilderBesidePlaceTests: ~Copyable {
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

	/// `Room` declares a `window` of its own, so nothing past the builders can read `Loft`’s, and `Loft` builds them first in every
	/// order. SafeDI 2.4.6 refuses five of the twelve orders.
	@Test(arguments: Tree.ordersOfLoft, Tree.formsOfBuilder)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlaceTheBuilderBesideIt_whenEveryPlacePastTheBuilderHidesIt(order: [String], builder: String) async throws {
		try await compareWithOneModule(Tree(orderOfLoft: order, orderOfRoom: ["window", "gate"], builder: builder))
		try await compareWithOneModule(Tree(orderOfLoft: order, orderOfRoom: ["gate", "window"], builder: builder))
	}

	/// `Room` holds a `door` in place of a `window`, and the app’s `Door` reads the `window` of `Loft`.
	@Test(arguments: [["window", "gate", "porch"], ["window", "porch", "gate"], ["window", "gate"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlacePastTheBuilderWhatStandsBeforeIt_whenTheTypeThereDeclaresNoneOfItsLabel(order: [String]) async throws {
		try await compareWithOneModule(Tree(orderOfLoft: order, orderOfRoom: ["door", "gate"], placeOfRoom: "door"))
	}

	/// `Pole`, on the way from the builder of `Gate` to `Room`, reads the `window` of `Loft`, which declares it first.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsPlaceBeforeTheBuilder_whenTypeOnTheWayPastTheBuilderReadsIt() async throws {
		try await compareWithOneModule(Tree(orderOfLoft: ["window", "gate", "porch"], orderOfRoom: ["window", "gate"], isWindowReadByPole: true, isGateReadByPane: false))
	}

	/// `Loft` holds 65 windows, more than are followed at once, and `Room` declares all of them or all but the last, which the
	/// app’s `Leaf` then reads in `Room`’s `door`.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsPlacesWhatStandsBeforeThem_whenTypeHoldsMoreThan64PlacesBesideTheBuilder(isLastWindowReadByLeaf: Bool) async throws {
		try await compareWithOneModule(Tree(
			orderOfLoft: ["window", "gate", "porch"],
			orderOfRoom: isLastWindowReadByLeaf ? ["window", "door", "gate"] : ["window", "gate"],
			placeOfRoom: isLastWindowReadByLeaf ? "door" : "window",
			furtherWindows: 64,
			isLastWindowOfLoftAlone: isLastWindowReadByLeaf,
		))
	}

	// MARK: Growth

	/// `Loft` and `Room` hold as many windows as `Room` stands deep, so that the labels followed and the ways between the types
	/// grow together.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_followsLabelsOfPlacesTogether_whenPlacesAndTypesPastTheBuilderDouble() async throws {
		var steps = [Int]()
		for size in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			let modules = Tree(orderOfLoft: ["window", "gate", "porch"], orderOfRoom: ["window", "gate"], furtherWindows: size, passages: size).app.modules(reversed: false)
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingBuildsOnEveryWayToPlaces ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [366, 654, 1_230])
	}

	// MARK: Tree

	/// The app, by the order in which `Loft` and `Room` declare their properties.
	struct Tree {
		let orderOfLoft: [String]
		let orderOfRoom: [String]
		var builder = "Instantiator"
		/// The label of the open place that `Room` holds.
		var placeOfRoom = "window"
		var isWindowReadByPole = false
		var isGateReadByPane = true
		/// How many more windows `Loft` and `Room` hold each.
		var furtherWindows = 0
		/// Whether `Room` lacks the last of those windows, and what fills its `door` reads it.
		var isLastWindowOfLoftAlone = false
		/// How many types stand between `Pole` and `Room`.
		var passages = 0

		static let ordersOfLoft = [
			["window", "gate", "porch"], ["window", "porch", "gate"], ["gate", "window", "porch"],
			["gate", "porch", "window"], ["porch", "window", "gate"], ["porch", "gate", "window"],
		]
		static let formsOfBuilder = ["Instantiator", "SendableInstantiator", "LazilyInstantiated"]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let numbers = (0..<furtherWindows).map(String.init)
			func properties(in order: [String], furtherWindows numbers: [String]) -> [String] {
				order.flatMap { label in
					switch label {
					case "gate":
						["@Instantiated let gate: \(builder)<Gate>"]
					case "porch":
						["@Instantiated let porch: \(builder)<Porch>"]
					case "door":
						["@Instantiated(onlyIfAvailable: true) let door: (any Door)?"]
					default:
						([""] + numbers).map { "@Instantiated(onlyIfAvailable: true) let window\($0): (any Window\($0))?" }
					}
				}
			}
			let numberOfWindowRead = isLastWindowOfLoftAlone ? numbers.last ?? "" : ""
			let readsWindow = "@Received(onlyIfAvailable: true) let window\(numberOfWindowRead): (any Window\(numberOfWindowRead))?"
			let readsGate = "@Received(onlyIfAvailable: true) let gate: \(builder)<Gate>?"
			let typesToRoom = (0..<passages).map { "Passage\($0)" } + ["Room"]
			return LibraryOwnTreeApp(
				name: "\(orderOfLoft.joined(separator: "-")), \(orderOfRoom.joined(separator: "-")), \(builder)",
				text: """
				// module: Shapes package: shop
				public protocol Post: Sendable {}
				public protocol Door: Sendable {}
				\(([""] + numbers).map { "public protocol Window\($0): Sendable {}" }.joined(separator: "\n"))
				\(type.type("Shed", isLibraryType: true, ["@Instantiated let post: any Post"]))
				\(type.type("Gate", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				\(type.type("Porch", isLibraryType: true, ["@Instantiated let shed: Shed"]))
				// module: Houses package: shop
				import Shapes
				\(type.type("Room", properties(in: orderOfRoom, furtherWindows: isLastWindowOfLoftAlone ? numbers.dropLast() : numbers)))
				\((0..<passages).map { type.type("Passage\($0)", ["@Instantiated let next: Instantiator<\(typesToRoom[$0 + 1])>"]) }.joined(separator: "\n"))
				\(type.type("Pole", conformance: "Post", fulfilling: "Post", (isWindowReadByPole ? [readsWindow] : []) + ["@Instantiated let room: Instantiator<\(typesToRoom[0])>"]))
				\(type.type("Loft", properties(in: orderOfLoft, furtherWindows: numbers)))
				\(type.type("House", isLibraryType: true, ["@Instantiated let loft: Instantiator<Loft>"]))
				// module: App package: shop
				import Shapes
				import Houses
				\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
				\(type.type("Pane", conformance: "Window", fulfilling: "Window", placeOfRoom == "window" && isGateReadByPane ? [readsGate] : []))
				\(numbers.map { type.type("Pane\($0)", conformance: "Window\($0)", fulfilling: "Window\($0)", []) }.joined(separator: "\n"))
				\(type.type("Leaf", conformance: "Door", fulfilling: "Door", placeOfRoom == "door" ? [readsWindow] : []))
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compiles the app of `tree` in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ tree: Tree) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		let app = tree.app
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: false),
			oneModule: app.oneModule(reversed: false),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}
}
