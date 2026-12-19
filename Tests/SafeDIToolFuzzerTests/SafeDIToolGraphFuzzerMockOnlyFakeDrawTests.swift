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

/// The draw of a `mockOnly` declaration beside the production declaration of a type both fulfill
/// (`GraphFuzzerMockOnlyFakeDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isTrue_forEachOfTheFloorsSeeds` asks more, that every seed is
///   accepted.
/// - `knownIssues_areAmongTheFloorsSeeds…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, so
///   `outcomes_pass_forEachOfTheFloorsSeeds` asks that every seed passes.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has two probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix's own graph, `generate_writesTheFixedCode…`, `generate_writesTheSameAppCode…` and its values against 2.4.5's:
///   `SafeDIToolProductionMockOnlyFulfillerTests` pins the whole output, and 2.4.5, like every release up to 2.4.6, builds the fake in some of
///   these graphs, so its values are no reference: each graph states the type it expects.
struct SafeDIToolGraphFuzzerMockOnlyFakeDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerMockOnlyFakeDraw.draw(seed: seed)
			let second = GraphFuzzerMockOnlyFakeDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerMockOnlyFakeDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerMockOnlyFakeDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerMockOnlyFakeDraw.probePaths(of: first) == GraphFuzzerMockOnlyFakeDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockOnlyFakeDraw.draw(seed:))
		// The names decided which graphs were wrong, by the form of the fake and by the type that declares the property.
		let fixShapes = draws.filter(\.isTheFixShape)
		for nameOrder in GraphFuzzerMockOnlyFakeDraw.NameOrder.allCases {
			for fakeForm in GraphFuzzerMockOnlyFakeDraw.FakeForm.allCases {
				#expect(fixShapes.contains { $0.nameOrder == nameOrder && $0.fakeForm == fakeForm }, "names \(nameOrder) fake \(fakeForm)")
			}
			for holderPlace in GraphFuzzerMockOnlyFakeDraw.HolderPlace.allCases {
				#expect(fixShapes.contains { $0.nameOrder == nameOrder && $0.holderPlace == holderPlace }, "names \(nameOrder) holder \(holderPlace)")
			}
		}
		for itemForm in GraphFuzzerMockOnlyFakeDraw.ItemForm.allCases {
			#expect(fixShapes.contains { $0.itemForm == itemForm }, "item \(itemForm)")
		}
		for screenIsInFeatureModule in [false, true] {
			for fakeIsInFeatureModule in [false, true] {
				for integration in MultiModuleIntegration.allCases {
					#expect(draws.contains { $0.screenIsInFeatureModule == screenIsInFeatureModule && $0.fakeIsInFeatureModule == fakeIsInFeatureModule && $0.integration == integration }, "screen in feature module \(screenIsInFeatureModule) fake in feature module \(fakeIsInFeatureModule) integration \(integration)")
				}
			}
		}
		for fakeIsDeclaredFirst in [false, true] {
			#expect(draws.contains { $0.fakeIsInFeatureModule && $0.fakeIsDeclaredFirst == fakeIsDeclaredFirst }, "fake first \(fakeIsDeclaredFirst)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isTrue_forEachOfTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerMockOnlyFakeDraw.graph(of: GraphFuzzerMockOnlyFakeDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == [])
	}

	/// Judges every seed of the floor, in one batch of the comparator. The draw has no known issue.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEachOfTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs of the fix's shape fails here, in each form of the fake. It reads the same
	/// batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofEachFakeFormInTheFloorsSeeds() async throws {
		let judged = try await zip((UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockOnlyFakeDraw.draw(seed:)), Self.floorOutcomes.value).filter(\.1.isJudged).map(\.0)
		for fakeForm in GraphFuzzerMockOnlyFakeDraw.FakeForm.allCases {
			let judgedCount = judged.count { $0.isTheFixShape && $0.fakeForm == fakeForm }
			#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged with fake \(fakeForm)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted, 73 of the floor's 120 seeds fail, all of the fix's shape. Of these six, seed 0 does not compile:
		// production code builds the type through the `mockOnly` extension ("type 'S0_Third' has no member 'instantiate'").
		// Seeds 1 and 112 build the fake under `Root`, 4 and 15 under its `Screen`, and 85 leaves the optional `item` `nil`.
		let outcomes = try await Self.floorOutcomes.value
		for seed in Self.reFindingSeeds {
			let outcome = try #require(outcomes.indices.contains(Int(seed)) ? outcomes[Int(seed)] : nil)
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShapeAndShowEachFakeForm_whenDrawn() {
		let draws = Self.reFindingSeeds.map(GraphFuzzerMockOnlyFakeDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		for fakeForm in GraphFuzzerMockOnlyFakeDraw.FakeForm.allCases {
			#expect(draws.contains { $0.fakeForm == fakeForm }, "fake \(fakeForm)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsTheFake() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerMockOnlyFakeDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "mockOnly fake seed \(seed)",
				modules: GraphFuzzerMockOnlyFakeDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerMockOnlyFakeDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: draw.names.fake) },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects the fake: \(outcome)")
				continue
			}
		}
	}

	// MARK: The cells the draw leaves out

	/// The shapes the draw's doc comment says this test covers, each with the fake's name before the other types' and after
	/// them, under both integrations. With the fix reverted, 12 of the 24 graphs build the fake. They are fixed graphs and
	/// no rolls of the draw: each shape needs declarations of its own, and which name comes first is all that varies in it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheCellsTheDrawLeavesOut() async throws {
		let graphs = LeftOutCell.allCases.flatMap { cell in
			["AFake", "ZFake"].flatMap { fakeName in
				MultiModuleIntegration.allCases.map { Self.graph(of: cell, fakeName: fakeName, integration: $0) }
			}
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerMockOnlyFakeDraw.graph(of: GraphFuzzerMockOnlyFakeDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// A shape beside the drawn ones.
	private enum LeftOutCell: String, CaseIterable {
		/// The seam's module sees the fake and not the production type, so the seam takes a builder, which `Root` fills.
		case productionInTheAppModule
		/// Only the fake fulfills an optional property that is built only if available.
		case optionalOnlyTheFakeFulfills
		case optionalProduction
		case erasedToConcreteExistential
		case nestedProduction
		case genericProduction
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func graph(of cell: LeftOutCell, fakeName: String, integration: MultiModuleIntegration) -> GraphFuzzerTemplateOracle.Graph {
		let name = "\(cell.rawValue)_\(fakeName)_\(integration)"
		// Each type's name starts with the graph's, since one batch compiles every graph's types together.
		let prefix = "\(name)_"
		let production = "\(prefix)Production"
		let fakeOfContract = """
		@Instantiable(fulfillingAdditionalTypes: [\(prefix)Contract.self], mockOnly: true)
		public final class \(prefix)\(fakeName): \(prefix)Contract {
		    public init() {}
		    public static func mock() -> \(prefix)\(fakeName) { \(prefix)\(fakeName)() }
		}
		"""
		func fakeOf(_ type: String) -> String {
			"""
			@Instantiable(fulfillingAdditionalTypes: [\(type).self], mockOnly: true)
			public final class \(prefix)\(fakeName): \(type), @unchecked Sendable {
			    public override init() { super.init() }
			    public static func mock() -> \(prefix)\(fakeName) { \(prefix)\(fakeName)() }
			}
			"""
		}
		let productionOfContract = """
		@Instantiable(fulfillingAdditionalTypes: [\(prefix)Contract.self])
		open class \(production): Instantiable, \(prefix)Contract, @unchecked Sendable {
		    public init() {}
		}
		"""
		let (feature, app, attribute, type, read, expected): ([String], [String], String, String, String, String) = switch cell {
		case .productionInTheAppModule:
			([fakeOfContract], [productionOfContract], "@Instantiated", "any \(prefix)Contract", "String(describing: type(of: ITEM))", production)
		case .optionalOnlyTheFakeFulfills:
			([fakeOfContract], [], "@Instantiated(onlyIfAvailable: true)", "(any \(prefix)Contract)?", "ITEM.map { String(describing: type(of: $0)) } ?? \"nil\"", "nil")
		case .optionalProduction:
			([productionOfContract, fakeOf(production)], [], "@Instantiated(onlyIfAvailable: true)", "\(production)?", "ITEM.map { String(describing: type(of: $0)) } ?? \"nil\"", production)
		case .erasedToConcreteExistential:
			([productionOfContract, fakeOf(production), """
			public final class \(prefix)AnyContract: Sendable {
			    public init(_ contract: some \(prefix)Contract) { self.contract = contract }
			    public let contract: any \(prefix)Contract
			}
			"""], [], "@Instantiated(fulfilledByType: \"\(production)\", erasedToConcreteExistential: true)", "\(prefix)AnyContract", "String(describing: type(of: ITEM.contract))", production)
		case .nestedProduction:
			(["""
			public enum \(prefix)Shop {
			    @Instantiable
			    open class Production: Instantiable, \(prefix)Contract, @unchecked Sendable {
			        public init() {}
			    }
			}
			""", fakeOf("\(prefix)Shop.Production")], [], "@Instantiated", "\(prefix)Shop.Production", "String(describing: type(of: ITEM))", "Production")
		case .genericProduction:
			(["""
			open class \(production)<Value>: \(prefix)Contract, @unchecked Sendable {
			    public init() {}
			}
			@Instantiable
			extension \(production): Instantiable {
			    public static func instantiate() -> \(production)<Int> { .init() }
			}
			""", fakeOf("\(production)<Int>")], [], "@Instantiated", "\(production)<Int>", "String(describing: type(of: ITEM))", "\(production)<Int>")
		}
		func owner(_ owner: String, attribute ownerAttribute: String, holdsScreen: Bool) -> String {
			"""
			@Instantiable(\(ownerAttribute))
			public final class \(prefix)\(owner): Instantiable {
			    public init(item: \(type)\(holdsScreen ? ", screen: \(prefix)Screen" : "")) {
			        self.item = item\(holdsScreen ? "\n        self.screen = screen" : "")
			    }
			    \(attribute) public let item: \(type)
			\(holdsScreen ? "    @Instantiated public let screen: \(prefix)Screen\n" : "")}
			"""
		}
		return GraphFuzzerTemplateOracle.Graph(
			name: name,
			modules: [
				ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: [
					"Feature.swift": (["import SafeDI", "public protocol \(prefix)Contract: AnyObject, Sendable {}"] + feature + [owner("Screen", attribute: "generateDependencyTree: true", holdsScreen: false)]).joined(separator: "\n\n"),
				]),
				ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: [
					"App.swift": (["import Feature\nimport SafeDI"] + app + [owner("Root", attribute: "isRoot: true", holdsScreen: true)]).joined(separator: "\n\n"),
				], dependencies: ["Feature"]),
			],
			integration: integration,
			probePaths: ["", ".screen"].map { top in
				GraphFuzzerTemplateDraw.ProbePath(name: "Root\(top) item", expression: read.replacingOccurrences(of: "ITEM", with: "\(prefix)Root()\(top).item"), expected: expected)
			},
		)
	}

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds of the floor that fail with the fix reverted, at least one in each form of the fake.
	private static let reFindingSeeds: [UInt64] = [0, 1, 4, 15, 85, 112]
	/// The least graphs of the fix's shape judged in each form of the fake.
	private static let judgedSeedFloor = 10
}
