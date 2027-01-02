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

import Foundation
import Testing
@testable import SafeDIToolTestSupport

/// The draw of a type that takes a value only if available as a double optional
/// (`GraphFuzzerDoubleOptionalDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: the draw knows which seeds SafeDI
///   stops and with what (`GraphFuzzerDoubleOptionalDraw.Draw.error`), and `outcomes_pass_inTheFloorsSeedsThatSafeDIBuilds` judges
///   each of the others.
struct SafeDIToolGraphFuzzerDoubleOptionalDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerDoubleOptionalDraw.draw(seed: seed)
			let second = GraphFuzzerDoubleOptionalDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerDoubleOptionalDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerDoubleOptionalDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerDoubleOptionalDraw.probePath(of: first) == GraphFuzzerDoubleOptionalDraw.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		typealias Fixture = GraphFuzzerDoubleOptionalDraw
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Fixture.draw(seed:))
		for source in Fixture.Source.allCases {
			let doubles = draws.filter { $0.source == source && $0.spelling != .single }
			for isDrawn in [false, true] {
				#expect(doubles.contains { $0.hallDeclaresPanelFirst == isDrawn && !$0.isRenamed }, "\(source), panel first \(isDrawn)")
				#expect(doubles.contains { $0.hasRow == isDrawn }, "\(source), row \(isDrawn)")
				#expect(doubles.contains { $0.isRenamed == isDrawn }, "\(source), renamed \(isDrawn)")
				#expect(doubles.contains { $0.hasGuest == isDrawn && !$0.isRenamed && $0.error == nil }, "\(source), guest \(isDrawn)")
				#expect(doubles.contains { $0.panelHasOwnTree == isDrawn }, "\(source), own tree \(isDrawn)")
				#expect(doubles.contains { $0.panelIsOnShelf == isDrawn && !$0.forwardedHallHasOwnTree }, "\(source), on a shelf \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(doubles.contains { $0.integration == integration && !$0.panelIsOnShelf }, "\(source), \(integration)")
				#expect(doubles.contains { $0.integration == integration && $0.panelIsOnShelf }, "\(source), on a shelf, \(integration)")
			}
		}
		for spelling in Fixture.Spelling.allCases {
			#expect(draws.contains { $0.spelling == spelling && $0.isErased }, "\(spelling), erased")
			#expect(draws.contains { $0.spelling == spelling && !$0.isErased }, "\(spelling), class")
			#expect(draws.contains { $0.spelling == spelling && $0.isMock }, "\(spelling), mock")
		}
		for holding in Fixture.Holding.allCases {
			#expect(draws.contains { $0.panelHolding == holding && $0.takesPlainValueAsDoubleOptional }, "\(holding)")
		}
		for siblings in Fixture.Siblings.allCases {
			for lampIsFirst in [false, true] {
				#expect(draws.count { $0.siblings == siblings && $0.hallDeclaresLampFirst == lampIsFirst } >= 10, "\(siblings), lamp first \(lampIsFirst)")
			}
		}
		for source in Fixture.Source.allCases where source.isForwarded {
			#expect(draws.contains { $0.source == source && $0.spelling != .single && $0.forwardedHallHasOwnTree }, "\(source), to a library’s type")
		}
		// The shape that SafeDI filled with `nil` without a word, although the value stands above.
		#expect(draws.count { $0.takesPlainValueAsDoubleOptional && $0.error == nil && !$0.isRenamed } >= 20)
		#expect(draws.count { $0.error != nil && $0.isRenamed } >= 5)
		#expect(draws.count { $0.error != nil && !$0.isRenamed } >= 5)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isTheDrawsError_inTheFloorsSeeds() async throws {
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerDoubleOptionalDraw.draw(seed:)) {
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerDoubleOptionalDraw.graph(of: draw))
			// The line starts with the property’s file, line and column.
			let message = rejection.map { $0.components(separatedBy: ": error: ").dropFirst().joined(separator: ": error: ") }
			#expect(message == draw.error, "Seed \(draw.seed)")
		}
	}

	/// Judges every seed of the floor that SafeDI builds, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeedsThatSafeDIBuilds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerDoubleOptionalDraw.draw(seed:)).filter { $0.error == nil }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerDoubleOptionalDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = (UInt64(0)..<10).map(GraphFuzzerDoubleOptionalDraw.draw(seed:)).filter { $0.error == nil && !$0.takesPlainValueAsDoubleOptional }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = GraphFuzzerDoubleOptionalDraw.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "double optional seed \(draw.seed)",
				modules: GraphFuzzerDoubleOptionalDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "another")],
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
	private static let floorSeedCount: UInt64 = 400
}
