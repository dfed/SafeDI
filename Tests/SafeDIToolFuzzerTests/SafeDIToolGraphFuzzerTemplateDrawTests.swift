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

/// The template draw (`GraphFuzzerTemplateDraw`), judged by `GraphFuzzerTemplateOracle`.
// TEMPLATE: Rename with the support file. Fill `knownIssues`, `reFindingSeeds` and the floors from the first run, and
// the shape checks from your draw's fields; keep every test.
struct SafeDIToolGraphFuzzerTemplateDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerTemplateDraw.draw(seed: seed)
			let second = GraphFuzzerTemplateDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerTemplateDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerTemplateDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerTemplateDraw.probePaths(of: first) == GraphFuzzerTemplateDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	// TEMPLATE: One expectation per value of each field, and one per pairing your fix's reasoning names.
	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTemplateDraw.draw(seed:))
		for wrapper in GraphFuzzerTemplateDraw.Wrapper.allCases {
			for receiveKind in GraphFuzzerTemplateDraw.ReceiveKind.allCases {
				#expect(draws.contains { $0.screenLeafWrapper == wrapper && $0.receiveKind == receiveKind }, "wrapper \(wrapper) receive \(receiveKind)")
			}
		}
		for receiveKind in GraphFuzzerTemplateDraw.ReceiveKind.allCases {
			for receiveRenamed in [false, true] {
				#expect(draws.contains { $0.receiveKind == receiveKind && $0.receiveRenamed == receiveRenamed }, "receive \(receiveKind) renamed \(receiveRenamed)")
			}
		}
		for rootScreenWrapper in GraphFuzzerTemplateDraw.Wrapper.allCases {
			#expect(draws.contains { $0.rootScreenWrapper == rootScreenWrapper }, "screen \(rootScreenWrapper)")
		}
		// Only if available beneath both forms of `service`, and the erased spelling.
		#expect(draws.contains { $0.receiveKind == .onlyIfAvailable && $0.rootServiceOnlyIfAvailable })
		#expect(draws.contains { $0.receiveKind == .onlyIfAvailable && !$0.rootServiceOnlyIfAvailable })
		#expect(draws.contains { $0.receiveErased })
		// Reads across the module boundary and within one module.
		#expect(draws.contains { $0.leafInFeatureModule })
		#expect(draws.contains { !$0.leafInFeatureModule })
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration }, "integration \(integration)")
		}
		#expect(draws.contains { $0.rootDeclaresServiceFirst })
		#expect(draws.contains { !$0.rootDeclaresServiceFirst })
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerTemplateDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(GraphFuzzerTemplateDraw.draw(seed: seed))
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
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerTemplateDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// TEMPLATE: Say what each seed reads with the fix reverted, and what it reads with the fix, as the pull request
		// does. The template reverts no fix, so its seeds are only of the fix's shape.
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerTemplateDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerTemplateDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerTemplateDraw.draw(seed:))) { draw in
			GraphFuzzerTemplateDraw.probePaths(of: draw).map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerTemplateDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerTemplateDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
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
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ servicing: \(GraphFuzzerTemplateDraw.draw(seed: Self.reFindingSeeds[0]).typePrefix)Servicing) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:11:42: warning: use of protocol 'S0_Servicing' as a type must be written 'any S0_Servicing'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerTemplateDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph: its values compared with what release 2.4.5's generated code builds.
	// TEMPLATE: Replace the fixture with your fix's smallest graph, `fixedAppCode` with the code the fixed tool writes,
	// and `release245AppCode` and `release245FeatureCode` with what `SafeDITool generate` of release 2.4.5 writes for it,
	// run per module as Bazel runs it (the value kit's 2.4.5 tool: `generate FILES.csv --module-name M --package-name P
	// --module-info-output M.safedi --dependent-module-info-file-path DEPENDENCIES.csv --combined-output OUT.swift`). Keep
	// the two apart even where their text is equal: the comparison runs both, so it fails once either changes.
	// Write each expected output as one literal, its header included, never joined from pieces (`generatedFileHeader +`):
	// what the test compares with `==` is then the text a reader sees.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_readsTheServiceRootBuilt_whenALeafOfTheFeatureModuleIsBuiltInASendableInstantiator() async throws {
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
			probes: [DifferentialValueProbe("Root()")],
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
	// TEMPLATE: Keep a case for each integration the draw runs, each comparing every module's whole `generatedFiles`.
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

	/// `Leaf` beneath two parents (`Root` and `Screen` each build it) reads `Root`'s `service` on both paths, under both
	/// integrations. It stays a hand-written test rather than a draw: a second parent only adds steps above the read, which
	/// the draw's single path already judges, and this one graph shows that.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenALeafIsBuiltBeneathTwoParents() async throws {
		let statements = { (steps: String) in
			"{ () -> String in let node0 = Root(); guard let read = node0\(steps).currentService else { return \"nil\" }; return (read as AnyObject) === node0.service ? \"node0.service\" : \"other\" }()"
		}
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: MultiModuleIntegration.allCases.map { integration in
			GraphFuzzerTemplateOracle.Graph(
				name: "leaf beneath two parents, \(integration)",
				modules: [
					ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
					ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.twoParentsAppSource], dependencies: ["Feature"]),
				],
				integration: integration,
				probePaths: [
					GraphFuzzerTemplateDraw.ProbePath(name: "Root leaf currentService", expression: statements(".leafBuilder.instantiate()"), expected: "node0.service"),
					GraphFuzzerTemplateDraw.ProbePath(name: "Root screen leaf currentService", expression: statements(".screenBuilder.instantiate().leafBuilder.instantiate()"), expected: "node0.service"),
				],
			)
		})
		#expect(outcomes == MultiModuleIntegration.allCases.map { _ in .passed })
	}

	/// A required receive spelled other than its declaration's `Service` (a typealias, a module-qualified or a nested name,
	/// a generic type, a `@Sendable` closure, which the initializer takes `@escaping` as the macro requires, a tuple) is
	/// rejected with the same error release 2.4.5's tool reports for each (run per module on these fixtures), so the draw
	/// spells a required receive only `Service`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration() async throws {
		let spellings = [
			"ServiceAlias",
			"Feature.Service",
			"Namespace.Service",
			"Box<Service>",
			"@Sendable () -> Service",
			"(Service, Service)",
		]
		let cells = MultiModuleIntegration.allCases.flatMap { integration in spellings.map { (integration: integration, spelling: $0) } }
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: cells.map { cell in
			GraphFuzzerTemplateOracle.Graph(
				name: "Leaf receives \(cell.spelling), \(cell.integration)",
				modules: Self.spellingModules(leafReceiving: cell.spelling, attribute: "@Received"),
				integration: cell.integration,
				probePaths: [],
			)
		})
		#expect(outcomes == cells.map { cell in
			.rejected(causeLine: "Feature.swift:24:5: error: @Received property `service: \(cell.spelling)` is not @Instantiated or @Forwarded in chain: Root -> Instantiator<Screen> -> Leaf. Did you mean `service: Service`?")
		})
	}

	/// An only-if-available receive of a type nothing builds, such as an optional `@Sendable` closure returning `Service`,
	/// is another dependency than `service`: the tool accepts it and passes `nil`, as release 2.4.5's tool does
	/// (`Leaf(service: nil)`), so it is not a spelling of the read the draw judges.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: MultiModuleIntegration.allCases.map { integration in
			GraphFuzzerTemplateOracle.Graph(
				name: "Leaf receives (@Sendable () -> Service)? only if available, \(integration)",
				modules: Self.spellingModules(leafReceiving: "(@Sendable () -> Service)?", attribute: "@Received(onlyIfAvailable: true)"),
				integration: integration,
				probePaths: [GraphFuzzerTemplateDraw.ProbePath(
					name: "Root screen leaf service",
					expression: "{ () -> String in Root().screenBuilder.instantiate().leafBuilder.instantiate().service == nil ? \"nil\" : \"other\" }()",
					expected: "nil",
				)],
			)
		})
		#expect(outcomes == MultiModuleIntegration.allCases.map { _ in .passed })
	}

	private static func spellingModules(leafReceiving type: String, attribute: String) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": featureSource(leafReceiving: type, attribute: attribute)]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": appSource], dependencies: ["Feature"]),
		]
	}

	private static func featureSource(leafReceiving type: String, attribute: String) -> String {
		"""
		import SafeDI

		public protocol Servicing: AnyObject, Sendable {}

		public typealias ServiceAlias = Service

		public enum Namespace {
		    public typealias Service = Feature.Service
		}

		public struct Box<Wrapped>: Sendable {}

		@Instantiable
		public final class Service: Instantiable, Sendable, Servicing {
		    public init() {}
		}

		@Instantiable
		public final class Leaf: Instantiable, Sendable {
		    public init(service: \(type.contains("->") && !type.hasSuffix("?") ? "@escaping " + type : type)) {
		        self.service = service
		    }

		    \(attribute) public let service: \(type)
		}
		"""
	}

	private static let twoParentsAppSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, service: Service, leafBuilder: SendableInstantiator<Leaf>) {
	        self.screenBuilder = screenBuilder
	        self.service = service
	        self.leafBuilder = leafBuilder
	    }

	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let service: Service
	    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(leafBuilder: SendableInstantiator<Leaf>) {
	        self.leafBuilder = leafBuilder
	    }

	    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>
	}
	"""

	private static let featureSource = """
	import SafeDI

	public protocol Servicing: AnyObject, Sendable {}

	@Instantiable
	public final class Service: Instantiable, Sendable, Servicing {
	    public init() {}
	}

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init(currentService: (any Servicing)?) {
	        self.currentService = currentService
	    }

	    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) public let currentService: (any Servicing)?
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, service: Service) {
	        self.screenBuilder = screenBuilder
	        self.service = service
	    }

	    @Instantiated public let screenBuilder: Instantiator<Screen>
	    @Instantiated public let service: Service
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(leafBuilder: SendableInstantiator<Leaf>) {
	        self.leafBuilder = leafBuilder
	    }

	    @Instantiated public let leafBuilder: SendableInstantiator<Leaf>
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
	        let service = Service()
	        @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	            let currentService: (any Servicing)? = service // Declared as Leaf.currentService
	            return Leaf(currentService: currentService)
	        }
	        func __safeDI_screenBuilder() -> Screen {
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	            return Screen(leafBuilder: leafBuilder)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	        self.init(screenBuilder: screenBuilder, service: service)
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

	extension Root {
	    public convenience init() {
	        let service = Service()
	        @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	            let currentService: (any Servicing)? = service // Declared as Leaf.currentService
	            return Leaf(currentService: currentService)
	        }
	        func __safeDI_screenBuilder() -> Screen {
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	            return Screen(leafBuilder: leafBuilder)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	        self.init(screenBuilder: screenBuilder, service: service)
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

	// MARK: Production: each receiver holds its nearest declaration's object

	/// The optional part (`GraphFuzzerNearestDeclarationProbes`) on a production graph of the holes draw (board row
	/// h13-22-prod, cause row213-production): every receiver reads its nearest declaration's object. Today a `Panel`
	/// that a second `Hub` builds through a `Pane` reads the first `Hub`'s `gadget`, where the nearest declaration is the
	/// second `Hub`'s, so the expectation of `.passed` is a known issue (`Tests/GraphFuzzerFindings.md`), whose wrong read
	/// shows the check firing on a real defect. The fix of row213-production removes `withKnownIssue`.
	// TEMPLATE: Optional. Replace the graph with your own production shape's, and expect `.passed` once your fix holds.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget() async throws {
		let probePaths = try GraphFuzzerNearestDeclarationProbes.probePaths(root: "App", propertiesByType: Self.rowTwoThirteenProductionProperties)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: "h13-22-prod",
			modules: [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.rowTwoThirteenProductionSource])],
			probePaths: probePaths,
		)])
		withKnownIssue("row213-production: a Panel beneath the second Hub reads the first Hub's gadget (node1.gadget)") {
			#expect(outcomes == [.passed])
		} matching: { issue in
			issue.description.contains(#"panelBuilder gadget: reads String \"node1.gadget\" where the draw reads node3.gadget"#)
		}
	}

	/// The optional part takes each instance's scope where it is built: a `Mate` that a `Member` builds through the
	/// `mateBuilder` it receives from `App` is built in `App`'s scope, as 2.4.5 builds it, so it reads `App`'s `gadget`, not
	/// the `Member`'s. Taking the whole path as the scope expects the `Member`'s and fails here.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_whenAReceivedBuilderBuildsTheReaderInItsDeclarersScope() async throws {
		let probePaths = try GraphFuzzerNearestDeclarationProbes.probePaths(root: "App", propertiesByType: Self.receivedBuilderProperties)
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [GraphFuzzerTemplateOracle.Graph(
			name: "received builder builds in its declarer's scope",
			modules: [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": Self.receivedBuilderSource])],
			probePaths: probePaths,
		)])
		#expect(outcomes == [.passed])
	}

	private static let receivedBuilderProperties: [String: [GraphFuzzerNearestDeclarationProbes.Property]] = [
		"App": [
			.init(label: "gadget", type: "Gadget", kind: .instantiated, form: .value),
			.init(label: "mateBuilder", type: "Mate", kind: .instantiated, form: .instantiator),
			.init(label: "member", type: "Member", kind: .instantiated, form: .value),
		],
		"Member": [
			.init(label: "gadget", type: "Gadget", kind: .instantiated, form: .value),
			.init(label: "mateBuilder", type: "Mate", kind: .received, form: .instantiator),
		],
		"Mate": [.init(label: "gadget", type: "Gadget", kind: .received, form: .value)],
		"Gadget": [],
	]

	private static let receivedBuilderSource = """
	import SafeDI

	@Instantiable(isRoot: true)
	public final class App: Instantiable {
	    public init(gadget: Gadget, mateBuilder: Instantiator<Mate>, member: Member) {
	        self.gadget = gadget
	        self.mateBuilder = mateBuilder
	        self.member = member
	    }

	    @Instantiated public let gadget: Gadget
	    @Instantiated public let mateBuilder: Instantiator<Mate>
	    @Instantiated public let member: Member
	}

	@Instantiable
	public final class Member: Instantiable {
	    public init(gadget: Gadget, mateBuilder: Instantiator<Mate>) {
	        self.gadget = gadget
	        self.mateBuilder = mateBuilder
	    }

	    @Instantiated public let gadget: Gadget
	    @Received public let mateBuilder: Instantiator<Mate>
	}

	@Instantiable
	public final class Mate: Instantiable {
	    public init(gadget: Gadget) {
	        self.gadget = gadget
	    }

	    @Received public let gadget: Gadget
	}

	@Instantiable
	public final class Gadget: Instantiable {
	    public init() {}
	}
	"""

	/// Past its limit the optional part fails loudly rather than leave a receiver unjudged.
	@Test
	func probePaths_throw_whenTheGraphHasMorePathsThanTheLimit() {
		#expect(throws: GraphFuzzerNearestDeclarationProbes.TooManyPathsError.self) {
			try GraphFuzzerNearestDeclarationProbes.probePaths(root: "App", propertiesByType: Self.rowTwoThirteenProductionProperties, maximumProbeCount: 1)
		}
	}

	private static let rowTwoThirteenProductionProperties: [String: [GraphFuzzerNearestDeclarationProbes.Property]] = [
		"App": [.init(label: "hub", type: "Hub", kind: .instantiated, form: .value)],
		"Hub": [
			.init(label: "paneBuilder", type: "Pane", kind: .instantiated, form: .instantiator),
			.init(label: "gadget", type: "Gadget", kind: .instantiated, form: .value),
			.init(label: "panelBuilder", type: "Panel", kind: .instantiated, form: .instantiator),
		],
		"Pane": [.init(label: "panelBuilder", type: "Panel", kind: .received, form: .instantiator)],
		"Gadget": [],
		"Panel": [
			.init(label: "paneBuilder", type: "Pane", kind: .received, form: .instantiator),
			.init(label: "hubBuilder", type: "Hub", kind: .instantiated, form: .instantiator),
			.init(label: "gadget", type: "Gadget", kind: .received, form: .value),
		],
	]

	private static let rowTwoThirteenProductionSource = """
	import SafeDI

	@Instantiable(isRoot: true)
	public final class App: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}

	@Instantiable
	public final class Hub: Instantiable {
	    public init(paneBuilder: Instantiator<Pane>, gadget: Gadget, panelBuilder: Instantiator<Panel>) {
	        self.paneBuilder = paneBuilder
	        self.gadget = gadget
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let paneBuilder: Instantiator<Pane>
	    @Instantiated public let gadget: Gadget
	    @Instantiated public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Pane: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Received public let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Gadget: Instantiable {
	    public init() {
	    }
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(paneBuilder: Instantiator<Pane>, hubBuilder: Instantiator<Hub>, gadget: Gadget) {
	        self.paneBuilder = paneBuilder
	        self.hubBuilder = hubBuilder
	        self.gadget = gadget
	    }

	    @Received public let paneBuilder: Instantiator<Pane>
	    @Instantiated public let hubBuilder: Instantiator<Hub>
	    @Received public let gadget: Gadget
	}
	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	// TEMPLATE: Copy each failing seed's outcome from the first run, with a comment naming its board row or cause.
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]

	// MARK: Private

	// TEMPLATE: Enough seeds that the fix's shape is drawn at least `judgedSeedFloor` times, at a default run of about
	// 30 seconds.
	private static let floorSeedCount: UInt64 = 100
	// TEMPLATE: Half of the seeds the tool accepts on the first run, and say how many that was.
	/// Half of the 100 of the 100 the tool accepts today.
	private static let acceptedSeedFloor = 50
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	// TEMPLATE: The seeds that fail with the fix reverted and pass with it, each named in the pull request.
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [0, 1, 4]
}
