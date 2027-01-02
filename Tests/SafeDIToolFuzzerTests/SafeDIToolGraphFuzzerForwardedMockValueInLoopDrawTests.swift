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

/// `GraphFuzzerForwardedMockValueInLoopDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: SafeDI accepts every seed, so every seed
///   is judged and the floors count judged graphs.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerForwardedMockValueInLoopDrawTests {
	typealias FuzzerDraw = GraphFuzzerForwardedMockValueInLoopDraw

	/// Whether the last ring opens `Ring1` through a property like `Screen`’s decides which function builds the later rounds, and
	/// the forwarded lamp once passed a place that only a `Sendable` builder follows, so each is drawn beside both orders.
	@Test
	func draw_closesTheLoopEachWay_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:)).filter { $0.place != nil }
		for isReversed in [false, true] {
			let draws = draws.filter { $0.isReversed == isReversed }
			#expect(draws.count { $0.closesUnderTheSameLabel && $0.closing == $0.entry } >= 10, "the same property, reversed \(isReversed)")
			#expect(draws.count { $0.closesUnderTheSameLabel && $0.closing != $0.entry } >= 10, "another form, reversed \(isReversed)")
			#expect(draws.count { !$0.closesUnderTheSameLabel } >= 10, "another label, reversed \(isReversed)")
			#expect(draws.count { $0.closing == .sendableInstantiator && $0.entry != .sendableInstantiator } >= 10, "a Sendable builder after the place alone, reversed \(isReversed)")
		}
	}

	@Test
	func draw_choosesEachPlaceAndEdge_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for (ringCount, place) in [(2, nil), (2, 1), (3, nil), (3, 1), (3, 2)] {
			#expect(draws.count { $0.reads.count == ringCount && $0.place == place } >= 10, "\(ringCount) rings, the place on \(String(describing: place))")
		}
		for edge in FuzzerDraw.Edge.allCases {
			#expect(draws.count { $0.entry == edge } >= 10, "entered through \(edge)")
			#expect(draws.count { $0.closing == edge } >= 10, "closed through \(edge)")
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

	/// The judge fails a graph where no ring keeps the lamp it is given.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryRingDropsItsLamp() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.place == nil && $0.reads == [true, true] })
		let modules = FuzzerDraw.modules(of: draw).map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { $0.replacingOccurrences(of: "self.mine = mine\n", with: "self.mine = nil\n") })
		}
		let probePaths = [FuzzerDraw.probePaths(of: draw)[0]]
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [.init(name: "no lamp", modules: modules, probePaths: probePaths)])
		#expect(outcomes == [.readsOtherValues(causeLine: "the forwarded lamp alone: reads String \"nil nil nil nil nil nil nil nil\" where the draw reads forwarded forwarded forwarded forwarded forwarded forwarded forwarded forwarded")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<200)
}
