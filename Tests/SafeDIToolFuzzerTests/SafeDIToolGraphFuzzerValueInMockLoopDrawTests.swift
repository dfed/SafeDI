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

/// `GraphFuzzerValueInMockLoopDraw`’s floors and judge.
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
struct SafeDIToolGraphFuzzerValueInMockLoopDrawTests {
	@Test
	func draw_choosesEachShape_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerValueInMockLoopDraw.draw(seed:))
		for source in GraphFuzzerValueInMockLoopDraw.Source.allCases {
			#expect(draws.count(where: { $0.source == source }) >= Self.floor)
		}
		for edge in GraphFuzzerValueInMockLoopDraw.Edge.allCases {
			#expect(draws.count(where: { $0.entryEdge == edge }) >= Self.floor)
		}
		#expect(draws.count(where: { $0.sparePanelEdge != nil }) >= Self.floor)
		#expect(draws.count(where: \.hasRename) >= Self.floor)
		#expect(draws.count(where: \.isPublic) >= Self.floor)
		#expect(draws.count(where: \.makesValueBesideOverride) >= 5)
		#expect(draws.count(where: { $0.deskEdge == .lazy }) >= 4)
		#expect(draws.count(where: { $0.deskEdge == .sendableLazy }) >= 4)
		#expect(draws.count(where: \.panelHidesValue) >= Self.floor)
		#expect(draws.count(where: \.threadSafeLoopReadsTwoValues) >= Self.floor)
		#expect(draws.count(where: \.threadSafeLoopMakesOwnerOfTakenValueAgain) >= Self.floor)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerValueInMockLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerValueInMockLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<200)
	private static let floor = 10
}
