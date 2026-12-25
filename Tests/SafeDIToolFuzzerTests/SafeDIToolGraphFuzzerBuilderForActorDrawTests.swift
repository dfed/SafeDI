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

/// The draw of an actor in a loop of builders that takes one of the loop's builders
/// (`GraphFuzzerBuilderForActorDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerBuilderForActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			let second = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerBuilderForActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerBuilderForActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerBuilderForActorDraw.probePaths(of: first) == GraphFuzzerBuilderForActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBuilderForActorDraw.draw(seed:))
		for place in GraphFuzzerBuilderForActorDraw.Place.allCases {
			for form in GraphFuzzerBuilderForActorDraw.Form.allCases {
				let isRefusedBySwift = place == .heldDeeper && form == .instantiator
				#expect(draws.contains { $0.place == place && $0.form == form } == !isRefusedBySwift, "\(place) \(form)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.place == place && $0.childTakesBuilder == isDrawn }, "\(place) child \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.propertiesAreReversed == isDrawn }, "\(place) reversed \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.typesAreInLibrary == isDrawn }, "\(place) library \(isDrawn)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerBuilderForActorDraw.graph(of: GraphFuzzerBuilderForActorDraw.draw(seed: seed)))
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
			let draw = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "builder for actor seed \(seed)",
				modules: GraphFuzzerBuilderForActorDraw.modules(of: draw),
				probePaths: GraphFuzzerBuilderForActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerBuilderForActorDraw.graph(of: GraphFuzzerBuilderForActorDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 6]
	/// The least graphs judged.
	private static let judgedSeedFloor = 30
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = []
	/// Seeds of the floor that fail today, and how: a function of a loop that builds the actor gets the builder as a plain
	/// parameter, which Swift 6 does not let it send into the actor's initializer. 2.4.6 builds each of these graphs.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = Dictionary(uniqueKeysWithValues: [
		("14:13: error: sending 'serviceBuilder'", [8] as [UInt64]),
		("14:25: error: sending 'serviceBuilder'", [5, 13, 16, 20, 58] as [UInt64]),
		("15:20: error: sending 'loader'", [59] as [UInt64]),
		("17:13: error: sending 'serviceBuilder'", [11, 26] as [UInt64]),
		("17:25: error: sending 'serviceBuilder'", [3, 4, 31, 36, 52] as [UInt64]),
		("18:20: error: sending 'loader'", [2, 7, 14, 33, 46, 51] as [UInt64]),
		("20:13: error: sending 'serviceBuilder'", [35, 39] as [UInt64]),
		("20:25: error: sending 'serviceBuilder'", [10, 41, 44, 47, 48, 49, 57] as [UInt64]),
		("21:20: error: sending 'loader'", [9] as [UInt64]),
	].flatMap { start, seeds in
		seeds.map { ($0, .generatedCodeDoesNotCompile(causeLine: "App: App.swift:\(start) risks causing data races [#SendingRisksDataRace]")) }
	})
}
