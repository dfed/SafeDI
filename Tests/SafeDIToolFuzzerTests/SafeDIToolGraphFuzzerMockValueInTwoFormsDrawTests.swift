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

/// The draw of a public mock that takes a value nothing builds in a plain and in a `Sendable` form
/// (`GraphFuzzerMockValueInTwoFormsDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerMockValueInTwoFormsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerMockValueInTwoFormsDraw.draw(seed: seed)
			let second = GraphFuzzerMockValueInTwoFormsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerMockValueInTwoFormsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerMockValueInTwoFormsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerMockValueInTwoFormsDraw.probePaths(of: first) == GraphFuzzerMockValueInTwoFormsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockValueInTwoFormsDraw.draw(seed:))
		for isInLoop in [false, true] {
			let draws = draws.filter { $0.isInLoop == isInLoop }
			for isDrawn in [false, true] {
				for holder in GraphFuzzerMockValueInTwoFormsDraw.Holder.allCases {
					#expect(draws.contains { $0.holder == holder && $0.extraIsOnlyIfAvailable == isDrawn }, "loop \(isInLoop) \(holder) only if available \(isDrawn)")
				}
				#expect(draws.contains { $0.hasSecondMock == isDrawn }, "loop \(isInLoop) second mock \(isDrawn)")
				#expect(draws.contains { $0.propertiesAreReversed == isDrawn }, "loop \(isInLoop) reversed \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "loop \(isInLoop) \(integration)")
			}
		}
		for builder in 0..<4 {
			for isSendable in [false, true] {
				#expect(draws.contains { $0.isInLoop && $0.forms.all[builder] == isSendable }, "builder \(builder) sendable \(isSendable)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerMockValueInTwoFormsDraw.graph(of: GraphFuzzerMockValueInTwoFormsDraw.draw(seed: seed)))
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
			let draw = GraphFuzzerMockValueInTwoFormsDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "mock value in two forms seed \(seed)",
				modules: GraphFuzzerMockValueInTwoFormsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerMockValueInTwoFormsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerMockValueInTwoFormsDraw.graph(of: GraphFuzzerMockValueInTwoFormsDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 2, 7]
	/// The least graphs judged.
	private static let judgedSeedFloor = 31
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = [1, 3, 4, 5, 6, 8, 9, 11, 13, 17, 22, 23, 24, 25, 30, 31, 33, 35, 36, 40, 44, 46, 52, 58, 59]
	/// Seeds of the floor that fail today, and how; 2.4.6 builds each of these graphs, and every probe reads what the draw
	/// says. Where a loop of builders holds both forms, the mock is refused, its code names a builder it does not have, or
	/// it makes a builder that nothing uses.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = Dictionary(uniqueKeysWithValues: refusedSeeds.map { seed in
		let isRefusedForDesk = seedsRefusedForDesk.contains(seed)
		let reason = seedsRefusedForFillHoldsCall.contains(seed) ? "fillHoldsCall" : "notLaidOut"
		return (seed, .rejected(causeLine: "Feature.swift:\(isRefusedForDesk ? 51 : 11):1: error: SafeDI cannot yet generate code for `S\(seed)_\(isRefusedForDesk ? "Desk" : "Home")`: mock built after records refused (\(reason)). Please file an issue with this graph."))
	}).merging([
		14: .generatedCodeDrawsWarning(causeLine: "Feature: Feature+SafeDIMock.swift:302:17: warning: initialization of immutable value '__safeDI_s14_ExtraOptionalSendableBuilder_pageBuilder_Sendable' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		41: .generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:304:17: warning: initialization of immutable value '__safeDI_s41_ExtraSendableBuilder_loadedBuilder_Sendable' was never used; consider replacing with assignment to '_' or removing it [#no-usage]"),
		49: .generatedCodeDoesNotCompile(causeLine: "Feature: Feature.swift:44:141: error: '__safeDI_Builder' is not a member type of enum 'Feature.S49_Desk.SafeDISendableMockScope_S49_ExtraOptional.S49_Section_Scope'"),
		54: .generatedCodeDoesNotCompile(causeLine: "Feature: Feature+SafeDIMock.swift:320:36: error: cannot find '__safeDI_s54_ExtraSendableBuilder_loadedBuilder' in scope"),
	]) { refused, _ in refused }

	/// The refused seeds whose error names `Desk`, the module's second public mock; the others name `Home`.
	private static let seedsRefusedForDesk: Set<UInt64> = [5, 17, 24, 30, 31, 35]
	/// The refused seeds whose error says `fillHoldsCall`; the others say `notLaidOut`.
	private static let seedsRefusedForFillHoldsCall: Set<UInt64> = [1, 6, 9, 33]
}
