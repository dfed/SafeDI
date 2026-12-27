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

/// `House`’s tree holds a loop that one type leads into and that also comes back through `Door`, a library type of another module,
/// whose place `Porch` fills. Where `Door` hands `Porch` a `Lamp`, the way round holds a value that the type leading into the
/// loop wasn’t handed, and that type’s level needs a member of its own for it.
struct SafeDIToolLibraryLoopWithValueOfFillTests: ~Copyable {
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
	mutating func generate_handsEveryRoundWhatOneModuleDoes_whenWayRoundFillsPlaceOfAnotherLibrary(loop: Loop, reversed: Bool) async throws {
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

	/// `House` holds `Room` under many labels, all of which are declarations of the type that leads into the loop. They are read
	/// once the first of them is found to lead to the window, not again for the others.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsDeclarationsInProportionToTheirNumber_whenHouseHoldsTheTypeThatLeadsIntoTheLoopUnderManyLabels() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			var loop = Loop.sendableDoor
			loop.house += (0..<count).map { "@Instantiated let room\($0): Room" }
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: loop.app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .readingPlacesOfEveryHoleType ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [])
	}

	/// The place is filled again and again on a loop that never leaves plain code, so each round is handed the level of the one
	/// before. The steps of the loop are read once for each place, however many types stand on it.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsStepsInProportionToTypes_whenWayRoundInPlainCodeIsLong() async throws {
		var steps = [Int]()
		for count in [8, 16, 32] {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: Loop.plainLoopBesideSendableFill(typesBetween: count).app.modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			steps.append(work.recorded.reduce(0) { $1.step == .findingValuesMadeAnew ? $0 + $1.elementCount : $0 })
		}
		#expect(steps == [])
	}

	// MARK: Loop

	/// `Door` is a library type of a module of its own, whose place `Porch` fills in `House`’s module. The app’s `Pane` fills the
	/// window.
	struct Loop: CustomTestStringConvertible {
		let testDescription: String
		var door = ["@Received let lamp: Lamp"]
		var types: [(name: String, declarations: [String])]
		var porch: [String]
		var house: [String]
		var pane = ["@Received let lamp: Lamp"]

		static let sendableDoor = Loop(
			testDescription: "Room leads in, and a Sendable builder opens Door",
			types: [
				("Room", ["@Received let lamp: Lamp", "@Instantiated let passage: Instantiator<Passage>"]),
				("Passage", ["@Instantiated let window: any Window", "@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>", "@Instantiated let door: SendableInstantiator<Door>"]),
			],
			porch: ["@Instantiated let room: LazilyInstantiated<Room>"],
			house: ["@Instantiated let room: Room", "@Instantiated let lamp: Lamp"],
		)

		/// `Porch` opens `Passage` in a `@Sendable` function, and the way from there through `Room` is plain.
		static func plainLoopBesideSendableFill(typesBetween count: Int) -> Loop {
			let names = ["Room"] + (0..<count).map { "Step\($0)" } + ["Passage"]
			return Loop(
				testDescription: "a plain loop beside a Sendable builder of Porch, \(count) types more",
				door: [],
				types: zip(names, names.dropFirst()).map { ($0, ["@Instantiated let next: LazilyInstantiated<\($1)>"]) } + [
					("Passage", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Instantiated let lamp: Lamp", "@Instantiated let room: Instantiator<Room>", "@Instantiated let door: Instantiator<Door>"]),
				],
				porch: ["@Instantiated let passage: SendableInstantiator<Passage>"],
				house: ["@Instantiated let room: Instantiator<Room>", "@Instantiated let lamp: Lamp"],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			)
		}

		static let all = [
			sendableDoor,
			Loop(
				testDescription: "Porch opens the last type of the loop",
				types: [
					("Room", ["@Instantiated let passage: Instantiator<Passage>"]),
					("Passage", ["@Instantiated let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>"]),
					("Hall", ["@Instantiated(onlyIfAvailable: true) let window: (any Window)?", "@Received let lamp: Lamp", "@Instantiated let attic: Instantiator<Attic>"]),
					("Attic", ["@Instantiated let room: LazilyInstantiated<Room>", "@Instantiated let door: Instantiator<Door>"]),
				],
				porch: ["@Instantiated let attic: SendableInstantiator<Attic>"],
				house: ["@Instantiated let room: Room", "@Instantiated let lamp: Lamp"],
			),
			Loop(
				testDescription: "Door makes the lamp, inside a loop of plain values",
				door: ["@Instantiated let lamp: Lamp"],
				types: [
					("Attic", ["@Instantiated let yard: Yard", "@Instantiated let door: Instantiator<Door>", "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"]),
					("Yard", ["@Instantiated let passage: Instantiator<Passage>"]),
					("Passage", ["@Instantiated let attic: Attic"]),
				],
				porch: ["@Instantiated let attic: Attic"],
				house: ["@Instantiated let porch: Porch"],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			plainLoopBesideSendableFill(typesBetween: 0),
			// A `Sendable` level can’t take the lamp of a round, so its enum gets no further member in these two.
			Loop(
				testDescription: "a Sendable builder opens Room again beside the way through Door",
				types: [
					("Room", ["@Instantiated let lamp: Lamp", "@Instantiated let passage: LazilyInstantiated<Passage>"]),
					("Passage", ["@Received let lamp: Lamp", "@Instantiated let hall: LazilyInstantiated<Hall>", "@Instantiated let room: SendableInstantiator<Room>"]),
					("Hall", ["@Instantiated let window: any Window", "@Received let lamp: Lamp", "@Instantiated let room: Instantiator<Room>", "@Instantiated let door: Door"]),
				],
				porch: ["@Received let lamp: Lamp", "@Instantiated let hall: Instantiator<Hall>"],
				house: ["@Instantiated let room: Room", "@Instantiated let lamp: Lamp"],
				pane: ["@Received(onlyIfAvailable: true) let lamp: Lamp?"],
			),
			Loop(
				testDescription: "a Sendable builder opens Room again beneath the type that makes the lamp",
				types: [
					("Room", ["@Received let lamp: Lamp", "@Instantiated let passage: LazilyInstantiated<Passage>", "@Instantiated let hall: LazilyInstantiated<Hall>"]),
					("Passage", ["@Instantiated let window: any Window", "@Received let lamp: Lamp", "@Instantiated let hall: LazilyInstantiated<Hall>", "@Instantiated let door: Instantiator<Door>"]),
					("Hall", ["@Instantiated let lamp: Lamp", "@Instantiated let room: SendableInstantiator<Room>"]),
				],
				porch: ["@Received let lamp: Lamp", "@Instantiated let room: LazilyInstantiated<Room>"],
				house: ["@Instantiated let hall: Hall", "@Instantiated let lamp: Lamp"],
			),
			// `Door` hands `Porch` nothing, so the level that `Room` was handed serves on this way round.
			Loop(
				testDescription: "Door hands nothing on, and Passage opens Room as well",
				door: [],
				types: [
					("Room", ["@Instantiated let passage: Passage", "@Instantiated let bulb: Lamp", "@Instantiated let lamp: Lamp"]),
					("Passage", ["@Instantiated let door: Instantiator<Door>", "@Instantiated let window: any Window", "@Instantiated let room: Instantiator<Room>"]),
				],
				porch: ["@Instantiated let room: Room"],
				house: ["@Received let lamp: Lamp", "@Instantiated let room: Instantiator<Room>"],
				pane: ["@Received(onlyIfAvailable: true) let bulb: Lamp?", "@Received let lamp: Lamp"],
			),
		]

		var app: LibraryOwnTreeApp {
			let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
			let text = """
			// module: Doors package: shop
			public protocol Hallway: Sendable {}
			\(type.type("Lamp", []))
			\(type.type("Door", isLibraryType: true, door + ["@Instantiated let hallway: any Hallway"]))
			// module: Houses package: shop
			import Doors
			public protocol Window: Sendable {}
			\((types.map { type.type($0.name, $0.declarations) } + [type.type("Porch", conformance: "Hallway", fulfilling: "Hallway", porch), type.type("House", isLibraryType: true, house)]).joined(separator: "\n"))
			// module: App package: shop
			import Doors
			import Houses
			\(type.type("Pane", conformance: "Window", fulfilling: "Window", pane))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"] + (house.contains { $0.hasPrefix("@Received") } ? ["@Instantiated let lamp: Lamp"] : [])))
			"""
			return LibraryOwnTreeApp(name: "loop-with-value-of-fill", text: text, openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
