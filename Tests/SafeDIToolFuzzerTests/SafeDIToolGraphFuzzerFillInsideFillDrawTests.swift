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

/// The draw of a library’s place that is filled inside another fill, in a loop (`GraphFuzzerFillInsideFillDraw`), judged by the
/// template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerFillInsideFillDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillInsideFillDraw.draw(seed: seed)
			let second = GraphFuzzerFillInsideFillDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillInsideFillDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillInsideFillDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillInsideFillDraw.probePaths(of: first) == GraphFuzzerFillInsideFillDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillInsideFillDraw.draw(seed: $0) }
		for suiteLamp in [GraphFuzzerFillInsideFillDraw.Source.forwarded, .built] {
			for hallLamp in GraphFuzzerFillInsideFillDraw.Source.allCases {
				#expect(draws.contains { $0.suiteLamp == suiteLamp && $0.hallLamp == hallLamp }, "suite \(suiteLamp), hall \(hallLamp)")
			}
		}
		for viewHolder in GraphFuzzerFillInsideFillDraw.Holder.allCases {
			for pictureHolder in GraphFuzzerFillInsideFillDraw.Holder.allCases {
				#expect(draws.contains { $0.viewHolder == viewHolder && $0.pictureHolder == pictureHolder }, "view \(viewHolder), picture \(pictureHolder)")
			}
		}
		for between in GraphFuzzerFillInsideFillDraw.Between.allCases {
			for isReversed in [false, true] {
				#expect(draws.contains { $0.between == between && $0.isReversed[3] == isReversed }, "\(between), view reversed \(isReversed)")
			}
		}
		for readsOnlyIfAvailable in [nil, false, true] {
			#expect(draws.contains { $0.pictureReadsOnlyIfAvailable == readsOnlyIfAvailable }, "picture reads \(String(describing: readsOnlyIfAvailable))")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.viewReadsOnlyIfAvailable == isDrawn }, "view reads only if available \(isDrawn)")
			#expect(draws.contains { $0.rootHasLamp == isDrawn }, "root’s lamp \(isDrawn)")
			#expect(draws.contains { $0.isHallBuiltAtOnce == isDrawn }, "hall at once \(isDrawn)")
			#expect(draws.contains { $0.isSuiteBuilderSendable == isDrawn }, "`Sendable` suite builder \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Whether SafeDI accepts an app doesn’t depend on the order of properties, and an app that it refuses names the reader.
	///
	/// The count is exact, so that an app which SafeDI refuses anew shows, though no value of it is wrong.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isOfTheSameSeeds_inBothOrdersOfTheProperties() async throws {
		var acceptedCount = 0
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerFillInsideFillDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerFillInsideFillDraw.graph(of: draw))
			let refusalOfReversed = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerFillInsideFillDraw.graph(of: draw.withPropertiesReversed))
			#expect((refusal == nil) == (refusalOfReversed == nil), "Seed \(draw.seed): \(refusal ?? "accepted") / \(refusalOfReversed ?? "accepted")")
			if let refusal {
				#expect(refusal.contains("receives `lamp: "), "Seed \(draw.seed): \(refusal)")
			} else {
				acceptedCount += 1
			}
		}
		#expect(acceptedCount == 109)
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = try await Self.acceptedDraws(among: Self.floorSeedCount)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerFillInsideFillDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = try await Self.acceptedDraws(among: 15).prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "fill inside fill seed \(draw.seed)",
				modules: GraphFuzzerFillInsideFillDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillInsideFillDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
			)
		})
		#expect(!outcomes.isEmpty)
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 150

	/// The draws of the first `seedCount` seeds that SafeDI accepts.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func acceptedDraws(among seedCount: UInt64) async throws -> [GraphFuzzerFillInsideFillDraw.Draw] {
		var accepted = [GraphFuzzerFillInsideFillDraw.Draw]()
		for draw in (UInt64(0)..<seedCount).map(GraphFuzzerFillInsideFillDraw.draw(seed:)) where try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerFillInsideFillDraw.graph(of: draw)) == nil {
			accepted.append(draw)
		}
		return accepted
	}
}
