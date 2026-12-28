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

/// The draw of a library type that enters a cycle lazily and by value under one label, and once more under another
/// (`GraphFuzzerLazyCycleEntryDraw`), judged by the order each room’s values are created in (`GraphFuzzerTemplateOracle`).
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`: `outcomes_pass_inTheFloorsSeeds` expects every seed of the floor to
///   pass, so each one is accepted and judged.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`: the seeds that find the fault again, 1, 6 and 7,
///   are among the floor’s, which are all judged.
/// - `outcomes_sayNoProbes…`, `isJudged_isFalse…`, `outcomes_sayGeneratedCodeDoesNotCompile…`,
///   `outcomes_sayGeneratedCodeDrawsWarning…` and `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the
///   template’s own, in `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLazyCycleEntryDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyCycleEntryDraw.draw(seed: seed)
			let second = GraphFuzzerLazyCycleEntryDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyCycleEntryDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyCycleEntryDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleEntryDraw.draw(seed:))
		for sideDoor in GraphFuzzerLazyCycleEntryDraw.SideDoor.allCases {
			for hallsDoorIsSendable in [false, true] {
				#expect(draws.contains { $0.sideDoor == sideDoor && $0.hallsDoorIsSendable == hallsDoorIsSendable }, "\(sideDoor), a Sendable door of the hall \(hallsDoorIsSendable)")
			}
		}
		for valueCount in 1...3 {
			#expect(draws.contains { $0.valueCount == valueCount }, "\(valueCount) values")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.roomBuilderIsSendable == isDrawn }, "a Sendable builder of the room \(isDrawn)")
			#expect(draws.contains { $0.shadeReceivesValue == isDrawn }, "a shade that receives a value \(isDrawn)")
			#expect(draws.contains { $0.shadeReceivesValue && $0.shadeReadsValueOnlyIfAvailable == isDrawn }, "a shade that receives a value only if available \(isDrawn)")
			#expect(draws.contains { $0.hasCloset == isDrawn }, "a closet \(isDrawn)")
		}
	}

	/// Judges every app of the floor, in both property orders, in one batch of the comparator. Where a property that leads back
	/// around the cycle is taken for one that leads to no place, seeds 1, 6 and 7, among others, in both orders, create the room’s door before one of
	/// its values.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleEntryDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerLazyCycleEntryDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 40
}
