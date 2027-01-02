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

/// `GraphFuzzerPublicMockValueInLoopDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the values that the draw's probes work out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: each fault that the draw is for failed on seeds of the first 40. While later rounds were handed the
///   mock's value past the ring that receives the builder, 17 seeds read other values, seed 0 first. While an internal
///   mock on a ring changed the values of `Screen`'s, seed 8 did. While a loop entered through the property that closes it
///   lost the value after the first round, 11 seeds did, 4, 8 and 21 first.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerPublicMockValueInLoopDrawTests {
	@Test
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockValueInLoopDraw.draw(seed:))
		for ringCount in 1...3 {
			#expect(draws.count { $0.buildsNextThroughBuilder.count == ringCount } >= Self.floor, "\(ringCount) rings")
			#expect(draws.count { $0.receivesBuilder == ringCount } >= Self.floor, "builder received by ring \(ringCount)")
		}
		for closesAt in 0...2 {
			#expect(draws.count { $0.closesAt == closesAt } >= Self.floor, "loop back to \(closesAt)")
		}
		for edge in GraphFuzzerPublicMockValueInLoopDraw.ReaderEdge.allCases {
			#expect(draws.count { $0.readerEdges.contains(edge) } >= Self.floor, "reader by \(edge)")
		}
		#expect(draws.count { $0.receivesBuilder == nil } >= Self.floor)
		#expect(draws.count(where: \.laterRoundsHideTheValue) >= Self.floor)
		#expect(draws.count { $0.laterRoundsHideTheValue && $0.hasInternalMock != nil } >= Self.floor)
		#expect(draws.count { $0.entersThroughClosingProperty && $0.receivesBuilder.map { $0 > 1 } == true } >= Self.floor)
		#expect(draws.count(where: \.labelsBuildersWithKeywords) >= Self.floor)
		#expect(draws.count { $0.labelsBuildersWithKeywords && $0.buildsNextThroughBuilder.contains(true) } >= Self.floor)
		for isTrue in [false, true] {
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerPublicMockValueInLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerPublicMockValueInLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// The first 40 seeds, and those of the next 160 with one of the three values that these 40 draw less often than the floor.
	private static let seeds = Array(UInt64(0)..<40) + (40..<200).filter { seed in
		let draw = GraphFuzzerPublicMockValueInLoopDraw.draw(seed: seed)
		return draw.receivesBuilder == 3 || draw.closesAt == 2 || draw.entersThroughClosingProperty && draw.receivesBuilder == 2
	}

	private static let floor = 10
}
