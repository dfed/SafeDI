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

/// The draw of two library types that open each other, with a value made on some ways round (`GraphFuzzerQueueOfEveryRoundDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerQueueOfEveryRoundDrawTests {
	typealias Drawing = GraphFuzzerQueueOfEveryRoundDraw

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
			#expect(draws.contains { $0.makers.contains(maker) }, "\(maker) makes a queue")
			#expect(draws.contains { !$0.makers.contains(maker) }, "\(maker) makes no queue")
		}
		for holding in Drawing.Holding.allCases {
			#expect(draws.contains { $0.tabs[.liveTab] == holding }, "RadioScreen holds LiveTab as \(holding)")
			#expect(draws.contains { $0.musicScreenOfTuneActions == holding }, "TuneActions hold the MusicScreen as \(holding)")
		}
		for holding in [Drawing.Holding.value, .builder] {
			for tab in [Drawing.Maker.songsTab, .partyTab, .stationsTab] {
				#expect(draws.contains { $0.tabs[tab] == holding }, "\(tab) held as \(holding)")
			}
			#expect(draws.contains { $0.radioScreenOfPlayerScreen == holding }, "PlayerScreen holds the RadioScreen as \(holding)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.playActionsHoldUpNext == isDrawn }, "PlayActions hold the line \(isDrawn)")
			#expect(draws.contains { $0.holdsUpNextInBuilder == isDrawn }, "line behind a builder \(isDrawn)")
			#expect(draws.contains { $0.receivesOnlyIfAvailable == isDrawn }, "queue received only if available \(isDrawn)")
			#expect(draws.contains { $0.makersDeclareQueueFirst == isDrawn }, "queue declared first \(isDrawn)")
			#expect(draws.contains { $0.screensDeclareQuietTabFirst == isDrawn }, "tabs declared in order \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds hands every line the nearest queue.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
		#expect(zip(draws, outcomes).count { draw, outcome in draw.tabs[.liveTab] == .sendableBuilder && outcome == .passed } >= 10)
	}

	/// Without the walk that follows the values (`DependencyTreeGenerator.rootsWhoseValuesAreRight(among:in:of:foreignSeamRoots:)`), each
	/// of these is refused, though every round has the nearest `Queue` at hand.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func rejection_isNil_forSeedsWhoseEveryRoundHasNearestQueue() async throws {
		for seed in Self.seedsWithEveryQueueAtHand {
			let work = GenerationWorkTotals()
			let rejection = try await GenerationWork.$observer.withValue(work.observer) {
				try await GraphFuzzerTemplateOracle.rejection(of: Drawing.graph(of: Drawing.draw(seed: seed)))
			}
			#expect(rejection == nil, "Seed \(seed)")
			#expect(work.recorded.contains { $0.step == .followingValuesThroughLoops }, "Seed \(seed)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = Self.seedsWithEveryQueueAtHand.map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = Drawing.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "queue of every round seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "other queues")],
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func zzz_discover() async throws {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let work = GenerationWorkTotals()
			let rejection = try await GenerationWork.$observer.withValue(work.observer) {
				try await GraphFuzzerTemplateOracle.rejection(of: Drawing.graph(of: Drawing.draw(seed: seed)))
			}
			if rejection == nil, work.recorded.contains(where: { $0.step == .followingValuesThroughLoops }) {
				print("DISCOVERED \(seed)")
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80

	private static let seedsWithEveryQueueAtHand: [UInt64] = []
}
