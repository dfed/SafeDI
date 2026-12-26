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

/// The draw of a library's place that is read by its own label while it is still being built
/// (`GraphFuzzerPlaceBeingBuiltDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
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
///
/// Seeds that read a wrong value with the fault the draw is made for, in which `logger` reads `Root`'s instead of nothing: 9,
/// 17, 24, 28, 31, 35, 37, 38, 39, 45, 46, 50, 51, 53 and 56. The smallest graph of the repair is in
/// `SafeDIToolSeamCallAgainstOneModuleTests`, in `generate_handsFillNil_whenItReadsThePlaceStillBeingBuiltAndTheLabelIsDeclaredFurtherOutToo`.
///
/// Seeds whose `RootLogger` reads `nil` for the library type where what fills a place counts as a reader of `Root`'s value of the
/// place's label (without `labelBeingBuilt` in `TypeFactsGraph+FieldsReceives.swift`): 4, 6, 11, 13, 15, 16, 19, 21, 23, 26, 28, 30,
/// 32, 35, 41, 44, 52, 53, 56 and 58. The smallest graph of that repair is in `SafeDIToolSeamFillReadsPlacesLabelTests`.
///
/// Seeds whose mock doesn't compile where a call's fills count as declarations beside each other (`childrenOfLabels` in
/// `NodeRecords+OnlyIfAvailable.swift` with fills): 3, 7 and 41. The smallest graph is in that suite too.
struct SafeDIToolGraphFuzzerPlaceBeingBuiltDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceBeingBuiltDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceBeingBuiltDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeingBuiltDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceBeingBuiltDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeingBuiltDraw.probePaths(of: first) == GraphFuzzerPlaceBeingBuiltDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBeingBuiltDraw.draw(seed:))
		for reader in GraphFuzzerPlaceBeingBuiltDraw.Reader.allCases {
			for placeForm in GraphFuzzerPlaceBeingBuiltDraw.PlaceForm.allCases {
				#expect(draws.contains { $0.reader == reader && $0.placeForm == placeForm }, "\(reader) \(placeForm)")
			}
			for loop in GraphFuzzerPlaceBeingBuiltDraw.Loop.allCases {
				#expect(draws.contains { $0.reader == reader && $0.loop == loop }, "\(reader) loop \(loop)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.reader == reader && $0.pagesPropertiesAreReversed == isDrawn }, "\(reader) page reversed \(isDrawn)")
				#expect(draws.contains { $0.reader == reader && $0.rootLoggerReadsLibraryType && $0.otherPropertiesAreReversed == isDrawn }, "\(reader) read by Root’s logger, others reversed \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.otherPropertiesAreReversed == isDrawn }, "others reversed \(isDrawn)")
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.hasLibraryBetween == isDrawn && $0.integration == integration }, "between \(isDrawn) \(integration)")
			}
			#expect(draws.contains { $0.hasMock && $0.libraryBetweenHasThePlace && $0.otherPropertiesAreReversed == isDrawn }, "place between too in a mock, others reversed \(isDrawn)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerPlaceBeingBuiltDraw.graph(of: GraphFuzzerPlaceBeingBuiltDraw.draw(seed: seed)))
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
			let draw = GraphFuzzerPlaceBeingBuiltDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "place being built seed \(seed)",
				modules: GraphFuzzerPlaceBeingBuiltDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceBeingBuiltDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerPlaceBeingBuiltDraw.graph(of: GraphFuzzerPlaceBeingBuiltDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 2]
	/// The least graphs judged.
	private static let judgedSeedFloor = 60
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = []
	/// Seeds of the floor that fail today, and how.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]
}
