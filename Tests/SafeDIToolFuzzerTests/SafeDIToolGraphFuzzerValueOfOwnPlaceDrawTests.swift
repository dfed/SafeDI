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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The draw of library loops in which a screen brings a value for its own place (`GraphFuzzerValueOfOwnPlaceDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without, since the template's oracle judges the draw, and the suite's own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds`
///   expects each seed to pass, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor's seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerValueOfOwnPlaceDrawTests {
	typealias Drawing = GraphFuzzerValueOfOwnPlaceDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePaths(of: first) == Drawing.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		for mocks in Drawing.Mocks.allCases {
			for forwardsItem in [false, true] {
				#expect(draws.contains { $0.mocks == mocks && $0.forwardsItem == forwardsItem }, "mocks of \(mocks), forwarded \(forwardsItem)")
			}
		}
		let axes: [(name: String, isDrawn: (Drawing.Draw) -> Bool)] = [
			("forwardsItem", \.forwardsItem),
			("badgeTakesOnlyIfAvailable", \.badgeTakesOnlyIfAvailable),
			("leadsBackThroughCart", \.leadsBackThroughCart),
			("listOpensCart", \.listOpensCart),
			("cartReceivesItem", \.cartReceivesItem),
			("profileReceivesItem", \.profileReceivesItem),
			("rootMakesItem", \.rootMakesItem),
			("profileHasEmptyPlace", \.profileHasEmptyPlace),
			("opensDetailBySendableBuilder", \.opensDetailBySendableBuilder),
			("reversesDeclarations", \.reversesDeclarations),
		]
		for axis in axes {
			for isDrawn in [false, true] {
				#expect(draws.contains { axis.isDrawn($0) == isDrawn }, "\(axis.name) \(isDrawn)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each `BadgeView` holds the item of its `Detail`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probes expect what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "value of own place seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: Drawing.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by probes that expect other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges. Seeds 10, 17, 47 and 50 fail where a level requires the item that only `Detail` brings.
	private static let floorSeedCount: UInt64 = 60
}
