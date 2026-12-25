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

/// The draw of a library type that forwards a value and builds a second library type whose place reads it
/// (`GraphFuzzerValueHandedOnDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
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
/// - The fix's own graph: `SafeDIToolLibraryInnerPlaceValueTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerValueHandedOnDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValueHandedOnDraw.draw(seed: seed)
			let second = GraphFuzzerValueHandedOnDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValueHandedOnDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValueHandedOnDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValueHandedOnDraw.probePaths(of: first) == GraphFuzzerValueHandedOnDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValueHandedOnDraw.draw(seed:))
		for isDrawn in [false, true] {
			#expect(draws.count { $0.userIsDeclaredFirst == isDrawn } >= 10, "first \(isDrawn)")
			#expect(draws.count { $0.panelIsInLoop == isDrawn } >= 10, "loop \(isDrawn)")
			#expect(draws.count { $0.readIsOnlyIfAvailable == isDrawn } >= 10, "only if available \(isDrawn)")
			#expect(draws.count { $0.shellForwardsUser == isDrawn } >= 10, "shell \(isDrawn)")
			for readIsOnlyIfAvailable in [false, true] {
				#expect(draws.contains { $0.shellForwardsUser == isDrawn && $0.readIsOnlyIfAvailable == readIsOnlyIfAvailable }, "shell \(isDrawn) only if available \(readIsOnlyIfAvailable)")
			}
			for outerIsBetween in [false, true] {
				#expect(draws.contains { $0.readerIsInMiddle == isDrawn && $0.outerIsBetween == outerIsBetween }, "reader in the middle \(isDrawn) outer \(outerIsBetween)")
			}
			for wrapper in GraphFuzzerValueHandedOnDraw.Wrapper.allCases {
				#expect(draws.contains { $0.sectionIsInPanel == isDrawn && $0.sectionWrapper == wrapper }, "panel \(isDrawn) \(wrapper)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Each reads its own screen’s user; before a library
	/// type handed on what it forwards, `reFindingSeeds` did not.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerValueHandedOnDraw.graph(of: GraphFuzzerValueHandedOnDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherUser() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerValueHandedOnDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "value handed on seed \(seed)",
				modules: GraphFuzzerValueHandedOnDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValueHandedOnDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another user or none") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another user: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds that fail when a library type hands a second one none of what it forwards.
	private static let reFindingSeeds: [UInt64] = [12, 32, 33]
}
