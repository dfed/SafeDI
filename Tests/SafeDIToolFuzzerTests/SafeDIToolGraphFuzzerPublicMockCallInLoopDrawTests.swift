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

/// `GraphFuzzerPublicMockCallInLoopDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the names that `probePaths(of:)` works out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: no seed was found by a corpus.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerPublicMockCallInLoopDrawTests {
	@Test
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockCallInLoopDraw.draw(seed:))
		for houseMockIsPublic in [false, true] {
			let draws = draws.filter { $0.houseMockIsPublic == houseMockIsPublic }
			for source in GraphFuzzerPublicMockCallInLoopDraw.BulbSource.allCases {
				#expect(draws.count { $0.bulbSource == source } >= Self.floor, "\(source), public mock \(houseMockIsPublic)")
			}
			for edge in [GraphFuzzerPublicMockCallInLoopDraw.Edge.instantiator, .sendableInstantiator] {
				#expect(draws.count { $0.loopEdge == edge } >= Self.floor, "loop through \(edge), public mock \(houseMockIsPublic)")
			}
			for edge in GraphFuzzerPublicMockCallInLoopDraw.Edge.allCases {
				#expect(draws.count { $0.lampEdge == edge } >= Self.floor, "lamp by \(edge), public mock \(houseMockIsPublic)")
			}
			for receivesOnlyIfAvailable in [false, true] {
				#expect(draws.count { $0.lampReceivesOnlyIfAvailable == receivesOnlyIfAvailable } >= Self.floor, "only if available \(receivesOnlyIfAvailable), public mock \(houseMockIsPublic)")
			}
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerPublicMockCallInLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerPublicMockCallInLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The judge fails a graph whose mock leaves out the override of the call, so a pass means that every round held it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenCallOfPublicMockIgnoresItsOverride() async throws {
		let draws = Self.seeds.map(GraphFuzzerPublicMockCallInLoopDraw.draw(seed:))
		let draw = try #require(draws.first { !$0.houseMockIsPublic && $0.bulbSource == .receivedByHouse })
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [GraphFuzzerPublicMockCallInLoopDraw.graph(of: draw)]) { generatedCode in
			generatedCode.replacingOccurrences(of: "return if let safeDIBuilder { safeDIBuilder(bulb) } else {", with: "return if let safeDIBuilder, false { safeDIBuilder(bulb) } else {")
		}
		let expected = [GraphFuzzerNilMockArgumentsOracle.Outcome.readsOtherValues(causeLine: "override: reads String \"passed passed passed\" where the draw reads set set set")]
		#expect(outcomes == expected)
	}

	// MARK: Private

	/// 32 seeds in a row that draw every value `floor` times or more for each kind of mock; the first 32 do not.
	private static let seeds = Array(UInt64(86)..<118)
	private static let floor = 3
}
