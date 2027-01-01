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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The draw of values that a type of a library’s loop would like and that aren’t there on every way (`GraphFuzzerValueWantedInLibraryLoopDraw`), judged
/// by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without, since the template's oracle judges the draw, and the suite's own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_passOrAreRefused_inTheFloorsSeeds`
///   expects each seed to pass or to be refused, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor's seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerValueWantedInLibraryLoopDrawTests {
	typealias Drawing = GraphFuzzerValueWantedInLibraryLoopDraw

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
		for wanted in Drawing.Wanted.allCases {
			for titleRenames in [false, true] {
				#expect(draws.contains { $0.wanted == wanted && $0.titleRenames == titleRenames }, "\(wanted), renamed \(titleRenames)")
			}
		}
		for screen in Drawing.Screen.allCases {
			#expect(draws.contains { $0.titleHolder == screen }, "the title stands in \(screen)")
			#expect(draws.contains { $0.makesStamp[screen.rawValue] }, "\(screen) makes a stamp")
			for step in Drawing.Step.allCases {
				#expect(draws.contains { $0.steps[screen.rawValue] == step }, "\(screen) opens the next by \(step)")
			}
		}
		for mocks in Drawing.Mocks.allCases {
			#expect(draws.contains { $0.mocks == mocks }, "public mocks of \(mocks)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.ribbonReceives == isDrawn }, "the ribbon receives the value \(isDrawn)")
			#expect(draws.contains { $0.reversesDeclarations == isDrawn }, "declarations are reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each `Title`, and each `Ribbon` in its place, holds the value of its round or none.
	/// SafeDI refuses only graphs whose `Ribbon`, a type of the app, receives a value that the library’s places aren’t told of.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .rejected = outcome else {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
				continue
			}
			#expect(draw.ribbonReceives, "Seed \(draw.seed) is refused: \(outcome)")
		}
		#expect(outcomes.count { $0 == .passed } >= 40)
	}

	/// The oracle fails a graph whose probes expect what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:)).filter { !$0.ribbonReceives }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "value wanted in library loop seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: Drawing.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by probes that expect other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges. Seeds 3, 4, 5, 10, 26, 47 and 53 fail where a level says that a value received under another
	/// name is always there.
	private static let floorSeedCount: UInt64 = 60
}
