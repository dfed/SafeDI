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

/// The draw of a place that several ways lead to, which bind the labels its fill reads differently
/// (`GraphFuzzerPlaceOverSeveralWaysDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. No seed finds a fact of a further way lost, as the draw says.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerPlaceOverSeveralWaysDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceOverSeveralWaysDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceOverSeveralWaysDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceOverSeveralWaysDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceOverSeveralWaysDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceOverSeveralWaysDraw.probePaths(of: first) == GraphFuzzerPlaceOverSeveralWaysDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceOverSeveralWaysDraw.draw(seed:))
		for wayCount in [2, 3] {
			#expect(draws.contains { $0.ways.count == wayCount }, "\(wayCount) ways")
		}
		for firstUser in GraphFuzzerPlaceOverSeveralWaysDraw.Way.User.allCases {
			for secondUser in GraphFuzzerPlaceOverSeveralWaysDraw.Way.User.allCases {
				#expect(draws.contains { $0.ways[0].user == firstUser && $0.ways[1].user == secondUser }, "\(firstUser) then \(secondUser)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.ways[0].buildsTheme == isDrawn && $0.ways[1].buildsTheme != isDrawn }, "theme \(isDrawn)")
			#expect(draws.contains { $0.ways.contains { $0.bindsBeforePanel == isDrawn && $0.user != .ofTheTypeAbove } }, "bound first \(isDrawn)")
			#expect(draws.contains { $0.homeBindsBeforeScreens == isDrawn }, "home binds first \(isDrawn)")
			#expect(draws.contains { $0.homeForwardsUser == isDrawn && $0.readIsOnlyIfAvailable && $0.ways.contains { $0.user == .ofTheTypeAbove } }, "home forwards \(isDrawn)")
			#expect(draws.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
			#expect(draws.contains { $0.panelIsInLoop == isDrawn }, "loop \(isDrawn)")
			#expect(draws.contains { $0.readerIsInMiddle == isDrawn }, "reader in the middle \(isDrawn)")
		}
		for wrapper in GraphFuzzerPlaceOverSeveralWaysDraw.Wrapper.allCases {
			#expect(draws.contains { $0.ways.contains { $0.wrapper == wrapper } }, "screen \(wrapper)")
			#expect(draws.contains { $0.ways.contains { $0.panelWrapper == wrapper } }, "panel \(wrapper)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Each reads the values of its own way.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerPlaceOverSeveralWaysDraw.graph(of: GraphFuzzerPlaceOverSeveralWaysDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.seedsGivenOtherValues.map { seed in
			let draw = GraphFuzzerPlaceOverSeveralWaysDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "place over several ways seed \(seed)",
				modules: GraphFuzzerPlaceOverSeveralWaysDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceOverSeveralWaysDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (seed, outcome) in zip(Self.seedsGivenOtherValues, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// The seeds whose probes are given values they do not read.
	private static let seedsGivenOtherValues: [UInt64] = [0, 1, 2]
}
