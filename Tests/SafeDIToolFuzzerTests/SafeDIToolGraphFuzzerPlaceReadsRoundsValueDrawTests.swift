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

/// `GraphFuzzerPlaceReadsRoundsValueDraw`’s judge. The draw lists its cells, so no floor stands here: every cell is judged, by its
/// values or by the error it expects. What `GraphFuzzerNilMockArgumentsOracle` says of a graph that fails is tested in
/// `SafeDIToolGraphFuzzerNilMockArgumentsDrawTests`.
struct SafeDIToolGraphFuzzerPlaceReadsRoundsValueDrawTests {
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEveryCellWithoutRefusal(integration: MultiModuleIntegration) async throws {
		let cells = GraphFuzzerPlaceReadsRoundsValueDraw.cells.filter { $0.refusal == nil }
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map { GraphFuzzerPlaceReadsRoundsValueDraw.graph(of: $0, integration: integration) })
		for (cell, outcome) in zip(cells, outcomes) {
			#expect(outcome == .passed, "\(cell) fails: \(outcome)")
		}
	}

	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayWhyTheGraphIsRefused_forEveryOtherCell(integration: MultiModuleIntegration) async throws {
		let cells = GraphFuzzerPlaceReadsRoundsValueDraw.cells.filter { $0.refusal != nil }
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: cells.map { GraphFuzzerPlaceReadsRoundsValueDraw.graph(of: $0, integration: integration) })
		for (cell, outcome) in zip(cells, outcomes) {
			guard case let .rejected(causeLine) = outcome else {
				Issue.record("\(cell) isn’t refused: \(outcome)")
				continue
			}
			let refusals: [GraphFuzzerPlaceReadsRoundsValueDraw.Refusal] = [
				causeLine.contains("the same values at every level of that cycle") ? .valueOfEachRound : nil,
				causeLine.contains("tree receives it only if available") ? .placeHoldsValueOnlyIfAvailable : nil,
				causeLine.contains("inside a `@Sendable` function, which cannot read it") ? .builderOfPlaceIsNotSendable : nil,
			].compactMap(\.self)
			#expect(refusals == [cell.refusal], "\(cell) is refused for another reason: \(causeLine)")
		}
	}
}
