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

/// `GraphFuzzerSetMockValueBesidePlaceDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: every seed is judged.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerSetMockValueBesidePlaceDrawTests {
	typealias FuzzerDraw = GraphFuzzerSetMockValueBesidePlaceDraw

	@Test
	func draw_choosesEachReading_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for reading in FuzzerDraw.Reading.allCases {
			for between in FuzzerDraw.Between.allCases {
				#expect(draws.count { $0.reading == reading && $0.between == between } >= 6, "\(reading), between \(between)")
			}
			for hasAttic in [false, true] {
				#expect(draws.count { $0.reading == reading && $0.hasAttic == hasAttic } >= 10, "\(reading), two labels \(hasAttic)")
			}
			for isReversed in [false, true] {
				#expect(draws.count { $0.reading == reading && $0.isReversed == isReversed } >= 10, "\(reading), reversed \(isReversed)")
			}
		}
	}

	@Test
	func draw_choosesEachEdge_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		for edge in FuzzerDraw.Edge.allCases {
			#expect(draws.count { $0.vaultEdge == edge && $0.hall == nil } >= 10, "\(edge) to the place’s type, from the mocked type")
			#expect(draws.count { $0.vaultEdge == edge && $0.hall != nil } >= 6, "\(edge) to the place’s type, from another")
			#expect(draws.count { $0.shelfEdge == edge } >= 10, "\(edge) to the reader")
			for hall in FuzzerDraw.Hall.allCases {
				#expect(draws.count { $0.shelfEdge == edge && $0.hall == hall } >= 3, "\(edge) to the reader, beneath a type that holds \(hall)")
			}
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

	/// The judge fails a graph whose `Shelf` drops the value.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenShelfDropsItsLamp() async throws {
		let draw = try #require(Self.seeds.map(FuzzerDraw.draw(seed:)).first { $0.reading == .receives && $0.between == .nothing && !$0.hasAttic })
		let modules = FuzzerDraw.modules(of: draw).map { module in
			ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues {
				$0.replacingOccurrences(of: "public init(lamp: \(draw.typePrefix)Lamp?) {\n        self.lamp = lamp\n", with: "public init(lamp: \(draw.typePrefix)Lamp?) {\n        self.lamp = nil\n")
			})
		}
		let graph = GraphFuzzerNilMockArgumentsOracle.Graph(name: "no lamp", modules: modules, probePaths: [FuzzerDraw.probePaths(of: draw)[0]])
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [graph])
		#expect(outcomes == [.readsOtherValues(causeLine: "set: reads String \"nil nil set\" where the draw reads nil set set")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<140)
}
