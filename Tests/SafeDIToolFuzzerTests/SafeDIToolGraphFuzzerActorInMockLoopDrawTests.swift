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

/// `GraphFuzzerActorInMockLoopDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the values that the draw's probes work out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: each fault that the draw is for failed on seeds of the first 40. While a configuration that isn't
///   `Sendable` was handed on in the loop, the mocks of seeds 2, 8, 18, 19, 22, 23, 35, 36 and 38 didn't compile. While a
///   type past the loop's last override had no configuration declared, seed 2's didn't. While
///   `Watch`'s loop entered plain places, those of 19 seeds didn't, seed 1 first ("sending 'porchBuilder' risks causing data races").
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerActorInMockLoopDrawTests {
	@Test
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerActorInMockLoopDraw.draw(seed:))
		for wayBack in GraphFuzzerActorInMockLoopDraw.WayBack.allCases {
			#expect(draws.count { $0.wayBack == wayBack } >= Self.floor, "back by \(wayBack)")
		}
		#expect(draws.count { $0.wayBack == .builderOfTable && $0.letters[0] == "E" } >= Self.floor)
		for isTrue in [false, true] {
			#expect(draws.count { $0.buildsHelper == isTrue } >= Self.floor, "helper \(isTrue)")
			#expect(draws.count { $0.rootMockIsPublic == isTrue } >= Self.floor, "public mock \(isTrue)")
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
			#expect(draws.count { $0.bannerReadsHint == isTrue } >= Self.floor, "a hint read only if available \(isTrue)")
			#expect(draws.count { $0.rootBuildsWatch == isTrue } >= Self.floor, "a loop that an actor opens through a type in no loop \(isTrue)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerActorInMockLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerActorInMockLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<50)
	private static let floor = 10
}
