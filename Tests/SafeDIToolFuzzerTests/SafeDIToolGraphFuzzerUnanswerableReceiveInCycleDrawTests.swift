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

/// The draw of a read only if available, in a loop a production root builds several ways, of a label that only another
/// type above declares (`GraphFuzzerUnanswerableReceiveInCycleDraw`), judged by `GraphFuzzerUnanswerableReceiveInCycleOracle`.
struct SafeDIToolGraphFuzzerUnanswerableReceiveInCycleDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: seed)
			let second = GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerUnanswerableReceiveInCycleDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerUnanswerableReceiveInCycleDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerUnanswerableReceiveInCycleDraw.probePaths(of: first) == GraphFuzzerUnanswerableReceiveInCycleDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:))
		for wrapper in GraphFuzzerUnanswerableReceiveInCycleDraw.LoopWrapper.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.loopWrapper == wrapper }, "fix shape, loop \(wrapper)")
		}
		for cReceive in GraphFuzzerUnanswerableReceiveInCycleDraw.CReceive.allCases {
			for bReceive in GraphFuzzerUnanswerableReceiveInCycleDraw.BReceive.allCases {
				#expect(draws.contains { $0.cReceive == cReceive && $0.bReceive == bReceive }, "C \(cReceive), B \(bReceive)")
			}
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "fix shape, integration \(integration)")
		}
		for declarer in GraphFuzzerUnanswerableReceiveInCycleDraw.Declarer.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.declarer == declarer }, "fix shape, declarer \(declarer)")
			#expect(draws.contains { $0.cReceive == .answerable && $0.declarer == declarer }, "answerable C, declarer \(declarer)")
		}
		// The loop entered from `Root`'s `c` or not, under one `B` or two, declared beside `Root` or in the feature module, in
		// each order, each both ways in graphs of the fix's shape.
		for value in [false, true] {
			#expect(draws.contains { $0.cReceive == .unanswerable && $0.bReceive == .onlyIfAvailable && $0.rootBuildsC == value }, "unanswerable C beneath B reading a only if available, root builds C \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.secondB == value }, "fix shape, second B \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.loopInFeatureModule == value }, "fix shape, loop in feature module \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.rootDeclaresAFirst == value }, "fix shape, root declares a first \(value)")
			#expect(draws.contains { $0.isTheFixShape && !$0.loopInFeatureModule && $0.loopDeclaredFirst == value }, "fix shape, loop declared first \(value)")
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerUnanswerableReceiveInCycleOracle.isAccepted(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: seed))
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
		try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted the tool refuses each seed's root ("production root tree (kind notLaidOut)"); with it, each
		// reads what 2.4.5 reads at every probe: `nil` at each `C`'s `a`, `Root`'s `a` at each `B`'s.
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:))) { draw in
			GraphFuzzerUnanswerableReceiveInCycleDraw.probePaths(of: draw).map { GraphFuzzerUnanswerableReceiveInCycleDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerUnanswerableReceiveInCycleDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerUnanswerableReceiveInCycleOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: [GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: [GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ servicing: \(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed: Self.oneFilePerModuleSeed).typePrefix)Marking) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:11:42: warning: use of protocol 'U1_Marking' as a type must be written 'any U1_Marking'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerUnanswerableReceiveInCycleOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnanswerableReceiveInCycleDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole: each way the loop is built hands `C` `nil` for `a`.
	@Test
	func generate_writesNilForEveryCsA_whenOnlyIfAvailableReceiveInLoopBuiltSeveralWaysReadsLabelDeclaredOnlyInAnotherType() async throws {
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
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_a() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_cBuilder() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            return C(aBuilder: aBuilder, a: nil)
		        }
		        let a: A = __safeDI_a()
		        func __safeDI_inner() -> A {
		            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
		            return A(cBuilder: cBuilder)
		        }
		        func __safeDI_b() -> B {
		            let inner: A = __safeDI_inner()
		            return B(inner: inner, a: a)
		        }
		        let b: B = __safeDI_b()
		        func __safeDI_c() -> C {
		            let aBuilder = Instantiator<A>(__safeDI_a)
		            return C(aBuilder: aBuilder, a: nil)
		        }
		        let c: C = __safeDI_c()
		        self.init(a: a, b: b, c: c)
		    }
		}
		"""])
	}

	/// The fix's smallest graph, its values compared with what release 2.4.5's generated code builds:
	/// `Root()`, read at `C`'s `a` along each way the loop is built and at `B`'s `a`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_passesNilToEveryC_whenOnlyIfAvailableReceiveInLoopBuiltSeveralWaysReadsLabelDeclaredOnlyInAnotherType() async throws {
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
		func read(_ path: String, isOptional: Bool = true) -> String {
			let binding = isOptional ? "guard let read = \(path) else { return \"nil\" }" : "let read = \(path)"
			return "{ () -> String in let node0 = Root(); \(binding); return (read as AnyObject) === node0.a ? \"node0.a\" : \"other\" }()"
		}
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe(name: "Root a cBuilder a", expression: read("node0.a.cBuilder.instantiate().a")),
				DifferentialValueProbe(name: "Root a cBuilder aBuilder cBuilder a", expression: read("node0.a.cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().a")),
				DifferentialValueProbe(name: "Root b inner cBuilder a", expression: read("node0.b.inner.cBuilder.instantiate().a")),
				DifferentialValueProbe(name: "Root c a", expression: read("node0.c.a")),
				DifferentialValueProbe(name: "Root c aBuilder cBuilder a", expression: read("node0.c.aBuilder.instantiate().cBuilder.instantiate().a")),
				DifferentialValueProbe(name: "Root b a", expression: read("node0.b.a")),
			],
			filesToDelete: &filesToDelete,
		)
	}

	private static let featureSource = """
	import SafeDI

	public final class Other: Sendable {
	    public init() {}
	}

	@Instantiable
	public final class A: Instantiable {
	    public init(cBuilder: Instantiator<C>) {
	        self.cBuilder = cBuilder
	    }

	    @Instantiated public let cBuilder: Instantiator<C>
	}

	@Instantiable
	public final class C: Instantiable {
	    public init(aBuilder: Instantiator<A>, a: Other?) {
	        self.aBuilder = aBuilder
	        self.a = a
	    }

	    @Instantiated public let aBuilder: Instantiator<A>
	    @Received(onlyIfAvailable: true) public let a: Other?
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(a: A, b: B, c: C) {
	        self.a = a
	        self.b = b
	        self.c = c
	    }

	    @Instantiated public let a: A
	    @Instantiated public let b: B
	    @Instantiated public let c: C
	}

	@Instantiable
	public final class B: Instantiable {
	    public init(inner: A, a: A?) {
	        self.inner = inner
	        self.a = a
	    }

	    @Instantiated public let inner: A
	    @Received(onlyIfAvailable: true) public let a: A?
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it.
	private static let release245AppCode = generatedFileHeader + """
	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Root {
	    public convenience init() {
	        func __safeDI_a() -> A {
	            func __safeDI_cBuilder() -> C {
	                func __safeDI_aBuilder() -> A {
	                    let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                    return A(cBuilder: cBuilder)
	                }
	                let aBuilder = Instantiator<A>(__safeDI_aBuilder)
	                return C(aBuilder: aBuilder, a: nil)
	            }
	            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	            return A(cBuilder: cBuilder)
	        }
	        let a: A = __safeDI_a()
	        func __safeDI_b() -> B {
	            func __safeDI_inner() -> A {
	                func __safeDI_cBuilder() -> C {
	                    func __safeDI_aBuilder() -> A {
	                        let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                        return A(cBuilder: cBuilder)
	                    }
	                    let aBuilder = Instantiator<A>(__safeDI_aBuilder)
	                    return C(aBuilder: aBuilder, a: nil)
	                }
	                let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                return A(cBuilder: cBuilder)
	            }
	            let inner: A = __safeDI_inner()
	            return B(inner: inner, a: a)
	        }
	        let b: B = __safeDI_b()
	        func __safeDI_c() -> C {
	            func __safeDI_aBuilder() -> A {
	                func __safeDI_cBuilder() -> C {
	                    let aBuilder = Instantiator<A>(__safeDI_aBuilder)
	                    return C(aBuilder: aBuilder, a: nil)
	                }
	                let cBuilder = Instantiator<C>(__safeDI_cBuilder)
	                return A(cBuilder: cBuilder)
	            }
	            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
	            return C(aBuilder: aBuilder, a: nil)
	        }
	        let c: C = __safeDI_c()
	        self.init(a: a, b: b, c: c)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `Feature`.
	private static let release245FeatureCode = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif

	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	///
	/// `Holder` beside `Sibling`, declaring `a` after `middle`: the line refuses the root too, where 2.4.5 generates it
	/// and passes `nil` beneath `Sibling`; declared before `middle`, the shape generates (queue row lbB6-holder-a-after-shared-middle).
	static let knownIssues: [UInt64: GraphFuzzerUnanswerableReceiveInCycleOracle.Outcome] = [
		12: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `U12_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		27: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `U27_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		66: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `U66_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		74: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `U74_Root`: production root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 80
	/// Half of the 76 of the 80 the tool accepts today.
	private static let acceptedSeedFloor = 40
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	/// A seed of `reFindingSeeds` run as Bazel runs the tool, so that each module has one generated file, which the checks
	/// that the compile can fail edit once.
	private static let oneFilePerModuleSeed: UInt64 = 1
	private static let reFindingSeeds: [UInt64] = [1, 3, 4, 6, 7, 9, 13, 14, 15, 16, 17, 18, 22, 24, 26, 29, 30, 32, 35, 37, 40, 44, 47, 48, 49, 51, 52, 55, 56, 57, 58, 68, 75, 77]
}
