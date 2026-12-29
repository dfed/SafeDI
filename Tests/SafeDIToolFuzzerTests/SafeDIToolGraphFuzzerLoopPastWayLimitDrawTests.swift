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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// `GraphFuzzerLoopPastWayLimitDraw`’s judge. The draw lists its cells, so no floor stands here: every cell is judged.
/// What `GraphFuzzerNilMockArgumentsOracle` says of a graph that fails is tested in
/// `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests`.
struct SafeDIToolGraphFuzzerLoopPastWayLimitDrawTests {
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func outcomes_pass_forEveryCell() async throws {
		for isPastLimit in [false, true] {
			let cells = GraphFuzzerLoopPastWayLimitDraw.cells.filter { ($0.size == .longPastLimit) == isPastLimit }
			let limit = isPastLimit ? GraphFuzzerLoopPastWayLimitDraw.mostWays : MockParameterHidingLimit.waysOfAllSearches
			let outcomes = try await MockParameterHidingLimit.$waysOfAllSearches.withValue(limit) {
				try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map(GraphFuzzerLoopPastWayLimitDraw.graph(of:)))
			}
			for (cell, outcome) in zip(cells, outcomes) {
				#expect(outcome == .passed, "\(cell) fails: \(outcome)")
			}
		}
	}
}
