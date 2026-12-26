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

/// The draw of a library type that is an actor and holds an open place (`GraphFuzzerLibraryActorDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…` and `knownIssues_…`: `outcomes_pass_inTheFloorsSeeds` expects SafeDI to accept every seed, and the
///   draw has no known issue.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLibraryActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.probePaths(of: first) == GraphFuzzerLibraryActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		for isActor in [false, true] {
			for place in [nil] + GraphFuzzerLibraryActorDraw.Place.allCases {
				#expect(draws.contains { $0.isActor == isActor && $0.place == place }, "\(isActor) \(String(describing: place))")
			}
		}
		let actors = draws.filter(\.isActor)
		for place in GraphFuzzerLibraryActorDraw.Place.allCases {
			for isBuiltByPage in [false, true] {
				#expect(actors.contains { $0.place == place && $0.isBuiltByPage == isBuiltByPage }, "\(place) \(isBuiltByPage)")
			}
		}
		for isHeldByPage in [false, true] {
			for isInPlace in [false, true] {
				#expect(actors.contains { $0.isBuiltByPage && $0.isHeldByPage == isHeldByPage && ($0.place != nil) == isInPlace }, "held by Page \(isHeldByPage), in a place \(isInPlace)")
			}
		}
		for again in [nil] + GraphFuzzerLibraryActorDraw.Again.allCases {
			for forwardsNote in [false, true] {
				#expect(actors.contains { $0.again == again && $0.forwardsNote == forwardsNote }, "\(String(describing: again)) \(forwardsNote)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLibraryActorDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "library actor seed \(draw.seed)",
				modules: GraphFuzzerLibraryActorDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLibraryActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80
}
