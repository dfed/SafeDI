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

/// The draw of a library’s plain loop builder beside places that its own and the app’s types fill
/// (`GraphFuzzerLoopBuilderBesideLibraryTypeDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: none has a known issue, `isBuilt` says of each seed whether SafeDI
///   accepts it, and `outcomes_pass_…` judges all that it accepts.
struct SafeDIToolGraphFuzzerLoopBuilderBesideLibraryTypeDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopBuilderBesideLibraryTypeDraw.draw(seed: seed)
			let second = GraphFuzzerLoopBuilderBesideLibraryTypeDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopBuilderBesideLibraryTypeDraw.modules(of: first, form: .libraries).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopBuilderBesideLibraryTypeDraw.modules(of: second, form: .libraries).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopBuilderBesideLibraryTypeDraw.probePaths(of: first, form: .libraries) == GraphFuzzerLoopBuilderBesideLibraryTypeDraw.probePaths(of: second, form: .libraries), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.floorDraws
		for read in GraphFuzzerLoopBuilderBesideLibraryTypeDraw.Read.allCases {
			let draws = draws.filter { $0.read == read }
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.declaresPorchFirst == isDrawn }, "porch first \(isDrawn), \(read)")
				#expect(draws.contains { $0.shadeReadsOnlyIfAvailable == isDrawn }, "the shade reads \(isDrawn), \(read)")
				#expect(draws.contains { $0.windowIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn), \(read)")
				#expect(draws.contains { ($0.porch == nil) == isDrawn }, "no porch \(isDrawn), \(read)")
			}
			for made in GraphFuzzerLoopBuilderBesideLibraryTypeDraw.MadeAtPlace.allCases {
				#expect(draws.contains { $0.porch != nil && $0.wallOfPorch == made }, "wall of the porch \(made), \(read)")
				#expect(draws.contains { $0.wallOfHall == made }, "wall of the hall \(made), \(read)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "\(integration), \(read)")
			}
		}
		for porch in GraphFuzzerLoopBuilderBesideLibraryTypeDraw.HeldPorch.allCases {
			#expect(draws.contains { $0.porch == porch }, "\(porch)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheAppsThatCannotGetTheBuilder() async throws {
		for draw in Self.floorDraws {
			for isReversed in [false, true] {
				let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerLoopBuilderBesideLibraryTypeDraw.graph(of: draw, form: isReversed ? .librariesReversed : .libraries))
				#expect(isAccepted == GraphFuzzerLoopBuilderBesideLibraryTypeDraw.isBuilt(draw, isReversed: isReversed), "Seed \(draw.seed)\(isReversed ? " reversed" : "")")
			}
		}
	}

	/// Judges each app of the floor that SafeDI builds, in both property orders, beside the same types in one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: GraphFuzzerLoopBuilderBesideLibraryTypeDraw.Form.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeedsThatSafeDIBuilds(form: GraphFuzzerLoopBuilderBesideLibraryTypeDraw.Form) async throws {
		let graphs = Self.floorDraws
			.filter { GraphFuzzerLoopBuilderBesideLibraryTypeDraw.isBuilt($0, isReversed: form == .librariesReversed) }
			.map { GraphFuzzerLoopBuilderBesideLibraryTypeDraw.graph(of: $0, form: form) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 64

	private static let floorDraws = (UInt64(0)..<floorSeedCount).map(GraphFuzzerLoopBuilderBesideLibraryTypeDraw.draw(seed:))
}
