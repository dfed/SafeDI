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

/// The draw of properties built only if available whose types no `@Instantiable` type can fulfill, in an app with a library
/// type (`GraphFuzzerUnbuildableSpellingDraw`), judged by each such property being `nil` (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   SafeDI to accept every seed in both property orders, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. The seeds that fail without the repair are among them: before SafeDI
///   passed `nil` for an array only if available, it refused `Library` of each of the seeds 0 to 5.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerUnbuildableSpellingDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerUnbuildableSpellingDraw.draw(seed: seed)
			let second = GraphFuzzerUnbuildableSpellingDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerUnbuildableSpellingDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerUnbuildableSpellingDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnbuildableSpellingDraw.draw(seed:))
		let extras = draws.flatMap(\.builtExtras)
		for spelling in GraphFuzzerUnbuildableSpellingDraw.spellings(prefix: "").indices {
			#expect(extras.contains { $0.spelling == spelling }, "spelling \(spelling)")
		}
		for holder in GraphFuzzerUnbuildableSpellingDraw.Holder.allCases {
			for position in 0...2 {
				#expect(extras.contains { $0.holder == holder && $0.position == position }, "\(holder), position \(position)")
			}
		}
		for loop in GraphFuzzerUnbuildableSpellingDraw.Loop.allCases {
			#expect(draws.contains { $0.loop == loop && $0.forwarded != nil && $0.received != nil }, "loop \(loop) beneath a forwarded value")
			for isReceived in [false, true] {
				#expect(draws.contains { draw in draw.loop == loop && (draw.received != nil) == isReceived && draw.extras.contains { $0.holder == .shelf } }, "loop \(loop), received \(isReceived)")
			}
		}
	}

	/// Judges every app of the floor, in both property orders, in one batch of the comparator. Where a library’s module forgets
	/// a property that no type can fulfill, no app that has one compiles, unless a type above forwards a value of its label, which
	/// then reaches the property.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnbuildableSpellingDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerUnbuildableSpellingDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 40
}
