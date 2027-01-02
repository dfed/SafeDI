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

/// `GraphFuzzerUnprovidedValueAtPlaceDraw`'s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed's stream, and `outcomes_pass_forEverySeed` compares
///   the names that `probePaths(of:)` works out from the same draw.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors of `draw_choosesEveryValue_atLeastAsOftenAsTheFloor` count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds. With the fix reverted, every one
///   of them fails.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `reFindingSeeds_…`: no seed was found by a corpus.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerUnprovidedValueAtPlaceDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedValueAtPlaceDraw.draw(seed:))
		for readers in GraphFuzzerUnprovidedValueAtPlaceDraw.readers {
			#expect(draws.count { $0.readers == readers } >= Self.floor, "\(readers)")
		}
		for isForwardedToShelf in [false, true] {
			for isLoop in [false, true] {
				for buildsSide in [false, true] {
					#expect(draws.count { $0.isForwardedToShelf == isForwardedToShelf && $0.isLoop == isLoop && $0.buildsSide == buildsSide } >= Self.floor, "forwarded to the shelf \(isForwardedToShelf), loop \(isLoop), side \(buildsSide)")
				}
			}
		}
		for isReversed in [false, true] {
			#expect(draws.count { $0.isReversed == isReversed } >= Self.floor, "reversed \(isReversed)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedValueAtPlaceDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerUnprovidedValueAtPlaceDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The judge fails a graph whose mock hands the type in the place the bulb that the library forwards.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenPlaceHandsTypeWhatLibraryForwards() async throws {
		let draws = Self.seeds.map(GraphFuzzerUnprovidedValueAtPlaceDraw.draw(seed:))
		let draw = try #require(draws.first { $0.readers == .init(desk: .instantiates, cord: nil) && !$0.buildsSide && !$0.isLoop })
		let desk = "\(draw.typePrefix)Desk"
		let bulb = "\(draw.typePrefix)Bulb"
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [GraphFuzzerUnprovidedValueAtPlaceDraw.graph(of: draw)]) { generatedCode in
			generatedCode
				.replacingOccurrences(of: "{ values in __safeDI_lamp() }", with: "{ values in __safeDI_lamp(values.bulb) }")
				.replacingOccurrences(of: "func __safeDI_lamp() -> \(desk) {", with: "func __safeDI_lamp(_ above: \(bulb)?) -> \(desk) {")
				.replacingOccurrences(of: "let bulb: \(bulb)? = nil", with: "let bulb: \(bulb)? = above")
		}
		let expected = [GraphFuzzerNilMockArgumentsOracle.Outcome.readsOtherValues(causeLine: "unset: reads String \"round0\" where the draw reads nil")]
		#expect(outcomes == expected)
	}

	// MARK: Private

	/// 32 seeds in a row that draw every value `floor` times or more; the first 32 do not.
	private static let seeds = Array(UInt64(19)..<51)
	private static let floor = 3
}
