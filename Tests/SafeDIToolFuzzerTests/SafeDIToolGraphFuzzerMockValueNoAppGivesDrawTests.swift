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

/// `GraphFuzzerMockValueNoAppGivesDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerMockValueNoAppGivesDrawTests {
	typealias FuzzerDraw = GraphFuzzerMockValueNoAppGivesDraw

	@Test
	func draw_choosesEachCell_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for hasDimmer in [false, true] {
			for place in FuzzerDraw.Place.allCases {
				#expect(draws.count { $0.place == place && $0.hasDimmer == hasDimmer } >= 10, "`Knob` \(place), a `Dimmer` \(hasDimmer)")
			}
			for edge in FuzzerDraw.Edge.allCases {
				#expect(draws.count { $0.knobEdge == edge && $0.hasDimmer == hasDimmer } >= 10, "`Knob` built as \(edge), a `Dimmer` \(hasDimmer)")
			}
		}
		for isReversed in [false, true] {
			for edge in FuzzerDraw.Edge.allCases {
				#expect(draws.count { $0.frameEdge == edge && $0.isReversed == isReversed } >= 10, "`Frame` built as \(edge), reversed \(isReversed)")
			}
			for hasFrameOutsideHall in [false, true] {
				#expect(draws.count { $0.hasFrameOutsideHall == hasFrameOutsideHall && $0.isReversed == isReversed } >= 10, "a `Frame` outside `Hall` \(hasFrameOutsideHall), reversed \(isReversed)")
			}
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.seeds.map { FuzzerDraw.graph(of: FuzzerDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(Self.seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The judge fails a graph where `Knob` holds the `Lamp` that the mock offers for `Dimmer`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenKnobGetsTheLampSetForDimmer() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.place == .besideSpeaker && $0.knobEdge == .value && $0.hasDimmer })
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [FuzzerDraw.graph(of: draw)]) { generatedCode in
			generatedCode.replacingOccurrences(of: "\(draw.typePrefix)Knob(signal: nil)", with: "\(draw.typePrefix)Knob(signal: signal)")
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "screen: reads String \"set set\" where the draw reads nil set")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<160)
}
