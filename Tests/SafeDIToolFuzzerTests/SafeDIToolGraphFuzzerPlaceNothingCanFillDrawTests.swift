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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The draw of a place beneath a filling library type that nothing in the app can fill
/// (`GraphFuzzerPlaceNothingCanFillDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…` and `knownIssues_…`: `outcomes_passOrRefuseTheEmptyWindow_inTheFloorsSeeds` says which graphs the tool
///   refuses, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: that test judges every seed.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix’s own graph: `SafeDIToolLibraryPlaceNothingCanFillTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerPlaceNothingCanFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceNothingCanFillDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceNothingCanFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceNothingCanFillDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceNothingCanFillDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceNothingCanFillDraw.probePaths(of: first) == GraphFuzzerPlaceNothingCanFillDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceNothingCanFillDraw.draw(seed:))
		for maker in GraphFuzzerPlaceNothingCanFillDraw.MakerOfLamp.allCases {
			for form in GraphFuzzerPlaceNothingCanFillDraw.DenForm.allCases {
				#expect(draws.contains { $0.makerOfLamp == maker && $0.denForm == form }, "\(maker), den \(form)")
			}
		}
		for paneReadsLamp in [[true, true], [true, false], [false, true]] {
			#expect(draws.count { $0.paneReadsLamp == paneReadsLamp } >= 5, "panes that read the lamp \(paneReadsLamp)")
		}
		for barn in GraphFuzzerPlaceNothingCanFillDraw.Barn.allCases {
			for isHandedLamp in [false, true] {
				#expect(draws.count { $0.barn == barn && $0.roomIsHandedLamp == isHandedLamp } >= 2, "second parent \(barn), the first hands the lamp \(isHandedLamp)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.houseHasYard == isDrawn } >= 10, "house has a yard \(isDrawn)")
			#expect(draws.count { $0.isReversed == isDrawn } >= 10, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Where a room can’t hand a pane its lamp, its window would be `nil`
	/// without a word, as SafeDI 2.4.6 leaves it, so those seeds are refused, and the others read what one module reads.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrRefuseTheEmptyWindow_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceNothingCanFillDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerPlaceNothingCanFillDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if draw.everyRoomIsHandedLamp {
				#expect(outcome == .passed, "Seed \(draw.seed)")
			} else {
				guard case let .rejected(causeLine) = outcome else {
					Issue.record("Seed \(draw.seed) is built with an empty window: \(outcome)")
					continue
				}
				#expect(causeLine.contains("error: SafeDI cannot build `window"), "Seed \(draw.seed)")
				#expect(causeLine.contains("through a library type of another module, it would be `nil`"), "Seed \(draw.seed)")
			}
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherAnswer() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceNothingCanFillDraw.draw(seed:)).filter(\.everyRoomIsHandedLamp).prefix(3)
		#expect(draws.count == 3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "place nothing can fill seed \(draw.seed)",
				modules: GraphFuzzerPlaceNothingCanFillDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceNothingCanFillDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another answer") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another answer: \(outcome)")
				continue
			}
		}
	}

	// MARK: Rings

	@Test
	func ring_drawsEachShape_inTheFloorsSeeds() {
		let rings = (UInt64(0)..<Self.ringSeedCount).map(GraphFuzzerPlaceNothingCanFillDraw.ring(seed:))
		for towns in 1...3 {
			#expect(rings.contains { $0.towns == towns }, "\(towns) towns")
			#expect(rings.contains { $0.quietTowns == towns - 1 }, "\(towns - 1) quiet towns")
			#expect(rings.contains { $0.taskCount == towns + 1 }, "\(towns + 1) tasks")
		}
		for isDrawn in [false, true] {
			#expect(rings.contains { ($0.streetOfSquare == $0.paneNamedByNeighbor) == isDrawn }, "the neighbor’s pane belongs to the street of `Square` \(isDrawn)")
			#expect(rings.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(rings.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Whichever tasks work out the library types, and whether or not one of them names a pane that `Square` reaches only as a protocol.
	/// While SafeDI looked for a place left `nil` by the name of the type that would fill it, seeds 0, 3, 5 and 11 failed.
	@Test(arguments: UInt64(0)..<Self.ringSeedCount)
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func ring_givesLibraryTypeOneInitializer_whenNeighborAndTaskCountChange(seed: UInt64) async throws {
		let ring = GraphFuzzerPlaceNothingCanFillDraw.ring(seed: seed)
		var codeOfSquare = [String]()
		for hasNeighbor in [false, true] {
			for taskCount in [1, ring.taskCount] {
				var filesToDelete = [URL]()
				defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
				let output = try await SeamSignatureObservation.$width.withValue(taskCount) {
					try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerPlaceNothingCanFillDraw.modules(of: ring, hasNeighbor: hasNeighbor, hasRoot: false), integration: ring.integration, filesToDelete: &filesToDelete)
				}
				// The SwiftPM plugin writes a file per source, Bazel’s rule one per module.
				let files = try #require(output.modules["App"]?.generatedFiles.sorted { $0.key < $1.key }.map(\.value))
				codeOfSquare.append(files.joined(separator: "\n\n").components(separatedBy: "\n\nextension ").filter { $0.hasPrefix("\(ring.typePrefix)Square {") }.joined(separator: "\n\n"))
			}
		}
		#expect(!codeOfSquare[0].isEmpty)
		#expect(codeOfSquare == Array(repeating: codeOfSquare[0], count: 4))
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 60

	/// How many rings are judged.
	private static let ringSeedCount: UInt64 = 16
}
