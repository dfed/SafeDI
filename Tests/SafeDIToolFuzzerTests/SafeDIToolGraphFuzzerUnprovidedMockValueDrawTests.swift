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

/// `GraphFuzzerUnprovidedMockValueDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the names that `probePaths(of:)` works out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesBothShapes_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the one known issue is a condition on the draw, not a list of seeds,
///   and `withKnownIssue` fails when a graph it names passes.
/// - `reFindingSeeds_…`: no seed was found by a corpus. The two shapes are drawn on purpose.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerUnprovidedMockValueDrawTests {
	@Test
	func draw_choosesBothShapes_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedMockValueDraw.draw(seed:))
		for hallMockIsPublic in [false, true] {
			#expect(draws.count { $0.hallMockIsPublic == hallMockIsPublic && $0.labelStandsForAnotherValue } >= Self.floor, "label stands for two values, public mock \(hallMockIsPublic)")
			#expect(draws.count { $0.hallMockIsPublic == hallMockIsPublic && $0.mocksTakeTheValueInTwoForms } >= Self.floor, "value taken in two forms, public mock \(hallMockIsPublic)")
		}
		for loftReceivesValue in [false, true] {
			#expect(draws.count { $0.attic.edge == .sendableInstantiator && $0.attic.loftReceivesValue == loftReceivesValue } >= 5, "`Attic` built in a `@Sendable` function, a value above \(loftReceivesValue)")
			#expect(draws.count { $0.attic.loftReceivesValue == loftReceivesValue } >= Self.floor, "a value above \(loftReceivesValue)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedMockValueDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerUnprovidedMockValueDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			withKnownIssue("SafeDI refuses a public mock that takes a value for a type it builds itself and, `@Sendable`, for one that a builder's type builds (`publicMockForm`)") {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			} when: {
				draw.hallMockIsPublic && draw.hallEdge == .value && draw.guestEdge == .sendableInstantiator
			} matching: { issue in
				issue.comments.contains { $0.rawValue.contains("SafeDI cannot yet generate code for `V\(draw.seed)_Hall`: mock built after records refused (publicMockForm). Please file an issue with this graph.") }
			}
		}
	}

	/// The judge fails a graph where a type holds another mock value than the probe says, so a pass means the values were
	/// compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheMockHandsHallsValueToRoom() async throws {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedMockValueDraw.draw(seed:))
		let draw = try #require(draws.first { draw in
			!draw.hallMockIsPublic && draw.hallDeclaration == .received && draw.hallEdge == .value && draw.guestEdge == nil
		})
		let graph = GraphFuzzerUnprovidedMockValueDraw.graph(of: draw)
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [graph]) { generatedCode in
			generatedCode.replacingOccurrences(of: "= { outside_\(draw.typePrefix)Outside }", with: "= { outside }")
		}
		let expected = [GraphFuzzerNilMockArgumentsOracle.Outcome.readsOtherValues(causeLine: "hall: reads String \"hall hall hall hall\" where the draw reads room room hall hall")]
		#expect(outcomes == expected)
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<60)
	private static let floor = 10
}
