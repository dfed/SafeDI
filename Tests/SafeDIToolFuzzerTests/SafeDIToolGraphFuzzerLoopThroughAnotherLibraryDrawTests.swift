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

/// The draw of a library type’s loop that comes back through another module’s library type
/// (`GraphFuzzerLoopThroughAnotherLibraryDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor’s seeds to pass, and only a judged graph passes. Without the fix of the refused loop SafeDI refuses every seed.
///   Without the fix of the root’s older lamp, `generate_refusesTheGraph…` finds that SafeDI builds every graph it expects
///   an error for.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolLibraryLoopThroughAnotherLibraryTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerLoopThroughAnotherLibraryDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: seed)
			let second = GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughAnotherLibraryDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopThroughAnotherLibraryDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopThroughAnotherLibraryDraw.probePaths(of: first) == GraphFuzzerLoopThroughAnotherLibraryDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed:))
		for beginsAtPassage in [false, true] {
			#expect(draws.count { $0.beginsAtPassage == beginsAtPassage } >= 10, "begins at a passage \(beginsAtPassage)")
			for maker in GraphFuzzerLoopThroughAnotherLibraryDraw.MakerOfLamp.allCases {
				#expect(draws.contains { $0.beginsAtPassage == beginsAtPassage && $0.makerOfLamp == maker }, "\(maker), begins at a passage \(beginsAtPassage)")
			}
		}
		for form in GraphFuzzerLoopThroughAnotherLibraryDraw.WindowForm.allCases {
			#expect(draws.count { $0.windowForm == form } >= 5, "window \(form)")
			#expect(draws.contains { $0.windowForm == form && !$0.windowIsOnlyIfAvailable }, "required window \(form)")
		}
		for cellars in 0...2 {
			#expect(draws.count { $0.cellars == cellars } >= 5, "\(cellars) cellars")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.paneFillsWindow == isDrawn } >= 10, "pane fills the window \(isDrawn)")
			#expect(draws.count { $0.rootMakesLamp == isDrawn } >= 10, "root makes the lamp \(isDrawn)")
			#expect(draws.count { $0.paneReadsLamp == isDrawn } >= 10, "pane reads the lamp \(isDrawn)")
			#expect(draws.count { $0.passageHoldsWindow == isDrawn } >= 10, "passage holds a window \(isDrawn)")
			#expect(draws.count { $0.roomHoldsSkylight == isDrawn } >= 10, "room holds a second window \(isDrawn)")
			// The shapes whose later rounds would be handed the older lamp, here with a pane that reads none.
			for rootMakesLamp in [false, true] {
				#expect(draws.count { $0.readingEarlierLamp != nil && $0.rootMakesLamp == rootMakesLamp && $0.windowIsOnlyIfAvailable == isDrawn } >= 3, "older lamp made by the root \(rootMakesLamp), window only if available \(isDrawn)")
			}
			#expect(draws.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
			for maker in GraphFuzzerLoopThroughAnotherLibraryDraw.MakerOfLamp.allCases {
				#expect(draws.contains { $0.doorIsSendable == isDrawn && $0.makerOfLamp == maker }, "\(maker), Sendable door \(isDrawn)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLoopThroughAnotherLibraryDraw.graph(of: GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// Where `House` or the root makes the older lamp and the way round another, a pane that reads the lamp is refused in every form of the
	/// window. The same graph with a pane that reads none passes above.
	@Test
	func generate_refusesTheGraph_whenThePaneReadsTheLampThatTheWayRoundMakesAnew() async throws {
		var filesToDelete = [URL]()
		defer {
			for fileToDelete in filesToDelete {
				try? FileManager.default.removeItem(at: fileToDelete)
			}
		}
		let draws = (UInt64(0)..<Self.floorSeedCount).compactMap { GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: $0).readingEarlierLamp }
		#expect(draws.count >= 15)
		var refusedSeeds = [UInt64]()
		for draw in draws {
			do {
				_ = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerLoopThroughAnotherLibraryDraw.modules(of: draw), integration: draw.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
			} catch let error as SafeDIToolMultiModuleTestError where error.moduleName == "App" && "\(error.underlyingError)".contains("error: `\(draw.typePrefix)Pane` receives `lamp: \(draw.typePrefix)Lamp`, which ") {
				refusedSeeds.append(draw.seed)
			}
		}
		#expect(refusedSeeds == draws.map(\.seed))
	}

	/// Where the door is `Sendable`, each later round gets the level of its window anew, inside the door’s function. A pane that
	/// reads a lamp which that level lacks is refused.
	@Test
	func generate_refusesTheGraph_whenThePaneReadsLampThatTheLevelBehindASendableDoorLacks() async throws {
		var filesToDelete = [URL]()
		defer {
			for fileToDelete in filesToDelete {
				try? FileManager.default.removeItem(at: fileToDelete)
			}
		}
		let draws = Self.drawsWithWindowBehindSendableDoor.filter(\.losesLampBehindSendableDoor)
		#expect(draws.count >= 10)
		// The way round makes the lamp after the level, which goes on past the lamp’s maker to the next round’s window.
		#expect(draws.count { !$0.beginsAtPassage && [.passage, .cellar].contains($0.makerOfLamp) } >= 5)
		var refusedSeeds = [UInt64]()
		for draw in draws {
			do {
				_ = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerLoopThroughAnotherLibraryDraw.modules(of: draw), integration: draw.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
			} catch let error as SafeDIToolMultiModuleTestError where error.moduleName == "App" && "\(error.underlyingError)".contains("error: `\(draw.typePrefix)Pane` receives `lamp: \(draw.typePrefix)Lamp`, which ") {
				refusedSeeds.append(draw.seed)
			}
		}
		#expect(refusedSeeds == draws.map(\.seed))
	}

	/// Every other pane behind a `Sendable` door stands in the window of each round, with the lamp of its own round.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenThePaneFillsTheWindowBehindASendableDoor() async throws {
		let draws = Self.drawsWithWindowBehindSendableDoor.filter { !$0.losesLampBehindSendableDoor }
		#expect(draws.count(where: \.paneReadsLamp) >= 10)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopThroughAnotherLibraryDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// `House` opens the loop directly and through a `Hatch`, and every round on each way has all its windows.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenHouseOpensTheLoopOnTwoWays() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).compactMap { GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: $0).openingLoopOnTwoWays }
		#expect(draws.count >= 20)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopThroughAnotherLibraryDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherLamp() async throws {
		let seeds = UInt64(0)..<3
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "loop through another library seed \(seed)",
				modules: GraphFuzzerLoopThroughAnotherLibraryDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopThroughAnotherLibraryDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another lamp: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 80

	/// Of 200 seeds, since only a fifth of them draw a `Sendable` door.
	private static let drawsWithWindowBehindSendableDoor = (UInt64(0)..<200).compactMap { GraphFuzzerLoopThroughAnotherLibraryDraw.draw(seed: $0).fillingWindowBehindSendableDoor }
}
