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

/// The draw of a library type whose place carries the label of a value that a library type it opens is forwarded
/// (`GraphFuzzerPlaceLabelledLikeForwardedValueDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, the `reFindingSeeds` among them, and only a judged graph passes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix's own graph: `SafeDIToolLibraryPlaceLabelledLikeForwardedValueTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerPlaceLabelledLikeForwardedValueDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceLabelledLikeForwardedValueDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceLabelledLikeForwardedValueDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceLabelledLikeForwardedValueDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceLabelledLikeForwardedValueDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceLabelledLikeForwardedValueDraw.probePaths(of: first) == GraphFuzzerPlaceLabelledLikeForwardedValueDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceLabelledLikeForwardedValueDraw.draw(seed:))
		for labelled in GraphFuzzerPlaceLabelledLikeForwardedValueDraw.Labelled.allCases {
			#expect(draws.count { $0.labelled == labelled } >= 5, "\(labelled)")
			#expect(draws.contains { $0.labelled == labelled && $0.isOpenedByStreet }, "\(labelled) beneath a third library")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.isOpenedByStreet == isDrawn } >= 10, "opened by a third library \(isDrawn)")
			#expect(draws.count { $0.panelBuilderIsSendable == isDrawn } >= 10, "Sendable builder of the panel \(isDrawn)")
			#expect(draws.count { $0.plugBuilderIsSendable == isDrawn } >= 5, "Sendable builder of the plug \(isDrawn)")
			#expect(draws.count { $0.readIsOnlyIfAvailable == isDrawn } >= 10, "only if available \(isDrawn)")
			#expect(draws.count { $0.isPanelOpenedByGarage == isDrawn } >= 10, "a panel with two parents \(isDrawn)")
			#expect(draws.count { $0.isOpenedByStreet && $0.isHouseHeldByRootToo == isDrawn } >= 5, "a house with two parents \(isDrawn)")
		}
		#expect(Set(draws.map { $0.order.map { "\($0)" }.joined() }).count == 6)
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Each fill holds its house’s logger; before a value that
	/// only a call is forwarded was left out of what a type hands on, it was `nil` in `reFindingSeeds` or the code didn’t compile.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerPlaceLabelledLikeForwardedValueDraw.graph(of: GraphFuzzerPlaceLabelledLikeForwardedValueDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerPlaceLabelledLikeForwardedValueDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "place labelled like a forwarded value seed \(seed)",
				modules: GraphFuzzerPlaceLabelledLikeForwardedValueDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceLabelledLikeForwardedValueDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 40
	/// Seeds that fail where the order counts what an opened library type is forwarded.
	private static let reFindingSeeds: [UInt64] = [0, 10, 21]
}
