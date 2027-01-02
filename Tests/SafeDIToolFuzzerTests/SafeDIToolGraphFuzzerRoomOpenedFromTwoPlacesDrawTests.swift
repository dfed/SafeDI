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

/// The draw of a library's screen that is opened from two places (`GraphFuzzerRoomOpenedFromTwoPlacesDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerRoomOpenedFromTwoPlacesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed: seed)
			let second = GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRoomOpenedFromTwoPlacesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRoomOpenedFromTwoPlacesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRoomOpenedFromTwoPlacesDraw.probePaths(of: first) == GraphFuzzerRoomOpenedFromTwoPlacesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed:))
		for first in GraphFuzzerRoomOpenedFromTwoPlacesDraw.HouseMember.allCases {
			#expect(draws.contains { $0.houseMembers.first == first }, "House declares \(first) first")
			#expect(draws.contains { $0.houseMembers.last == first }, "House declares \(first) last")
		}
		#expect(draws.contains { !$0.houseMembers.contains(.note) }, "House makes no note")
		#expect(draws.contains { $0.houseMembers.contains(.note) && !$0.reader.readsNote }, "nobody reads House's note")
		for holding in GraphFuzzerRoomOpenedFromTwoPlacesDraw.Holding.allCases {
			#expect(draws.contains { $0.poleOfHouse == holding }, "House holds its pole as \(holding)")
		}
		for roomOfHouse in GraphFuzzerRoomOpenedFromTwoPlacesDraw.Holding.deferred {
			for roomOfPole in GraphFuzzerRoomOpenedFromTwoPlacesDraw.Holding.deferred {
				#expect(draws.contains { $0.roomOfHouse == roomOfHouse && $0.roomOfPole == roomOfPole }, "House's room as \(roomOfHouse), its pole's as \(roomOfPole)")
			}
		}
		for reader in GraphFuzzerRoomOpenedFromTwoPlacesDraw.Reader.allCases {
			#expect(draws.contains { $0.reader == reader }, "\(reader)")
		}
		for gateIsSendable in [[], [false], [true], [false, false], [false, true], [true, false], [true, true]] {
			#expect(draws.contains { $0.gateIsSendable == gateIsSendable }, "gates \(gateIsSendable)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.cupComesFirst == isDrawn }, "cup first \(isDrawn)")
			#expect(draws.contains { $0.windowComesFirst == isDrawn }, "window first \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds hands every window the values
	/// nearest above it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
		#expect(outcomes.count { $0 == .passed } >= 50)
		#expect(zip(draws, outcomes).count { draw, outcome in !draw.gateIsSendable.isEmpty && draw.reader.cupLabel != nil && outcome == .passed } >= 15)
	}

	/// `House` declares its room before the `Pole` that makes the cup, and both hold their rooms in one form. The `Pane`s beneath
	/// the gates got `nil` in these graphs, without an error.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenHouseDeclaresItsRoomBeforeTheTypeThatMakesTheCup() async throws {
		let draws = [UInt64(61), 116].map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(draw.houseMembers.filter { $0 != .note } == [.room, .pole] && draw.roomOfHouse == draw.roomOfPole && !draw.gateIsSendable.isEmpty, "Seed \(draw.seed) no longer draws the shape")
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = [UInt64(2), 4, 5].map(GraphFuzzerRoomOpenedFromTwoPlacesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "room opened from two places seed \(draw.seed)",
				modules: GraphFuzzerRoomOpenedFromTwoPlacesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerRoomOpenedFromTwoPlacesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another cup") },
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
	private static let floorSeedCount: UInt64 = 120
}
