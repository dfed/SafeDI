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

/// The draw of a library’s loop that leads to one place on two ways, of which one may make a value that the other lacks
/// (`GraphFuzzerPlaceOnTwoWaysInLoopDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds` judges every seed of
///   the floor and expects each to pass or to be refused as `isRefused` says, and the draw has no known issue.
struct SafeDIToolGraphFuzzerPlaceOnTwoWaysInLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceOnTwoWaysInLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceOnTwoWaysInLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceOnTwoWaysInLoopDraw.probePaths(of: first) == GraphFuzzerPlaceOnTwoWaysInLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: $0) }
		// What SafeDI once built with the lamp of a round before, in one order of `Room`’s properties.
		let drawsOfOneRule = draws.filter { $0.isRefused != nil }
		#expect(drawsOfOneRule.count { $0.shelfIsSendable != $0.nookIsSendable && $0.nookIsSendable == $0.declaresNookFirst && $0.denOfHouse == .sendableBuilder && !$0.denOfHatFillIsSendable && $0.roomOfDen == .held } >= 2)
		#expect(drawsOfOneRule.count { $0.lampMaker == .nook && $0.shelfIsSendable == $0.nookIsSendable && !$0.declaresNookFirst && $0.denOfHouse == .builder && !$0.denOfHatFillIsSendable } >= 4)
		for isRefused in [false, true] {
			let draws = draws.filter { $0.isRefused == isRefused }
			for lampMaker in GraphFuzzerPlaceOnTwoWaysInLoopDraw.LampMaker.allCases {
				#expect(draws.contains { $0.lampMaker == lampMaker }, "\(lampMaker), refused \(isRefused)")
			}
			for denOfHouse in GraphFuzzerPlaceOnTwoWaysInLoopDraw.DenOfHouse.allCases where isRefused || denOfHouse != .builder {
				#expect(draws.contains { $0.denOfHouse == denOfHouse }, "\(denOfHouse), refused \(isRefused)")
			}
			for roomOfDen in [GraphFuzzerPlaceOnTwoWaysInLoopDraw.RoomOfDen.held, .builder] {
				#expect(draws.contains { $0.roomOfDen == roomOfDen }, "\(roomOfDen), refused \(isRefused)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.nookIsSendable == isDrawn }, "Sendable nook \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.shelfIsSendable == isDrawn }, "Sendable shelf \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.requiresLamp == isDrawn }, "lamp required \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.declaresNookFirst == isDrawn }, "nook first \(isDrawn), refused \(isRefused)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "\(integration), refused \(isRefused)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Some that it has to refuse SafeDI once built, with the lamp of a
	/// round before. A seed for which the draw doesn’t tell which it is may be either, in both orders of
	/// `Room`’s properties, but never hold an older lamp.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: false)
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: true)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheProbeExpectsAnotherValue() async throws {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: $0).isRefused == false }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "Place on two ways in loop seed \(seed)",
				modules: GraphFuzzerPlaceOnTwoWaysInLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceOnTwoWaysInLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "0 right") },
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

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 72

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(isOneModule: Bool) async throws {
		let draws = (UInt64(0)..<floorSeedCount).map { GraphFuzzerPlaceOnTwoWaysInLoopDraw.draw(seed: $0) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { GraphFuzzerPlaceOnTwoWaysInLoopDraw.graph(of: $0, isOneModule: isOneModule) })
		let reversedOutcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { GraphFuzzerPlaceOnTwoWaysInLoopDraw.graph(of: $0.withWaysReversed, isOneModule: isOneModule) })
		for (draw, (outcome, reversedOutcome)) in zip(draws, zip(outcomes, reversedOutcomes)) {
			let isRejected = isRejection(outcome)
			#expect(isRejected == isRejection(reversedOutcome), "Seed \(draw.seed) is refused in one order only: \(outcome), \(reversedOutcome)")
			#expect(isRejected || outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			#expect(isRejected || reversedOutcome == .passed, "Seed \(draw.seed) reversed fails: \(reversedOutcome)")
			if let isRefused = isOneModule ? false : draw.isRefused {
				#expect(isRejected == isRefused, "Seed \(draw.seed), which SafeDI has to \(isRefused ? "refuse" : "build"): \(outcome)")
			}
		}
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func isRejection(_ outcome: GraphFuzzerTemplateOracle.Outcome) -> Bool {
		if case .rejected = outcome {
			true
		} else {
			false
		}
	}
}
