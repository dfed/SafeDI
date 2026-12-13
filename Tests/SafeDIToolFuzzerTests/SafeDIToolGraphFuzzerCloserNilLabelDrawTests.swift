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

/// The closer-hand-on draw (`GraphFuzzerCloserNilLabelDraw`, rows 34 and 45): a builder loop whose closer must hand the
/// function it calls a label that the function's own body reads only if available as another type, beneath a type that
/// forwards a label of that name, judged by `GraphFuzzerCloserNilLabelOracle`.
struct SafeDIToolGraphFuzzerCloserNilLabelDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerCloserNilLabelDraw.draw(seed: seed)
			let second = GraphFuzzerCloserNilLabelDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerCloserNilLabelDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerCloserNilLabelDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerCloserNilLabelDraw.probePaths(of: first) == GraphFuzzerCloserNilLabelDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerCloserNilLabelDraw.draw(seed:))
		// Each hunt graph, with each way `Root` holds `CloseT2` that the graph allows: row 34's in the fix's shape.
		for (shape, rootForms) in [(GraphFuzzerCloserNilLabelDraw.Shape.row34, [GraphFuzzerCloserNilLabelDraw.RootForm.value, .lazy, .instantiator]), (.row45, [.instantiator, .erasedInstantiator])] {
			for rootForm in rootForms {
				#expect(draws.contains { $0.shape == shape && $0.rootForm == rootForm && ($0.isTheFixShape || shape == .row45) }, "\(shape) root \(rootForm)")
			}
			// Each builder plain and erased, and the loop's types plain and `Sendable`.
			for (index, slot) in GraphFuzzerCloserNilLabelDraw.builderSlots(of: shape).enumerated() {
				for wrapper in GraphFuzzerCloserNilLabelDraw.Wrapper.allCases {
					#expect(draws.contains { $0.shape == shape && $0.wrappers[index] == wrapper }, "\(shape) \(slot.holder) builder of \(slot.builtType) \(wrapper)")
				}
			}
			for isSendable in [false, true] {
				#expect(draws.contains { $0.shape == shape && $0.isSendable == isSendable && ($0.isTheFixShape || shape == .row45) }, "\(shape) sendable \(isSendable)")
			}
			// Both orders of each type's two properties.
			for type in GraphFuzzerCloserNilLabelDraw.loopTypes(of: shape) where type.propertyCount == 2 {
				#expect(Set(draws.filter { $0.shape == shape }.compactMap { $0.orders[type.name] }).count == 2, "\(shape) \(type.name)")
			}
		}
		#expect(!draws.contains { $0.shape == .row45 && $0.isTheFixShape })
		// Reads across the module boundary and within one module, each in the fix's shape, and in one file and a file per type.
		for loopInFeatureModule in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.loopInFeatureModule == loopInFeatureModule }, "feature \(loopInFeatureModule)")
			for declaresEachTypeInItsOwnFile in [false, true] {
				#expect(draws.contains { $0.loopInFeatureModule == loopInFeatureModule && $0.declaresEachTypeInItsOwnFile == declaresEachTypeInItsOwnFile }, "feature \(loopInFeatureModule) own files \(declaresEachTypeInItsOwnFile)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "integration \(integration)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	/// Every seed the line refuses is of the fix's shape: the line's tool (22c90927a, without the fix) refused these seeds'
	/// roots ("production root tree (kind notLaidOut)") and generated every other seed's, each module generated as Bazel
	/// runs the tool, recorded once on this head; this head generates all fifty.
	@Test
	func draw_drawsTheFixsShape_inEverySeedTheLineRefuses() {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { GraphFuzzerCloserNilLabelDraw.draw(seed: $0).isTheFixShape }
		#expect(seeds == (Self.seedsRefusedWithTheFixReverted + Self.fixShapeSeedsTheLineGenerates).sorted())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerCloserNilLabelOracle.isAccepted(GraphFuzzerCloserNilLabelDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: seeds.map(GraphFuzzerCloserNilLabelDraw.draw(seed:)))
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
		// A draw whose oracle judges nothing fails here.
		let judgedCount = outcomes.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(seeds.count) judged")
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted (the closer's hand-on in `escapingReadsOfBody`, TypeKeyBody+Reads.swift, and its settling
		// pass), the tool refuses each of these seeds' roots ("production root tree (kind notLaidOut)"); with the fix, each is
		// generated, compiles, and reads as 2.4.5 reads it: every reader's receive is `nil`.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerCloserNilLabelDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerCloserNilLabelDraw.draw(seed:))) { draw in
			GraphFuzzerCloserNilLabelDraw.probePaths(of: draw).map { GraphFuzzerCloserNilLabelDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// The probe tells `CloseT4`'s read of the `CloseT2` it is handed apart from another: a `CloseT4` handed `Root`'s
	/// `CloseT2` instead of the one `CloseT3`'s closer built reads `o` where the draw reads `f`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenCloseT4IsHandedAnotherCloseT2() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: [GraphFuzzerCloserNilLabelDraw.draw(seed: Self.reFindingSeeds[0])]) { draw in
			GraphFuzzerCloserNilLabelDraw.probePaths(of: draw).map { GraphFuzzerCloserNilLabelDraw.ProbePath(name: $0.name, expression: $0.expression.replacingOccurrences(of: "instantiate(forwarded)", with: "instantiate(closeT2)"), expected: $0.expected) }
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "Root reader: reads String \"nnnno\" where the draw reads nnnnf")])
	}

	/// A graph with no probe is not judged: it does not pass and does not count toward the judged floor, and the graphs
	/// beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerCloserNilLabelDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerCloserNilLabelDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerCloserNilLabelOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: [GraphFuzzerCloserNilLabelDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate let brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:7:36: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: [GraphFuzzerCloserNilLabelDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate protocol DrawsAWarningOnPurpose {}\nprivate func drawsAWarningOnPurpose(_ value: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:8:46: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerCloserNilLabelOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerCloserNilLabelDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// Row 34's hunt graph, generated whole, and its values compared with what release 2.4.5's generated code builds: the
	/// loop in `Feature`, `Root` in `App`. `CloseT2` builds `CloseT1` through an erased builder; `CloseT3`'s closer of
	/// `CloseT2` calls `CloseT2`'s function beneath `CloseT4`'s forwarded `closeT2`, while `CloseT3`'s own receive of
	/// `closeT2` as a `CloseT4?` reads `nil`. The line refuses the root ("production root tree (kind notLaidOut)"); the fixed
	/// tool hands the closer's target the label, and every `CloseT3` reads `nil`, as 2.4.5's code does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsEveryReaderWithNil_whenLoopClosersOfTheFeatureModuleCallATargetBeneathAForwardedLabel() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": Self.fixedAppCode])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepkg", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppkg", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [DifferentialValueProbe(Self.fixProbe)],
			filesToDelete: &filesToDelete,
		)
	}

	/// The same graph as the SwiftPM plugin runs the tool: `scan`, then `generate` with the manifest, a file per root. Each
	/// module's whole set of generated files is compared.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsEveryReaderWithNil_whenLoopClosersOfTheFeatureModuleCallATargetBeneathAForwardedLabelUnderTheSwiftPackagePlugin() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": Self.featureSource]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feature"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		// `Feature` declares no root, so the plugin plans no file for it; `App`'s one file is the text per-module generate
		// writes.
		#expect(output.modules["Feature"]?.generatedFiles == [:])
		#expect(output.modules["App"]?.generatedFiles == ["App+SafeDI.swift": Self.fixedAppCode])
	}

	/// The four reads of `CloseT3`'s `closeT2` and `CloseT4`'s read of its own, as the draw's probe takes them.
	private static let fixProbe = "{ () -> String in let root = Root(); let closeT2 = root.closeT2; let closeT1 = closeT2.anyCloseT1Builder.instantiate().value; let reader = closeT1.closeT3Builder.instantiate(); let forwarded = reader.closeT2Builder.instantiate(); let closeT4 = closeT1.closeT4Builder.instantiate(forwarded); let readerBelowForwarder = closeT4.closeT2Builder.instantiate().anyCloseT1Builder.instantiate().value.closeT3Builder.instantiate(); let readerClosedByT5 = closeT2.closeT5Builder.instantiate().closeT1Builder.instantiate().closeT3Builder.instantiate(); let readerClosedByT3 = forwarded.anyCloseT1Builder.instantiate().value.closeT3Builder.instantiate(); let reads = [reader, readerBelowForwarder, readerClosedByT5, readerClosedByT3].map { $0.closeT2 == nil ? \"n\" : \"v\" }.joined(); return reads + (closeT4.closeT2 === forwarded ? \"f\" : \"o\") }()"

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class CloseT1: Instantiable {
	    public init(closeT4Builder: Instantiator<CloseT4>, closeT3Builder: Instantiator<CloseT3>) {
	        self.closeT4Builder = closeT4Builder
	        self.closeT3Builder = closeT3Builder
	    }

	    @Instantiated public let closeT4Builder: Instantiator<CloseT4>
	    @Instantiated public let closeT3Builder: Instantiator<CloseT3>
	}

	@Instantiable
	public final class CloseT2: Instantiable {
	    public init(closeT5Builder: Instantiator<CloseT5>, anyCloseT1Builder: ErasedInstantiator<(), CloseAnyT1>) {
	        self.closeT5Builder = closeT5Builder
	        self.anyCloseT1Builder = anyCloseT1Builder
	    }

	    @Instantiated public let closeT5Builder: Instantiator<CloseT5>
	    @Instantiated(fulfilledByType: "CloseT1", erasedToConcreteExistential: true) public let anyCloseT1Builder: ErasedInstantiator<(), CloseAnyT1>
	}

	@Instantiable
	public final class CloseT3: Instantiable {
	    public init(closeT2Builder: Instantiator<CloseT2>, closeT2: CloseT4?) {
	        self.closeT2Builder = closeT2Builder
	        self.closeT2 = closeT2
	    }

	    @Instantiated public let closeT2Builder: Instantiator<CloseT2>
	    @Received(onlyIfAvailable: true) public let closeT2: CloseT4?
	}

	@Instantiable
	public final class CloseT4: Instantiable {
	    public init(closeT2: CloseT2, closeT2Builder: Instantiator<CloseT2>) {
	        self.closeT2 = closeT2
	        self.closeT2Builder = closeT2Builder
	    }

	    @Forwarded public let closeT2: CloseT2
	    @Instantiated public let closeT2Builder: Instantiator<CloseT2>
	}

	@Instantiable
	public final class CloseT5: Instantiable {
	    public init(closeT1Builder: Instantiator<CloseT1>) {
	        self.closeT1Builder = closeT1Builder
	    }

	    @Instantiated public let closeT1Builder: Instantiator<CloseT1>
	}

	public final class CloseAnyT1 {
	    public init(_ value: CloseT1) {
	        self.value = value
	    }

	    public let value: CloseT1
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(closeT2: CloseT2) {
	        self.closeT2 = closeT2
	    }

	    @Instantiated public let closeT2: CloseT2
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
	        func __safeDI_closeT2() -> CloseT2 {
	            let closeT5Builder = Instantiator<CloseT5>(__safeDI_closeT5Builder)
	            let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                CloseAnyT1(__safeDI_closeT1Builder())
	            }
	            return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	        }
	        func __safeDI_closeT5Builder() -> CloseT5 {
	            let closeT1Builder = Instantiator<CloseT1>(__safeDI_closeT1Builder)
	            return CloseT5(closeT1Builder: closeT1Builder)
	        }
	        func __safeDI_closeT1Builder() -> CloseT1 {
	            let closeT4Builder = Instantiator<CloseT4> {
	                __safeDI_closeT4Builder(closeT2: $0)
	            }
	            let closeT3Builder = Instantiator<CloseT3>(__safeDI_closeT3Builder)
	            return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	        }
	        func __safeDI_closeT4Builder(closeT2: CloseT2) -> CloseT4 {
	            let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2)
	            return CloseT4(closeT2: closeT2, closeT2Builder: closeT2Builder)
	        }
	        func __safeDI_closeT3Builder() -> CloseT3 {
	            let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2)
	            return CloseT3(closeT2Builder: closeT2Builder, closeT2: nil)
	        }
	        let closeT2: CloseT2 = __safeDI_closeT2()
	        self.init(closeT2: closeT2)
	    }
	}
	"""

	/// What release 2.4.5 writes for `App` (the published `SafeDITool` 2.4.5, per module as Bazel runs it).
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
	        func __safeDI_closeT2() -> CloseT2 {
	            func __safeDI_closeT5Builder(closeT2: CloseT4?) -> CloseT5 {
	                func __safeDI_closeT1Builder() -> CloseT1 {
	                    func __safeDI_closeT4Builder(closeT2: CloseT2) -> CloseT4 {
	                        func __safeDI_closeT2Builder() -> CloseT2 {
	                            let closeT5Builder = Instantiator<CloseT5> {
	                                __safeDI_closeT5Builder(closeT2: nil)
	                            }
	                            func __safeDI_anyCloseT1Builder() -> CloseT1 {
	                                let closeT4Builder = Instantiator<CloseT4> {
	                                    __safeDI_closeT4Builder(closeT2: $0)
	                                }
	                                func __safeDI_closeT3Builder() -> CloseT3 {
	                                    let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2Builder)
	                                    return CloseT3(closeT2Builder: closeT2Builder, closeT2: nil)
	                                }
	                                let closeT3Builder = Instantiator<CloseT3>(__safeDI_closeT3Builder)
	                                return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	                            }
	                            let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                                CloseAnyT1(__safeDI_anyCloseT1Builder())
	                            }
	                            return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	                        }
	                        let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2Builder)
	                        return CloseT4(closeT2: closeT2, closeT2Builder: closeT2Builder)
	                    }
	                    let closeT4Builder = Instantiator<CloseT4> {
	                        __safeDI_closeT4Builder(closeT2: $0)
	                    }
	                    func __safeDI_closeT3Builder(closeT2: CloseT4?) -> CloseT3 {
	                        func __safeDI_closeT2Builder(closeT2: CloseT4?) -> CloseT2 {
	                            let closeT5Builder = Instantiator<CloseT5> {
	                                __safeDI_closeT5Builder(closeT2: closeT2)
	                            }
	                            func __safeDI_anyCloseT1Builder() -> CloseT1 {
	                                func __safeDI_closeT4Builder(closeT2: CloseT2) -> CloseT4 {
	                                    let closeT2Builder = Instantiator<CloseT2> {
	                                        __safeDI_closeT2Builder(closeT2: nil)
	                                    }
	                                    return CloseT4(closeT2: closeT2, closeT2Builder: closeT2Builder)
	                                }
	                                let closeT4Builder = Instantiator<CloseT4> {
	                                    __safeDI_closeT4Builder(closeT2: $0)
	                                }
	                                let closeT3Builder = Instantiator<CloseT3> {
	                                    __safeDI_closeT3Builder(closeT2: closeT2)
	                                }
	                                return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	                            }
	                            let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                                CloseAnyT1(__safeDI_anyCloseT1Builder())
	                            }
	                            return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	                        }
	                        let closeT2Builder = Instantiator<CloseT2> {
	                            __safeDI_closeT2Builder(closeT2: closeT2)
	                        }
	                        return CloseT3(closeT2Builder: closeT2Builder, closeT2: closeT2)
	                    }
	                    let closeT3Builder = Instantiator<CloseT3> {
	                        __safeDI_closeT3Builder(closeT2: closeT2)
	                    }
	                    return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	                }
	                let closeT1Builder = Instantiator<CloseT1>(__safeDI_closeT1Builder)
	                return CloseT5(closeT1Builder: closeT1Builder)
	            }
	            let closeT5Builder = Instantiator<CloseT5> {
	                __safeDI_closeT5Builder(closeT2: nil)
	            }
	            func __safeDI_anyCloseT1Builder(closeT2: CloseT4?) -> CloseT1 {
	                func __safeDI_closeT4Builder(closeT2: CloseT2) -> CloseT4 {
	                    func __safeDI_closeT2Builder() -> CloseT2 {
	                        func __safeDI_closeT5Builder() -> CloseT5 {
	                            func __safeDI_closeT1Builder() -> CloseT1 {
	                                let closeT4Builder = Instantiator<CloseT4> {
	                                    __safeDI_closeT4Builder(closeT2: $0)
	                                }
	                                func __safeDI_closeT3Builder() -> CloseT3 {
	                                    let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2Builder)
	                                    return CloseT3(closeT2Builder: closeT2Builder, closeT2: nil)
	                                }
	                                let closeT3Builder = Instantiator<CloseT3>(__safeDI_closeT3Builder)
	                                return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	                            }
	                            let closeT1Builder = Instantiator<CloseT1>(__safeDI_closeT1Builder)
	                            return CloseT5(closeT1Builder: closeT1Builder)
	                        }
	                        let closeT5Builder = Instantiator<CloseT5>(__safeDI_closeT5Builder)
	                        let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                            CloseAnyT1(__safeDI_anyCloseT1Builder(closeT2: nil))
	                        }
	                        return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	                    }
	                    let closeT2Builder = Instantiator<CloseT2>(__safeDI_closeT2Builder)
	                    return CloseT4(closeT2: closeT2, closeT2Builder: closeT2Builder)
	                }
	                let closeT4Builder = Instantiator<CloseT4> {
	                    __safeDI_closeT4Builder(closeT2: $0)
	                }
	                func __safeDI_closeT3Builder(closeT2: CloseT4?) -> CloseT3 {
	                    func __safeDI_closeT2Builder(closeT2: CloseT4?) -> CloseT2 {
	                        func __safeDI_closeT5Builder() -> CloseT5 {
	                            func __safeDI_closeT1Builder() -> CloseT1 {
	                                func __safeDI_closeT4Builder(closeT2: CloseT2) -> CloseT4 {
	                                    let closeT2Builder = Instantiator<CloseT2> {
	                                        __safeDI_closeT2Builder(closeT2: nil)
	                                    }
	                                    return CloseT4(closeT2: closeT2, closeT2Builder: closeT2Builder)
	                                }
	                                let closeT4Builder = Instantiator<CloseT4> {
	                                    __safeDI_closeT4Builder(closeT2: $0)
	                                }
	                                let closeT3Builder = Instantiator<CloseT3> {
	                                    __safeDI_closeT3Builder(closeT2: closeT2)
	                                }
	                                return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	                            }
	                            let closeT1Builder = Instantiator<CloseT1>(__safeDI_closeT1Builder)
	                            return CloseT5(closeT1Builder: closeT1Builder)
	                        }
	                        let closeT5Builder = Instantiator<CloseT5>(__safeDI_closeT5Builder)
	                        let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                            CloseAnyT1(__safeDI_anyCloseT1Builder(closeT2: closeT2))
	                        }
	                        return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	                    }
	                    let closeT2Builder = Instantiator<CloseT2> {
	                        __safeDI_closeT2Builder(closeT2: closeT2)
	                    }
	                    return CloseT3(closeT2Builder: closeT2Builder, closeT2: closeT2)
	                }
	                let closeT3Builder = Instantiator<CloseT3> {
	                    __safeDI_closeT3Builder(closeT2: closeT2)
	                }
	                return CloseT1(closeT4Builder: closeT4Builder, closeT3Builder: closeT3Builder)
	            }
	            let anyCloseT1Builder = ErasedInstantiator<(), CloseAnyT1> {
	                CloseAnyT1(__safeDI_anyCloseT1Builder(closeT2: nil))
	            }
	            return CloseT2(closeT5Builder: closeT5Builder, anyCloseT1Builder: anyCloseT1Builder)
	        }
	        let closeT2: CloseT2 = __safeDI_closeT2()
	        self.init(closeT2: closeT2)
	    }
	}
	"""

	/// What release 2.4.5 writes for `Feature` in the same run: its imports alone, as `Feature` declares no root.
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
	static let knownIssues: [UInt64: GraphFuzzerCloserNilLabelOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 50
	/// Half of the floor's seeds: the tool accepts all 50 today.
	private static let acceptedSeedFloor = 25
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`). Seed 3:
	/// `Root` holds `CloseT2` lazily, the loop `Sendable`, `CloseT2`'s builder of `CloseT1` erased and `CloseT5`'s plain;
	/// seed 28: `Root` holds an `Instantiator`, `CloseT5`'s builder erased and `CloseT2`'s plain; seed 46: `Root` holds
	/// `CloseT2` by value, the hunt's own wrappers but for erased closers of `CloseT2`.
	private static let reFindingSeeds: [UInt64] = [3, 28, 46]
	/// The floor's seeds whose roots the tool refuses with the fix reverted ("production root tree (kind notLaidOut)").
	private static let seedsRefusedWithTheFixReverted: [UInt64] = [3, 5, 28, 34, 36, 46]
	/// The floor's seeds of the fix's shape that the tool generates with the fix reverted too.
	private static let fixShapeSeedsTheLineGenerates: [UInt64] = [1, 13, 14, 19, 20, 22, 32, 44, 47]
}
