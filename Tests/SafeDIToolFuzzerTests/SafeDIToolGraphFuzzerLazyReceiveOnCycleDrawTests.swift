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

/// The lazy receive on a cycle draw (`GraphFuzzerLazyReceiveOnCycleDraw`), judged by `GraphFuzzerLazyReceiveOnCycleOracle`.
/// Of the template's tests, it drops the three of the cells the template does not draw and the two of its optional part:
/// `outcomes_pass_whenALeafIsBuiltBeneathTwoParents`, since this draw draws two parents (`Reader` beneath `Hub` and
/// `Provider`, `Hub` beneath `Root` and each opener); `outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`
/// and `outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`, since the template's run them on the
/// lookup of a received value by its type, which a lazy wrapper above does not change (the draw's doc comment argues the
/// spellings); and `outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget` and
/// `probePaths_throw_whenTheGraphHasMorePathsThanTheLimit`, since the draw's probes count instances, which the
/// nearest-declaration probes do not, so it does not use that part.
struct SafeDIToolGraphFuzzerLazyReceiveOnCycleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: seed)
			let second = GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyReceiveOnCycleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyReceiveOnCycleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: first) == GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:))
		// Every edge in each of the wrappers its graph allows: the `Sendable` ones in `Sendable` graphs, the others in the rest.
		let edgeStems = [("Root", "Hub"), ("Hub", "Reader"), ("Reader", "Opener"), ("Opener", "Hub"), ("Hub", "Provider"), ("Provider", "Reader"), ("Reader", "OtherOpener"), ("OtherOpener", "Hub")]
		for (holder, target) in edgeStems {
			for wrapper in GraphFuzzerLazyReceiveOnCycleDraw.Wrapper.allCases where !(holder == "OtherOpener" || target == "OtherOpener") || !wrapper.isSendable {
				#expect(draws.contains { draw in draw.edges.contains { $0.holder == holder && $0.target == target && $0.wrapper == wrapper } }, "\(holder) holds \(target) as \(wrapper)")
			}
		}
		#expect(draws.contains { $0.rootHubWrappers.count == 2 })
		for leafWrapper in [GraphFuzzerLazyReceiveOnCycleDraw.Wrapper.lazy, .sendableLazy] {
			#expect(draws.contains { $0.leafWrapper == leafWrapper && !$0.isSendable }, "leaf \(leafWrapper)")
		}
		#expect(draws.contains { $0.isSendable })
		// `Sendable` instantiators in a graph whose types are not, beside `Opener`'s plain `LazilyInstantiated`, which their
		// `@Sendable` closures may not capture.
		#expect(draws.contains { draw in !draw.isSendable && draw.leafWrapper == .lazy && draw.edges.contains { [.sendableInstantiator, .sendableErasedInstantiator].contains($0.wrapper) } })
		for receiveKind in GraphFuzzerLazyReceiveOnCycleDraw.ReceiveKind.allCases {
			for receiveRenamed in [false, true] {
				#expect(draws.contains { $0.receiveKind == receiveKind && $0.receiveRenamed == receiveRenamed }, "receive \(receiveKind) renamed \(receiveRenamed)")
			}
		}
		#expect(draws.contains { $0.receiveErased })
		for ownLeaf in GraphFuzzerLazyReceiveOnCycleDraw.OwnLeaf.allCases {
			#expect(draws.contains { $0.receiveKind == .onlyIfAvailable && $0.rootLeaf == ownLeaf }, "root leaf \(ownLeaf)")
			#expect(draws.contains { $0.providerLeaf == ownLeaf }, "provider leaf \(ownLeaf)")
		}
		// Calls that hold both wrapper kinds, beside a value and without one.
		#expect(draws.contains { $0.holdsBothWrapperKinds && $0.hubProviderWrapper != nil })
		#expect(draws.contains { $0.holdsBothWrapperKinds && $0.openerHubWrapper == .value })
		// An opener that reads its instance where it builds `Hub` by value, and the fix's shape through the mock and not.
		#expect(draws.contains { $0.openerHubWrapper == .value && $0.hubReaderWrapper == .value })
		#expect(draws.contains { $0.isTheFixShape && $0.generatesMock })
		#expect(draws.contains { $0.isTheFixShape && !$0.generatesMock })
		for type in ["Root", "Hub", "Provider", "Reader", "Opener", "OtherOpener"] {
			#expect(draws.contains { $0.reversedTypes.contains(type) }, "\(type) reversed")
			#expect(draws.contains { !$0.reversedTypes.contains(type) }, "\(type) in order")
		}
		for placement in GraphFuzzerLazyReceiveOnCycleDraw.Placement.allCases {
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.placement == placement && $0.integration == integration }, "placement \(placement) integration \(integration)")
			}
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerLazyReceiveOnCycleOracle.isAccepted(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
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

	/// A draw whose oracle judges nothing fails here. It reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let judgedCount = try await Self.floorOutcomes.value.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted, the tool refuses each seed's graph (`notLaidOut`): `Provider`'s `leaf`, declared only if
		// available (seed 144) or by value beside the root's `nil` (152 and 297), meets the opener's wrapper at the function
		// that builds `Reader`, and no parameter type it gives that function takes them all. With the fix the function takes
		// the optional wrapper, the graph is generated, and every probe reads the first-read count and the opener's instance.
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_areRefused_forTheSeedsWhoseSendableInstantiatorCapturesThePlainWrapper() async throws {
		// Each seed's graph is not `Sendable`, and a `Sendable` instantiator on its cycle builds a type that receives
		// `Opener`'s plain `LazilyInstantiated` `leaf`. Production code of a module without library types keeps the wrapper
		// and refuses the graph, naming the wrapper to declare, where release 2.4.5 creates the leaf when the opener is built.
		let draws = Self.sendableCaptureSeeds.map { GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: $0.seed) }
		#expect(draws.allSatisfy { $0.hubTakesInstanceForSendableCapture })
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: draws)
		#expect(outcomes == Self.sendableCaptureSeeds.map(\.outcome))
	}

	/// The shape the roll after the template's rolls adds, a graph whose types are not `Sendable` with a `Sendable`
	/// instantiator on its cycle, judged to pass at least the judged floor of times. The floor's own seeds of that shape are
	/// refusals (`knownIssues`), so these seeds come from beyond it: of the 26 seeds of the shape in 100 to 291, these twelve
	/// pass. None is of the capture rule's own shape (`hubTakesInstanceForSendableCapture`), which
	/// `outcomes_areRefused_forTheSeedsWhoseSendableInstantiatorCapturesThePlainWrapper` judges.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passAtLeastTheJudgedFloor_forTheSendableInstantiatorShapesSeeds() async throws {
		let draws = Self.sendableInstantiatorShapeSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:))
		#expect(draws.allSatisfy { $0.drawsSendableInstantiatorBetweenTypesThatAreNotSendable })
		#expect(draws.allSatisfy { !$0.hubTakesInstanceForSendableCapture })
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.sendableInstantiatorShapeSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
		#expect(outcomes.count(where: { $0 == .passed }) >= Self.judgedSeedFloor)
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:))) { draw in
			GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: draw).map { GraphFuzzerLazyReceiveOnCycleDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			let readsOtherValues = if case .readsOtherValues = outcome {
				true
			} else {
				false
			}
			#expect(readsOtherValues, "Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
		}
	}

	/// A graph with no probe is not judged, while the graphs beside it in the same batch are: one graph's missing probes
	/// never change another's outcome.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerLazyReceiveOnCycleOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: [GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:7:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: [GraphFuzzerLazyReceiveOnCycleDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprotocol DrawsAWarningOnPurpose {}\nfunc drawsAWarningOnPurpose(_ value: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:8:38: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyReceiveOnCycleDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: Beneath a seam that always receives the label

	@Test
	func drawBeneathSeam_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.seamFloorSeedCount {
			let first = GraphFuzzerLazyReceiveOnCycleDraw.drawBeneathSeam(seed: seed)
			let second = GraphFuzzerLazyReceiveOnCycleDraw.drawBeneathSeam(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyReceiveOnCycleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyReceiveOnCycleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: first) == GraphFuzzerLazyReceiveOnCycleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func drawBeneathSeam_drawsEachShapeOfTheCell_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.seamFloorSeedCount).map(GraphFuzzerLazyReceiveOnCycleDraw.drawBeneathSeam(seed:))
		#expect(draws.allSatisfy { $0.receiveKind == .onlyIfAvailable && $0.rootLeaf == .value && !$0.hubIsSeam && $0.providerLeaf != .onlyIfAvailable })
		for isSendable in [false, true] {
			for receiveRenamed in [false, true] {
				for generatesMock in [false, true] {
					#expect(draws.contains { $0.isSendable == isSendable && $0.receiveRenamed == receiveRenamed && $0.seamAbove?.generatesMock == generatesMock }, "Sendable \(isSendable) renamed \(receiveRenamed) seam's mock \(generatesMock)")
				}
			}
			for innerReceiveRenamed in [false, true] {
				#expect(draws.contains { $0.isSendable == isSendable && $0.seamAbove?.innerReceiveRenamed == innerReceiveRenamed }, "Sendable \(isSendable) inner renamed \(innerReceiveRenamed)")
			}
		}
		for wrapper in GraphFuzzerLazyReceiveOnCycleDraw.Wrapper.allCases {
			#expect(draws.contains { $0.seamAbove?.rootStationWrapper == wrapper }, "Root holds Station as \(wrapper)")
			#expect(draws.contains { $0.seamAbove?.readerInnerWrapper == wrapper }, "Reader holds Inner as \(wrapper)")
		}
		for placement in GraphFuzzerLazyReceiveOnCycleDraw.Placement.allCases {
			#expect(draws.contains { $0.placement == placement }, "placement \(placement)")
		}
	}

	@Test
	func knownIssuesBeneathSeam_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssuesBeneathSeam.keys.allSatisfy { $0 < Self.seamFloorSeedCount }, "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the cell's floor in one batch, as `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` does.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeedsBeneathASeam() async throws {
		let outcomes = try await Self.seamFloorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.seamFloorSeedCount, outcomes) {
			#expect(outcome == Self.knownIssuesBeneathSeam[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_passAtLeastTheJudgedFloor_forTheSeedsThatReFindTheSeamsRequiredLabel() async throws {
		// With the rule reverted that a label a seam's tree requires always reaches the seam's root
		// (`TypeFactsReadArrivals.init(world:)`), the functions of the cycle take the optional wrapper, which `Inner`'s
		// required read cannot read: the tool refuses each of these graphs, or generates code that does not compile.
		let outcomes = try await Self.seamFloorOutcomes.value
		for seed in Self.seamReFindingSeeds {
			#expect(outcomes[Int(seed)] == .passed, "Seed \(seed) fails: \(outcomes[Int(seed)])")
		}
		#expect(Self.seamReFindingSeeds.count(where: { outcomes[Int($0)] == .passed }) >= Self.judgedSeedFloor)
	}

	/// The seeds of the cell's floor judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let seamFloorOutcomes = SharedTestWork {
		try await GraphFuzzerLazyReceiveOnCycleOracle.outcomes(of: (UInt64(0)..<seamFloorSeedCount).map(GraphFuzzerLazyReceiveOnCycleDraw.drawBeneathSeam(seed:)))
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph: its values compared with what release 2.4.5's generated code builds through the root's hub
	/// builder, where 2.4.5 creates each `Leaf` at its first read too, and the leaves built where an `Opener` is built
	/// there, none in either. On the path of the root's body 2.4.5 creates the leaf where the `Opener` is built, which the
	/// fix moves to the first read, as "Eager instances at a lazy cycle's calls" in `cycle-generation.md` intends;
	/// `SafeDIToolLazilyInstantiatedValueTests` pins that path, in the tree and the mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsNoLeafAtTheOpener_whenTheReaderOnTheCycleIsAlsoBuiltBeneathAProviderOfTheLeaf() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: Self.modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe("Root().hubBuilder.instantiate()"),
				DifferentialValueProbe(name: "leaves built at the opener reached through the root's builder", expression: "{ () -> Int in Count.leavesBuilt = 0; let reader = Root().hubBuilder.instantiate().readerBuilder.instantiate(); let before = Count.leavesBuilt; _ = reader.openerBuilder.instantiate(); return Count.leavesBuilt - before }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	/// The fix's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheTool() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.fixedAppCode]])
	}

	/// The same graph as the SwiftPM plugin runs the tool (`.swiftPackagePlugin`): every file each module gets, compared
	/// whole. The plugin writes no file for `Feature`, which declares no root, and `App`'s code under the plugin's file name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheTool() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.fixedAppCode]])
	}

	private static let modules = [
		ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": featureSource]),
		ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": appSource], dependencies: ["Feature"]),
	]

	private static let featureSource = """
	import SafeDI

	public enum Count {
	    nonisolated(unsafe) public static var leavesBuilt = 0
	}

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init() {
	        Count.leavesBuilt += 1
	    }
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub, hubBuilder: Instantiator<Hub>) {
	        self.hub = hub
	        self.hubBuilder = hubBuilder
	    }

	    @Instantiated public let hub: Hub
	    @Instantiated public let hubBuilder: Instantiator<Hub>
	}

	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
	        self.readerBuilder = readerBuilder
	        self.providerBuilder = providerBuilder
	    }

	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated public let providerBuilder: Instantiator<Provider>
	}

	@Instantiable
	public final class Provider: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf) {
	        self.readerBuilder = readerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let readerBuilder: Instantiator<Reader>
	    @Instantiated public let leaf: Leaf
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(openerBuilder: Instantiator<Opener>, leaf: Leaf?) {
	        self.openerBuilder = openerBuilder
	        self.leaf = leaf
	    }

	    @Instantiated public let openerBuilder: Instantiator<Opener>
	    @Received(onlyIfAvailable: true) public let leaf: Leaf?
	}

	@Instantiable
	public final class Opener: Instantiable {
	    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) {
	        self.hub = hub
	        self.leaf = leaf
	    }

	    @Instantiated public let hub: Hub
	    @Instantiated public let leaf: LazilyInstantiated<Leaf>
	}
	"""

	/// What the fixed tool generates for `App`.
	private static let fixedAppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_hub(leaf: LazilyInstantiated<Leaf?>) -> Hub {
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(leaf: leaf)
	            }
	            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
	            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
	        }
	        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf?>) -> Reader {
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	            return Reader(openerBuilder: openerBuilder, leaf: leaf.instance)
	        }
	        func __safeDI_openerBuilder() -> Opener {
	            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
	            let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { leaf.instance })
	            return Opener(hub: hub, leaf: leaf)
	        }
	        func __safeDI_providerBuilder() -> Provider {
	            let leaf = Leaf()
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf?> { leaf })
	            }
	            return Provider(readerBuilder: readerBuilder, leaf: leaf)
	        }
	        func __safeDI_leaf() -> Leaf {
	            Leaf()
	        }
	        let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { nil })
	        let hubBuilder = Instantiator<Hub> {
	            __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { nil })
	        }
	        self.init(hub: hub, hubBuilder: hubBuilder)
	    }
	}
	"""

	/// What the fixed tool generates for `Feature`: its imports alone, as `Feature` declares no root.
	private static let fixedFeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`). The root's body creates the leaf where an `Opener` is built
	/// (`__safeDI_hub(leaf: leaf.instance)`), and the hub builder's path at first read.
	private static let release245AppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_hub(leaf: Leaf?) -> Hub {
	            func __safeDI_readerBuilder() -> Reader {
	                func __safeDI_openerBuilder() -> Opener {
	                    func __safeDI_leaf() -> Leaf {
	                        Leaf()
	                    }
	                    let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
	                    let hub: Hub = __safeDI_hub(leaf: leaf.instance)
	                    return Opener(hub: hub, leaf: leaf)
	                }
	                let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	                return Reader(openerBuilder: openerBuilder, leaf: leaf)
	            }
	            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	            func __safeDI_providerBuilder() -> Provider {
	                let leaf = Leaf()
	                func __safeDI_readerBuilder() -> Reader {
	                    func __safeDI_openerBuilder() -> Opener {
	                        func __safeDI_leaf() -> Leaf {
	                            Leaf()
	                        }
	                        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
	                        let hub: Hub = __safeDI_hub(leaf: leaf.instance)
	                        return Opener(hub: hub, leaf: leaf)
	                    }
	                    let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	                    return Reader(openerBuilder: openerBuilder, leaf: leaf)
	                }
	                let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	                return Provider(readerBuilder: readerBuilder, leaf: leaf)
	            }
	            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
	            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
	        }
	        let hub: Hub = __safeDI_hub(leaf: nil)
	        func __safeDI_hubBuilder() -> Hub {
	            func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
	                func __safeDI_openerBuilder() -> Opener {
	                    func __safeDI_leaf() -> Leaf {
	                        Leaf()
	                    }
	                    let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
	                    func __safeDI_hub() -> Hub {
	                        let readerBuilder = Instantiator<Reader> {
	                            __safeDI_readerBuilder(leaf: leaf.instance)
	                        }
	                        func __safeDI_providerBuilder() -> Provider {
	                            let leaf = Leaf()
	                            let readerBuilder = Instantiator<Reader> {
	                                __safeDI_readerBuilder(leaf: leaf)
	                            }
	                            return Provider(readerBuilder: readerBuilder, leaf: leaf)
	                        }
	                        let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
	                        return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
	                    }
	                    let hub: Hub = __safeDI_hub()
	                    return Opener(hub: hub, leaf: leaf)
	                }
	                let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	                return Reader(openerBuilder: openerBuilder, leaf: leaf)
	            }
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(leaf: nil)
	            }
	            func __safeDI_providerBuilder() -> Provider {
	                let leaf = Leaf()
	                func __safeDI_readerBuilder(leaf: Leaf?) -> Reader {
	                    func __safeDI_openerBuilder() -> Opener {
	                        func __safeDI_leaf() -> Leaf {
	                            Leaf()
	                        }
	                        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
	                        func __safeDI_hub() -> Hub {
	                            let readerBuilder = Instantiator<Reader> {
	                                __safeDI_readerBuilder(leaf: leaf.instance)
	                            }
	                            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
	                            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
	                        }
	                        let hub: Hub = __safeDI_hub()
	                        return Opener(hub: hub, leaf: leaf)
	                    }
	                    let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	                    return Reader(openerBuilder: openerBuilder, leaf: leaf)
	                }
	                let readerBuilder = Instantiator<Reader> {
	                    __safeDI_readerBuilder(leaf: leaf)
	                }
	                return Provider(readerBuilder: readerBuilder, leaf: leaf)
	            }
	            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
	            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
	        }
	        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	        self.init(hub: hub, hubBuilder: hubBuilder)
	    }
	}
	"""

	/// What release 2.4.5 wrote for `Feature` in the same run: its imports alone, as `Feature` declares no root.
	private static let release245FeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerLazyReceiveOnCycleOracle.Outcome] = [
		// Graphs the layout does not lay out, refused before the fix as well, which release 2.4.5 generates (each run through
		// both tools per module): a finding of its own in `Tests/GraphFuzzerFindings.md`.
		6: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S6_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		10: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S10_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		12: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S12_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		22: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S22_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		26: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S26_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		30: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S30_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		32: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S32_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		35: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S35_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		45: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S45_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		49: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S49_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		50: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S50_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
		52: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S52_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		53: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S53_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		61: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S61_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		64: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S64_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		68: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S68_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		72: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S72_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		79: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S79_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		80: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S80_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		82: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S82_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		94: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S94_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		99: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S99_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		// A `Sendable` instantiator in a graph whose types are not `Sendable`, between `Opener`'s plain `LazilyInstantiated` and
		// `Reader`: the tool's validation refuses the receive inside the `@Sendable` function, as release 2.4.5 does for each
		// of these (each run through both tools in one module).
		11: .rejected(causeLine: "Feature.swift:16:1: error: @Received property `leaf: S11_Leaf?` cannot be received inside a `@Sendable` function in chain: S11_Hub -> S11_Reader -> S11_Opener -> S11_Hub. `S11_Hub`’s generated initializer takes `leaf` as a `@Sendable` closure, because a `@Sendable` function inside `S11_Hub`’s tree reads it, and that closure cannot capture `leaf: LazilyInstantiated<S11_Leaf>` on `S11_Opener`, because `LazilyInstantiated<S11_Leaf>` is not `Sendable`. Declare `leaf` on `S11_Opener` as `SendableLazilyInstantiated<S11_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S11_Leaf`, to be `Sendable`."),
		27: .rejected(causeLine: "Feature.swift:18:1: error: @Received property `leaf: S27_Leaf?` cannot be received inside a `@Sendable` function in chain: S27_Root -> S27_Hub -> S27_Opener -> S27_Hub. `S27_Hub`’s generated initializer takes `leaf` as a `@Sendable` closure, because a `@Sendable` function inside `S27_Hub`’s tree reads it, and that closure cannot capture `leaf: LazilyInstantiated<S27_Leaf>` on `S27_Opener`, because `LazilyInstantiated<S27_Leaf>` is not `Sendable`. Declare `leaf` on `S27_Opener` as `SendableLazilyInstantiated<S27_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S27_Leaf`, to be `Sendable`."),
		38: .rejected(causeLine: "Feature.swift:16:1: error: @Received property `leaf: S38_Leaf?` cannot be received inside a `@Sendable` function in chain: S38_Hub -> S38_Reader -> S38_Opener -> S38_Hub. `S38_Hub`’s generated initializer takes `leaf` as a `@Sendable` closure, because a `@Sendable` function inside `S38_Hub`’s tree reads it, and that closure cannot capture `leaf: LazilyInstantiated<S38_Leaf>` on `S38_Opener`, because `LazilyInstantiated<S38_Leaf>` is not `Sendable`. Declare `leaf` on `S38_Opener` as `SendableLazilyInstantiated<S38_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S38_Leaf`, to be `Sendable`."),
		87: .rejected(causeLine: "App.swift:31:5: error: @Received property `leaf: S87_Leaf?` cannot be received inside a `@Sendable` function in chain: S87_Root -> S87_Hub -> S87_Reader -> S87_Opener -> S87_Hub -> S87_Reader. SafeDI builds `readerBuilder: SendableInstantiator<S87_Reader>` on `S87_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S87_Leaf>` on `S87_Opener`, because `LazilyInstantiated<S87_Leaf>` is not `Sendable`. Declare `leaf` on `S87_Opener` as `SendableLazilyInstantiated<S87_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S87_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S87_Hub` as `Instantiator<S87_Reader>`."),
		// A `Sendable` instantiator between the plain `LazilyInstantiated` and `Reader` in production code of a module without
		// library types, which keeps the wrapper and refuses to capture it. Release 2.4.5 creates the instance early there.
		31: .rejected(causeLine: "App.swift:35:5: error: @Received property `leaf: S31_Leaf` cannot be received inside a `@Sendable` function in chain: S31_Root -> S31_Hub -> S31_Reader -> S31_Opener -> S31_Hub -> S31_Reader. SafeDI builds `readerBuilder: SendableErasedInstantiator<(), S31_Reader>` on `S31_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S31_Leaf>` on `S31_Opener`, because `LazilyInstantiated<S31_Leaf>` is not `Sendable`. Declare `leaf` on `S31_Opener` as `SendableLazilyInstantiated<S31_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S31_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S31_Hub` as `ErasedInstantiator<(), S31_Reader>`."),
		59: .rejected(causeLine: "App.swift:35:5: error: @Received property `leaf: S59_Leaf?` cannot be received inside a `@Sendable` function in chain: S59_Root -> S59_Hub -> S59_Reader -> S59_OtherOpener -> S59_Hub -> S59_Reader. SafeDI builds `readerBuilder: SendableErasedInstantiator<(), S59_Reader>` on `S59_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S59_Leaf>` on `S59_OtherOpener`, because `LazilyInstantiated<S59_Leaf>` is not `Sendable`. Declare `leaf` on `S59_OtherOpener` as `SendableLazilyInstantiated<S59_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S59_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S59_Hub` as `ErasedInstantiator<(), S59_Reader>`."),
	]

	/// The seeds of `drawBeneathSeam(seed:)` whose graphs fail today, each with its outcome, as `knownIssues` holds
	/// `draw(seed:)`'s.
	static let knownIssuesBeneathSeam: [UInt64: GraphFuzzerLazyReceiveOnCycleOracle.Outcome] = [
		// A seam root whose calls hold both lazy wrapper kinds of `leaf`: the one the seam's root holds the `leaf` it is
		// passed in, and the other one, which a type on the cycle declares. No layout is found. Release 2.4.5 generates
		// each: a finding of its own in `Tests/GraphFuzzerFindings.md`.
		5: .rejected(causeLine: "App.swift:15:1: error: SafeDI cannot yet generate code for `S5_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		7: .rejected(causeLine: "App.swift:28:1: error: SafeDI cannot yet generate code for `S7_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		10: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S10_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		13: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S13_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		36: .rejected(causeLine: "App.swift:28:1: error: SafeDI cannot yet generate code for `S36_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		43: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S43_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		49: .rejected(causeLine: "App.swift:28:1: error: SafeDI cannot yet generate code for `S49_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		53: .rejected(causeLine: "App.swift:15:1: error: SafeDI cannot yet generate code for `S53_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		61: .rejected(causeLine: "App.swift:28:1: error: SafeDI cannot yet generate code for `S61_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		62: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S62_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		66: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S66_Station`: seam own root tree (not laid out). Please file an issue with this graph."),
		// Mocks of a root or a seam that the layout does not lay out, which release 2.4.5 generates: the next finding there, and
		// for 27 and 59, which generate where every lazy wrapper is the `Sendable` one, the one above.
		0: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S0_Station`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		12: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S12_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		26: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S26_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		27: .rejected(causeLine: "Feature.swift:16:1: error: SafeDI cannot yet generate code for `S27_Station`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		30: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S30_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		32: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S32_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		45: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S45_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		46: .rejected(causeLine: "App.swift:15:1: error: SafeDI cannot yet generate code for `S46_Station`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		58: .rejected(causeLine: "App.swift:15:1: error: SafeDI cannot yet generate code for `S58_Station`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		59: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S59_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		64: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S64_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		68: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S68_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		// A receive inside a `@Sendable` function, which release 2.4.5 refuses too.
		11: .rejected(causeLine: "Feature.swift:46:5: error: @Received property `leaf: S11_Leaf` cannot be received inside a `@Sendable` function in chain: S11_Station -> S11_Hub -> S11_Reader -> S11_Opener -> S11_Hub -> S11_Reader. SafeDI builds `readerBuilder: SendableErasedInstantiator<(), S11_Reader>` on `S11_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S11_Leaf>` on `S11_Opener`, because `LazilyInstantiated<S11_Leaf>` is not `Sendable`. Declare `leaf` on `S11_Opener` as `SendableLazilyInstantiated<S11_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S11_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S11_Hub` as `ErasedInstantiator<(), S11_Reader>`."),
		31: .rejected(causeLine: "App.swift:45:5: error: @Received property `leaf: S31_Leaf` cannot be received inside a `@Sendable` function in chain: S31_Station -> S31_Hub -> S31_Reader -> S31_Opener -> S31_Hub -> S31_Reader. SafeDI builds `readerBuilder: SendableErasedInstantiator<(), S31_Reader>` on `S31_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S31_Leaf>` on `S31_Opener`, because `LazilyInstantiated<S31_Leaf>` is not `Sendable`. Declare `leaf` on `S31_Opener` as `SendableLazilyInstantiated<S31_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S31_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S31_Hub` as `ErasedInstantiator<(), S31_Reader>`."),
		38: .rejected(causeLine: "Feature.swift:47:5: error: @Received property `leaf: S38_Leaf?` cannot be received inside a `@Sendable` function in chain: S38_Station -> S38_Hub -> S38_Provider -> S38_Reader -> S38_Opener -> S38_Hub -> S38_Reader. SafeDI builds `hub: S38_Hub` on `S38_Opener` in a `@Sendable` function (a `@Sendable` builder function in the tree of `S38_Hub` builds it again), which cannot capture `leaf: LazilyInstantiated<S38_Leaf>` on `S38_Opener`, because `LazilyInstantiated<S38_Leaf>` is not `Sendable`. Declare `leaf` on `S38_Opener` as `SendableLazilyInstantiated<S38_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S38_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare the wrapper in the tree of `S38_Hub` that builds `S38_Hub` again as the wrapper of the same kind that is not `Sendable`."),
		// Calls that hold both lazy wrapper kinds take the instance in production, as seed 31's do in `knownIssues`: the
		// seam's root holds one kind and an opener declares the other. Release 2.4.5 creates the leaf there too.
		20: .readsOtherValues(causeLine: "tree station hub readerBuilder lazyOpener: leaves built: reads String \"2\" where the draw reads 1"),
		54: .readsOtherValues(causeLine: "tree station hub readerBuilder openerBuilder: leaves built: reads String \"2\" where the draw reads 1"),
		69: .readsOtherValues(causeLine: "tree station hub readerBuilder openerBuilder: leaves built: reads String \"2\" where the draw reads 1"),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 100
	/// Half of the 68 of the 100 the tool accepted when the floor was set.
	private static let acceptedSeedFloor = 34
	/// The seeds of `drawBeneathSeam(seed:)` judged.
	private static let seamFloorSeedCount: UInt64 = 75
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [144, 152, 297]
	/// The seeds whose `Sendable` instantiator would capture the plain wrapper, each with its refusal
	/// (`outcomes_areRefused_forTheSeedsWhoseSendableInstantiatorCapturesThePlainWrapper`).
	private static let sendableCaptureSeeds: [(seed: UInt64, outcome: GraphFuzzerLazyReceiveOnCycleOracle.Outcome)] = [
		(1_412, .rejected(causeLine: "App.swift:34:5: error: @Received property `leaf: S1412_Leaf` cannot be received inside a `@Sendable` function in chain: S1412_Root -> S1412_Hub -> S1412_Reader -> S1412_Opener -> S1412_Hub -> S1412_Reader. SafeDI builds `readerBuilder: SendableErasedInstantiator<(), S1412_Reader>` on `S1412_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S1412_Leaf>` on `S1412_Opener`, because `LazilyInstantiated<S1412_Leaf>` is not `Sendable`. Declare `leaf` on `S1412_Opener` as `SendableLazilyInstantiated<S1412_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S1412_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S1412_Hub` as `ErasedInstantiator<(), S1412_Reader>`.")),
		(2_519, .rejected(causeLine: "App.swift:33:5: error: @Received property `leaf: S2519_Leaf` cannot be received inside a `@Sendable` function in chain: S2519_Root -> S2519_Hub -> S2519_Reader -> S2519_Opener -> S2519_Hub -> S2519_Reader. SafeDI builds `readerBuilder: SendableInstantiator<S2519_Reader>` on `S2519_Hub` in a `@Sendable` function, which cannot capture `leaf: LazilyInstantiated<S2519_Leaf>` on `S2519_Opener`, because `LazilyInstantiated<S2519_Leaf>` is not `Sendable`. Declare `leaf` on `S2519_Opener` as `SendableLazilyInstantiated<S2519_Leaf>` to fix. A `SendableLazilyInstantiated` requires its instance type, `S2519_Leaf`, to be `Sendable`. Or, where it need not be `Sendable`, declare `readerBuilder` on `S2519_Hub` as `Instantiator<S2519_Reader>`.")),
	]
	/// The first twelve seeds from 100 of the roll's shape whose graphs the tool generates and the oracle judges
	/// (`outcomes_passAtLeastTheJudgedFloor_forTheSendableInstantiatorShapesSeeds`). Seed 278 is left
	/// out, as release 2.4.5 also builds three leaves where the draw expects two.
	private static let sendableInstantiatorShapeSeeds: [UInt64] = [103, 108, 139, 147, 153, 161, 171, 190, 255, 269, 270, 291]
	/// The seeds of `drawBeneathSeam(seed:)` that fail with the seam's rule reverted and pass with it
	/// (`outcomes_passAtLeastTheJudgedFloor_forTheSeedsThatReFindTheSeamsRequiredLabel`).
	private static let seamReFindingSeeds: [UInt64] = [6, 9, 18, 22, 23, 24, 28, 29, 33, 34, 35, 37, 39, 41, 42, 44, 47, 52, 55, 63, 67, 72, 73, 74]
}
