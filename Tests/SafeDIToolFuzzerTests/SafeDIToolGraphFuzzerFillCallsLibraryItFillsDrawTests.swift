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

/// The draw of a library type called inside what fills another’s place, whose own place the same type fills
/// (`GraphFuzzerFillCallsLibraryItFillsDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerFillCallsLibraryItFillsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillCallsLibraryItFillsDraw.draw(seed: seed)
			let second = GraphFuzzerFillCallsLibraryItFillsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillCallsLibraryItFillsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillCallsLibraryItFillsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillCallsLibraryItFillsDraw.probePaths(of: first) == GraphFuzzerFillCallsLibraryItFillsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillCallsLibraryItFillsDraw.draw(seed: $0) }
		for shape in GraphFuzzerFillCallsLibraryItFillsDraw.Shape.allCases {
			for isDrawn in [false, true] {
				for declaresInReverse in [false, true] {
					#expect(draws.contains { $0.shape == shape && $0.deskBuilderIsSendable == isDrawn && $0.declaresInReverse == declaresInReverse }, "\(shape) Sendable way back \(isDrawn) in reverse \(declaresInReverse)")
				}
				#expect(draws.contains { $0.shape == shape && $0.shadeIsOnlyIfAvailable == isDrawn }, "\(shape) only if available \(isDrawn)")
			}
			for wrapper in GraphFuzzerFillCallsLibraryItFillsDraw.Wrapper.allCases {
				#expect(draws.contains { $0.shape == shape && $0.wrapper == wrapper }, "\(shape) \(wrapper)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.shape == shape && $0.integration == integration }, "\(shape) \(integration)")
			}
		}
		for callsOneType in [false, true] {
			for declaresInReverse in [false, true] {
				#expect(draws.contains { $0.shape == .plainAndSendableCall && $0.callsOneType == callsOneType && $0.declaresInReverse == declaresInReverse }, "One type \(callsOneType) in reverse \(declaresInReverse)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Before a call led back into the fill that builds the
	/// same type, SafeDI refused seeds 3 and 6: two places, held through an instantiator, and a plain way back.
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
			let draw = GraphFuzzerFillCallsLibraryItFillsDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "fill calls library it fills seed \(seed)",
				modules: GraphFuzzerFillCallsLibraryItFillsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillCallsLibraryItFillsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none or another") },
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
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillCallsLibraryItFillsDraw.graph(of: GraphFuzzerFillCallsLibraryItFillsDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
