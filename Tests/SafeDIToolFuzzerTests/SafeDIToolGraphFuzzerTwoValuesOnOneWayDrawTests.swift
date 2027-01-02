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

/// The draw of a place that a library type leads to on several ways with one or two values of one name on each
/// (`GraphFuzzerTwoValuesOnOneWayDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerTwoValuesOnOneWayDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTwoValuesOnOneWayDraw.draw(seed: seed)
			let second = GraphFuzzerTwoValuesOnOneWayDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTwoValuesOnOneWayDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerTwoValuesOnOneWayDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerTwoValuesOnOneWayDraw.probePaths(of: first) == GraphFuzzerTwoValuesOnOneWayDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerTwoValuesOnOneWayDraw.draw(seed: $0) }
		for kind in GraphFuzzerTwoValuesOnOneWayDraw.WayKind.allCases {
			for nearer in GraphFuzzerTwoValuesOnOneWayDraw.Source.allCases where nearer != .forwarded || kind.opensHolderOfNearerLamp {
				#expect(draws.contains { $0.ways.contains { $0.kind == kind && $0.nearer == nearer } }, "\(kind), nearer \(nearer)")
			}
			for outer in GraphFuzzerTwoValuesOnOneWayDraw.Source.allCases {
				#expect(draws.contains { $0.ways.contains { $0.kind == kind && $0.outer == outer } }, "\(kind), outer \(outer)")
			}
		}
		for count in 1...3 {
			#expect(draws.contains { $0.ways.count == count }, "\(count) ways")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.hallIsForwardedLamp == isDrawn }, "hall forwarded a lamp \(isDrawn)")
			#expect(draws.contains { $0.readsMock == isDrawn }, "mock \(isDrawn)")
			#expect(draws.contains { $0.hasSecondPlace == isDrawn }, "second place \(isDrawn)")
			#expect(draws.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
			#expect(draws.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn)")
			#expect(draws.contains { $0.readIsOnlyIfAvailable && $0.rootHasLamp == isDrawn }, "root’s lamp \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Whether SafeDI accepts an app doesn’t depend on which way comes first, and an app that it refuses names the reader. The other
	/// types keep their order: a `Loft` hands a `lamp` on only where it declares it before the builder that leads to the place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_isOfTheSameSeeds_inBothOrdersOfTheWays() async throws {
		var acceptedCount = 0
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTwoValuesOnOneWayDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerTwoValuesOnOneWayDraw.graph(of: draw))
			let refusalOfReversed = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerTwoValuesOnOneWayDraw.graph(of: draw.withWaysReversed))
			#expect((refusal == nil) == (refusalOfReversed == nil), "Seed \(draw.seed): \(refusal ?? "accepted") / \(refusalOfReversed ?? "accepted")")
			if let refusal {
				#expect(refusal.contains("receives `lamp: "), "Seed \(draw.seed): \(refusal)")
			} else {
				acceptedCount += 1
			}
		}
		#expect(acceptedCount >= 40, "Only \(acceptedCount) of \(Self.floorSeedCount) seeds are judged by value")
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = try await Self.acceptedDraws(among: Self.floorSeedCount)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerTwoValuesOnOneWayDraw.graph(of:)))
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
				name: "two values on one way seed \(draw.seed)",
				modules: GraphFuzzerTwoValuesOnOneWayDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerTwoValuesOnOneWayDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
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
	private static func acceptedDraws(among seedCount: UInt64) async throws -> [GraphFuzzerTwoValuesOnOneWayDraw.Draw] {
		var accepted = [GraphFuzzerTwoValuesOnOneWayDraw.Draw]()
		for draw in (UInt64(0)..<seedCount).map(GraphFuzzerTwoValuesOnOneWayDraw.draw(seed:)) where try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerTwoValuesOnOneWayDraw.graph(of: draw)) == nil {
			accepted.append(draw)
		}
		return accepted
	}
}
