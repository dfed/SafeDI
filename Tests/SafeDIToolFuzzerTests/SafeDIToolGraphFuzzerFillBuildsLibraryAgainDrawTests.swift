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

/// The draw of a place that two ways of a fill lead to, where another fill of the call builds the library type again
/// (`GraphFuzzerFillBuildsLibraryAgainDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerFillBuildsLibraryAgainDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillBuildsLibraryAgainDraw.draw(seed: seed)
			let second = GraphFuzzerFillBuildsLibraryAgainDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillBuildsLibraryAgainDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillBuildsLibraryAgainDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillBuildsLibraryAgainDraw.probePaths(of: first) == GraphFuzzerFillBuildsLibraryAgainDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillBuildsLibraryAgainDraw.draw(seed: $0) }
		for wayBack in GraphFuzzerFillBuildsLibraryAgainDraw.WayBack.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.wayBack == wayBack && $0.cupboardHoldsBuilders == isDrawn }, "\(wayBack) through instantiators \(isDrawn)")
				#expect(draws.contains { $0.wayBack == wayBack && $0.cupboardBindsLamp == isDrawn && $0.leftBindsLamp }, "\(wayBack) cupboard binds \(isDrawn)")
				#expect(draws.contains { $0.wayBack == wayBack && $0.leftBindsLamp && $0.drawerDeclaresLeftFirst == isDrawn }, "\(wayBack) left first \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.wayBack == wayBack && $0.integration == integration }, "\(wayBack) \(integration)")
			}
		}
		for above in GraphFuzzerFillBuildsLibraryAgainDraw.Above.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.above == above && $0.leftBindsLamp == isDrawn }, "\(above) left binds \(isDrawn)")
			}
			#expect(draws.contains { $0.above == above && $0.readIsOnlyIfAvailable }, "\(above) only if available")
			#expect(draws.contains { $0.above == above && !$0.readIsOnlyIfAvailable } == (above != .nothing), "\(above) required")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.leftBindsLamp && $0.leftBindsLampFirst == isDrawn }, "left binds first \(isDrawn)")
			#expect(draws.contains { $0.hallDeclaresPlaceFirst == isDrawn }, "place first \(isDrawn)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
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
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let seeds = UInt64(0)..<5
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerFillBuildsLibraryAgainDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "fill builds library again seed \(seed)",
				modules: GraphFuzzerFillBuildsLibraryAgainDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillBuildsLibraryAgainDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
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

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillBuildsLibraryAgainDraw.graph(of: GraphFuzzerFillBuildsLibraryAgainDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
