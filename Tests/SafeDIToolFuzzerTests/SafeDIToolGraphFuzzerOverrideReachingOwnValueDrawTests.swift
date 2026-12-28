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

/// `GraphFuzzerOverrideReachingOwnValueDraw`’s floors and judge.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: `draw(seed:)` reads nothing but its seed’s stream.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `isJudged_isFalse…`: the draw has no acceptance step. Every
///   seed is judged, so the floors count judged graphs.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_pass_forEverySeed` is that test over all seeds.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_sayNoProbes…`, `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`,
///   `outcomes_sayValuesWereNotJudged…`: those outcomes belong to `GraphFuzzerNilMockArgumentsOracle`, which
///   `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerOverrideReachingOwnValueDrawTests {
	typealias FuzzerDraw = GraphFuzzerOverrideReachingOwnValueDraw

	@Test
	func draw_choosesEachCell_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:))
		func expectFloor(_ cell: String, _ isInCell: (FuzzerDraw.Draw) -> Bool) {
			#expect(draws.count(where: isInCell) >= 10, "\(cell)")
		}
		for holder in FuzzerDraw.Holder.allCases {
			expectFloor("\(holder)") { $0.holder == holder }
			expectFloor("\(holder), in a loop") { $0.holder == holder && $0.loopEdge != nil }
		}
		for placement in FuzzerDraw.Placement.allCases {
			expectFloor("\(placement)") { $0.placement == placement }
			expectFloor("\(placement), a `Room` that needs a `Badge`") { $0.placement == placement && $0.isRequired }
		}
		for edge in FuzzerDraw.Edge.allCases {
			expectFloor("`Screen` builds as \(edge)") { $0.upperEdge == edge }
			expectFloor("`Floor` builds as \(edge)") { $0.holder.hasFloor && $0.lowerEdge == edge }
			expectFloor("`Room` builds as \(edge)") { $0.signEdge == edge }
		}
		for integration in [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin] {
			expectFloor("\(integration)") { $0.integration == integration }
		}
	}

	/// The override’s value passes the `@Sendable` function in which `Screen` builds the types beneath it.
	@Test
	func draw_putsAnOptionalValueBehindASendableFunction_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(FuzzerDraw.draw(seed:)).filter { !$0.isRequired && $0.upperEdge.isSendable }
		for isReversed in [false, true] {
			#expect(draws.count { $0.isReversed == isReversed } >= 10, "reversed \(isReversed)")
		}
		for placement in FuzzerDraw.Placement.allCases {
			#expect(draws.count { $0.placement == placement } >= 5, "\(placement)")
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

	/// The judge fails a graph whose mock hands `Room` no value where the app gives it one. Only a mock’s call of `Room` stands
	/// in an `else`, so the app stays as it is.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheMockLeavesRoomWithoutItsBadge() async throws {
		let direct = Self.seeds.map(FuzzerDraw.draw(seed:)).filter { $0.holder == .mockedTypeDirectlyAbove && $0.placement == .kit }
		let draw = try #require(direct.first { $0.loopEdge == nil && !$0.isRequired && $0.upperEdge.isSendable && !$0.isReversed })
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [FuzzerDraw.graph(of: draw)]) { generatedCode in
			generatedCode.replacingOccurrences(of: "else { \(draw.typePrefix)Room(badge: badge,", with: "else { \(draw.typePrefix)Room(badge: nil,")
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "mock: reads String \"set nil set\" where the draw reads set set set")])
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<240)
}
