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

/// `GraphFuzzerValueOfBuilderLabelDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream, and `outcomes_pass_forEverySeed` compares
///   the names that `probePaths(of:)` works out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEachShape_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: no seed was found by a corpus. The shapes are drawn on purpose.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerValueOfBuilderLabelDrawTests {
	@Test
	func draw_choosesEachShape_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerValueOfBuilderLabelDraw.draw(seed:))
		#expect(draws.count(where: { !$0.hallReaderGetsValue && $0.cardReadersGetValue }) >= Self.floor)
		#expect(draws.count(where: { $0.hallReaderGetsValue && !$0.cardReadersGetValue }) >= Self.floor)
		#expect(draws.count(where: { $0.firstPorch.edge != $0.laterPorch.edge && $0.firstPorch.existential == $0.laterPorch.existential }) >= Self.floor)
		#expect(draws.count(where: { $0.firstPorch.edge == $0.laterPorch.edge && $0.firstPorch.existential != $0.laterPorch.existential }) >= Self.floor)
		for entersLoopByPropertyOfItsOwn in [false, true] {
			for entersFirstLink in [false, true] {
				#expect(draws.count(where: { $0.entersLoopByPropertyOfItsOwn == entersLoopByPropertyOfItsOwn && ($0.enteredLink == 0) == entersFirstLink }) >= Self.floor)
			}
		}
		#expect(draws.count(where: { $0.entersLoopByPropertyOfItsOwn && $0.enteredLink + 1 < $0.linkCount }) >= Self.floor)
		#expect(draws.count(where: { $0.garageEdge.isThreadSafe && $0.garageGetsValue && $0.officeShedEdge?.isThreadSafe == true }) >= Self.floor)
		#expect(draws.count(where: { !$0.garageGetsValue }) >= Self.floor)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerValueOfBuilderLabelDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerValueOfBuilderLabelDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<100)
	private static let floor = 10
}
