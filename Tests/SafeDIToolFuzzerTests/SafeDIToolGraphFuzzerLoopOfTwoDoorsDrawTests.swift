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

/// The draw of a library’s two loops that meet at one type, with a place of the app’s on one of them
/// (`GraphFuzzerLoopOfTwoDoorsDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all.
struct SafeDIToolGraphFuzzerLoopOfTwoDoorsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: seed)
			let second = GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopOfTwoDoorsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopOfTwoDoorsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLoopOfTwoDoorsDraw.probePaths(of: first) == GraphFuzzerLoopOfTwoDoorsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: $0) }
		// The order of the doors and of the place decided whether SafeDI refused these apps, so each other choice is drawn in
		// all four orders.
		for declaresPlainDoorFirst in [false, true] {
			for declaresPlaceFirst in [false, true] {
				let draws = draws.filter { $0.declaresPlainDoorFirst == declaresPlainDoorFirst && $0.declaresPlaceFirst == declaresPlaceFirst }
				let order = "plain door first \(declaresPlainDoorFirst), place first \(declaresPlaceFirst)"
				for isDrawn in [false, true] {
					#expect(draws.contains { $0.hasFrame == isDrawn }, "frame \(isDrawn), \(order)")
					#expect(draws.contains { $0.windowIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn), \(order)")
					#expect(draws.contains { $0.opensRoom == isDrawn }, "room opened \(isDrawn), \(order)")
					#expect(draws.contains { $0.hasLanding == isDrawn }, "landing \(isDrawn), \(order)")
				}
				for doors in GraphFuzzerLoopOfTwoDoorsDraw.Doors.allCases {
					#expect(draws.contains { $0.doors == doors }, "\(doors), \(order)")
				}
				for number in GraphFuzzerLoopOfTwoDoorsDraw.Number.allCases {
					#expect(draws.contains { $0.number == number }, "number \(number), \(order)")
				}
				for integration in MultiModuleIntegration.allCases {
					#expect(draws.contains { $0.integration == integration }, "\(integration), \(order)")
				}
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. SafeDI once refused those whose
	/// plain way was walked first.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(as: .production)
	}

	/// Judges the mock of every seed of the floor. SafeDI once refused the public mock where a `Room` is opened by a builder,
	/// and where the plain way was walked first.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forMocksOfTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(as: .mock)
	}

	/// Judges the mock of every seed of the floor where `Room` has a `window` of its own too. SafeDI once built the mocks that it
	/// refuses now, with `nil` for the window of each later `Room`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrNameTheRoomHeldAsValue_forMocksWithAPlaceOfTheRoom() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: $0) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { GraphFuzzerLoopOfTwoDoorsDraw.graph(of: $0, as: .mockWithPlaceOfRoom) })
		for (draw, outcome) in zip(draws, outcomes) {
			if let error = GraphFuzzerLoopOfTwoDoorsDraw.expectedError(of: draw) {
				guard case let .rejected(causeLine) = outcome else {
					Issue.record("Seed \(draw.seed) is not refused: \(outcome)")
					continue
				}
				#expect(causeLine.components(separatedBy: ": error: ").last == error, "Seed \(draw.seed)")
			} else {
				#expect(outcome == .passed, "Seed \(draw.seed)")
			}
		}
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(as: .oneModule)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let seeds = UInt64(0)..<5
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "loop of two doors seed \(seed)",
				modules: GraphFuzzerLoopOfTwoDoorsDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLoopOfTwoDoorsDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none of 3") },
			)
		})
		for (seed, outcome) in zip(seeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 48

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(as tree: GraphFuzzerLoopOfTwoDoorsDraw.Tree) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLoopOfTwoDoorsDraw.graph(of: GraphFuzzerLoopOfTwoDoorsDraw.draw(seed: $0), as: tree) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}
}
