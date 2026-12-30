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

/// The draw of a library type that is an actor and holds an open place (`GraphFuzzerLibraryActorDraw`), judged by the template's
/// oracle (`GraphFuzzerTemplateOracle`).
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
struct SafeDIToolGraphFuzzerLibraryActorDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			let second = GraphFuzzerLibraryActorDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLibraryActorDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLibraryActorDraw.probePaths(of: first) == GraphFuzzerLibraryActorDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		for isActor in [false, true] {
			for place in [nil] + GraphFuzzerLibraryActorDraw.Place.allCases {
				#expect(draws.contains { $0.isActor == isActor && $0.place == place }, "\(isActor) \(String(describing: place))")
			}
		}
		let actors = draws.filter(\.isActor)
		for place in GraphFuzzerLibraryActorDraw.Place.allCases {
			for isBuiltByPage in place.isBuilder ? [false, true] : [true] {
				#expect(actors.contains { $0.place == place && $0.isBuiltByPage == isBuiltByPage }, "\(place) \(isBuiltByPage)")
			}
		}
		for isHeldByPage in [false, true] {
			for isInPlace in [false, true] {
				#expect(actors.contains { $0.isBuiltByPage && $0.isHeldByPage == isHeldByPage && ($0.place != nil) == isInPlace }, "held by Page \(isHeldByPage), in a place \(isInPlace)")
			}
		}
		for again in [nil] + GraphFuzzerLibraryActorDraw.Again.allCases {
			for forwardsNote in [false, true] {
				#expect(actors.contains { $0.again == again && $0.forwardsNote == forwardsNote }, "\(String(describing: again)) \(forwardsNote)")
			}
		}
		for ledger in [nil, GraphFuzzerLibraryActorDraw.Ledger.sendable] {
			for isHeldByPage in [false, true] {
				#expect(actors.contains { $0.ledger == ledger && $0.isHeldByPage == isHeldByPage }, "\(String(describing: ledger)), held by Page \(isHeldByPage)")
			}
		}
		for loopThroughPage in GraphFuzzerLibraryActorDraw.LoopThroughPage.allCases {
			for isInPlace in [false, true] {
				#expect(actors.contains { $0.loopThroughPage == loopThroughPage && ($0.place != nil) == isInPlace }, "\(loopThroughPage), in a place \(isInPlace)")
			}
			for again in [nil] + GraphFuzzerLibraryActorDraw.Again.allCases {
				#expect(actors.contains { $0.loopThroughPage == loopThroughPage && $0.again == again }, "\(loopThroughPage), \(String(describing: again))")
			}
		}
		#expect(actors.count(where: \.isHeldByPage) >= 10)
		for isBadgeLazy in [false, true] {
			for again in [nil] + GraphFuzzerLibraryActorDraw.Again.allCases {
				#expect(actors.contains { $0.isBadgeLazy == isBadgeLazy && $0.again == again }, "lazy badge \(isBadgeLazy), \(String(describing: again))")
			}
			for isInPlace in [false, true] {
				#expect(actors.contains { $0.isBadgeLazy == isBadgeLazy && ($0.place != nil) == isInPlace }, "lazy badge \(isBadgeLazy), in a place \(isInPlace)")
			}
			// Swift refuses the library where `Page`’s code builds the actor and holds its place lazily.
			for isSheetLibraryType in [false, true] where !isBadgeLazy || isSheetLibraryType {
				#expect(actors.contains { $0.isBadgeLazy == isBadgeLazy && $0.isSheetLibraryType == isSheetLibraryType && $0.isBuiltByPage }, "lazy badge \(isBadgeLazy), Sheet a library type \(isSheetLibraryType)")
			}
		}
		for tray in [nil] + GraphFuzzerLibraryActorDraw.Tray.allCases {
			for isRootOnMainActor in [false, true] {
				#expect(actors.contains { $0.tray == tray && $0.isRootOnMainActor == isRootOnMainActor && $0.loopThroughPage == nil }, "\(String(describing: tray)), root on the main actor \(isRootOnMainActor)")
			}
			for isInPlace in [false, true] {
				#expect(actors.contains { $0.tray == tray && ($0.place != nil) == isInPlace }, "\(String(describing: tray)), in a place \(isInPlace)")
			}
		}
		for isInPlace in [false, true] {
			#expect(actors.contains { $0.readsInkwell && ($0.place != nil) == isInPlace }, "inkwell, in a place \(isInPlace)")
		}
		for tray in GraphFuzzerLibraryActorDraw.Tray.allCases {
			for isBuiltByPage in [false, true] {
				#expect(actors.contains { $0.holdsBooth && $0.tray == tray && $0.isBuiltByPage == isBuiltByPage }, "booth, \(tray), built by Page \(isBuiltByPage)")
			}
		}
		for drawer in GraphFuzzerLibraryActorDraw.Drawer.allCases {
			for isReversed in [false, true] {
				#expect(draws.contains { $0.drawer == drawer && $0.isReversed[2] == isReversed }, "drawer \(drawer), reversed \(isReversed)")
			}
			for clerkHoldsBell in [false, true] {
				#expect(draws.contains { $0.drawer == drawer && $0.clerkHoldsBell == clerkHoldsBell }, "drawer \(drawer), bell \(clerkHoldsBell)")
			}
		}
		for buildsDiary in [false, true] {
			for again in [nil] + GraphFuzzerLibraryActorDraw.Again.allCases {
				#expect(actors.contains { $0.buildsDiary == buildsDiary && $0.again == again }, "diary \(buildsDiary), \(String(describing: again))")
			}
			for isRootOnMainActor in [false, true] {
				#expect(actors.contains { $0.buildsDiary == buildsDiary && $0.isRootOnMainActor == isRootOnMainActor }, "diary \(buildsDiary), root on the main actor \(isRootOnMainActor)")
			}
		}
		for shelf in GraphFuzzerLibraryActorDraw.Shelf.allCases {
			for shelfHoldsRack in [false, true] {
				for isRootOnMainActor in [false, true] {
					#expect(actors.contains { $0.shelf == shelf && $0.shelfHoldsRack == shelfHoldsRack && $0.isRootOnMainActor == isRootOnMainActor }, "shelf \(shelf), rack \(shelfHoldsRack), root on the main actor \(isRootOnMainActor)")
				}
			}
		}
		for isCupActor in [false, true] {
			for isShelfActor in [false, true] {
				#expect(draws.contains { $0.shelf != nil && $0.isCupActor == isCupActor && $0.isActor == isShelfActor }, "cup an actor \(isCupActor), shelf an actor \(isShelfActor)")
			}
			for isRootOnMainActor in [false, true] {
				#expect(draws.contains { $0.shelf != nil && $0.isCupActor == isCupActor && $0.isRootOnMainActor == isRootOnMainActor }, "cup an actor \(isCupActor), root on the main actor \(isRootOnMainActor)")
			}
			for shelf in GraphFuzzerLibraryActorDraw.Shelf.allCases {
				#expect(draws.contains { $0.shelf == shelf && $0.isCupActor == isCupActor && $0.isRootOnMainActor }, "cup an actor \(isCupActor), root on the main actor, shelf \(shelf)")
			}
		}
		for declaresPlainInitializers in [false, true] {
			for isBuiltByPage in [false, true] {
				#expect(actors.contains { $0.declaresPlainInitializers == declaresPlainInitializers && $0.isBuiltByPage == isBuiltByPage && $0.place?.isBuilder != false }, "plain initializers \(declaresPlainInitializers), built by Page \(isBuiltByPage)")
			}
		}
		for isRoomActor in [false, true] {
			for isPoleActor in [false, true] {
				for isHeldByHouse in [false, true] {
					#expect(draws.contains { $0.roomLoop?.isRoomActor == isRoomActor && $0.roomLoop?.isPoleActor == isPoleActor && $0.roomLoop?.isHeldByHouse == isHeldByHouse }, "room an actor \(isRoomActor), pole an actor \(isPoleActor), held by House \(isHeldByHouse)")
				}
				for blind in GraphFuzzerLibraryActorDraw.RoomLoop.Blind.allCases {
					#expect(draws.contains { $0.roomLoop?.isRoomActor == isRoomActor && $0.roomLoop?.isPoleActor == isPoleActor && $0.roomLoop?.blind == blind }, "room an actor \(isRoomActor), pole an actor \(isPoleActor), blind \(blind)")
				}
			}
		}
		for poleBuilder in GraphFuzzerLibraryActorDraw.Again.allCases {
			for houseBuilder in GraphFuzzerLibraryActorDraw.Again.allCases {
				#expect(draws.contains { $0.roomLoop?.poleBuilder == poleBuilder && $0.roomLoop?.houseBuilder == houseBuilder && $0.roomLoop?.isHeldByHouse == false }, "pole's builder \(poleBuilder), house's builder \(houseBuilder)")
			}
			for tally in [nil, GraphFuzzerLibraryActorDraw.Ledger.sendable] {
				#expect(draws.contains { $0.roomLoop?.poleBuilder == poleBuilder && $0.roomLoop?.tally == tally && $0.roomLoop?.blind != .leftOpen && $0.roomLoop?.isPoleActor == true }, "pole's builder \(poleBuilder), tally \(String(describing: tally))")
			}
		}
		for name in GraphFuzzerLibraryActorDraw.Desk.Name.allCases {
			for isPlaceLazy in [false, true] {
				#expect(draws.contains { $0.desk?.name == name && $0.desk?.isPlaceLazy == isPlaceLazy }, "desk's binder \(name), a lazy place \(isPlaceLazy)")
			}
			for holdsLectern in [false, true] {
				#expect(draws.contains { $0.desk?.name == name && $0.desk?.holdsLectern == holdsLectern }, "desk's binder \(name), holds the lectern \(holdsLectern)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "\(integration)")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map(GraphFuzzerLibraryActorDraw.graph(of:)))
		for (draw, outcome) in zip(draws, outcomes) {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// Where the app's `Pin` reads a ledger that isn't `Sendable` and that the app's root keeps, two actors would share it, so Swift
	/// must refuse the app. Each graph compiles alone, so these are the first actors of the floor's seeds, whose places cover each
	/// form.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the graphs, which compile only when compile verification is enabled"), arguments: seedsOfActorsThatWouldShareTheLedger)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whenPinReadsLedgerThatRootKeeps(seed: UInt64) async throws {
		try await expectSwiftRefuses(GraphFuzzerLibraryActorDraw.sharingLedger(in: GraphFuzzerLibraryActorDraw.draw(seed: seed)))
	}

	/// Where the app's `Seal` reads a ledger that isn’t `Sendable` and that the app’s root keeps, the clerks of two kiosks would share
	/// it, so Swift must refuse the app where a clerk keeps a builder of the other library type.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the graphs, which compile only when compile verification is enabled"), arguments: seedsOfClerksThatWouldShareTheLedger)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whenSealReadsLedgerThatRootKeeps(seed: UInt64) async throws {
		try await expectSwiftRefuses(GraphFuzzerLibraryActorDraw.sharingLedgerWithClerks(in: GraphFuzzerLibraryActorDraw.draw(seed: seed)))
	}

	/// Where the app's `Chime` alone reads a ledger that isn’t `Sendable` and that the app’s root keeps, the clerks of two kiosks would
	/// share it through their own place, so Swift must refuse the app whichever way a clerk holds the other library type.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the graphs, which compile only when compile verification is enabled"), arguments: seedsOfClerksThatWouldShareTheLedgerThroughTheirOwnPlace)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whenChimeReadsLedgerThatRootKeeps(seed: UInt64) async throws {
		try await expectSwiftRefuses(GraphFuzzerLibraryActorDraw.sharingLedgerWithBells(in: GraphFuzzerLibraryActorDraw.draw(seed: seed)))
	}

	/// Where the app's `Quill` reads an inkwell that isn't `Sendable` and that the app's root keeps, and a sheet builds the next one,
	/// the actor's builder captures the inkwell, so Swift must refuse the app. `Tray`, which holds `Quill` and declares itself
	/// `Sendable`, vouches only for what it holds itself.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the graphs, which compile only when compile verification is enabled"), arguments: seedsOfBuildersThatWouldShareTheInkwell)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whenBuilderKeptByActorReadsInkwellThatRootKeeps(seed: UInt64) async throws {
		let draw = GraphFuzzerLibraryActorDraw.sharingInkwell(in: GraphFuzzerLibraryActorDraw.draw(seed: seed))
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: GraphFuzzerLibraryActorDraw.modules(of: draw),
			integration: draw.integration,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		let failure = try #require(output.compilation?.failure)
		// Newer compilers leave the word "task-isolated" out.
		#expect(failure.standardError.contains(#/returning (task-isolated )?'inkwell' as a 'sending' result risks causing data races/#), "Unexpected compiler output \(failure.standardError)")
	}

	/// Where the app's `Shade` reads a tally that isn't `Sendable` and that the app's root keeps, an actor of the loop from `Room`
	/// through the other library's `Gate` back to `Room` would share it, so Swift must refuse the app. Swift sees it where a builder of the loop, or the house’s, is `Sendable`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Swift judges the graphs, which compile only when compile verification is enabled"), arguments: seedsOfLoopsThatWouldShareTheTally)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesCodeSwiftRefuses_whenShadeReadsTallyThatRootKeeps(seed: UInt64) async throws {
		let draw = GraphFuzzerLibraryActorDraw.sharingTally(in: GraphFuzzerLibraryActorDraw.draw(seed: seed))
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: GraphFuzzerLibraryActorDraw.modules(of: draw),
			integration: draw.integration,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		let failure = try #require(output.compilation?.failure)
		#expect(failure.standardError.contains("capture of 'tally' with non-Sendable type"), "Unexpected compiler output \(failure.standardError)")
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsOtherValues() async throws {
		let draws = (UInt64(0)..<3).map(GraphFuzzerLibraryActorDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { draw in
			GraphFuzzerTemplateOracle.Graph(
				name: "library actor seed \(draw.seed)",
				modules: GraphFuzzerLibraryActorDraw.modules(of: draw),
				integration: draw.integration,
				probePaths: GraphFuzzerLibraryActorDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "other values") },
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

	/// Generates the graph of `draw` and expects Swift to refuse its code because an actor would share an object.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private func expectSwiftRefuses(_ draw: GraphFuzzerLibraryActorDraw.Draw) async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: GraphFuzzerLibraryActorDraw.modules(of: draw),
			integration: draw.integration,
			compileVerification: .returningOutcomeOnly,
			filesToDelete: &filesToDelete,
		)

		let failure = try #require(output.compilation?.failure)
		#expect(
			["risks causing data races", "isolated value cannot be sent", "capture of 'ledger' with non-Sendable type"].contains { failure.standardError.contains($0) },
			"Unexpected compiler output \(failure.standardError)",
		)
	}

	/// How many seeds, from 0, the floor's batch judges.
	private static let floorSeedCount: UInt64 = 84

	/// Two seeds of the floor for each way the place of `Frame` holds an actor, for each way `Page` does, and for each loop in
	/// which a sheet builds the page again. An actor that stands only in a place held in a plain builder and doesn’t build the
	/// next one is left out: Swift takes what that builder returns for new, as with SafeDI 2.4.6.
	private static let seedsOfActorsThatWouldShareTheLedger: [UInt64] = {
		let actors = (UInt64(0)..<floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:))
			.filter { $0.isActor && ($0.place != .builder || $0.isBuiltByPage || $0.again != nil) }
		let withoutLoop = actors.filter { $0.loopThroughPage == nil }
		let inPlaces = GraphFuzzerLibraryActorDraw.Place.allCases.flatMap { place in withoutLoop.filter { $0.place == place }.prefix(2) }
		let ofPages = [false, true].flatMap { isHeld in withoutLoop.filter { $0.place == nil && $0.isHeldByPage == isHeld }.prefix(2) }
		let inLoops = GraphFuzzerLibraryActorDraw.LoopThroughPage.allCases.flatMap { loop in
			[false, true].flatMap { isSheetLibraryType in actors.filter { $0.loopThroughPage == loop && $0.isSheetLibraryType == isSheetLibraryType }.prefix(2) }
		}
		return Set((inPlaces + ofPages + inLoops).map(\.seed)).sorted()
	}()

	/// The first four seeds of the floor whose sheet is an actor that holds a `Tray` and keeps a plain builder of the next sheet.
	private static let seedsOfBuildersThatWouldShareTheInkwell: [UInt64] = {
		let draws = (UInt64(0)..<floorSeedCount).map { GraphFuzzerLibraryActorDraw.draw(seed: $0) }
		let keepingPlainBuilder = draws.filter { draw in
			draw.isActor && draw.again == .instantiator && draw.loopThroughPage == nil
		}
		let holdingTray = keepingPlainBuilder.filter { draw in
			draw.tray != nil && draw.place != .sendableBuilder
		}
		return holdingTray.map(\.seed).prefix(4).map(\.self)
	}()

	/// Every seed of the floor whose loop shows Swift the race.
	private static let seedsOfLoopsThatWouldShareTheTally: [UInt64] = (UInt64(0)..<floorSeedCount)
		.map(GraphFuzzerLibraryActorDraw.draw(seed:))
		.filter { $0.roomLoop?.showsSwiftTheRace == true }
		.map(\.seed)

	/// A seed of the floor for each way a `Clerk` keeps a builder of the other library type, in each order of its properties. A
	/// clerk that holds a `Drawer` itself is left out: the class declares itself `Sendable` and so vouches for the seal that it
	/// holds, and Swift builds the same types in one module too.
	private static let seedsOfClerksThatWouldShareTheLedger: [UInt64] = GraphFuzzerLibraryActorDraw.Drawer.allCases.filter { $0 != .held }.flatMap { drawer in
		[false, true].compactMap { isReversed in
			(UInt64(0)..<floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:)).first { $0.drawer == drawer && $0.isReversed[2] == isReversed }?.seed
		}
	}

	/// A seed of the floor for each way a `Clerk` with a place of its own holds the other library type, in each order of its
	/// properties. A clerk that holds it in a `Sendable` builder is left out: Swift takes the bell for new there, as with SafeDI 2.4.6.
	private static let seedsOfClerksThatWouldShareTheLedgerThroughTheirOwnPlace: [UInt64] = GraphFuzzerLibraryActorDraw.Drawer.allCases.filter { $0 != .bySendableBuilder }.flatMap { drawer in
		[false, true].compactMap { isReversed in
			(UInt64(0)..<floorSeedCount).map(GraphFuzzerLibraryActorDraw.draw(seed:)).first { $0.drawer == drawer && $0.clerkHoldsBell && $0.isReversed[2] == isReversed }?.seed
		}
	}
}
