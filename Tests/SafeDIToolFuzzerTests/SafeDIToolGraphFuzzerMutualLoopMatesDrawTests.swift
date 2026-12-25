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

/// The draw of a mutual pair of loop members each lacking the other's builder, read through a mock's deep override
/// (`GraphFuzzerMutualLoopMatesDraw`), judged by `GraphFuzzerMutualLoopMatesOracle`.
struct SafeDIToolGraphFuzzerMutualLoopMatesDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerMutualLoopMatesDraw.draw(seed: seed)
			let second = GraphFuzzerMutualLoopMatesDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerMutualLoopMatesDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerMutualLoopMatesDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerMutualLoopMatesDraw.probePaths(of: first) == GraphFuzzerMutualLoopMatesDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMutualLoopMatesDraw.draw(seed:))
		for mateReceive in GraphFuzzerMutualLoopMatesDraw.MateReceive.allCases {
			for mateErased in [false, true] {
				#expect(draws.contains { $0.mateReceive == mateReceive && $0.mateErased == mateErased }, "receive \(mateReceive) erased \(mateErased)")
			}
			for loopInFeatureModule in [false, true] {
				#expect(draws.contains { $0.mateReceive == mateReceive && $0.loopInFeatureModule == loopInFeatureModule }, "receive \(mateReceive) in feature module \(loopInFeatureModule)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.mateReceive == mateReceive && $0.integration == integration }, "receive \(mateReceive) integration \(integration)")
			}
		}
		for value in [false, true] {
			#expect(draws.contains { $0.loopBeside == value }, "loop beside \(value)")
			#expect(draws.contains { $0.alsoMocksT4 == value }, "also mocks T4 \(value)")
			#expect(draws.contains { $0.membersReversed == value }, "members reversed \(value)")
			#expect(draws.contains { $0.declarationsReversed == value }, "declarations reversed \(value)")
		}
	}

	@Test
	func draw_drawsTheFixShapeAtLeastTheJudgedFloor_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerMutualLoopMatesDraw.draw(seed:))
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerMutualLoopMatesOracle.isAccepted(GraphFuzzerMutualLoopMatesDraw.draw(seed: seed))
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
		try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerMutualLoopMatesDraw.draw(seed:)))
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted every seed of the floor fails: its `T4` a lap further down reads another `T4` than the
		// override (52 of 60), or the mock does not compile ("cannot find 't8Builder' in scope", 8 of 60: seeds 9, 15, 20,
		// 31, 41, 43, 58, 59); with it, each reads the overriding `T4` at both probes, as 2.4.5 does.
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerMutualLoopMatesDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerMutualLoopMatesDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerMutualLoopMatesDraw.draw(seed:))) { draw in
			GraphFuzzerMutualLoopMatesDraw.probePaths(of: draw).map { GraphFuzzerMutualLoopMatesDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// A graph with no probe is not judged and does not pass, and the graphs beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerMutualLoopMatesDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerMutualLoopMatesDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerMutualLoopMatesOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: [GraphFuzzerMutualLoopMatesDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:7:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: [GraphFuzzerMutualLoopMatesDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ servicing: \(GraphFuzzerMutualLoopMatesDraw.draw(seed: Self.oneFilePerModuleSeed).typePrefix)Marking) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:7:42: warning: use of protocol 'M0_Marking' as a type must be written 'any M0_Marking'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerMutualLoopMatesOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerMutualLoopMatesDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `T3`'s mock with `T4`'s builder overridden at `t2Builder.t3Builder.t8Builder.t4Builder`, read at the `T4` that
	/// override's `T8` builds and at the one the `T8` builds that a `T4` a lap further down receives.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_readsTheOverridingT4_whenMutualLoopMembersEachLackTheOthersBuilder() async throws {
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

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t8Builder: T8.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t8Builder: t8Builder
		            )
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t8Builder: T8.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t8Builder = t8Builder
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t8Builder: T8.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t8Builder: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t8Builder, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t2Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t2Builder, __safeDI_entered_t8Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t8Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder(t8Builder: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T2(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder))
		            }
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T8(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, safeDIOverrides: ((Instantiator<T2>, Instantiator<T8>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t2Builder, t8Builder) } else { T4(t2Builder: t2Builder, t8Builder: t8Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration_t8Builder: safeDIOverrides)
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        return T3(t2Builder: t2Builder, t8Builder: t8Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
		            ) {
		                self.t8Builder = t8Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension T8 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? = nil,
		            _ safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t4Builder: t4Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? { __safeDI_storage.t4Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?,
		                safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)?
		            ) {
		                self.t4Builder = t4Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?
		            let safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)?
		        }
		    }
		}

		extension T2 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? = nil,
		            _ safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t3Builder: t3Builder,
		                t4Builder: t4Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? { __safeDI_storage.t4Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t3Builder: T3.SafeDIMockConfiguration,
		                t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?,
		                safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)?
		            ) {
		                self.t3Builder = t3Builder
		                self.t4Builder = t4Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t3Builder: T3.SafeDIMockConfiguration
		            let t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?
		            let safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)?
		        }
		    }
		}

		final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    lazy var configuration: Configuration = make()
		    let make: () -> Configuration
		}
		struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		"""])
		let overridden = "final class Box { var built: AnyObject? }; let box = Box(); let n0 = T3.mock(safeDIOverrides: .init(t2Builder: .init(t3Builder: .init(t8Builder: .init(t4Builder: { t2Builder, t8Builder in let built = T4(t2Builder: t2Builder, t8Builder: t8Builder); box.built = built; return built })))))"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepackage", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": generatedFileHeader]),
				DifferentialValueModule(name: "App", packageName: "apppackage", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe(name: "the T4 the overridden T8 builds", expression: "{ () -> String in \(overridden); return n0.t2Builder.instantiate().t3Builder.instantiate().t8Builder.instantiate().t4Builder.instantiate() === box.built ? \"override\" : \"other\" }()"),
				DifferentialValueProbe(name: "the T4 a lap further down", expression: "{ () -> String in \(overridden); return n0.t2Builder.instantiate().t3Builder.instantiate().t2Builder.instantiate().t4Builder.instantiate().t8Builder.instantiate().t4Builder.instantiate() === box.built ? \"override\" : \"other\" }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	private static let featureSource = """
	import SafeDI

	public protocol Marking: AnyObject {}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable
	public final class T2: Instantiable {
	    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) {
	        self.t3Builder = t3Builder
	        self.t4Builder = t4Builder
	    }

	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let t4Builder: Instantiator<T4>
	}

	@Instantiable(generateMock: true)
	public final class T3: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>) {
	        self.t2Builder = t2Builder
	        self.t8Builder = t8Builder
	    }

	    @Instantiated let t2Builder: Instantiator<T2>
	    @Instantiated let t8Builder: Instantiator<T8>
	}

	@Instantiable
	public final class T8: Instantiable {
	    public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) {
	        self.t4Builder = t4Builder
	        self.t3Builder = t3Builder
	    }

	    @Instantiated let t4Builder: Instantiator<T4>
	    @Instantiated let t3Builder: Instantiator<T3>
	}

	@Instantiable
	public final class T4: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>) {
	        self.t2Builder = t2Builder
	        self.t8Builder = t8Builder
	    }

	    @Received let t2Builder: Instantiator<T2>
	    @Received let t8Builder: Instantiator<T8>
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-15 (`SafeDITool` 2.4.5 from the release's binaries).
	private static let release245AppCode = generatedFileHeader + """
	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension T3 {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            t2Builder: T2.SafeDIMockConfiguration = .init(),
	            t8Builder: T8.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t2Builder: t2Builder,
	                t8Builder: t8Builder
	            )
	        }

	        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
	        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t2Builder: T2.SafeDIMockConfiguration,
	                t8Builder: T8.SafeDIMockConfiguration
	            ) {
	                self.t2Builder = t2Builder
	                self.t8Builder = t8Builder
	            }

	            let t2Builder: T2.SafeDIMockConfiguration
	            let t8Builder: T8.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> T3 {
	        func __safeDI_t2Builder(t8Builder: Instantiator<T8>) -> T2 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t8Builder: t8Builder)
	            }
	            func __safeDI_t3Builder() -> T3 {
	                func __safeDI_t2Builder_received() -> T2 {
	                    let t8Builder = Instantiator<T8>(__safeDI_t8Builder)
	                    return __safeDI_t2Builder(t8Builder: t8Builder)
	                }
	                func __safeDI_t8Builder() -> T8 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	                    let t8Builder = Instantiator<T8>(__safeDI_t8Builder)
	                    func __safeDI_t4Builder() -> T4 {
	                        if let safeDIBuilder = safeDIOverrides.t2Builder.t3Builder.t8Builder.t4Builder { safeDIBuilder(t2Builder, t8Builder) } else { T4(t2Builder: t2Builder, t8Builder: t8Builder) }
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	                    return if let safeDIBuilder = safeDIOverrides.t2Builder.t3Builder.t8Builder.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T8(t4Builder: t4Builder, t3Builder: t3Builder) }
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	                let t8Builder = Instantiator<T8>(__safeDI_t8Builder)
	                return if let safeDIBuilder = safeDIOverrides.t2Builder.t3Builder.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
	            }
	            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	            func __safeDI_t4Builder() -> T4 {
	                if let safeDIBuilder = safeDIOverrides.t2Builder.t4Builder { safeDIBuilder(t2Builder, t8Builder) } else { T4(t2Builder: t2Builder, t8Builder: t8Builder) }
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return if let safeDIBuilder = safeDIOverrides.t2Builder.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T2(t3Builder: t3Builder, t4Builder: t4Builder) }
	        }
	        func __safeDI_t2Builder_received() -> T2 {
	            let t8Builder = Instantiator<T8>(__safeDI_t8Builder_received)
	            return __safeDI_t2Builder(t8Builder: t8Builder)
	        }
	        func __safeDI_t8Builder(t2Builder: Instantiator<T2>) -> T8 {
	            let t8Builder = Instantiator<T8> {
	                __safeDI_t8Builder(t2Builder: t2Builder)
	            }
	            func __safeDI_t4Builder() -> T4 {
	                if let safeDIBuilder = safeDIOverrides.t8Builder.t4Builder { safeDIBuilder(t2Builder, t8Builder) } else { T4(t2Builder: t2Builder, t8Builder: t8Builder) }
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            func __safeDI_t3Builder() -> T3 {
	                func __safeDI_t2Builder() -> T2 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    let t8Builder = Instantiator<T8>(__safeDI_t8Builder_received)
	                    let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	                    func __safeDI_t4Builder() -> T4 {
	                        T4(t2Builder: t2Builder, t8Builder: t8Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t3Builder: t3Builder, t4Builder: t4Builder)
	                }
	                func __safeDI_t8Builder_received() -> T8 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return __safeDI_t8Builder(t2Builder: t2Builder)
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                let t8Builder = Instantiator<T8>(__safeDI_t8Builder_received)
	                return T3(t2Builder: t2Builder, t8Builder: t8Builder)
	            }
	            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	            return if let safeDIBuilder = safeDIOverrides.t8Builder.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T8(t4Builder: t4Builder, t3Builder: t3Builder) }
	        }
	        func __safeDI_t8Builder_received() -> T8 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	            return __safeDI_t8Builder(t2Builder: t2Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	        let t8Builder = Instantiator<T8>(__safeDI_t8Builder_received)
	        return T3(t2Builder: t2Builder, t8Builder: t8Builder)
	    }
	}
	#endif

	#if DEBUG
	extension T3 {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            t8Builder: T8.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t8Builder: t8Builder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t8Builder: T8.SafeDIMockConfiguration,
	                safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
	            ) {
	                self.t8Builder = t8Builder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let t8Builder: T8.SafeDIMockConfiguration
	            let safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension T8 {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? = nil,
	            _ safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t4Builder: t4Builder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? { __safeDI_storage.t4Builder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?,
	                safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)?
	            ) {
	                self.t4Builder = t4Builder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?
	            let safeDIBuilder: ((Instantiator<T4>, Instantiator<T3>) -> T8)?
	        }
	    }
	}

	extension T2 {
	    /// Configuration for how this type is constructed within a mock tree.
	    struct SafeDIMockConfiguration {
	        init(
	            t3Builder: T3.SafeDIMockConfiguration = .init(),
	            t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? = nil,
	            _ safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                t3Builder: t3Builder,
	                t4Builder: t4Builder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
	        var t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)? { __safeDI_storage.t4Builder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                t3Builder: T3.SafeDIMockConfiguration,
	                t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?,
	                safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)?
	            ) {
	                self.t3Builder = t3Builder
	                self.t4Builder = t4Builder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let t3Builder: T3.SafeDIMockConfiguration
	            let t4Builder: ((Instantiator<T2>, Instantiator<T8>) -> T4)?
	            let safeDIBuilder: ((Instantiator<T3>, Instantiator<T4>) -> T2)?
	        }
	    }
	}
	#endif

	"""

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerMutualLoopMatesOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 60
	/// Half of the 60 floor seeds, all of which the tool accepts today.
	private static let acceptedSeedFloor = 30
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// A seed of `reFindingSeeds` run as Bazel runs the tool, so that each module has one generated file, which the checks
	/// that the compile can fail edit once.
	private static let oneFilePerModuleSeed: UInt64 = 0
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`): every
	/// seed of the floor fails with it reverted, these among them.
	private static let reFindingSeeds: [UInt64] = [0, 1, 2, 3, 4, 5, 9, 15, 20, 31]
}
