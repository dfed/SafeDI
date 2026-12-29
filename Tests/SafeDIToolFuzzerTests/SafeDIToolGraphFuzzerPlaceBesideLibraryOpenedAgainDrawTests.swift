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

/// The draw of a type that builds a library type again beside a place of its own, whose fill reads what stands beside it
/// (`GraphFuzzerPlaceBesideLibraryOpenedAgainDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: SafeDI accepts every graph of the draw, and
///   the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…` and `reFindingSeeds_…`: `outcomes_pass_inTheFloorsSeeds` judges every seed of the floor.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerPlaceBesideLibraryOpenedAgainDrawTests {
	typealias Drawing = GraphFuzzerPlaceBesideLibraryOpenedAgainDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePaths(of: first) == Drawing.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		#expect(Set(draws.map(\.members)).count == 6)
		for form in Drawing.Form.allCases {
			for buildsTrolley in [false, true] {
				#expect(draws.contains { $0.form == form && $0.buildsTrolley == buildsTrolley && Self.declaresPlaceFirst(in: $0) && $0.readingOfBuiltAgain != nil }, "\(form), trolley \(buildsTrolley)")
			}
		}
		for placeForm in Drawing.PlaceForm.allCases {
			#expect(draws.count { $0.placeForm == placeForm && Self.declaresPlaceFirst(in: $0) } > 5, "place \(placeForm)")
		}
		for reading in Drawing.Reading.allCases {
			#expect(draws.contains { $0.readingOfBuiltAgain == reading }, "\(reading) of what the claw builds again")
			#expect(draws.contains { $0.readingOfTag == reading }, "\(reading) of the tag")
		}
		for form in Drawing.Form.allCases {
			#expect(draws.contains { $0.form == form && $0.engineReadsTag && Self.declaresTagLast(in: $0) }, "\(form) that leads to a reader of the tag declared after it")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	/// Where a type’s call of the library type is taken for a property that leads to a place (`TypeFactsGraph.propertiesStartingLast`),
	/// SafeDI refuses 24 of them, seeds 1, 4 and 6 first.
	/// Where that call is taken to hand on only what is declared before it (`TypeFactsGraph.carrierEdges`), it refuses 11 of them,
	/// seeds 2, 6 and 14 first.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "place beside library opened again seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: Drawing.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges: ten of each order.
	private static let floorSeedCount: UInt64 = 60

	private static func declaresTagLast(in draw: Drawing.Draw) -> Bool {
		draw.members.firstIndex(of: .builtAgain) ?? 0 < draw.members.firstIndex(of: .tag) ?? 0
	}

	private static func declaresPlaceFirst(in draw: Drawing.Draw) -> Bool {
		draw.members.firstIndex(of: .cable) ?? 0 < draw.members.firstIndex(of: .builtAgain) ?? 0
	}
}
