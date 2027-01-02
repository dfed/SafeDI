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

/// The draw of a library’s loop whose fill makes a value beside a place that may be a `Sendable` builder
/// (`GraphFuzzerSendablePlaceInLoopDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: `outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds` judges every seed of
///   the floor and expects each to pass or to be refused as `isRefused` says, and the draw has no known issue.
struct SafeDIToolGraphFuzzerSendablePlaceInLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSendablePlaceInLoopDraw.draw(seed: seed)
			let second = GraphFuzzerSendablePlaceInLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSendablePlaceInLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSendablePlaceInLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerSendablePlaceInLoopDraw.probePaths(of: first) == GraphFuzzerSendablePlaceInLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerSendablePlaceInLoopDraw.draw(seed: $0) }
		// What SafeDI once built and left the rope out of.
		let wrongOnce = draws.filter { ($0.hatForm == .sendableBuilder || $0.hatForm == .sendableLazy) && $0.opensRoomAgainWithBuilder && $0.roomOfHouse == .builder }
		#expect(wrongOnce.count >= 8)
		for hatForm in GraphFuzzerSendablePlaceInLoopDraw.HatForm.allCases {
			#expect(draws.contains { $0.hatForm == hatForm }, "\(hatForm)")
		}
		for isRefused in [false, true] {
			let draws = draws.filter { $0.isRefused == isRefused }
			for hatHolder in GraphFuzzerSendablePlaceInLoopDraw.HatHolder.allCases {
				#expect(draws.contains { $0.hatHolder == hatHolder }, "\(hatHolder), refused \(isRefused)")
			}
			for roomOfHouse in GraphFuzzerSendablePlaceInLoopDraw.RoomOfHouse.allCases {
				#expect(draws.contains { $0.roomOfHouse == roomOfHouse }, "\(roomOfHouse), refused \(isRefused)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.hallMakesRope == isDrawn }, "hall \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.opensRoomAgainWithBuilder == isDrawn }, "room opened again by a builder \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.capIsSendable == isDrawn }, "Sendable cap \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.requiresRope == isDrawn }, "rope required \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { !$0.requiresRope && $0.rootMakesRope == isDrawn }, "rope of the root \(isDrawn), refused \(isRefused)")
				#expect(draws.contains { $0.declaresCapFirst == isDrawn }, "cap first \(isDrawn), refused \(isRefused)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.integration == integration }, "\(integration), refused \(isRefused)")
			}
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Some that it has to refuse SafeDI once built, and left the rope out
	/// of a later round, silently (`wrongOnce` above).
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefusedAsDrawn_inTheFloorsSeeds() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: false)
	}

	/// The same types in one module hold what the probes expect, so the test above compares the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		try await Self.expectEachFloorSeedPasses(isOneModule: true)
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheProbeExpectsAnotherValue() async throws {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { !GraphFuzzerSendablePlaceInLoopDraw.draw(seed: $0).isRefused }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let draw = GraphFuzzerSendablePlaceInLoopDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "Sendable place in loop seed \(seed)",
				modules: GraphFuzzerSendablePlaceInLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerSendablePlaceInLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "0 right") },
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

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 48

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func expectEachFloorSeedPasses(isOneModule: Bool) async throws {
		let seeds = UInt64(0)..<floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerSendablePlaceInLoopDraw.graph(of: GraphFuzzerSendablePlaceInLoopDraw.draw(seed: $0), isOneModule: isOneModule) })
		for (seed, outcome) in zip(seeds, outcomes) {
			let isRefused = !isOneModule && GraphFuzzerSendablePlaceInLoopDraw.draw(seed: seed).isRefused
			if isRefused, case .rejected = outcome {
				continue
			}
			#expect(!isRefused && outcome == .passed, "Seed \(seed), which SafeDI has to \(isRefused ? "refuse" : "build"), fails: \(outcome)")
		}
	}
}
