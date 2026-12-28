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

/// The draw of a library’s loop through a fill that also leads back without it, with one place of the app’s on both ways
/// (`GraphFuzzerLoopBesideItselfDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerLoopBesideItselfDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopBesideItselfDraw.draw(seed: seed)
			let second = GraphFuzzerLoopBesideItselfDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopBesideItselfDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopBesideItselfDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopBesideItselfDraw.probePaths(of: first) == GraphFuzzerLoopBesideItselfDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLoopBesideItselfDraw.draw(seed: $0) }
		// The order of the properties decided whether SafeDI refused these apps, so each other choice is drawn in both.
		for shape in GraphFuzzerLoopBesideItselfDraw.Shape.allCases {
			for isReversed in [false, true] {
				let draws = draws.filter { $0.shape == shape && $0.declaresPropertiesInReverse == isReversed }
				let order = "\(shape), reversed \(isReversed)"
				for isDrawn in [false, true] {
					#expect(draws.contains { $0.titleIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn), \(order)")
				}
				for integration in MultiModuleIntegration.allCases {
					#expect(draws.contains { $0.integration == integration }, "\(integration), \(order)")
				}
			}
			let draws = draws.filter { $0.shape == shape }
			for holding in GraphFuzzerLoopBesideItselfDraw.Holding.allCases {
				let isDrawnBeside = draws.contains { $0.beside == holding }
				let isDrawnInner = draws.contains { $0.inner == holding }
				let isDrawnBoard = draws.contains { $0.board == holding }
				let isDrawnBack = draws.contains { $0.back == holding }
				let isSendable = holding == .sendableBuilder
				let isBuilder = holding == .builder || isSendable
				let expected = switch shape {
				case .nested: (beside: true, inner: isBuilder, back: holding != .lazy)
				case .besideItself: (beside: !isSendable, inner: !isSendable, back: true)
				case .madeAnew: (beside: holding == .lazy || holding == .builder, inner: isBuilder, back: holding != .value)
				}
				#expect(isDrawnBeside == expected.beside, "beside \(holding), \(shape)")
				#expect(isDrawnInner == expected.inner, "inner \(holding), \(shape)")
				#expect(isDrawnBoard == (holding != .value), "board \(holding), \(shape)")
				#expect(isDrawnBack == expected.back, "back \(holding), \(shape)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. SafeDI once refused those whose types met the loop first
	/// where fewer of its types stood above, and those whose level a thread-safe function made anew without the title.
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
			let draw = GraphFuzzerLoopBesideItselfDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "loop beside itself seed \(seed)",
				modules: GraphFuzzerLoopBesideItselfDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopBesideItselfDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none of 3") },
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
	private static let floorSeedCount: UInt64 = 72

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLoopBesideItselfDraw.graph(of: GraphFuzzerLoopBesideItselfDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
