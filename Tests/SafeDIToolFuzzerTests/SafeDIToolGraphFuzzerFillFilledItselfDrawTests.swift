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

/// The draw of a library type that fills a place, is forwarded a value and is filled itself
/// (`GraphFuzzerFillFilledItselfDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_passInEverySeedButTheRefusedOnes_inTheFloorsSeeds`
///   judges every seed of the floor, those that find the fault again too, and names each seed that SafeDI refuses.
/// - The fix's own graph: `SafeDIToolSeamFillFilledItselfTests` compile it and compare what it builds.
struct SafeDIToolGraphFuzzerFillFilledItselfDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillFilledItselfDraw.draw(seed: seed)
			let second = GraphFuzzerFillFilledItselfDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillFilledItselfDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillFilledItselfDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillFilledItselfDraw.probePaths(of: first) == GraphFuzzerFillFilledItselfDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerFillFilledItselfDraw.draw(seed:))
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.valueIsDeclaredFirst == isDrawn }, "first \(isDrawn)")
			#expect(draws.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
			#expect(draws.contains { $0.secondReadsValue == isDrawn }, "second reads \(isDrawn)")
			for firstBuilderIsSendable in [false, true] {
				#expect(draws.count { $0.hasPorch == isDrawn && $0.firstBuilderIsSendable == firstBuilderIsSendable } >= 5, "two parents \(isDrawn) Sendable first \(firstBuilderIsSendable)")
			}
			#expect(draws.contains { $0.hasPorch && $0.secondBuildsOuterAgain == isDrawn }, "two parents, loop \(isDrawn)")
			for wrapper in GraphFuzzerFillFilledItselfDraw.Wrapper.allCases {
				#expect(draws.contains { $0.secondBuildsOuterAgain == isDrawn && $0.secondWrapper == wrapper }, "loop \(isDrawn) second \(wrapper)")
			}
			for firstBuilderIsSendable in [false, true] {
				#expect(draws.contains { $0.secondForwardsTag == isDrawn && $0.place == .sendableInstantiator && $0.firstBuilderIsSendable == firstBuilderIsSendable }, "second forwards \(isDrawn) Sendable first \(firstBuilderIsSendable)")
			}
			for callerIsBetween in [false, true] {
				#expect(draws.contains { $0.firstBuilderIsSendable == isDrawn && $0.callerIsBetween == callerIsBetween }, "Sendable first \(isDrawn) caller \(callerIsBetween)")
			}
		}
		for place in GraphFuzzerFillFilledItselfDraw.Place.allCases {
			#expect(draws.contains { $0.ownPlace == place }, "own place \(place)")
			for wrapper in GraphFuzzerFillFilledItselfDraw.Wrapper.allCases where place != .sendableInstantiator || wrapper != .sendableInstantiator {
				#expect(draws.contains { $0.place == place && $0.secondWrapper == wrapper }, "place \(place) second \(wrapper)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Each place reads the value of the library type it stands
	/// beneath; before a `@Sendable` builder beneath a filled fill was handed it, `reFindingSeeds` did not.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passInEverySeedButTheRefusedOnes_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillFilledItselfDraw.graph(of: GraphFuzzerFillFilledItselfDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .rejected = outcome else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
				#expect(!Self.refusedSeeds.contains(seed), "Seed \(seed) is no longer refused")
				continue
			}
			#expect(Self.refusedSeeds.contains(seed), "Seed \(seed) is refused: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerFillFilledItselfDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "fill filled itself seed \(seed)",
				modules: GraphFuzzerFillFilledItselfDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillFilledItselfDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another value or none") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds that fail when a `@Sendable` builder beneath a filled fill isn't handed what the outer one is forwarded.
	private static let reFindingSeeds: [UInt64] = [4, 9, 11, 27, 47]
	/// Seeds that SafeDI refuses though one module builds them: `Caller` holds `Outer` with a plain builder of `FirstFill` beside
	/// `Porch` with a `Sendable` one, the loop leads back through `Outer`, and a `Sendable` builder makes a place that reads the
	/// value.
	private static let refusedSeeds: Set<UInt64> = [38, 48, 49, 52]
}
