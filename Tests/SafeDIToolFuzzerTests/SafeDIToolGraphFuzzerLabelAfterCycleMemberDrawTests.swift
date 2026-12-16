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

/// The draw of a cycle member the root builds before its label (`GraphFuzzerLabelAfterCycleMemberDraw`), judged by the
/// template's oracle (`GraphFuzzerTemplateOracle`).
struct SafeDIToolGraphFuzzerLabelAfterCycleMemberDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed)
			let second = GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerLabelAfterCycleMemberDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerLabelAfterCycleMemberDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerLabelAfterCycleMemberDraw.probePaths(of: first) == GraphFuzzerLabelAfterCycleMemberDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLabelAfterCycleMemberDraw.draw(seed:))
		for read in GraphFuzzerLabelAfterCycleMemberDraw.Read.allCases {
			for holdsLoop in [false, true] {
				#expect(draws.contains { $0.read == read && $0.holdsLoop == holdsLoop }, "read \(read) loop \(holdsLoop)")
			}
		}
		// The fix's shape in each form of every other field.
		let fixShapes = draws.filter(\.isTheFixShape)
		for isSendable in [false, true] {
			#expect(fixShapes.contains { $0.isSendable == isSendable }, "Sendable \(isSendable)")
		}
		for labelDeclaredLazily in [false, true] {
			#expect(fixShapes.contains { $0.labelDeclaredLazily == labelDeclaredLazily }, "lazy \(labelDeclaredLazily)")
		}
		for rootBuildsSecondCloser in [false, true] {
			#expect(fixShapes.contains { $0.rootBuildsSecondCloser == rootBuildsSecondCloser }, "second closer \(rootBuildsSecondCloser)")
		}
		for closesThroughMid in [false, true] {
			#expect(fixShapes.contains { $0.closesThroughMid == closesThroughMid }, "through Mid \(closesThroughMid)")
		}
		for rootDeclaresMemberFirst in [false, true] {
			#expect(fixShapes.contains { $0.rootDeclaresMemberFirst == rootDeclaresMemberFirst }, "member first \(rootDeclaresMemberFirst)")
		}
		for rootIsSeam in [false, true] {
			#expect(fixShapes.contains { $0.rootIsSeam == rootIsSeam }, "seam \(rootIsSeam)")
		}
		for cycleInFeatureModule in [false, true] {
			#expect(fixShapes.contains { $0.cycleInFeatureModule == cycleInFeatureModule }, "cycle in feature module \(cycleInFeatureModule)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(fixShapes.contains { $0.integration == integration }, "integration \(integration)")
		}
		// Each read of the fix's shape beside a renamed read, and without the loop each read beneath each form of `t3`.
		#expect(fixShapes.contains { $0.read == .aliasBeside })
		#expect(fixShapes.contains { $0.read == .onlyIfAvailable && $0.labelDeclaredLazily })
		for read in GraphFuzzerLabelAfterCycleMemberDraw.Read.allCases {
			#expect(draws.contains { $0.read == read && !$0.holdsLoop && $0.labelDeclaredLazily }, "read \(read) beneath a lazy t3 without the loop")
		}
	}

	/// Each read of a lazily declared `t3` in a graph that holds the loop, the renamed reads included: with the fix reverted
	/// a renamed read beside the plain one is read as wrongly as the plain one is.
	@Test
	func draw_drawsEachReadOfALazyLabel_whenTheGraphHoldsTheLoop() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLabelAfterCycleMemberDraw.draw(seed:))
		for read in GraphFuzzerLabelAfterCycleMemberDraw.Read.allCases {
			#expect(draws.contains { $0.read == read && $0.holdsLoop && $0.labelDeclaredLazily }, "read \(read)")
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerLabelAfterCycleMemberDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerTemplateOracle.isAccepted(Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed)))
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
	func outcomes_judgeAtLeastTheFloor_ofTheFixShapeInTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		let judgedCount = outcomes.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
		let judgedFixShapeCount = zip(UInt64(0)..<Self.floorSeedCount, outcomes).count { seed, outcome in
			outcome.isJudged && GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed).isTheFixShape
		}
		#expect(judgedFixShapeCount >= Self.judgedSeedFloor, "\(judgedFixShapeCount) graphs of the fix's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerTemplateOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map { graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: $0)) })
	}

	/// With row 146's fix reverted (every file it changes as its base, 9a3319d63, has it), every `T1` built in its cycle
	/// function reads `nil` (`T1(..., t3: nil, ...)`) where 2.4.5 reads `Root`'s `t3`, the function's parameter: each of
	/// these seeds fails as `readsOtherValues` (`Root t2Builder t3: reads String "nil" where the draw reads node0.t3`), as
	/// do 16 of the floor's 60 seeds (4 to 8, 11, 13, 15, 16, 20, 21, 24, 34, 45, 51 and 58), exactly the floor's seeds of
	/// the fix's shape. Seeds 7 and 8 hold a renamed read beside the plain one, with a lazy `t3` and the loop. With the fix,
	/// each reads `t3`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: $0)) })
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerLabelAfterCycleMemberDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let graph = Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed))
			return GraphFuzzerTemplateOracle.Graph(name: graph.name, modules: graph.modules, integration: graph.integration, probePaths: graph.probePaths.map { GraphFuzzerTemplateDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") })
		})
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
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { seed in
			let graph = Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: seed))
			return GraphFuzzerTemplateOracle.Graph(name: graph.name, modules: graph.modules, integration: graph.integration, probePaths: seed == Self.reFindingSeeds[0] ? [] : graph.probePaths)
		})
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
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: Self.reFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"App: App+SafeDI.swift:67:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: Self.reFindingSeeds[0]))], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ describing: CustomStringConvertible) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "App: App+SafeDI.swift:67:43: warning: use of protocol 'CustomStringConvertible' as a type must be written 'any CustomStringConvertible'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: Self.reFindingSeeds.map { Self.graph(of: GraphFuzzerLabelAfterCycleMemberDraw.draw(seed: $0)) })
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	private static func graph(of draw: GraphFuzzerLabelAfterCycleMemberDraw.Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "label after cycle member seed \(draw.seed)", modules: GraphFuzzerLabelAfterCycleMemberDraw.modules(of: draw), integration: draw.integration, probePaths: GraphFuzzerLabelAfterCycleMemberDraw.probePaths(of: draw))
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph (row 146's family cell inst-opt-const-loop-notwin-d1-t1first-nomock, its cycle in the
	/// feature module): its values compared with what release 2.4.5's generated code builds. With the fix reverted, the
	/// `T1` built beneath `t2Builder` holds `nil` where 2.4.5's holds `Root`'s `t3`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsTheValuesRelease245Builds_whenTheRootBuildsItsCycleMemberBeforeItsLabel() async throws {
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
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	/// The fix's smallest graph, generated whole as Bazel runs the tool (`.moduleInfo`): every file each module gets.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheFixedCode_whenBazelRunsTheToolOnTheSmallestGraph() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": ["Feature.swift": Self.fixedFeatureCode], "App": ["App.swift": Self.fixedAppCode]])
	}

	/// The same graph as the SwiftPM plugin runs the tool (`.swiftPackagePlugin`): every file each module gets, compared
	/// whole. The plugin writes no file for `Feature`, which declares no root, and `App`'s code under the plugin's file name.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_writesTheSameAppCode_whenTheSwiftPackagePluginRunsTheToolOnTheSmallestGraph() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let output = try await executeSafeDIToolMultiModuleTest(modules: Self.smallestModules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		#expect(output.modules.mapValues(\.generatedFiles) == ["Feature": [:], "App": ["App+SafeDI.swift": Self.fixedAppCode]])
	}

	private static let smallestModules = [
		ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": featureSource]),
		ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": appSource], dependencies: ["Feature"]),
	]

	private static let featureSource = """
	import SafeDI

	public final class AnyT3 {
	    public init(_ value: T3) {
	        self.value = value
	    }

	    public let value: T3
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(t1Builder: Instantiator<T1>) {
	        self.t1Builder = t1Builder
	    }

	    @Received public let t1Builder: Instantiator<T1>
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
	        self.t2Builder = t2Builder
	        self.t3 = t3
	        self.anyT3Builder = anyT3Builder
	    }

	    @Instantiated public let t2Builder: Instantiator<T2>
	    @Received(onlyIfAvailable: true) public let t3: T3?
	    @Received public let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t4Builder: Instantiator<T4>) {
	        self.t4Builder = t4Builder
	    }

	    @Instantiated public let t4Builder: Instantiator<T4>
	}

	@Instantiable
	public final class T4: Instantiable {
	    public init(t1Builder: Instantiator<T1>) {
	        self.t1Builder = t1Builder
	    }

	    @Instantiated public let t1Builder: Instantiator<T1>
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
	        self.t1Builder = t1Builder
	        self.t3 = t3
	        self.t2Builder = t2Builder
	        self.anyT3Builder = anyT3Builder
	    }

	    @Instantiated public let t1Builder: Instantiator<T1>
	    @Instantiated public let t3: T3
	    @Instantiated public let t2Builder: Instantiator<T2>
	    @Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) public let anyT3Builder: ErasedInstantiator<(), AnyT3>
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
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
	            func __safeDI_t1Builder_received() -> T1 {
	                __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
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
	/// 2026-12-15 (the published `SafeDITool-2.4.5`, `productivity/tools/base-tool.sh 2.4.5`).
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
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_t1Builder() -> T1 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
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
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 60
	/// Half of the 60 of the 60 the tool accepts today.
	private static let acceptedSeedFloor = 30
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [4, 5, 6, 7, 8]
}
