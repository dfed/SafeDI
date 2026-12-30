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

/// The draw of a library’s loop whose lamp is read behind a `Sendable` builder, with a way back through the fill of another
/// library’s place (`GraphFuzzerLampBehindSendableDoorDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_passButForRefusedSeeds_inTheFloorsSeeds` judges every seed
///   of the floor, and names those that SafeDI refuses.
struct SafeDIToolGraphFuzzerLampBehindSendableDoorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLampBehindSendableDoorDraw.draw(seed: seed)
			let second = GraphFuzzerLampBehindSendableDoorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLampBehindSendableDoorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLampBehindSendableDoorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLampBehindSendableDoorDraw.probePaths(of: first) == GraphFuzzerLampBehindSendableDoorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLampBehindSendableDoorDraw.draw(seed: $0) }
		// The code didn’t compile where the fill leads back to `Attic` and the pane requires the lamp, so each other choice is
		// drawn beside both.
		for leadsBackToAttic in [false, true] {
			for paneRequiresLamp in [false, true] {
				let draws = draws.filter { $0.leadsBackToAttic == leadsBackToAttic && $0.paneRequiresLamp == paneRequiresLamp }
				let shape = "back to Attic \(leadsBackToAttic), lamp required \(paneRequiresLamp)"
				for isDrawn in [false, true] {
					#expect(draws.contains { $0.opensHallAsSendable == isDrawn }, "Sendable hall \(isDrawn), \(shape)")
					#expect(draws.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn), \(shape)")
				}
				for hold in GraphFuzzerLampBehindSendableDoorDraw.Hold.allCases {
					#expect(draws.contains { $0.porch == hold }, "porch \(hold), \(shape)")
				}
				for hold in GraphFuzzerLampBehindSendableDoorDraw.Hold.opened {
					#expect(draws.contains { $0.nextRoom == hold }, "room \(hold), \(shape)")
					#expect(draws.contains { $0.wayBack == hold }, "way back \(hold), \(shape)")
				}
				for integration in MultiModuleIntegration.allCases {
					#expect(draws.contains { $0.integration == integration }, "\(integration), \(shape)")
				}
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Those that `refusedSeeds` names have to be refused, so
	/// that a cure turns its seed red as well.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passButForRefusedSeeds_inTheFloorsSeeds() async throws {
		for (seed, outcome) in try await Self.outcomesOfTheFloorsSeeds(as: .production) {
			let isRefused = if case .rejected = outcome {
				true
			} else {
				false
			}
			#expect(outcome == .passed || isRefused, "Seed \(seed) fails: \(outcome)")
			#expect(isRefused == Self.refusedSeeds.contains(seed), "Seed \(seed): \(outcome)")
		}
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		for (seed, outcome) in try await Self.outcomesOfTheFloorsSeeds(as: .oneModule) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let seeds = UInt64(0)..<5
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLampBehindSendableDoorDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "lamp behind a Sendable door seed \(seed)",
				modules: GraphFuzzerLampBehindSendableDoorDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLampBehindSendableDoorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none of 4") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60

	/// The seeds that SafeDI refuses, as release 2.4.6 refuses every seed: the fill leads back to `Room`, `Hall` opens its own
	/// `Room` with an instantiator, and the pane reads the lamp of a `Hall` that stands outside the `@Sendable` function which
	/// builds the pane.
	private static let refusedSeeds: Set<UInt64> = [9, 14, 26, 28, 51]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func outcomesOfTheFloorsSeeds(as tree: GraphFuzzerLampBehindSendableDoorDraw.Tree) async throws -> [(seed: UInt64, outcome: GraphFuzzerTemplateOracle.Outcome)] {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLampBehindSendableDoorDraw.graph(of: GraphFuzzerLampBehindSendableDoorDraw.draw(seed: $0), as: tree) })
		return Array(zip(seeds, outcomes)).map { (seed: $0.0, outcome: $0.1) }
	}
}
