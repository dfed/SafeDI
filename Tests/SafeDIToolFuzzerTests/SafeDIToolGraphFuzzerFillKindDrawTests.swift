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

/// The draw of what kind of type fills a library’s place and reads the value beside it (`GraphFuzzerFillKindDraw`), judged by
/// which value each fill holds (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerFillKindDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in 0..<Self.floorSeedCount {
			let first = GraphFuzzerFillKindDraw.draw(seed: seed)
			let second = GraphFuzzerFillKindDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillKindDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerFillKindDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (0..<Self.floorSeedCount).map(GraphFuzzerFillKindDraw.draw(seed:))
		for fill in GraphFuzzerFillKindDraw.Fill.allCases {
			for placeIsBuilder in [false, true] {
				for clipHasPlace in [false, true] {
					for isMock in [false, true] {
						#expect(draws.contains { $0.fill == fill && $0.placeIsBuilder == placeIsBuilder && $0.clipHasPlace == clipHasPlace && $0.isMock == isMock }, "\(fill), a builder \(placeIsBuilder), a place of the clip’s \(clipHasPlace), a mock \(isMock)")
					}
				}
			}
		}
		for value in GraphFuzzerFillKindDraw.Value.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.value == value && $0.isMock == isDrawn }, "\(value), a mock \(isDrawn)")
				#expect(draws.contains { $0.value == value && $0.forwardsTitle == isDrawn }, "\(value), a forwarded title \(isDrawn)")
			}
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (0..<Self.floorSeedCount).map(GraphFuzzerFillKindDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerFillKindDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges: every combination of the draw’s first four axes, twice.
	private static let floorSeedCount = 2 * GraphFuzzerFillKindDraw.cellCount
}
