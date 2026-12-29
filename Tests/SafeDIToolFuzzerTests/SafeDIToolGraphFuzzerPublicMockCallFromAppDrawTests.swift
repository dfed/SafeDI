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

/// `GraphFuzzerPublicMockCallFromAppDraw`'s judge. The draw lists its cells, so no floor stands here: every cell is judged.
///
/// Tests of the draw template that this suite leaves out, each with its reason:
/// - `draw_isTheSameGraph…`: nothing is drawn. `cells` is a list, and a graph is made from its cell alone.
/// - `isAccepted_accepts…`, `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…`, `reFindingSeeds_…`:
///   `outcomes_pass_forEveryCell` expects every cell to pass, so each one is accepted and judged.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue.
/// - `outcomes_sayNoProbes…`, `isJudged_isFalse…`, `outcomes_sayGeneratedCodeDoesNotCompile…`,
///   `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayValuesWereNotJudged…`: those outcomes belong to
///   `GraphFuzzerNilMockArgumentsOracle`, which `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests` tests.
struct SafeDIToolGraphFuzzerPublicMockCallFromAppDrawTests {
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEveryCell() async throws {
		let cells = GraphFuzzerPublicMockCallFromAppDraw.cells
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map(GraphFuzzerPublicMockCallFromAppDraw.graph(of:)))
		for (cell, outcome) in zip(cells, outcomes) {
			#expect(outcome == .passed, "\(cell) fails: \(outcome)")
		}
	}

	/// The judge fails a graph whose configuration takes its overrides in another order, so a pass means that a test that sets
	/// both still compiles.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failCompiling_whenProbeSetsOverridesInAnotherOrder() async throws {
		let cell = try #require(GraphFuzzerPublicMockCallFromAppDraw.cells.first)
		let reversedCell = try #require(GraphFuzzerPublicMockCallFromAppDraw.cells.first { $0.isReversed })
		let prefix = cell.typePrefix
		let probes = GraphFuzzerPublicMockCallFromAppDraw.probePaths(of: reversedCell).map { probe in
			GraphFuzzerNilMockArgumentsDraw.ProbePath(name: probe.name, expression: probe.expression.replacingOccurrences(of: reversedCell.typePrefix, with: prefix), expected: probe.expected)
		}
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [.init(name: "overrides in another order", modules: GraphFuzzerPublicMockCallFromAppDraw.modules(of: cell), probePaths: probes)])
		#expect(outcomes == [.probesDoNotRun(causeLine: "main.swift:11:160: error: argument 'player' must precede argument 'engine'")])
	}
}
