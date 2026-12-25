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

/// The draw of a library type that forwards a value and is opened again and again (`GraphFuzzerLaterRoundValueDraw`), judged
/// by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no graph the tool refuses and
///   no known issue; `outcomes_pass_inTheFloorsSeeds` expects every seed to pass.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, the `reFindingSeeds` among them, and only a judged graph passes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix's own graph: `SafeDIToolLibraryLaterRoundValueTests` compares it with the same types as one module.
struct SafeDIToolGraphFuzzerLaterRoundValueDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLaterRoundValueDraw.draw(seed: seed)
			let second = GraphFuzzerLaterRoundValueDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLaterRoundValueDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLaterRoundValueDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLaterRoundValueDraw.probePaths(of: first) == GraphFuzzerLaterRoundValueDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLaterRoundValueDraw.draw(seed:))
		for opener in GraphFuzzerLaterRoundValueDraw.Opener.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.opener == opener && $0.detailIsLazy == isDrawn }, "\(opener) lazy \(isDrawn)")
				#expect(draws.contains { $0.opener == opener && $0.openerIsSendable == isDrawn }, "\(opener) `Sendable` \(isDrawn)")
				#expect(draws.contains { $0.opener == opener && $0.holderReads == isDrawn }, "\(opener) holder \(isDrawn)")
				#expect(draws.contains { $0.opener == opener && $0.userIsDeclaredFirst == isDrawn }, "\(opener) first \(isDrawn)")
				#expect(draws.contains { $0.opener == opener && $0.readIsOnlyIfAvailable == isDrawn }, "\(opener) only if available \(isDrawn)")
				#expect(draws.contains { $0.opener == opener && ($0.forwardedBeside.count >= 8) == isDrawn }, "\(opener) more than eight forwarded values \(isDrawn)")
			}
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.detailIsLazy == isDrawn } >= 10, "lazy \(isDrawn)")
			#expect(draws.count { $0.openerIsSendable == isDrawn } >= 10, "`Sendable` \(isDrawn)")
			#expect(draws.count { $0.holderReads == isDrawn } >= 10, "holder \(isDrawn)")
			#expect(draws.count { $0.userIsDeclaredFirst == isDrawn } >= 10, "first \(isDrawn)")
			#expect(draws.count { $0.opener.closesLoop && $0.readIsOnlyIfAvailable == isDrawn } >= 10, "only if available in a loop \(isDrawn)")
			#expect(draws.count { ($0.passedOnFill != nil) == isDrawn } >= 10, "a fill passed on \(isDrawn)")
			#expect(draws.count { ($0.forwardedBeside.count >= 8) == isDrawn } >= 10, "more than eight forwarded values \(isDrawn)")
		}
		for count in [7, 8, 16] {
			#expect(draws.contains { $0.forwardedBeside.count == count }, "\(count) forwarded values beside the user")
		}
		for userIsDeclaredFirst in [false, true] {
			#expect(draws.contains { $0.valuesBeside ?? 0 >= 8 && $0.userIsDeclaredFirst == userIsDeclaredFirst }, "more than eight values, the forwarded one first \(userIsDeclaredFirst)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.passedOnFill?.cacheOpensBoardThroughEditor == isDrawn }, "a fill passed on, through an editor \(isDrawn)")
			#expect(draws.contains { $0.passedOnFill?.forwardsAuthor == isDrawn }, "a fill passed on, a second value \(isDrawn)")
			#expect(draws.contains { $0.passedOnFill?.boardBuildersAreSendable == isDrawn }, "a fill passed on, `Sendable` \(isDrawn)")
			#expect(draws.contains { $0.passedOnFill?.labelsAreAlike == isDrawn }, "a fill passed on, one label \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Each reads its own screen’s user; before a library
	/// type handed on its level as a function of the forwarded value, `reFindingSeeds` did not.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerLaterRoundValueDraw.graph(of: GraphFuzzerLaterRoundValueDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherUser() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerLaterRoundValueDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "later round value seed \(seed)",
				modules: GraphFuzzerLaterRoundValueDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLaterRoundValueDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another user or none") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another user: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds that fail when a library type hands on the finished level the app made in the first round.
	private static let reFindingSeeds: [UInt64] = [12, 33, 41]
}
