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

/// The draw of a value that a library type’s call beneath a fill takes along into a `@Sendable` function of the called type
/// (`GraphFuzzerValueTakenIntoFillDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds` judges every seed of
///   the floor and expects each to pass or to be refused as `isRefused` says, and the draw has no known issue.
struct SafeDIToolGraphFuzzerValueTakenIntoFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValueTakenIntoFillDraw.draw(seed: seed)
			let second = GraphFuzzerValueTakenIntoFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValueTakenIntoFillDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValueTakenIntoFillDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValueTakenIntoFillDraw.probePaths(of: first) == GraphFuzzerValueTakenIntoFillDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerValueTakenIntoFillDraw.draw(seed: $0) }
		// SafeDI once refused some of these apps in one order only, so each other choice is drawn in both orders of the builders.
		for opensCellarFirst in [false, true] {
			let draws = draws.filter { $0.opensCellarFirst == opensCellarFirst }
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.declaresAtticsLockFirst == isDrawn }, "attic’s lock first \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { $0.declaresPlaceFirst == isDrawn }, "place first \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { $0.hasShelf == isDrawn }, "shelf \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { $0.opensHallWithSendableBuilder == isDrawn }, "`Sendable` builder of the hall \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { $0.hallMakesLock && $0.declaresHallsLockFirst == isDrawn }, "hall’s lock first \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { !$0.hallMakesLock && $0.hasShelf == isDrawn }, "hall without a lock, shelf \(isDrawn), cellar first \(opensCellarFirst)")
				#expect(draws.contains { $0.requiresLock == isDrawn }, "lock required \(isDrawn), cellar first \(opensCellarFirst)")
			}
			for start in GraphFuzzerValueTakenIntoFillDraw.Start.allCases {
				#expect(draws.contains { $0.start == start }, "starts at \(start), cellar first \(opensCellarFirst)")
			}
			for atticBuilder in GraphFuzzerValueTakenIntoFillDraw.Builder.allCases {
				for cellarBuilder in GraphFuzzerValueTakenIntoFillDraw.Builder.allCases {
					let draws = draws.filter { $0.atticBuilder == atticBuilder && $0.cellarBuilder == cellarBuilder }
					#expect(draws.contains { !$0.isRefused }, "\(atticBuilder) attic, \(cellarBuilder) cellar, cellar first \(opensCellarFirst)")
					#expect(draws.contains(where: \.isRefused) == (atticBuilder == .plain || cellarBuilder == .plain), "refused, \(atticBuilder) attic, \(cellarBuilder) cellar, cellar first \(opensCellarFirst)")
				}
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "\(integration), cellar first \(opensCellarFirst)")
			}
		}
		for start in GraphFuzzerValueTakenIntoFillDraw.Start.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.start == start && $0.hallOpensHouseWithBuilder == isDrawn }, "starts at \(start), builder of the hall’s house \(isDrawn)")
			}
		}
		for requiresLock in [false, true] {
			#expect(draws.contains { !$0.hallMakesLock && $0.requiresLock == requiresLock }, "hall without a lock, lock required \(requiresLock)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. SafeDI once refused many of them for the lock
	/// that is declared outside the cellar’s function. Where the attic’s builder alone is `Sendable`, it once built apps that it has
	/// to refuse and left out the attic’s lock, silently: seeds 51, 87 and 120.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(inOneModule: false)
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(inOneModule: true)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { !GraphFuzzerValueTakenIntoFillDraw.draw(seed: $0).isRefused }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerValueTakenIntoFillDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "value taken into a fill seed \(seed)",
				modules: GraphFuzzerValueTakenIntoFillDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValueTakenIntoFillDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none of 6") },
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
	private static let floorSeedCount: UInt64 = 128

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(inOneModule isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerValueTakenIntoFillDraw.graph(of: GraphFuzzerValueTakenIntoFillDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			let isRefused = !isOneModule && GraphFuzzerValueTakenIntoFillDraw.draw(seed: seed).isRefused
			if isRefused, case .rejected = outcome {
				continue
			}
			#expect(!isRefused && outcome == .passed, "Seed \(seed), which SafeDI has to \(isRefused ? "refuse" : "build"), fails: \(outcome)")
		}
	}
}
