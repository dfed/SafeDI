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

/// `GraphFuzzerTypeBuiltAgainInFillsDraw`’s floors and judge. The tests of the draw template that it leaves out are those that
/// `SafeDIToolGraphFuzzerPublicMockPlaceInLoopDrawTests` leaves out, for the same reasons.
struct SafeDIToolGraphFuzzerTypeBuiltAgainInFillsDrawTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_choosesEveryValue_atLeastAsOftenAsTheFloor() {
		let draws = Self.seeds.map(GraphFuzzerTypeBuiltAgainInFillsDraw.draw(seed:))
		for form in GraphFuzzerTypeBuiltAgainInFillsDraw.Form.allCases {
			#expect(form == .sendableInstantiator || draws.count { $0.houseForm == form } >= Self.floor, "house \(form)")
			#expect(draws.count { $0.porchForm == form } >= Self.floor, "porch \(form)")
			#expect(draws.count { $0.hallwayForm == form } >= Self.floor, "hallway \(form)")
		}
		for isTrue in [false, true] {
			#expect(draws.count { $0.backBuilderIsSendable == isTrue } >= Self.floor, "sendable back \(isTrue)")
			#expect(draws.count { $0.frontBuilderIsSendable == isTrue } >= Self.floor, "sendable front \(isTrue)")
			#expect(draws.count { $0.hallwayHasWindow == isTrue } >= Self.floor, "window of the hallway \(isTrue)")
			#expect(draws.count { $0.windowIsOptional == isTrue } >= Self.floor, "optional window \(isTrue)")
			#expect(draws.count { $0.isReversed == isTrue } >= Self.floor, "reversed \(isTrue)")
		}
	}

	/// SafeDI refused graphs whose mock takes both builders in one of the two orders.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func draw_drawsMockThatTakesBothBuilders_inBothOrders() {
		let draws = Self.seeds.map(GraphFuzzerTypeBuiltAgainInFillsDraw.draw(seed:)).filter { $0.takesPlainBuilder && $0.takesSendableBuilder }
		#expect(draws.count { !$0.isReversed } >= 3)
		#expect(draws.count(where: \.isReversed) >= 3)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEverySeed() async throws {
		let draws = Self.seeds.map(GraphFuzzerTypeBuiltAgainInFillsDraw.draw(seed:))
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: draws.map(GraphFuzzerTypeBuiltAgainInFillsDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	// MARK: Private

	private static let seeds = Array(UInt64(0)..<72)

	private static let floor = 5
}
