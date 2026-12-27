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

/// The draw of an app's root in the module of a library's own types (`GraphFuzzerRootInLibraryModuleDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_acceptsAtLeastTheFloor…`: `outcomes_judgeAtLeastTheFloor…` asks more.
struct SafeDIToolGraphFuzzerRootInLibraryModuleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRootInLibraryModuleDraw.draw(seed: seed)
			let second = GraphFuzzerRootInLibraryModuleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRootInLibraryModuleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRootInLibraryModuleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRootInLibraryModuleDraw.probePaths(of: first, inOneModule: false) == GraphFuzzerRootInLibraryModuleDraw.probePaths(of: second, inOneModule: false), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachFormOfEachAxis_inTheFirstSeeds() {
		let draws = (UInt64(0)..<Self.drawnSeedCount).map(GraphFuzzerRootInLibraryModuleDraw.draw(seed:))
		for alleyCaller in GraphFuzzerRootInLibraryModuleDraw.AlleyCaller.allCases {
			let ofCaller = draws.filter { $0.alleyCaller == alleyCaller }
			for paneIsInApp in [false, true] {
				for paneWindow in GraphFuzzerRootInLibraryModuleDraw.Form.allCases.map(GraphFuzzerRootInLibraryModuleDraw.PaneWindow.required) + [.onlyIfAvailable(isFilled: false), .onlyIfAvailable(isFilled: true)] {
					#expect(ofCaller.contains { $0.paneWindow == paneWindow && $0.paneIsInApp == paneIsInApp }, "\(alleyCaller) window \(paneWindow), pane in app \(paneIsInApp)")
				}
			}
			for lampMaker in GraphFuzzerRootInLibraryModuleDraw.LampMaker.allCases.map(Optional.some) + [nil] {
				#expect(ofCaller.contains { $0.lampMaker == lampMaker }, "\(alleyCaller) lamp made by \(String(describing: lampMaker))")
			}
			for holdsTown in [false, true] {
				#expect(ofCaller.contains { $0.demoHoldsTown == holdsTown }, "\(alleyCaller) holds a town \(holdsTown)")
				#expect(ofCaller.contains { $0.appOpensTownThroughMall == holdsTown }, "\(alleyCaller) app opens the town through another type \(holdsTown)")
			}
		}
		for form in GraphFuzzerRootInLibraryModuleDraw.Form.allCases {
			#expect(draws.contains { $0.houseForm == form }, "house \(form)")
			#expect(draws.contains { $0.ventForm == form }, "vent \(form)")
			#expect(draws.contains { $0.streetForm == form }, "street \(form)")
		}
		for form in [GraphFuzzerRootInLibraryModuleDraw.Form.builder, .sendableBuilder] {
			#expect(draws.contains { $0.shedForm == form }, "shed \(form)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// What the probes expect is what the same types read in one module, where no place and no library type exists.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func expectations_areWhatOneModuleReads_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerRootInLibraryModuleDraw.graph(of: GraphFuzzerRootInLibraryModuleDraw.draw(seed: $0), inOneModule: true) })
		for (seed, outcome) in outcomes.enumerated() {
			#expect(outcome == .passed, "Seed \(seed): \(outcome)")
		}
	}

	/// Whether SafeDI builds a graph never depends on the order in which its types declare their properties.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsBothPropertyOrdersOrNeither_inTheFloorsSeeds() async throws {
		for var draw in (0..<Self.floorSeedCount).map(GraphFuzzerRootInLibraryModuleDraw.draw(seed:)) {
			let isAccepted = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerRootInLibraryModuleDraw.graph(of: draw))
			draw.propertiesAreReversed.toggle()
			let isAcceptedInTheOtherOrder = try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerRootInLibraryModuleDraw.graph(of: draw))
			#expect(isAccepted == isAcceptedInTheOtherOrder, "Seed \(draw.seed) is refused in one order of its properties alone: \(draw)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI refuses exactly the graphs in `refusedSeeds`,
	/// and every other graph reads what one module reads.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passInEverySeedButTheListedOnes_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			if case let .generatedCodeDoesNotCompile(causeLine) = outcome, causeLine.contains("has no member '__safeDI_") {
				#expect(Self.seedsThatDoNotCompile.contains(seed), "Seed \(seed) fails: \(outcome)")
				continue
			}
			#expect(!Self.seedsThatDoNotCompile.contains(seed), "Seed \(seed) compiles now")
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
			let draw = GraphFuzzerRootInLibraryModuleDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "seed \(seed)",
				modules: GraphFuzzerRootInLibraryModuleDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerRootInLibraryModuleDraw.probePaths(of: draw, inOneModule: false).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no value") },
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerRootInLibraryModuleDraw.graph(of: GraphFuzzerRootInLibraryModuleDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// How many seeds, from 0, draw each shape. They aren’t compiled.
	private static let drawnSeedCount: UInt64 = 1_000
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 3]
	/// The least graphs judged.
	private static let judgedSeedFloor = 40
	/// Seeds of the floor whose code doesn’t compile: as the SwiftPM plugin runs the tool, the app's run works out `Town`'s
	/// initializer without `Demo` and names another than the library's run wrote. The code of SafeDI 2.4.6 doesn’t either.
	private static let seedsThatDoNotCompile: Set<UInt64> = [17, 31, 40, 44, 51, 55]
	/// Seeds of the floor that SafeDI refuses though one module builds them: `Pane` reads the `Lamp` that `House` or `Town` makes
	/// on the way, and the caller of `Room` can't hand it to the window's builder. The error says so and names the way out.
	private static let refusedSeeds: Set<UInt64> = [2, 23, 37, 43, 46, 47, 48, 49, 52]
}
