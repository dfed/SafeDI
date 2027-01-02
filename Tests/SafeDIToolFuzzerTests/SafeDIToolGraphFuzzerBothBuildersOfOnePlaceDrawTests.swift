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

/// The draw of a library type that code people write hands a plain and a `@Sendable` builder for one place
/// (`GraphFuzzerBothBuildersOfOnePlaceDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…` and `knownIssues_…`: `outcomes_pass_inTheFloorsSeeds` expects SafeDI to accept every seed, and the
///   draw has no known issue.
/// - `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`:
///   `outcomes_pass_inTheFloorsSeeds` expects every seed of the floor to pass, so each one is judged, and no list of seeds that
///   find a fault again stands apart from the floor.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…`,
///   `outcomes_sayValuesWereNotJudged…` and `isJudged_isFalse…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerBothBuildersOfOnePlaceDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerBothBuildersOfOnePlaceDraw.draw(seed: seed)
			let second = GraphFuzzerBothBuildersOfOnePlaceDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerBothBuildersOfOnePlaceDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerBothBuildersOfOnePlaceDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerBothBuildersOfOnePlaceDraw.probePaths(of: first) == GraphFuzzerBothBuildersOfOnePlaceDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBothBuildersOfOnePlaceDraw.draw(seed:))
		for count in 2...4 {
			#expect(draws.contains { $0.ring.count == count }, "\(count) types")
		}
		for count in 2...4 {
			#expect(draws.contains { $0.entries.count == count }, "\(count) properties of the library type")
		}
		#expect(draws.contains { $0.ring.joined().contains { $0.label == "jump" } })
		for wrapper in GraphFuzzerBothBuildersOfOnePlaceDraw.Wrapper.allCases {
			#expect(draws.contains { $0.ring.joined().contains { $0.target != nil && $0.wrapper == wrapper } }, "ring \(wrapper)")
			// A `Sendable` wrapper right at `House` or at the lamp makes the function around it `@Sendable` without a loop's help.
			guard wrapper != .sendableInstantiator else { continue }
			#expect(draws.contains { $0.entries.contains { $0.wrapper == wrapper } }, "entry \(wrapper)")
			#expect(draws.contains { $0.ring.joined().contains { $0.target == nil && $0.wrapper == wrapper } }, "lamp \(wrapper)")
		}
		let ways = draws.map(GraphFuzzerBothBuildersOfOnePlaceDraw.waysToLamps(of:))
		#expect(ways.count { Set($0.map(\.crossesSendableWrapper)).count == 2 } >= 20)
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBothBuildersOfOnePlaceDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerBothBuildersOfOnePlaceDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerBothBuildersOfOnePlaceDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "both builders of one place seed \(draw.seed)",
				modules: GraphFuzzerBothBuildersOfOnePlaceDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerBothBuildersOfOnePlaceDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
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
	private static let floorSeedCount: UInt64 = 60
}
