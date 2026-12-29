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

/// `GraphFuzzerPublicMockPlaceInLoopDraw`’s floors and judge. While the loop’s function counted what `Kiosk` hands its place as
/// `Kiosk`’s own read, the seeds of `draw_drawsKioskWhosePlaceLostItsValue_…` read none in the place from the second round on.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`: `outcomes_pass_forEverySeed` expects every seed to pass, so each one is
///   accepted and judged.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`: the seeds that find a fault again are picked by their shape, in the two tests
///   of `draw_draws…`, and are among those that `outcomes_pass_forEverySeed` judges.
/// - `outcomes_sayNoProbes…`, `isJudged_isFalse…`, `outcomes_sayGeneratedCodeDoesNotCompile…`,
///   `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayValuesWereNotJudged…`: those outcomes belong to
///   `GraphFuzzerNilMockArgumentsOracle`, which `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerPublicMockPlaceInLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in Self.seeds {
			let first = GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed: seed)
			let second = GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPublicMockPlaceInLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPublicMockPlaceInLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPublicMockPlaceInLoopDraw.probePaths(of: first) == GraphFuzzerPublicMockPlaceInLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed:))
		for ownRead in GraphFuzzerPublicMockPlaceInLoopDraw.OwnRead.allCases {
			#expect(draws.count { $0.ownRead == ownRead } >= Self.floor, "own read \(ownRead)")
		}
		for shelf in GraphFuzzerPublicMockPlaceInLoopDraw.Shelf.allCases {
			#expect(draws.count { $0.shelf == shelf } >= Self.floor, "shelf \(shelf)")
		}
		for isTrue in [false, true] {
			#expect(draws.count { $0.hasGauge == isTrue } >= Self.floor, "gauge \(isTrue)")
			#expect(draws.count { $0.loopLeadsThroughStall == isTrue } >= Self.floor, "through stall \(isTrue)")
			#expect(draws.count { $0.loopIsSendable == isTrue } >= Self.floor, "sendable loop \(isTrue)")
			#expect(draws.count { $0.placeIsOptional == isTrue } >= Self.floor, "optional place \(isTrue)")
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
			#expect(draws.count { $0.motorRequiresLeaf == isTrue } >= Self.floor, "motor that requires the leaf \(isTrue)")
		}
	}

	/// The place lost its value where `Gauge` made `Kiosk` hand the value on and a `Shelf` beneath `Kiosk` required the `Leaf`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsKioskWhosePlaceLostItsValue_withAndWithoutReadOfItsOwn() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed:)).filter { $0.hasGauge && $0.shelf != .absent && !$0.motorRequiresLeaf }
		#expect(draws.count { $0.ownRead == .none } >= 3)
		#expect(draws.count { $0.ownRead == .label } >= 3)
	}

	/// `Home`’s mock built the `Oak` too late where `Motor` requires it and the place holds the label for `Gauge` or `Kiosk`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsMotorThatRequiresLabelItsPlaceHoldsInAnotherForm() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed:))
		#expect(draws.count { $0.motorRequiresLeaf && $0.ownRead != .leaf && ($0.hasGauge || $0.ownRead == .label) } >= 3)
	}

	/// `Gauge` lost the `Label` that a test sets where `Motor` requires the `Leaf`, whatever `Kiosk` builds beside it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsGaugeBesideMotorThatRequiresLabelInAnotherForm_inBothPropertyOrders() {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed:)).filter(\.handsLabelBesideMotorThatRequiresLeaf)
		for isReversed in [false, true] {
			#expect(draws.count { $0.isReversed == isReversed } >= 3, "reversed \(isReversed)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerPublicMockPlaceInLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerPublicMockPlaceInLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<60)

	private static let floor = 5
}
