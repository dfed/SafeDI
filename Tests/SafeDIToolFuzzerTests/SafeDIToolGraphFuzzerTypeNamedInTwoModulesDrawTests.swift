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

/// The draw of a value whose type's name two modules have (`GraphFuzzerTypeNamedInTwoModulesDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   SafeDI to accept every seed, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. Without either repair, most seeds don't compile.
/// - `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerTypeNamedInTwoModulesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTypeNamedInTwoModulesDraw.draw(seed: seed)
			let second = GraphFuzzerTypeNamedInTwoModulesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTypeNamedInTwoModulesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerTypeNamedInTwoModulesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerTypeNamedInTwoModulesDraw.probePaths(of: first) == GraphFuzzerTypeNamedInTwoModulesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeNamedInTwoModulesDraw.draw(seed:))
		for standing in GraphFuzzerTypeNamedInTwoModulesDraw.Standing.allCases {
			for areActors in [false, true] {
				for holding in GraphFuzzerTypeNamedInTwoModulesDraw.Holding.allCases {
					#expect(draws.contains { $0.standing == standing && $0.isLampActor == areActors && $0.lampHolding == holding }, "\(standing), lamp an actor \(areActors), held as \(holding)")
					#expect(draws.contains { $0.standing == standing && $0.areRoomsActors == areActors && $0.lampHolding == holding }, "\(standing), rooms actors \(areActors), lamp held as \(holding)")
					#expect(draws.contains { $0.hasNamesake && $0.standing == standing && $0.areRoomsActors == areActors && $0.doorHolding == holding }, "\(standing), rooms actors \(areActors), door held as \(holding)")
				}
			}
			for opener in GraphFuzzerTypeNamedInTwoModulesDraw.Opener.allCases {
				for integration in MultiModuleIntegration.allCases {
					// SafeDI wrote an app here that doesn’t compile where a library’s actor opens the door, given module info files, for a
					// lamp in the extension.
					#expect(draws.contains { $0.hasNamesake && $0.standing == standing && $0.opener == opener && $0.integration == integration }, "\(standing), door opened by \(opener), \(integration)")
				}
			}
			for secondRoom in GraphFuzzerTypeNamedInTwoModulesDraw.SecondRoom.allCases {
				for integration in MultiModuleIntegration.allCases {
					#expect(draws.contains { $0.hasNamesake && $0.standing == standing && $0.integration == integration && $0.secondRoom == secondRoom }, "\(standing), \(integration), \(secondRoom)")
				}
				for isReadBeneathFill in [false, true] {
					#expect(draws.contains { $0.hasNamesake && $0.standing == standing && $0.secondRoom == secondRoom && $0.isReadBeneathFill == isReadBeneathFill }, "\(standing), \(secondRoom), read beneath the fill \(isReadBeneathFill)")
				}
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeNamedInTwoModulesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerTypeNamedInTwoModulesDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerTypeNamedInTwoModulesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "type named in two modules seed \(draw.seed)",
				modules: GraphFuzzerTypeNamedInTwoModulesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerTypeNamedInTwoModulesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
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
	private static let floorSeedCount: UInt64 = 200
}
