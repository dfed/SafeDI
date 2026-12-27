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

/// The draw of a library type that fills another library’s place with a type that opens that place again
/// (`GraphFuzzerFillInSendableLoopDraw`), judged by the template’s oracle (`GraphFuzzerTemplateOracle`).
///
/// The template’s tests this suite does without:
/// - `outcomes_sayNoProbes…` and `isJudged_isFalse…`: each graph of this draw has probes.
/// - `outcomes_sayGeneratedCodeDoesNotCompile…`, `outcomes_sayGeneratedCodeDrawsWarning…` and
///   `outcomes_sayValuesWereNotJudged…`: they test the oracle, which is the template’s own, in
///   `SafeDIToolGraphFuzzerTemplateDrawTests`.
/// - `isAccepted_accepts…`, `knownIssues_…`, `outcomes_failOnlyAsKnownIssues…`, `outcomes_judgeAtLeastTheFloor…`,
///   `outcomes_pass_forTheSeeds…` and `reFindingSeeds_…`: SafeDI accepts every seed of the floor, none has a known issue, and
///   `outcomes_pass_inTheFloorsSeeds` judges them all, those that find the fault again too.
/// - The fix’s own graph: `SafeDIToolLibraryFillInSendableLoopTests` compiles it and compares what it builds.
struct SafeDIToolGraphFuzzerFillInSendableLoopDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerFillInSendableLoopDraw.draw(seed: seed)
			let second = GraphFuzzerFillInSendableLoopDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerFillInSendableLoopDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerFillInSendableLoopDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerFillInSendableLoopDraw.probePaths(of: first) == GraphFuzzerFillInSendableLoopDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillInSendableLoopDraw.draw(seed: $0) }
		for way in GraphFuzzerFillInSendableLoopDraw.Way.throughOneLibrary {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.way == way && $0.loopIsSendable == isDrawn } == (isDrawn || way != .row), "\(way) Sendable loop \(isDrawn)")
				#expect(draws.contains { $0.way == way && $0.loopIsSendable && $0.extraIsOnlyIfAvailable == isDrawn }, "\(way) only if available \(isDrawn)")
				#expect(draws.contains { $0.way == way && $0.loopIsSendable && $0.callerBuilderIsSendable == isDrawn }, "\(way) Sendable caller \(isDrawn)")
				#expect(draws.contains { $0.way == way && $0.loopIsSendable && $0.extraIsDeclaredFirst == isDrawn }, "\(way) extra first \(isDrawn)")
				#expect(draws.contains { $0.way == way && $0.loopIsSendable && $0.libraryIsBetween == isDrawn }, "\(way) library between \(isDrawn)")
			}
		}
		for wrapper in GraphFuzzerFillInSendableLoopDraw.Wrapper.allCases {
			for isDrawn in [false, true] {
				#expect(draws.contains { $0.wrapper == wrapper && $0.loopIsSendable == isDrawn }, "\(wrapper) Sendable loop \(isDrawn)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator. Every round of the loop builds the
	/// fill’s place; before the fill’s function was `@Sendable`, `reFindingSeeds` got `nil` there or were refused.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let seeds = UInt64(0)..<Self.floorSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillInSendableLoopDraw.graph(of: GraphFuzzerFillInSendableLoopDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The same graphs where the app’s type reads a value the library binds: refused where a `Sendable` builder builds a
	/// reader without a new library type. Before the check knew that the fill’s function is `@Sendable`, SafeDI accepted those
	/// whose way back is `row` or `child` and handed the app’s type `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generation_refusesExactlyTheReadsOutsideTheFillsSendableFunction_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillInSendableLoopDraw.draw(seed: $0, liveReadsNote: true) }
		for fillReceivesNote in [false, true] {
			#expect(Set(draws.filter { $0.fillReceivesNote == fillReceivesNote }.map(\.isRefused)) == [false, true])
		}
		for draw in draws {
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerFillInSendableLoopDraw.graph(of: draw))
			#expect((refusal != nil) == draw.isRefused, "Seed \(draw.seed): \(refusal ?? "accepted")")
		}
	}

	/// The accepted graphs of the test above: each round’s place reads the note of that round’s library type.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whereLiveReadsNoteThatEachRoundBinds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map { GraphFuzzerFillInSendableLoopDraw.draw(seed: $0, liveReadsNote: true) }.filter { !$0.isRefused }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerFillInSendableLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	@Test
	func draw_drawsEachWayThroughSecondLibrary_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.secondLibrarySeedCount).map { GraphFuzzerFillInSendableLoopDraw.draw(seed: $0, liveReadsNote: true, leadsThroughSecondLibrary: true) }
		for way in GraphFuzzerFillInSendableLoopDraw.Way.throughSecondLibrary {
			for loopIsSendable in [false, true] {
				for secondLibraryBindsNote in [false, true] {
					#expect(draws.contains { $0.way == way && $0.loopIsSendable == loopIsSendable && $0.secondLibraryBindsNote == secondLibraryBindsNote }, "\(way) Sendable loop \(loopIsSendable) note of its own \(secondLibraryBindsNote)")
				}
			}
		}
	}

	/// The way back leads through a second library type: refused where a `Sendable` builder opens one that binds no note of its
	/// own. Before the check knew the value of a later round, SafeDI accepted these and handed the app’s type `nil`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generation_refusesExactlyTheReadsOfTheFirstRoundsNote_whenFillLeadsBackThroughSecondLibrary() async throws {
		for seed in UInt64(0)..<Self.secondLibrarySeedCount {
			let draw = GraphFuzzerFillInSendableLoopDraw.draw(seed: seed, liveReadsNote: true, leadsThroughSecondLibrary: true)
			let refusal = try await GraphFuzzerTemplateOracle.rejection(of: GraphFuzzerFillInSendableLoopDraw.graph(of: draw))
			#expect((refusal != nil) == draw.isRefused, "Seed \(seed): \(refusal ?? "accepted")")
		}
	}

	/// The graphs of the test above that SafeDI accepts, and the same seeds where the app’s type reads no note.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenFillLeadsBackThroughSecondLibrary() async throws {
		let draws = [false, true].flatMap { liveReadsNote in
			(UInt64(0)..<Self.secondLibrarySeedCount).map { GraphFuzzerFillInSendableLoopDraw.draw(seed: $0, liveReadsNote: liveReadsNote, leadsThroughSecondLibrary: true) }
		}.filter { !$0.isRefused }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerFillInSendableLoopDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed)\(draw.liveReadsNote ? " with a note" : "") fails: \(outcome)")
		}
	}

	@Test
	func drawLeadingBackTwoWays_drawsEachBuilderOfTheCallerWithEachWay_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.twoWaysSeedCount).map { GraphFuzzerFillInSendableLoopDraw.drawLeadingBackTwoWays(seed: $0) }
		for way in GraphFuzzerFillInSendableLoopDraw.Way.twoAtOnce {
			#expect(draws.contains { $0.way == way && $0.callersRowBuilder == .missing }, "\(way) alone")
			for callersRowBuilder in [GraphFuzzerFillInSendableLoopDraw.CallersRowBuilder.plain, .sendable] {
				for isDeclaredFirst in [false, true] {
					#expect(draws.contains { $0.way == way && $0.callersRowBuilder == callersRowBuilder && $0.callersRowIsDeclaredFirst == isDeclaredFirst }, "\(way) \(callersRowBuilder) first \(isDeclaredFirst)")
				}
			}
		}
	}

	/// The fill leads back through a plain builder and a `Sendable` one at once, and each round’s place reads the note of its
	/// own row. Where `Caller` opens a row with a `Sendable` builder of its own too, Swift refused the generated code of most
	/// seeds, and the app’s type got `nil` in others.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenFillLeadsBackTwoWays() async throws {
		let seeds = UInt64(0)..<Self.twoWaysSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillInSendableLoopDraw.graph(of: GraphFuzzerFillInSendableLoopDraw.drawLeadingBackTwoWays(seed: $0)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The same graphs where the fill receives the note only if available. Where `Caller` opens a row with a `Sendable` builder
	/// of its own too, the function that makes its fill was taken for the `@Sendable` one of the loop, and SafeDI refused a
	/// fifth of the seeds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenFillLeadsBackTwoWaysAndReceivesNoteOnlyIfAvailable() async throws {
		let seeds = UInt64(0)..<Self.twoWaysSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillInSendableLoopDraw.graph(of: GraphFuzzerFillInSendableLoopDraw.drawLeadingBackTwoWays(seed: $0, twoWaysFillReceivesNoteOnlyIfAvailable: true)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func drawLeadingBackTwoWays_drawsCallersFillBeforeAndAfterEachBuilderOfTheCaller_whenCallerHoldsFill() {
		let draws = (UInt64(0)..<Self.twoWaysSeedCount).map { GraphFuzzerFillInSendableLoopDraw.drawLeadingBackTwoWays(seed: $0, callerHoldsFill: true) }
		for callersRowBuilder in GraphFuzzerFillInSendableLoopDraw.CallersRowBuilder.allCases {
			for isDeclaredFirst in [false, true] {
				#expect(draws.contains { $0.callersRowBuilder == callersRowBuilder && $0.callersFillIsDeclaredFirst == isDeclaredFirst }, "\(callersRowBuilder) fill first \(isDeclaredFirst)")
			}
		}
	}

	/// The same graphs where `Caller` holds a fill of its own too. Where it also opens a row with a plain builder, SafeDI took
	/// the note that the loop hands the fill’s function for one outside it, and refused all 27 seeds that
	/// draw one.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenCallerHoldsFillBesideItsBuilders() async throws {
		let seeds = UInt64(0)..<Self.twoWaysSeedCount
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { GraphFuzzerFillInSendableLoopDraw.graph(of: GraphFuzzerFillInSendableLoopDraw.drawLeadingBackTwoWays(seed: $0, callerHoldsFill: true)) })
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherValue() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let draw = GraphFuzzerFillInSendableLoopDraw.draw(seed: seed)
			return GraphFuzzerTemplateOracle.Graph(
				name: "fill in Sendable loop seed \(seed)",
				modules: GraphFuzzerFillInSendableLoopDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerFillInSendableLoopDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "none or an earlier one") },
			)
		})
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another value: \(outcome)")
				continue
			}
		}
	}

	// MARK: Private

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 80
	/// How many seeds, from 0, draw a way back through a second library type.
	private static let secondLibrarySeedCount: UInt64 = 40
	/// How many seeds, from 0, draw a fill that leads back two ways at once.
	private static let twoWaysSeedCount: UInt64 = 60
	/// Seeds that fail when the fill’s function isn’t `@Sendable` where a `Sendable` builder beneath it opens it again.
	private static let reFindingSeeds: [UInt64] = [4, 5, 8, 17, 20, 22, 31, 48, 51, 59, 64, 69, 71, 75, 77]
}
