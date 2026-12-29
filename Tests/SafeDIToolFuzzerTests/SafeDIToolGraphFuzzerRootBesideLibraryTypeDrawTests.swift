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

/// The draw of an app root that stands beside a library type and has nothing to do with it (`GraphFuzzerRootBesideLibraryTypeDraw`),
/// judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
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
/// - The fix’s own graph: `SafeDIToolLibraryRequiredPlacePassedNilTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerRootBesideLibraryTypeDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRootBesideLibraryTypeDraw.draw(seed: seed)
			let second = GraphFuzzerRootBesideLibraryTypeDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRootBesideLibraryTypeDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRootBesideLibraryTypeDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRootBesideLibraryTypeDraw.probePaths(of: first) == GraphFuzzerRootBesideLibraryTypeDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerRootBesideLibraryTypeDraw.draw(seed:))
		#expect(draws.count(where: \.hasShapeOfFault) >= 10)
		for demoModule in GraphFuzzerRootBesideLibraryTypeDraw.DemoModule.allCases {
			#expect(draws.count { $0.demoModule == demoModule } >= 3, "\(demoModule)")
		}
		for form in GraphFuzzerRootBesideLibraryTypeDraw.Form.allCases {
			#expect(draws.contains { $0.hasShapeOfFault && $0.alleyForm == form }, "alley \(form)")
			#expect(draws.contains { $0.hasShapeOfFault && $0.roomForm == form }, "room \(form)")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.windowIsOnlyIfAvailable == isDrawn } >= 5, "window only if available \(isDrawn)")
			#expect(draws.count { $0.paneNeedsSeal == isDrawn } >= 5, "pane needs the seal \(isDrawn)")
			for hasShed in [false, true] {
				#expect(draws.contains { $0.hasShapeOfFault && $0.hasHouse == isDrawn && $0.hasShed == hasShed }, "house \(isDrawn), shed \(hasShed)")
			}
			#expect(draws.count { $0.hasShapeOfFault && $0.isReversed == isDrawn } >= 3, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 5, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerRootBesideLibraryTypeDraw.graph(of: GraphFuzzerRootBesideLibraryTypeDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsNoWindow() async throws {
		let seeds = UInt64(0)..<3
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerRootBesideLibraryTypeDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "root beside library type seed \(seed)",
				modules: GraphFuzzerRootBesideLibraryTypeDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerRootBesideLibraryTypeDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no window") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects no window: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 48
}
