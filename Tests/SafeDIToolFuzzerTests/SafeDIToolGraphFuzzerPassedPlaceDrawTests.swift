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

/// The draw of a middle library that fills one place of a lower library's type and passes the other up to the app
/// (`GraphFuzzerPassedPlaceDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday` asks more, that no other
///   seed is refused.
/// - `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`, and the fix's own graph: the fault is not fixed. `knownIssues`
///   holds what it does to each graph, and the fix takes its entries out.
struct SafeDIToolGraphFuzzerPassedPlaceDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPassedPlaceDraw.draw(seed: seed)
			let second = GraphFuzzerPassedPlaceDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPassedPlaceDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPassedPlaceDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPassedPlaceDraw.probePaths(of: first) == GraphFuzzerPassedPlaceDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPassedPlaceDraw.draw(seed:))
		for courierIsInLoop in [false, true] {
			let draws = draws.filter { $0.courierIsInLoop == courierIsInLoop }
			for isDrawn in [false, true] {
				#expect(draws.contains { !$0.passedPlaceIsErased && $0.passedPlaceIsOnlyIfAvailable == isDrawn }, "loop \(courierIsInLoop) only if available \(isDrawn)")
				#expect(draws.contains { $0.passedPlaceIsErased == isDrawn }, "loop \(courierIsInLoop) erased \(isDrawn)")
				#expect(draws.contains { $0.filledPlaceIsOnlyIfAvailable == isDrawn }, "loop \(courierIsInLoop) filled only if available \(isDrawn)")
				#expect(draws.contains { $0.passedPlaceIsDeclaredFirst == isDrawn }, "loop \(courierIsInLoop) passed first \(isDrawn)")
				#expect(draws.contains { $0.outerIsBetween == isDrawn }, "loop \(courierIsInLoop) outer \(isDrawn)")
				for wrapper in GraphFuzzerPassedPlaceDraw.Wrapper.allCases {
					#expect(draws.contains { $0.loaderIsInEditor == isDrawn && $0.loaderWrapper == wrapper }, "loop \(courierIsInLoop) editor \(isDrawn) \(wrapper)")
				}
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "loop \(courierIsInLoop) \(integration)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerPassedPlaceDraw.graph(of: GraphFuzzerPassedPlaceDraw.draw(seed: seed)))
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
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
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
			let draw = GraphFuzzerPassedPlaceDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "passed place seed \(seed)",
				modules: GraphFuzzerPassedPlaceDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPassedPlaceDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerPassedPlaceDraw.graph(of: GraphFuzzerPassedPlaceDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [8, 9, 23]
	/// The least graphs judged.
	private static let judgedSeedFloor = 10
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = [0, 2, 5, 7, 12, 13, 15, 16, 18, 19, 21, 24, 25, 26, 27, 29, 32, 33, 34, 37, 41, 43, 53, 55, 57]
	/// Seeds of the floor that fail today, and how; 2.4.6 builds each of these graphs, and every probe reads the right type.
	/// A middle library that fills one place of a type in a loop, or of a type held by another type, drops the place it
	/// passes up: the tool refuses the graph, the middle library's code names a builder it does not have, or it leaves the
	/// builder it is handed unused, and the place holds `nil`.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = Dictionary(uniqueKeysWithValues: refusedSeeds.map { seed in
		(seed, .rejected(causeLine: "Middle.swift:4:1: error: SafeDI cannot yet generate code for `S\(seed)_Mixer`: seam own root tree (fill). Please file an issue with this graph."))
	}).merging([
		1: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:72: error: cannot find '__safeDI_s1_DetectingOptionalBuilder_editor' in scope"),
		3: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:64: error: cannot find '__safeDI_s3_DetectingBuilder_editor' in scope"),
		4: .generatedCodeDrawsWarning(causeLine: "Middle: Middle+SafeDI.swift:54:17: warning: initialization of immutable value '__safeDI_s4_DetectingOptionalBuilder_courierBuilder' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		6: .generatedCodeDrawsWarning(causeLine: "Middle: Middle.swift:83:17: warning: initialization of immutable value '__safeDI_s6_DetectingOptionalBuilder_editor' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		10: .generatedCodeDrawsWarning(causeLine: "Middle: Middle.swift:83:17: warning: initialization of immutable value '__safeDI_s10_DetectingOptionalBuilder_editor' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		11: .generatedCodeDrawsWarning(causeLine: "Middle: Middle+SafeDI.swift:83:17: warning: initialization of immutable value '__safeDI_s11_DetectingOptionalBuilder_editor' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		14: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:66: error: cannot find '__safeDI_s14_DetectingBuilder_editor' in scope"),
		17: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:74: error: cannot find '__safeDI_s17_DetectingOptionalBuilder_editor' in scope"),
		20: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:66: error: cannot find '__safeDI_s20_DetectingBuilder_editor' in scope"),
		22: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:66: error: cannot find '__safeDI_s22_DetectingBuilder_editor' in scope"),
		28: .generatedCodeDrawsWarning(causeLine: "Middle: Middle+SafeDI.swift:54:17: warning: initialization of immutable value '__safeDI_s28_DetectingOptionalBuilder_courierBuilder' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		35: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:74: error: cannot find '__safeDI_s35_DetectingOptionalBuilder_editor' in scope"),
		38: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:74: error: cannot find '__safeDI_s38_DetectingOptionalBuilder_editor' in scope"),
		39: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:66: error: cannot find '__safeDI_s39_DetectingBuilder_editor' in scope"),
		40: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:74: error: cannot find '__safeDI_s40_DetectingOptionalBuilder_editor' in scope"),
		42: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:66: error: cannot find '__safeDI_s42_DetectingBuilder_editor' in scope"),
		44: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:66: error: cannot find '__safeDI_s44_DetectingBuilder_editor' in scope"),
		46: .generatedCodeDrawsWarning(causeLine: "Middle: Middle+SafeDI.swift:54:17: warning: initialization of immutable value '__safeDI_s46_DetectingOptionalBuilder_courierBuilder' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		48: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:66: error: cannot find '__safeDI_s48_DetectingBuilder_editor' in scope"),
		49: .generatedCodeDrawsWarning(causeLine: "Middle: Middle+SafeDI.swift:83:17: warning: initialization of immutable value '__safeDI_s49_DetectingOptionalBuilder_editor' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		51: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle+SafeDI.swift:54:79: error: cannot find '__safeDI_s51_Detector_S51_DetectingBuilder_editor' in scope"),
		54: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:74: error: cannot find '__safeDI_s54_DetectingOptionalBuilder_editor' in scope"),
		58: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:66: error: cannot find '__safeDI_s58_DetectingBuilder_editor' in scope"),
		59: .generatedCodeDoesNotCompile(causeLine: "Middle: Middle.swift:54:74: error: cannot find '__safeDI_s59_DetectingOptionalBuilder_editor' in scope"),
	]) { refused, _ in refused }
}
