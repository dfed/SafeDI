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

/// The draw of a library that hands the app’s value back to the app, whose class has the name of the library’s type
/// (`GraphFuzzerAppClassHandedBackByLibraryDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: `isStickerBeneathMaker` says which seeds
///   SafeDI stops, and `outcomes_pass_inTheFloorsSeeds` judges each other one.
struct SafeDIToolGraphFuzzerAppClassHandedBackByLibraryDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerAppClassHandedBackByLibraryDraw.draw(seed: seed)
			let second = GraphFuzzerAppClassHandedBackByLibraryDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerAppClassHandedBackByLibraryDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerAppClassHandedBackByLibraryDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerAppClassHandedBackByLibraryDraw.probePath(of: first) == GraphFuzzerAppClassHandedBackByLibraryDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerAppClassHandedBackByLibraryDraw.draw(seed:))
		for way in GraphFuzzerAppClassHandedBackByLibraryDraw.Way.allCases {
			let ofWay = draws.filter { $0.way == way && !$0.isStickerBeneathMaker }
			for libraryType in GraphFuzzerAppClassHandedBackByLibraryDraw.LibraryType.allCases {
				#expect(ofWay.contains { $0.libraryType == libraryType }, "\(way), \(libraryType)")
				#expect(draws.contains { $0.way == way && $0.libraryType == libraryType && $0.isStickerBeneathMaker }, "\(way), \(libraryType), made by the library")
			}
			#expect(ofWay.contains { $0.maker != .nobody }, "\(way), made beneath the sticker")
			for depth in 0...2 {
				#expect(ofWay.contains { $0.depthOfPlace == depth }, "\(way), place at \(depth)")
			}
			for isDrawn in [false, true] {
				#expect(ofWay.contains { $0.isStickerInsideFill == isDrawn }, "\(way), inside a fill \(isDrawn)")
				#expect(ofWay.contains { $0.isReadOnlyIfAvailable == isDrawn }, "\(way), only if available \(isDrawn)")
				#expect(ofWay.contains { $0.isLibraryReversed == isDrawn }, "\(way), library reversed \(isDrawn)")
				#expect(ofWay.contains { $0.isRootReversed == isDrawn }, "\(way), root reversed \(isDrawn)")
			}
			for holding in GraphFuzzerAppClassHandedBackByLibraryDraw.Holding.allCases {
				#expect(ofWay.contains { $0.holding == holding }, "\(way), \(holding)")
				#expect(way != .inTwoWays || ofWay.contains { $0.shelfHolding == holding }, "\(way), shelf \(holding)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(ofWay.contains { $0.integration == integration }, "\(way), \(integration)")
			}
		}
		for maker in [GraphFuzzerAppClassHandedBackByLibraryDraw.Maker.shelf, .home, .house, .room(1), .room(2)] {
			#expect(draws.contains { $0.maker == maker && $0.isStickerBeneathMaker }, "\(maker)")
		}
	}

	/// SafeDI refuses the seeds that `isStickerBeneathMaker` says, and no other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_refusesOnlySeedsWhoseLibraryMakesTheValue_inTheFloorsSeeds() async throws {
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerAppClassHandedBackByLibraryDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerAppClassHandedBackByLibraryDraw.graph(of: draw))
			#expect((refusal != nil) == draw.isStickerBeneathMaker, "Seed \(draw.seed): \(refusal ?? "accepted")")
			if let refusal {
				#expect(refusal.contains("`\(draw.typePrefix)Sticker`"), "Seed \(draw.seed): \(refusal)")
			}
		}
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = Self.acceptedDraws
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerAppClassHandedBackByLibraryDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.acceptedDraws.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = GraphFuzzerAppClassHandedBackByLibraryDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "app class handed back by library seed \(draw.seed)",
				modules: GraphFuzzerAppClassHandedBackByLibraryDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "none")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 200

	/// The draws of the floor’s seeds that SafeDI accepts.
	private static var acceptedDraws: [GraphFuzzerAppClassHandedBackByLibraryDraw.Draw] {
		(UInt64(0)..<floorSeedCount).map(GraphFuzzerAppClassHandedBackByLibraryDraw.draw(seed:)).filter { !$0.isStickerBeneathMaker }
	}
}
