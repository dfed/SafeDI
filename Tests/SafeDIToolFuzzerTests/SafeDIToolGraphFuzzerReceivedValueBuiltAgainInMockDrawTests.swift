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

/// `GraphFuzzerReceivedValueBuiltAgainInMockDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`: `outcomes_pass_forEverySeed` expects every seed to pass, so each
///   one is accepted and judged, and the floors count judged graphs.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`: the graphs that find the fault again, a `Stage` that holds the place while
///   both builders are `Sendable`, are among those that `outcomes_pass_forEverySeed` judges, and
///   `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` counts them.
/// - `outcomes_sayNoProbes…`, `isJudged_isFalse…`, `outcomes_sayGeneratedCodeDoesNotCompile…`,
///   `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayValuesWereNotJudged…`: those outcomes belong to
///   `GraphFuzzerNilMockArgumentsOracle`, which `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerReceivedValueBuiltAgainInMockDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in Self.seeds {
			let first = GraphFuzzerReceivedValueBuiltAgainInMockDraw.draw(seed: seed)
			let second = GraphFuzzerReceivedValueBuiltAgainInMockDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerReceivedValueBuiltAgainInMockDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerReceivedValueBuiltAgainInMockDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerReceivedValueBuiltAgainInMockDraw.probePaths(of: first) == GraphFuzzerReceivedValueBuiltAgainInMockDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerReceivedValueBuiltAgainInMockDraw.draw(seed:))
		for receive in GraphFuzzerReceivedValueBuiltAgainInMockDraw.Receive.allCases {
			#expect(draws.count { $0.receive == receive } >= Self.floor, "\(receive)")
		}
		for stageEdge in GraphFuzzerReceivedValueBuiltAgainInMockDraw.StageEdge.allCases {
			#expect(draws.count { $0.stageEdge == stageEdge } >= Self.floor, "\(stageEdge)")
		}
		for placeOwner in GraphFuzzerReceivedValueBuiltAgainInMockDraw.PlaceOwner.allCases {
			#expect(draws.count { $0.placeOwner == placeOwner } >= Self.floor, "\(placeOwner)")
		}
		for isTrue in [false, true] {
			#expect(draws.count { $0.crewBuilderIsSendable == isTrue } >= Self.floor, "crew builder \(isTrue)")
			#expect(draws.count { $0.tourBuilderIsSendable == isTrue } >= Self.floor, "tour builder \(isTrue)")
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
		}
		#expect(draws.count { $0.placeOwner == .stage && $0.crewBuilderIsSendable && $0.tourBuilderIsSendable } >= Self.floor)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerReceivedValueBuiltAgainInMockDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerReceivedValueBuiltAgainInMockDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = UInt64(0)..<60

	private static let floor = 10
}
