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

/// The draw of a library’s loop with several ways round, one of them through the fill of another library’s place
/// (`GraphFuzzerLibraryLoopThroughFillDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `isAccepted_accepts…` and `knownIssues_…`: `outcomes_pass_inTheFloorsSeeds` expects SafeDI to accept every seed it
///   judges, and the draw has no known issue.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLibraryLoopThroughFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in Self.floorSeeds {
			let first = GraphFuzzerLibraryLoopThroughFillDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryLoopThroughFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryLoopThroughFillDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryLoopThroughFillDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryLoopThroughFillDraw.probePaths(of: first) == GraphFuzzerLibraryLoopThroughFillDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.floorSeeds.map(GraphFuzzerLibraryLoopThroughFillDraw.draw(seed:))
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.boardReceivesTitle == isDrawn }, "Board receives a title \(isDrawn)")
			#expect(draws.contains { $0.page.declaresTitle == isDrawn }, "Page declares a title \(isDrawn)")
			#expect(draws.contains { $0.ring.contains(where: \.declaresTitle) == isDrawn }, "the ring declares a title \(isDrawn)")
		}
		for count in [2, 3] {
			#expect(draws.contains { $0.ring.count == count }, "a ring of \(count)")
		}
		func children(of node: GraphFuzzerLibraryLoopThroughFillDraw.Node) -> [GraphFuzzerLibraryLoopThroughFillDraw.Child] {
			node.members.compactMap { member in
				switch member {
				case let .child(child):
					child
				case .title, .mark:
					nil
				}
			}
		}
		for ways in [1, 2] {
			#expect(draws.contains { children(of: $0.page).count == ways }, "\(ways) ways back from Page")
			#expect(draws.contains { children(of: $0.home).count == ways }, "\(ways) entries")
			#expect(draws.contains { $0.ring.count { children(of: $0).contains { $0.target == .board } } == ways }, "\(ways) types with a Board")
		}
		for wrapper in GraphFuzzerLibraryLoopThroughFillDraw.Wrapper.allCases {
			#expect(draws.contains { $0.ring.contains { children(of: $0).contains { $0.target == .board && $0.wrapper == wrapper } } }, "Board behind \(wrapper)")
			#expect(draws.contains { children(of: $0.home).contains { $0.wrapper == wrapper } }, "entry behind \(wrapper)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = Self.floorSeeds.map(GraphFuzzerLibraryLoopThroughFillDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLibraryLoopThroughFillDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherTitle() async throws {
		let draws = Self.floorSeeds.prefix(3).map(GraphFuzzerLibraryLoopThroughFillDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "library loop through a fill seed \(draw.seed)",
				modules: GraphFuzzerLibraryLoopThroughFillDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLibraryLoopThroughFillDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another title: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// The seeds the floor’s batch judges, up to 60. SafeDI refuses seed 54: its place `mark` would read the value of the round
	/// before, since a type beneath a fill makes the `title` anew. `SafeDIToolLibraryLoopThroughFillTests` holds that error.
	private static let floorSeeds = (UInt64(0)..<60).filter { $0 != 54 }
}
