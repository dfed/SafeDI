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

/// The draw of an app and a library that each declare a library type of one name (`GraphFuzzerLibraryTypeNameOfAppDraw`),
/// judged by the template’s oracle (`GraphFuzzerTemplateOracle`). While `LoopValueWalk` went by names, SafeDI stopped 38 of
/// the floor’s seeds though their places are filled (1, 2 and 4 are the first), and built 11, 13, 76, 93 and 115, whose place
/// stays `nil`.
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…` and `outcomes_pass_forTheSeeds…`:
///   none has a known issue, and `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerLibraryTypeNameOfAppDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryTypeNameOfAppDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryTypeNameOfAppDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryTypeNameOfAppDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryTypeNameOfAppDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryTypeNameOfAppDraw.probePath(of: first) == GraphFuzzerLibraryTypeNameOfAppDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryTypeNameOfAppDraw.draw(seed:))
		for filler in [GraphFuzzerLibraryTypeNameOfAppDraw.Filler.shop, .yard] {
			for holding in GraphFuzzerLibraryTypeNameOfAppDraw.Holding.allCases {
				for isDrawn in [false, true] {
					let ofHolding = draws.filter { $0.filler == filler && $0.holding == holding }
					#expect(ofHolding.contains { $0.isPlaceBeneathTower == isDrawn }, "\(filler), \(holding), place beneath the tower \(isDrawn)")
					#expect(ofHolding.contains { $0.isPlaceRequired == isDrawn }, "\(filler), \(holding), required \(isDrawn)")
					#expect(ofHolding.contains { $0.isPorchLibraryType == isDrawn }, "\(filler), \(holding), porch a library type \(isDrawn)")
					#expect(ofHolding.contains { $0.isReversed == isDrawn }, "\(filler), \(holding), reversed \(isDrawn)")
				}
			}
			for ownTower in GraphFuzzerLibraryTypeNameOfAppDraw.OwnTower.allCases {
				#expect(draws.contains { $0.filler == filler && $0.ownTower == ownTower && $0.ownTowerLeadsToMall }, "\(filler), \(ownTower) above the mall")
				#expect(ownTower == .root || draws.contains { $0.filler == filler && $0.ownTower == ownTower && !$0.ownTowerLeadsToMall }, "\(filler), \(ownTower) beside the mall")
			}
		}
		for ownTower in GraphFuzzerLibraryTypeNameOfAppDraw.OwnTower.allCases {
			#expect(draws.contains { $0.filler == .app && $0.ownTower == ownTower }, "filled by the app, \(ownTower)")
		}
	}

	/// SafeDI refuses the seeds whose place its code would leave empty, and no other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_refusesOnlySeedsWhosePlaceWouldStayEmpty_inTheFloorsSeeds() async throws {
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryTypeNameOfAppDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerLibraryTypeNameOfAppDraw.graph(of: draw))
			let prefix = draw.typePrefix
			#expect(refusal == (draw.isRefused
					? "error: SafeDI cannot build `banner` of `\(prefix)Tower` everywhere: on some way to `\(prefix)Tower` through a library type of another module, it would be `nil`, although `\(prefix)SaleBanner` fulfills it. This `\(prefix)Tower` isn’t the one that module `App` declares, but another type of that name, and SafeDI doesn’t tell the two apart everywhere. First rename one of them."
					: nil), "Seed \(draw.seed)")
		}
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = Self.acceptedDraws
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLibraryTypeNameOfAppDraw.graph(of:)))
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
			let probePath = GraphFuzzerLibraryTypeNameOfAppDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "library type name of app seed \(draw.seed)",
				modules: GraphFuzzerLibraryTypeNameOfAppDraw.modules(of: draw),
				isToldOfModulesBeneath: true,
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
	private static let floorSeedCount: UInt64 = 120

	/// The draws of the floor’s seeds that SafeDI accepts.
	private static var acceptedDraws: [GraphFuzzerLibraryTypeNameOfAppDraw.Draw] {
		(UInt64(0)..<floorSeedCount).map(GraphFuzzerLibraryTypeNameOfAppDraw.draw(seed:)).filter { !$0.isRefused }
	}
}
