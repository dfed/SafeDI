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

/// The draw of a builder held beside a library’s place (`GraphFuzzerBuilderBesidePlaceDraw`), judged by whether the builder
/// keeps the value of the place’s fill alive, and by whose value each fill holds (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerBuilderBesidePlaceDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerBuilderBesidePlaceDraw.draw(seed: seed)
			let second = GraphFuzzerBuilderBesidePlaceDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerBuilderBesidePlaceDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerBuilderBesidePlaceDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBuilderBesidePlaceDraw.draw(seed:))
		for holder in GraphFuzzerBuilderBesidePlaceDraw.Holder.allCases {
			for built in GraphFuzzerBuilderBesidePlaceDraw.Built.allCases {
				#expect(draws.contains { $0.holder == holder && $0.built == built }, "\(holder) \(built)")
			}
			for wrapper in GraphFuzzerBuilderBesidePlaceDraw.Wrapper.allCases {
				#expect(draws.contains { $0.holder == holder && $0.wrapper == wrapper }, "\(holder) \(wrapper)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.rowForwardsToken == isDrawn }, "a token of its own \(isDrawn)")
			#expect(draws.contains { $0.rowReadsToken == isDrawn }, "a place beneath the builder \(isDrawn)")
			for holder in GraphFuzzerBuilderBesidePlaceDraw.Holder.allCases {
				#expect(draws.count { $0.holder == holder && $0.gadgetReadsOnlyIfAvailable == isDrawn } >= 5, "\(holder), a fill that reads only if available \(isDrawn)")
			}
		}
		// The fault of a value kept alive: a plain builder, and the same place beneath it that reads another token.
		#expect(draws.contains { $0.holder != .libraryType && $0.wrapper == .instantiator && $0.rowForwardsToken && $0.rowReadsToken })
		// The fault of code Swift 6 refuses: a `Sendable` builder, in an app whose types aren’t `Sendable`, of a type built again.
		#expect(draws.contains { $0.built == .libraryTypeBuiltAgain && $0.wrapper == .sendableInstantiator })
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBuilderBesidePlaceDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerBuilderBesidePlaceDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 52
}
