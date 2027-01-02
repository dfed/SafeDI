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

/// The draw of a property labelled like a name the generated code invents (`GraphFuzzerInventedNameDraw`),
/// judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isTrue_forEachOfTheFloorsSeeds` asks more, that every seed is accepted.
/// - The fix's own graph: the line this draw was written on does not have the fault, which came later and has its own
///   tests.
struct SafeDIToolGraphFuzzerInventedNameDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerInventedNameDraw.draw(seed: seed)
			let second = GraphFuzzerInventedNameDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerInventedNameDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerInventedNameDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerInventedNameDraw.probePaths(of: first) == GraphFuzzerInventedNameDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let allDraws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerInventedNameDraw.draw(seed:))
		let draws = allDraws.filter { $0.mock == nil && $0.loop == nil && $0.middleLibrary == nil }
		for inventedName in GraphFuzzerInventedNameDraw.inventedNames {
			#expect(draws.contains { $0.label == inventedName }, "\(inventedName)")
		}
		for labelled in GraphFuzzerInventedNameDraw.Labelled.allCases {
			for label in ["values", "values_token"] {
				#expect(draws.contains { $0.labelled == labelled && $0.label == label }, "\(labelled) \(label)")
			}
			#expect(draws.contains { $0.labelled == labelled && $0.valueCount < 7 }, "\(labelled) with few values")
			#expect(draws.contains { $0.labelled == labelled && $0.valueCount >= 7 }, "\(labelled) with many values")
		}
		for label in ["values", "values_token"] {
			let fixShapes = draws.filter { $0.isTheFixShape && $0.label == label }
			for isDrawn in [false, true] {
				#expect(fixShapes.contains { $0.holeIsErased == isDrawn }, "\(label) erased \(isDrawn)")
				#expect(fixShapes.contains { $0.holderIsBuiltTwice == isDrawn }, "\(label) built twice \(isDrawn)")
				#expect(fixShapes.contains { $0.propertiesAreReversed == isDrawn }, "\(label) reversed \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(fixShapes.contains { $0.integration == integration }, "\(label) \(integration)")
			}
		}
		for inventedName in GraphFuzzerInventedNameDraw.inventedMockNames {
			#expect(allDraws.contains { $0.label == inventedName && $0.mock?.isInLoop == true }, "mock \(inventedName)")
		}
		for isDrawn in [false, true] {
			#expect(allDraws.contains { $0.mock?.isInLoop == isDrawn }, "mock in a loop \(isDrawn)")
			#expect(allDraws.contains { $0.mock?.isInLoop == true && $0.mock?.screenReceivesToken == isDrawn }, "mock receives \(isDrawn)")
			#expect(allDraws.contains { $0.mock?.isInLoop == true && $0.mock?.tokenHasDefaultValue == isDrawn }, "mock default value \(isDrawn)")
			#expect(allDraws.contains { $0.label == "entered" && $0.mock?.isInLoop == true && $0.propertiesAreReversed == isDrawn }, "mock entered reversed \(isDrawn)")
		}
		let loops = allDraws.filter { $0.loop != nil }
		for inventedName in GraphFuzzerInventedNameDraw.inventedLoopNames {
			#expect(loops.contains { $0.label == inventedName }, "loop \(inventedName)")
		}
		for isDrawn in [false, true] {
			for readers in GraphFuzzerInventedNameDraw.Loop.Readers.allCases {
				#expect(loops.contains { $0.loop?.readers == readers && $0.loop?.screenDeclaresLabel == isDrawn }, "loop \(readers) declared again \(isDrawn)")
			}
			#expect(loops.contains { $0.loop?.buildersAreSendable == isDrawn }, "loop with Sendable builders \(isDrawn)")
			#expect(loops.contains { $0.propertiesAreReversed == isDrawn }, "loop reversed \(isDrawn)")
		}
		let middleLibraries = allDraws.filter { $0.middleLibrary != nil }
		for inventedName in GraphFuzzerInventedNameDraw.inventedLoopNames {
			#expect(middleLibraries.contains { $0.label == inventedName }, "middle library \(inventedName)")
		}
		for isDrawn in [false, true] {
			let fixShapes = middleLibraries.filter { $0.label == "up_builder" }
			#expect(fixShapes.contains { $0.middleLibrary?.builderIsSendable == isDrawn }, "middle library with a Sendable builder \(isDrawn)")
			#expect(fixShapes.contains { $0.middleLibrary?.libraryTypeDeclaresToken == isDrawn }, "middle library type declares the value \(isDrawn)")
			#expect(fixShapes.contains { $0.middleLibrary?.placeIsErased == isDrawn }, "middle library erased \(isDrawn)")
			#expect(fixShapes.contains { $0.middleLibrary?.gadgetReceivesToken == isDrawn }, "middle library's place receives the value \(isDrawn)")
			#expect(fixShapes.contains { $0.propertiesAreReversed == isDrawn }, "middle library reversed \(isDrawn)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isTrue_forEachOfTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerInventedNameDraw.graph(of: GraphFuzzerInventedNameDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == [])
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

	/// A draw whose oracle judges too few graphs of the fault's shape fails here. It reads the same batch as the test above,
	/// compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFixShapeInTheFloorsSeeds() async throws {
		let judgedCount = try await zip((UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerInventedNameDraw.draw(seed:)), Self.floorOutcomes.value).count { $0.isTheFixShape && $1.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs of the fault's shape judged")
	}

	/// Where a place's values come in a parameter of a name the app can use, seeds 0 and 24 (`values`) do not compile, and in
	/// seeds 3 and 36 (`values_token`) the app's type silently gets the place's own value; where a mock's builder functions
	/// share the name of the value they are handed, seeds 7 and 27 (`entered`) do not compile; where a middle library's closure
	/// always names the builder it captures `up_builder`, seeds 208 and 214 do not compile.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFault() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for seed in Self.reFindingSeeds {
			let outcome = try #require(outcomes.indices.contains(Int(seed)) ? outcomes[Int(seed)] : nil)
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerInventedNameDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fault's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerInventedNameDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "invented name seed \(seed)",
				modules: GraphFuzzerInventedNameDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerInventedNameDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerInventedNameDraw.graph(of: GraphFuzzerInventedNameDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 260
	/// Seeds of the floor that fail where the fault is.
	private static let reFindingSeeds: [UInt64] = [0, 3, 7, 24, 27, 36, 208, 214]
	/// The least graphs of the fault's shape judged.
	private static let judgedSeedFloor = 50
	/// Seeds of the floor that fail today, and how.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]
}
