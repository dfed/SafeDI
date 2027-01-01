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

/// The draw of a loop that reads a lazy value which its own code doesn’t create (`GraphFuzzerLazyValueFromOutsideLoopDraw`),
/// judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph that SafeDI accepts has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, and
///   `outcomes_passOrReportTheLazyValue…` expects an outcome of every seed.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects each seed that
///   needs no error to pass. Without the fixes, SafeDI accepts seeds that `isRefused` names.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerLazyValueFromOutsideLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyValueFromOutsideLoopDraw.draw(seed: seed)
			let second = GraphFuzzerLazyValueFromOutsideLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyValueFromOutsideLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyValueFromOutsideLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyValueFromOutsideLoopDraw.probePaths(of: first) == GraphFuzzerLazyValueFromOutsideLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueFromOutsideLoopDraw.draw(seed:))
		for way in GraphFuzzerLazyValueFromOutsideLoopDraw.Way.allCases {
			for isRefused in [false, true] {
				let drawsOfWay = draws.filter { $0.way == way && $0.isRefused == isRefused }
				#expect(drawsOfWay.count >= 10, "\(way), refused \(isRefused)")
				for isDrawn in [false, true] {
					#expect(drawsOfWay.count { $0.hasReader == isDrawn } >= 3, "\(way), refused \(isRefused), reader \(isDrawn)")
					#expect(drawsOfWay.count { $0.hasStep == isDrawn } >= 3, "\(way), refused \(isRefused), step \(isDrawn)")
					#expect(drawsOfWay.count { $0.isReversed == isDrawn } >= 3, "\(way), refused \(isRefused), reversed \(isDrawn)")
					#expect(drawsOfWay.count { $0.isFirstBuilderSendable == isDrawn } >= 3, "\(way), refused \(isRefused), first builder Sendable \(isDrawn)")
				}
				for integration in MultiModuleIntegration.allCases {
					#expect(drawsOfWay.count { $0.integration == integration } >= 3, "\(way), refused \(isRefused), \(integration)")
				}
			}
			#expect(draws.contains { $0.way == way && $0.value == .plainWrapper && !$0.isRefused }, "\(way), plain builders alone")
		}
		let forwarded = draws.filter { $0.way == .forwarded }
		for receipt in GraphFuzzerLazyValueFromOutsideLoopDraw.Receipt.allCases {
			#expect(forwarded.count { $0.isRefused && $0.receipt == receipt } >= 3, "refused \(receipt)")
			#expect(forwarded.count { !$0.isRefused && $0.receipt == receipt } >= 3, "accepted \(receipt)")
		}
		for value in GraphFuzzerLazyValueFromOutsideLoopDraw.Value.allCases {
			#expect(forwarded.count { $0.value == value } >= 5, "\(value)")
		}
		for isInLibrary in [false, true] {
			#expect(forwarded.count { $0.isInLibrary == isInLibrary } >= 10, "in library \(isInLibrary)")
		}
		for hall in GraphFuzzerLazyValueFromOutsideLoopDraw.Hold.allCases {
			#expect(draws.count { $0.way == .place && $0.hall == hall } >= 5, "\(hall)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: SafeDI names the lazy value that a `Sendable` builder would
	/// take along, and builds each graph that declares it as that error says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrReportTheLazyValue_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueFromOutsideLoopDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLazyValueFromOutsideLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			guard draw.isRefused else {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
				continue
			}
			guard case let .rejected(causeLine) = outcome else {
				Issue.record("Seed \(draw.seed) isn’t refused: \(outcome)")
				continue
			}
			let owner = draw.typePrefix + (draw.way == .forwarded ? "Front" : "Hall")
			#expect(causeLine.contains("cannot capture `leaf: \(draw.valueType)` on `\(owner)`, because `\(draw.valueType)` is not `Sendable`."), "Seed \(draw.seed): \(causeLine)")
			if draw.way == .forwarded {
				let instance = "\(draw.typePrefix)Leaf"
				let asReceived = draw.receipt == .wrapper ? " and receive it here as `\(instance)`" : ""
				#expect(causeLine.contains(" Declare `leaf` on `\(owner)` as `@Forwarded let leaf: \(instance)`\(asReceived) to fix"), "Seed \(draw.seed): \(causeLine)")
			}
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOneLeaf() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyValueFromOutsideLoopDraw.draw(seed:)).filter { !$0.isRefused }.prefix(3)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "lazy value from outside loop seed \(draw.seed)",
				modules: GraphFuzzerLazyValueFromOutsideLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLazyValueFromOutsideLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "6 the same, 1 leaves") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects one leaf: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor’s batch judges.
	private static let floorSeedCount: UInt64 = 120
}
