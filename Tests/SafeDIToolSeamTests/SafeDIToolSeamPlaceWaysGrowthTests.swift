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

/// How the work of naming a library’s place in an error grows with the layers of types above the place, every second of
/// which doubles the ways there, and with the types that repeat a declaration.
struct SafeDIToolSeamPlaceWaysGrowthTests: ~Copyable {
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

	@Test(arguments: LayeredPlaces.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWaysInProportionToTheLibrary_whenAnErrorNamesItsPlaces(places: LayeredPlaces) async throws {
		var counts = [Int]()
		for size in places.sizes {
			try await counts.append(stepsFound(in: places.modules(size: size), whoseErrorBegins: places.errorBegins))
		}

		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] == counts[1] - counts[0])
	}

	/// The paths that finding what stands on every way climbs shorten as they are read, which leaves a logarithm of the
	/// library’s size at most.
	@Test(arguments: LayeredPlaces.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWhatStandsOnEveryWayInProportionToTheLibrary_whenAnErrorNamesItsPlaces(places: LayeredPlaces) async throws {
		var counts = [Int]()
		for size in places.sizes {
			try await counts.append(stepsFound(in: places.modules(size: size), by: .findingDominators, whoseErrorBegins: places.errorBegins))
		}

		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] == counts[1] - counts[0], "\(counts)")
	}

	/// Each layer of the fill’s tree holds two types that both build the next layer, and every type closes the cycle, more
	/// of them than are searched one by one.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsFillTreesInProportionToTheFill_whenEveryTypeBeneathItClosesTheCycle() async throws {
		var counts = [Int]()
		for layers in [16, 32, 48] {
			let types = (0..<layers).flatMap { layer in
				(0..<2).map { position in
					let next = layer + 1 < layers ? (0..<2).map { "@Instantiated let step\(layer + 1)x\($0): Step\(layer + 1)x\($0)" } : []
					return seamFixtureType(named: "Step\(layer)x\(position)", declarations: ["@Instantiated let panel: Panel"] + next)
				}
			}
			let modules = SafeDIToolSeamBuilderParameterTests.modules(
				feature: [
					"public protocol Api {}",
					seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
					seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
				],
				app: types + [
					SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: ["@Instantiated let step0x0: Step0x0"]),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"]),
				],
			)
			try await counts.append(stepsFound(in: modules, by: .readingFillTrees, whoseErrorBegins: "Dependency cycle: `Panel` -> `any Api` -> `Step0x0` -> `Panel`."))
		}

		#expect(counts[0] > 0)
		#expect(counts[2] - counts[1] == counts[1] - counts[0])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The steps `step` counts in a run of `modules`, whose `App` fails with an error whose text begins with `beginning`: the
	/// properties the walks of the library’s ways read where none is given.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func stepsFound(in modules: [ModuleFixture], by step: GenerationWork.Step = .findingPlaceWays, whoseErrorBegins beginning: String) async throws -> Int {
		let work = GenerationWorkCount(of: [step])
		var files = [URL]()
		defer { filesToDelete += files }
		// Never `#expect(throws:)`, which prints the whole error it catches, every place with its module’s types: two minutes.
		do {
			try await GenerationWork.$observer.withValue(work.observer) {
				_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			Issue.record("The app’s run found no error.")
		} catch let error as SafeDIToolMultiModuleTestError {
			#expect(error.moduleName == "App")
			let description = String(describing: error)
			let text = description.range(of: ": error: ").map { description[$0.upperBound...] } ?? description[...]
			let beginsAsExpected = text.hasPrefix(beginning)
			#expect(beginsAsExpected, "\(text.prefix(200))")
		}
		return work.elementCount
	}
}

/// A library whose place, or places, an app leaves unfilled or fills with a type that closes a cycle.
enum LayeredPlaces: CaseIterable {
	/// The one place stands beneath the last layer, and the app leaves it unfilled.
	case onePlaceUnfilled
	/// Every type of every layer holds a place, and the app leaves them all unfilled.
	case everyPlaceUnfilled
	/// The one place stands beneath the last layer, and its fill builds the first layer again.
	case onePlaceClosingACycle
	/// As many types as the size hold a place each, and the fill of them all builds the type that builds them again.
	case everyPlaceClosingACycle
	/// One type holds as many places as the size, and the fill of them all builds that type again.
	case everyPlaceOfOneTypeClosingACycle
	/// As `everyPlaceClosingACycle`, where the library builds each of those types itself before the type that builds them again, so that no way
	/// its file tells leads through what the cycles close on.
	case everyPlaceClosingACycleOffTheWayTold
	/// The same, where each place has a protocol, a fill and a type that builds its own type again to itself: every cycle
	/// closes on another declaration.
	case everyPlaceClosingACycleOfItsOwnOffTheWayTold
	/// As many types as the size each build the place’s type by one label, which the place’s fill builds again.
	case onePlaceClosingACycleOnEveryParent
	/// The same, where each parent stands beneath a type that the shortest way on from the declaration builds again, so that
	/// each has to be asked about by itself.
	case onePlaceClosingACycleOnEveryParentOfALoop
	/// The same, where nothing else leads on from the declaration, so that no parent but the library is above the place.
	case onePlaceClosingACycleOnNoParentOfALoop
	/// Each type of a chain builds the next one and the place’s type, which the app leaves unfilled.
	case onePlaceBuiltByEveryTypeOfAChain

	/// Layers, or types: of a declaration’s owners or of places, more than are searched one by one.
	var sizes: [Int] {
		switch self {
		case .onePlaceUnfilled, .everyPlaceUnfilled, .onePlaceClosingACycle, .onePlaceBuiltByEveryTypeOfAChain:
			[4, 8, 12]
		case .everyPlaceClosingACycle, .everyPlaceOfOneTypeClosingACycle, .everyPlaceClosingACycleOffTheWayTold, .everyPlaceClosingACycleOfItsOwnOffTheWayTold, .onePlaceClosingACycleOnEveryParent, .onePlaceClosingACycleOnEveryParentOfALoop:
			[24, 48, 72]
		case .onePlaceClosingACycleOnNoParentOfALoop:
			[48, 72, 96]
		}
	}

	/// How the text of the first error the app’s run reports begins.
	var errorBegins: String {
		switch self {
		case .onePlaceUnfilled, .everyPlaceUnfilled, .onePlaceBuiltByEveryTypeOfAChain:
			"No @Instantiable type or extension that module `App` can see fulfills `Api`"
		case .onePlaceClosingACycle, .everyPlaceClosingACycle, .everyPlaceOfOneTypeClosingACycle, .everyPlaceClosingACycleOffTheWayTold, .everyPlaceClosingACycleOfItsOwnOffTheWayTold, .onePlaceClosingACycleOnEveryParent, .onePlaceClosingACycleOnEveryParentOfALoop, .onePlaceClosingACycleOnNoParentOfALoop:
			"SafeDI cannot fill the builder for"
		}
	}

	func modules(size: Int) -> [ModuleFixture] {
		let panel = seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"])
		let feature: [String]
		switch self {
		case .onePlaceUnfilled, .everyPlaceUnfilled, .onePlaceClosingACycle:
			let ownPlace = self == .everyPlaceUnfilled ? ["@Instantiated let api: any Api"] : []
			var screens = [String]()
			for layer in 0..<size {
				for position in 0..<2 {
					var next = ["@Instantiated let panel: Panel"]
					if layer + 1 < size {
						// Both types of the next layer in every second layer, and one of them in the others.
						let nextPositions = layer % 2 == 0 ? [position, 1 - position] : [position]
						next = nextPositions.map { "@Instantiated let screen\(layer + 1)x\($0)Builder: Instantiator<Screen\(layer + 1)x\($0)>" }
					}
					screens.append(seamFixtureType(named: "Screen\(layer)x\(position)", declarations: ownPlace + next))
				}
			}
			feature = screens + [panel, seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let screen0x0Builder: Instantiator<Screen0x0>"])]
		case .everyPlaceClosingACycle, .everyPlaceClosingACycleOffTheWayTold:
			// Of three digits each, so that the order of the files, which the search follows, is the order declared.
			let numbers = 100..<100 + size
			feature = numbers.map { seamFixtureType(named: "Screen\($0)", declarations: ["@Instantiated let api: any Api"]) } + [
				seamFixtureType(named: "Extra", declarations: numbers.map { "@Instantiated let screen\($0): Screen\($0)" }),
				seamFixtureType(named: "Home", isSeam: true, declarations: (self == .everyPlaceClosingACycle ? [] : numbers.map { "@Instantiated let screen\($0): Screen\($0)" }) + ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
			]
		case .everyPlaceOfOneTypeClosingACycle:
			feature = [
				seamFixtureType(named: "Extra", declarations: (100..<100 + size).map { "@Instantiated let api\($0): any Api" }),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]),
			]
		case .everyPlaceClosingACycleOfItsOwnOffTheWayTold:
			let numbers = 100..<100 + size
			feature = numbers.flatMap { number in
				[
					"public protocol Api\(number) {}",
					seamFixtureType(named: "Screen\(number)", declarations: ["@Instantiated let api\(number): any Api\(number)"]),
					seamFixtureType(named: "Extra\(number)", declarations: ["@Instantiated let screen\(number): Screen\(number)"]),
				]
			} + [seamFixtureType(named: "Home", isSeam: true, declarations: numbers.map { "@Instantiated let screen\($0): Screen\($0)" } + numbers.map { "@Instantiated let extra\($0)Builder: Instantiator<Extra\($0)>" })]
		case .onePlaceClosingACycleOnEveryParent:
			feature = (0..<size).map { seamFixtureType(named: "Parent\($0)", declarations: ["@Instantiated let panelBuilder: Instantiator<Panel>"]) }
				+ [panel, seamFixtureType(named: "Home", isSeam: true, declarations: (0..<size).map { "@Instantiated let parent\($0): Parent\($0)" })]
		case .onePlaceClosingACycleOnEveryParentOfALoop, .onePlaceClosingACycleOnNoParentOfALoop:
			let isAnyParentAbove = self == .onePlaceClosingACycleOnEveryParentOfALoop
			feature = (0..<size).map { seamFixtureType(named: "Parent\($0)", declarations: ["@Instantiated let extraBuilder: Instantiator<Extra>"]) } + [
				panel,
				seamFixtureType(named: "Looping", declarations: ["@Instantiated let panel: Panel"] + (0..<size).map { "@Instantiated let parent\($0): Parent\($0)" }),
				seamFixtureType(named: "Around", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Longer", declarations: ["@Instantiated let around: Around"]),
				seamFixtureType(named: "Extra", declarations: ["@Instantiated let loopingBuilder: Instantiator<Looping>"] + (isAnyParentAbove ? ["@Instantiated let longer: Longer"] : [])),
				seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let loopingBuilder: Instantiator<Looping>"] + (isAnyParentAbove ? [] : ["@Instantiated let extraBuilder: Instantiator<Extra>"])),
			]
		case .onePlaceBuiltByEveryTypeOfAChain:
			feature = (0..<size).map { index in
				seamFixtureType(named: "Link\(index)", declarations: (index + 1 < size ? ["@Instantiated let link\(index + 1): Link\(index + 1)"] : []) + ["@Instantiated let panel: Panel"])
			} + [panel, seamFixtureType(named: "Home", isSeam: true, declarations: ["@Instantiated let link0: Link0"])]
		}
		let fulfillsOwnProtocols = self == .everyPlaceClosingACycleOfItsOwnOffTheWayTold
		let fill: [String] = switch self {
		case .onePlaceUnfilled, .everyPlaceUnfilled, .onePlaceBuiltByEveryTypeOfAChain, .everyPlaceClosingACycleOfItsOwnOffTheWayTold:
			[]
		case .onePlaceClosingACycle:
			["@Instantiated let screen0x0Builder: Instantiator<Screen0x0>"]
		case .everyPlaceClosingACycle, .everyPlaceOfOneTypeClosingACycle, .everyPlaceClosingACycleOffTheWayTold, .onePlaceClosingACycleOnEveryParentOfALoop, .onePlaceClosingACycleOnNoParentOfALoop:
			["@Instantiated let extraBuilder: Instantiator<Extra>"]
		case .onePlaceClosingACycleOnEveryParent:
			["@Instantiated let panelBuilder: Instantiator<Panel>"]
		}
		return SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}"] + feature,
			app: (fulfillsOwnProtocols ? (100..<100 + size).map { SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi\($0)", fulfilling: "Api\($0)", declarations: ["@Instantiated let extra\($0)Builder: Instantiator<Extra\($0)>"]) } : [])
				+ (fill.isEmpty ? [] : [SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "LiveApi", fulfilling: "Api", declarations: fill)])
				+ [seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home"])],
		)
	}
}
