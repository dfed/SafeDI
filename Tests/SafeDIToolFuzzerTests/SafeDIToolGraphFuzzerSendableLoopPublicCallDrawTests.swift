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

/// The draw of a call of another module's public mock built inside a mock's `@Sendable` cycle function
/// (`GraphFuzzerSendableLoopPublicCallDraw`), judged by `GraphFuzzerSendableLoopPublicCallOracle`.
struct SafeDIToolGraphFuzzerSendableLoopPublicCallDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerSendableLoopPublicCallDraw.draw(seed: seed)
			let second = GraphFuzzerSendableLoopPublicCallDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerSendableLoopPublicCallDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerSendableLoopPublicCallDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerSendableLoopPublicCallDraw.probePaths(of: first) == GraphFuzzerSendableLoopPublicCallDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:))
		for badgeForm in GraphFuzzerSendableLoopPublicCallDraw.BadgeForm.allCases {
			for badgeTakesDefault in [false, true] {
				#expect(draws.contains { $0.badgeForm == badgeForm && $0.badgeTakesDefault == badgeTakesDefault }, "badge \(badgeForm) default \(badgeTakesDefault)")
			}
			for panelTakesDefault in [false, true] {
				#expect(draws.contains { $0.badgeForm == badgeForm && $0.panelTakesDefault == panelTakesDefault }, "badge \(badgeForm) panel default \(panelTakesDefault)")
			}
			for integration in MultiModuleIntegration.allCases {
				#expect(draws.contains { $0.badgeForm == badgeForm && $0.integration == integration }, "badge \(badgeForm) integration \(integration)")
			}
		}
		#expect(draws.contains { $0.rootTakesDefault })
		#expect(draws.contains { !$0.rootTakesDefault })
		// `Badge` under two parents (`Root` and `Panel`), under two members of the `@Sendable` cycle (`Panel` and `Card`), and
		// each declaration order, each both ways in graphs of the fix's shape.
		for value in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.rootAlsoBuildsBadge == value }, "fix shape, root also builds Badge \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.cardMemberBuildsBadge == value }, "fix shape, card member builds Badge \(value)")
			#expect(draws.contains { $0.isTheFixShape && $0.panelDeclaredFirst == value }, "fix shape, Panel declared first \(value)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerSendableLoopPublicCallOracle.isAccepted(GraphFuzzerSendableLoopPublicCallDraw.draw(seed: seed))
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
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: seeds.map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:)))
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
		// With the fix reverted each seed's `App` does not compile ("type '() -> Badge' does not conform to the 'Sendable'
		// protocol"); with it, each reads what 2.4.5 reads at every probe: the overriding `Badge` at `Panel`'s and `Root`'s,
		// another at `Card`'s.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:))) { draw in
			GraphFuzzerSendableLoopPublicCallDraw.probePaths(of: draw).map { GraphFuzzerSendableLoopPublicCallDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerSendableLoopPublicCallDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerSendableLoopPublicCallOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: [GraphFuzzerSendableLoopPublicCallDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feed: Feed.swift:31:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: [GraphFuzzerSendableLoopPublicCallDraw.draw(seed: Self.oneFilePerModuleSeed)], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ servicing: \(GraphFuzzerSendableLoopPublicCallDraw.draw(seed: Self.oneFilePerModuleSeed).typePrefix)Marking) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feed: Feed.swift:31:42: warning: use of protocol 'P9_Marking' as a type must be written 'any P9_Marking'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerSendableLoopPublicCallOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerSendableLoopPublicCallDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `Root`'s mock with `Badge`'s call overridden, read at the first `Panel` and at the `Panel` that one builds again.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func mock_readsTheOverridingBadge_whenSendableCycleFunctionBuildsCallOfPublicMockWithDefaultValuedParameter() async throws {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		let modules = [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Feed.swift": Self.feedSource]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": Self.appSource], dependencies: ["Feed"]),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feed)
		import Feed
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panelBuilder: panelBuilder
		            )
		        }

		        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panelBuilder: __safeDI_App_Panel_MockConfiguration
		            ) {
		                self.panelBuilder = panelBuilder
		            }

		            let panelBuilder: __safeDI_App_Panel_MockConfiguration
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
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		            var isLeftOut = false
		            var leavingOut: __safeDI_Entered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: place.isLeftOut && isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_panelBuilder__overrides = safeDIOverrides.panelBuilder
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_App_Panel_MockConfiguration>) -> Panel {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, __safeDI_App_Panel_MockConfiguration())) }
		            let badgeBuilder = Instantiator<Badge> {
		                __safeDI_badgeBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.badgeBuilder))
		            }
		            return Panel.__safeDI_init(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder, safeDIBuilder: __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.safeDIBuilder)
		        }
		        _ = Badge.__safeDI_Badge_mock_0558899C30106948.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		        @Sendable nonisolated func __safeDI_badgeBuilder(__safeDI_entered: __safeDI_Entered<(@Sendable () -> Badge)?>) -> Badge {
		            if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder() } else { Badge.__safeDI_mock() }
		        }
		        let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_panelBuilder__overrides)) }
		        return Root(panelBuilder: panelBuilder)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
		}
		#endif

		#if DEBUG
		/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
		nonisolated public struct __safeDI_App_Panel_MockConfiguration: Sendable {
		    public init(
		        badgeBuilder: (@Sendable () -> Badge)? = nil,
		        _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? = nil
		    ) {
		        __safeDI_storage = __safeDI_Storage(
		            badgeBuilder: badgeBuilder,
		            safeDIBuilder: safeDIBuilder
		        )
		    }

		    public var badgeBuilder: (@Sendable () -> Badge)? { __safeDI_storage.badgeBuilder }
		    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
		    public var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? { __safeDI_storage.safeDIBuilder }

		    private let __safeDI_storage: __safeDI_Storage

		    private final class __safeDI_Storage: Sendable {
		        init(
		            badgeBuilder: (@Sendable () -> Badge)?,
		            safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
		        ) {
		            self.badgeBuilder = badgeBuilder
		            self.safeDIBuilder = safeDIBuilder
		        }

		        let badgeBuilder: (@Sendable () -> Badge)?
		        let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
		    }
		}

		extension Panel {
		    static func __safeDI_init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>, safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?) -> Panel {
		        if let safeDIBuilder { safeDIBuilder(panelBuilder, badgeBuilder) } else { Panel(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder) }
		    }
		}
		#endif

		"""])
		let overridden = "Root.mock(safeDIOverrides: .init(panelBuilder: .init(badgeBuilder: { marked })))"
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(modules: [
				DifferentialValueModule(name: "Feed", packageName: "feedpkg", fixtureFiles: ["Feed.swift": Self.feedSource], generatedFiles: ["Feed.swift": Self.release245FeedCode]),
				DifferentialValueModule(name: "App", packageName: "apppkg", dependencyModuleNames: ["Feed"], fixtureFiles: ["App.swift": Self.appSource], generatedFiles: ["App.swift": Self.release245AppCode]),
			]),
			probes: [
				DifferentialValueProbe(name: "first Panel's Badge", expression: "{ () -> String in let marked = Badge.mock(); return \(overridden).panelBuilder.instantiate().badgeBuilder.instantiate() === marked ? \"override\" : \"other\" }()"),
				DifferentialValueProbe(name: "second Panel's Badge", expression: "{ () -> String in let marked = Badge.mock(); return \(overridden).panelBuilder.instantiate().panelBuilder.instantiate().badgeBuilder.instantiate() === marked ? \"override\" : \"other\" }()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	private static let feedSource = """
	import SafeDI

	public final class Stamp: Sendable {
	    public init() {}
	}

	@Instantiable(generateMock: .public)
	public final class Badge: Instantiable, Sendable {
	    init(stamp: Stamp = Stamp()) {}
	}
	"""

	private static let appSource = """
	import Feed
	import SafeDI

	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(panelBuilder: SendableInstantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated public let panelBuilder: SendableInstantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>) {
	        self.panelBuilder = panelBuilder
	        self.badgeBuilder = badgeBuilder
	    }

	    @Instantiated public let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated public let badgeBuilder: Instantiator<Badge>
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
	private static let release245AppCode = generatedFileHeader + """
	#if canImport(Feed)
	import Feed
	#endif
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Root {
	    /// Overrides for the mock dependency tree.
	    nonisolated public struct SafeDIOverrides {
	        public init(
	            panelBuilder: __safeDI_App_Panel_MockConfiguration = .init()
	        ) {
	            __safeDI_storage = __safeDI_Storage(
	                panelBuilder: panelBuilder
	            )
	        }

	        public var panelBuilder: __safeDI_App_Panel_MockConfiguration { __safeDI_storage.panelBuilder }

	        private let __safeDI_storage: __safeDI_Storage

	        private final class __safeDI_Storage {
	            init(
	                panelBuilder: __safeDI_App_Panel_MockConfiguration
	            ) {
	                self.panelBuilder = panelBuilder
	            }

	            let panelBuilder: __safeDI_App_Panel_MockConfiguration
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
	        let __safeDI_panelBuilder__panelBuilder_badgeBuilder_safeDIBuilder = safeDIOverrides.panelBuilder.badgeBuilder
	        let __safeDI_panelBuilder__safeDIBuilder = safeDIOverrides.panelBuilder.safeDIBuilder
	        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	            _ = Badge.__safeDI_Badge_mock_0558899C30106948.self // If this line does not compile, compile the code SafeDI generates for module Feed into Feed: under Bazel, add Feed’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	            func __safeDI_badgeBuilder() -> Badge {
	                if let safeDIBuilder = __safeDI_panelBuilder__panelBuilder_badgeBuilder_safeDIBuilder { safeDIBuilder() } else { Badge.__safeDI_mock() }
	            }
	            let badgeBuilder = Instantiator<Badge>(__safeDI_badgeBuilder)
	            return Panel.__safeDI_init(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder, safeDIBuilder: __safeDI_panelBuilder__safeDIBuilder)
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	        return Root(panelBuilder: panelBuilder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_mock_51799E6AA5E7B634 {}
	}
	#endif

	#if DEBUG
	/// Configuration for how `Panel` is constructed within the public mock trees of module `App`.
	nonisolated public struct __safeDI_App_Panel_MockConfiguration {
	    public init(
	        badgeBuilder: (@Sendable () -> Badge)? = nil,
	        _ safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? = nil
	    ) {
	        __safeDI_storage = __safeDI_Storage(
	            badgeBuilder: badgeBuilder,
	            safeDIBuilder: safeDIBuilder
	        )
	    }

	    public var badgeBuilder: (@Sendable () -> Badge)? { __safeDI_storage.badgeBuilder }
	    /// Overrides how `Panel` is constructed. Parameters match the type’s initializer or custom mock method.
	    public var safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)? { __safeDI_storage.safeDIBuilder }

	    private let __safeDI_storage: __safeDI_Storage

	    private final class __safeDI_Storage {
	        init(
	            badgeBuilder: (@Sendable () -> Badge)?,
	            safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
	        ) {
	            self.badgeBuilder = badgeBuilder
	            self.safeDIBuilder = safeDIBuilder
	        }

	        let badgeBuilder: (@Sendable () -> Badge)?
	        let safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?
	    }
	}

	extension Panel {
	    static func __safeDI_init(panelBuilder: SendableInstantiator<Panel>, badgeBuilder: Instantiator<Badge>, safeDIBuilder: (@Sendable (SendableInstantiator<Panel>, Instantiator<Badge>) -> Panel)?) -> Panel {
	        if let safeDIBuilder { safeDIBuilder(panelBuilder, badgeBuilder) } else { Panel(panelBuilder: panelBuilder, badgeBuilder: badgeBuilder) }
	    }
	}
	#endif

	"""

	/// What release 2.4.5 wrote for `Feed` in the same run.
	private static let release245FeedCode = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif

	#if DEBUG
	extension Badge {
	    public static func mock(
	        stamp: Stamp? = nil
	    ) -> Badge {
	        Badge.__safeDI_mock(stamp: stamp)
	    }

	    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
	    public static func __safeDI_mock(
	        stamp: Stamp? = nil
	    ) -> Badge {
	        let stamp = stamp ?? (Stamp())
	        return Badge(stamp: stamp)
	    }
	}

	extension Badge {
	    public enum __safeDI_Badge_mock_0558899C30106948 {}
	}
	#endif

	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	static let knownIssues: [UInt64: GraphFuzzerSendableLoopPublicCallOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 60
	/// Half of the 60 of the 60 the tool accepts today.
	private static let acceptedSeedFloor = 30
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	/// A seed of `reFindingSeeds` run as Bazel runs the tool, so that each module has one generated file, which the checks
	/// that the compile can fail edit once.
	private static let oneFilePerModuleSeed: UInt64 = 9
	private static let reFindingSeeds: [UInt64] = [6, 9, 12, 16, 18, 20, 25, 26, 27, 29, 30, 31, 32, 33, 34, 37, 41, 44, 45, 46, 48, 50, 51, 53, 56, 58, 59]
}
