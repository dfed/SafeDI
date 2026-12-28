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

/// The draw of a place beside a library type that its declaring type builds again, whose fill receives that library type
/// (`GraphFuzzerPlaceReadsNeighborDraw`), judged by which value each fill holds (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerPlaceReadsNeighborDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceReadsNeighborDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceReadsNeighborDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceReadsNeighborDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceReadsNeighborDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceReadsNeighborDraw.draw(seed:))
		for value in GraphFuzzerPlaceReadsNeighborDraw.Value.allCases {
			for place in GraphFuzzerPlaceReadsNeighborDraw.Place.allCases {
				#expect(draws.contains { $0.value == value && $0.place == place }, "\(value) at \(place)")
			}
			for isMock in [false, true] {
				#expect(draws.contains { $0.value == value && $0.isMock == isMock }, "\(value), a mock \(isMock)")
			}
		}
		for entry in GraphFuzzerPlaceReadsNeighborDraw.Entry.allCases {
			for isMock in [false, true] {
				#expect(draws.contains { $0.entry == entry && $0.isMock == isMock }, "\(entry), a mock \(isMock)")
			}
		}
		for between in GraphFuzzerPlaceReadsNeighborDraw.Between.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.between == between && $0.isMock == isDrawn }, "\(between), a mock \(isDrawn)")
				#expect(draws.contains { $0.between == between && $0.hasFrame == isDrawn }, "\(between), two places \(isDrawn)")
				#expect(draws.contains { $0.between == between && $0.readsSuite == isDrawn }, "\(between), a suite \(isDrawn)")
			}
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceReadsNeighborDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerPlaceReadsNeighborDraw.graph(of: draw, isReversed: $0) }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 72
}
