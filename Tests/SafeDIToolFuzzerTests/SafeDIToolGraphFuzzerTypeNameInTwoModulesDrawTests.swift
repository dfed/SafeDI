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

/// The draw of two modules that declare a type of one name (`GraphFuzzerTypeNameInTwoModulesDraw`), judged by the template's oracle
/// (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `expectations_areWhatOneModuleReads…`: the graphs and their probes are other draws', whose suites hold them against one
///   module.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerTypeNameInTwoModulesDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTypeNameInTwoModulesDraw.draw(seed: seed)
			let second = GraphFuzzerTypeNameInTwoModulesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTypeNameInTwoModulesDraw.graph(of: first).modules.map(\.swiftFileContentByFilePath) == GraphFuzzerTypeNameInTwoModulesDraw.graph(of: second).modules.map(\.swiftFileContentByFilePath), "Seed \(seed)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsEachFormOfEachAxis_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerTypeNameInTwoModulesDraw.draw(seed:))
		for added in GraphFuzzerTypeNameInTwoModulesDraw.AddedType.allCases {
			let ofAdded = draws.filter { $0.added == added }
			for named in GraphFuzzerTypeNameInTwoModulesDraw.NamedType.allCases {
				#expect(ofAdded.contains { $0.named == named && $0.addingModule == "App" }, "\(added) named like \(named) in the app")
				#expect(ofAdded.contains { $0.named == named && $0.addingModule != "App" }, "\(added) named like \(named) in a library")
			}
			for base in GraphFuzzerTypeNameInTwoModulesDraw.Base.allCases {
				#expect(ofAdded.contains { $0.base == base }, "\(added) in \(base)")
			}
			// SafeDI's macro refuses an `@Instantiable` that isn't `public`.
			#expect(ofAdded.contains { !$0.isPublic } == (added != .instantiableClass), "\(added) not public")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		for var draw in (0..<Self.floorSeedCount).map(GraphFuzzerTypeNameInTwoModulesDraw.draw(seed:)) {
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerTypeNameInTwoModulesDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerTypeNameInTwoModulesDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(draw.seed) is refused in one order of its properties alone: \(draw)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses exactly the graphs that read two
	/// `@Instantiable` types of one name, and every other graph reads what it reads without the added type.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passInEverySeedButTheListedOnes_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			if GraphFuzzerTypeNameInTwoModulesDraw.draw(seed: seed).declaresInstantiableTwice {
				guard case let .rejected(causeLine) = outcome else {
					Issue.record("Seed \(seed) reads two types of one name and is not refused: \(outcome)")
					continue
				}
				#expect(causeLine.contains("is declared in modules"), "Seed \(seed) is refused for another cause: \(causeLine)")
			} else if Self.seedsThatDoNotCompile.contains(seed) {
				guard case .generatedCodeDoesNotCompile = outcome else {
					Issue.record("Seed \(seed) no longer fails to compile: \(outcome)")
					continue
				}
			} else {
				#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
			}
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
			let graph = GraphFuzzerTypeNameInTwoModulesDraw.graph(of: GraphFuzzerTypeNameInTwoModulesDraw.draw(seed: seed))
			return GraphFuzzerTemplateOracle.Graph(
				name: graph.name,
				modules: graph.modules,
				integration: graph.integration,
				probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerTypeNameInTwoModulesDraw.graph(of: GraphFuzzerTypeNameInTwoModulesDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 1_000
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 2]
	/// The least graphs judged.
	private static let judgedSeedFloor = 48
	/// Seeds of the floor whose generated code names a type without its module, where Swift finds the added type.
	private static let seedsThatDoNotCompile: Set<UInt64> = [18, 19, 30, 31, 40, 46, 51, 55]
}
