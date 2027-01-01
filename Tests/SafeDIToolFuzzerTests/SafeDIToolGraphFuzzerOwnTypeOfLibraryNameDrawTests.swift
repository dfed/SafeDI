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
@testable import SafeDICore
@testable import SafeDIToolTestSupport

/// The draw of apps whose types share their names with a library’s or with nested ones (`GraphFuzzerOwnTypeOfLibraryNameDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without, since the template's oracle judges the draw, and the suite's own `draw_…` and
/// `outcomes_…` tests hold the rest:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has a probe.
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_passOrAreRefused_inTheFloorsSeeds`
///   expects each seed to pass or to be refused, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test covers all of the
///   floor's seeds.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerOwnTypeOfLibraryNameDrawTests {
	typealias Drawing = GraphFuzzerOwnTypeOfLibraryNameDraw

	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = Drawing.draw(seed: seed)
			let second = Drawing.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(Drawing.modules(of: first).map(\.swiftFileContentByFilePath) == Drawing.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(Drawing.probePaths(of: first) == Drawing.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		for way in Drawing.Way.allCases {
			for nesting in Drawing.Nesting.allCases {
				#expect(draws.contains { $0.way == way && $0.nesting == nesting }, "\(way), nested in \(nesting)")
			}
			for isSendable in [false, true] {
				#expect(draws.contains { $0.way == way && $0.opensBySendableBuilder == isSendable }, "\(way), `Sendable` \(isSendable)")
			}
		}
		for ownType in Drawing.OwnType.allCases {
			#expect(draws.contains { $0.ownType == ownType }, "the app’s type is \(ownType)")
		}
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.libraryReceivesOnlyIfAvailable == isDrawn }, "the library receives the value only if available \(isDrawn)")
			#expect(draws.contains { $0.stickerReceivesOnlyIfAvailable == isDrawn }, "the app’s type receives the value only if available \(isDrawn)")
			#expect(draws.contains { $0.reversesDeclarations == isDrawn }, "declarations are reversed \(isDrawn)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator: each `Sticker` holds the `Den` of `Root`. SafeDI refuses exactly the graphs whose
	/// `Sticker` requires a value that `Door`, which a screen builds beside the place, receives only if available.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passOrAreRefused_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(Drawing.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			if draw.requiresWhatDoorReceivesOnlyIfAvailable {
				guard case .rejected = outcome else {
					Issue.record("Seed \(draw.seed) is not refused: \(outcome)")
					continue
				}
			} else {
				#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
			}
		}
		#expect(outcomes.count { $0 == .passed } >= 40)
	}

	/// The oracle fails a graph whose probes expect what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(Drawing.draw(seed:)).filter { !$0.requiresWhatDoorReceivesOnlyIfAvailable }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "own type of library name seed \(draw.seed)",
				modules: Drawing.modules(of: draw),
				integration: draw.integration,
				probePaths: Drawing.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by probes that expect other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges. Seed 1 fails where code in an extension of `Root` names `Root`’s nested type, seed 6 where SafeDI
	/// reads the app’s `Den` beneath a loop as the library’s, and seed 7 where it does so beneath a screen that opens in two ways.
	private static let floorSeedCount: UInt64 = 60
}
