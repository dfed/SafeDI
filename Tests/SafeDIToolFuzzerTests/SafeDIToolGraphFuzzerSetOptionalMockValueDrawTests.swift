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

/// `GraphFuzzerSetOptionalMockValueDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s streams.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerSetOptionalMockValueDrawTests {
	typealias FuzzerDraw = GraphFuzzerSetOptionalMockValueDraw

	@Test
	func draw_choosesEachEvaluation_atLeastAsOftenAsTheFloor() {
		let yards = Self.seeds.map { FuzzerDraw.draw(seed: $0).yard }
		for evaluation in FuzzerDraw.Evaluation.allCases {
			for isReversed in [false, true] {
				#expect(yards.count { $0.evaluation == evaluation && $0.isReversed == isReversed } >= Self.floor, "\(evaluation), reversed \(isReversed)")
			}
			for hasAnnex in [false, true] {
				#expect(yards.count { $0.evaluation == evaluation && $0.hasAnnex == hasAnnex } >= Self.floor, "\(evaluation), a second mock \(hasAnnex)")
			}
			for spareEdge in FuzzerDraw.PlainEdge.allCases {
				#expect(yards.count { $0.evaluation == evaluation && $0.spareEdge == spareEdge } >= Self.floor, "\(evaluation), `Garage` built as \(spareEdge)")
			}
			if evaluation.isInAFunctionBeneathTheMock {
				#expect(yards.count { $0.evaluation == evaluation && !$0.radioIsSendable } >= Self.floor, "\(evaluation), a `Radio` that isn’t `Sendable`")
			}
		}
	}

	@Test
	func draw_choosesEachWayAroundTheLoop_atLeastAsOftenAsTheFloor() {
		let loops = Self.seeds.map { FuzzerDraw.draw(seed: $0).loop }
		for isReversed in [false, true] {
			for roundsWithValue in FuzzerDraw.Loop.RoundsWithValue.allCases {
				#expect(loops.count { $0.roundsWithValue == roundsWithValue && $0.isReversed == isReversed } >= 10, "\(roundsWithValue), reversed \(isReversed)")
			}
			#expect(loops.count { $0.opensThroughTwoProtocols && $0.shelfIsSendable && $0.isReversed == isReversed } >= Self.floor, "two protocols around a `@Sendable` function, reversed \(isReversed)")
		}
		for again in FuzzerDraw.HallBuilder.allCases {
			#expect(loops.count { !$0.entry.isSendable && $0.again == again } >= 10, "opened again as \(again)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.seeds.map { FuzzerDraw.graph(of: FuzzerDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(Self.seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The judge fails a graph where the `Sendable` builder’s `Garage` holds a value that the draw says it doesn’t.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheSendableFunctionMakesARadio() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.yard.evaluation.isInAFunctionBeneathTheMock })
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [FuzzerDraw.graph(of: draw)]) { generatedCode in
			generatedCode.replacingOccurrences(of: "let radio: \(draw.typePrefix)Radio? = nil\n", with: "let radio: \(draw.typePrefix)Radio? = \(draw.typePrefix)Radio()\n")
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "yard: reads String \"set another\" where the draw reads set nil")])
	}

	/// The judge fails a graph where the value set reaches no round of a loop whose first round the draw gives it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheMockDropsTheLampSet() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.loop.roundsWithValue == .first && $0.loop.opensThroughTwoProtocols })
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [FuzzerDraw.graph(of: draw)]) { generatedCode in
			generatedCode.replacingOccurrences(of: "self.lamp = lamp\n", with: "self.lamp = nil\n")
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "loop: reads String \"nil nil nil nil\" where the draw reads set nil nil nil")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<120)
	private static let floor = 2
}
