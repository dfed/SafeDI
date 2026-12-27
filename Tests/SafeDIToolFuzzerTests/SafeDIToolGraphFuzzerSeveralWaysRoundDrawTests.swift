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

/// The draw of a library type's tree with several ways round (`GraphFuzzerSeveralWaysRoundDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerSeveralWaysRoundDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSeveralWaysRoundDraw.draw(seed: seed)
			let second = GraphFuzzerSeveralWaysRoundDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSeveralWaysRoundDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSeveralWaysRoundDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerSeveralWaysRoundDraw.probePaths(of: first) == GraphFuzzerSeveralWaysRoundDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachFamilyWithEachFormOfTheDraw_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerSeveralWaysRoundDraw.draw(seed:))
		for draw in draws {
			#expect(!GraphFuzzerSeveralWaysRoundDraw.probePaths(of: draw).isEmpty, "Seed \(draw.seed)")
		}
		for family in GraphFuzzerSeveralWaysRoundDraw.Family.allCases {
			let ofFamily = draws.filter { $0.family == family }
			for windowIsRequired in [false, true] {
				#expect(ofFamily.contains { $0.windowIsRequired == windowIsRequired }, "\(family) window required \(windowIsRequired)")
			}
			// The fill's `Lamp` is always read, or its graphs would be another family's.
			for lampRead in GraphFuzzerSeveralWaysRoundDraw.LampRead.allCases where family != .lampMadeByTheFill || lampRead != .none {
				#expect(ofFamily.contains { $0.lampRead == lampRead }, "\(family) lamp read \(lampRead)")
			}
			for form in [GraphFuzzerSeveralWaysRoundDraw.Form.value, .lazy, .builder, .sendableBuilder] {
				#expect(ofFamily.contains { $0.members[.house, default: []].contains { member in
					guard case .step(_, form) = member else { return false }
					return true
				} }, "\(family) entered \(form)")
			}
		}
		for areInTwoLibraries in [false, true] {
			#expect(draws.contains { $0.members[.porch] != nil && $0.members[.gate] != nil && $0.doorsAreInTwoLibraries == areInTwoLibraries }, "doors in two libraries \(areInTwoLibraries)")
			#expect(draws.contains { $0.librariesHaveReadableInitializers == areInTwoLibraries }, "readable initializers \(areInTwoLibraries)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// What the probes expect is what the same types read in one module, where no place and no library type exists.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func expectations_areWhatOneModuleReads_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerSeveralWaysRoundDraw.graph(of: GraphFuzzerSeveralWaysRoundDraw.draw(seed: $0), inOneModule: true) })
		for (seed, outcome) in outcomes.enumerated() {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		for var draw in (0..<Self.floorSeedCount).map(GraphFuzzerSeveralWaysRoundDraw.draw(seed:)) {
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerSeveralWaysRoundDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerSeveralWaysRoundDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(draw.seed) is refused in one order of its properties alone: \(draw)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses exactly the graphs in `refusedSeeds`,
	/// and every other graph reads what one module reads.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passInEverySeedButTheRefusedOnes_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			guard case .rejected = outcome else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
				#expect(!Self.refusedSeeds.contains(seed), "Seed \(seed) is no longer refused")
				continue
			}
			#expect(Self.refusedSeeds.contains(seed), "Seed \(seed) is refused: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerSeveralWaysRoundDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerSeveralWaysRoundDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerSeveralWaysRoundDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerSeveralWaysRoundDraw.graph(of: GraphFuzzerSeveralWaysRoundDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 1_000
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 2, 3]
	/// The least graphs judged.
	private static let judgedSeedFloor = 40
	/// Seeds of the floor that SafeDI refuses though one module builds them: a `Pane` reads a `Lamp` that `House`, `Hall`,
	/// `Room` or `Pole` makes, and SafeDI hands its window’s builder the same values in every round, or only those that a
	/// `@Sendable` function around it binds. The error says so and names the way out.
	private static let refusedSeeds: Set<UInt64> = [1, 5, 7, 13, 14, 16, 20, 21, 28, 30, 31, 41, 45, 46, 47, 50, 52, 57, 62, 63, 66, 69, 70, 72, 76]
}
