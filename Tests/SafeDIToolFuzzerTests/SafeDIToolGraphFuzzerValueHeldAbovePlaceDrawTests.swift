import Testing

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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The draw of a house whose light would only like a session that a library holds (`GraphFuzzerValueHeldAbovePlaceDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without, since the template's oracle judges the draw, and the suite's own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   each seed to pass, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor's seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerValueHeldAbovePlaceDrawTests {
	typealias Drawing = GraphFuzzerValueHeldAbovePlaceDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePath(of: first) == Drawing.probePath(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		for maker in Drawing.Maker.allCases {
			#expect(draws.contains { $0.makers.contains(maker) }, "\(maker) makes a session")
			#expect(draws.contains { !$0.makers.contains(maker) }, "\(maker) makes no session")
		}
		for opening in Drawing.Opening.allCases {
			#expect(draws.contains { $0.closetOpensHouse == opening }, "Closet opens the house by \(opening)")
			#expect(draws.contains { $0.stairOpensHouse == opening }, "Stair opens the house by \(opening)")
			#expect(draws.contains { $0.lightOpensStair == opening }, "HallLight opens the stair by \(opening)")
		}
		for holder in Drawing.BadgeHolder.allCases {
			#expect(draws.contains { $0.badgeHolder == holder }, "badge's place on \(holder)")
		}
		for receive in Drawing.Receive.allCases {
			#expect(draws.contains { $0.lightReceives == receive }, "HallLight receives the session \(receive)")
			#expect(draws.contains { $0.badgeHolder != .light && $0.shelfReceives == receive }, "Shelf receives the session \(receive)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.badgeRequiresSession == isDrawn }, "badge requires the session \(isDrawn)")
			#expect(draws.contains { $0.makersDeclareSessionFirst == isDrawn }, "session declared first \(isDrawn)")
			#expect(draws.contains { $0.stairIsDeclaredFirst == isDrawn }, "stair declared first \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI builds each graph and hands every badge the nearest session.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// Listing a session that the `HallLight` takes only if available, where the `House` holds it for certain (`SeamPlacesValuesTaken.values(atVariant:)`),
	/// hands the badge an optional one, and each of these is refused.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func rejection_isNil_forSeedsWhoseLightWouldOnlyLikeTheSession() async throws {
		for seed in Self.seedsWhoseLightWouldOnlyLikeTheSession {
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: Drawing.graph(of: Drawing.draw(seed: seed)))
			#expect(rejection == nil, "Seed \(seed)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = Self.seedsWhoseLightWouldOnlyLikeTheSession.map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = Drawing.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "value held above place seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "other sessions")],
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
	private static let floorSeedCount: UInt64 = 80

	private static let seedsWhoseLightWouldOnlyLikeTheSession: [UInt64] = [3, 8, 13, 14, 15, 18, 33, 36, 42, 45]
}
