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

/// The draw of a library that fills one library's place inside another's
/// (`GraphFuzzerFillsInsideFillsDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday` asks more, that no other
///   seed is refused.
/// - `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: every one of the floor's seeds is judged and has to pass unless
///   `knownIssues` lists it, so none is named apart.
struct SafeDIToolGraphFuzzerFillsInsideFillsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillsInsideFillsDraw.draw(seed: seed)
			let second = GraphFuzzerFillsInsideFillsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillsInsideFillsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillsInsideFillsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillsInsideFillsDraw.probePaths(of: first) == GraphFuzzerFillsInsideFillsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerFillsInsideFillsDraw.draw(seed:))
		for isOnlyIfAvailable in [false, true] {
			for placeForm in GraphFuzzerFillsInsideFillsDraw.PlaceForm.allCases {
				#expect(draws.contains { $0.placeForm == placeForm && $0.innermostIsOnlyIfAvailable == isOnlyIfAvailable }, "\(placeForm) only if available \(isOnlyIfAvailable)")
			}
			for depth in 1...GraphFuzzerFillsInsideFillsDraw.greatestDepth {
				#expect(draws.contains { $0.depth == depth && $0.innermostIsOnlyIfAvailable == isOnlyIfAvailable }, "depth \(depth) only if available \(isOnlyIfAvailable)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.holderAlsoHoldsFirstFill == isDrawn }, "first fill twice \(isDrawn)")
			#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerFillsInsideFillsDraw.graph(of: GraphFuzzerFillsInsideFillsDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == Self.refusedSeeds)
	}

	@Test
	func knownIssues_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome.withoutDiagnosticGroup == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above,
	/// compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerFillsInsideFillsDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "fills inside fills seed \(seed)",
				modules: GraphFuzzerFillsInsideFillsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillsInsideFillsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
			)
		})
		for (seed, outcome) in zip(Self.passingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerFillsInsideFillsDraw.graph(of: GraphFuzzerFillsInsideFillsDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [12, 17, 21]
	/// The least graphs judged.
	private static let judgedSeedFloor = 38
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = [3, 5, 7, 8, 11, 14, 18, 20, 23, 26, 27, 31, 36, 37, 41, 43, 44, 45, 53, 55, 57]
	/// Seeds of the floor that fail today, and how; one inside the other, the fills pass only the outermost place's values on.
	/// 2.4.6 fails too: its code does not compile where the innermost place is required, and leaves the value out where it is
	/// read only if available. Only a graph whose fills nest one deep passes.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = Dictionary(uniqueKeysWithValues: refusedSeeds.map { seed in
		(seed, .rejected(causeLine: "Top.swift:\(GraphFuzzerFillsInsideFillsDraw.draw(seed: seed).depth + 4):1: error: SafeDI cannot yet generate code for `S\(seed)_Holder`: seam own root tree (fill). Please file an issue with this graph."))
	} + seedsWhoseInnermostValueIsNil.map { seed in
		let fillCount = GraphFuzzerFillsInsideFillsDraw.draw(seed: seed).holderAlsoHoldsFirstFill ? 2 : 1
		let nils = Array(repeating: "nil", count: fillCount).joined(separator: " ")
		let values = Array(repeating: "S\(seed)_RealValue", count: fillCount).joined(separator: " ")
		return (seed, .readsOtherValues(causeLine: "innermost values: reads String \"\(nils) 0\" where the draw reads \(values) \(fillCount)"))
	}).merging([
		19: .generatedCodeDrawsWarning(causeLine: "Top: Top.swift:41:25: warning: initialization of immutable value '__safeDI_s19_ValueOptionalSendableBuilder_firstFill_s19_Fill2_S19_Place2SendableBuilder' was never used; consider replacing with assignment to '_' or removing it"),
	]) { first, _ in first }

	/// The seeds in which the innermost place holds `nil`, silently, where `App` provides a value.
	private static let seedsWhoseInnermostValueIsNil: [UInt64] = [0, 1, 2, 4, 6, 9, 10, 13, 15, 16, 24, 29, 32, 33, 34, 35, 38, 42, 46, 47, 48, 49, 50, 51, 52, 54, 56, 58, 59]
}
