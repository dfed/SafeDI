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

/// The draw of a library type that enters a dependency cycle in several ways (`GraphFuzzerLibraryCycleEntriesDraw`), judged by
/// which value each round’s place holds (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   SafeDI to accept every seed in both property orders, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. The suite names no seed that fails without the repair.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLibraryCycleEntriesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryCycleEntriesDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryCycleEntriesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryCycleEntriesDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryCycleEntriesDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryCycleEntriesDraw.draw(seed:))
		for entry in GraphFuzzerLibraryCycleEntriesDraw.Entry.allCases {
			#expect(draws.contains { $0.entries.first == entry }, "\(entry) first")
			#expect(draws.contains { $0.entries.last == entry }, "\(entry) last")
		}
		for lampHeld in GraphFuzzerLibraryCycleEntriesDraw.LampHeld.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.lampHeld == lampHeld && $0.nextIsSendable == isDrawn }, "\(lampHeld), Sendable around the cycle \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.shadeReceivesNote == isDrawn }, "a value of the cycle \(isDrawn)")
			#expect(draws.contains { $0.hasStair == isDrawn }, "three types \(isDrawn)")
			#expect(draws.count { $0.shadeReceivesNote && $0.shadeReadsOnlyIfAvailable == isDrawn } >= 5, "a value of the cycle read only if available \(isDrawn)")
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator. Where the types
	/// behind a `Sendable` entry are handed the plain builder of the app’s type, seeds 11, 31 and 42 don’t compile as drawn, nor
	/// seeds 4, 18, 26 and 40 in reverse.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryCycleEntriesDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerLibraryCycleEntriesDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 49
}
