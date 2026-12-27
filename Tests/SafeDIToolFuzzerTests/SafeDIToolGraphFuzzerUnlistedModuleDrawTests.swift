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

/// The draw of a library's place in a module that the app's build does not list
/// (`GraphFuzzerUnlistedModuleDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `rejection_namesTheCause…` asks more, of every seed.
struct SafeDIToolGraphFuzzerUnlistedModuleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerUnlistedModuleDraw.draw(seed: seed)
			let second = GraphFuzzerUnlistedModuleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerUnlistedModuleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerUnlistedModuleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerUnlistedModuleDraw.probePaths(of: first) == GraphFuzzerUnlistedModuleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnlistedModuleDraw.draw(seed:))
		for placeForm in GraphFuzzerUnlistedModuleDraw.PlaceForm.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.placeForm == placeForm && $0.placeIsHidden == isDrawn }, "\(placeForm) hidden \(isDrawn)")
			}
		}
		for profile in [nil] + GraphFuzzerDrawnType.Opening.allCases {
			#expect(draws.contains { $0.profile == profile && $0.placeIsHidden && !$0.isRefused }, "\(String(describing: profile))")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.isUnlisted && $0.servicesOwnPlace == isDrawn }, "own place \(isDrawn)")
			#expect(draws.contains { $0.isUnlisted && $0.servicesPropertiesAreReversed == isDrawn }, "reversed \(isDrawn)")
			#expect(draws.contains { $0.isUnlisted && $0.hasLibraryBetween == isDrawn }, "between \(isDrawn)")
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.appListsDeep == isDrawn && $0.integration == integration }, "listed \(isDrawn) \(integration)")
			}
		}
	}

	/// The tool refuses exactly the graphs the draw says it has to, and each error names the cause.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_namesTheCause_onlyForTheGraphsThatHaveToBeRefused() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnlistedModuleDraw.draw(seed:))
		let rejections = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerUnlistedModuleDraw.graph(of: draw))
		}
		for (draw, rejection) in zip(draws, rejections) {
			guard draw.isRefused else {
				#expect(rejection == nil, "Seed \(draw.seed)")
				continue
			}
			#expect(rejection?.contains("Deep") == true, "Seed \(draw.seed): \(rejection ?? "accepted")")
		}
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
			guard !GraphFuzzerUnlistedModuleDraw.draw(seed: seed).isRefused else { continue }
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// Where the fault is, the tool asks for an issue to be filed.
	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerUnlistedModuleDraw.draw(seed:)) {
			#expect(draw.placeIsHidden && !draw.isRefused, "Seed \(draw.seed) is not of the fault's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerUnlistedModuleDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerUnlistedModuleDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerUnlistedModuleDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
			)
		})
		for (seed, outcome) in zip(Self.passingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerUnlistedModuleDraw.graph(of: GraphFuzzerUnlistedModuleDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that fail where the fault is.
	private static let reFindingSeeds: [UInt64] = [0, 6, 8, 10]
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 2]
	/// The least graphs judged.
	private static let judgedSeedFloor = 30
	/// Seeds of the floor that fail today, and how.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]
}
