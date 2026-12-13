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

/// The lazy cycle alias draw (`GraphFuzzerLazyCycleAliasInSendableBuilderDraw`), judged by
/// `GraphFuzzerLazyCycleAliasInSendableBuilderOracle`.
struct SafeDIToolGraphFuzzerLazyCycleAliasInSendableBuilderDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed: seed)
			let second = GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLazyCycleAliasInSendableBuilderDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of: first) == GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))
		for rowBuilder in GraphFuzzerLazyCycleAliasInSendableBuilderDraw.RowBuilder.allCases {
			for screenHold in GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ScreenHold.allCases {
				#expect(draws.contains { $0.rowBuilder == rowBuilder && $0.screenHold == screenHold }, "builder \(rowBuilder) screen \(screenHold)")
			}
		}
		// Each order of the root's and the row's properties, in the fix's shape.
		for rootDeclaresScreenFirst in [false, true] {
			#expect(draws.contains { $0.rootDeclaresScreenFirst == rootDeclaresScreenFirst && $0.isTheFixShape }, "root declares the screen first: \(rootDeclaresScreenFirst)")
		}
		for rowDeclaresReadFirst in [false, true] {
			#expect(draws.contains { $0.rowDeclaresReadFirst == rowDeclaresReadFirst && $0.isTheFixShape }, "row declares its read first: \(rowDeclaresReadFirst)")
		}
		// Mocks of the fix's shape, read through a renamed alias, so that a probe judges them, internal and public.
		#expect(draws.contains { $0.generatesMocks && !$0.mocksArePublic && $0.isTheFixShape })
		#expect(draws.contains { $0.generatesMocks && $0.mocksArePublic && $0.isTheFixShape })
		for screenBuiltBeneathReceiver in [false, true] {
			#expect(draws.contains { $0.screenBuiltBeneathReceiver == screenBuiltBeneathReceiver && $0.isTheFixShape }, "screen built beneath a receiver: \(screenBuiltBeneathReceiver)")
		}
		for secondHolder in GraphFuzzerLazyCycleAliasInSendableBuilderDraw.SecondHolder.allCases {
			#expect(draws.contains { $0.secondHolder == secondHolder }, "second holder \(secondHolder)")
		}
		#expect(draws.contains { !$0.generatesMocks && $0.isTheFixShape })
		for readSpelling in GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ReadSpelling.allCases {
			#expect(draws.contains { $0.readSpelling == readSpelling && $0.isTheFixShape }, "read spelled \(readSpelling)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration && $0.isTheFixShape }, "integration \(integration)")
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.isAccepted(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	/// Judges every seed of the floor, in one batch of the comparator: none fails, apart from the graphs where an actor would
	/// be sent the root's wrapper, which `outcomes_reject_whenAnActorWouldBeSentTheRootsWrapper_inTheFloorsSeeds` judges.
	/// This replaces the template’s `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`: the draw has no known issue, since the one shape whose fix is still open (mocks beside a plain builder) is left out under “Cells not drawn”.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		#expect(outcomes.count == Int(Self.floorSeedCount))
		for (draw, outcome) in zip((UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)), outcomes) where !draw.secondHolder.sendsWrapperToActor {
			#expect(outcome == .passed, "Seed \(draw.seed) fails: \(outcome)")
		}
	}

	/// Where the depot that holds a screen is an actor, or a hub holds the store again, the closure that builds the screen
	/// reads the root's wrapper's instance and would be sent to an actor's initializer: the tool refuses the graph with the
	/// line's refusal, as 2.4.5 and 2.4.6 refuse the depot (2.4.5's code for the hub does not compile), where the code it
	/// generated without this refusal did not compile ("sending 'lazyAliasDepotScreen' risks causing data races").
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_reject_whenAnActorWouldBeSentTheRootsWrapper_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))
		#expect(draws.map(\.seed).filter { draws[Int($0)].secondHolder.sendsWrapperToActor } == Self.actorSentWrapperSeeds)
		for seed in Self.actorSentWrapperSeeds {
			let outcome = outcomes[Int(seed)]
			let causeLine = if case let .rejected(causeLine) = outcome {
				causeLine
			} else {
				""
			}
			#expect(causeLine.contains("cannot be received inside a `@Sendable` function"), "Seed \(seed) is not refused as the line refuses it: \(outcome)")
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
		try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted, the tool refuses each of these graphs: "@Received property `lazyAliasStore:
		// LazilyInstantiated<LazyAliasStore>?` cannot be received inside a `@Sendable` function", naming the row's renamed
		// read. With the fix, the screen's function takes the store's instance, and each row reads the store the root built.
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))) { draw in
			GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of: draw).map { GraphFuzzerLazyCycleAliasInSendableBuilderDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: [GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ error: Error) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:11:38: warning: use of protocol 'Error' as a type must be written 'any Error'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph: its values compared with what release 2.4.5's generated code builds. The row, built in
	/// the screen's `Sendable` builder, reads the store the root built, which the screen's function takes as an instance
	/// (`lazyAliasStore.instance`), where the line read the wrapper inside the builder and refused the graph.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_handsRowTheStoreRootBuilt_whenLazyCycleWrapperIsReadRenamedInsideSendableBuilder() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [DifferentialValueProbe("LazyAliasRoot()")],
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
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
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
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.fixedAppCode]])
	}

	// MARK: Cells the draw leaves out

	/// A read spelled as a type that cannot hold the `LazyAliasStore` it is `ofType:` (a generic type, a closure, a
	/// `@Sendable` closure, a tuple) is the user's error: the generated code does not compile, with the error release
	/// 2.4.5's code draws for each (run per module on these fixtures), so the draw spells the read only as types that hold
	/// the store.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_doNotCompile_whenTheRowSpellsItsReadAsATypeThatCannotHoldTheStore() async throws {
		// Each spelling, with the column of the generated assignment the compiler names.
		let spellingsAndColumns = [
			("LazyAliasBox<LazyAliasStore>?", 70),
			("(() -> LazyAliasStore)?", 64),
			("(@Sendable () -> LazyAliasStore)?", 74),
			("(LazyAliasStore, LazyAliasStore)?", 74),
		]
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: spellingsAndColumns.map { spelling, _ in
			GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Graph(
				name: "row reads \(spelling)",
				modules: Self.cellModules(appSource: Self.appSource(read: "@Received(fulfilledByDependencyNamed: \"lazyAliasStore\", ofType: LazyAliasStore.self, onlyIfAvailable: true) public let lazyAliasStoreAlias: \(spelling)", rowBuilder: "SendableInstantiator<LazyAliasRow>")),
				probePaths: [],
			)
		})
		#expect(outcomes == spellingsAndColumns.map { spelling, column in
			.generatedCodeDoesNotCompile(causeLine: "App: App.swift:30:\(column): error: cannot assign value of type 'LazyAliasStore?' to type '\(spelling)'")
		})
	}

	/// The renamed read required rather than only if available is rejected, with the error release 2.4.5's tool reports:
	/// the store's own path builds the row while the store is being built.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_reject_whenTheRowRequiresTheStoreItIsBuiltBeneath() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: [GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Graph(
			name: "row requires the store",
			modules: Self.cellModules(appSource: Self.appSource(read: "@Received(fulfilledByDependencyNamed: \"lazyAliasStore\", ofType: LazyAliasStore.self) public let lazyAliasStoreAlias: LazyAliasStore", rowBuilder: "SendableInstantiator<LazyAliasRow>")),
			probePaths: [],
		)])
		#expect(outcomes == [.rejected(causeLine: "App.swift:45:5: error: Dependency cycle: `LazyAliasStore` -> `LazyAliasScreen` -> `SendableInstantiator<LazyAliasRow>` -> `LazyAliasStore`. `LazyAliasRow` receives `lazyAliasStoreAlias: LazyAliasStore`, which is still being built when `LazyAliasRow` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.")])
	}

	/// The wrapper read under its own label inside the `Sendable` builder is rejected, as release 2.4.5's tool rejects it:
	/// a `LazilyInstantiated` is not `Sendable`, so no `@Sendable` function may receive it. The line's message names the
	/// screen's function built again in a `@Sendable` function, and the cell's declaration beside the root's, where 2.4.5's
	/// named the row's builder and the root's declaration alone; the line's own wording, not this fix's.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_reject_whenTheRowReadsTheWrapperInsideTheSendableBuilder() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: [GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Graph(
			name: "row reads the wrapper in a Sendable builder",
			modules: Self.cellModules(appSource: Self.appSource(read: "@Received(onlyIfAvailable: true) public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>?", rowBuilder: "SendableInstantiator<LazyAliasRow>")),
			probePaths: [],
		)])
		#expect(outcomes == [.rejected(causeLine: "App.swift:45:5: error: @Received property `lazyAliasStore: LazilyInstantiated<LazyAliasStore>?` cannot be received inside a `@Sendable` function in chain: LazyAliasRoot -> LazyAliasScreen -> LazyAliasRow. SafeDI builds `lazyAliasScreen: LazyAliasScreen` on `LazyAliasRoot` in a `@Sendable` function (a `@Sendable` builder function in the tree of `LazyAliasScreen` builds it again), which cannot capture `lazyAliasStore: LazilyInstantiated<LazyAliasStore>` on `LazyAliasRoot`, because `LazilyInstantiated<LazyAliasStore>` is not `Sendable`. Declare `lazyAliasStore` on `LazyAliasRoot` and `LazyAliasCell`, and this property, as `SendableLazilyInstantiated<LazyAliasStore>` to fix. A `SendableLazilyInstantiated` requires its instance type, `LazyAliasStore`, to be `Sendable`.")])
	}

	/// The wrapper read under its own label in a plain builder does not compile, as release 2.4.5's code does not: the
	/// row, an actor, takes a wrapper that is not `Sendable`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_doNotCompile_whenTheRowReadsTheWrapperInsideAPlainBuilder() async throws {
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: [GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Graph(
			name: "row reads the wrapper in a plain builder",
			modules: Self.cellModules(appSource: Self.appSource(read: "@Received(onlyIfAvailable: true) public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>?", rowBuilder: "Instantiator<LazyAliasRow>")),
			probePaths: [],
		)])
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: "App: App.swift:28:20: error: sending 'lazyAliasStore' risks causing data races [#SendingRisksDataRace]")])
	}

	private static func cellModules(appSource: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": featureSource]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": appSource], dependencies: ["Feature"]),
		]
	}

	/// The smallest graph's `App`, with the row's read and the screen's builder of the row given.
	private static func appSource(read: String, rowBuilder: String) -> String {
		let readParameter = read.components(separatedBy: " public let ")[1]
		let readLabel = readParameter.components(separatedBy: ":")[0]
		return """
		import Feature
		import SafeDI

		public struct LazyAliasBox<Wrapped>: Sendable {}

		@Instantiable(isRoot: true)
		public final class LazyAliasRoot: Instantiable {
		    public init(lazyAliasScreen: LazyAliasScreen, lazyAliasStore: LazilyInstantiated<LazyAliasStore>) {
		        self.lazyAliasScreen = lazyAliasScreen
		        self.lazyAliasStore = lazyAliasStore
		    }

		    @Instantiated public let lazyAliasScreen: LazyAliasScreen
		    @Instantiated public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>
		}

		@Instantiable
		public final class LazyAliasScreen: Instantiable {
		    public init(lazyAliasRowBuilder: \(rowBuilder)) {
		        self.lazyAliasRowBuilder = lazyAliasRowBuilder
		    }

		    @Instantiated public let lazyAliasRowBuilder: \(rowBuilder)
		}

		@Instantiable
		public actor LazyAliasStore: Instantiable {
		    public init(lazyAliasScreen: LazilyInstantiated<LazyAliasScreen>) {
		        self.lazyAliasScreen = lazyAliasScreen
		    }

		    @Instantiated public let lazyAliasScreen: LazilyInstantiated<LazyAliasScreen>
		}

		@Instantiable
		public actor LazyAliasRow: Instantiable {
		    public init(lazyAliasCell: LazyAliasCell, lazyAliasNote: LazyAliasNote, \(readParameter)) {
		        self.lazyAliasCell = lazyAliasCell
		        self.lazyAliasNote = lazyAliasNote
		        self.\(readLabel) = \(readLabel)
		    }

		    @Instantiated public let lazyAliasCell: LazyAliasCell
		    @Instantiated public let lazyAliasNote: LazyAliasNote
		    \(read)
		}

		@Instantiable
		public final class LazyAliasCell: Instantiable {
		    public init(lazyAliasStore: LazilyInstantiated<LazyAliasStore>) {
		        self.lazyAliasStore = lazyAliasStore
		    }

		    @Instantiated public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>
		}
		"""
	}

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class LazyAliasNote: Instantiable, Sendable {
	    public init() {}
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class LazyAliasRoot: Instantiable {
	    public init(lazyAliasScreen: LazyAliasScreen, lazyAliasStore: LazilyInstantiated<LazyAliasStore>) {
	        self.lazyAliasScreen = lazyAliasScreen
	        self.lazyAliasStore = lazyAliasStore
	    }

	    @Instantiated public let lazyAliasScreen: LazyAliasScreen
	    @Instantiated public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>
	}

	@Instantiable
	public final class LazyAliasScreen: Instantiable {
	    public init(lazyAliasRowBuilder: SendableInstantiator<LazyAliasRow>) {
	        self.lazyAliasRowBuilder = lazyAliasRowBuilder
	    }

	    @Instantiated public let lazyAliasRowBuilder: SendableInstantiator<LazyAliasRow>
	}

	@Instantiable
	public actor LazyAliasStore: Instantiable {
	    public init(lazyAliasScreen: LazilyInstantiated<LazyAliasScreen>) {
	        self.lazyAliasScreen = lazyAliasScreen
	    }

	    @Instantiated public let lazyAliasScreen: LazilyInstantiated<LazyAliasScreen>
	}

	@Instantiable
	public actor LazyAliasRow: Instantiable {
	    public init(lazyAliasCell: LazyAliasCell, lazyAliasNote: LazyAliasNote, lazyAliasStoreAlias: LazyAliasStore?) {
	        self.lazyAliasCell = lazyAliasCell
	        self.lazyAliasNote = lazyAliasNote
	        self.lazyAliasStoreAlias = lazyAliasStoreAlias
	    }

	    @Instantiated public let lazyAliasCell: LazyAliasCell
	    @Instantiated public let lazyAliasNote: LazyAliasNote
	    @Received(fulfilledByDependencyNamed: "lazyAliasStore", ofType: LazyAliasStore.self, onlyIfAvailable: true) public let lazyAliasStoreAlias: LazyAliasStore?
	}

	@Instantiable
	public final class LazyAliasCell: Instantiable {
	    public init(lazyAliasStore: LazilyInstantiated<LazyAliasStore>) {
	        self.lazyAliasStore = lazyAliasStore
	    }

	    @Instantiated public let lazyAliasStore: LazilyInstantiated<LazyAliasStore>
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

	extension LazyAliasRoot {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_lazyAliasStore() -> LazyAliasStore {
	            let lazyAliasScreen = LazilyInstantiated<LazyAliasScreen> {
	                __safeDI_lazyAliasScreen(lazyAliasStore: nil)
	            }
	            return LazyAliasStore(lazyAliasScreen: lazyAliasScreen)
	        }
	        @Sendable nonisolated func __safeDI_lazyAliasScreen(lazyAliasStore: LazyAliasStore?) -> LazyAliasScreen {
	            let lazyAliasRowBuilder = SendableInstantiator<LazyAliasRow> {
	                __safeDI_lazyAliasRowBuilder(lazyAliasStore: lazyAliasStore)
	            }
	            return LazyAliasScreen(lazyAliasRowBuilder: lazyAliasRowBuilder)
	        }
	        @Sendable nonisolated func __safeDI_lazyAliasRowBuilder(lazyAliasStore: LazyAliasStore?) -> LazyAliasRow {
	            let lazyAliasCell: LazyAliasCell = __safeDI_lazyAliasCell()
	            let lazyAliasNote = LazyAliasNote()
	            let lazyAliasStoreAlias: LazyAliasStore? = lazyAliasStore // Declared as LazyAliasRow.lazyAliasStoreAlias
	            return LazyAliasRow(lazyAliasCell: lazyAliasCell, lazyAliasNote: lazyAliasNote, lazyAliasStoreAlias: lazyAliasStoreAlias)
	        }
	        @Sendable nonisolated func __safeDI_lazyAliasCell() -> LazyAliasCell {
	            let lazyAliasStore = LazilyInstantiated<LazyAliasStore>(__safeDI_lazyAliasStore)
	            return LazyAliasCell(lazyAliasStore: lazyAliasStore)
	        }
	        let lazyAliasStore = LazilyInstantiated<LazyAliasStore>(__safeDI_lazyAliasStore)
	        func __safeDI_lazyAliasScreen_(lazyAliasStore: LazyAliasStore?) -> LazyAliasScreen {
	            let lazyAliasRowBuilder = SendableInstantiator<LazyAliasRow> {
	                __safeDI_lazyAliasRowBuilder(lazyAliasStore: lazyAliasStore)
	            }
	            return LazyAliasScreen(lazyAliasRowBuilder: lazyAliasRowBuilder)
	        }
	        let lazyAliasScreen: LazyAliasScreen = __safeDI_lazyAliasScreen_(lazyAliasStore: lazyAliasStore.instance)
	        self.init(lazyAliasScreen: lazyAliasScreen, lazyAliasStore: lazyAliasStore)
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
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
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

	extension LazyAliasRoot {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_lazyAliasStore() -> LazyAliasStore {
	            func __safeDI_lazyAliasScreen() -> LazyAliasScreen {
	                @Sendable nonisolated func __safeDI_lazyAliasRowBuilder() -> LazyAliasRow {
	                    func __safeDI_lazyAliasCell() -> LazyAliasCell {
	                        let lazyAliasStore = LazilyInstantiated<LazyAliasStore>(__safeDI_lazyAliasStore)
	                        return LazyAliasCell(lazyAliasStore: lazyAliasStore)
	                    }
	                    let lazyAliasCell: LazyAliasCell = __safeDI_lazyAliasCell()
	                    let lazyAliasNote = LazyAliasNote()
	                    let lazyAliasStoreAlias: LazyAliasStore? = nil // Declared as LazyAliasRow.lazyAliasStoreAlias
	                    return LazyAliasRow(lazyAliasCell: lazyAliasCell, lazyAliasNote: lazyAliasNote, lazyAliasStoreAlias: lazyAliasStoreAlias)
	                }
	                let lazyAliasRowBuilder = SendableInstantiator<LazyAliasRow>(__safeDI_lazyAliasRowBuilder)
	                return LazyAliasScreen(lazyAliasRowBuilder: lazyAliasRowBuilder)
	            }
	            let lazyAliasScreen = LazilyInstantiated<LazyAliasScreen>(__safeDI_lazyAliasScreen)
	            return LazyAliasStore(lazyAliasScreen: lazyAliasScreen)
	        }
	        let lazyAliasStore = LazilyInstantiated<LazyAliasStore>(__safeDI_lazyAliasStore)
	        @Sendable nonisolated func __safeDI_lazyAliasScreen(lazyAliasStore: LazyAliasStore?) -> LazyAliasScreen {
	            @Sendable nonisolated func __safeDI_lazyAliasRowBuilder() -> LazyAliasRow {
	                func __safeDI_lazyAliasCell() -> LazyAliasCell {
	                    func __safeDI_lazyAliasStore() -> LazyAliasStore {
	                        let lazyAliasScreen = LazilyInstantiated<LazyAliasScreen> {
	                            __safeDI_lazyAliasScreen(lazyAliasStore: nil)
	                        }
	                        return LazyAliasStore(lazyAliasScreen: lazyAliasScreen)
	                    }
	                    let lazyAliasStore = LazilyInstantiated<LazyAliasStore>(__safeDI_lazyAliasStore)
	                    return LazyAliasCell(lazyAliasStore: lazyAliasStore)
	                }
	                let lazyAliasCell: LazyAliasCell = __safeDI_lazyAliasCell()
	                let lazyAliasNote = LazyAliasNote()
	                let lazyAliasStoreAlias: LazyAliasStore? = lazyAliasStore // Declared as LazyAliasRow.lazyAliasStoreAlias
	                return LazyAliasRow(lazyAliasCell: lazyAliasCell, lazyAliasNote: lazyAliasNote, lazyAliasStoreAlias: lazyAliasStoreAlias)
	            }
	            let lazyAliasRowBuilder = SendableInstantiator<LazyAliasRow>(__safeDI_lazyAliasRowBuilder)
	            return LazyAliasScreen(lazyAliasRowBuilder: lazyAliasRowBuilder)
	        }
	        let lazyAliasScreen: LazyAliasScreen = __safeDI_lazyAliasScreen(lazyAliasStore: lazyAliasStore.instance)
	        self.init(lazyAliasScreen: lazyAliasScreen, lazyAliasStore: lazyAliasStore)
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

	// MARK: Private

	/// Enough seeds that the fix's shape is drawn at least `judgedSeedFloor` times (22 times today).
	private static let floorSeedCount: UInt64 = 80
	/// Half of the 49 the tool accepts today (every seed but the 31 of `actorSentWrapperSeeds`).
	private static let acceptedSeedFloor = 24
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// Ten of the 22 seeds of the floor that fail with the fix reverted and pass with it
	/// (`outcomes_pass_forTheSeedsThatReFindTheFix`): both builders, both holds of the screen, every spelling of the read,
	/// internal and public mocks, the class depot, the screen built beneath a receiver of the wrapper, and both
	/// integrations. The first is run as Bazel runs it, so that the firing tests edit the one file it generates for `App`.
	private static let reFindingSeeds: [UInt64] = [8, 6, 12, 19, 20, 24, 38, 53, 56, 65]
	/// The floor's seeds whose actor would be sent the root's wrapper (`SecondHolder.sendsWrapperToActor`): with the
	/// refusal reverted, the tool generates code for each that does not compile ("sending 'lazyAliasDepotScreen' risks
	/// causing data races", or the store's screen in its place).
	private static let actorSentWrapperSeeds: [UInt64] = [4, 9, 10, 11, 13, 14, 17, 18, 23, 26, 28, 29, 31, 32, 34, 35, 37, 39, 45, 50, 52, 55, 57, 61, 63, 64, 71, 73, 74, 75, 78]
}
