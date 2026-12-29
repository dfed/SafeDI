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

/// The draw of a place beside a property that leads back through another library (`GraphFuzzerPlaceBesideWayBackDraw`), judged
/// by what the app’s type at the place holds in each round (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: this draw has no known issue, so every outcome has to pass.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI
///   accepts every seed of the floor, and `outcomes_pass_inTheFloorsSeeds` judges them all in both property orders. Before
///   its fix, when `Screen` had no place yet, SafeDI refused 39 of the first 48 as drawn, seeds 0, 1 and 2 with each way back
///   among them, and none in reverse. Where `Screen` has the place, it refused the
///   order in which the plain type stands after the way back.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolSeamCallAgainstOneModuleTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerPlaceBesideWayBackDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceBesideWayBackDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceBesideWayBackDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceBesideWayBackDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceBesideWayBackDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBesideWayBackDraw.draw(seed:))
		for wayBack in GraphFuzzerPlaceBesideWayBackDraw.WayBack.allCases {
			for entrance in GraphFuzzerPlaceBesideWayBackDraw.Entrance.allCases {
				#expect(draws.contains { $0.wayBack == wayBack && $0.entrance == entrance }, "\(wayBack), entered at \(entrance)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.buildersAreSendable == isDrawn }, "`Sendable` builders \(isDrawn)")
			#expect(draws.contains { $0.placeIsOnlyIfAvailable == isDrawn }, "place only if available \(isDrawn)")
			#expect(draws.contains { $0.badgeReadsOnlyIfAvailable == isDrawn }, "read only if available \(isDrawn)")
			#expect(draws.contains { $0.pageHoldsPlainType == isDrawn }, "a type that leads to no place \(isDrawn)")
			#expect(draws.contains { $0.pageHoldsSecondPlace == isDrawn }, "a second place \(isDrawn)")
			#expect(draws.count { $0.wayBackReadsPlainType && $0.plainTypeIsAfterWayBack == isDrawn } >= 5, "what leads back receives that type, declared after it \(isDrawn)")
			#expect(draws.count { $0.screenHasPlaceThatReadsPlainType && $0.plainTypeIsAfterWayBack == isDrawn } >= 5, "a place on the way back whose fill receives that type, declared after it \(isDrawn)")
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBesideWayBackDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerPlaceBesideWayBackDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 64
}
