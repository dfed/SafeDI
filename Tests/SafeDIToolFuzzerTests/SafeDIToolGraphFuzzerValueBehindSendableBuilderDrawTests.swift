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

/// The draw of a library type’s loop that makes a value and hands it to an app’s type, past a `Sendable` builder or none
/// (`GraphFuzzerValueBehindSendableBuilderDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without, since the template’s oracle judges the draw, and the suite’s own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_passOrAreRefused_inTheFloorsSeeds`
///   expects each seed to pass or to be refused, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor’s seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerValueBehindSendableBuilderDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerValueBehindSendableBuilderDraw.draw(seed: seed)
			let second = GraphFuzzerValueBehindSendableBuilderDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerValueBehindSendableBuilderDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerValueBehindSendableBuilderDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerValueBehindSendableBuilderDraw.probePaths(of: first) == GraphFuzzerValueBehindSendableBuilderDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValueBehindSendableBuilderDraw.draw(seed:))
		for holding in GraphFuzzerValueBehindSendableBuilderDraw.Holding.allCases {
			for (step, held) in [("row", draws.map(\.row)), ("service", draws.map(\.service)), ("helper", draws.map(\.helper)), ("label", draws.map(\.label)), ("shelfOfRelay", draws.map(\.shelfOfRelay))] {
				#expect(held.count { $0 == holding } >= 5, "\(step) held as \(holding)")
			}
			#expect(draws.contains { $0.relay == holding } == (holding != .value), "relay held as \(holding)")
		}
		for isDrawn in [false, true] {
			#expect(draws.count { $0.hidesBadgeFromLabel == isDrawn } >= 10, "hides the badge \(isDrawn)")
			#expect(draws.count { $0.relayDeclaresBadgeFirst == isDrawn } >= 10, "relay declares its badge first \(isDrawn)")
			#expect(draws.count { $0.serviceDeclaresHelperFirst == isDrawn } >= 10, "service declares its helper first \(isDrawn)")
			#expect(draws.count { $0.screenMakesBadge == isDrawn } >= 10, "screen makes a badge \(isDrawn)")
			#expect(draws.count { $0.readIsOnlyIfAvailable == isDrawn } >= 10, "read only if available \(isDrawn)")
			#expect(draws.contains { $0.libraryFillsItsPlaces == isDrawn && $0.hidesBadgeFromLabel }, "library fills its places \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.count { $0.integration == integration } >= 10, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each graph that SafeDI builds reads the nearest value in
	/// every round.
	/// Where a value that a `Relay` makes counts as handed on past a `Sendable` builder beneath the filled place
	/// (`SeamSiteWalk.FillContext.isLeftThroughSendableFunction`), ten seeds fail, 10, 21 and 23 first: SafeDI builds them, and
	/// their `Label` silently reads `nil`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerValueBehindSendableBuilderDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerValueBehindSendableBuilderDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if case .rejected = outcome {
				continue
			}
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
		#expect(outcomes.count { $0 == .passed } >= 25)
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 80
}
