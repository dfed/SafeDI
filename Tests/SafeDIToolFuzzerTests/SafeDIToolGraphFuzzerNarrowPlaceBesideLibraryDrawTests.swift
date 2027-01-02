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

/// The draw of a place narrower than its library type, which the library type leads to beside another library type and
/// through it (`GraphFuzzerNarrowPlaceBesideLibraryDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `rejection_isTheDraws_inTheFloorsSeeds`
///   expects of every seed whether SafeDI accepts it, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`:
///   `outcomes_pass_inTheFloorsSeedsThatAreAccepted` expects each accepted seed of the floor to pass, and only a judged graph
///   passes. The suite names no seed that fails without the repair.
/// - `isJudged_isFalse…`: each accepted graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerNarrowPlaceBesideLibraryDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed: seed)
			let second = GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerNarrowPlaceBesideLibraryDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerNarrowPlaceBesideLibraryDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerNarrowPlaceBesideLibraryDraw.probePaths(of: first) == GraphFuzzerNarrowPlaceBesideLibraryDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed:))
		for isRefused in [false, true] {
			for declaresCarFirst in [false, true] {
				#expect(draws.count { $0.isRefused == isRefused && $0.wrapperOfGarage != nil && $0.declaresCarFirst == declaresCarFirst } >= 10, "refused \(isRefused), car first \(declaresCarFirst)")
			}
		}
		#expect(draws.count { $0.placeIsPackage && $0.wrapperOfGarage == nil } >= 10)
		for (hasRack, hasShelf) in [(true, false), (false, true), (true, true)] {
			#expect(draws.contains { ($0.wrapperOfPiston != nil) == hasRack && ($0.wrapperOfShelf != nil) == hasShelf }, "rack \(hasRack), shelf \(hasShelf)")
		}
		for wrapper in GraphFuzzerNarrowPlaceBesideLibraryDraw.Wrapper.allCases {
			#expect(draws.contains { $0.isRefused && $0.wrapperOfGarage == wrapper }, "garage \(wrapper)")
			#expect(draws.contains { $0.wrapperOfPiston == wrapper }, "piston \(wrapper)")
			#expect(draws.contains { $0.wrapperOfShelf == wrapper }, "shelf \(wrapper)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Whether SafeDI refuses each graph, with what it says, without compiling anything.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isTheDraws_inTheFloorsSeeds() async throws {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let draw = GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed: seed)
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerNarrowPlaceBesideLibraryDraw.graph(of: draw))
			#expect(rejection == GraphFuzzerNarrowPlaceBesideLibraryDraw.rejection(of: draw), "Seed \(seed)")
		}
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeedsThatAreAccepted() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed:)).filter { !$0.isRefused }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerNarrowPlaceBesideLibraryDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerNarrowPlaceBesideLibraryDraw.draw(seed:)).filter { !$0.isRefused }.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "narrow place beside library seed \(draw.seed)",
				modules: GraphFuzzerNarrowPlaceBesideLibraryDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerNarrowPlaceBesideLibraryDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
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

	/// How many seeds, from 0, the floor's batch judges: the fewest that draw ten graphs of each shape. With a further way
	/// looked up by its site alone, SafeDI accepts nine seeds it has to refuse, each of which meets the car first (10, 15, 20,
	/// 31, 41, 42, 48, 50 and 51), and their racks beside the car are `nil`.
	private static let floorSeedCount: UInt64 = 70
}
