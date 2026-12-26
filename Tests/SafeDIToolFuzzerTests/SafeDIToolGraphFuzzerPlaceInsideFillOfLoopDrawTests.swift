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

/// The draw of a place inside a fill beneath a library’s loop (`GraphFuzzerPlaceInsideFillOfLoopDraw`), judged by whether
/// SafeDI accepts each app in both property orders, and by what the window of each round reads
/// (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerPlaceInsideFillOfLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceInsideFillOfLoopDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceInsideFillOfLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceInsideFillOfLoopDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceInsideFillOfLoopDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceInsideFillOfLoopDraw.probePaths(of: first, isReversed: false) == GraphFuzzerPlaceInsideFillOfLoopDraw.probePaths(of: second, isReversed: false), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceInsideFillOfLoopDraw.draw(seed:))
		#expect(Set(draws.map(\.passage)) == Set(GraphFuzzerPlaceInsideFillOfLoopDraw.Passage.allCases))
		#expect(Set(draws.map(\.otherBuilder)) == Set(GraphFuzzerPlaceInsideFillOfLoopDraw.OtherBuilder.allCases))
		#expect(Set(draws.map(\.typesAbovePlace)) == [0, 1, 2])
		#expect(Set(draws.map(\.builderIsSendable)) == [false, true])
		#expect(Set(draws.map(\.forwardsLamp)) == [false, true])
		#expect(Set(draws.map(\.makesBell)) == [false, true])
		// Each way the two readers receive the builder that Swift accepts.
		#expect(Set(draws.map { [$0.fillRequiresBuilder, $0.paneRequiresBuilder] }) == [[true, true], [true, false], [false, false]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_acceptsBothPropertyOrders_inTheFloorsSeeds() async throws {
		for graph in Self.floorGraphs {
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: graph)
			#expect(rejection == nil, "\(graph.name)")
		}
	}

	/// Judges the values of every app of the floor, in both property orders, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let graphs = Self.floorGraphs
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes.count == graphs.count)
		for (graph, outcome) in zip(graphs, outcomes) {
			#expect(outcome == .passed, "\(graph.name) fails: \(outcome)")
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor judges.
	private static let floorSeedCount: UInt64 = 40

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static var floorGraphs: [GraphFuzzerTemplateOracle.Graph] {
		(0..<floorSeedCount).map(GraphFuzzerPlaceInsideFillOfLoopDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerPlaceInsideFillOfLoopDraw.graph(of: draw, isReversed: $0) }
		}
	}
}
