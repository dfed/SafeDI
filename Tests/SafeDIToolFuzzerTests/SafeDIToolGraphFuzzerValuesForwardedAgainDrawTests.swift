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

/// The draw of a library type that hands on the values it forwards to library types that are forwarded some of them again
/// (`GraphFuzzerValuesForwardedAgainDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   SafeDI to accept every seed, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. The suite names no seed that fails without the repair.
/// - `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerValuesForwardedAgainDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValuesForwardedAgainDraw.draw(seed: seed)
			let second = GraphFuzzerValuesForwardedAgainDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValuesForwardedAgainDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValuesForwardedAgainDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValuesForwardedAgainDraw.probePaths(of: first) == GraphFuzzerValuesForwardedAgainDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	/// The fault's shape stands in at least ten graphs, on either side of the eight values a level hands on one by one.
	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValuesForwardedAgainDraw.draw(seed:))
		#expect(draws.count { $0.haveCallsOfOneLength && $0.valueCount > 8 } >= 10)
		#expect(draws.count { $0.haveCallsOfOneLength && $0.valueCount <= 8 && $0.bindsInstancesBeforePlace } >= 10)
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.isPageBuiltAgain == isDrawn })
			#expect(draws.contains { $0.isPageReversed == isDrawn })
			#expect(draws.contains { $0.panels.contains { $0.isInSendableBuilder == isDrawn } })
			#expect(draws.contains { $0.panels.contains { $0.isReversed == isDrawn } })
			#expect(draws.contains { draw in draw.panels.contains { ($0.forwarded.count == draw.valueCount) == isDrawn } })
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValuesForwardedAgainDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerValuesForwardedAgainDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerValuesForwardedAgainDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "values forwarded again seed \(draw.seed)",
				modules: GraphFuzzerValuesForwardedAgainDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValuesForwardedAgainDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80
}
