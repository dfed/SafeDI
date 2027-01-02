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

/// The draw of library screens that open one another in a circle and hand on a value that most never read
/// (`GraphFuzzerUnreadValueInCircleDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`). While a library
/// type’s initializer took a closure and made a lazy value of its own from it, 30 of the floor’s seeds freed the draft
/// deeper in the stack with every round (0, 14, 17, 20, 21 and 26 are the first).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has two probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…` and `outcomes_pass_forTheSeeds…`:
///   none has a known issue, and `outcomes_pass_inTheFloorsSeeds` judges each.
struct SafeDIToolGraphFuzzerUnreadValueInCircleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerUnreadValueInCircleDraw.draw(seed: seed)
			let second = GraphFuzzerUnreadValueInCircleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerUnreadValueInCircleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerUnreadValueInCircleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerUnreadValueInCircleDraw.probePaths(of: first) == GraphFuzzerUnreadValueInCircleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnreadValueInCircleDraw.draw(seed:))
		for receive in GraphFuzzerUnreadValueInCircleDraw.Receive.allCases {
			let ofReceive = draws.filter { $0.receive == receive }
			for isDrawn in [false, true] {
				#expect(ofReceive.contains { $0.isClosedByApp == isDrawn }, "\(receive), closed by the app \(isDrawn)")
				#expect(ofReceive.contains { $0.isReversed == isDrawn }, "\(receive), reversed \(isDrawn)")
				#expect(ofReceive.contains { $0.isReaderLibraryType == isDrawn }, "\(receive), reader a library type \(isDrawn)")
				#expect(ofReceive.contains { ($0.screenReadingDraft != nil) == isDrawn }, "\(receive), a screen reads the draft \(isDrawn)")
				#expect(ofReceive.contains { $0.isBuilderSendable == isDrawn } || (receive == .lazy && isDrawn), "\(receive), `Sendable` builders \(isDrawn)")
				#expect(ofReceive.contains { ($0.integration == .moduleInfo) == isDrawn }, "\(receive), as Bazel \(isDrawn)")
			}
			for screenCount in 1...3 {
				#expect(ofReceive.contains { $0.areLibraryTypes.count == screenCount }, "\(receive), \(screenCount) screens")
			}
		}
		for rootForm in GraphFuzzerUnreadValueInCircleDraw.Form.allCases {
			#expect(draws.contains { $0.rootForm == rootForm && $0.receive == .required }, "the root’s draft as \(rootForm), required")
			#expect(draws.contains { $0.rootForm == rootForm && $0.receive == .onlyIfAvailable }, "the root’s draft as \(rootForm), only if available")
		}
		#expect(draws.contains { $0.areLibraryTypes.contains(false) })
	}

	/// Judges every seed of the floor, in one batch of the comparator for each integration.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnreadValueInCircleDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerUnreadValueInCircleDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probes expect what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerUnreadValueInCircleDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "unread value in circle seed \(draw.seed)",
				modules: GraphFuzzerUnreadValueInCircleDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerUnreadValueInCircleDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "false") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by probes that expect another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120
}
