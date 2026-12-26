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

/// The draw of a library type that is an actor and builds itself again (`GraphFuzzerLibraryActorDraw`), judged by whether SafeDI
/// accepts each app in both property orders, and by what the type in the place reads in each of three rounds
/// (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerLibraryActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.modules(of: first, isReversed: false).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryActorDraw.modules(of: second, isReversed: false).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.probePaths(of: first, isReversed: false) == GraphFuzzerLibraryActorDraw.probePaths(of: second, isReversed: false), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		// Each way back to the actor with the place on each type that it leads through.
		#expect(draws.contains { $0.way == .directly })
		for way in [GraphFuzzerLibraryActorDraw.Way.throughHeldPage, .throughBuiltPage] {
			#expect(Set(draws.filter { $0.way == way }.map(\.placeIsOnPage)) == [false, true], "\(way)")
		}
		#expect(Set(draws.map(\.placeIsOnlyIfAvailable)) == [false, true])
		#expect(Set(draws.map(\.userIsReadOnlyIfAvailable)) == [false, true])
		#expect(Set(draws.map(\.lampIsRead)) == [false, true])
		#expect(Set(draws.map(\.builderIsSendable)) == [false, true])
		#expect(Set(draws.map(\.userIsSendableByExtension)) == [false, true])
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
		(0..<floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:)).flatMap { draw in
			[false, true].map { GraphFuzzerLibraryActorDraw.graph(of: draw, isReversed: $0) }
		}
	}
}
