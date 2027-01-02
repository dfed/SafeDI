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

import Testing
@testable import SafeDIToolTestSupport

/// The draw of a library’s loop that makes a value anew which its type receives from the app
/// (`GraphFuzzerValueRemadeOnLibraryLoopDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerValueRemadeOnLibraryLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValueRemadeOnLibraryLoopDraw.draw(seed: seed)
			let second = GraphFuzzerValueRemadeOnLibraryLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValueRemadeOnLibraryLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValueRemadeOnLibraryLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValueRemadeOnLibraryLoopDraw.probePaths(of: first) == GraphFuzzerValueRemadeOnLibraryLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerValueRemadeOnLibraryLoopDraw.draw(seed: $0) }
		// A later round’s `Printer` had the app’s token only where `Page` has one of its own, so each other choice is drawn there.
		let wrongOnce = draws.filter { $0.pageToken != .none }
		#expect(wrongOnce.count >= 20)
		for pageToken in GraphFuzzerValueRemadeOnLibraryLoopDraw.PageToken.allCases {
			#expect(draws.contains { $0.pageToken == pageToken }, "\(pageToken)")
		}
		for isDrawn in [false, true] {
			#expect(wrongOnce.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn)")
			#expect(wrongOnce.contains { $0.rootMakesTokenLazily == isDrawn }, "lazy in the root \(isDrawn)")
			for isPageSendable in [false, true] {
				#expect(wrongOnce.contains { $0.albumBuilderIsSendable == isDrawn && $0.pageBuilderIsSendable == isPageSendable }, "Sendable album \(isDrawn), page \(isPageSendable)")
			}
		}
		for albumRead in GraphFuzzerValueRemadeOnLibraryLoopDraw.AlbumRead.allCases {
			#expect(wrongOnce.contains { $0.albumRead == albumRead }, "\(albumRead)")
		}
		for placeForm in GraphFuzzerValueRemadeOnLibraryLoopDraw.PlaceForm.allCases {
			#expect(wrongOnce.contains { $0.placeForm == placeForm }, "\(placeForm)")
		}
		for printerRead in GraphFuzzerValueRemadeOnLibraryLoopDraw.PrinterRead.allCases {
			#expect(wrongOnce.contains { $0.printerRead == printerRead }, "\(printerRead)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(wrongOnce.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. 31 of them once read
	/// the app’s token in a later round.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: false)
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: true)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheProbeExpectsAnotherValue() async throws {
		let seeds = UInt64(0)..<5
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerValueRemadeOnLibraryLoopDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "value remade on library loop seed \(seed)",
				modules: GraphFuzzerValueRemadeOnLibraryLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerValueRemadeOnLibraryLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "0 right") },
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

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 48

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerValueRemadeOnLibraryLoopDraw.graph(of: GraphFuzzerValueRemadeOnLibraryLoopDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
