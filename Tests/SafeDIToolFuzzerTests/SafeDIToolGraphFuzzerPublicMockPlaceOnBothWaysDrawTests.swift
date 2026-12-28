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

/// `GraphFuzzerPublicMockPlaceOnBothWaysDraw`'s judge. The draw lists its cells, so no floor stands here: every cell is judged.
/// What `GraphFuzzerNilMockArgumentsOracle` says of a graph that fails is tested in
/// `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests`.
struct SafeDIToolGraphFuzzerPublicMockPlaceOnBothWaysDrawTests {
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEveryCell() async throws {
		let cells = GraphFuzzerPublicMockPlaceOnBothWaysDraw.cells
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map(GraphFuzzerPublicMockPlaceOnBothWaysDraw.graph(of:)))
		for (cell, outcome) in zip(cells, outcomes) {
			#expect(outcome == .passed, "\(cell) fails: \(outcome)")
		}
	}

	/// `Window`'s mock holds the functions that nothing calls in these cells too. Their lamp is optional, so the `nil` that one of
	/// them returns compiles. `cells` judges only half of them as the plugin runs SafeDI.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEachCellWithAnOptionalLampAndNoOuterUnderThePlugin() async throws {
		let cells = GraphFuzzerPublicMockPlaceOnBothWaysDraw.cells.filter { cell in
			cell.outerForm == nil && cell.readerForm == .onlyIfAvailable
		}
		#expect(cells.map(\.number) == [12, 13, 14, 15, 44, 45, 46, 47])
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map(GraphFuzzerPublicMockPlaceOnBothWaysDraw.graphUnderThePlugin(of:)))
		for (cell, outcome) in zip(cells, outcomes) {
			#expect(outcome == .passed, "\(cell) fails: \(outcome)")
		}
	}

	/// The fault is SafeDI's, and its repair is still to come. A cell that passes fails this test, and then belongs to `cells` under
	/// the plugin's integration too.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_forEachCellWithAFaultUnderThePlugin() async throws {
		let cells = GraphFuzzerPublicMockPlaceOnBothWaysDraw.cellsWithAFaultUnderThePlugin
		#expect(cells.map(\.number) == [0, 1, 2, 3, 24, 25, 26, 27, 36, 37, 38, 39])
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map(GraphFuzzerPublicMockPlaceOnBothWaysDraw.graphUnderThePlugin(of:)))
		for (cell, outcome) in zip(cells, outcomes) {
			withKnownIssue("The calling mock holds a function that nothing calls and that returns `nil` for a required lamp") {
				#expect(outcome == .passed, "\(cell) fails: \(outcome)")
			} matching: { _ in
				if case .generatedCodeDoesNotCompile = outcome {
					true
				} else {
					false
				}
			}
		}
	}
}
