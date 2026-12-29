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

/// The mocks that hand on a value exactly where the finished app does (`GraphFuzzerMockValueAppLeavesEmptyDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The draw lists its cells and takes no seeds, so the template's tests of seeds and floors have nothing to test here, and the
/// ones of the oracle itself are in `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerMockValueAppLeavesEmptyDrawTests {
	/// `outcomes_pass_forEveryCell` passes for the cells there are, so their number holds the draw's size.
	@Test
	func cells_holdEveryChoiceInBothPropertyOrders() {
		#expect(GraphFuzzerMockValueAppLeavesEmptyDraw.cells.count == 72)
	}

	/// Judges every cell in one batch of the comparator: each mock holds a tone where its app holds one, and `nil` where its app holds `nil`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEveryCell() async throws {
		let cells = GraphFuzzerMockValueAppLeavesEmptyDraw.cells
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: cells.map(GraphFuzzerMockValueAppLeavesEmptyDraw.graph(of:)))
		for (cell, outcome) in zip(cells, outcomes) {
			#expect(outcome == .passed, "\(cell) fails: \(outcome)")
		}
	}

	/// The oracle fails a cell whose probe expects what the mock does not hand over, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherTone() async throws {
		let cells = GraphFuzzerMockValueAppLeavesEmptyDraw.Placement.allCases.compactMap { placement in
			GraphFuzzerMockValueAppLeavesEmptyDraw.cells.first { $0.placement == placement }
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: cells.map { cell in
			GraphFuzzerTemplateOracle.Graph(
				name: "mock value its app leaves empty, cell \(cell.number)",
				modules: GraphFuzzerMockValueAppLeavesEmptyDraw.modules(of: cell),
				integration: .moduleInfo,
				probePaths: GraphFuzzerMockValueAppLeavesEmptyDraw.probePaths(of: cell).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another") },
			)
		})
		for (cell, outcome) in zip(cells, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("\(cell) is not failed by a probe that expects another tone: \(outcome)")
				continue
			}
		}
	}
}
