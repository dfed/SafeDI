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

/// The loop mates chain draw (`GraphFuzzerLoopMatesChainDraw`), from the template, judged by `GraphFuzzerTemplateOracle`.
///
/// The loop mates draw's tests not copied, each with its reason: the oracle's firing checks
/// (`outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken`,
/// `outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny`, `outcomes_sayNoProbes_whenAGraphHasNoProbe`,
/// `outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled`) and the limit of the probes
/// (`probePaths_throw_whenTheGraphHasMorePathsThanTheLimit`) test the oracle and the probes this draw shares with the
/// loop mates draw (`SafeDIToolGraphFuzzerLoopMatesDrawTests`); the fix's smallest graph is the hand test
/// `SafeDIToolNodeRecordsLoopMatesTests.generate_makesRootsMateAgainThroughRootsReceivedFunction_whenChainToWrappingBodyDeclaresAnotherMatesLabel`.
struct SafeDIToolGraphFuzzerLoopMatesChainDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() throws {
		for seed in Self.floorSeeds {
			let first = GraphFuzzerLoopMatesChainDraw.draw(seed: seed)
			let second = GraphFuzzerLoopMatesChainDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopMatesChainDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopMatesChainDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(try GraphFuzzerLoopMatesChainDraw.probePaths(of: first) == GraphFuzzerLoopMatesChainDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = Self.floorSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:))
		for isSendable in [false, true] {
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.isSendable == isSendable && $0.loopInFeatureModule == loopInFeatureModule }, "fix shape, sendable \(isSendable) feature module \(loopInFeatureModule)")
			}
		}
		for reversed in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.rootReversed == reversed })
			#expect(draws.contains { $0.isTheFixShape && $0.screenReversed == reversed })
			#expect(draws.contains { $0.isTheFixShape && $0.panelReversed == reversed })
		}
		for integration in MultiModuleIntegration.allCases {
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.integration == integration && $0.loopInFeatureModule == loopInFeatureModule }, "integration \(integration) feature module \(loopInFeatureModule)")
			}
		}
		for wrapper in [GraphFuzzerTemplateDraw.Wrapper.instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator] {
			#expect(draws.contains { $0.isTheFixShape && $0.loopWrapper == wrapper }, "loop wrapper \(wrapper)")
		}
		for screenBuildsOwnBadge in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.screenBuildsOwnBadge == screenBuildsOwnBadge }, "screen builds its own badge \(screenBuildsOwnBadge)")
		}
		for badgeDeclaredOnlyIfAvailable in [false, true] {
			for receivesBadgeOnlyIfAvailable in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.badgeDeclaredOnlyIfAvailable == badgeDeclaredOnlyIfAvailable && $0.receivesBadgeOnlyIfAvailable == receivesBadgeOnlyIfAvailable }, "badge declared only if available \(badgeDeclaredOnlyIfAvailable), received only if available \(receivesBadgeOnlyIfAvailable)")
			}
		}
		for receivesBuildersOnlyIfAvailable in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.receivesBuildersOnlyIfAvailable == receivesBuildersOnlyIfAvailable }, "builders received only if available \(receivesBuildersOnlyIfAvailable)")
		}
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.top == top }, "top \(top)")
		}
		#expect(draws.contains { $0.isTheFixShape && $0.top == .seam && !$0.loopInFeatureModule }, "seam in the app module")
		#expect(draws.contains { $0.isTheFixShape && $0.top == .seam && $0.loopInFeatureModule }, "seam in the feature module")
		#expect(draws.contains { !$0.rowBuildsChildBuilder })
		#expect(draws.contains { $0.childReceivesPanelBuilder })
	}

	@Test
	func draw_drawsTheFixsShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = Self.floorSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Self.floorSeeds
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: seed)))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	func knownIssues_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssues.keys.allSatisfy(Self.floorSeeds.contains), "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(Self.floorSeeds, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges nothing fails here, and so does one that judges too few graphs of the fix's shape. It
	/// reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		try #require(outcomes.count == Self.floorSeeds.count)
		let draws = Self.floorSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:))
		let judgedCount = outcomes.count(where: \.isJudged)
		let fixShapeJudgedCount = zip(draws, outcomes).count(where: { $0.0.isTheFixShape && $0.1.isJudged })
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeeds.count) judged")
		#expect(fixShapeJudgedCount >= Self.judgedSeedFloor, "\(fixShapeJudgedCount) of the fix's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: floorSeeds.map { try graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0)) })
	}

	@Test
	func reFindingSeeds_areOfTheFixsShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// With the fix's change to `NodeRecords.rootReceivedFunctionNames(of:madeAgainIn:)` reverted, the line gives the
	/// `Panel` that `otherPanelBuilder` builds two laps round the loop another `Badge` than the top's, which release 2.4.5
	/// hands it, where `Screen` builds its own `badge` (seeds 2, 16, 20, 21 and 29), and refuses the production root tree
	/// where `Screen` receives the top's (seeds 26, 38, 95 and 159); with the fix, each reads 2.4.5's values.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let draws = Self.reFindingSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { try Self.graph(of: $0) })
		#expect(outcomes == draws.map { _ in .passed })
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let graph = try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: Self.reFindingSeeds[0]))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: graph.name,
			modules: graph.modules,
			integration: graph.integration,
			probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") },
		)])
		#expect(outcomes == [.readsOtherValues(causeLine: "C2_Root panelBuilder badge: reads String \"node0.badge\" where the draw reads a read the draw never makes")])
	}

	private static func graph(of draw: GraphFuzzerLoopMatesChainDraw.Draw) throws -> GraphFuzzerTemplateOracle.Graph {
		try GraphFuzzerTemplateOracle.Graph(
			name: "loop mates chain seed \(draw.seed)",
			modules: GraphFuzzerLoopMatesChainDraw.modules(of: draw),
			integration: draw.integration,
			probePaths: GraphFuzzerLoopMatesChainDraw.probePaths(of: draw),
		)
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix. Seed 3, inside a fill, with
	/// every type `Sendable` and `Child` receiving `panelBuilder`: two laps round the loop, the `Panel` that
	/// `otherPanelBuilder` builds reads another `Badge` than the top's, which release 2.4.5 and 2.4.6 hand it, with the
	/// fix and without it (`GraphFuzzerFindings.md`, the loop mates chain draw's fill value row). Seeds 43 and 67, the
	/// fix's shape inside a fill, `Sendable` (43) and not (67), where `Screen` builds its own `badge` (43) or receives it
	/// (67): the line refuses the fill's tree, with the fix and without it, where 2.4.5 and 2.4.6 generate it and agree
	/// on every value (`GraphFuzzerFindings.md`, the loop mates chain draw's fill row).
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [
		3: .readsOtherValues(causeLine: #"C3_Root host dashboard panelBuilder screenBuilder panelBuilder screenBuilder otherPanelBuilder badge: reads String "node4.badge" where the draw reads node2.badge"#),
		43: .rejected(causeLine: "App.swift:21:1: error: SafeDI cannot yet generate code for `C43_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
		67: .rejected(causeLine: "App.swift:21:1: error: SafeDI cannot yet generate code for `C67_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	/// The first 23 seeds, and seeds of the fix's shape they do not draw: two more that re-find the fix (26, 29), inside
	/// a fill (43, 63, 67, 146), and with `Screen` receiving the top's `badge` under each integration in the plain half
	/// (95, 159) and in the `Sendable` half (38).
	private static let floorSeeds: [UInt64] = Array(0..<23) + [26, 29, 38, 43, 63, 67, 95, 146, 159]

	/// Every seed of the floor but the two refused known issues.
	private static let acceptedSeedFloor = 30

	/// The floor's 22 graphs of the fix's shape but the two refused known issues.
	private static let judgedSeedFloor = 20

	private static let reFindingSeeds: [UInt64] = [2, 16, 20, 21, 26, 29, 38, 95, 159]
}
