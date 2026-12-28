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

/// How the work of mocks, which are written from the bodies of their types, grows with what their modules repeat, in every step.
struct SafeDIToolSeamMockGrowthTests: ~Copyable {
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

	/// The ways to the place and the values above it double together, and the call hands each way its values, so the work
	/// grows with their product, as the text of the call does. Making the ways once more, to find which labels one of them lacks,
	/// would add half of the fields held.
	@Test(arguments: [false, true])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_findsWhatWaysToPlaceLackWithoutMakingTheWaysAgain_whenMockFillsPlaceThatPublicMockHoldsOnManyWays(eachWayHasTokenOfItsOwn: Bool) async throws {
		let work = try await countedWork(ofSizes: [4, 8, 16], in: { Self.mockThatFillsPlaceOnManyWays(count: $0, eachWayHasTokenOfItsOwn: eachWayHasTokenOfItsOwn) }, by: [.findingSeamWays, .holdingFieldsOfSeamWays])

		#expect(work == [
			.findingSeamWays: [320, 880, 2_768],
			.holdingFieldsOfSeamWays: [96, 448, 1_920],
		])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_listsPlacesInProportionToThem_whenTypeThatFillsPlaceOfPublicMockHoldsMorePlaces() async throws {
		let work = try await countedWork(ofSizes: [8, 16, 32], in: Self.mockWhoseFillHoldsPlaces, by: [.listingPlacesInTrees])

		#expect(work == [.listingPlacesInTrees: [35, 67, 131]])
	}

	/// 4, 8 and 16 of what each shape repeats, whose mocks are written from the bodies of their types.
	@Test(arguments: Shape.allCases)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_growsFasterThanTheShapeOnlyInListedDebt_whenShapeOfMocksDoubles(shape: Shape) async throws {
		let work = try await countedWork(ofSizes: [4, 8, 16], in: shape.modules, by: GenerationWork.Step.allCases)

		// A step in line with the size adds twice as much from 8 to 16 as from 4 to 8.
		let stepsThatGrowFaster = work.filter { _, counts in counts[2] - counts[1] > 2 * (counts[1] - counts[0]) }
		#expect(stepsThatGrowFaster == shape.growthDebt)
		// A step that grows with the square of the size adds four times as much from 8 to 16 as from 4 to 8, one that counts each pair of
		// two loops a little more (6, 28 and 120 pairs), and one that grows with the cube eight times.
		#expect(stepsThatGrowFaster.filter { _, counts in counts[2] - counts[1] > 5 * (counts[1] - counts[0]) } == [:])
		#expect(work.values.contains { counts in counts[2] > counts[0] })
	}

	// MARK: Shapes

	enum Shape: CaseIterable {
		/// A mock that calls a public mock several times, whose places the app fills.
		case filledCalls
		/// The same where the type that fills the places reads a value of the mocked type.
		case filledCallsThatReadCaller
		/// Types that fill the places of public mocks and each call the next.
		case nestedFills
		/// Loops of a public mock that each hold a place twice.
		case loopsBesidePlaces
		/// Layers of a public mock that each build three of the next and hold a place.
		case placeOnSeveralPaths
		/// Loops of a public mock that read a lazy value only if available.
		case loopsThatSeeLazyValue

		/// Growth debt that 2.4.6 has too: the steps that grow faster than the size, each held to its counts at every size so that
		/// none gets worse.
		@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
		var growthDebt: [GenerationWork.Step: [Int]] {
			switch self {
			case .filledCalls, .filledCallsThatReadCaller, .loopsThatSeeLazyValue:
				[:]
			case .nestedFills:
				// A fill’s tree holds the fills inside it, so this grows as the fills times their depth.
				[.readingFillTrees: [82, 208, 604]]
			case .loopsBesidePlaces:
				// The code grows faster than the loops too: a place tells its caller every builder the mock makes before the one that leads to
				// the place, so each loop adds a line for each loop before it.
				[
					.answeringReadsFromAbove: [178, 482, 1_474],
					.comparingFormsOfSeamWays: [1_164, 4_248, 16_176],
					.findingSeamWays: [336, 1_056, 3_648],
					.holdingFieldsOfSeamWays: [48, 224, 960],
					.listingFieldsOfEveryWay: [48, 224, 960],
					.orderingRowsOfTypeBodies: [136, 400, 1_312],
					.readingLevelsRecords: [1_096, 3_600, 12_832],
				]
			case .placeOnSeveralPaths:
				[
					// Each layer tells which places are in the trees it builds, and every layer beneath it holds one: the square of the layers
					// (`Documentation/Design/growth-debt.md`). The step counts all that is read to list them. A walk through each tree, of
					// which only the lists it found were counted, read 812, 11,540 and 79,652.
					.listingPlacesInTrees: [432, 2_286, 9_882],
					// Each layer’s levels tell their caller the values of the layers above.
					.readingLevelsRecords: [480, 1_140, 2_748],
				]
			}
		}

		var modules: (Int) -> [ModuleFixture] {
			switch self {
			case .filledCalls:
				SafeDIToolSeamMockGrowthTests.mockMakingFilledCalls
			case .filledCallsThatReadCaller:
				SafeDIToolSeamMockGrowthTests.mockMakingFilledCallsThatReadCaller
			case .nestedFills:
				SafeDIToolSeamMockGrowthTests.mockOfNestedFills
			case .loopsBesidePlaces:
				SafeDIToolSeamMockGrowthTests.mockOfTanglesBesidePlace
			case .placeOnSeveralPaths:
				SafeDIToolSeamMockGrowthTests.mockOfPlaceOnSeveralPaths
			case .loopsThatSeeLazyValue:
				SafeDIToolSeamMockGrowthTests.mockOfCyclesThatSeeLazyValue
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The elements that `generate` counts by each of `steps` over the modules of `shape`, one count for each of `sizes`.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func countedWork(ofSizes sizes: [Int], in shape: (Int) -> [ModuleFixture], by steps: [GenerationWork.Step]) async throws -> [GenerationWork.Step: [Int]] {
		var counts = [GenerationWork.Step: [Int]]()
		for size in sizes {
			let work = GenerationWorkTotals()
			var files = [URL]()
			defer { filesToDelete += files }
			_ = try await GenerationWork.$observer.withValue(work.observer) {
				try await executeSafeDIToolMultiModuleTest(modules: shape(size), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
			}
			let elementCounts: [GenerationWork.Step: Int] = work.recorded.reduce(into: [:]) { $0[$1.step] = $1.elementCount }
			for step in steps {
				counts[step, default: []].append(elementCounts[step, default: 0])
			}
		}
		return counts
	}

	private static func fulfillingType(_ name: String, fulfilling fulfilled: String, declaring declarations: [String] = [], conformances: String = "") -> String {
		seamFixtureType(named: name, declarations: declarations, conformances: ", \(fulfilled)\(conformances)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(fulfilled).self])\n")
	}

	/// A type of `App` whose mock calls each of `count` library types, whose places the app fills.
	private static func mockMakingFilledCalls(count: Int) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}", publiclyMocked(seamFixtureType(named: "Seam", isSeam: true, declarations: ["@Instantiated let api: any Api"]))],
			app: [
				fulfillingType("LiveApi", fulfilling: "Api"),
				mocked(seamFixtureType(named: "Root", isRoot: true, declarations: (0..<count).map { "@Instantiated let seam\($0): Seam" })),
			],
		)
	}

	/// A public mock that calls another module's public mock, whose type it can't build itself, and fills its place with a type
	/// that leaves `count` places open.
	private static func mockWhoseFillHoldsPlaces(count: Int) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Api {}",
				"""
				@Instantiable(generateMock: .public)
				public final class Shelf: Instantiable {
					init(api: any Api) {
						self.api = api
					}

					@Instantiated let api: any Api
				}
				""",
			],
			app: (0..<count).map { "public protocol Part\($0) {}" } + [
				fulfillingType("LiveApi", fulfilling: "Api", declaring: (0..<count).map { "@Instantiated let part\($0): any Part\($0)" }),
				"""
				@Instantiable(generateMock: .public)
				public final class Screen: Instantiable {
					public init(shelf: Shelf) {
						self.shelf = shelf
					}

					@Instantiated public let shelf: Shelf
				}
				""",
			],
		)
	}

	/// The same where the type that fills the places reads a value that the mocked type builds.
	private static func mockMakingFilledCallsThatReadCaller(count: Int) -> [ModuleFixture] {
		SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}", publiclyMocked(seamFixtureType(named: "Seam", isSeam: true, declarations: ["@Instantiated let api: any Api"]))],
			app: [
				seamFixtureType(named: "Session", declarations: []),
				fulfillingType("LiveApi", fulfilling: "Api", declaring: ["@Received let session: Session"]),
				mocked(seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let session: Session"] + (0..<count).map { "@Instantiated let seam\($0): Seam" })),
			],
		)
	}

	/// A mock that calls a public mock whose place stands beneath `count` types, each with a `token` of its own, and whose
	/// filling type reads as many values that the public mock's type builds.
	private static func mockThatFillsPlaceOnManyWays(count: Int, eachWayHasTokenOfItsOwn: Bool) -> [ModuleFixture] {
		let numbers = 0..<count
		let internally = { (type: String) in type.replacingOccurrences(of: "public init(", with: "init(") }
		let tokenNames: [String] = (eachWayHasTokenOfItsOwn ? numbers.map { "Token\($0)" } : []) + ["Token"]
		let values: [String] = numbers.map { seamFixtureType(named: "Value\($0)", declarations: []) }
		let tokens: [String] = tokenNames.map { internally(seamFixtureType(named: $0, declarations: [])) }
		let row: String = internally(seamFixtureType(named: "Row", declarations: ["@Instantiated let api: any Api"]))
		let ways: [String] = numbers.map { number in
			internally(seamFixtureType(named: "Way\(number)", declarations: ["@Instantiated let token: \(eachWayHasTokenOfItsOwn ? "Token\(number)" : "Token")", "@Instantiated let row: Row"]))
		}
		let panelDeclarations: [String] = numbers.flatMap { ["@Instantiated let way\($0): Way\($0)", "@Instantiated let value\($0): Value\($0)"] }
		return SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}"] + values + tokens + [row] + ways + [publiclyMocked(seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let token: Token"] + panelDeclarations))],
			app: [
				fulfillingType("LiveApi", fulfilling: "Api", declaring: numbers.map { "@Received let value\($0): Value\($0)" }),
				mocked(seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let panel: Panel"])),
			],
		)
	}

	/// A type of `App` whose mock calls a library type whose place a type of the app fills that calls the next, `count` deep.
	private static func mockOfNestedFills(count: Int) -> [ModuleFixture] {
		var feature = [String]()
		var app = [mocked(seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home0: Home0"]))]
		for index in 0..<count {
			feature.append("public protocol Held\(index) {}")
			feature.append(publiclyMocked(seamFixtureType(named: "Home\(index)", isSeam: true, declarations: ["@Instantiated let held\(index): any Held\(index)"])))
			app.append(fulfillingType("Fill\(index)", fulfilling: "Held\(index)", declaring: index + 1 < count ? ["@Instantiated let home\(index + 1): Home\(index + 1)"] : []))
		}
		return SafeDIToolSeamBuilderParameterTests.modules(feature: feature, app: app)
	}

	/// A library type with a mock above `layerCount` layers that each declare the place `api` and build three of the next.
	private static func mockOfPlaceOnSeveralPaths(layerCount: Int) -> [ModuleFixture] {
		let layers = (0..<layerCount).map { layer in
			seamFixtureType(named: "Layer\(layer)", declarations: ["@Instantiated let api: any Api"] + (layer < layerCount - 1 ? ["first", "second", "third"].map { "@Instantiated let \($0): Layer\(layer + 1)" } : []))
		}
		return [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: ["public protocol Api {}"] + layers + [seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let layer0: Layer0"]).replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public")])]
	}

	/// A library type with a mock that builds both types of each of `count` loops of two, each of which declares the place `api`
	/// beside its builder of the other.
	private static func mockOfTanglesBesidePlace(count: Int) -> [ModuleFixture] {
		var types = ["public protocol Api {}"]
		var builders = [String]()
		for tangle in 0..<count {
			types.append(seamFixtureType(named: "Left\(tangle)", declarations: ["@Instantiated let api: any Api", "@Instantiated let right\(tangle)Builder: Instantiator<Right\(tangle)>"]))
			types.append(seamFixtureType(named: "Right\(tangle)", declarations: ["@Instantiated let api: any Api", "@Instantiated let left\(tangle)Builder: Instantiator<Left\(tangle)>"]))
			builders += ["@Instantiated let left\(tangle)Builder: Instantiator<Left\(tangle)>", "@Instantiated let right\(tangle)Builder: Instantiator<Right\(tangle)>"]
		}
		return [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: types + [seamFixtureType(named: "Hub", isSeam: true, declarations: builders).replacingOccurrences(of: "generateDependencyTree: true", with: "generateDependencyTree: true, generateMock: .public")])]
	}

	/// A type with a public mock that builds `count` loops, in each of which one type declares `tag` as a lazy value and
	/// another builds a reader of it only if available.
	private static func mockOfCyclesThatSeeLazyValue(count: Int) -> [ModuleFixture] {
		var types = [seamFixtureType(named: "Tag", declarations: [], conformances: ", Sendable")]
		for cycle in 0..<count {
			types.append(seamFixtureType(named: "Entry\(cycle)", declarations: ["@Instantiated let page\(cycle)Builder: SendableInstantiator<Page\(cycle)>"], conformances: ", Sendable"))
			types.append(seamFixtureType(named: "Page\(cycle)", declarations: ["@Instantiated let reader\(cycle): Reader\(cycle)", "@Instantiated let owner\(cycle): SendableLazilyInstantiated<Owner\(cycle)>", "@Instantiated let entry\(cycle): SendableLazilyInstantiated<Entry\(cycle)>"], conformances: ", Sendable"))
			types.append(seamFixtureType(named: "Owner\(cycle)", declarations: ["@Instantiated let tag: SendableLazilyInstantiated<Tag>", "@Instantiated let page\(cycle)Builder: SendableInstantiator<Page\(cycle)>"], conformances: ", Sendable"))
			types.append(seamFixtureType(named: "Reader\(cycle)", declarations: ["@Received(onlyIfAvailable: true) let tag: Tag?"], conformances: ", Sendable"))
		}
		return [ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: types + [publiclyMocked(seamFixtureType(named: "Hub", isSeam: true, declarations: (0..<count).map { "@Instantiated let entry\($0): SendableLazilyInstantiated<Entry\($0)>" }, conformances: ", Sendable"))])]
	}

	/// `type`, a library type, with a public mock and an initializer that no other module can call.
	private static func publiclyMocked(_ type: String) -> String {
		type
			.replacingOccurrences(of: "generateDependencyTree: true", with: "generateMock: .public")
			.replacingOccurrences(of: "public init(", with: "init(")
	}

	/// `type`, a type of the app, with a generated mock and nothing else that is generated for it.
	private static func mocked(_ type: String) -> String {
		type.replacingOccurrences(of: "isRoot: true", with: "generateMock: true")
	}
}
