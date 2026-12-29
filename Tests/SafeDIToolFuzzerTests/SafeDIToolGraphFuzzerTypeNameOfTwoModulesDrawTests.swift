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

/// The draw of two types of one name in two modules between a value and a library’s place
/// (`GraphFuzzerTypeNameOfTwoModulesDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…` and `outcomes_judgeAtLeastTheFloor…`: none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges each that SafeDI accepts.
struct SafeDIToolGraphFuzzerTypeNameOfTwoModulesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTypeNameOfTwoModulesDraw.draw(seed: seed)
			let second = GraphFuzzerTypeNameOfTwoModulesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTypeNameOfTwoModulesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerTypeNameOfTwoModulesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerTypeNameOfTwoModulesDraw.probePaths(of: first) == GraphFuzzerTypeNameOfTwoModulesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerTypeNameOfTwoModulesDraw.draw(seed: $0) }
		for lampOfRoom in GraphFuzzerTypeNameOfTwoModulesDraw.Source.allCases {
			for lampOfCorner in GraphFuzzerTypeNameOfTwoModulesDraw.Source.allCases {
				#expect(draws.contains { $0.lampOfRoom == lampOfRoom && $0.lampOfCorner == lampOfCorner }, "\(lampOfRoom), \(lampOfCorner)")
			}
		}
		for modulesShareTheName in [false, true] {
			for isDrawn in [false, true] {
				let ofName = draws.filter { $0.modulesShareTheName == modulesShareTheName }
				#expect(ofName.contains { $0.isRefused == isDrawn }, "refused \(isDrawn)")
				#expect(ofName.contains { $0.hasAttic == isDrawn && !$0.isRefused }, "attic \(isDrawn)")
				#expect(ofName.contains { $0.wrappersAreSendable == isDrawn && !$0.isRefused }, "Sendable \(isDrawn)")
				#expect(ofName.contains { $0.readIsOnlyIfAvailable == isDrawn && !$0.isRefused }, "only if available \(isDrawn)")
				#expect(ofName.contains { $0.declaresLampFirst == isDrawn && !$0.isRefused }, "lamp first \(isDrawn)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.modulesShareTheName == modulesShareTheName && $0.integration == integration }, "\(integration)")
			}
		}
		// The shape that got the root’s `lamp` at the second place while the look-up went by names.
		#expect(draws.contains { $0.modulesShareTheName && $0.lampOfCorner == .forwarded && $0.wrappersAreSendable && $0.hasAttic })
	}

	/// SafeDI refuses the seeds whose value can’t reach the place, and no other.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_refusesOnlySeedsWhoseLampCannotReachThePlace_inTheFloorsSeeds() async throws {
		for draw in (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTypeNameOfTwoModulesDraw.draw(seed:)) {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerTypeNameOfTwoModulesDraw.graph(of: draw))
			#expect((refusal != nil) == draw.isRefused, "Seed \(draw.seed): \(refusal ?? "accepted")")
			if let refusal {
				#expect(refusal.contains("`T\(draw.seed)_Picture` receives `lamp: "), "Seed \(draw.seed): \(refusal)")
			}
		}
	}

	/// Judges every seed of the floor that SafeDI accepts, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = Self.acceptedDraws
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerTypeNameOfTwoModulesDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.acceptedDraws.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "type name of two modules seed \(draw.seed)",
				modules: GraphFuzzerTypeNameOfTwoModulesDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerTypeNameOfTwoModulesDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another lamp") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor holds.
	private static let floorSeedCount: UInt64 = 120

	/// The draws of the floor’s seeds that SafeDI accepts.
	private static var acceptedDraws: [GraphFuzzerTypeNameOfTwoModulesDraw.Draw] {
		(UInt64(0)..<floorSeedCount).map(GraphFuzzerTypeNameOfTwoModulesDraw.draw(seed:)).filter { !$0.isRefused }
	}
}
