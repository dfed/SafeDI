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
		// Mocks of the fix's shape, read through a renamed alias, so that a probe judges them.
		#expect(draws.contains { $0.generatesMocks && $0.isTheFixShape })
		#expect(draws.contains { !$0.generatesMocks && $0.isTheFixShape })
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.integration == integration && $0.isTheFixShape }, "integration \(integration)")
		}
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

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: seeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:)))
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
		// With the fix reverted, the tool refuses each of these graphs: "@Received property `lazyAliasStore:
		// LazilyInstantiated<LazyAliasStore>?` cannot be received inside a `@Sendable` function", naming the row's renamed
		// read. With the fix, the screen's function takes the store's instance, and each row reads the store the root built.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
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
		let outcomes = try await GraphFuzzerLazyCycleAliasInSendableBuilderOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerLazyCycleAliasInSendableBuilderDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerLazyCycleAliasInSendableBuilderDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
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

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// the row, built in the screen's `Sendable` builder, reads the store the root built, which the screen's function takes
	/// as an instance (`lazyAliasStore.instance`) where the line read the wrapper inside the builder and refused the graph.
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
			probes: [DifferentialValueProbe("LazyAliasRoot()")],
			filesToDelete: &filesToDelete,
		)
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

	    public nonisolated var probedAlias: LazyAliasStore? {
	        lazyAliasStoreAlias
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
	private static let fixedAppCode = generatedFileHeader + """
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

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
	private static let release245AppCode = generatedFileHeader + """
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
	private static let release245FeatureCode = generatedFileHeader + "#if canImport(SafeDI)\nimport SafeDI\n#endif\n\n"

	/// The seeds that fail today, each with how. Every one is a plain `Instantiator` of the row with mocks generated, which
	/// the line refuses and 2.4.5 generates and compiles (`Tests/GraphFuzzerFindings.md`, row lz-alias-mock-plain).
	static let knownIssues: [UInt64: GraphFuzzerLazyCycleAliasInSendableBuilderOracle.Outcome] = Dictionary(uniqueKeysWithValues: [1, 2, 3, 5, 21, 22, 30].map { seed in
		(UInt64(seed), .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S\(seed)_LazyAliasRoot`: mock built after records refused (notLaidOut). Please file an issue with this graph."))
	})

	// MARK: Private

	/// Enough seeds that the fix's shape is drawn at least `judgedSeedFloor` times (27 times today).
	private static let floorSeedCount: UInt64 = 40
	/// Half of the 33 of the 40 the tool accepts today.
	private static let acceptedSeedFloor = 16
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// Ten of the 27 seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`):
	/// both builders, both holds of the screen, mocks and both integrations. The first is run as Bazel runs it, so that the
	/// firing tests edit the one file it generates for `App`.
	private static let reFindingSeeds: [UInt64] = [6, 4, 8, 9, 10, 11, 12, 13, 14, 17]
}
