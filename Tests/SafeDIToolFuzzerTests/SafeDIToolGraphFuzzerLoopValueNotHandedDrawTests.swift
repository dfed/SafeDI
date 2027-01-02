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

/// The draw of a library’s loop that can’t hand its place the value that an app’s type reads there (`GraphFuzzerLoopValueNotHandedDraw`),
/// judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…` and
///   `outcomes_pass_forTheSeeds…`: `outcomes_passOrAreRefused_inTheFloorsSeeds` expects each seed to pass or to be refused, and the
///   draw has no known issue.
struct SafeDIToolGraphFuzzerLoopValueNotHandedDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopValueNotHandedDraw.draw(seed: seed)
			let second = GraphFuzzerLoopValueNotHandedDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopValueNotHandedDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopValueNotHandedDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopValueNotHandedDraw.probePaths(of: first) == GraphFuzzerLoopValueNotHandedDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopValueNotHandedDraw.draw(seed:))
		for shape in GraphFuzzerLoopValueNotHandedDraw.Shape.allCases {
			let draws = draws.filter { $0.shape == shape }
			let entranceCounts = shape == .valueMadeOnOneWay ? 1...1 : 1...2
			for entranceCount in entranceCounts {
				#expect(draws.contains { $0.stepsByType["House", default: []].count == entranceCount }, "\(shape), \(entranceCount) entrances")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "\(shape), \(integration)")
			}
			// Each type that holds two others, in both orders, and each step by value and in a plain builder.
			let (typeWithTwoSteps, labels) = switch shape {
			case .builderReadByWhatItBuilds: ("Room", ["gate", "shed"])
			case .levelNoRoundOpened: ("Loft", ["door", "hatch"])
			case .valueMadeOnOneWay: ("Yard", ["chat", "news"])
			}
			for label in labels {
				#expect(draws.contains { $0.stepsByType[typeWithTwoSteps, default: []].count == 2 && $0.stepsByType[typeWithTwoSteps]?.first?.label.hasPrefix(label) == true }, "\(shape), \(label) first")
			}
			if shape != .valueMadeOnOneWay {
				#expect(draws.contains { $0.stepsByType[typeWithTwoSteps]?.count == 1 }, "\(shape), one step alone")
			}
			for holder in GraphFuzzerLoopValueNotHandedDraw.Holder.allCases {
				#expect(draws.contains { $0.stepsByType.values.joined().contains { $0.holder == holder } }, "\(shape), \(holder)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.shape == .levelNoRoundOpened && $0.houseMakesLamp == isDrawn }, "lamp of the house \(isDrawn)")
			#expect(draws.contains { $0.shape == .valueMadeOnOneWay && $0.houseMakesLamp == isDrawn }, "lamp of the house where one way makes another \(isDrawn)")
			#expect(draws.contains { $0.shape == .builderReadByWhatItBuilds && $0.makesValueRead("House") == isDrawn }, "builder of the house \(isDrawn)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds reads the nearest value in
	/// every round, and SafeDI goes on building those of `seedsBuilt`. Of the first 80 it once built 27 more, 20 of them with a
	/// window left `nil` or a value missing.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopValueNotHandedDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopValueNotHandedDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome, !Self.seedsBuilt.contains(draw.seed) {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = [UInt64(0), 2, 14].map(GraphFuzzerLoopValueNotHandedDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "loop value not handed seed \(draw.seed)",
				modules: GraphFuzzerLoopValueNotHandedDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopValueNotHandedDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another value") },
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

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 120

	/// The floor's seeds whose graphs SafeDI builds.
	private static let seedsBuilt: Set<UInt64> = [0, 2, 14, 24, 37, 48, 61, 66, 70, 87, 93, 94, 95, 96, 101, 103, 105, 110, 112, 113, 114, 115, 116, 117, 118, 119]
}
