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

/// The draw of one type name in two modules (`GraphFuzzerSharedTypeNameDraw`), judged by the template’s oracle
/// (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `outcomes_judgeAtLeastTheFloor…`: `outcomes_pass…` and `outcomes_sayTypeIsAmbiguous…` judge every graph.
struct SafeDIToolGraphFuzzerSharedTypeNameDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSharedTypeNameDraw.draw(seed: seed)
			let second = GraphFuzzerSharedTypeNameDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSharedTypeNameDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSharedTypeNameDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerSharedTypeNameDraw.probePaths(of: first) == GraphFuzzerSharedTypeNameDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSharedTypeNameDraw.draw(seed:))
		for secondSession in GraphFuzzerSharedTypeNameDraw.SecondSession.allCases {
			for sessionHasDependency in [false, true] {
				#expect(draws.contains { $0.secondSession == secondSession && $0.sessionHasDependency == sessionHasDependency && $0.claim == .fillsThePlace }, "\(secondSession), \(sessionHasDependency)")
			}
		}
		for kind in GraphFuzzerSharedTypeNameDraw.Kind.allCases {
			#expect(draws.contains { $0.kind == kind && $0.appNeedsModuleName }, "\(kind)")
		}
		for claim in GraphFuzzerSharedTypeNameDraw.Claim.allCases {
			#expect(draws.contains { $0.claim == claim && $0.secondSession == .nowhere }, "\(claim)")
		}
		for place in GraphFuzzerSharedTypeNameDraw.Place.allCases {
			#expect(draws.contains { $0.place == place && !$0.appNeedsModuleName }, "\(place)")
		}
		for wrapper in GraphFuzzerSharedTypeNameDraw.Wrapper.allCases {
			#expect(draws.contains { $0.wrappers.contains(wrapper) && $0.wrappers.count == 2 && !$0.appNeedsModuleName }, "\(wrapper)")
		}
		for isDrawn in [false, true] {
			for appNeedsModuleName in [false, true] {
				let ofNeed = draws.filter { $0.appNeedsModuleName == appNeedsModuleName }
				#expect(ofNeed.contains { $0.hasHall == isDrawn }, "hall \(isDrawn)")
				#expect(ofNeed.contains { $0.readIsOnlyIfAvailable == isDrawn }, "only if available \(isDrawn)")
				#expect(ofNeed.contains { $0.declaresSessionFirst == isDrawn }, "session first \(isDrawn)")
				#expect(ofNeed.contains { ($0.wrappers.count == 2) == isDrawn }, "two owners \(isDrawn)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor but those of `outcomes_sayTypeIsAmbiguous…`. Where the app’s module sees two types of a name
	/// that generated code spells, the code says which module’s it means.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"), arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whetherOrNotTheAppNeedsAModuleName(needsModuleName: Bool) async throws {
		let draws = Self.draws(needingModuleName: needsModuleName).filter { !$0.needsModuleNameForResultAlone }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerSharedTypeNameDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// A known gap, and one of SafeDI 2.4.6 too: the app stops with Swift’s error and never builds with another value.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayTypeIsAmbiguous_whereOnlyTheResultOfAFunctionNeedsAModuleName() async throws {
		let draws = Self.draws(needingModuleName: true).filter(\.needsModuleNameForResultAlone)
		#expect(draws.map(\.seed) == [27, 38, 41, 60, 80, 103, 119])
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerSharedTypeNameDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			guard case let .generatedCodeDoesNotCompile(causeLine) = outcome, causeLine.hasSuffix("error: 'T\(draw.seed)_Session' is ambiguous for type lookup in this context") else {
				Issue.record("Seed \(draw.seed) doesn’t stop with Swift’s error: \(outcome)")
				continue
			}
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws(needingModuleName: false).prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "shared type name seed \(draw.seed)",
				modules: GraphFuzzerSharedTypeNameDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerSharedTypeNameDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another session") },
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

	private static func draws(needingModuleName: Bool) -> [GraphFuzzerSharedTypeNameDraw.Draw] {
		(UInt64(0)..<floorSeedCount).map(GraphFuzzerSharedTypeNameDraw.draw(seed:)).filter { $0.appNeedsModuleName == needingModuleName }
	}
}
