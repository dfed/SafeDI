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

/// The draw of a library’s place in a loop that no module fills (`GraphFuzzerPlaceNobodyFillsDraw`), judged by the template’s oracle
/// (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the two tests of the floor’s seeds judge every one of them, and name
///   those that SafeDI refuses.
struct SafeDIToolGraphFuzzerPlaceNobodyFillsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for first in Self.draws {
			let second = GraphFuzzerPlaceNobodyFillsDraw.draw(seed: first.seed)
			#expect(first == second, "Seed \(first.seed)")
			#expect(GraphFuzzerPlaceNobodyFillsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceNobodyFillsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(first.seed)")
			#expect(GraphFuzzerPlaceNobodyFillsDraw.probePaths(of: first) == GraphFuzzerPlaceNobodyFillsDraw.probePaths(of: second), "Seed \(first.seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		for isFilled in [false, true] {
			let draws = Self.draws.filter { ($0.filler != .nobody) == isFilled }
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.opensPostAsSendable == isDrawn }, "Sendable post \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.opensAuthorAsSendable == isDrawn }, "Sendable author \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.opensSenderAsSendable == isDrawn }, "Sendable sender \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.hasFeed == isDrawn }, "feed \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.homeOpensProfile == isDrawn }, "profile at home \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.homeSeesPosts == isDrawn }, "posts seen \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.isSceneBeneathApp == isDrawn }, "scene beneath app \(isDrawn), filled \(isFilled)")
				#expect(draws.contains { $0.isReversed == isDrawn }, "reversed \(isDrawn), filled \(isFilled)")
			}
			for hold in GraphFuzzerPlaceNobodyFillsDraw.Hold.allCases {
				#expect(draws.contains { $0.scene == hold }, "\(hold), filled \(isFilled)")
			}
			for buildTool in GraphFuzzerPlaceNobodyFillsDraw.BuildTool.allCases {
				#expect(draws.contains { $0.buildTool == buildTool }, "\(buildTool), filled \(isFilled)")
			}
		}
		for filler in GraphFuzzerPlaceNobodyFillsDraw.Filler.allCases {
			#expect(Self.draws.contains { $0.filler == filler }, "\(filler)")
		}
	}

	/// `nil` is right in every round where nobody fills the place, so SafeDI has nothing to refuse. Seeds 3, 5, 11, 17, 25, 39, 40,
	/// 44 and 46 find the fix again: without it, SafeDI refuses each of them in the scene’s module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenNobodyFillsThePlace() async throws {
		let draws = Self.draws.filter { $0.filler == .nobody }
		for (draw, outcome) in try await Self.judged(draws, as: .production) {
			#expect(outcome == .passed, "\(draw): \(outcome)")
		}
	}

	/// Where a module fills the place, either every round has a banner or SafeDI says that it can’t hand it over. Those that
	/// `refusedSeeds` names have to be refused, so that a cure turns its seed red as well.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passButForRefusedSeeds_whenAModuleFillsThePlace() async throws {
		var refusedSeeds = Set<UInt64>()
		for (draw, outcome) in try await Self.judged(Self.draws.filter { $0.filler != .nobody }, as: .production) {
			if case let .rejected(causeLine) = outcome {
				refusedSeeds.insert(draw.seed)
				#expect(causeLine.contains("SafeDI cannot hand every `S\(draw.seed)_ProfileScreen` in `S\(draw.seed)_MainScene`’s dependency tree"), "\(draw): \(outcome)")
			} else {
				#expect(outcome == .passed, "\(draw): \(outcome)")
			}
		}
		#expect(refusedSeeds == Self.refusedSeeds, "Refused: \(refusedSeeds.sorted())")
	}

	/// The same types in one module hold what the probe expects, so the tests above compare the libraries with one module.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenOneModuleDeclaresTheFloorsTypes() async throws {
		for (draw, outcome) in try await Self.judged(Self.draws, as: .oneModule) {
			#expect(outcome == .passed, "\(draw): \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the profiles were read.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let draws = Self.draws.filter { $0.filler == .nobody }.prefix(5)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			let graph = GraphFuzzerPlaceNobodyFillsDraw.graph(of: draw)
			return GraphFuzzerTemplateOracle.Graph(
				name: graph.name,
				modules: graph.modules,
				integration: graph.integration,
				isToldOfModulesBeneath: graph.isToldOfModulesBeneath,
				probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "no profiles") },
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

	/// The draws of the floor's seeds.
	private static let draws = (UInt64(0)..<60).map(GraphFuzzerPlaceNobodyFillsDraw.draw(seed:))

	/// The seeds that SafeDI refuses in the module that fills the place, all of the kind that the draw’s description says it once
	/// refused in the scene’s module: a later round has no way to the banner there.
	private static let refusedSeeds: Set<UInt64> = [2, 16, 21, 28, 30, 38, 49, 55, 59]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func judged(_ draws: [GraphFuzzerPlaceNobodyFillsDraw.Draw], as tree: GraphFuzzerPlaceNobodyFillsDraw.Tree) async throws -> [(draw: GraphFuzzerPlaceNobodyFillsDraw.Draw, outcome: GraphFuzzerTemplateOracle.Outcome)] {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { GraphFuzzerPlaceNobodyFillsDraw.graph(of: $0, as: tree) })
		return Array(zip(draws, outcomes)).map { (draw: $0.0, outcome: $0.1) }
	}
}
