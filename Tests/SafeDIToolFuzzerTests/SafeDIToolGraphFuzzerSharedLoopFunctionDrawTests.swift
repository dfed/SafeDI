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

/// The "root builders sharing one loop function" draw (`GraphFuzzerSharedLoopFunctionDraw`): a production root whose
/// builders of one loop share one function, judged by `GraphFuzzerSharedLoopFunctionOracle`.
struct SafeDIToolGraphFuzzerSharedLoopFunctionDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed)
			let second = GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSharedLoopFunctionDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSharedLoopFunctionDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerSharedLoopFunctionDraw.probePaths(of: first) == GraphFuzzerSharedLoopFunctionDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:))
		// Each wrapper builds a copy whose builders share a function, beside each kind of `T6xn`'s read.
		for wrapper in GraphFuzzerSharedLoopFunctionDraw.Wrapper.allCases {
			for t6AliasKind in GraphFuzzerSharedLoopFunctionDraw.ReceiveKind.allCases {
				#expect(draws.contains { draw in draw.t6AliasKind == t6AliasKind && (1...draw.copyCount).contains { copy in draw.sharesALoopFunction(ofCopy: copy) && draw.builders(ofCopy: copy).contains { $0.wrapper == wrapper } } }, "wrapper \(wrapper) read \(t6AliasKind)")
			}
		}
		// Builders of one copy in two wrappers that share a function: plain and erased, and `Sendable` and `Sendable` erased.
		#expect(draws.contains { draw in (1...draw.copyCount).contains { copy in Set(draw.builders(ofCopy: copy).map(\.wrapper)).isSuperset(of: [.instantiator, .erasedInstantiator]) } })
		#expect(draws.contains { draw in (1...draw.copyCount).contains { copy in Set(draw.builders(ofCopy: copy).map(\.wrapper)).isSuperset(of: [.sendableInstantiator, .sendableErasedInstantiator]) } })
		// A `Sendable` builder beside a plain one of the same copy, whose functions stay apart, with and without a pair that
		// shares one.
		#expect(draws.contains { draw in (1...draw.copyCount).contains { copy in Set(draw.builders(ofCopy: copy).map(\.wrapper.isSendable)).count == 2 && !draw.sharesALoopFunction(ofCopy: copy) } })
		#expect(draws.contains { draw in (1...draw.copyCount).contains { copy in Set(draw.builders(ofCopy: copy).map(\.wrapper.isSendable)).count == 2 && draw.sharesALoopFunction(ofCopy: copy) } })
		for kind in [GraphFuzzerSharedLoopFunctionDraw.ReceiveKind.required, .onlyIfAvailable] {
			#expect(draws.contains { $0.t4AliasKind == kind && $0.isTheFixShape }, "T4xn.t3Alias \(kind)")
			#expect(draws.contains { $0.t6BuilderKind == kind && $0.isTheFixShape }, "T4xn.t6Builder \(kind)")
		}
		// Only if available beneath both forms of `t3`.
		#expect(draws.contains { $0.t6AliasKind == .onlyIfAvailable && $0.t5ForwardsOptional && $0.sharesALoopFunction })
		#expect(draws.contains { $0.t6AliasKind == .onlyIfAvailable && !$0.t5ForwardsOptional && $0.sharesALoopFunction })
		for copyCount in 1...3 {
			#expect(draws.contains { $0.copyCount == copyCount && $0.isTheFixShape }, "copies \(copyCount)")
		}
		// A copy whose builders share no function, beside a copy whose builders share one, and alone.
		#expect(draws.contains { draw in draw.isTheFixShape && (1...draw.copyCount).contains { !draw.sharesALoopFunction(ofCopy: $0) } })
		#expect(draws.contains { !$0.sharesALoopFunction })
		// Builders of two copies interleaved.
		#expect(draws.contains { draw in zip(draw.builders, draw.builders.dropFirst()).contains { $0.copy > $1.copy } })
		// Reads across the module boundary and within one module, in one file and a file per copy.
		for loopInFeatureModule in [false, true] {
			for declaresEachCopyInItsOwnFile in [false, true] {
				#expect(draws.contains { $0.isTheFixShape && $0.loopInFeatureModule == loopInFeatureModule && $0.declaresEachCopyInItsOwnFile == declaresEachCopyInItsOwnFile }, "feature \(loopInFeatureModule) own files \(declaresEachCopyInItsOwnFile)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "integration \(integration)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	/// The fix's shape is exactly what the line refuses: with the fix reverted, the tool refused these seeds' roots and
	/// generated every other seed's, recorded once on this head with the production root's
	/// `nestsLoopMembersWhereReadsResolveOtherwise: true` removed (`outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`).
	@Test
	func draw_drawsTheFixsShape_exactlyInTheSeedsTheLineRefuses() {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { GraphFuzzerSharedLoopFunctionDraw.draw(seed: $0).isTheFixShape }
		#expect(seeds == Self.seedsRefusedWithTheFixReverted)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSharedLoopFunctionOracle.isAccepted(GraphFuzzerSharedLoopFunctionDraw.draw(seed: seed))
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
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: seeds.map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:)))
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
		// With the fix's two lines reverted (the production root's `nestsLoopMembersWhereReadsResolveOtherwise: true` in
		// DependencyTreeGenerator+NodeRecords.swift and its step in TypeKeyBody.swift), the tool refuses each of these
		// seeds' roots ("production root tree (kind notLaidOut)"); with the fix, each is generated, compiles, and reads
		// `tttt` for each builder.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:))) { draw in
			GraphFuzzerSharedLoopFunctionDraw.probePaths(of: draw).map { GraphFuzzerSharedLoopFunctionDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// A graph with no probe is not judged: it does not pass and does not count toward the judged floor, and the graphs
	/// beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerSharedLoopFunctionDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerSharedLoopFunctionOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: [GraphFuzzerSharedLoopFunctionDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate let brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:36: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: [GraphFuzzerSharedLoopFunctionDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate protocol DrawsAWarningOnPurpose {}\nprivate func drawsAWarningOnPurpose(_ value: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:12:46: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerSharedLoopFunctionOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSharedLoopFunctionDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// two builders of one loop's `T5x1`, the loop in `Feature` and `Root` in `App`. The two builders share one function,
	/// whose read of `t3Alias` from inside `T6x1` resolves otherwise at the loop sibling `T4x1`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_readsTheForwardedT3_whenTwoRootBuildersOfALoopInTheFeatureModuleShareOneFunction() async throws {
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

	/// The four routes through the loop from each builder, as the draw's probe takes them.
	private static let fixProbe = "{ () -> String in let root = Root(); let forwarded = T3x1(); let other = T3x1(); return [root.t1Builder1, root.t5Builder1].map { builder in let t5 = builder.instantiate(forwarded); let t4 = t5.t4Builder.instantiate(other); let t6 = t4.t6Builder?.instantiate(nil); let mate = t6?.t4Builder.instantiate(other); return [t4.t3Alias === other, t6?.t3Alias === forwarded, t5.t6Builder.instantiate(nil).t3Alias === forwarded, mate?.t6Builder?.instantiate(t5).t3Alias === forwarded].map { $0 ? \"t\" : \"f\" }.joined() }.joined(separator: \" \") }()"

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class T3x1: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class T5x1: Instantiable {
	    public init(t3: T3x1, t4Builder: Instantiator<T4x1>, t6Builder: Instantiator<T6x1>, t5: T4x1?) { self.t3 = t3; self.t4Builder = t4Builder; self.t6Builder = t6Builder; self.t5 = t5 }
	    @Received(onlyIfAvailable: true) public let t5: T4x1?
	    @Forwarded public let t3: T3x1
	    @Instantiated public let t4Builder: Instantiator<T4x1>
	    @Instantiated public let t6Builder: Instantiator<T6x1>
	}

	@Instantiable
	public final class T4x1: Instantiable {
	    public init(t3: T3x1, t3Alias: T3x1, t6Builder: Instantiator<T6x1>?) { self.t3 = t3; self.t3Alias = t3Alias; self.t6Builder = t6Builder }
	    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x1.self) public let t3Alias: T3x1
	    @Forwarded public let t3: T3x1
	    @Received(onlyIfAvailable: true) public let t6Builder: Instantiator<T6x1>?
	}

	@Instantiable
	public final class T6x1: Instantiable {
	    public init(t5: T5x1?, t3Builder: Instantiator<T3x1>, t3Alias: T3x1?, t4Builder: Instantiator<T4x1>) { self.t5 = t5; self.t3Builder = t3Builder; self.t3Alias = t3Alias; self.t4Builder = t4Builder }
	    @Forwarded public let t5: T5x1?
	    @Instantiated public let t3Builder: Instantiator<T3x1>
	    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x1.self, onlyIfAvailable: true) public let t3Alias: T3x1?
	    @Received public let t4Builder: Instantiator<T4x1>
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t1Builder1: Instantiator<T5x1>, t5Builder1: Instantiator<T5x1>) { self.t1Builder1 = t1Builder1; self.t5Builder1 = t5Builder1 }
	    @Instantiated public let t1Builder1: Instantiator<T5x1>
	    @Instantiated public let t5Builder1: Instantiator<T5x1>
	}
	"""

	/// What the fixed tool generates for `App`: both builders call one function, `__safeDI_t1Builder1`.
	private static let fixedAppCode = generatedFileHeader + """
	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
	            func __safeDI_make_t4Builder() -> Instantiator<T4x1> {
	                Instantiator<T4x1> {
	                    __safeDI_t4Builder(t3: $0, t6Builder: __safeDI_make_t6Builder())
	                }
	            }
	            func __safeDI_make_t6Builder() -> Instantiator<T6x1> {
	                Instantiator<T6x1> {
	                    __safeDI_t6Builder(t5: $0, t3: t3, t4Builder: __safeDI_make_t4Builder())
	                }
	            }
	            let t4Builder = __safeDI_make_t4Builder()
	            let t6Builder = __safeDI_make_t6Builder()
	            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
	        }
	        func __safeDI_t4Builder(t3: T3x1, t6Builder: Instantiator<T6x1>?) -> T4x1 {
	            let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
	            return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
	        }
	        func __safeDI_t6Builder(t5: T5x1?, t3: T3x1?, t4Builder: Instantiator<T4x1>) -> T6x1 {
	            let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
	            let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
	            return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
	        }
	        func __safeDI_t3Builder() -> T3x1 {
	            T3x1()
	        }
	        let t1Builder1 = Instantiator<T5x1> {
	            __safeDI_t1Builder1(t3: $0)
	        }
	        let t5Builder1 = Instantiator<T5x1> {
	            __safeDI_t1Builder1(t3: $0)
	        }
	        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
	private static let release245AppCode = generatedFileHeader + """
	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
	            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
	                let t6Builder = Instantiator<T6x1> {
	                    __safeDI_t6Builder(t5: $0)
	                }
	                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
	                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
	            }
	            let t4Builder = Instantiator<T4x1> {
	                __safeDI_t4Builder(t3: $0)
	            }
	            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
	                let t4Builder = Instantiator<T4x1> {
	                    __safeDI_t4Builder(t3: $0)
	                }
	                func __safeDI_t3Builder() -> T3x1 {
	                    T3x1()
	                }
	                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
	                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
	                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
	            }
	            let t6Builder = Instantiator<T6x1> {
	                __safeDI_t6Builder(t5: $0)
	            }
	            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
	        }
	        let t1Builder1 = Instantiator<T5x1> {
	            __safeDI_t1Builder1(t3: $0)
	        }
	        func __safeDI_t5Builder1(t3: T3x1) -> T5x1 {
	            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
	                let t6Builder = Instantiator<T6x1> {
	                    __safeDI_t6Builder(t5: $0)
	                }
	                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
	                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
	            }
	            let t4Builder = Instantiator<T4x1> {
	                __safeDI_t4Builder(t3: $0)
	            }
	            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
	                let t4Builder = Instantiator<T4x1> {
	                    __safeDI_t4Builder(t3: $0)
	                }
	                func __safeDI_t3Builder() -> T3x1 {
	                    T3x1()
	                }
	                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
	                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
	                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
	            }
	            let t6Builder = Instantiator<T6x1> {
	                __safeDI_t6Builder(t5: $0)
	            }
	            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
	        }
	        let t5Builder1 = Instantiator<T5x1> {
	            __safeDI_t5Builder1(t3: $0)
	        }
	        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1)
	    }
	}
	"""

	/// What release 2.4.5 wrote for `Feature` in the same run: its imports alone, as `Feature` declares no root.
	private static let release245FeatureCode = generatedFileHeader + "#if canImport(SafeDI)\nimport SafeDI\n#endif\n\n"

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerSharedLoopFunctionOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 50
	/// Half of the 50 of the 50 the tool accepts today.
	private static let acceptedSeedFloor = 25
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	/// Seed 0: `T6xn` reads `t3Alias` only if available, two erased builders share a function, two `Sendable` ones share
	/// another, and a `Sendable` and an erased builder of a third copy stay apart; seed 1: `T6xn` reads `t3Alias` of the
	/// optional form, and two `Sendable` builders share each of three copies' functions, an erased one apart; seed 2: `T6xn`
	/// reads `t3Alias` required, an erased and a plain builder share one function, and two `Sendable` ones another.
	private static let reFindingSeeds: [UInt64] = [0, 1, 2]
	/// The floor's seeds whose roots the tool refuses with the fix reverted ("production root tree (kind notLaidOut)"):
	/// 37 of the 50, every seed whose builders share a loop function; the 13 others, whose copies each hold one builder or
	/// a `Sendable` and a plain one, are generated with the fix reverted too.
	private static let seedsRefusedWithTheFixReverted: [UInt64] = [0, 1, 2, 4, 5, 7, 9, 10, 12, 13, 14, 15, 17, 19, 20, 22, 23, 24, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 39, 40, 41, 43, 45, 46, 47, 49]
}
