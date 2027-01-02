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

/// The draw of a library’s loop whose builder a fill reads (`GraphFuzzerLoopBuilderReadByFillDraw`), judged by which readers
/// hold the builder in each round (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: this draw leaves out the one shape that fails today (its
///   “Cells not drawn”), so every outcome has to pass.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI
///   accepts every seed of the floor, and `outcomes_pass_inTheFloorsSeeds` judges them all in both property orders.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolLibraryLoopBuilderReadByFillTests` compile it and compare what it builds.
struct SafeDIToolGraphFuzzerLoopBuilderReadByFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in Self.seeds {
			let first = GraphFuzzerLoopBuilderReadByFillDraw.draw(seed: seed)
			let second = GraphFuzzerLoopBuilderReadByFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopBuilderReadByFillDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopBuilderReadByFillDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.seeds.map(GraphFuzzerLoopBuilderReadByFillDraw.draw(seed:))
		for read in GraphFuzzerLoopBuilderReadByFillDraw.Read.allCases {
			#expect(draws.contains { $0.fillRead == read }, "fill \(read)")
			#expect(draws.contains { $0.editorRead == read }, "editor \(read)")
			#expect(draws.contains { $0.loaderRead == read }, "loader \(read)")
			#expect(draws.contains { $0.detectorRead == read }, "second fill \(read)")
		}
		// The seeds whose second fill reads the builder where `Editor`, which holds its place, doesn’t.
		let drawsOfSecondFillAlone = draws.filter { $0.detectorRead != nil && $0.editorHoldsDetecting && $0.editorRead == nil }
		#expect(drawsOfSecondFillAlone.map(\.seed) == [11, 13, 15, 18, 21, 25, 34, 60, 120, 140, 345])
		#expect(drawsOfSecondFillAlone.filter { $0.detectorRead == .required }.map(\.seed) == [18, 60, 120, 140, 345])
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.loaderIsBuiltByInstantiator == isDrawn }, "instantiator \(isDrawn)")
			#expect(draws.contains { $0.editorHoldsDetecting == isDrawn }, "second place on `Editor` \(isDrawn)")
			// The shape of the fault: the fill is the one reader, only if available, with the label declared above or not.
			#expect(draws.contains { $0.fillRead == .onlyIfAvailable && $0.editorRead == nil && $0.loaderRead == nil && $0.mixerDeclaresBuilder == isDrawn }, "declared above \(isDrawn)")
		}
		// The seeds that draw the fault itself: nothing but the fill reads the builder.
		#expect(draws.filter { $0.fillRead == .onlyIfAvailable && $0.editorRead == nil && $0.loaderRead == nil && $0.detectorRead == nil && !$0.mixerDeclaresBuilder }.map(\.seed) == [2, 5, 19, 22, 31])
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = Self.seeds.map(GraphFuzzerLoopBuilderReadByFillDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerLoopBuilderReadByFillDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// The first 40 seeds, and the next four whose second fill alone requires the builder, which the 40 draw once: five such
	/// seeds are ten apps in both property orders.
	private static let seeds = Array(UInt64(0)..<40) + [60, 120, 140, 345]
}
