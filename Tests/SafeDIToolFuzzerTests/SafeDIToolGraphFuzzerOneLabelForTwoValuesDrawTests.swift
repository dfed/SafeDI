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

/// The draw of two library types that use one label for a value one builds and one that is forwarded
/// (`GraphFuzzerOneLabelForTwoValuesDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor’s seeds to pass, and only a judged graph passes. Without the fix a seed whose
///   `Panel` stands behind a `Sendable` builder, leaves a place open and shares the label reads `nil` or does not compile.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerOneLabelForTwoValuesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerOneLabelForTwoValuesDraw.draw(seed: seed)
			let second = GraphFuzzerOneLabelForTwoValuesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerOneLabelForTwoValuesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerOneLabelForTwoValuesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerOneLabelForTwoValuesDraw.probePaths(of: first) == GraphFuzzerOneLabelForTwoValuesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerOneLabelForTwoValuesDraw.draw(seed:))
		for panelForm in GraphFuzzerOneLabelForTwoValuesDraw.BuilderForm.allCases {
			for placeForm in GraphFuzzerOneLabelForTwoValuesDraw.BuilderForm.allCases {
				for isReversed in [false, true] {
					#expect(draws.contains { $0.isForwardedBeneath && $0.hasEqualLabels && $0.panelForm == panelForm && $0.placeForm == placeForm && $0.isReversed == isReversed }, "forwarded beneath, panel \(panelForm), place \(placeForm), reversed \(isReversed)")
				}
				#expect(draws.contains { !$0.isForwardedBeneath && $0.hasEqualLabels && $0.panelForm == panelForm && $0.placeForm == placeForm }, "forwarded above, panel \(panelForm), place \(placeForm)")
			}
			#expect(draws.contains { $0.againForm == panelForm && $0.placeForm != nil }, "panel opened again \(panelForm)")
		}
		#expect(draws.count { $0.placeForm == nil } >= 5, "panel without a place")
		#expect(draws.count { !$0.hasEqualLabels } >= 10, "two labels")
		#expect(draws.count { $0.placeRead == .logger } >= 3, "a type at the place that reads the logger")
		#expect(draws.count { $0.placeRead == .forwardedString } >= 10, "a type at the place that reads the forwarded string")
		for isDrawn in [false, true] {
			#expect(draws.count { $0.isLoggerOptional == isDrawn } >= 10, "optional logger \(isDrawn)")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerOneLabelForTwoValuesDraw.graph(of: GraphFuzzerOneLabelForTwoValuesDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherAnswer() async throws {
		let seeds = UInt64(0)..<3
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerOneLabelForTwoValuesDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "one label for two values seed \(seed)",
				modules: GraphFuzzerOneLabelForTwoValuesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerOneLabelForTwoValuesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another answer") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another answer: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 60
}
