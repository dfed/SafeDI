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

/// `Bolt` builds a `Room` inside the `@Sendable` function of `Gate`. The only way to that `Room`’s plain level leads through
/// `Pole`, which fills the place of `Porch`, and only where `Pole` builds nothing before what leads on to `Room`: the function
/// has none of `Pole`’s values. SafeDI builds that property first, in whichever order `Pole` declares it.
struct SafeDIToolLibraryPropertiesBuiltFirstTests: ~Copyable {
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

	@Test(arguments: [["room", "porch", "attic"], ["room", "attic", "porch"], ["porch", "room", "attic"], ["porch", "attic", "room"], ["attic", "room", "porch"], ["attic", "porch", "room"]])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenPoleDeclaresItsPropertiesInAnyOrder(order: [String]) async throws {
		try await compareWithOneModule(Self.loop(ofPole: order), reversed: false)
	}

	/// Each `Cellar` makes a flag of its own and leads on to the next one, so `Pole` and every `Cellar` have to build a property first.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsWindow_whenEachTypeOnTheWayToRoomBuildsAValueToo(reversed: Bool) async throws {
		try await compareWithOneModule(Self.loop(ofPole: ["flag", "porch", "attic", "cellar0"], cellarCount: 2), reversed: reversed)
	}

	/// `Room` receives the flag that `Pole` makes, so nothing can build `Room` before it.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsPlaceLeftNil_whenRoomReceivesAValueThatPoleBuilds(reversed: Bool) async throws {
		let messages = try await messages(ofRunning: Self.loop(ofPole: ["flag", "porch", "attic", "room"], ofRoom: ["@Received let flag: Flag"]).app.modules(reversed: reversed))
		#expect(messages == [
			"error: SafeDI cannot call the builders for `Attic`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`), `Attic`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`), `Room`’s `window: (any Window)?` (`window` of `windowOptionalBuilder`), and `Room`’s `window: (any Window)?` (`window` of `windowOptionalSendableBuilder`) everywhere: a cycle builds `Room` again inside a `@Sendable` function, which cannot read them, so its value, `Pane`, would be `nil` there. Declare an @Instantiable type that fulfills `Window` in module `Houses` or a module it lists among its SafeDI dependencies.",
		])
	}

	// MARK: Growth

	/// However many types have to build a property first, the library is settled once more for all of them: the work stays in one
	/// proportion to that of a library whose types make no flag, so that none has to.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_settlesTheLibraryAtMostOnceMore_whenManyTypesOnTheWayToRoomBuildAValueToo(makesFlags: Bool) async throws {
		var steps = [[Int]]()
		for cellarCount in [2, 4, 8, 16] {
			let work = GenerationWorkTotals()
			let modules = Array(Self.loop(ofPole: makesFlags ? ["flag", "cellar0"] : ["cellar0"], cellarCount: cellarCount, makesFlags: makesFlags).app.modules(reversed: false).dropLast())
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			}
			steps.append([GenerationWork.Step.buildingTypeFactsGraphs, .findingPlacesLeftNil].map { step in
				work.recorded.reduce(0) { $1.step == step ? $0 + $1.elementCount : $0 }
			})
		}
		#expect(steps == (makesFlags ? [[152, 27], [172, 35], [212, 51], [292, 83]] : [[90, 0], [102, 0], [126, 0], [174, 0]]))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Pole` declares the properties `order` names. Between it and `Room` stand `cellarCount` types, which each make a flag too where
	/// `makesFlags`.
	private static func loop(ofPole order: [String], cellarCount: Int = 0, makesFlags: Bool = true, ofRoom declarationsOfRoom: [String] = []) -> SafeDIToolLibraryLevelMadeAnewTests.Loop {
		let window = "@Instantiated(onlyIfAvailable: true) let window: (any Window)?"
		let cellars = (0..<cellarCount).map { index -> (String, [String]) in
			let way = index + 1 < cellarCount ? "@Instantiated let next: Cellar\(index + 1)" : "@Instantiated let room: Room"
			return ("Cellar\(index)", makesFlags ? ["@Instantiated let flag: Flag", way] : [way])
		}
		let declarationsOfPole = order.map { label in
			label == "porch" ? "@Instantiated let porch: Instantiator<Porch>" : "@Instantiated let \(label): \(label.capitalized)"
		}
		return SafeDIToolLibraryLevelMadeAnewTests.Loop(
			testDescription: order.joined(separator: ", "),
			types: [
				("Flag", []),
				("Pole", declarationsOfPole),
				("Bolt", ["@Instantiated let porch: Instantiator<Porch>", "@Instantiated let room: Room", window, "@Instantiated let attic: Attic"]),
				("Room", declarationsOfRoom + ["@Instantiated let porch: SendableInstantiator<Porch>", "@Instantiated let gate: SendableInstantiator<Gate>", window, "@Instantiated let attic: Attic"]),
				("Attic", ["@Instantiated let porch: SendableInstantiator<Porch>", window]),
				("House", ["@Instantiated let pole: Pole"]),
			] + cellars,
		)
	}

	/// Compiles the loop’s app in its modules and in one, and expects the same objects in every round.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ loop: SafeDIToolLibraryLevelMadeAnewTests.Loop, reversed: Bool) async throws {
		let app = loop.app
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &filesToDelete,
		)
	}

	/// The messages `generate` fails with for `modules`, each without the place it points at, or none where it succeeds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func messages(ofRunning modules: [ModuleFixture]) async throws -> [String] {
		do {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			return []
		} catch let error as SafeDIToolMultiModuleTestError {
			return "\(error.underlyingError)".split(separator: "\n").map { line in
				["error: ", "note: "].lazy.compactMap { line.range(of: $0) }.first.map { String(line[$0.lowerBound...]) } ?? String(line)
			}
		}
	}
}
