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

/// The draw of an actor in a loop of builders that takes one of the loop's builders
/// (`GraphFuzzerBuilderForActorDraw`), judged by the template's oracle (`GraphFuzzerTemplateOracle`).
///
/// The template's tests this suite does without:
/// - `isAccepted_accepts…`: `isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday` asks it of every seed of the floor.
/// - `outcomes_pass_forTheSeeds…`: `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` judges every seed of the floor, and
///   `reFindingSeeds` are among them.
/// - `draw_drawsTheFixShape…` and the tests of the fix's own graph: every graph of this draw has the fix's shape, an actor in a
///   loop that takes one of its builders, and `SafeDIToolBuilderMadeForActorTests` compares the whole text of its smallest graphs.
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template's own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
struct SafeDIToolGraphFuzzerBuilderForActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			let second = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerBuilderForActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerBuilderForActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerBuilderForActorDraw.probePaths(of: first) == GraphFuzzerBuilderForActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBuilderForActorDraw.draw(seed:))
		for place in GraphFuzzerBuilderForActorDraw.Place.allCases {
			for form in GraphFuzzerBuilderForActorDraw.Form.allCases {
				#expect(draws.contains { $0.place == place && $0.form == form }, "\(place) \(form)")
			}
			for loopOwners in GraphFuzzerBuilderForActorDraw.LoopOwners.allCases {
				#expect(draws.contains { $0.place == place && $0.form == .instantiator && $0.loopOwners == loopOwners && !$0.childTakesBuilder }, "\(place) owners \(loopOwners)")
			}
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.place == place && $0.childTakesBuilder == isDrawn }, "\(place) child \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.childTakesBuilder && $0.actorTakesBuilderToo == isDrawn }, "\(place) child and actor \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.propertiesAreReversed == isDrawn }, "\(place) reversed \(isDrawn)")
				#expect(draws.contains { $0.place == place && $0.typesAreInLibrary == isDrawn }, "\(place) library \(isDrawn)")
			}
		}
		for maker in GraphFuzzerBuilderForActorDraw.Maker.allCases {
			#expect(draws.contains { $0.maker == maker }, "\(maker)")
		}
		for form in GraphFuzzerBuilderForActorDraw.Form.allCases {
			#expect(draws.contains { $0.builderIsRenamed && $0.form == form }, "renamed \(form)")
		}
		for loopOwners in GraphFuzzerBuilderForActorDraw.LoopOwners.allCases {
			#expect(draws.contains { $0.builderIsRenamed && $0.loopOwners == loopOwners && !$0.childTakesBuilder }, "renamed, owners \(loopOwners)")
			#expect(draws.contains { $0.form == .instantiator && $0.actorTakesBuilderToo && $0.loopOwners == loopOwners }, "actor and child take, owners \(loopOwners)")
		}
		for maker in GraphFuzzerBuilderForActorDraw.Maker.allCases {
			#expect(draws.contains { $0.form == .instantiator && !$0.childTakesBuilder && $0.maker == maker }, "actor takes, \(maker)")
			#expect(draws.contains { $0.form == .instantiator && $0.actorTakesBuilderToo && $0.maker == maker }, "actor and child take, \(maker)")
		}
		for sendability in GraphFuzzerBuilderForActorDraw.Sendability.allCases {
			for loopOwners in GraphFuzzerBuilderForActorDraw.LoopOwners.allCases {
				#expect(draws.contains { $0.form == .instantiator && $0.childTakesBuilder && $0.childSendability == sendability && $0.loopOwners == loopOwners }, "\(sendability), owners \(loopOwners)")
			}
		}
		for loopOwners in GraphFuzzerBuilderForActorDraw.LoopOwners.allCases {
			#expect(draws.contains { $0.form == .instantiator && $0.childBuildsActor && $0.childSendability == .nothing && !$0.actorTakesBuilderToo && $0.loopOwners == loopOwners }, "child builds an actor, owners \(loopOwners)")
		}
		for outside in GraphFuzzerBuilderForActorDraw.Outside.allCases {
			#expect(draws.contains { $0.childTakesBuilder && $0.outside == outside }, "\(outside)")
		}
		for erasedChildCount in [1, 2, 14] {
			for loopOwners in GraphFuzzerBuilderForActorDraw.LoopOwners.allCases {
				#expect(draws.contains { $0.erasedChildCount == erasedChildCount && $0.form == .instantiator && $0.loopOwners == loopOwners && !$0.actorTakesBuilderToo }, "\(erasedChildCount) erased, owners \(loopOwners)")
			}
		}
		for sendableHalf in GraphFuzzerBuilderForActorDraw.SendableHalf.allCases {
			#expect(draws.contains { $0.erasedChildCount > 0 && $0.childSendability != .nothing && $0.sendableHalf == sendableHalf && $0.loopOwners == .two && !$0.actorTakesBuilderToo }, "\(sendableHalf) of erased child")
		}
		#expect(draws.contains { $0.erasedChildCount == 14 && $0.childSendability != .nothing && $0.sendableHalf == .both && $0.loopOwners == .two && !$0.actorTakesBuilderToo }, "14 erased, all Sendable")
		#expect(draws.contains { $0.screenMakesActorThatTakesBuilder && !$0.actorTakesBuilderToo }, "actor beside")
		for isDrawn in [false, true] {
			#expect(draws.contains { $0.childTakesBothBuilders && $0.propertiesAreReversed == isDrawn }, "child takes both builders, reversed \(isDrawn)")
		}
		for shared in GraphFuzzerBuilderForActorDraw.Shared.allCases {
			#expect(draws.contains { $0.childTakesBuilder && $0.shared == shared }, "\(shared)")
		}
		for place in GraphFuzzerBuilderForActorDraw.Place.allCases {
			#expect(draws.contains { $0.place == place && $0.reading == .onlyIfAvailableAndMissingOutsideLoop }, "only if available, \(place)")
		}
	}

	/// Ten is the least number of graphs for which a feature of a draw stands in for unit tests (`fuzzer-overview.md`). The tool
	/// accepts every seed of the floor (`isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday`).
	@Test
	func draw_drawsAtLeastTenGraphs_ofEachFeatureAddedToTheDraw() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerBuilderForActorDraw.draw(seed:))
		#expect(draws.count(where: \.builderIsRenamed) >= 10)
		#expect(draws.count { $0.form == .instantiator && $0.actorTakesBuilderToo } >= 10)
		#expect(draws.count { $0.form == .instantiator && $0.childTakesBuilder && $0.childSendability == .nothing && $0.loopOwners == .two } >= 10)
		for reading in GraphFuzzerBuilderForActorDraw.Reading.allCases {
			#expect(draws.count { $0.reading == reading } >= 10, "\(reading)")
		}
		for erasedChildCount in [1, 2, 14] {
			#expect(draws.count { $0.erasedChildCount == erasedChildCount } >= 10, "\(erasedChildCount) erased")
		}
		for sendableHalf in GraphFuzzerBuilderForActorDraw.SendableHalf.allCases {
			#expect(draws.count { $0.erasedChildCount > 0 && $0.childSendability != .nothing && $0.sendableHalf == sendableHalf } >= 10, "\(sendableHalf) of erased child")
		}
		#expect(draws.count { $0.erasedChildCount > 0 && $0.childSendability == .nothing && $0.form == .instantiator && $0.loopOwners == .two } >= 10, "erased, neither Sendable")
		#expect(draws.count(where: \.screenMakesActorThatTakesBuilder) >= 10, "actor beside")
		#expect(draws.count(where: \.childTakesBothBuilders) >= 10, "child takes both builders")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_isFalse_onlyForTheSeedsThatAreRefusedToday() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerBuilderForActorDraw.graph(of: GraphFuzzerBuilderForActorDraw.draw(seed: seed)))
		}
		#expect(zip(seeds, accepted).filter { !$0.1 }.map(\.0) == Self.refusedSeeds)
	}

	@Test
	func reFindingSeeds_passAmongTheFloorsSeeds_forEverySeed() {
		#expect(Self.reFindingSeeds.allSatisfy { $0 < Self.floorSeedCount && Self.knownIssues[$0] == nil })
	}

	/// A change of the draw that gives these seeds another shape would lose the graphs that find the fault again.
	@Test
	func reFindingSeeds_drawPlainBuilderForActor_inLoopsOfAsManyTypesAsTheyAreListedFor() {
		for draw in Self.reFindingSeeds.map(GraphFuzzerBuilderForActorDraw.draw(seed:)) {
			#expect(draw.form == .instantiator && draw.reading == .required, "Seed \(draw.seed)")
		}
		#expect(Set(Self.reFindingSeedsOfLoopsOfTwoTypes).isSubset(of: Self.reFindingSeeds))
		for draw in Self.reFindingSeedsOfLoopsOfTwoTypes.map(GraphFuzzerBuilderForActorDraw.draw(seed:)) {
			#expect(draw.loopOwners == .two && (!draw.childTakesBuilder || draw.actorTakesBuilderToo || draw.childSendability == .nothing), "Seed \(draw.seed)")
		}
	}

	@Test
	func knownIssues_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges too few graphs fails here. It reads the same batch as the test above,
	/// compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count { $0.isJudged }
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) graphs judged")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.passingSeeds.map { seed in
			let draw = GraphFuzzerBuilderForActorDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "builder for actor seed \(seed)",
				modules: GraphFuzzerBuilderForActorDraw.modules(of: draw),
				probePaths: GraphFuzzerBuilderForActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "another type") },
			)
		})
		for (seed, outcome) in zip(Self.passingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { GraphFuzzerBuilderForActorDraw.graph(of: GraphFuzzerBuilderForActorDraw.draw(seed: $0)) })
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 264
	/// Seeds of the floor whose code Swift 6 refuses ("sending 'serviceBuilder' risks causing data races", or another label) with
	/// the `Sources` of c767ef0884, the commit before an actor's function made the builder itself. 47, 103, 107, 152 and 156
	/// fail too where the function of a child that builds an actor of its own takes what makes the builder and not the builder,
	/// with "sending 'loader' risks causing data races".
	///
	/// In 9, 71, 73, 74, 98, 104, 138 and 143 the child is erased. With the `Sources` of 704a18c108, 71 and 143 fail because Swift
	/// gives up on the one expression that asks about 14 children, and the others because Swift counts a constant that holds the
	/// types as shared.
	///
	/// In 11, 103 and 111 a child of `Screen` takes both builders of the loop, and the actor beside it takes that child and one of
	/// them. With the `Sources` of a4fc5282a6 Swift refuses that, because only the one builder was made in `Screen`'s function.
	private static let reFindingSeeds: [UInt64] = [3, 4, 5, 8, 9, 11, 13, 14, 16, 20, 31, 35, 39, 44, 46, 47, 51, 52, 57, 58, 59, 71, 72, 73, 74, 76, 77, 83, 85, 86, 91, 93, 94, 98, 99, 100, 103, 104, 105, 107, 111, 112, 124, 138, 140, 143, 145, 146, 152, 156, 158]
	/// Those of `reFindingSeeds` that also failed until a function was handed what makes the builder of loops of two types.
	private static let reFindingSeedsOfLoopsOfTwoTypes: [UInt64] = [47, 57, 91, 107, 145, 146, 152, 156]
	/// Seeds of the floor that pass, for the check that the oracle can fail.
	private static let passingSeeds: [UInt64] = [0, 1, 6, 208]
	/// The least graphs judged.
	private static let judgedSeedFloor = 264
	/// Seeds of the floor whose graph the tool refuses today.
	private static let refusedSeeds: [UInt64] = []
	/// Seeds of the floor that fail today, and how.
	private static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]
}
