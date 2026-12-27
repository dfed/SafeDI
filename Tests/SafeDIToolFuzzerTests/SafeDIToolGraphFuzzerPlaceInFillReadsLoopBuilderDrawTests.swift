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

/// The draw of a type that fills a place inside another fill and reads the loop’s builder
/// (`GraphFuzzerPlaceInFillReadsLoopBuilderDraw`), judged by what that
/// type holds in each round (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: this draw has no known issue, so every outcome has to pass.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI
///   accepts every seed of the floor, and `outcomes_pass_inTheFloorsSeeds` judges them all in both property orders.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolSeamFillReadsLoopBuilderTests` compile it and compare what it builds.
struct SafeDIToolGraphFuzzerPlaceInFillReadsLoopBuilderDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceInFillReadsLoopBuilderDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceInFillReadsLoopBuilderDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceInFillReadsLoopBuilderDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceInFillReadsLoopBuilderDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceInFillReadsLoopBuilderDraw.draw(seed:))
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.builderIsSendable == isDrawn }, "`Sendable` builder \(isDrawn)")
			#expect(draws.contains { $0.articleBuildsSection == isDrawn }, "built again in the fill \(isDrawn)")
			#expect(draws.contains { $0.columnHoldsBuilder == isDrawn }, "a type above the builder \(isDrawn)")
			#expect(draws.contains { $0.endingHoldsPlace == isDrawn }, "a type above the place \(isDrawn)")
			#expect(draws.contains { $0.footerReadsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
		}
		for menuBuilder in [nil] + GraphFuzzerPlaceInFillReadsLoopBuilderDraw.MenuBuilder.allCases {
			#expect(draws.contains { $0.menuBuilder == menuBuilder }, "second builder \(String(describing: menuBuilder))")
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceInFillReadsLoopBuilderDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerPlaceInFillReadsLoopBuilderDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 24
}
