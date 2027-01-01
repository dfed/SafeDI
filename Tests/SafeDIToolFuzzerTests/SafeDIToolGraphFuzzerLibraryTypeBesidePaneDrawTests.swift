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

/// The draw of a library type that stands beside the type that fills a place and calls the library with that place
/// (`GraphFuzzerLibraryTypeBesidePaneDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue;
///   `outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds` expects every seed to pass but those whose window the draw says can’t be
///   built, which SafeDI has to refuse.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test judges all of the
///   floor’s seeds, and only a judged graph passes. Seeds 2, 4 and 10 fail on
///   the code before the fix, where the window stays `nil`.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolLibraryPlaceNothingCanFillTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerLibraryTypeBesidePaneDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryTypeBesidePaneDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryTypeBesidePaneDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryTypeBesidePaneDraw.probePaths(of: first) == GraphFuzzerLibraryTypeBesidePaneDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed:))
		let forms = GraphFuzzerLibraryTypeBesidePaneDraw.FormOfLamp.allCases
		for form in forms {
			#expect(draws.contains { $0.paneReadsLamp == form && $0.windowIsBuilt }, "pane that gets the lamp, \(form)")
			#expect(draws.contains { $0.roomReadsLamp == form && $0.windowIsBuilt }, "room that hands the lamp on, \(form)")
		}
		#expect(draws.contains { $0.roomReadsLamp == nil }, "room that doesn’t receive the lamp")
		for cabinet in GraphFuzzerLibraryTypeBesidePaneDraw.Cabinet.allCases {
			#expect(draws.count { $0.cabinet == cabinet && $0.windowIsBuilt } >= 5, "\(cabinet)")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.windowIsBuilt == isDrawn } >= 10, "window can be built \(isDrawn)")
			#expect(draws.count { $0.houseHoldsLampLazily == isDrawn } >= 10, "house holds the lamp lazily \(isDrawn)")
			#expect(draws.count { $0.hallStandsInLibrary == isDrawn } >= 10, "hall stands in a library \(isDrawn)")
			#expect(draws.count { $0.paneBuildsHallAgain == isDrawn && $0.windowIsBuilt } >= 5, "pane builds the hall again \(isDrawn)")
			#expect(draws.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Those whose window can’t be built have to be refused.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLibraryTypeBesidePaneDraw.graph(of: GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			let rejection = GraphFuzzerLibraryTypeBesidePaneDraw.rejection(of: GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed: seed))
			#expect(outcome == rejection.map(GraphFuzzerTemplateOracle.Outcome.rejected(causeLine:)) ?? .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherAnswer() async throws {
		let seeds = UInt64(0)..<3
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLibraryTypeBesidePaneDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "library type beside pane seed \(seed)",
				modules: GraphFuzzerLibraryTypeBesidePaneDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLibraryTypeBesidePaneDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another answer") },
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
