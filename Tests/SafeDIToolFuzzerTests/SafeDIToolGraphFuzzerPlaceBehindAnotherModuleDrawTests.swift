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

/// The draw of a library type’s place that a later round reads only through another module’s library type
/// (`GraphFuzzerPlaceBehindAnotherModuleDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, and
///   `outcomes_areTheDrawsAnswers_inTheFloorsSeeds` expects of every seed what the draw says, a refusal included.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects it of each
///   seed, and `draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds` counts them. Without the fix, each seed of
///   `.reportsThePlace` builds with a silent `nil`; where the fix counted only members that take no value, those with a
///   `Badge` that a `Gate` makes before its `Block` did. Each seed of `readsWindowThroughGateOfOwnModule` had a window in the
///   first round alone before the function of a later round made the called library’s level around `Gate`’s.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…` and the check that a wrong expectation fails: they test the oracle, which is the
///   template’s own, in `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolLibraryReadsLevelsOfOtherModulesTests` holds its error whole.
struct SafeDIToolGraphFuzzerPlaceBehindAnotherModuleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceBehindAnotherModuleDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceBehindAnotherModuleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceBehindAnotherModuleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceBehindAnotherModuleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceBehindAnotherModuleDraw.probePaths(of: first) == GraphFuzzerPlaceBehindAnotherModuleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBehindAnotherModuleDraw.draw(seed:))
		for answer in GraphFuzzerPlaceBehindAnotherModuleDraw.Answer.allCases {
			#expect(draws.count { $0.answer == answer } >= 10, "\(answer)")
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.answer == answer && $0.isReversed == isDrawn }, "\(answer), reversed \(isDrawn)")
				#expect(draws.contains { $0.answer == answer && $0.roomHoldsNook == isDrawn }, "\(answer), nook \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.answer == answer && $0.integration == integration }, "\(answer), \(integration)")
			}
		}
		for blockForm in GraphFuzzerPlaceBehindAnotherModuleDraw.BlockForm.allCases {
			#expect(draws.count { $0.blockForm == blockForm } >= 5, "block \(blockForm)")
		}
		let readsThroughGate = draws.filter(\.readsWindowThroughGateOfOwnModule)
		#expect(readsThroughGate.count >= 10)
		for isDrawn in [false, true] {
			#expect(readsThroughGate.count { $0.isReversed == isDrawn } >= 3, "reads through the gate, reversed \(isDrawn)")
			#expect(readsThroughGate.count { $0.gateHoldsBadge == isDrawn } >= 3, "reads through the gate, badge \(isDrawn)")
		}
		let reported = draws.filter { $0.answer == .reportsThePlace }
		for holdsBadge in [false, true] {
			for isReversed in [false, true] {
				#expect(reported.count { $0.gateHoldsBadge == holdsBadge && $0.isReversed == isReversed } >= 3, "badge \(holdsBadge), reversed \(isReversed)")
			}
		}
		// The same `Street`s beside a `House`, which SafeDI builds.
		#expect(draws.count { $0.blockForm.isSendable && !$0.gateIsInStreets && $0.streetHoldsGate && $0.streetHoldsHouse && $0.answer == .handsEveryRoundItsWindow } >= 10)
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_areTheDrawsAnswers_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBehindAnotherModuleDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerPlaceBehindAnotherModuleDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			switch (draw.answer, outcome) {
			case let (.reportsThePlace, .rejected(causeLine)):
				// `App` fills each place, so its run reports it: `Streets`’ own run can’t know that anyone does.
				#expect(causeLine.contains("in a dependency loop, where nothing on the way round hands it on"), "Seed \(draw.seed) is refused with another error: \(causeLine)")
			case (.handsEveryRoundItsWindow, .passed):
				break
			case (.reportsThePlace, _), (.handsEveryRoundItsWindow, _):
				Issue.record("Seed \(draw.seed) should be \(draw.answer): \(outcome)")
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 90
}
