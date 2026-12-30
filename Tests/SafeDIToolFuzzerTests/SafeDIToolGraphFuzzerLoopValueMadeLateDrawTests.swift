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

/// The draw of a library's loop whose types make a value before or after what leads round (`GraphFuzzerLoopValueMadeLateDraw`),
/// judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without, since the template's oracle judges the draw, and the suite's own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_passOrAreRefused_inTheFloorsSeeds`
///   expects each seed to pass or to be refused, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor's seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLoopValueMadeLateDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopValueMadeLateDraw.draw(seed: seed)
			let second = GraphFuzzerLoopValueMadeLateDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopValueMadeLateDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopValueMadeLateDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopValueMadeLateDraw.probePaths(of: first) == GraphFuzzerLoopValueMadeLateDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopValueMadeLateDraw.draw(seed:))
		for owner in GraphFuzzerLoopValueMadeLateDraw.PlaceOwner.allCases {
			for maker in GraphFuzzerLoopValueMadeLateDraw.Maker.allCases {
				#expect(draws.contains { $0.owner == owner && $0.hall == maker }, "\(owner), hall makes: \(maker)")
				#expect(draws.contains { $0.owner == owner && $0.room == maker }, "\(owner), room makes: \(maker)")
			}
			for entranceCount in 1...2 {
				#expect(draws.contains { $0.owner == owner && $0.entrances.count == entranceCount }, "\(owner), \(entranceCount) entrances")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.owner == owner && $0.ownerComesFirst == isDrawn }, "\(owner), owner first \(isDrawn)")
				#expect(draws.contains { $0.owner == owner && $0.readIsOnlyIfAvailable == isDrawn }, "\(owner), only if available \(isDrawn)")
				#expect(draws.contains { $0.owner == owner && $0.fillLeadsBack == isDrawn }, "\(owner), fill leads back \(isDrawn)")
			}
		}
		for type in GraphFuzzerLoopValueMadeLateDraw.LoopType.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.entrances.contains(type) == isDrawn }, "enters at \(type) \(isDrawn)")
				#expect(draws.contains { $0.builderSteps.contains(type) == isDrawn }, "\(type) opens a builder \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { ($0.positionOfHousesLamp == 0) == isDrawn }, "House's lamp first \(isDrawn)")
			#expect(draws.contains { $0.entranceIsBuilder.contains(isDrawn) }, "entrance in a builder \(isDrawn)")
			#expect(draws.contains { $0.isSendable == isDrawn }, "`Sendable` builders \(isDrawn)")
			#expect(draws.contains { $0.lampIsLazy == isDrawn }, "lazy lamp \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds reads the nearest value in
	/// every round.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopValueMadeLateDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopValueMadeLateDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
		#expect(outcomes.count { $0 == .passed } >= 30)
		#expect(zip(draws, outcomes).count { draw, outcome in draw.fillLeadsBack && outcome == .passed } >= 10)
	}

	/// `Pole`, at the place of another library type, leads back into the loop, whose own steps stand in `Sendable` builders. Both
	/// graphs were refused as if the round's lamp were out of reach.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenFillOfAnotherLibraryLeadsBackIntoTheLoop() async throws {
		let draws = [UInt64(169), 1_094].map(GraphFuzzerLoopValueMadeLateDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopValueMadeLateDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(draw.fillLeadsBack && draw.isSendable, "Seed \(draw.seed) no longer draws the shape")
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// `House` enters the loop at the type that makes its lamp late and at the one that leads there. The next round’s level has
	/// to take the lamp of its round, which no level did before each of the two ways into the loop was looked at.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenHouseEntersTheLoopAtTheLateMakerAndAtTheTypeThatLeadsThere() async throws {
		let draws = [UInt64(2_954), 3_147, 7_884, 8_132, 9_097, 12_746].map(GraphFuzzerLoopValueMadeLateDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLoopValueMadeLateDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(Set(draw.entrances) == [.room, .hall] && draw.hall == .afterTheNextType, "Seed \(draw.seed) no longer draws the shape")
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopValueMadeLateDraw.draw(seed:)).filter { $0.hall == .no && $0.room == .no && !$0.isSendable }.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "loop value made late seed \(draw.seed)",
				modules: GraphFuzzerLoopValueMadeLateDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopValueMadeLateDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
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
}
