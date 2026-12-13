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

/// The draw of a loop owner built again with a value of its own (`GraphFuzzerLoopOwnerAgainDraw`), from the template,
/// judged by `GraphFuzzerTemplateOracle`.
///
/// The template's tests not copied, each with its reason:
/// - `outcomes_pass_whenALeafIsBuiltBeneathTwoParents`: the template's hand-written cell for a second parent. Here every
///   type of the loop is reached under two parents in every graph, and every path is probed, so the draw judges it.
/// - `outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration` and
///   `outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`: the template's cells for the spelling
///   of a received type; the draw's spelling line (`GraphFuzzerLoopOwnerAgainDraw`) argues them by those tests, which
///   stay in the template's suite.
/// - `outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget`: the template's example of its optional
///   probes on another graph (h13-22). The draw uses probes of its own, which take each instance's scope where it is
///   built; `probePaths_expectTheDeclarationAboveTheBuildersDeclarer_whereTheSharedProbesExpectTheReceiversOwn` shows
///   where the two differ and which one 2.4.5 agrees with.
struct SafeDIToolGraphFuzzerLoopOwnerAgainDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() throws {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopOwnerAgainDraw.draw(seed: seed)
			let second = GraphFuzzerLoopOwnerAgainDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopOwnerAgainDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopOwnerAgainDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(try GraphFuzzerLoopOwnerAgainDraw.probePaths(of: first) == GraphFuzzerLoopOwnerAgainDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopOwnerAgainDraw.draw(seed:))
		for valueSource in GraphFuzzerLoopOwnerAgainDraw.ValueSource.allCases {
			for isSendable in [false, true] {
				for loopInFeatureModule in [false, true] {
					#expect(draws.contains { $0.valueSource == valueSource && $0.isSendable == isSendable && $0.loopInFeatureModule == loopInFeatureModule }, "value \(valueSource) sendable \(isSendable) feature module \(loopInFeatureModule)")
				}
			}
		}
		#expect(draws.contains { $0.valueSource == .memberAndRoot && $0.ownerReceivesValue })
		#expect(draws.contains { $0.valueSource == .memberAndRoot && !$0.ownerReceivesValue })
		for reversed in [false, true] {
			#expect(draws.contains { $0.rootReversed == reversed })
			#expect(draws.contains { $0.ownerReversed == reversed })
			#expect(draws.contains { $0.memberReversed == reversed })
			#expect(draws.contains { $0.mateReversed == reversed })
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "integration \(integration)")
			// Each position across the boundary under each integration, and each fix's shape under each.
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.integration == integration && $0.loopInFeatureModule == loopInFeatureModule }, "integration \(integration) feature module \(loopInFeatureModule)")
			}
			for valueSource in GraphFuzzerLoopOwnerAgainDraw.ValueSource.allCases {
				#expect(draws.contains { $0.integration == integration && $0.valueSource == valueSource }, "integration \(integration) value \(valueSource)")
			}
		}
		// `Root` holds `Owner` in each of the template's seven wrappers, and `Member` holds the `Owner` it builds again in an
		// instantiator, the erased one and the lazy wrapper, and the loop's own builders are instantiators or erased ones, each in
		// the `Sendable` half and the other.
		for wrapper in GraphFuzzerTemplateDraw.Wrapper.allCases {
			#expect(draws.contains { $0.rootOwnerWrapper == wrapper }, "root wrapper \(wrapper)")
		}
		for wrapper in [GraphFuzzerTemplateDraw.Wrapper.instantiator, .erasedInstantiator, .lazy, .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy] {
			#expect(draws.contains { $0.memberOwnerWrapper == wrapper }, "member wrapper \(wrapper)")
		}
		for wrapper in [GraphFuzzerTemplateDraw.Wrapper.instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator] {
			#expect(draws.contains { $0.loopWrapper == wrapper }, "loop wrapper \(wrapper)")
		}
		for renamed in [false, true] {
			#expect(draws.contains { $0.matesValueRenamed == renamed }, "renamed \(renamed)")
		}
		// `againValue` declared only if available, as `Value?`, in each fix's shape, its receivers required (the supported
		// optional receive, renamed and not) and only if available.
		for valueSource in GraphFuzzerLoopOwnerAgainDraw.ValueSource.allCases {
			for receivesOnlyIfAvailable in [false, true] {
				#expect(draws.contains { $0.valueSource == valueSource && $0.valueDeclaredOnlyIfAvailable && $0.receivesOnlyIfAvailable == receivesOnlyIfAvailable }, "value \(valueSource) declared only if available, received only if available \(receivesOnlyIfAvailable)")
			}
		}
		#expect(draws.contains { $0.valueDeclaredOnlyIfAvailable && !$0.receivesOnlyIfAvailable && $0.matesValueRenamed })
		#expect(draws.contains { !$0.valueDeclaredOnlyIfAvailable })
		// `Mate`'s renamed receive retyped to `any Valuing`, required and only if available.
		for receivesOptional in [false, true] {
			#expect(draws.contains { $0.matesValueRetyped && ($0.receivesOnlyIfAvailable || $0.valueDeclaredOnlyIfAvailable) == receivesOptional }, "retyped, optional \(receivesOptional)")
		}
		#expect(draws.contains { $0.matesValueRenamed && !$0.matesValueRetyped })
	}

	@Test
	func draw_drawsEachFixsShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopOwnerAgainDraw.draw(seed:))
		#expect([draws.count(where: \.isDOneShape) >= Self.judgedSeedFloor, draws.count(where: \.isRowTwoThirteenShape) >= Self.judgedSeedFloor] == [true, true], "Each fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(Self.graph(of: GraphFuzzerLoopOwnerAgainDraw.draw(seed: seed)))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	@Test
	func knownIssues_areAmongTheFloorsSeeds_forEveryEntry() {
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says. The draw has no known issue today, so every graph passes.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		for (seed, outcome) in zip(UInt64(0)..<Self.floorSeedCount, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges nothing fails here, and so does one that judges too few graphs of either fix's shape. It
	/// reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		try #require(outcomes.count == Int(Self.floorSeedCount))
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopOwnerAgainDraw.draw(seed:))
		let judgedCount = outcomes.count(where: \.isJudged)
		let dOneJudgedCount = zip(draws, outcomes).count(where: { $0.0.isDOneShape && $0.1.isJudged })
		let rowTwoThirteenJudgedCount = zip(draws, outcomes).count(where: { $0.0.isRowTwoThirteenShape && $0.1.isJudged })
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
		#expect(dOneJudgedCount >= Self.judgedSeedFloor, "\(dOneJudgedCount) of D-1's shape judged")
		#expect(rowTwoThirteenJudgedCount >= Self.judgedSeedFloor, "\(rowTwoThirteenJudgedCount) of row213-production's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { try graph(of: GraphFuzzerLoopOwnerAgainDraw.draw(seed: $0)) })
	}

	@Test
	func reFindingSeeds_areOfEachFixsShape_whenDrawn() {
		#expect(Self.dOneReFindingSeeds.map { GraphFuzzerLoopOwnerAgainDraw.draw(seed: $0).isDOneShape } + Self.rowTwoThirteenReFindingSeeds.map { GraphFuzzerLoopOwnerAgainDraw.draw(seed: $0).isRowTwoThirteenShape } == (Self.dOneReFindingSeeds + Self.rowTwoThirteenReFindingSeeds).map { _ in true })
	}

	/// With D-1's change to `declaringSites` reverted, the root's code of each of these seeds calls `Member`'s function,
	/// which it never declares, so the generated code does not compile; with the fix, it compiles and every receiver
	/// reads its nearest declaration.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindDOnesFix() async throws {
		let draws = Self.dOneReFindingSeeds.map(GraphFuzzerLoopOwnerAgainDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { try Self.graph(of: $0) })
		#expect(outcomes == draws.map { _ in .passed })
	}

	/// With row213-production's change to `nestingAsThePathKeyDoes` reverted, the `Member` that the inner `Mate` of each
	/// of these seeds builds reads the outer `Owner`'s `againValue`; with the fix, each build reads its own owner's.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindRowTwoThirteenProductionsFix() async throws {
		let draws = Self.rowTwoThirteenReFindingSeeds.map(GraphFuzzerLoopOwnerAgainDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { try Self.graph(of: $0) })
		#expect(outcomes == draws.map { _ in .passed })
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let draw = GraphFuzzerLoopOwnerAgainDraw.draw(seed: Self.rowTwoThirteenReFindingSeeds[0])
		let graph = try Self.graph(of: draw)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: graph.name,
			modules: graph.modules,
			integration: graph.integration,
			probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") },
		)])
		#expect(outcomes == [.readsOtherValues(causeLine: "S4_Root againOwner againMateBuilder renamedAgainValue: reads String \"node1.againValue\" where the draw reads a read the draw never makes")])
	}

	/// A graph with no probe is not judged, while the graphs beside it in the same batch are: one graph's missing probes
	/// never change another's outcome.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let seeds = Self.dOneReFindingSeeds + Self.rowTwoThirteenReFindingSeeds
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let graph = try Self.graph(of: GraphFuzzerLoopOwnerAgainDraw.draw(seed: seed))
			return GraphFuzzerTemplateOracle.Graph(name: graph.name, modules: graph.modules, integration: graph.integration, probePaths: seed == seeds[0] ? [] : graph.probePaths)
		})
		#expect(outcomes == [.noProbes] + seeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerTemplateOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: GraphFuzzerLoopOwnerAgainDraw.draw(seed: Self.dOneReFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: "App: App+SafeDI.swift:61:28: error: cannot convert value of type 'String' to specified type 'Int'")])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let draw = GraphFuzzerLoopOwnerAgainDraw.draw(seed: Self.dOneReFindingSeeds[0])
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: draw)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ valuing: \(draw.typePrefix)Valuing) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "App: App+SafeDI.swift:61:40: warning: use of protocol 'S0_Valuing' as a type must be written 'any S0_Valuing'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let seeds = Self.dOneReFindingSeeds + Self.rowTwoThirteenReFindingSeeds
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { try Self.graph(of: GraphFuzzerLoopOwnerAgainDraw.draw(seed: $0)) })
		#expect(outcomes == seeds.map { _ in .valuesNotJudged })
	}

	// MARK: The draw's own probes

	/// Past its limit the draw's own probes fail loudly rather than leave a receiver unjudged, as the template's do.
	@Test
	func probePaths_throw_whenTheGraphHasMorePathsThanTheLimit() {
		let draw = GraphFuzzerLoopOwnerAgainDraw.draw(seed: Self.rowTwoThirteenReFindingSeeds[0])
		#expect(throws: GraphFuzzerNearestDeclarationProbes.TooManyPathsError.self) {
			try GraphFuzzerLoopOwnerAgainDraw.probePaths(root: draw.typePrefix + "Root", propertiesByType: Self.propertiesByType(of: draw), lapLimit: 1, maximumProbeCount: 1)
		}
	}

	/// On seed 0 a `Mate` that a `Member` builds through the `againMateBuilder` it receives is built in the scope of the
	/// `Owner` that declares that builder. The draw's probes expect it to read the `againValue` above that `Owner`, the
	/// root's (`node0`), while the template's shared probes, which take the whole path as the scope, expect the `Member`'s
	/// (`node2`). Release 2.4.5's code for the graph, run on that probe, reads the root's, so the draw's probes are the
	/// ones that agree with 2.4.5.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func probePaths_expectTheDeclarationAboveTheBuildersDeclarer_whereTheSharedProbesExpectTheReceiversOwn() async throws {
		// Seed 0's draw with every wrapper plain, which is the graph release 2.4.5's code below was written for.
		let drawn = GraphFuzzerLoopOwnerAgainDraw.draw(seed: 0)
		let draw = GraphFuzzerLoopOwnerAgainDraw.Draw(seed: drawn.seed, valueSource: drawn.valueSource, ownerReceivesValue: drawn.ownerReceivesValue, isSendable: drawn.isSendable, rootReversed: drawn.rootReversed, ownerReversed: drawn.ownerReversed, memberReversed: drawn.memberReversed, mateReversed: drawn.mateReversed, loopInFeatureModule: drawn.loopInFeatureModule, integration: drawn.integration, rootOwnerWrapper: .value, memberOwnerWrapper: .instantiator, matesValueRenamed: false, loopWrapper: .instantiator, receivesOnlyIfAvailable: false, valueDeclaredOnlyIfAvailable: false, matesValueRetyped: false)
		let name = "S0_Root againOwner againMemberBuilder againMateBuilder againValue"
		let expression = "{ () -> String in let node0 = S0_Root(); let node1 = node0.againOwner; let node2 = node1.againMemberBuilder.instantiate(); let node3 = node2.againMateBuilder.instantiate(); let read = node3.againValue; return read === node2.againValue ? \"node2.againValue\" : read === node0.againValue ? \"node0.againValue\" : \"other\" }()"
		let drawsProbe = try GraphFuzzerLoopOwnerAgainDraw.probePaths(of: draw).first { $0.name == name }
		let sharedProbe = try GraphFuzzerNearestDeclarationProbes.probePaths(root: "S0_Root", propertiesByType: Self.propertiesByType(of: draw), lapLimit: 1).first { $0.name == name }
		#expect(drawsProbe == GraphFuzzerTemplateDraw.ProbePath(name: name, expression: expression, expected: "node0.againValue"))
		#expect(sharedProbe == GraphFuzzerTemplateDraw.ProbePath(name: name, expression: expression, expected: "node2.againValue"))
		let modules = GraphFuzzerLoopOwnerAgainDraw.modules(of: draw)
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let comparisons = try await DifferentialValueOracle.compare(graphs: [DifferentialValueGraph(
			name: "loop owner again seed 0, release 2.4.5",
			path: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: modules[0].swiftFileContentByFilePath, generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: modules[1].swiftFileContentByFilePath, generatedFiles: ["App.swift": Self.seedZeroRelease245AppCode]),
			]),
			probePairs: [DifferentialValueProbePair(name: name, featureExpression: expression, knownRightExpression: "\"node0.againValue\"")],
		)], filesToDelete: &filesToDelete)
		#expect(try comparisons?.map { try $0.result.get().differences.map(\.description) } == [[]])
	}

	private static func propertiesByType(of draw: GraphFuzzerLoopOwnerAgainDraw.Draw) -> [String: [GraphFuzzerNearestDeclarationProbes.Property]] {
		var propertiesByType = [String: [GraphFuzzerNearestDeclarationProbes.Property]]()
		for (type, members) in GraphFuzzerLoopOwnerAgainDraw.properties(of: draw) {
			propertiesByType[draw.typePrefix + type] = members.map(\.property)
		}
		return propertiesByType
	}

	// MARK: The fixes' own graphs

	/// D-1's smallest graph: its values compared with what release 2.4.5's generated code builds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTheValuesRelease245Builds_whenTheRootAndTheMemberEachBuildTheValue() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = Self.smallestModules(app: Self.dOneAppSource, feature: Self.dOneFeatureSource)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: Self.release245Path(app: Self.dOneAppSource, appCode: Self.dOneRelease245AppCode, feature: Self.dOneFeatureSource),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	/// D-1's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheToolOnAGraphWhoseRootAndMemberEachBuildTheValue() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules(app: Self.dOneAppSource, feature: Self.dOneFeatureSource), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.dOneFixedAppCode]])
	}

	/// D-1's smallest graph as the SwiftPM plugin runs the tool: every file each module gets, compared whole. The plugin
	/// writes no file for `Feature`, which declares no root, and `App`'s code under the plugin's file name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheToolOnAGraphWhoseRootAndMemberEachBuildTheValue() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules(app: Self.dOneAppSource, feature: Self.dOneFeatureSource), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.dOneFixedAppCode]])
	}

	/// row213-production's smallest graph: its values compared with what release 2.4.5's generated code builds.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTheValuesRelease245Builds_whenTheOwnerBuildsTheValueItsMemberReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = Self.smallestModules(app: Self.rowTwoThirteenAppSource, feature: Self.rowTwoThirteenFeatureSource)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: Self.release245Path(app: Self.rowTwoThirteenAppSource, appCode: Self.rowTwoThirteenRelease245AppCode, feature: Self.rowTwoThirteenFeatureSource),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	/// row213-production's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each
	/// module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheToolOnAGraphWhoseOwnerBuildsTheValueItsMemberReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules(app: Self.rowTwoThirteenAppSource, feature: Self.rowTwoThirteenFeatureSource), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.rowTwoThirteenFixedAppCode]])
	}

	/// row213-production's smallest graph as the SwiftPM plugin runs the tool: every file each module gets, compared
	/// whole.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheToolOnAGraphWhoseOwnerBuildsTheValueItsMemberReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules(app: Self.rowTwoThirteenAppSource, feature: Self.rowTwoThirteenFeatureSource), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.rowTwoThirteenFixedAppCode]])
	}

	// MARK: Private

	/// The draw's graph of `draw`, judged by the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func graph(of draw: GraphFuzzerLoopOwnerAgainDraw.Draw) throws -> GraphFuzzerTemplateOracle.Graph {
		try GraphFuzzerTemplateOracle.Graph(
			name: "loop owner again seed \(draw.seed)",
			modules: GraphFuzzerLoopOwnerAgainDraw.modules(of: draw),
			integration: draw.integration,
			probePaths: GraphFuzzerLoopOwnerAgainDraw.probePaths(of: draw),
		)
	}

	private static func smallestModules(app: String, feature: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	private static func release245Path(app: String, appCode: String, feature: String) -> DifferentialValuePath {
		DifferentialValuePath(modules: [
			DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": feature], generatedFiles: ["Feature.swift": release245FeatureCode]),
			DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": app], generatedFiles: ["App.swift": appCode]),
		])
	}

	/// D-1's smallest graph: the loop in `Feature`, `Root` in `App`; `Root` and `Member` each build `againValue`.
	private static let dOneFeatureSource = """
	import SafeDI

	@Instantiable
	public final class Value: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Owner: Instantiable {
	    public init(againMemberBuilder: Instantiator<Member>, againMateBuilder: Instantiator<Mate>) {
	        self.againMemberBuilder = againMemberBuilder
	        self.againMateBuilder = againMateBuilder
	    }

	    @Instantiated public let againMemberBuilder: Instantiator<Member>
	    @Instantiated public let againMateBuilder: Instantiator<Mate>
	}

	@Instantiable
	public final class Member: Instantiable {
	    public init(againMateBuilder: Instantiator<Mate>, againValue: Value, againOwnerBuilder: Instantiator<Owner>) {
	        self.againMateBuilder = againMateBuilder
	        self.againValue = againValue
	        self.againOwnerBuilder = againOwnerBuilder
	    }

	    @Received public let againMateBuilder: Instantiator<Mate>
	    @Instantiated public let againValue: Value
	    @Instantiated public let againOwnerBuilder: Instantiator<Owner>
	}

	@Instantiable
	public final class Mate: Instantiable {
	    public init(againMemberBuilder: Instantiator<Member>, againValue: Value) {
	        self.againMemberBuilder = againMemberBuilder
	        self.againValue = againValue
	    }

	    @Received public let againMemberBuilder: Instantiator<Member>
	    @Received public let againValue: Value
	}
	"""

	private static let dOneAppSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(againOwner: Owner, againValue: Value) {
	        self.againOwner = againOwner
	        self.againValue = againValue
	    }

	    @Instantiated public let againOwner: Owner
	    @Instantiated public let againValue: Value
	}
	"""

	/// row213-production's smallest graph: the loop in `Feature`, `Root` in `App`; `Owner` builds `againValue`, which
	/// `Member` and `Mate` receive.
	private static let rowTwoThirteenFeatureSource = """
	import SafeDI

	@Instantiable
	public final class Value: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Owner: Instantiable {
	    public init(againMemberBuilder: Instantiator<Member>, againMateBuilder: Instantiator<Mate>, againValue: Value) {
	        self.againMemberBuilder = againMemberBuilder
	        self.againMateBuilder = againMateBuilder
	        self.againValue = againValue
	    }

	    @Instantiated public let againMemberBuilder: Instantiator<Member>
	    @Instantiated public let againMateBuilder: Instantiator<Mate>
	    @Instantiated public let againValue: Value
	}

	@Instantiable
	public final class Member: Instantiable {
	    public init(againMateBuilder: Instantiator<Mate>, againValue: Value, againOwnerBuilder: Instantiator<Owner>) {
	        self.againMateBuilder = againMateBuilder
	        self.againValue = againValue
	        self.againOwnerBuilder = againOwnerBuilder
	    }

	    @Received public let againMateBuilder: Instantiator<Mate>
	    @Received public let againValue: Value
	    @Instantiated public let againOwnerBuilder: Instantiator<Owner>
	}

	@Instantiable
	public final class Mate: Instantiable {
	    public init(againMemberBuilder: Instantiator<Member>, againValue: Value) {
	        self.againMemberBuilder = againMemberBuilder
	        self.againValue = againValue
	    }

	    @Received public let againMemberBuilder: Instantiator<Member>
	    @Received public let againValue: Value
	}
	"""

	private static let rowTwoThirteenAppSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(againOwner: Owner) {
	        self.againOwner = againOwner
	    }

	    @Instantiated public let againOwner: Owner
	}
	"""

	/// What the fixed tool generates for `App` of D-1's graph.
	private static let dOneFixedAppCode = """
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
	        let againValue = Value()
	        func __safeDI_againOwner() -> Owner {
	            func __safeDI_againMemberBuilder(againMateBuilder: Instantiator<Mate>) -> Member {
	                let againValue = Value()
	                let againOwnerBuilder = Instantiator<Owner> {
	                    __safeDI_againOwnerBuilder(againValue: againValue)
	                }
	                return Member(againMateBuilder: againMateBuilder, againValue: againValue, againOwnerBuilder: againOwnerBuilder)
	            }
	            func __safeDI_againOwnerBuilder(againValue: Value) -> Owner {
	                let againMemberBuilder = Instantiator<Member> {
	                    __safeDI_againMemberBuilder_received(againValue: againValue)
	                }
	                let againMateBuilder = Instantiator<Mate> {
	                    __safeDI_againMateBuilder(againValue: againValue)
	                }
	                return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder)
	            }
	            func __safeDI_againMemberBuilder_received(againValue: Value) -> Member {
	                let againMateBuilder = Instantiator<Mate> {
	                    __safeDI_againMateBuilder(againValue: againValue)
	                }
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	            }
	            func __safeDI_againMateBuilder(againValue: Value) -> Mate {
	                let againMemberBuilder = Instantiator<Member> {
	                    __safeDI_againMemberBuilder_received(againValue: againValue)
	                }
	                return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	            }
	            func __safeDI_againMemberBuilder_received_() -> Member {
	                let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder_)
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	            }
	            let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received_)
	            func __safeDI_againMateBuilder_() -> Mate {
	                let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received_)
	                return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	            }
	            let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder_)
	            return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder)
	        }
	        let againOwner: Owner = __safeDI_againOwner()
	        self.init(againOwner: againOwner, againValue: againValue)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App` of D-1's graph, run per module as Bazel runs it, on
	/// 2026-12-13 with the `SafeDITool` binary published with release 2.4.5.
	private static let dOneRelease245AppCode = """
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
	        let againValue = Value()
	        func __safeDI_againOwner() -> Owner {
	            func __safeDI_againMemberBuilder(againMateBuilder: Instantiator<Mate>) -> Member {
	                let againValue = Value()
	                func __safeDI_againOwnerBuilder() -> Owner {
	                    func __safeDI_againMemberBuilder_received() -> Member {
	                        let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                        return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	                    }
	                    let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                    func __safeDI_againMateBuilder() -> Mate {
	                        let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                        return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	                    }
	                    let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                    return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder)
	                }
	                let againOwnerBuilder = Instantiator<Owner>(__safeDI_againOwnerBuilder)
	                return Member(againMateBuilder: againMateBuilder, againValue: againValue, againOwnerBuilder: againOwnerBuilder)
	            }
	            func __safeDI_againMemberBuilder_received() -> Member {
	                let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	            }
	            let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	            func __safeDI_againMateBuilder() -> Mate {
	                let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	            }
	            let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	            return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder)
	        }
	        let againOwner: Owner = __safeDI_againOwner()
	        self.init(againOwner: againOwner, againValue: againValue)
	    }
	}
	"""

	/// What the fixed tool generates for `App` of row213-production's graph.
	private static let rowTwoThirteenFixedAppCode = """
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
	        func __safeDI_againOwner() -> Owner {
	            let againValue = Value()
	            func __safeDI_againMemberBuilder(againMateBuilder: Instantiator<Mate>, againValue: Value) -> Member {
	                func __safeDI_againOwnerBuilder() -> Owner {
	                    let againValue = Value()
	                    func __safeDI_againMemberBuilder_received() -> Member {
	                        let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                        return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder, againValue: againValue)
	                    }
	                    let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                    func __safeDI_againMateBuilder() -> Mate {
	                        let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                        return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	                    }
	                    let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                    return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	                }
	                let againOwnerBuilder = Instantiator<Owner>(__safeDI_againOwnerBuilder)
	                return Member(againMateBuilder: againMateBuilder, againValue: againValue, againOwnerBuilder: againOwnerBuilder)
	            }
	            func __safeDI_againMateBuilder() -> Mate {
	                let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	            }
	            func __safeDI_againMemberBuilder_received() -> Member {
	                let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder, againValue: againValue)
	            }
	            let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	            let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	            return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	        }
	        let againOwner: Owner = __safeDI_againOwner()
	        self.init(againOwner: againOwner)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App` of row213-production's graph, run per module as Bazel
	/// runs it, on 2026-12-13 with the `SafeDITool` binary published with release 2.4.5.
	private static let rowTwoThirteenRelease245AppCode = """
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
	        func __safeDI_againOwner() -> Owner {
	            let againValue = Value()
	            func __safeDI_againMemberBuilder(againMateBuilder: Instantiator<Mate>, againValue: Value) -> Member {
	                func __safeDI_againOwnerBuilder() -> Owner {
	                    let againValue = Value()
	                    func __safeDI_againMemberBuilder_received() -> Member {
	                        let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                        return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder, againValue: againValue)
	                    }
	                    let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                    func __safeDI_againMateBuilder() -> Mate {
	                        let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                        return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	                    }
	                    let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                    return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	                }
	                let againOwnerBuilder = Instantiator<Owner>(__safeDI_againOwnerBuilder)
	                return Member(againMateBuilder: againMateBuilder, againValue: againValue, againOwnerBuilder: againOwnerBuilder)
	            }
	            func __safeDI_againMemberBuilder_received() -> Member {
	                let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder, againValue: againValue)
	            }
	            let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	            func __safeDI_againMateBuilder() -> Mate {
	                let againMemberBuilder = Instantiator<Member>(__safeDI_againMemberBuilder_received)
	                return Mate(againMemberBuilder: againMemberBuilder, againValue: againValue)
	            }
	            let againMateBuilder = Instantiator<Mate>(__safeDI_againMateBuilder)
	            return Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	        }
	        let againOwner: Owner = __safeDI_againOwner()
	        self.init(againOwner: againOwner)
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

	/// What release 2.4.5 wrote for `Feature` in the same runs, with the same binary: its imports alone, as `Feature`
	/// declares no root.
	private static let release245FeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for seed 0's `App`, run on the draw's modules per module as Bazel
	/// runs it, on 2026-12-13 (the value kit's `SafeDITool-2.4.5`): the `Mate` a `Member` builds through its received
	/// `againMateBuilder` is the outer `Owner`'s `__safeDI_againMateBuilder`, which reads the root's `againValue`.
	private static let seedZeroRelease245AppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension S0_Root {
	    public convenience init() {
	        let againValue = S0_Value()
	        func __safeDI_againOwner() -> S0_Owner {
	            func __safeDI_againMemberBuilder(againMateBuilder: Instantiator<S0_Mate>) -> S0_Member {
	                let againValue = S0_Value()
	                func __safeDI_againOwnerBuilder() -> S0_Owner {
	                    func __safeDI_againMemberBuilder_received() -> S0_Member {
	                        let againMateBuilder = Instantiator<S0_Mate>(__safeDI_againMateBuilder)
	                        return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	                    }
	                    let againMemberBuilder = Instantiator<S0_Member>(__safeDI_againMemberBuilder_received)
	                    func __safeDI_againMateBuilder() -> S0_Mate {
	                        let againMemberBuilder = Instantiator<S0_Member>(__safeDI_againMemberBuilder_received)
	                        return S0_Mate(againValue: againValue, againMemberBuilder: againMemberBuilder)
	                    }
	                    let againMateBuilder = Instantiator<S0_Mate>(__safeDI_againMateBuilder)
	                    return S0_Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	                }
	                let againOwnerBuilder = Instantiator<S0_Owner>(__safeDI_againOwnerBuilder)
	                return S0_Member(againOwnerBuilder: againOwnerBuilder, againValue: againValue, againMateBuilder: againMateBuilder)
	            }
	            func __safeDI_againMemberBuilder_received() -> S0_Member {
	                let againMateBuilder = Instantiator<S0_Mate>(__safeDI_againMateBuilder)
	                return __safeDI_againMemberBuilder(againMateBuilder: againMateBuilder)
	            }
	            let againMemberBuilder = Instantiator<S0_Member>(__safeDI_againMemberBuilder_received)
	            func __safeDI_againMateBuilder() -> S0_Mate {
	                let againMemberBuilder = Instantiator<S0_Member>(__safeDI_againMemberBuilder_received)
	                return S0_Mate(againValue: againValue, againMemberBuilder: againMemberBuilder)
	            }
	            let againMateBuilder = Instantiator<S0_Mate>(__safeDI_againMateBuilder)
	            return S0_Owner(againMemberBuilder: againMemberBuilder, againMateBuilder: againMateBuilder, againValue: againValue)
	        }
	        let againOwner: S0_Owner = __safeDI_againOwner()
	        self.init(againValue: againValue, againOwner: againOwner)
	    }
	}
	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix. The draw has none.
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]

	/// The seeds of the floor, judged in one batch.
	private static let floorSeedCount: UInt64 = 50
	/// Half of the 50 seeds; the tool accepts all 50 today.
	private static let acceptedSeedFloor = 25
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins"), overall and
	/// in each fix's shape.
	private static let judgedSeedFloor = 10
	/// The seeds whose generated code does not compile with D-1's fix reverted, and passes with it.
	private static let dOneReFindingSeeds: [UInt64] = [0, 5, 14]
	/// The seeds that read another owner's value with row213-production's fix reverted, and pass with it.
	private static let rowTwoThirteenReFindingSeeds: [UInt64] = [4, 13, 19]
}
