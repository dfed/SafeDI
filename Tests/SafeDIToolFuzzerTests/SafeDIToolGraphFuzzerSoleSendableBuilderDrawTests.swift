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

/// `GraphFuzzerSoleSendableBuilderDraw`'s floors and judge.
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
struct SafeDIToolGraphFuzzerSoleSendableBuilderDrawTests {
	@Test
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerSoleSendableBuilderDraw.draw(seed:))
		for isReversed in [false, true] {
			let draws = draws.filter { $0.isReversed == isReversed }
			for edge in [GraphFuzzerSoleSendableBuilderDraw.Edge.value, .instantiator] {
				#expect(draws.count { $0.hallEdge == edge } >= Self.floor, "hall by \(edge), reversed \(isReversed)")
			}
			for hasPorch in [false, true] {
				#expect(draws.count { $0.hasPorch == hasPorch } >= Self.floor, "porch \(hasPorch), reversed \(isReversed)")
			}
			for hasRoom in [false, true] {
				#expect(draws.count { $0.hasRoom == hasRoom } >= Self.floorOfRoom, "room \(hasRoom), reversed \(isReversed)")
			}
			for wingCount in 1...3 {
				#expect(draws.count { $0.wingCount == wingCount } >= Self.floor, "\(wingCount) wings, reversed \(isReversed)")
			}
			// The order of a type's properties once decided which builder the first round of these graphs read.
			#expect(draws.count { $0.hasPorch && $0.wingCount >= 2 } >= Self.floorOfPorchBesideWings, "porch beside two or more wings, reversed \(isReversed)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		// In the declared order, a graph with a porch beside two or more wings gets `nil` in the first round where `mock()` hands
		// that round's place no `Sendable` builder set alone. In the other order, it loses a plain one where the mock's own
		// code reads the first round's level through the `Sendable` builder. In the reversed order, a graph with a room reads the
		// plain one in the first round where a member that takes a value leads to `Room` from what `Hall` is handed itself.
		let draws = Self.seeds.map(GraphFuzzerSoleSendableBuilderDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerSoleSendableBuilderDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<72)
	private static let floor = 6
	private static let floorOfRoom = 10
	private static let floorOfPorchBesideWings = 10
}
