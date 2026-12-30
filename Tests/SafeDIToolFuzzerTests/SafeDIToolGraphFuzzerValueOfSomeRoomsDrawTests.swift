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

/// The draw of a library type of which only some rooms make a value (`GraphFuzzerValueOfSomeRoomsDraw`), judged by the template's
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
struct SafeDIToolGraphFuzzerValueOfSomeRoomsDrawTests {
	typealias Drawing = GraphFuzzerValueOfSomeRoomsDraw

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
		#expect(Set(draws.map { $0.rooms.map(\.room) }).count == 6)
		for roomsWithLamp in Drawing.setsOfRoomsWithLamp {
			#expect(draws.contains { $0.roomsWithLamp == roomsWithLamp }, "lamps in \(roomsWithLamp)")
		}
		for holding in Drawing.Holding.allCases {
			#expect(draws.contains { draw in draw.rooms.allSatisfy { $0.holding == holding } }, "House holds its rooms as \(holding)")
			#expect(draws.contains { $0.houseOfHall == holding }, "Hall holds the House as \(holding)")
			#expect(draws.contains { $0.houseOfShop == holding }, "Shop holds the House as \(holding)")
			#expect(draws.contains { $0.hallOfShop == holding }, "Shop holds the Hall as \(holding)")
		}
		#expect(draws.contains { Set($0.rooms.map(\.holding)).count > 1 }, "rooms held in several forms")
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.hallMakesLamp == isDrawn }, "Hall makes a lamp \(isDrawn)")
			#expect(draws.contains { $0.roomsDeclareLampFirst == isDrawn }, "rooms declare the lamp first \(isDrawn)")
			#expect(draws.contains { $0.hallDeclaresLampFirst == isDrawn }, "Hall declares the lamp first \(isDrawn)")
			#expect(draws.contains { $0.shopDeclaresHallFirst == isDrawn }, "Shop declares the Hall first \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds hands every shade the nearest
	/// lamp above it. Where two ways to a place count as one though a room's own lamp hides what differs between them
	/// (`SeamSiteWays`), six of them build and read no lamp beneath the `Hall`, seeds 5, 10 and 11 first.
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
		#expect(zip(draws, outcomes).count { draw, outcome in draw.hallMakesLamp && outcome == .passed } >= 10)
	}

	/// These graphs built, and the shades beneath the `Hall` got `nil` in the rooms without a lamp.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func rejection_namesTheLampOfTheHall_forSeedsThatGotNone() async throws {
		for seed in Self.seedsThatGotNoLamp {
			let draw = Drawing.draw(seed: seed)
			let rejection = try await GraphFuzzerTemplateOracle.rejection(of: Drawing.graph(of: draw))
			#expect(rejection?.contains("`\(draw.typePrefix)Shade` receives `lamp: \(draw.typePrefix)Lamp?`, which `\(draw.typePrefix)Hall` declares outside the `@Sendable` function") == true, "Seed \(seed): \(rejection ?? "accepted")")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = [UInt64(6), 9, 20].map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let probePath = Drawing.probePath(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: "value of some rooms seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(name: probePath.name, expression: probePath.expression, expected: "other lamps")],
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

	private static let seedsThatGotNoLamp: [UInt64] = [5, 10, 11, 22, 26, 44]
}
