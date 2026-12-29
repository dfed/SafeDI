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

/// `GraphFuzzerPublicMockBuildersInLoopDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the names that `probePaths(of:)` works out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryKind_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`: `outcomes_pass_forEverySeed` also judges `seedsThatReFindLoopEntries`, which
///   lie past the floor's seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerPublicMockBuildersInLoopDrawTests {
	@Test
	func draw_choosesEveryKind_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockBuildersInLoopDraw.draw(seed:))
		for kind in GraphFuzzerPublicMockBuildersInLoopDraw.Kind.allCases {
			let draws = draws.filter { $0.kind == kind }
			let builders = draws.map(GraphFuzzerPublicMockBuildersInLoopDraw.buildersTaken(by:))
			#expect(builders.count { $0.plain && $0.sendable } >= Self.floor, "both builders, loop of \(kind)")
			#expect(builders.count { !$0.plain && $0.sendable } >= Self.floor, "the Sendable builder alone, loop of \(kind)")
			#expect(builders.count { $0.plain && !$0.sendable } >= Self.floor, "the plain builder alone, loop of \(kind)")
			for isReversed in [false, true] {
				#expect(draws.count { $0.isReversed == isReversed } >= Self.floor, "reversed \(isReversed), loop of \(kind)")
			}
			for edge in GraphFuzzerPublicMockBuildersInLoopDraw.Edge.allCases {
				#expect(draws.count { $0.entries.contains { $0.edge == edge } } >= Self.floor, "entered by \(edge), loop of \(kind)")
			}
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = (Self.seeds + Self.seedsThatReFindLoopEntries).map(GraphFuzzerPublicMockBuildersInLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerPublicMockBuildersInLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// Enough for ten graphs of every kind that `draw_choosesEveryKind_atLeastAsOftenAsTheFloor` counts. 30 of them also take a
	/// plain builder where a loop entered at a type that the loop itself builds in the same function isn't judged as a whole; 0, 2, 13,
	/// 27 and 29 are the first.
	private static let seeds = Array(UInt64(0)..<160)
	/// Loops of types that read other builders where what enters a loop with a `Sendable` way isn’t marked
	/// (`TypeFactsGraph.callsEnteringLoops(of:)`).
	private static let seedsThatReFindLoopEntries: [UInt64] = [206, 208, 281, 430]
	private static let floor = 10
}
