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

/// A library whose types lead back to one another on many ways: layers of builders, twice as many ways with each layer, whose
/// last leads back to the first. What such a loop hands a place on from an earlier round is read once for each type of the loop,
/// however many ways lead there.
struct SafeDIToolLibraryManyWaysBackTests: ~Copyable {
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

	@Test(arguments: [ManyWaysBack.layersWithValuesOfTheirOwn, .layersThatMakeTheLampAgain, .loopBesideTheWayBack, .loopEnteredAtTwoTypes, .placeOfAnotherLibraryLeadsBack, .loopsInsideTheWayBack], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEveryRoundItsOwnLamp_whenManyWaysLeadBack(library: ManyWaysBack, reversed: Bool) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: "many-ways-back",
			modules: library.app.modules(reversed: reversed),
			oneModule: library.app.oneModule(reversed: reversed),
			probe: library.app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	/// The pane reads a value that only an earlier round has on the way to its place, which stops the build.
	@Test(arguments: [ManyWaysBack.fewWays, .layersWithValuesOfTheirOwn, .loopBesideTheWayBack, .everyTypeLeadsToEveryType], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsForPaneThatReadsValueOfEarlierRound_whenManyWaysLeadBack(library: ManyWaysBack, reversed: Bool) async {
		var files = [URL]()
		defer { filesToDelete += files }
		await assertThrowsError(containing: "the same values at every level of that cycle") {
			try await executeSafeDIToolMultiModuleTest(
				modules: library.app(pane: ["@Received(onlyIfAvailable: true) let \(library.labelOfEarlierRound): Lamp?"]).modules(reversed: reversed),
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &files,
			)
		}
	}

	/// The first declarations of a loop are found in one pass, also where loops lie inside it, in either order of the properties.
	@Test(arguments: LayersThatGrow.allCases, [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopOfLayersNoMoreThanToday_whenLastLayerLeadsBack(library: LayersThatGrow, reversed: Bool) async throws {
		var reads = [Int]()
		for layers in [5, 7, 9] {
			try await reads.append(self.reads(of: library.app(layers: layers).modules(reversed: reversed)))
		}
		// The counts grow with a power of the layers, where each layer of two types took twice as many before. They are the
		// counts of today, not limits: a change that raises one says why, and that it grows no faster with the layers. Part of
		// them is the types of the loop times its calls: which types every way round a type passes is looked up once per type,
		// and each look reads every call at most twice.
		#expect(reads == library.reads(reversed: reversed))
	}

	/// Each loop is read by itself, however many others the library opens.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsLoopsInProportionToThem_whenLibraryOpensLoopsBesideOneAnother() async throws {
		var reads = [Int]()
		for loops in [2, 4, 8] {
			try await reads.append(self.reads(of: ManyWaysBack.loopsBesideOneAnother(loops).modules(reversed: false)))
		}
		#expect(reads == [40, 80, 160])
	}

	// MARK: Libraries

	/// Layers that get longer, and with them the types, the calls between them and the labels that they declare.
	enum LayersThatGrow: CaseIterable {
		case oneTypePerLayer
		case twoTypesPerLayer
		/// Two types per layer, each with a value of its own, and the last layer leads back to every layer.
		case valuesOfTheirOwn
		/// The last layer leads back into the middle too, so that loops lie inside loops.
		case loopsInsideTheWayBack

		/// The reads of 5, 7 and 9 layers. The order of the properties decides which way round a loop is read first.
		///
		/// All but the first case count 4 to 10% more than while each way was compared with every other: a way is looked up in one table
		/// now, whose reads count too. What that adds is a smaller share the more layers there are (8.1, 6.8 and 5.4% for two types per
		/// layer), so it doesn’t grow faster than the rest.
		func reads(reversed: Bool) -> [Int] {
			switch self {
			case .oneTypePerLayer: [78, 94, 110]
			case .twoTypesPerLayer: reversed ? [5_884, 17_524, 39_100] : [5_932, 17_632, 39_268]
			case .valuesOfTheirOwn: reversed ? [6_600, 29_104, 79_730] : [6_618, 26_418, 67_728]
			case .loopsInsideTheWayBack: reversed ? [7_348, 19_872, 43_598] : [7_338, 20_254, 45_168]
			}
		}

		func app(layers: Int) -> LibraryOwnTreeApp {
			switch self {
			case .oneTypePerLayer: ManyWaysBack.filledPlaceInLayers(layers: layers, typesPerLayer: 1)
			case .twoTypesPerLayer: ManyWaysBack.filledPlaceInLayers(layers: layers, typesPerLayer: 2)
			case .valuesOfTheirOwn: ManyWaysBack.valuesOfTheirOwn(layers: layers, pane: [])
			case .loopsInsideTheWayBack: ManyWaysBack.loopsInsideTheWayBack(layers: layers)
			}
		}
	}

	/// `House` is the library type of each, and `Window` the place that an app's `Pane` fills.
	enum ManyWaysBack: CaseIterable, CustomTestStringConvertible {
		/// Three types that lead to one another in a ring.
		case fewWays
		/// Each layer makes a value of its own, and the last leads back to every layer.
		case layersWithValuesOfTheirOwn
		/// Every other layer makes the lamp again, and the layers between hand it on.
		case layersThatMakeTheLampAgain
		/// `Side` leads back to `Middle` alone, which leads back to the first type.
		case loopBesideTheWayBack
		/// Each type leads to every type, some through `Sendable` builders, and makes a value.
		case everyTypeLeadsToEveryType
		/// `House` enters the loop at two types, one of which makes the lamp.
		case loopEnteredAtTwoTypes
		/// Another library's type leads back to its room through what fills its place, on 128 ways.
		case placeOfAnotherLibraryLeadsBack
		/// The same, and one type of the last layer leads back to a layer in the middle and to the other type of its own, so that
		/// loops lie inside loops.
		case loopsInsideTheWayBack

		var testDescription: String {
			switch self {
			case .fewWays: "few ways"
			case .layersWithValuesOfTheirOwn: "layers with values of their own"
			case .layersThatMakeTheLampAgain: "layers that make the lamp again"
			case .loopBesideTheWayBack: "a loop beside the way back"
			case .everyTypeLeadsToEveryType: "every type leads to every type"
			case .loopEnteredAtTwoTypes: "a loop entered at two types"
			case .placeOfAnotherLibraryLeadsBack: "a place of another library leads back"
			case .loopsInsideTheWayBack: "loops inside the way back"
			}
		}

		var app: LibraryOwnTreeApp {
			app(pane: ["@Received let lamp: Lamp"])
		}

		/// A label that a type of the loop declares beneath the place on some way.
		var labelOfEarlierRound: String {
			switch self {
			case .fewWays, .layersThatMakeTheLampAgain, .loopEnteredAtTwoTypes, .placeOfAnotherLibraryLeadsBack, .loopsInsideTheWayBack: "lampOfB"
			case .layersWithValuesOfTheirOwn: "lamp1x0"
			case .loopBesideTheWayBack: "lampOfSide"
			case .everyTypeLeadsToEveryType: "lamp1"
			}
		}

		func app(pane: [String]) -> LibraryOwnTreeApp {
			switch self {
			case .fewWays:
				Self.app(types: [
					("A", ["@Instantiated let lamp: Lamp", "@Instantiated let bBuilder: Instantiator<B>"]),
					("B", ["@Instantiated let window: any Window", "@Instantiated let cBuilder: Instantiator<C>"]),
					("C", ["@Instantiated let lampOfB: Lamp", "@Instantiated let aBuilder: Instantiator<A>"]),
				], entries: ["A"], pane: pane)
			case .layersWithValuesOfTheirOwn:
				Self.valuesOfTheirOwn(layers: 4, pane: pane)
			case .layersThatMakeTheLampAgain:
				Self.app(types: Self.layers(3) { layer, position in layer == 1 && position == 0 ? ["@Instantiated let lamp: Lamp"] : ["@Received let lamp: Lamp"] }, entries: ["Screen0x0"], pane: pane)
			case .loopBesideTheWayBack:
				Self.app(types: [
					("First", ["@Instantiated let middleBuilder: Instantiator<Middle>"]),
					("Middle", ["@Instantiated let window: any Window", "@Instantiated let sideBuilder: Instantiator<Side>", "@Instantiated let firstBuilder: Instantiator<First>"]),
					("Side", ["@Instantiated let lampOfSide: Lamp", "@Instantiated let middleBuilder: Instantiator<Middle>"]),
				], entries: ["First"], pane: pane)
			case .everyTypeLeadsToEveryType:
				Self.app(types: (0..<4).map { type in
					("Screen\(type)", ["@Instantiated let lamp\(type): Lamp"] + (type == 3 ? ["@Instantiated let window: any Window"] : []) + (0..<4).map { "@Instantiated let screen\($0)Builder: \($0 == 2 ? "Sendable" : "")Instantiator<Screen\($0)>" })
				}, entries: ["Screen0"], pane: pane)
			case .loopEnteredAtTwoTypes:
				Self.app(types: [
					("A", ["@Instantiated let lamp: Lamp", "@Instantiated let bBuilder: Instantiator<B>"]),
					("B", ["@Instantiated let window: any Window", "@Instantiated let aBuilder: Instantiator<A>"]),
				], entries: ["A", "B"], pane: pane)
			case .placeOfAnotherLibraryLeadsBack:
				Self.filledPlaceInLayers(layers: 7, typesPerLayer: 2)
			case .loopsInsideTheWayBack:
				Self.loopsInsideTheWayBack(layers: 6)
			}
		}

		/// `Room` of one library holds a place, which `Lantern` of a second fills. `Lantern` holds a place for an app and opens
		/// the first of `layers`, and the last leads back to `Room` and to the first layer.
		static func filledPlaceInLayers(layers: Int, typesPerLayer: Int) -> LibraryOwnTreeApp {
			filledPlace(inLayers: layers, typesPerLayer: typesPerLayer) { _, _ in [] }
		}

		/// The same with two types per layer, a lamp that `Shop` makes and one that the second layer makes, and calls of the last
		/// layer back into the middle.
		static func loopsInsideTheWayBack(layers: Int) -> LibraryOwnTreeApp {
			filledPlace(inLayers: layers, typesPerLayer: 2, declarationsOfShop: ["@Instantiated let lamp: Lamp"]) { layer, position in
				switch (layer, position) {
				case (1, 0): ["@Instantiated let lampOfB: Lamp"]
				case (2, 0): ["@Received(onlyIfAvailable: true) let lampOfB: Lamp?"]
				case (layers - 3, 0): ["@Received let lamp: Lamp"]
				case (layers - 1, 1): ["@Instantiated let screen\(layers - 1)x0Builder: Instantiator<Screen\(layers - 1)x0>", "@Instantiated let screen\(layers - 4)x0Builder: Instantiator<Screen\(layers - 4)x0>"]
				case (_, _): []
				}
			}
		}

		/// `House` opens `count` loops of two types each, which share nothing but the place that one type of each holds.
		static func loopsBesideOneAnother(_ count: Int) -> LibraryOwnTreeApp {
			app(types: (0..<count).flatMap { loop in
				[
					("Front\(loop)", ["@Instantiated let lamp: Lamp", "@Instantiated let backBuilder: Instantiator<Back\(loop)>"]),
					("Back\(loop)", ["@Instantiated let window: any Window", "@Instantiated let frontBuilder: Instantiator<Front\(loop)>"]),
				]
			}, entries: (0..<count).map { "Front\($0)" }, pane: [])
		}

		private static func filledPlace(inLayers layers: Int, typesPerLayer: Int, declarationsOfShop: [String] = [], declarations: (_ layer: Int, _ position: Int) -> [String]) -> LibraryOwnTreeApp {
			typealias Loops = SafeDIToolLibraryLoopInsideLoopTests.Loops
			let builders = { (layer: Int) in (0..<typesPerLayer).map { "@Instantiated let screen\(layer)x\($0)Builder: Instantiator<Screen\(layer)x\($0)>" } }
			let screens = (0..<layers).flatMap { layer in
				(0..<typesPerLayer).map { Loops.type("Screen\(layer)x\($0)", declarations(layer, $0) + (layer + 1 < layers ? builders(layer + 1) : builders(0) + ["@Instantiated let wayBackBuilder: SendableInstantiator<Room>"])) }
			}
			return LibraryOwnTreeApp(name: "filled-place-in-layers", text: """
			// module: Rooms package: shop
			public protocol Light: Sendable {}
			\(Loops.type("Lamp", []))
			\(Loops.type("Room", ["@Instantiated(fulfilledByType: \"Lantern\") let light: LazilyInstantiated<any Light>"]))
			\(Loops.type("House", isLibraryType: true, ["@Instantiated let roomBuilder: Instantiator<Room>"]))
			// module: Shops package: shop
			import Rooms
			public protocol Window: Sendable {}
			\(Loops.type("Lantern", conformance: "Light", ["@Instantiated let roomBuilder: SendableInstantiator<Room>", "@Instantiated let window: any Window"] + builders(0)))
			\(screens.joined(separator: "\n"))
			\(Loops.type("Shop", isLibraryType: true, ["@Instantiated let houseBuilder: Instantiator<House>"] + declarationsOfShop))
			// module: App package: shop
			import Rooms
			import Shops
			\(Loops.type("Pane", conformance: "Window", fulfilling: "Window", []))
			\(Loops.type("Root", isRoot: true, ["@Instantiated let shop: Shop"]))
			""", openAsWrittenUntil: nil, openReversedUntil: nil, rejection: nil, reversedRejection: nil)
		}

		static func valuesOfTheirOwn(layers: Int, pane: [String]) -> LibraryOwnTreeApp {
			app(types: self.layers(layers) { layer, position in ["@Instantiated let lamp\(layer)x\(position): Lamp"] }, entries: ["Screen0x0", "Screen0x1"], pane: pane)
		}

		/// `types` and `House`, which makes a lamp and builds each of `entries`, in one library.
		private static func app(types: [(name: String, declarations: [String])], entries: [String], pane: [String]) -> LibraryOwnTreeApp {
			SafeDIToolLibraryLoopEnteredTwiceTests.Loop.app(
				types: [("Lamp", [])] + types + [("House", ["@Instantiated let lamp: Lamp"] + entries.map { "@Instantiated let entry\($0): Instantiator<\($0)>" })],
				pane: pane,
			)
		}

		/// `count` layers of two types, each of which builds both types of the next, with what `declarations` adds to each. The
		/// types of the last build one type of each layer again, and one holds the window.
		private static func layers(_ count: Int, declarations: (_ layer: Int, _ position: Int) -> [String]) -> [(name: String, declarations: [String])] {
			(0..<count).flatMap { layer in
				(0..<2).map { position in
					let built = layer + 1 < count ? (0..<2).map { "\(layer + 1)x\($0)" } : (0..<count).map { "\($0)x\(position)" }
					return ("Screen\(layer)x\(position)", (layer == count - 1 && position == 0 ? ["@Instantiated let window: any Window"] : []) + declarations(layer, position) + built.map { "@Instantiated let screen\($0)Builder: Instantiator<Screen\($0)>" })
				}
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// How often the run of `modules` reads a call of a loop.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func reads(of modules: [ModuleFixture]) async throws -> Int {
		let work = GenerationWorkTotals()
		var files = [URL]()
		defer { filesToDelete += files }
		_ = try await GenerationWork.$observer.withValue(work.observer) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		return work.recorded.reduce(0) { [.collectingCycleReentriesFromFacts, .findingSeamReentrySteps].contains($1.step) ? $0 + $1.elementCount : $0 }
	}
}
