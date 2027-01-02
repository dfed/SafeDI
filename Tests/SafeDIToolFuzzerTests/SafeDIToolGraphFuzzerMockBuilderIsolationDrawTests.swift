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

/// The draw of a type whose `mockAttributes` isolate it to the main actor, replaced in a mock by a closure written on no
/// actor (`GraphFuzzerMockBuilderIsolationDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_acceptsAtLeastTheFloor…`: `isAccepted_isTrue_forEachOfTheFloorsSeeds` asks more, that every seed is
///   accepted.
/// - `knownIssues_areAmongTheFloorsSeeds…` and `outcomes_failOnlyAsKnownIssues…`: the draw has no known issue, so
///   `outcomes_pass_forEachOfTheFloorsSeeds` asks that every seed passes.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - The fix's own graph, `generate_writesTheFixedCode…` and `generate_writesTheSameAppCode…`:
///   `SafeDIToolMockBuilderIsolationTests.mock_typesBuilderWithMockAttributes_whenMainActorTypeWithoutMockAttributesReceivesType`
///   pins the whole output, with a caller on no actor.
struct SafeDIToolGraphFuzzerMockBuilderIsolationDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerMockBuilderIsolationDraw.draw(seed: seed)
			let second = GraphFuzzerMockBuilderIsolationDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerMockBuilderIsolationDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerMockBuilderIsolationDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerMockBuilderIsolationDraw.probePaths(of: first) == GraphFuzzerMockBuilderIsolationDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockBuilderIsolationDraw.draw(seed:))
		let fixShapes = draws.filter(\.isTheFixShape)
		for wrapper in GraphFuzzerMockBuilderIsolationDraw.Wrapper.allCases {
			for receiveRenamed in [false, true] {
				#expect(fixShapes.contains { $0.receiveWrapper == wrapper && $0.receiveRenamed == receiveRenamed }, "receive \(wrapper) renamed \(receiveRenamed)")
			}
			for panelBuildsRow in [false, true] {
				#expect(fixShapes.contains { $0.receiveWrapper == wrapper && $0.panelBuildsRow == panelBuildsRow }, "receive \(wrapper) in a row \(panelBuildsRow)")
			}
			#expect(fixShapes.contains { $0.screenWrapper == wrapper }, "screen \(wrapper)")
		}
		#expect(fixShapes.contains { $0.screenWrapper == nil })
		for leafIsInFeatureModule in [false, true] {
			for integration in MultiModuleIntegration.allCases {
				#expect(fixShapes.contains { $0.leafIsInFeatureModule == leafIsInFeatureModule && $0.integration == integration }, "leaf in feature module \(leafIsInFeatureModule) integration \(integration)")
			}
		}
		for panelIsDeclaredFirst in [false, true] {
			#expect(fixShapes.contains { $0.screenWrapper != nil && $0.panelIsDeclaredFirst == panelIsDeclaredFirst }, "panel first \(panelIsDeclaredFirst)")
		}
		// The neighbouring cases, each alone.
		#expect(draws.contains { $0.panelSpellsMockAttributes && !$0.leafInitializerSpellsMainActor })
		#expect(draws.contains { !$0.panelSpellsMockAttributes && $0.leafInitializerSpellsMainActor })
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isTrue_forEachOfTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerMockBuilderIsolationDraw.graph(of: GraphFuzzerMockBuilderIsolationDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == [])
	}

	/// Judges every seed of the floor, in one batch of the comparator. The draw has no known issue.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forEachOfTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs of the fix's shape fails here. It reads the same batch as the test above,
	/// compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFixShapeInTheFloorsSeeds() async throws {
		let judgedCount = try await zip((UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMockBuilderIsolationDraw.draw(seed:)), Self.floorOutcomes.value).count { $0.isTheFixShape && $1.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs of the fix's shape judged")
	}

	/// Without the fix, 39 of the floor's 60 seeds fail, these three among them: the closure for `Leaf`'s builder does not
	/// compile on no actor.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for seed in Self.reFindingSeeds {
			let outcome = try #require(outcomes.indices.contains(Int(seed)) ? outcomes[Int(seed)] : nil)
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerMockBuilderIsolationDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose generated builders lose their isolation, so a pass means the closures were compiled
	/// against the builders' types, and the message says why the closure doesn't compile.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayProbesDoNotRun_whenTheGeneratedBuildersLoseTheirIsolation() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerMockBuilderIsolationDraw.graph(of: GraphFuzzerMockBuilderIsolationDraw.draw(seed: Self.reFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode.replacingOccurrences(of: "@MainActor () -> ", with: "() -> ")
		})
		#expect(outcomes == [.probesDoNotRun(causeLine: "main.swift:11:163: error: call to main actor-isolated static method 'mock()' in a synchronous nonisolated context [#ActorIsolatedCall]")])
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsTheOtherLeaf() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerMockBuilderIsolationDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "mock builder isolation seed \(seed)",
				modules: GraphFuzzerMockBuilderIsolationDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerMockBuilderIsolationDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: $0.expected == "built" ? "replaced" : "built") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects the other leaf: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerMockBuilderIsolationDraw.graph(of: GraphFuzzerMockBuilderIsolationDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 60
	/// Seeds of the floor that fail with the fix reverted.
	private static let reFindingSeeds: [UInt64] = [0, 1, 2]
	/// The least graphs of the fix's shape judged.
	private static let judgedSeedFloor = 10
}
