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

/// The draw of an `actor` that takes a builder from a tree on the main actor (`GraphFuzzerActorInMainActorTreeDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph that SafeDI refuses and no
///   known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_pass…` expects each safe seed
///   to pass. Without the fix, Swift 6 refuses safe seeds.
/// - `outcomes_sayGeneratedCodeDrawsWarning…` and `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s
///   own, in `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerActorInMainActorTreeDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerActorInMainActorTreeDraw.draw(seed: seed)
			let second = GraphFuzzerActorInMainActorTreeDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerActorInMainActorTreeDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerActorInMainActorTreeDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerActorInMainActorTreeDraw.probePaths(of: first) == GraphFuzzerActorInMainActorTreeDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerActorInMainActorTreeDraw.draw(seed:))
		let safeDraws = draws.filter { $0.refusal == nil }
		for taker in GraphFuzzerActorInMainActorTreeDraw.Taker.allCases {
			let drawsOfTaker = safeDraws.filter { $0.taker == taker }
			#expect(drawsOfTaker.count { $0.swiftLanguageMode == "5" } >= 3, "\(taker), Swift 5")
			for place in GraphFuzzerActorInMainActorTreeDraw.Place.allCases {
				#expect(drawsOfTaker.count { $0.place == place } >= 3, "\(taker), \(place)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(drawsOfTaker.count { $0.integration == integration } >= 3, "\(taker), \(integration)")
			}
			for isDrawn in [false, true] {
				#expect(drawsOfTaker.count { $0.isInLibrary == isDrawn } >= 3, "\(taker), library \(isDrawn)")
				#expect(drawsOfTaker.count { $0.isReversed == isDrawn } >= 3, "\(taker), reversed \(isDrawn)")
				#expect(drawsOfTaker.count { $0.nookIsOnMainActor == isDrawn } >= 3, "\(taker), nook on main actor \(isDrawn)")
				#expect(drawsOfTaker.count { ($0.ledger == .sendable) == isDrawn } >= 3, "\(taker), ledger \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(safeDraws.count { $0.isRenamed == isDrawn } >= 10, "renamed \(isDrawn)")
			#expect(safeDraws.count { $0.isOnlyIfAvailable == isDrawn } >= 10, "only if available \(isDrawn)")
			#expect(safeDraws.count { $0.hasBadge == isDrawn } >= 10, "place \(isDrawn)")
			#expect(safeDraws.count { $0.taker == .mainActorChild && $0.serviceIsOnMainActor == isDrawn } >= 3, "service on main actor \(isDrawn)")
		}
		for refusal in GraphFuzzerActorInMainActorTreeDraw.Refusal.allCases {
			let refusedDraws = draws.filter { $0.refusal == refusal }.prefix(Self.refusedSeedCount)
			#expect(refusedDraws.count == Self.refusedSeedCount, "\(refusal)")
			#expect(Set(refusedDraws.map(\.isReversed)) == [false, true], "\(refusal)")
			#expect(Set(refusedDraws.map(\.isInLibrary)) == (refusal == .placeOfApp ? [true] : [false, true]), "\(refusal)")
		}
	}

	/// Judges every safe seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSafeSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerActorInMainActorTreeDraw.draw(seed:)).filter { $0.refusal == nil }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerActorInMainActorTreeDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// Swift refuses the generated code where the `actor` would make or reach what it must not (`Refusal`). Each of these seeds costs
	/// a compile of its own, so the test judges the first few.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code"), arguments: GraphFuzzerActorInMainActorTreeDraw.Refusal.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenActorWouldReachWhatItMustNot(refusal: GraphFuzzerActorInMainActorTreeDraw.Refusal) async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerActorInMainActorTreeDraw.draw(seed:)).filter { $0.refusal == refusal }.prefix(Self.refusedSeedCount)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerActorInMainActorTreeDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .generatedCodeDoesNotCompile = outcome else {
				Issue.record("Swift doesn’t refuse seed \(draw.seed): \(outcome)")
				continue
			}
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOneService() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerActorInMainActorTreeDraw.draw(seed:)).filter { $0.refusal == nil }.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "actor in main actor tree seed \(draw.seed)",
				modules: GraphFuzzerActorInMainActorTreeDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerActorInMainActorTreeDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: $0.expected.replacingOccurrences(of: "6 services", with: "1 services")) },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects one service: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch is drawn from.
	private static let floorSeedCount: UInt64 = 120
	/// How many seeds of either refused kind the test compiles.
	private static let refusedSeedCount = 5
}
