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

/// `GraphFuzzerForwardedValueInFillDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the values that the draw's probes work out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: no seed was found by a corpus. While a fill’s read of the forwarded `Log` only if available counted
///   as a read of `Root`’s, the entry of `log` moved to the front in seeds 3, 28, 33, 42 and 50, and their probes didn’t compile.
///   While a finished app took a required one for a read of `Root`’s, it created `Root`’s `Log` before its `Mate` in seeds 26, 68 and 85.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerForwardedValueInFillDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerForwardedValueInFillDraw.draw(seed:))
		for place in GraphFuzzerForwardedValueInFillDraw.Place.allCases {
			#expect(draws.count { $0.place == place } >= Self.floor, "\(place)")
		}
		for ownLog in GraphFuzzerForwardedValueInFillDraw.OwnLog.allCases {
			#expect(draws.count { $0.ownLog == ownLog } >= Self.floor, "own log \(ownLog)")
		}
		for order in GraphFuzzerForwardedValueInFillDraw.PropertyOrder.allCases {
			#expect(draws.count { $0.order == order } >= Self.floor, "order \(order)")
		}
		for isTrue in [false, true] {
			#expect(draws.count { $0.isBuilderSendable == isTrue } >= Self.floor, "sendable builder \(isTrue)")
			#expect(draws.count { $0.isForwardedLazily == isTrue } >= Self.floor, "forwarded lazily \(isTrue)")
			#expect(draws.count { $0.isReadOnlyIfAvailable == isTrue } >= Self.floor, "read only if available \(isTrue)")
			#expect(draws.count { ($0.integration == .moduleInfo) == isTrue } >= Self.floor, "module info \(isTrue)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerForwardedValueInFillDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerForwardedValueInFillDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<120)
	private static let floor = 10
}
