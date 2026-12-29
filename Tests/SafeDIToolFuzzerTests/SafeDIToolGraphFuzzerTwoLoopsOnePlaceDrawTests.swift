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

/// The draw of a library whose two dependency cycles share one place (`GraphFuzzerTwoLoopsOnePlaceDraw`), judged by which value
/// each round’s place holds (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerTwoLoopsOnePlaceDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTwoLoopsOnePlaceDraw.draw(seed: seed)
			let second = GraphFuzzerTwoLoopsOnePlaceDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTwoLoopsOnePlaceDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerTwoLoopsOnePlaceDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTwoLoopsOnePlaceDraw.draw(seed:))
		for isDrawn in [false, true] {
			for isOnlyIfAvailable in [false, true] {
				#expect(draws.contains { $0.hallClosesSendably && $0.deskClosesSendably && $0.shelfHoldsShade == isDrawn && $0.shadeIsOnlyIfAvailable == isOnlyIfAvailable }, "Two `Sendable` cycles, a place of the shelf’s \(isDrawn), only if available \(isOnlyIfAvailable)")
			}
			#expect(draws.contains { $0.hallClosesSendably != isDrawn && $0.deskClosesSendably }, "a plain cycle of the hall \(isDrawn)")
			#expect(draws.contains { $0.deskClosesSendably != isDrawn && $0.hallClosesSendably }, "a plain cycle of the desk \(isDrawn)")
			#expect(draws.contains { $0.hallIsInInstantiator == isDrawn }, "the hall in an instantiator \(isDrawn)")
			#expect(draws.contains { $0.hasStair == isDrawn }, "a stair \(isDrawn)")
			#expect(draws.contains { $0.hasRoom == isDrawn }, "a room \(isDrawn)")
			#expect(draws.contains { $0.hasDrawer == isDrawn }, "a drawer \(isDrawn)")
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTwoLoopsOnePlaceDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerTwoLoopsOnePlaceDraw.graph(of: draw, isReversed: $0) }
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
