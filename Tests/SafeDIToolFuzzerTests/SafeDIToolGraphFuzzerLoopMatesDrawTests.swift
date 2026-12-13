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

/// The loop mates draw (`GraphFuzzerLoopMatesDraw`), from the template, judged by `GraphFuzzerTemplateOracle`.
///
/// The template's tests not copied, each with its reason:
/// - `outcomes_pass_whenALeafIsBuiltBeneathTwoParents`: the template's hand-written cell for a second parent. Here
///   `Screen`, `Panel` and `Badge` are reached under two or three parents in every graph, and every path is probed, so
///   the draw judges it.
/// - `outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration` and
///   `outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`: the template's cells for the spelling
///   of a received type; the draw argues spelling and draws required and only-if-available receives
///   (`GraphFuzzerLoopMatesDraw`), and those tests stay in the template's suite.
/// - `outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget` and the draw's own probes' comparison with the
///   shared ones: the draw uses `GraphFuzzerLoopOwnerAgainDraw`'s probes, whose difference from the shared ones and
///   agreement with 2.4.5 that draw's suite shows.
struct SafeDIToolGraphFuzzerLoopMatesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() throws {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLoopMatesDraw.draw(seed: seed)
			let second = GraphFuzzerLoopMatesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLoopMatesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLoopMatesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(try GraphFuzzerLoopMatesDraw.probePaths(of: first) == GraphFuzzerLoopMatesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopMatesDraw.draw(seed:))
		for isSendable in [false, true] {
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.isSendable == isSendable && $0.loopInFeatureModule == loopInFeatureModule }, "fix shape, sendable \(isSendable) feature module \(loopInFeatureModule)")
			}
		}
		for reversed in [false, true] {
			#expect(draws.contains { $0.rootReversed == reversed })
			#expect(draws.contains { $0.screenReversed == reversed })
			#expect(draws.contains { $0.childReversed == reversed })
			#expect(draws.contains { $0.panelReversed == reversed })
			#expect(draws.contains { $0.rowReversed == reversed })
		}
		for integration in MultiModuleIntegration.allCases {
			// Each position across the boundary under each integration, and the fix's shape under each.
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.integration == integration && $0.loopInFeatureModule == loopInFeatureModule }, "integration \(integration) feature module \(loopInFeatureModule)")
			}
		}
		// The loop's builders plain or erased, and `Panel`'s `Row` by value and in each builder and lazy wrapper, in the
		// `Sendable` half and the other, each in the fix's shape.
		for wrapper in [GraphFuzzerTemplateDraw.Wrapper.instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator] {
			#expect(draws.contains { $0.isTheFixShape && $0.loopWrapper == wrapper }, "loop wrapper \(wrapper)")
		}
		for wrapper in GraphFuzzerTemplateDraw.Wrapper.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.panelRowWrapper == wrapper }, "row wrapper \(wrapper)")
		}
		// A second reader of `panelBuilder` beneath `Screen` or none, and the fix's neighbours, where `Row` receives its
		// `badge` or its `panelBuilder` from above.
		for childReceivesPanelBuilder in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.childReceivesPanelBuilder == childReceivesPanelBuilder }, "child receives panel builder \(childReceivesPanelBuilder)")
		}
		// `badge` declared required or only if available, and received required or only if available, each pair in the
		// fix's judged shape.
		for badgeDeclaredOnlyIfAvailable in [false, true] {
			for receivesBadgeOnlyIfAvailable in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && !$0.isSendable && $0.badgeDeclaredOnlyIfAvailable == badgeDeclaredOnlyIfAvailable && $0.receivesBadgeOnlyIfAvailable == receivesBadgeOnlyIfAvailable }, "badge declared only if available \(badgeDeclaredOnlyIfAvailable), received only if available \(receivesBadgeOnlyIfAvailable)")
			}
		}
		// The loop's top in `Root`, in a seam, and in a seam whose hole `Root` fills, each in the fix's judged shape.
		for top in GraphFuzzerLoopMatesDraw.Top.allCases {
			#expect(draws.contains { $0.isTheFixShape && !$0.isSendable && $0.top == top }, "top \(top)")
		}
		// The seam in the feature module, called across the boundary, in the fix's judged shape. The floor draws it under
		// the SwiftPM plugin; the stream draws it under `.moduleInfo` too, which the fill's seam covers in the floor.
		#expect(draws.contains { $0.isTheFixShape && !$0.isSendable && $0.top == .seam && $0.loopInFeatureModule })
		#expect(draws.contains { !$0.rowBuildsOwnBadge })
		#expect(draws.contains { !$0.rowBuildsOwnPanelBuilder })
	}

	@Test
	func draw_drawsTheFixsShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopMatesDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: seed)))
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

	/// A draw whose oracle judges nothing fails here, and so does one that judges too few graphs of the fix's shape. It
	/// reads the same batch as the test above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		try #require(outcomes.count == Int(Self.floorSeedCount))
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLoopMatesDraw.draw(seed:))
		let judgedCount = outcomes.count(where: \.isJudged)
		let fixShapeJudgedCount = zip(draws, outcomes).count(where: { $0.0.isTheFixShape && $0.1.isJudged })
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
		#expect(fixShapeJudgedCount >= Self.judgedSeedFloor, "\(fixShapeJudgedCount) of the fix's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { try graph(of: GraphFuzzerLoopMatesDraw.draw(seed: $0)) })
	}

	@Test
	func reFindingSeeds_areOfTheFixsShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLoopMatesDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// With the fix's change to `nestingAsThePathKeyDoes` reverted, the `Screen` that `Row`'s `screenBuilder` builds in each
	/// of these seeds reads the `Panel` and `Badge` of the loop's top (`Root`, the seam `Host` or the fill's `Dashboard`);
	/// with the fix, it reads `Row`'s.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let draws = Self.reFindingSeeds.map(GraphFuzzerLoopMatesDraw.draw(seed:))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: draws.map { try Self.graph(of: $0) })
		#expect(outcomes == draws.map { _ in .passed })
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let graph = try Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: Self.reFindingSeeds[0]))
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: graph.name,
			modules: graph.modules,
			integration: graph.integration,
			probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") },
		)])
		#expect(outcomes == [.readsOtherValues(causeLine: #"S2_Root screenBuilder badge: reads String "node0.badge" where the draw reads a read the draw never makes"#)])
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: Self.reFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: "Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'")])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on. The
	/// draw declares no protocol, so the edit declares the one it spells without `any`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: Self.reFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprotocol DrawsAWarningOnPurpose {}\nfunc drawsAWarningOnPurpose(_ drawing: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:12:40: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// A graph with no probe is not judged, while the graphs beside it in the same batch are: one graph's missing probes
	/// never change another's outcome.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let seeds = Self.reFindingSeeds
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: seeds.map { seed in
			let graph = try Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: seed))
			return GraphFuzzerTemplateOracle.Graph(name: graph.name, modules: graph.modules, integration: graph.integration, probePaths: seed == seeds[0] ? [] : graph.probePaths)
		})
		#expect(outcomes == [.noProbes] + seeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerTemplateOracle.Outcome.noProbes.isJudged)
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { try Self.graph(of: GraphFuzzerLoopMatesDraw.draw(seed: $0)) })
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	/// Past its limit the draw's probes fail loudly rather than leave a receiver unjudged, as the template's do.
	@Test
	func probePaths_throw_whenTheGraphHasMorePathsThanTheLimit() {
		let draw = GraphFuzzerLoopMatesDraw.draw(seed: Self.reFindingSeeds[0])
		var propertiesByType = [String: [GraphFuzzerNearestDeclarationProbes.Property]]()
		for (type, members) in GraphFuzzerLoopMatesDraw.properties(of: draw) {
			propertiesByType[draw.typePrefix + type] = members.map(\.property)
		}
		#expect(throws: GraphFuzzerNearestDeclarationProbes.TooManyPathsError.self) {
			try GraphFuzzerLoopOwnerAgainDraw.probePaths(root: draw.typePrefix + "Root", propertiesByType: propertiesByType, lapLimit: 1, maximumProbeCount: 1)
		}
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph (seed 4's shape with required receives and no prefix): the loop in `App`, `Badge` in
	/// `Feature`; `Row` builds its own `badge` and its own `panelBuilder`. Its values compared with what release 2.4.5's
	/// generated code builds: the `Screen` that `Row`'s `screenBuilder` builds, and the `Panel` that `Screen` receives, read
	/// `Row`'s `badge`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTheValuesRelease245Builds_whenALoopMateBuildsTheValuesItsLoopReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: Self.smallestModules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(#"{ () -> String in let row = Root().panelBuilder.instantiate().rowBuilder.instantiate(); let screen = row.screenBuilder.instantiate(); return "\(screen.badge === row.badge) \(screen.panelBuilder.instantiate().badge === row.badge)" }()"#),
			],
			filesToDelete: &filesToDelete,
		)
	}

	/// The fix's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheToolOnAGraphWhoseLoopMateBuildsTheValuesItsLoopReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.fixedAppCode]])
	}

	/// The same graph as the SwiftPM plugin runs the tool: every file each module gets, compared whole. The plugin writes
	/// no file for `Feature`, which declares no root, and `App`'s code under the plugin's file name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheToolOnAGraphWhoseLoopMateBuildsTheValuesItsLoopReceives() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.fixedAppCode]])
	}

	// MARK: Private

	/// The draw's graph of `draw`, judged by the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func graph(of draw: GraphFuzzerLoopMatesDraw.Draw) throws -> GraphFuzzerTemplateOracle.Graph {
		try GraphFuzzerTemplateOracle.Graph(
			name: "loop mates seed \(draw.seed)",
			modules: GraphFuzzerLoopMatesDraw.modules(of: draw),
			integration: draw.integration,
			probePaths: GraphFuzzerLoopMatesDraw.probePaths(of: draw),
		)
	}

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix. All but seed 42 are the fix's
	/// shape with its types `Sendable`: the line refuses the production root tree, the seam's own tree or the fill's
	/// tree, with the fix and without it, where release 2.4.5 generates it (`GraphFuzzerFindings.md`, the loop mates'
	/// `Sendable` row). Seed 42 is a plain fill outside the fix's shape, refused the same way (the loop mates' fill row).
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [
		1: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S1_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		9: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S9_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		13: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S13_Host`: seam own root tree (not laid out). Please file an issue with this graph."),
		17: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S17_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
		18: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S18_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
		23: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S23_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		26: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S26_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		28: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S28_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		36: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S36_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		40: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S40_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		41: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S41_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		42: .rejected(causeLine: "App.swift:17:1: error: SafeDI cannot yet generate code for `S42_Root`: seam-world root tree (kind notLaidOut). Please file an issue with this graph."),
		43: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S43_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		44: .rejected(causeLine: "App.swift:57:1: error: SafeDI cannot yet generate code for `S44_Host`: seam own root tree (not laid out). Please file an issue with this graph."),
		46: .rejected(causeLine: "App.swift:55:1: error: SafeDI cannot yet generate code for `S46_Host`: seam own root tree (not laid out). Please file an issue with this graph."),
	]

	/// The seeds of the floor, judged in one batch.
	private static let floorSeedCount: UInt64 = 50
	/// Half of the 50 seeds; 35 are accepted today (the 15 known issues are the rest).
	private static let acceptedSeedFloor = 25
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins"), overall and
	/// in the fix's shape.
	private static let judgedSeedFloor = 10
	/// The seeds whose `Row`'s `Screen` reads the top's `Panel` and `Badge` with the fix reverted, and pass with it.
	private static let reFindingSeeds: [UInt64] = [2, 3, 4, 5, 6, 7, 10, 11, 12, 14]

	// MARK: The fix's own graph's text

	private static let smallestModules = [
		ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": featureSource]),
		ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": appSource], dependencies: ["Feature"]),
	]

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class Badge: Instantiable {
	    public init() {
	    }

	}

	"""

	private static let appSource = """
	import Feature
	import SafeDI


	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }

	    @Received public let panelBuilder: Instantiator<Panel>
	    @Received public let badge: Badge
	    @Instantiated public let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, badge: Badge) {
	        self.screenBuilder = screenBuilder
	        self.badge = badge
	    }

	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let badge: Badge
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, rowBuilder: Instantiator<Row>, badge: Badge) {
	        self.screenBuilder = screenBuilder
	        self.rowBuilder = rowBuilder
	        self.badge = badge
	    }

	    @Received public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let rowBuilder: Instantiator<Row>
	    @Received public let badge: Badge
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(badge: Badge, screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let badge: Badge
	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, badge: Badge, panelBuilder: Instantiator<Panel>) {
	        self.screenBuilder = screenBuilder
	        self.badge = badge
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let badge: Badge
	    @Instantiated public let panelBuilder: Instantiator<Panel>
	}

	"""

	/// What the fixed tool writes for `Feature`, which declares no root.
	private static let fixedFeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What the fixed tool writes for `App`.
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
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let badge = Badge()
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(badge: badge)
	            }
	            return Child(screenBuilder: screenBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(screenBuilder: screenBuilder, badge: badge)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `Feature`, run per module as Bazel runs it.
	private static let release245FeatureCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run per module as Bazel runs it.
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
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            func __safeDI_childBuilder() -> Child {
	                let badge = Badge()
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                return Child(screenBuilder: screenBuilder, badge: badge)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(screenBuilder: screenBuilder, badge: badge)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""
}
