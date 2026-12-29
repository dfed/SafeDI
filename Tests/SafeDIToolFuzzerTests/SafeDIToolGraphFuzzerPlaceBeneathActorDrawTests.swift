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

/// The draw of an open place in a library's actor or in what fills the actor's own place (`GraphFuzzerPlaceBeneathActorDraw`),
/// judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`, `knownIssues_…` and `outcomes_failOnlyAsKnownIssues…`: `outcomes_pass_inTheFloorsSeeds` expects
///   SafeDI to accept every seed, and the draw has no known issue.
/// - `outcomes_judgeAtLeastTheFloor…`, `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: the same test expects all of the
///   floor's seeds to pass, and only a judged graph passes. The suite names no seed that fails without the repair.
/// - `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…`, `outcomes_sayNoProbes…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerPlaceBeneathActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerPlaceBeneathActorDraw.draw(seed: seed)
			let second = GraphFuzzerPlaceBeneathActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeneathActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceBeneathActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerPlaceBeneathActorDraw.probePaths(of: first) == GraphFuzzerPlaceBeneathActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBeneathActorDraw.draw(seed:))
		for owner in GraphFuzzerPlaceBeneathActorDraw.Owner.allCases {
			for standing in GraphFuzzerPlaceBeneathActorDraw.Standing.allCases {
				#expect(draws.contains { !$0.isActor && $0.standing == standing && $0.owner == owner }, "class, \(standing), \(owner)")
				for holding in owner != .sheet || standing != .page ? GraphFuzzerPlaceBeneathActorDraw.Holding.allCases : [] {
					#expect(draws.contains { $0.isActor && $0.standing == standing && $0.owner == owner && $0.holding == holding }, "actor, \(standing), \(owner), \(holding)")
				}
			}
		}
		for isActor in [false, true] {
			for ledger in isActor ? [nil, .sendable] : [nil, GraphFuzzerPlaceBeneathActorDraw.Ledger.sendable, .notSendable] {
				#expect(draws.contains { $0.isActor == isActor && $0.ledger == ledger }, "actor \(isActor), \(String(describing: ledger))")
			}
		}
		for isActor in [false, true] {
			for standing in [GraphFuzzerPlaceBeneathActorDraw.Standing.page, .place] {
				for opensInSendableFunction in [false, true] {
					let isDrawn = draws.contains { $0.owner == .tabInLoop && $0.isActor == isActor && $0.standing == standing && $0.opensNextSheetInSendableFunction == opensInSendableFunction }
					#expect(isDrawn, "actor \(isActor), \(standing), `Sendable` builder \(opensInSendableFunction)")
				}
			}
		}
		for integration in MultiModuleIntegration.allCases {
			for isPageInFurtherLibraries in [false, true] {
				for hasPin in [false, true] {
					#expect(draws.contains { $0.isActor && $0.integration == integration && $0.isPageInFurtherLibraries == isPageInFurtherLibraries && $0.hasPin == hasPin }, "\(integration), further libraries \(isPageInFurtherLibraries), Pin \(hasPin)")
				}
			}
		}
		// SafeDI wrote a library here that Swift 6 refuses until an actor counted as one in a module that doesn’t know its type.
		#expect(draws.contains {
			$0.isActor && $0.standing == .deskOnShelf && $0.owner == .sheet && !$0.hasPin && $0.isPageInFurtherLibraries && $0.integration == .moduleInfo
		}, "An actor’s empty place, in the code of a module that doesn’t know the actor")
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerPlaceBeneathActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerPlaceBeneathActorDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerPlaceBeneathActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "place beneath actor seed \(draw.seed)",
				modules: GraphFuzzerPlaceBeneathActorDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerPlaceBeneathActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
			)
		})
		for (draw, outcome) in zip(draws, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(draw.seed) is not failed by a probe that expects other values: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 250
}
