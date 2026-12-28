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

import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library type’s loop on which some types have to build a property before those declared above it
/// (`GraphFuzzerPropertyBuiltFirstDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor’s seeds to pass, and only a judged graph passes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graphs: `SafeDIToolLibraryPropertiesBuiltFirstTests` compares them with the same types as one module.
struct SafeDIToolGraphFuzzerPropertyBuiltFirstDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPropertyBuiltFirstDraw.draw(seed: seed)
			let second = GraphFuzzerPropertyBuiltFirstDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPropertyBuiltFirstDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPropertyBuiltFirstDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPropertyBuiltFirstDraw.probePaths(of: first) == GraphFuzzerPropertyBuiltFirstDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPropertyBuiltFirstDraw.draw(seed:))
		for cellars in 0...2 {
			#expect(draws.count { $0.cellars == cellars } >= 10, "\(cellars) cellars")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.makesFlags == isDrawn } >= 10, "makes flags \(isDrawn)")
			#expect(draws.count { $0.poleHoldsPorch == isDrawn } >= 10, "pole holds a porch \(isDrawn)")
			#expect(draws.count { $0.roomHoldsWindow == isDrawn } >= 10, "room holds a window \(isDrawn)")
			#expect(draws.count { $0.declaresTheWayLater == isDrawn } >= 10, "declares the way later \(isDrawn)")
			#expect(draws.count { $0.poleHoldsCloset == isDrawn } >= 10, "pole holds a closet \(isDrawn)")
		}
		for shade in GraphFuzzerPropertyBuiltFirstDraw.Shade.allCases {
			#expect(draws.count { $0.shade == shade } >= 5, "shade \(shade)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerPropertyBuiltFirstDraw.graph(of: GraphFuzzerPropertyBuiltFirstDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// Each shape stands in ten graphs at least.
	private static let floorSeedCount: UInt64 = 60
}
