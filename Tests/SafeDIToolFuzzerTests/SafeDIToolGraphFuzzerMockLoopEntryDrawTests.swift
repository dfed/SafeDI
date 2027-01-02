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

/// `GraphFuzzerMockLoopEntryDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: a graph that SafeDI refuses is drawn again
///   from the same stream, so every seed is judged and the floors count judged graphs.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerMockLoopEntryDrawTests {
	typealias FuzzerDraw = GraphFuzzerMockLoopEntryDraw

	@Test
	func draw_choosesEachEntry_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for entry in FuzzerDraw.Entry.allCases {
			for isReversed in [false, true] {
				#expect(draws.count { $0.entry == entry && $0.isReversed == isReversed } >= 10, "\(entry), reversed \(isReversed)")
			}
			for otherLamp in FuzzerDraw.OtherLamp.allCases {
				#expect(draws.count { $0.entry == entry && $0.otherLamp == otherLamp } >= 10, "\(entry), the other lamp a \(otherLamp)")
			}
			#expect(draws.count { $0.entry == entry && $0.secondMock != nil } >= 10, "\(entry), two mocked types")
			#expect(draws.count { $0.entry == entry && $0.isPublic } >= 10, "\(entry), a public mock")
		}
	}

	@Test
	func draw_opensTheLoopASecondTime_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:)).filter(\.hasSide)
		#expect(draws.count { $0.entry == .insideTheLoop } >= 10)
		#expect(draws.count { $0.entry != .insideTheLoop } >= 10)
	}

	@Test
	func draw_keepsTheValueFromALaterRound_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for entry in FuzzerDraw.Entry.allCases {
			#expect(draws.count { draw in draw.entry == entry && draw.ways.contains { draw.held(at: $0) == .none } } >= 10, "\(entry)")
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

	/// The judge fails a graph where no `Shed` holds the value set.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryShedDropsItsLamp() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.otherLamp == nil })
		let expected = draw.ways.map { _ in "set" }.joined(separator: " ")
		let read = draw.ways.map { _ in "nil" }.joined(separator: " ")
		let modules = FuzzerDraw.modules(of: draw).map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { $0.replacingOccurrences(of: "self.lamp = lamp\n", with: "self.lamp = nil\n") })
		}
		let graph = GraphFuzzerNilMockArgumentsOracle.Graph(name: "no lamp", modules: modules, probePaths: FuzzerDraw.probePaths(of: draw))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [graph])
		#expect(outcomes == [.readsOtherValues(causeLine: "lamp: reads String \"\(read)\" where the draw reads \(expected)")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<240)
}
