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

/// The draw of a library’s `actor` whose lazy value is shared between threads beside a builder that makes its own
/// (`GraphFuzzerLazyValueBesideBuilderDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor’s seeds to pass, and only a judged graph passes. Without the fix, the generated code of each seed with the fault’s
///   shape (`hasShapeOfFault`) doesn’t compile.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLazyValueBesideBuilderDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyValueBesideBuilderDraw.draw(seed: seed)
			let second = GraphFuzzerLazyValueBesideBuilderDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyValueBesideBuilderDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyValueBesideBuilderDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyValueBesideBuilderDraw.probePaths(of: first) == GraphFuzzerLazyValueBesideBuilderDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueBesideBuilderDraw.draw(seed:))
		let faultDraws = draws.filter(\.hasShapeOfFault)
		#expect(faultDraws.count >= 10)
		#expect(draws.count { $0.editor == nil } >= 5)
		for hold in GraphFuzzerLazyValueBesideBuilderDraw.Hold.allCases {
			#expect(faultDraws.count { $0.editor == hold } >= 3, "fault with editor \(hold)")
			#expect(faultDraws.count { $0.corner == hold } >= 3, "fault with corner \(hold)")
			#expect(faultDraws.count { $0.saved == hold } >= 3, "fault with saved \(hold)")
		}
		for filling in GraphFuzzerLazyValueBesideBuilderDraw.Filling.allCases {
			#expect(faultDraws.count { $0.filling == filling } >= 3, "fault with \(filling)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(faultDraws.count { $0.integration == integration } >= 3, "fault with \(integration)")
		}
		for isDrawn in [false, true] {
			#expect(faultDraws.count { $0.wrapperOfFeedIsSendable == isDrawn } >= 3, "fault with Sendable wrapper of feed \(isDrawn)")
			#expect(faultDraws.count { $0.hasShelf == isDrawn } >= 3, "fault with shelf \(isDrawn)")
			#expect(faultDraws.count { $0.feedHasRow == isDrawn } >= 3, "fault with row \(isDrawn)")
			#expect(faultDraws.count { $0.isReversed == isDrawn } >= 3, "fault with reversed \(isDrawn)")
			#expect(draws.count { $0.wrapperIsSendable == isDrawn } >= 5, "Sendable wrapper \(isDrawn)")
			#expect(draws.count { $0.galleryIsOpenedAsSendable == isDrawn } >= 5, "Sendable gallery \(isDrawn)")
			#expect(draws.count { $0.couponHasSeal == isDrawn } >= 5, "seal \(isDrawn)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLazyValueBesideBuilderDraw.graph(of: GraphFuzzerLazyValueBesideBuilderDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsFewerCoupons() async throws {
		let seeds = UInt64(0)..<3
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLazyValueBesideBuilderDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "lazy value beside builder seed \(seed)",
				modules: GraphFuzzerLazyValueBesideBuilderDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLazyValueBesideBuilderDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: $0.expected.replacingOccurrences(of: "6 coupons", with: "2 coupons")) },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects two coupons: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 80
}
