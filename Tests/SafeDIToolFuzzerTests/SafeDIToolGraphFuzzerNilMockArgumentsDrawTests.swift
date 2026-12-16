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

/// The draw of a public mock whose `@Sendable` function or actor argument builds a type another parent builds too
/// (`GraphFuzzerNilMockArgumentsDraw`), judged by `GraphFuzzerNilMockArgumentsOracle`.
struct SafeDIToolGraphFuzzerNilMockArgumentsDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerNilMockArgumentsDraw.draw(seed: seed)
			let second = GraphFuzzerNilMockArgumentsDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerNilMockArgumentsDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerNilMockArgumentsDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerNilMockArgumentsDraw.probePaths(of: first) == GraphFuzzerNilMockArgumentsDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerNilMockArgumentsDraw.draw(seed:))
		let extractions = GraphFuzzerNilMockArgumentsDraw.Edge.allCases.filter(\.isExtraction)
		// Each extraction on each path, beside each edge on the other path.
		for extraction in extractions {
			for other in GraphFuzzerNilMockArgumentsDraw.Edge.allCases {
				#expect(draws.contains { $0.edgeA == extraction && $0.edgeB == other }, "A \(extraction) beside B \(other)")
				#expect(draws.contains { $0.edgeB == extraction && $0.edgeA == other }, "B \(extraction) beside A \(other)")
			}
		}
		// The fix's four shapes: two `SendableInstantiator` parents (the whole-configuration local), an actor's argument beside
		// an instantiator, two actors' arguments two levels deep, and an extraction start a second parent builds outside it.
		#expect(draws.contains { $0.edgeA == .sendableInstantiator && $0.edgeB == .sendableInstantiator && !$0.pathAIsTwoDeep && $0.xBuildsLeaf })
		#expect(draws.contains { $0.edgeA == .actor && $0.edgeB == .instantiator && !$0.pathAIsTwoDeep && $0.xBuildsLeaf })
		#expect(draws.contains { $0.edgeA == .actor && $0.edgeB == .actor && $0.pathAIsTwoDeep && $0.pathAEdgeIsFirst })
		#expect(draws.contains { $0.edgeA == .sendableInstantiator && $0.edgeB == .actor && $0.pathAIsTwoDeep && $0.pathAEdgeIsFirst })
		// Each other choice both ways in graphs of the fix's shape.
		for value in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.pathAIsTwoDeep == value }, "fix shape, two deep \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.pathAIsTwoDeep && $0.pathAEdgeIsFirst == value }, "fix shape, edge first \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.xTakesDefault == value }, "fix shape, X takes a default \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.xBuildsLeaf == value }, "fix shape, X builds Leaf \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.rootDeclaresBFirst == value }, "fix shape, B declared first \(value)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "fix shape, integration \(integration)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerNilMockArgumentsOracle.isAccepted(GraphFuzzerNilMockArgumentsDraw.draw(seed: seed))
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
			// A graph whose every path is through an actor has no probe: compiled, and not judged.
			let unjudged: GraphFuzzerNilMockArgumentsOracle.Outcome = GraphFuzzerNilMockArgumentsDraw.probePaths(of: GraphFuzzerNilMockArgumentsDraw.draw(seed: seed)).isEmpty ? .noProbes : .passed
			#expect(outcome == Self.knownIssues[seed] ?? unjudged, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// A draw whose oracle judges nothing of the fix's shape fails here. It reads the same batch as the test above, compiled
	/// once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		let judgedFixShapeCount = zip(UInt64(0)..<Self.floorSeedCount, outcomes).count { GraphFuzzerNilMockArgumentsDraw.draw(seed: $0.0).isTheFixShape && $0.1.isJudged }
		#expect(judgedFixShapeCount >= Self.judgedSeedFloor, "\(judgedFixShapeCount) of the fix's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerNilMockArgumentsDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted (line 374), seeds 28, 33, 37, 43, 52, 67, 77 and 81 do not compile: a body that places `X`
		// passes `nil` for a local another body extracts ("'nil' requires a contextual type", or "'nil' is not compatible with
		// expected argument type '__safeDI_App_N28_X_MockConfiguration'"), and 91 is refused ("mock built after records refused
		// (notLaidOut)"). With it, each reads what 2.4.5 reads at every probe. Seed 40, refused so too, compiles with the fix but
		// has no probe (both paths through actors), so it is left out here.
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilMockArgumentsDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerNilMockArgumentsDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilMockArgumentsDraw.draw(seed:))) { draw in
			GraphFuzzerNilMockArgumentsDraw.probePaths(of: draw).map { GraphFuzzerNilMockArgumentsDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilMockArgumentsDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerNilMockArgumentsDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerNilMockArgumentsOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [GraphFuzzerNilMockArgumentsDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Kit: Kit.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: [GraphFuzzerNilMockArgumentsDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ servicing: \(GraphFuzzerNilMockArgumentsDraw.draw(seed: Self.oneFilePerModuleSeed).typePrefix)Marking) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Kit: Kit.swift:11:42: warning: use of protocol 'N0_Marking' as a type must be written 'any N0_Marking'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerNilMockArgumentsOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilMockArgumentsDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `Root`'s mock with `Leaf` overridden beneath `B1`'s `X`, read beneath `B1`'s `X` and `A1`'s, two `SendableInstantiator`s
	/// that each build `X` in a `@Sendable` function reading the whole configuration's local.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_readsTheOverridingLeafOnlyBeneathItsPath_whenSendableInstantiatorsOfTwoParentsBuildOneType() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": Self.kitSource]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Kit"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Kit)
		import Kit
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            a1: __safeDI_App_A1_MockConfiguration = .init(),
		            b1: __safeDI_App_B1_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a1: a1,
		                b1: b1
		            )
		        }

		        public var a1: __safeDI_App_A1_MockConfiguration { __safeDI_storage.a1 }
		        public var b1: __safeDI_App_B1_MockConfiguration { __safeDI_storage.b1 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a1: __safeDI_App_A1_MockConfiguration,
		                b1: __safeDI_App_B1_MockConfiguration
		            ) {
		                self.a1 = a1
		                self.b1 = b1
		            }

		            let a1: __safeDI_App_A1_MockConfiguration
		            let b1: __safeDI_App_B1_MockConfiguration
		        }
		    }

		    public static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        @Sendable nonisolated func __safeDI_x(__safeDI_x__safeDIBuilder: (@Sendable (Leaf) -> X)?, safeDIOverrides: __safeDI_App_X_MockConfiguration) -> X {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return X.__safeDI_init(leaf: leaf, safeDIBuilder: __safeDI_x__safeDIBuilder)
		        }
		        func __safeDI_a1(safeDIOverrides: __safeDI_App_A1_MockConfiguration) -> A1 {
		            let __safeDI_x__safeDIBuilder = safeDIOverrides.x.safeDIBuilder
		            let __safeDI_x__overrides = safeDIOverrides.x
		            let x = SendableInstantiator<X> {
		                __safeDI_x(__safeDI_x__safeDIBuilder: __safeDI_x__safeDIBuilder, safeDIOverrides: __safeDI_x__overrides)
		            }
		            return A1.__safeDI_init(x: x, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let a1: A1 = __safeDI_a1(safeDIOverrides: safeDIOverrides.a1)
		        func __safeDI_b1(safeDIOverrides: __safeDI_App_B1_MockConfiguration) -> B1 {
		            let __safeDI_x__safeDIBuilder = safeDIOverrides.x.safeDIBuilder
		            let __safeDI_x__overrides = safeDIOverrides.x
		            let x = SendableInstantiator<X> {
		                __safeDI_x(__safeDI_x__safeDIBuilder: __safeDI_x__safeDIBuilder, safeDIOverrides: __safeDI_x__overrides)
		            }
		            return B1.__safeDI_init(x: x, safeDIBuilder: safeDIOverrides.safeDIBuilder)
		        }
		        let b1: B1 = __safeDI_b1(safeDIOverrides: safeDIOverrides.b1)
		        return Root(a1: a1, b1: b1)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `X` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_X_MockConfiguration: Sendable {
		    public init(
		        leaf: (@Sendable () -> Leaf)? = nil,
		        _ safeDIBuilder: (@Sendable (Leaf) -> X)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            leaf: leaf,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (Leaf) -> X)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            leaf: (@Sendable () -> Leaf)?,
		            safeDIBuilder: (@Sendable (Leaf) -> X)?
		        ) {
		            self.leaf = leaf
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let leaf: (@Sendable () -> Leaf)?
		        let safeDIBuilder: (@Sendable (Leaf) -> X)?
		    }
		}

		extension X {
		    static func __safeDI_init(leaf: Leaf, safeDIBuilder: (@Sendable (Leaf) -> X)?) -> X {
		        if let safeDIBuilder { safeDIBuilder(leaf) } else { X(leaf: leaf) }
		    }
		}

		/// Configuration for how `A1` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_A1_MockConfiguration {
		    public init(
		        x: __safeDI_App_X_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<X>) -> A1)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            x: x,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var x: __safeDI_App_X_MockConfiguration { __safeDI_storage.x }
		    /// Overrides how `A1` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<X>) -> A1)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            x: __safeDI_App_X_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<X>) -> A1)?
		        ) {
		            self.x = x
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let x: __safeDI_App_X_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<X>) -> A1)?
		    }
		}

		extension A1 {
		    static func __safeDI_init(x: SendableInstantiator<X>, safeDIBuilder: ((SendableInstantiator<X>) -> A1)?) -> A1 {
		        if let safeDIBuilder { safeDIBuilder(x) } else { A1(x: x) }
		    }
		}

		/// Configuration for how `B1` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_B1_MockConfiguration {
		    public init(
		        x: __safeDI_App_X_MockConfiguration = .init(),
		        _ safeDIBuilder: ((SendableInstantiator<X>) -> B1)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            x: x,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var x: __safeDI_App_X_MockConfiguration { __safeDI_storage.x }
		    /// Overrides how `B1` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: ((SendableInstantiator<X>) -> B1)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage {
		        init(
		            x: __safeDI_App_X_MockConfiguration,
		            safeDIBuilder: ((SendableInstantiator<X>) -> B1)?
		        ) {
		            self.x = x
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let x: __safeDI_App_X_MockConfiguration
		        let safeDIBuilder: ((SendableInstantiator<X>) -> B1)?
		    }
		}

		extension B1 {
		    static func __safeDI_init(x: SendableInstantiator<X>, safeDIBuilder: ((SendableInstantiator<X>) -> B1)?) -> B1 {
		        if let safeDIBuilder { safeDIBuilder(x) } else { B1(x: x) }
		    }
		}
		#endif

		"""])
		let overridden = "Root.mock(safeDIOverrides: .init(b1: .init(x: .init(leaf: { marked }))))"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Kit", packageName: "kitpkg", fixtureFiles: ["Kit.swift": Self.kitSource], generatedFiles: ["Kit.swift": Self.release245KitCode]),
				DifferentialValueModule(name: "App", packageName: "apppkg", dependencyModuleNames: ["Kit"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe(name: "B1's X's Leaf", expression: "{ () -> String in let marked = Leaf(); return \(overridden).b1.x.instantiate().leaf === marked ? \"override\" : \"other\" }()"),
				DifferentialValueProbe(name: "A1's X's Leaf", expression: "{ () -> String in let marked = Leaf(); return \(overridden).a1.x.instantiate().leaf === marked ? \"override\" : \"other\" }()"),
				DifferentialValueProbe(name: "A1's X and B1's X", expression: "{ () -> String in let root = Root.mock(); return root.a1.x.instantiate() === root.b1.x.instantiate() ? \"one\" : \"two\" }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	private static let kitSource = """
	import SafeDI

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
	    public init() {}
	}
	"""

	private static let appSource = """
	import Kit
	import SafeDI

	@Instantiable
	public final class X: Instantiable, @unchecked Sendable {
	    public init(leaf: Leaf) {
	        self.leaf = leaf
	    }

	    @Instantiated public let leaf: Leaf
	}

	@Instantiable
	public final class A1: Instantiable, @unchecked Sendable {
	    public init(x: SendableInstantiator<X>) {
	        self.x = x
	    }

	    @Instantiated public let x: SendableInstantiator<X>
	}

	@Instantiable
	public final class B1: Instantiable, @unchecked Sendable {
	    public init(x: SendableInstantiator<X>) {
	        self.x = x
	    }

	    @Instantiated public let x: SendableInstantiator<X>
	}

	@Instantiable(generateMock: .public)
	public final class Root: Instantiable, @unchecked Sendable {
	    public init(a1: A1, b1: B1) {
	        self.a1 = a1
	        self.b1 = b1
	    }

	    @Instantiated public let a1: A1
	    @Instantiated public let b1: B1
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it
	/// (`--module-name`, `--package-name`, `Kit`'s `.safedi` listed), on 2026-12-15.
	private static let release245AppCode = """
	// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
	// Any modifications made to this file will be overwritten on subsequent builds.
	// Please refrain from editing this file directly.

	#if canImport(Kit)
	import Kit
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            a1: __safeDI_App_A1_MockConfiguration = .init(),
	            b1: __safeDI_App_B1_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                a1: a1,
	                b1: b1
	            )
	        }

	        public var a1: __safeDI_App_A1_MockConfiguration { __safeDI_storage.a1 }
	        public var b1: __safeDI_App_B1_MockConfiguration { __safeDI_storage.b1 }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                a1: __safeDI_App_A1_MockConfiguration,
	                b1: __safeDI_App_B1_MockConfiguration
	            ) {
	                self.a1 = a1
	                self.b1 = b1
	            }

	            let a1: __safeDI_App_A1_MockConfiguration
	            let b1: __safeDI_App_B1_MockConfiguration
	        }
	    }

	    public static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        Root.__safeDI_mock(safeDIOverrides: safeDIOverrides)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> Root {
	        func __safeDI_a1() -> A1 {
	            let __safeDI_x__a1_x_leaf_safeDIBuilder = safeDIOverrides.a1.x.leaf
	            let __safeDI_x__safeDIBuilder = safeDIOverrides.a1.x.safeDIBuilder
	            @Sendable nonisolated func __safeDI_x() -> X {
	                let leaf = if let safeDIBuilder = __safeDI_x__a1_x_leaf_safeDIBuilder { safeDIBuilder() } else { Leaf() }
	                return X.__safeDI_init(leaf: leaf, safeDIBuilder: __safeDI_x__safeDIBuilder)
	            }
	            let x = SendableInstantiator<X>(__safeDI_x)
	            return A1.__safeDI_init(x: x, safeDIBuilder: safeDIOverrides.a1.safeDIBuilder)
	        }
	        let a1: A1 = __safeDI_a1()
	        func __safeDI_b1() -> B1 {
	            let __safeDI_x__b1_x_leaf_safeDIBuilder = safeDIOverrides.b1.x.leaf
	            let __safeDI_x__safeDIBuilder = safeDIOverrides.b1.x.safeDIBuilder
	            @Sendable nonisolated func __safeDI_x() -> X {
	                let leaf = if let safeDIBuilder = __safeDI_x__b1_x_leaf_safeDIBuilder { safeDIBuilder() } else { Leaf() }
	                return X.__safeDI_init(leaf: leaf, safeDIBuilder: __safeDI_x__safeDIBuilder)
	            }
	            let x = SendableInstantiator<X>(__safeDI_x)
	            return B1.__safeDI_init(x: x, safeDIBuilder: safeDIOverrides.b1.safeDIBuilder)
	        }
	        let b1: B1 = __safeDI_b1()
	        return Root(a1: a1, b1: b1)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `X` is constructed within the public mock trees of module `App`.
	nonisolated public struct __safeDI_App_X_MockConfiguration {
	    public init(
	        leaf: (@Sendable () -> Leaf)? = nil,
	        _ safeDIBuilder: (@Sendable (Leaf) -> X)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            leaf: leaf,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
	    /// Overrides how `X` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (Leaf) -> X)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            leaf: (@Sendable () -> Leaf)?,
	            safeDIBuilder: (@Sendable (Leaf) -> X)?
	        ) {
	            self.leaf = leaf
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let leaf: (@Sendable () -> Leaf)?
	        let safeDIBuilder: (@Sendable (Leaf) -> X)?
	    }
	}

	extension X {
	    static func __safeDI_init(leaf: Leaf, safeDIBuilder: (@Sendable (Leaf) -> X)?) -> X {
	        if let safeDIBuilder { safeDIBuilder(leaf) } else { X(leaf: leaf) }
	    }
	}

	/// Configuration for how `A1` is constructed within the public mock trees of module `App`.
	nonisolated public struct __safeDI_App_A1_MockConfiguration {
	    public init(
	        x: __safeDI_App_X_MockConfiguration = .init(),
	        _ safeDIBuilder: ((SendableInstantiator<X>) -> A1)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            x: x,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var x: __safeDI_App_X_MockConfiguration { __safeDI_storage.x }
	    /// Overrides how `A1` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((SendableInstantiator<X>) -> A1)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            x: __safeDI_App_X_MockConfiguration,
	            safeDIBuilder: ((SendableInstantiator<X>) -> A1)?
	        ) {
	            self.x = x
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let x: __safeDI_App_X_MockConfiguration
	        let safeDIBuilder: ((SendableInstantiator<X>) -> A1)?
	    }
	}

	extension A1 {
	    static func __safeDI_init(x: SendableInstantiator<X>, safeDIBuilder: ((SendableInstantiator<X>) -> A1)?) -> A1 {
	        if let safeDIBuilder { safeDIBuilder(x) } else { A1(x: x) }
	    }
	}

	/// Configuration for how `B1` is constructed within the public mock trees of module `App`.
	nonisolated public struct __safeDI_App_B1_MockConfiguration {
	    public init(
	        x: __safeDI_App_X_MockConfiguration = .init(),
	        _ safeDIBuilder: ((SendableInstantiator<X>) -> B1)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            x: x,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var x: __safeDI_App_X_MockConfiguration { __safeDI_storage.x }
	    /// Overrides how `B1` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: ((SendableInstantiator<X>) -> B1)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            x: __safeDI_App_X_MockConfiguration,
	            safeDIBuilder: ((SendableInstantiator<X>) -> B1)?
	        ) {
	            self.x = x
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let x: __safeDI_App_X_MockConfiguration
	        let safeDIBuilder: ((SendableInstantiator<X>) -> B1)?
	    }
	}

	extension B1 {
	    static func __safeDI_init(x: SendableInstantiator<X>, safeDIBuilder: ((SendableInstantiator<X>) -> B1)?) -> B1 {
	        if let safeDIBuilder { safeDIBuilder(x) } else { B1(x: x) }
	    }
	}
	#endif

	"""

	/// What release 2.4.5 wrote for `Kit` in the same run.
	private static let release245KitCode = """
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
	/// Each is refused on line 374 as with the fix: a public mock whose extraction holds `X` is laid out from records and then
	/// refused as not `Sendable`, where 2.4.5 generates it (the "(sendable)" refusal the fix's family run found on the line
	/// too), a queue row of its own.
	static let knownIssues: [UInt64: GraphFuzzerNilMockArgumentsOracle.Outcome] = [
		32: .rejected(causeLine: "App.swift:40:1: error: SafeDI cannot yet generate code for `N32_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		53: .rejected(causeLine: "App.swift:33:1: error: SafeDI cannot yet generate code for `N53_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		56: .rejected(causeLine: "App.swift:31:1: error: SafeDI cannot yet generate code for `N56_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		62: .rejected(causeLine: "App.swift:31:1: error: SafeDI cannot yet generate code for `N62_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		65: .rejected(causeLine: "App.swift:31:1: error: SafeDI cannot yet generate code for `N65_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		80: .rejected(causeLine: "App.swift:31:1: error: SafeDI cannot yet generate code for `N80_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
		89: .rejected(causeLine: "App.swift:33:1: error: SafeDI cannot yet generate code for `N89_Root`: mock built after records refused (sendable). Please file an issue with this graph."),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 100
	/// Half of the 93 of the 100 the tool accepts today.
	private static let acceptedSeedFloor = 46
	/// The floor on the graphs of the fix's shape whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the
	/// pins").
	private static let judgedSeedFloor = 10
	/// A seed whose `Kit` has one generated file, which the checks that the compile can fail edit once.
	private static let oneFilePerModuleSeed: UInt64 = 0
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [28, 33, 37, 43, 52, 67, 77, 81, 91]
}
