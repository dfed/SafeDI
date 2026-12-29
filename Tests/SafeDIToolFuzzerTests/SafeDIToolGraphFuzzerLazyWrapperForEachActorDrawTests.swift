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

/// The draw of actors that each read later a value two rooms hold in two forms
/// (`GraphFuzzerLazyWrapperForEachActorDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`: `isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday` asks it of every seed of the floor.
/// - `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` judges every seed of
///   the floor, and those that find the defect again are among them.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLazyWrapperForEachActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyWrapperForEachActorDraw.draw(seed: seed)
			let second = GraphFuzzerLazyWrapperForEachActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyWrapperForEachActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyWrapperForEachActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyWrapperForEachActorDraw.probePaths(of: first) == GraphFuzzerLazyWrapperForEachActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyWrapperForEachActorDraw.draw(seed:))
		for site in GraphFuzzerLazyWrapperForEachActorDraw.Site.allCases {
			for held in GraphFuzzerLazyWrapperForEachActorDraw.HeldBySecondRoom.allCases where site != .appRooms || held != .wrapperOfInstanceThatMayBeMissing {
				#expect(draws.contains { $0.site == site && $0.heldBySecondRoom == held }, "\(site) \(held)")
			}
			for reader in GraphFuzzerLazyWrapperForEachActorDraw.Reader.allCases {
				#expect(draws.contains { $0.site == site && $0.reader == reader }, "\(site) \(reader)")
			}
			for classesBetween in 0..<3 {
				#expect(draws.contains { $0.site == site && $0.classesBetween == classesBetween }, "\(site) \(classesBetween) classes")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.site == site && $0.propertiesAreReversed == isDrawn }, "\(site) reversed \(isDrawn)")
				#expect(site == .appRooms || site == .fillOfLibraryPlace || draws.contains { $0.site == site && $0.isLibraryInSwift6Mode == isDrawn }, "\(site) library in Swift 6 \(isDrawn)")
				#expect(site != .appRooms || draws.contains { $0.site == site && $0.isMock == isDrawn }, "\(site) mock \(isDrawn)")
				#expect(site != .appRooms || draws.contains { $0.isMock && $0.everyTypeHasMock == isDrawn }, "mocks of every type \(isDrawn)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerLazyWrapperForEachActorDraw.graph(of: GraphFuzzerLazyWrapperForEachActorDraw.draw(seed: seed)))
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
			let draw = GraphFuzzerLazyWrapperForEachActorDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "lazy wrapper for each actor seed \(seed)",
				modules: GraphFuzzerLazyWrapperForEachActorDraw.modules(of: draw),
				probePaths: GraphFuzzerLazyWrapperForEachActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerLazyWrapperForEachActorDraw.graph(of: GraphFuzzerLazyWrapperForEachActorDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 70
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 2]
	/// The least graphs judged.
	private static let judgedSeedFloor = 70
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = []
	/// Seeds of the floor that fail today, and how.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]
}
