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
/// `SafeDIToolNodeRecordsLoopMatesTests.generate_handsOnRootsMate_whenChainToWrappingBodyDeclaresAnotherMatesLabel`.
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
			#expect(draws.contains { $0.rowBuildsChildBuilder && !$0.childReceivesPanelBuilder && $0.rootReversed == reversed })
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
		// The fix's shape inside a fill is drawn, and refused today (`knownIssues`).
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.top == top }, "top \(top)")
		}
		#expect(draws.contains { $0.isTheFixShape && $0.top == .seam && !$0.loopInFeatureModule }, "seam in the app module")
		#expect(draws.contains { $0.isTheFixShape && $0.top == .seam && $0.loopInFeatureModule }, "seam in the feature module")
		#expect(draws.contains { !$0.rowBuildsChildBuilder })
		#expect(draws.contains { $0.childReceivesPanelBuilder })
		// A chain that declares every mate's label, and the body's own type declaring a mate's label.
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.rowBuildsOtherPanelBuilder && $0.top == top }, "every mate's label declared, top \(top)")
		}
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.screenBuildsChildBuilder && $0.top == top }, "screen builds childBuilder, top \(top)")
		}
		#expect(draws.contains { $0.screenBuildsChildBuilder && $0.isTheFixShape }, "screen builds childBuilder in the fix's shape")
		// `Row` declaring the top's `badge` again on the chain down to `Screen`, with and without every mate's label.
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.rowBuildsOwnBadge && $0.top == top }, "row builds its own badge, top \(top)")
		}
		#expect(draws.contains { $0.rowBuildsOwnBadge && $0.rowBuildsOtherPanelBuilder }, "row builds its own badge where a chain declares every mate's label")
		#expect(draws.contains { $0.rowBuildsOwnBadge && $0.isTheFixShape }, "row builds its own badge in the fix's shape")
	}

	@Test
	func draw_drawsTheFixsShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = Self.floorSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedFixShapeSeedFloor, "The fix's shape is drawn at least as often as its judged floor")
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
		#expect(Self.knownIssuesAtTwoLaps.keys.allSatisfy(Self.floorSeeds.contains), "Every known issue at two laps is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(Self.floorSeeds, outcomes) {
			#expect(Self.withoutDiagnosticGroup(outcome) == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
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
		#expect(fixShapeJudgedCount >= Self.judgedFixShapeSeedFloor, "\(fixShapeJudgedCount) of the fix's shape judged")
		let rowBuildsOwnBadgeJudgedCount = zip(draws, outcomes).count(where: { $0.0.rowBuildsOwnBadge && $0.1.isJudged })
		#expect(rowBuildsOwnBadgeJudgedCount >= Self.judgedRowBuildsOwnBadgeSeedFloor, "\(rowBuildsOwnBadgeJudgedCount) where `Row` builds its own `badge` judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: floorSeeds.map { try graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0)) })
	}

	@Test
	func reFindingSeeds_areOfTheFixsShape_whenDrawn() {
		#expect(!Self.reFindingSeedsAtOneLap.isEmpty)
		#expect(!Self.reFindingSeedsAtTwoLaps.isEmpty)
		for draw in (Self.reFindingSeedsAtOneLap + Self.reFindingSeedsAtTwoLaps).map(GraphFuzzerLoopMatesChainDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// With the fix's change to `NodeRecords.rootReceivedFunctionNames(of:madeAgainIn:)` reverted, the line refuses the
	/// production root tree where `Screen` receives the top's `badge` (seeds 26 and 95, judged at one lap; 38 of the floor
	/// too, where `Screen` builds its own `childBuilder`, and 6, the same with no `Row`), and gives the `Panel` that `otherPanelBuilder` builds two
	/// laps round the loop another `Badge` than the top's, which release 2.4.5 hands it, where `Screen` builds its own
	/// (seed 2, judged at two laps; 20, 29 and 37 of the floor too, at two laps); with the fix, each reads 2.4.5's values.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let graphs = try Self.reFindingSeedsAtOneLap.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0)) }
			+ Self.reFindingSeedsAtTwoLaps.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0), lapLimit: 2) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes == graphs.map { _ in .passed })
	}

	/// Where `Screen` receives `otherPanelBuilder` only if available and a chain declares every mate's label (seeds 27, 122
	/// and 2624: plain, erased and `Sendable` builders; 122 and 2624 inside a seam's own tree, 27 in a production root's),
	/// `Screen`'s `_received` function hands on the `otherPanelBuilder`
	/// `Screen`'s caller handed, made again only where that is `nil`. With that reverted, the line makes it again with the
	/// `badge` `Screen` declares, so the `Panel` that `otherPanelBuilder` builds a lap below that `Screen` reads another
	/// `Badge` than the top's, which release 2.4.5 hands it: three laps reach it.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsWhoseScreenReceivesTheMateOnlyIfAvailable_atThreeLaps() async throws {
		let graphs = try Self.reFindingSeedsAtThreeLaps.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0), lapLimit: 3) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes == graphs.map { _ in .passed })
	}

	/// With the loop's function declared in the root's body and every mate made again through a `_received` function (line
	/// 0f994d83e, before the hand-on of mates a body does not declare and the placement beside the functions it calls), a
	/// root where `Row` declares the top's `badge` again on a chain that declares every mate's label gives the `Badge`
	/// that `otherPanelBuilder`'s `Panel` reads beneath `Row`'s `Child` the top's, where 2.4.5 hands it `Row`'s (roots 16
	/// and 159 and seam 54, at one lap; board cause chain-redeclared-label-binds-root-received); inside a fill, seed 3 is refused
	/// there, and two laps round it a `Panel` reads another `Badge` than the top's without the hand-on (judged at two laps
	/// here, so that the ordinary suite reaches it). With both changes, each reads 2.4.5's values.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheRedeclaredLabel() async throws {
		let graphs = try Self.reFindingRedeclaredLabelSeeds.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0)) }
			+ Self.reFindingSeedsInsideAFillAtTwoLaps.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0), lapLimit: 2) }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: graphs)
		#expect(outcomes == graphs.map { _ in .passed })
	}

	@Test
	func reFindingSeedsAtThreeLaps_receiveTheMateOnlyIfAvailableOnAChainDeclaringEveryMatesLabel_whenDrawn() {
		for draw in Self.reFindingSeedsAtThreeLaps.map(GraphFuzzerLoopMatesChainDraw.draw(seed:)) {
			#expect(draw.receivesBuildersOnlyIfAvailable && draw.rowBuildsOtherPanelBuilder, "Seed \(draw.seed) does not have Screen receive otherPanelBuilder only if available on a chain declaring every mate's label")
		}
		// The rule runs in a seam's own tree as in a production root's: the batch holds both tops.
		let tops = Self.reFindingSeedsAtThreeLaps.map { GraphFuzzerLoopMatesChainDraw.draw(seed: $0).top }
		#expect(tops.contains(.root) && tops.contains(.seam))
	}

	@Test
	func reFindingRedeclaredLabelSeeds_redeclareTheTopsBadgeOnAChainDeclaringEveryMatesLabel_whenDrawn() {
		for draw in Self.reFindingRedeclaredLabelSeeds.map(GraphFuzzerLoopMatesChainDraw.draw(seed:)) {
			#expect(draw.rowBuildsOwnBadge && draw.rowBuildsOtherPanelBuilder, "Seed \(draw.seed) does not redeclare the top's badge on Row's chain")
		}
		for draw in Self.reFindingSeedsInsideAFillAtTwoLaps.map(GraphFuzzerLoopMatesChainDraw.draw(seed:)) {
			#expect(draw.top == .fill, "Seed \(draw.seed) is not inside a fill")
		}
	}

	/// The whole floor judged two laps round each loop, where the `Panel` whose `Badge` the fix changes is built: about
	/// 350 s, so it runs only when `SAFEDI_LOOP_MATES_CHAIN_TWO_LAPS` is set: release acceptance's run before a release
	/// cut sets it ("Judge the Loop Mates Chain Draw Two Laps Deep on Linux", under `release-acceptance.yml`'s
	/// `long_draws`, which a Graph Fuzzer run's `release_acceptance` passes), and a Verify or Graph Fuzzer run's
	/// `switches` input can set it for a branch. No pull request's run sets it.
	@Test(.enabled(if: ProcessInfo.processInfo.environment["SAFEDI_LOOP_MATES_CHAIN_TWO_LAPS"] != nil && compileVerificationIsEnabled, "Set SAFEDI_LOOP_MATES_CHAIN_TWO_LAPS to judge the floor two laps deep"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssuesAtTwoLaps_inTheFloorsSeeds() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.floorSeeds.map { try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: $0), lapLimit: 2) })
		for (seed, outcome) in zip(Self.floorSeeds, outcomes) {
			#expect(Self.withoutDiagnosticGroup(outcome) == Self.knownIssuesAtTwoLaps[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let graph = try Self.graph(of: GraphFuzzerLoopMatesChainDraw.draw(seed: Self.reFindingSeedsAtTwoLaps[0]))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: graph.name,
			modules: graph.modules,
			integration: graph.integration,
			probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") },
		)])
		#expect(outcomes == [.readsOtherValues(causeLine: "C2_Root panelBuilder badge: reads String \"node0.badge\" where the draw reads a read the draw never makes")])
	}

	// The template's other oracle checks (isJudged_isFalse_forAGraphWithNoProbes, outcomes_sayNoProbes_…, outcomes_sayGeneratedCodeDoesNotCompile_…,
	// outcomes_sayGeneratedCodeDrawsWarning_…, outcomes_sayValuesWereNotJudged_…) are not repeated here: they judge `GraphFuzzerTemplateOracle` on graphs
	// of their own, not this draw's, and SafeDIToolGraphFuzzerLoopMatesDrawTests keeps them on the helpers this draw is built from.

	/// `outcome` with the diagnostic group that ends a warning's message dropped: Swift 6.2 spells it `[#no-usage]` and
	/// later compilers `[#NoUsage]`.
	private static func withoutDiagnosticGroup(_ outcome: GraphFuzzerTemplateOracle.Outcome) -> GraphFuzzerTemplateOracle.Outcome {
		guard case let .generatedCodeDrawsWarning(causeLine) = outcome, let group = causeLine.range(of: " [#", options: .backwards) else {
			return outcome
		}
		return .generatedCodeDrawsWarning(causeLine: String(causeLine[..<group.lowerBound]))
	}

	private static func graph(of draw: GraphFuzzerLoopMatesChainDraw.Draw, lapLimit: Int = 1) throws -> GraphFuzzerTemplateOracle.Graph {
		try GraphFuzzerTemplateOracle.Graph(
			name: "loop mates chain seed \(draw.seed)",
			modules: GraphFuzzerLoopMatesChainDraw.modules(of: draw),
			integration: draw.integration,
			probePaths: GraphFuzzerLoopMatesChainDraw.probePaths(of: draw, lapLimit: lapLimit),
		)
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today at one lap, each with its outcome and its board cause. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix. Release 2.4.5 and 2.4.6 generate
	/// every one of these graphs, compile them without a warning and agree on every value (`GraphFuzzerFindings.md`, the
	/// loop mates chain draw's rows). With the fix and without it unless said:
	/// - 67, inside a fill where a chain declares every mate's label: the line refuses the fill's tree
	///   (loopmates-chain-fill; 3, of that shape too, is generated since a function calling a `_received` function is
	///   declared in the body that declares it).
	/// - 6 and 38, where `Screen` builds its own `childBuilder`, and 43, inside a fill: the generated code warns that
	///   `childBuilder` is never used (unused-childBuilder-warning; without the fix, the line refuses 6 and 38, and without
	///   the hand-on of a mate the body does not declare, 43); 7, the same with no `Row`, is refused.
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [
		6: .generatedCodeDrawsWarning(causeLine: "App: App+SafeDI.swift:55:17: warning: initialization of immutable value \'childBuilder\' was never used; consider replacing with assignment to \'_\' or removing it"),
		7: .rejected(causeLine: "App.swift:44:1: error: SafeDI cannot yet generate code for `C7_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		38: .generatedCodeDrawsWarning(causeLine: "App: App.swift:59:17: warning: initialization of immutable value \'childBuilder\' was never used; consider replacing with assignment to \'_\' or removing it"),
		43: .generatedCodeDrawsWarning(causeLine: "App: App+SafeDI.swift:39:21: warning: initialization of immutable value \'childBuilder\' was never used; consider replacing with assignment to \'_\' or removing it"),
		67: .rejected(causeLine: "App.swift:21:1: error: SafeDI cannot yet generate code for `C67_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	/// The seeds whose graphs fail today at two laps: those of `knownIssues`, and 35, the fix's shape with `Row` building
	/// its own `badge`, where the `Panel` that `Row`'s `Child` builds two laps round the loop reads the top's `Badge`
	/// where 2.4.5 reads `Row`'s, on line 371, on line 372 and with the loop-mates fix alike (board cause
	/// loopmates-chain-row-badge-two-laps; production, wrong value). A root where a chain declares every mate's
	/// label (16, 18, 21 and 159), a seam where it does (54), and 3, the same inside a fill, read 2.4.5's values at two
	/// laps since `Screen`'s `_received` function hands on the `otherPanelBuilder` `Screen` receives
	/// (loopmates-chain-all-declared); with that reverted, 3 is refused, 16, 54 and 159, where `Row` also declares the
	/// top's `badge` again, give the `Panel` beneath `Row`'s `Child` the top's `Badge` at one lap, and the `Panel` that
	/// `otherPanelBuilder` builds two laps round the loop in 18 and 21 reads another `Badge` than the top's.
	static let knownIssuesAtTwoLaps: [UInt64: GraphFuzzerTemplateOracle.Outcome] = knownIssues.merging([
		35: .readsOtherValues(causeLine: "C35_Root rowBuilder childBuilder panelBuilder screenBuilder panelBuilder childBuilder panelBuilder badge: reads String \"node0.badge\" where the draw reads node1.badge"),
	]) { known, _ in known }

	/// The first 23 seeds, and seeds they do not draw: the fix's shape with `Screen` receiving the top's `badge`, which
	/// the fix's absence refuses, a root top in the app module (26) and in the feature module (95), and with `Screen`
	/// building its own `childBuilder` (38); two more that re-find the fix at two laps (29, and 37, the fix's shape run as
	/// Bazel runs the tool with the loop in the app module); inside a fill, in the fix's shape (43), where a chain
	/// declares every mate's label (67), and with the top's order reversed (63, 146); a root where a chain declares every
	/// mate's label (159); the fix's shape with `badge` received only if available where it is declared plainly (110); a seam where a chain declares
	/// every mate's label (117), and the same with `Row` building its own `badge` (54); and `Row` building its own `badge`
	/// under a seam (34), in the fix's shape under a root (35) and inside a fill (155), so that the floor judges eleven
	/// graphs where `Row` builds its own `badge` (4, 13, 15, 16, 34, 35, 54, 95, 146, 155 and 159).
	private static let floorSeeds: [UInt64] = Array(0..<23) + [26, 29, 34, 35, 37, 38, 43, 54, 63, 67, 95, 110, 117, 146, 155, 159]

	/// Every seed of the floor but the two refused known issues (7, 67).
	private static let acceptedSeedFloor = 37

	/// Every seed of the floor but the five known issues (6, 7, 38, 43, 67) is judged.
	private static let judgedSeedFloor = 34

	/// The floor's 12 graphs of the fix's shape (2, 17, 20, 22, 26, 29, 35, 37, 38, 43, 95 and 110) but the two known
	/// issues among them (38, 43).
	private static let judgedFixShapeSeedFloor = 10

	/// The floor's graphs where `Row` builds its own `badge` (`rowBuildsOwnBadge`), none of them a known issue, but one
	/// to spare.
	private static let judgedRowBuildsOwnBadgeSeedFloor = 10

	/// Seeds the fix's absence refuses, judged at one lap.
	private static let reFindingSeedsAtOneLap: [UInt64] = [26, 95]

	/// A seed the fix's absence gives another `Badge`, which only two laps reach.
	private static let reFindingSeedsAtTwoLaps: [UInt64] = [2]

	/// Seeds where `Screen` receives `otherPanelBuilder` only if available, whose `Badge` only three laps reach (not 126,
	/// whose `Row` builds its own `badge` and so meets seed 35's open cause first).
	private static let reFindingSeedsAtThreeLaps: [UInt64] = [27, 122, 2_624]

	/// Roots and a seam where `Row` declares the top's `badge` again on a chain that declares every mate's label, which read the top's
	/// `Badge` beneath `Row`'s `Child` without the hand-on and the placement (`outcomes_pass_forTheSeedsThatReFindTheRedeclaredLabel`).
	private static let reFindingRedeclaredLabelSeeds: [UInt64] = [16, 54, 159]

	/// A fill whose graph line 0f994d83e refuses and whose two-lap `Panel` reads another `Badge` without the hand-on.
	private static let reFindingSeedsInsideAFillAtTwoLaps: [UInt64] = [3]
}
