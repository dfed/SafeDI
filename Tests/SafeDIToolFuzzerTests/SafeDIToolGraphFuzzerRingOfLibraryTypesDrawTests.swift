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

/// The draw of library types in a ring through their windows (`GraphFuzzerRingOfLibraryTypesDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerRingOfLibraryTypesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRingOfLibraryTypesDraw.draw(seed: seed)
			let second = GraphFuzzerRingOfLibraryTypesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRingOfLibraryTypesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRingOfLibraryTypesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRingOfLibraryTypesDraw.probePaths(of: first, windowsLeftNil: []) == GraphFuzzerRingOfLibraryTypesDraw.probePaths(of: second, windowsLeftNil: []), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachFormOfTheRing_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerRingOfLibraryTypesDraw.draw(seed:))
		for draw in draws {
			#expect(!GraphFuzzerRingOfLibraryTypesDraw.probePaths(of: draw, windowsLeftNil: []).isEmpty, "Seed \(draw.seed)")
		}
		for townCount in 1...3 {
			let ofCount = draws.filter { $0.quietTypeCounts.count == townCount }
			for quietTypeCount in 0...2 {
				#expect(ofCount.contains { $0.quietTypeCounts.contains(quietTypeCount) }, "\(townCount) towns, \(quietTypeCount) quiet types")
			}
			for form in GraphFuzzerRingOfLibraryTypesDraw.WindowForm.allCases {
				for paneIsInLibrary in [false, true] {
					#expect(ofCount.contains { $0.streets.contains { $0.windowForm == form && $0.paneIsInLibrary == paneIsInLibrary } }, "\(townCount) towns, window \(form), pane in library \(paneIsInLibrary)")
				}
			}
			for lampRead in GraphFuzzerRingOfLibraryTypesDraw.LampRead.allCases {
				#expect(ofCount.contains { $0.streets.contains { $0.lampRead == lampRead } }, "\(townCount) towns, lamp read \(lampRead)")
			}
		}
		for opensNextBySendableBuilder in [false, true] {
			#expect(draws.contains { $0.streets.contains { $0.opensNextBySendableBuilder == opensNextBySendableBuilder } }, "opens next by a `Sendable` builder \(opensNextBySendableBuilder)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// What the probes expect is what the same types read in one module, where no place and no library type exists.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func expectations_areWhatOneModuleReads_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerRingOfLibraryTypesDraw.graph(of: GraphFuzzerRingOfLibraryTypesDraw.draw(seed: $0), inOneModule: true) })
		for (seed, outcome) in outcomes.enumerated() {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		for var draw in (0..<Self.floorSeedCount).map(GraphFuzzerRingOfLibraryTypesDraw.draw(seed:)) {
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerRingOfLibraryTypesDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerRingOfLibraryTypesDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(draw.seed) is refused in one order of its properties alone: \(draw)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses exactly the graphs in `refusedSeeds`,
	/// and every other graph reads what one module reads, apart from the windows in `windowsLeftNil` and from
	/// `seedsWithAnOlderLamp`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passInEverySeedButTheListedOnes_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		var refusedSeeds = Set<UInt64>()
		var seedsWithAnOlderLamp = Set<UInt64>()
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			switch outcome {
			case .passed:
				break
			case .rejected:
				refusedSeeds.insert(seed)
			case let .readsOtherValues(causeLine) where causeLine.contains("reads String \"lamp of "):
				seedsWithAnOlderLamp.insert(seed)
			case .valuesNotJudged, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .readsOtherValues, .noProbes:
				Issue.record("Seed \(seed) fails: \(outcome)")
			}
		}
		#expect(refusedSeeds == Self.refusedSeeds)
		#expect(seedsWithAnOlderLamp == Self.seedsWithAnOlderLamp)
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
			let draw = GraphFuzzerRingOfLibraryTypesDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerRingOfLibraryTypesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerRingOfLibraryTypesDraw.probePaths(of: draw, windowsLeftNil: Self.windowsLeftNil[seed, default: []]).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerRingOfLibraryTypesDraw.graph(of: GraphFuzzerRingOfLibraryTypesDraw.draw(seed: $0), windowsLeftNil: windowsLeftNil[$0, default: []]) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 1_000
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 3, 5]
	/// The least graphs judged.
	private static let judgedSeedFloor = 40
	/// Seeds of the floor that SafeDI refuses though one module builds them: a `Pane` or the next `Town` reads the `Lamp` that a
	/// `House` makes on the way, and the caller of the `Room` can't hand it to the window's builder. The error says so and
	/// names the way out, to receive the `Lamp` in the `Room`.
	private static let refusedSeeds: Set<UInt64> = [1, 4, 6, 11, 12, 14, 16, 18, 24, 28, 31, 34, 35, 45, 47, 51, 54]
	/// Seeds of the floor in which a `Pane` reads an older `Lamp` than the nearest, from the second round on: a library's ring
	/// is entered at two places. The code of SafeDI 2.4.6 for it doesn’t compile.
	private static let seedsWithAnOlderLamp: Set<UInt64> = [2]
	/// The windows only if available, by street, that SafeDI leaves `nil` in the floor's seeds: their `Pane` can't be built,
	/// because the next library type of the ring asks for a `Lamp` that a `House` on the way hides. SafeDI 2.4.6 leaves them `nil` too.
	private static let windowsLeftNil: [UInt64: Set<Int>] = [
		0: [1],
		3: [2],
		5: [2],
		8: [1, 3, 4],
		9: [1, 2],
		13: [1, 3],
		15: [1, 2],
		17: [2, 4],
		19: [3, 4],
		21: [1, 2],
		22: [1],
		23: [1],
		26: [2],
		27: [1, 2],
		29: [1],
		30: [2],
		32: [1, 2],
		33: [3, 4],
		36: [1, 4, 6],
		37: [1, 2],
		38: [2, 3],
		39: [1, 2],
		41: [1, 2],
		42: [1, 2],
		43: [1, 2],
		44: [1],
		46: [2],
		48: [2],
		49: [1],
		52: [1, 2],
		55: [2],
		57: [1, 3],
		59: [1, 3],
	]
}
