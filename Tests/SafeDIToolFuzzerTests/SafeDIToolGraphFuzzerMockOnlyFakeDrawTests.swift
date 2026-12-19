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

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerMockOnlyFakeDraw.graph(of: GraphFuzzerMockOnlyFakeDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 120
	/// Seeds of the floor that fail with the fix reverted, at least one in each form of the fake.
	private static let reFindingSeeds: [UInt64] = [0, 1, 4, 15, 85, 112]
	/// The least graphs of the fix's shape judged in each form of the fake.
	private static let judgedSeedFloor = 10
}
