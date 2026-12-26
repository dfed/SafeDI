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

/// The draw of an app's type that builds again what stands above the library call whose place another library fills
/// (`GraphFuzzerTypeBuiltAgainPastFillDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// It does without the same tests of the template as `SafeDIToolGraphFuzzerValueHandedOnDrawTests`, for the reasons that suite
/// gives.
struct SafeDIToolGraphFuzzerTypeBuiltAgainPastFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTypeBuiltAgainPastFillDraw.draw(seed: seed)
			let second = GraphFuzzerTypeBuiltAgainPastFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTypeBuiltAgainPastFillDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerTypeBuiltAgainPastFillDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerTypeBuiltAgainPastFillDraw.probePaths(of: first) == GraphFuzzerTypeBuiltAgainPastFillDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeBuiltAgainPastFillDraw.draw(seed:))
		for again in GraphFuzzerTypeBuiltAgainPastFillDraw.Again.allCases {
			for tagOwner in GraphFuzzerTypeBuiltAgainPastFillDraw.TagOwner.allCases {
				#expect(draws.contains { $0.again == again && $0.tagOwner == tagOwner && $0.isRefused == (again == .holderOfTheFilledPlace) }, "\(again), \(tagOwner)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.again == again && $0.readIsOnlyIfAvailable == isDrawn }, "\(again), only if available \(isDrawn)")
				#expect(draws.contains { $0.again == again && $0.pillowReadsFirst == isDrawn }, "\(again), pillow reads first \(isDrawn)")
			}
			for holder in [GraphFuzzerTypeBuiltAgainPastFillDraw.Holder.instantiator, .sendableInstantiator] {
				#expect(draws.contains { $0.again == again && $0.againHolder == holder }, "\(again), opened by \(holder)")
			}
		}
		#expect(draws.contains { $0.again != .holderOfTheFilledPlace && $0.isRefused }, "a value from outside the `Sendable` builder's function")
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.tagOwner != .root && $0.tagIsBuiltFirst == isDrawn }, "tag first \(isDrawn)")
		}
		for holder in GraphFuzzerTypeBuiltAgainPastFillDraw.Holder.allCases {
			#expect(draws.contains { $0.cornerHolder == holder }, "corner \(holder)")
			#expect(draws.contains { $0.tableHolder == holder }, "table \(holder)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph whose app can build the type again reads the
	/// nearest values, and SafeDI refuses every other.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeBuiltAgainPastFillDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerTypeBuiltAgainPastFillDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if draw.isRefused, case .rejected = outcome {
				continue
			}
			#expect(!draw.isRefused && outcome == .passed, "Seed \(draw.seed), which SafeDI has to \(draw.isRefused ? "refuse" : "build"), fails: \(outcome)")
		}
		#expect(outcomes.count { $0 == .passed } >= 10)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeBuiltAgainPastFillDraw.draw(seed:)).filter { !$0.isRefused }.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "type built again past a fill seed \(draw.seed)",
				modules: GraphFuzzerTypeBuiltAgainPastFillDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerTypeBuiltAgainPastFillDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another tag") },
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

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
}
