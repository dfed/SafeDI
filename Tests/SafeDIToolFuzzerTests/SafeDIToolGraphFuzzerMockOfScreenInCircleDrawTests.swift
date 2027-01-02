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

/// The draw of a library’s screen that leads back to itself and has its own mock
/// (`GraphFuzzerMockOfScreenInCircleDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: SafeDI builds each seed, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerMockOfScreenInCircleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerMockOfScreenInCircleDraw.draw(seed: seed)
			let second = GraphFuzzerMockOfScreenInCircleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerMockOfScreenInCircleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerMockOfScreenInCircleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerMockOfScreenInCircleDraw.probePath(of: first) == GraphFuzzerMockOfScreenInCircleDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		typealias Fixture = GraphFuzzerMockOfScreenInCircleDraw
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Fixture.draw(seed:))
		for place in Fixture.Place.allCases {
			#expect(draws.contains { $0.place == place && $0.declaresPlaceNamedAsItsBuilder }, "\(place), named as its builder")
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.place == place && $0.mockIsPublic == isDrawn }, "\(place), public mock \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.screenDeclaresPlaceFirst == isDrawn }, "\(place), place first \(isDrawn)")
				#expect(place == .lazyValue && isDrawn || draws.contains { $0.place == place && $0.hasRow == isDrawn }, "\(place), row \(isDrawn)")
				#expect(place.isOfClass && isDrawn || draws.contains { $0.place == place && $0.screenIsInApp == isDrawn }, "\(place), in the app \(isDrawn)")
			}
		}
		for label in Fixture.Label.allCases {
			for circle in Fixture.Circle.allCases {
				#expect(draws.contains { $0.label == label && $0.circle == circle }, "\(label), \(circle)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.doorHasPlace == isDrawn && $0.circle == .throughDoor && $0.declaresPlaceNamedAsItsBuilder }, "place on the door \(isDrawn)")
			#expect(draws.contains { $0.circleIsSendable == isDrawn && $0.declaresPlaceNamedAsItsBuilder }, "sendable circle \(isDrawn)")
			#expect(draws.contains { $0.screenDeclaresRowLast == isDrawn && $0.hasRow && $0.declaresPlaceNamedAsItsBuilder }, "row last \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration && $0.declaresPlaceNamedAsItsBuilder }, "\(integration)")
		}
		for place in Fixture.Place.allCases {
			#expect(draws.contains { $0.place == place && $0.declaresPlaceAgainInCorner }, "\(place), declared again in the corner")
		}
		for label in Fixture.Label.allCases {
			#expect(draws.contains { $0.label == label && $0.declaresPlaceAgainInCorner }, "\(label), declared again in the corner")
		}
		#expect(draws.contains { $0.hasCorner && $0.mockIsPublic }, "a corner beneath a public mock")
		// The two shapes whose mock declared a name twice, which Swift refused, each without the other.
		#expect(draws.count { $0.declaresPlaceNamedAsItsBuilder && !$0.hasCorner } >= 20)
		#expect(draws.count { $0.declaresPlaceAgainInCorner && !$0.declaresPlaceNamedAsItsBuilder } >= 10)
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockOfScreenInCircleDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerMockOfScreenInCircleDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = (UInt64(0)..<20).map(GraphFuzzerMockOfScreenInCircleDraw.draw(seed:)).filter { !$0.declaresPlaceNamedAsItsBuilder && !$0.declaresPlaceAgainInCorner }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = GraphFuzzerMockOfScreenInCircleDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "mock of a screen in a circle, seed \(draw.seed)",
				modules: GraphFuzzerMockOfScreenInCircleDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "another")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 200
}
