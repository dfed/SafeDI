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

/// The draw of a member of a mock root's loop that the root binds nowhere and a level beneath it binds
/// (`GraphFuzzerRootLoopMemberDraw`), judged by `GraphFuzzerRootLoopMemberOracle`.
struct SafeDIToolGraphFuzzerRootLoopMemberDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerRootLoopMemberDraw.draw(seed: seed)
			let second = GraphFuzzerRootLoopMemberDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerRootLoopMemberDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerRootLoopMemberDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerRootLoopMemberDraw.probePaths(of: first) == GraphFuzzerRootLoopMemberDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerRootLoopMemberDraw.draw(seed:))
		let fixShapes = draws.filter(\.isTheFixShape)
		for loopIsSendable in [false, true] {
			#expect(fixShapes.contains { $0.loopIsSendable == loopIsSendable }, "fix shape, loop Sendable \(loopIsSendable)")
		}
		for levelForm in GraphFuzzerRootLoopMemberDraw.LevelForm.allCases {
			#expect(fixShapes.contains { $0.levelForm == levelForm }, "fix shape, level \(levelForm)")
		}
		for cBuilderForm in GraphFuzzerRootLoopMemberDraw.CBuilderForm.allCases {
			#expect(draws.contains { $0.cBuilderForm == cBuilderForm }, "C's bBuilder \(cBuilderForm)")
		}
		for depth in 0...2 {
			#expect(fixShapes.contains { $0.depth == depth }, "fix shape, depth \(depth)")
		}
		for value in [false, true] {
			#expect(fixShapes.contains { $0.renamed == value }, "fix shape, renamed \(value)")
			#expect(fixShapes.contains { $0.rootAbove == value }, "fix shape, root above \(value)")
			#expect(fixShapes.contains { $0.cGeneratesMock == value }, "fix shape, C generates a mock \(value)")
			#expect(fixShapes.contains { $0.rootAbove && $0.rootInAppModule == value }, "fix shape, Root in App \(value)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(fixShapes.contains { $0.integration == integration }, "fix shape, integration \(integration)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerRootLoopMemberOracle.isAccepted(GraphFuzzerRootLoopMemberDraw.draw(seed: seed))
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

	/// A draw whose oracle judges nothing, or nothing of the fix's shape, fails here. It reads the same batch as the test
	/// above, compiled once.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_judgeAtLeastTheFloor_inTheFloorsSeeds() async throws {
		let outcomes = try await Self.floorOutcomes.value
		let judgedCount = outcomes.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(Self.floorSeedCount) judged")
		let judgedFixShapeCount = zip(UInt64(0)..<Self.floorSeedCount, outcomes).count { GraphFuzzerRootLoopMemberDraw.draw(seed: $0.0).isTheFixShape && $0.1.isJudged }
		#expect(judgedFixShapeCount >= Self.judgedSeedFloor, "\(judgedFixShapeCount) of the fix's shape judged")
	}

	/// The floor's seeds judged in one batch, shared by the tests that read them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *) private static let floorOutcomes = SharedTestWork {
		try await GraphFuzzerRootLoopMemberOracle.outcomes(of: (UInt64(0)..<floorSeedCount).map(GraphFuzzerRootLoopMemberDraw.draw(seed:)))
	}

	@Test
	func reFindingSeeds_areOfTheFixShape_whenDrawn() {
		#expect(!Self.reFindingSeeds.isEmpty)
		for draw in Self.reFindingSeeds.map(GraphFuzzerRootLoopMemberDraw.draw(seed:)) {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
	}

	/// A graph with no probe does not count toward the judged floor.
	@Test
	func isJudged_isFalse_forAGraphWithNoProbes() {
		#expect(!GraphFuzzerRootLoopMemberOracle.Outcome.noProbes.isJudged)
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		// With the fix reverted each seed's generated mock does not compile ("cannot find 'aBuilder' in scope"); with it,
		// each reads what 2.4.5 reads at every probe: `C`'s overriding `B` through `C`'s `A` and at `C`'s own `bBuilder`.
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerRootLoopMemberDraw.draw(seed:)))
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerRootLoopMemberDraw.draw(seed:))) { draw in
			GraphFuzzerRootLoopMemberDraw.probePaths(of: draw).map { GraphFuzzerRootLoopMemberDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerRootLoopMemberDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerRootLoopMemberDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: [GraphFuzzerRootLoopMemberDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: [GraphFuzzerRootLoopMemberDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ marking: \(GraphFuzzerRootLoopMemberDraw.draw(seed: Self.oneFilePerModuleSeed).typePrefix)Marking) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:11:40: warning: use of protocol 'M6_Marking' as a type must be written 'any M6_Marking'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerRootLoopMemberOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerRootLoopMemberDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `A`'s mock with the root's `bBuilder` and `C`'s overridden, read through `C`'s `A` and at `C`'s own `bBuilder`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_readsTheLevelsOverridingB_whenLevelBindsRootLoopMemberTheRenamingRootBindsNowhere() async throws {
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
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension A {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? = nil,
		            aBuilder: A.SafeDIMockConfiguration = .init(),
		            c: C.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                aBuilder: aBuilder,
		                c: c
		            )
		        }

		        var bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? { __safeDI_storage.bBuilder }
		        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?,
		                aBuilder: A.SafeDIMockConfiguration,
		                c: C.SafeDIMockConfiguration
		            ) {
		                self.bBuilder = bBuilder
		                self.aBuilder = aBuilder
		                self.c = c
		            }

		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		            let aBuilder: A.SafeDIMockConfiguration
		            let c: C.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> A {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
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
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_A_LoopOverrides: Sendable {
		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		            let aBuilder: A.SafeDIMockConfiguration
		        }
		        let __safeDI_bBuilder__overrides = safeDIOverrides.bBuilder
		        let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
		        let __safeDI_A_loopConfiguration = __safeDI_A_LoopOverrides(bBuilder: __safeDI_bBuilder__overrides, aBuilder: __safeDI_aBuilder__overrides)
		        @Sendable nonisolated func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<(@Sendable (SendableInstantiator<A>) -> B)?>, __safeDI_A_loopConfiguration: __safeDI_A_LoopOverrides) -> B {
		            let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_loopConfiguration.aBuilder, nearestOfType: true), __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<A.SafeDIMockConfiguration>, __safeDI_A_loopConfiguration: __safeDI_A_LoopOverrides) -> A {
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_A_loopConfiguration.bBuilder), __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration) }
		            let bBuilder2: SendableInstantiator<B> = bBuilder // Declared as A.bBuilder2
		            let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.c))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(bBuilder2, c) } else { A(bBuilder2: bBuilder2, c: c) }
		        }
		        @Sendable nonisolated func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_A_loopConfiguration: __safeDI_A_LoopOverrides(bBuilder: __safeDI_entered.configuration.bBuilder, aBuilder: .init())) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.bBuilder), __safeDI_A_loopConfiguration: __safeDI_A_LoopOverrides(bBuilder: __safeDI_entered.configuration.bBuilder, aBuilder: .init())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { C(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_bBuilder__overrides), __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration) }
		        let bBuilder2: SendableInstantiator<B> = bBuilder // Declared as A.bBuilder2
		        func __safeDI_c_(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let __safeDI_A_loopConfiguration = __safeDI_A_LoopOverrides(bBuilder: __safeDI_entered.configuration.bBuilder, aBuilder: .init())
		            let aBuilder = SendableInstantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_entered.entering(1, A.SafeDIMockConfiguration(), nearestOfType: true), __safeDI_A_loopConfiguration: __safeDI_A_loopConfiguration) }
		            let bBuilder = SendableInstantiator<B> { __safeDI_bBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.bBuilder), __safeDI_A_loopConfiguration: __safeDI_A_LoopOverrides(bBuilder: __safeDI_entered.configuration.bBuilder, aBuilder: .init())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { C(aBuilder: aBuilder, bBuilder: bBuilder) }
		        }
		        let c: C = __safeDI_c_(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.c))
		        return A(bBuilder2: bBuilder2, c: c)
		    }
		}
		#endif

		#if DEBUG
		extension A {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            c: C.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                c: c,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                c: C.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)?
		            ) {
		                self.c = c
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let c: C.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension C {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? = nil,
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bBuilder: bBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? { __safeDI_storage.bBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?,
		                safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)?
		            ) {
		                self.bBuilder = bBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
		            let safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)?
		        }
		    }
		}
		#endif

		"""])
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif


		"""])
		let marks = "let viaRoot = B(aBuilder: SendableInstantiator<A> { fatalError(\"never built\") }); let viaC = B(aBuilder: SendableInstantiator<A> { fatalError(\"never built\") })"
		let mock = "A.mock(safeDIOverrides: .init(bBuilder: { _ in viaRoot }, c: .init(bBuilder: { _ in viaC })))"
		let naming = "if read === viaRoot { return \"viaRoot\" }; if read === viaC { return \"viaC\" }; return \"other\""
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feature", packageName: "featurepkg", fixtureFiles: ["Feature.swift": Self.featureSource], generatedFiles: ["Feature.swift": Self.release245FeatureCode]),
				DifferentialValueModule(name: "App", packageName: "apppkg", dependencyModuleNames: ["Feature"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe(name: "C's A's bBuilder2", expression: "{ () -> String in \(marks); let read = \(mock).c.aBuilder.instantiate().bBuilder2.instantiate(); \(naming) }()"),
				DifferentialValueProbe(name: "C's bBuilder", expression: "{ () -> String in \(marks); let read = \(mock).c.bBuilder.instantiate(); \(naming) }()"),
				DifferentialValueProbe(name: "A's bBuilder2", expression: "{ () -> String in \(marks); let read = \(mock).bBuilder2.instantiate(); \(naming) }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	private static let featureSource = """
	import SafeDI

	@Instantiable(generateMock: true)
	public final class A: Instantiable, Sendable {
	    public init(bBuilder2: SendableInstantiator<B>, c: C) {
	        self.bBuilder2 = bBuilder2
	        self.c = c
	    }

	    @Received(fulfilledByDependencyNamed: "bBuilder", ofType: SendableInstantiator<B>.self) public let bBuilder2: SendableInstantiator<B>
	    @Instantiated public let c: C
	}

	@Instantiable
	public final class B: Instantiable, Sendable {
	    public init(aBuilder: SendableInstantiator<A>) {
	        self.aBuilder = aBuilder
	    }

	    @Received public let aBuilder: SendableInstantiator<A>
	}

	@Instantiable
	public final class C: Instantiable, Sendable {
	    public init(aBuilder: SendableInstantiator<A>, bBuilder: SendableInstantiator<B>) {
	        self.aBuilder = aBuilder
	        self.bBuilder = bBuilder
	    }

	    @Instantiated public let aBuilder: SendableInstantiator<A>
	    @Instantiated public let bBuilder: SendableInstantiator<B>
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Host: Instantiable, Sendable {
	    public init() {
	    }

	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `Feature`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-15 (`SafeDITool` 2.4.5 from the release binaries).
	private static let release245FeatureCode = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension A {
	    /// Overrides for the mock dependency tree.
	    struct SafeDIOverrides {
	        init(
	            bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? = nil,
	            aBuilder: A.SafeDIMockConfiguration = .init(),
	            c: C.SafeDIMockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                bBuilder: bBuilder,
	                aBuilder: aBuilder,
	                c: c
	            )
	        }

	        var bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? { __safeDI_storage.bBuilder }
	        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }
	        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?,
	                aBuilder: A.SafeDIMockConfiguration,
	                c: C.SafeDIMockConfiguration
	            ) {
	                self.bBuilder = bBuilder
	                self.aBuilder = aBuilder
	                self.c = c
	            }

	            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
	            let aBuilder: A.SafeDIMockConfiguration
	            let c: C.SafeDIMockConfiguration
	        }
	    }

	    static func mock(
	        safeDIOverrides: SafeDIOverrides = .init()
	    ) -> A {
	        let __safeDI_bBuilder__safeDIBuilder = safeDIOverrides.bBuilder
	        let __safeDI_aBuilder__overrides = safeDIOverrides.aBuilder
	        @Sendable nonisolated func __safeDI_bBuilder() -> B {
	            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder_received)
	            return if let safeDIBuilder = __safeDI_bBuilder__safeDIBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
	        }
	        @Sendable nonisolated func __safeDI_aBuilder(bBuilder: SendableInstantiator<B>) -> A {
	            let bBuilder2: SendableInstantiator<B> = bBuilder // Declared as A.bBuilder2
	            func __safeDI_c() -> C {
	                @Sendable nonisolated func __safeDI_aBuilder_received() -> A {
	                    let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	                    return __safeDI_aBuilder(bBuilder: bBuilder)
	                }
	                @Sendable nonisolated func __safeDI_bBuilder() -> B {
	                    let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder_received)
	                    return if let safeDIBuilder = __safeDI_aBuilder__overrides.c.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
	                }
	                let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder_received)
	                let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	                return if let safeDIBuilder = __safeDI_aBuilder__overrides.c.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { C(aBuilder: aBuilder, bBuilder: bBuilder) }
	            }
	            let c: C = __safeDI_c()
	            return if let safeDIBuilder = __safeDI_aBuilder__overrides.safeDIBuilder { safeDIBuilder(bBuilder2, c) } else { A(bBuilder2: bBuilder2, c: c) }
	        }
	        @Sendable nonisolated func __safeDI_aBuilder_received() -> A {
	            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	            return __safeDI_aBuilder(bBuilder: bBuilder)
	        }
	        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	        let bBuilder2: SendableInstantiator<B> = bBuilder // Declared as A.bBuilder2
	        let __safeDI_c__overrides = safeDIOverrides.c
	        @Sendable nonisolated func __safeDI_c() -> C {
	            @Sendable nonisolated func __safeDI_aBuilder() -> A {
	                let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	                let bBuilder2: SendableInstantiator<B> = bBuilder // Declared as A.bBuilder2
	                let c: C = __safeDI_c()
	                return A(bBuilder2: bBuilder2, c: c)
	            }
	            @Sendable nonisolated func __safeDI_bBuilder() -> B {
	                let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	                return if let safeDIBuilder = __safeDI_c__overrides.bBuilder { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
	            }
	            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
	            let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
	            return if let safeDIBuilder = __safeDI_c__overrides.safeDIBuilder { safeDIBuilder(aBuilder, bBuilder) } else { C(aBuilder: aBuilder, bBuilder: bBuilder) }
	        }
	        let c: C = __safeDI_c()
	        return A(bBuilder2: bBuilder2, c: c)
	    }
	}
	#endif

	#if DEBUG
	extension A {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            c: C.SafeDIMockConfiguration = .init(),
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                c: c,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                c: C.SafeDIMockConfiguration,
	                safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)?
	            ) {
	                self.c = c
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let c: C.SafeDIMockConfiguration
	            let safeDIBuilder: (@Sendable (SendableInstantiator<B>, C) -> A)?
	        }
	    }
	}
	#endif

	#if DEBUG
	extension C {
	    /// Configuration for how this type is constructed within a mock tree.
	    nonisolated struct SafeDIMockConfiguration: Sendable {
	        init(
	            bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? = nil,
	            _ safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)? = nil
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                bBuilder: bBuilder,
	                safeDIBuilder: safeDIBuilder
	            )
	        }

	        var bBuilder: (@Sendable (SendableInstantiator<A>) -> B)? { __safeDI_storage.bBuilder }
	        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
	        var safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)? { __safeDI_storage.safeDIBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage: Sendable {
	            init(
	                bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?,
	                safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)?
	            ) {
	                self.bBuilder = bBuilder
	                self.safeDIBuilder = safeDIBuilder
	            }

	            let bBuilder: (@Sendable (SendableInstantiator<A>) -> B)?
	            let safeDIBuilder: (@Sendable (SendableInstantiator<A>, SendableInstantiator<B>) -> C)?
	        }
	    }
	}
	#endif

	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App` on the same run.
	private static let release245AppCode = generatedFileHeader + """
	#if canImport(Feature)
	import Feature
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome: a `SendableInstantiator` level over a loop of
	/// `Instantiator`s is refused with the fix and without it, where 2.4.5 and 2.4.6 generate it (board cause
	/// fam-IS-instantiator-loop-sendable-level-notLaidOut). A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerRootLoopMemberOracle.Outcome] = [
		0: .rejected(causeLine: "Feature.swift:36:1: error: SafeDI cannot yet generate code for `M0_Root`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		12: .rejected(causeLine: "Feature.swift:5:1: error: SafeDI cannot yet generate code for `M12_A`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		16: .rejected(causeLine: "Feature.swift:5:1: error: SafeDI cannot yet generate code for `M16_A`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		18: .rejected(causeLine: "Feature.swift:5:1: error: SafeDI cannot yet generate code for `M18_A`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
		23: .rejected(causeLine: "Feature.swift:5:1: error: SafeDI cannot yet generate code for `M23_A`: mock built after records refused (notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 60
	/// 55 of the 60 are accepted today; the five known issues are refused.
	private static let acceptedSeedFloor = 50
	/// The floor on the graphs whose values the oracle compares, and on those of the fix's shape among them
	/// (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// A seed of `reFindingSeeds` run as Bazel runs the tool, so that each module has one generated file, which the checks
	/// that the compile can fail edit once.
	private static let oneFilePerModuleSeed: UInt64 = 6
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`): every seed
	/// of the floor of the fix's shape.
	private static let reFindingSeeds: [UInt64] = [2, 3, 4, 6, 8, 11, 13, 19, 27, 31, 39, 46, 53, 54, 57, 59]
}
