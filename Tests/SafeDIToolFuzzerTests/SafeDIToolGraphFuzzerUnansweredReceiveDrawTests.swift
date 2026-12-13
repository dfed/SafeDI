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

/// The unanswered receive draw (`GraphFuzzerUnansweredReceiveDraw`): a filled seam call beneath a type that receives the
/// fill's label only if available, judged by `GraphFuzzerUnansweredReceiveOracle`.
///
/// By default the tests that generate judge the first `defaultFloorSeedCount` seeds, within about 30 seconds. The scheduled
/// run sets `SAFEDI_UNANSWERED_RECEIVE_COUNT` (100 covers every pin) to judge that many, with every re-finding seed in range
/// and the known issues 52, 79 and 84 (`knownIssues`, `Tests/GraphFuzzerFindings.md`).
struct SafeDIToolGraphFuzzerUnansweredReceiveDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.shapeSeedCount {
			let first = GraphFuzzerUnansweredReceiveDraw.draw(seed: seed)
			let second = GraphFuzzerUnansweredReceiveDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerUnansweredReceiveDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerUnansweredReceiveDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerUnansweredReceiveDraw.probePaths(of: first) == GraphFuzzerUnansweredReceiveDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.shapeSeedCount).map(GraphFuzzerUnansweredReceiveDraw.draw(seed:))
		for rootBuildsToken in [false, true] {
			for middle in GraphFuzzerUnansweredReceiveDraw.Middle.allCases {
				#expect(draws.contains { $0.rootBuildsToken == rootBuildsToken && $0.middle == middle }, "root builds token \(rootBuildsToken) middle \(middle)")
			}
			for panelToken in GraphFuzzerUnansweredReceiveDraw.PanelToken.allCases {
				#expect(draws.contains { $0.rootBuildsToken == rootBuildsToken && $0.panelToken == panelToken }, "root builds token \(rootBuildsToken) panel token \(panelToken)")
			}
		}
		for ownerReceive in GraphFuzzerUnansweredReceiveDraw.Receive.allCases {
			#expect(draws.contains { $0.rootBuildsToken && $0.ownerReceive == ownerReceive }, "owner receive \(ownerReceive) beneath the root's token")
		}
		#expect(draws.contains { !$0.rootBuildsToken && $0.ownerReceive == .none })
		#expect(!draws.contains { !$0.rootBuildsToken && $0.ownerReceive == .required }, "A required receive of a token nothing builds is rejected")
		for ownerSeamForm in GraphFuzzerUnansweredReceiveDraw.Form.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.ownerSeamForm == ownerSeamForm }, "the fix's shape with the seam held \(ownerSeamForm)")
		}
		// The fix's shape with the unanswered receive on `Owner` alone, on `Middle` alone, and on both.
		#expect(draws.contains { $0.isTheFixShape && $0.ownerReceive == .onlyIfAvailable && $0.middle != .receivesOnlyIfAvailable })
		#expect(draws.contains { $0.isTheFixShape && $0.ownerReceive != .onlyIfAvailable && $0.middle == .receivesOnlyIfAvailable })
		#expect(draws.contains { $0.isTheFixShape && $0.ownerReceive == .onlyIfAvailable && $0.middle == .receivesOnlyIfAvailable })
		#expect(draws.contains { $0.isTheFixShape && $0.panelToken == .lazy })
		// On a cycle, whose second lap's function takes `token`, beneath an unanswered receive of `Owner` and of `Middle`.
		#expect(draws.contains { $0.isTheFixShape && $0.ownerOnCycle && $0.ownerReceive == .onlyIfAvailable })
		#expect(draws.contains { $0.isTheFixShape && $0.ownerOnCycle && $0.middle == .receivesOnlyIfAvailable })
		#expect(draws.contains { $0.ownerOnCycle && $0.ownerReceive == .none })
		#expect(!draws.contains { $0.ownerOnCycle && $0.rootBuildsToken }, "A cycle beneath the root's token declares the label again along the branch")
		for flag in [false, true] {
			#expect(draws.contains { !$0.rootBuildsToken && $0.panelToken != .none && $0.ownerReceive == .onlyIfAvailable && $0.seamDeclaresPanelFirst == flag }, "seam declares panel first \(flag)")
			#expect(draws.contains { $0.isTheFixShape && $0.partReceiveRenamed == flag }, "part receive renamed \(flag)")
			#expect(draws.contains { $0.rootBuildsToken && $0.rootDeclaresTokenFirst == flag }, "root declares token first \(flag)")
		}
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "integration \(integration)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerUnansweredReceiveOracle.isAccepted(GraphFuzzerUnansweredReceiveDraw.draw(seed: seed))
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
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: seeds.map(GraphFuzzerUnansweredReceiveDraw.draw(seed:)))
		#expect(Self.reFindingSeeds.count >= Self.reFindingSeedFloor, "\(Self.reFindingSeeds.count) seeds that re-find the fix among those judged")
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
		// With the fix reverted, each seed's route from `Seam`'s own level hands the fill `token`, which nothing binds where
		// `Owner` (or `Middle`) receives it only if available and nothing provides it: `App` does not compile ("cannot find
		// 'token' in scope"). With the fix it hands `nil`, as 2.4.5 does. Seeds 15, 40, 71, 72, 96 and 98 put `Owner` on a
		// cycle: the first lap is built so, and the second hands `Back`'s `token`.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerUnansweredReceiveDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnansweredReceiveDraw.draw(seed:))) { draw in
			GraphFuzzerUnansweredReceiveDraw.probePaths(of: draw).map { GraphFuzzerUnansweredReceiveDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnansweredReceiveDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerUnansweredReceiveDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerUnansweredReceiveOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: [GraphFuzzerUnansweredReceiveDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature+SafeDI.swift:64:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: [GraphFuzzerUnansweredReceiveDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ part: \(GraphFuzzerUnansweredReceiveDraw.draw(seed: Self.reFindingSeeds[0]).typePrefix)Part) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature+SafeDI.swift:64:37: warning: use of protocol 'S1_Part' as a type must be written 'any S1_Part'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerUnansweredReceiveOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerUnansweredReceiveDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// `Owner` receives `token` only if available and nothing provides it, so the route from `Seam`'s own level hands the
	/// fill `nil`, where the unfixed tool handed `token`, which nothing binds there.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_handsFillNilOnRouteFromSeamLevel_whenOwnerReceivesTokenOnlyIfAvailableAndNothingProvidesIt() async throws {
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
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	private static let featureSource = """
	import SafeDI

	public protocol Part: AnyObject {}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Holder: Instantiable {
	    public init(part: any Part) {
	        self.part = part
	    }

	    @Instantiated public let part: any Part
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(holder: Holder, token: Token) {
	        self.holder = holder
	        self.token = token
	    }

	    @Instantiated public let holder: Holder
	    @Instantiated public let token: Token
	}

	@Instantiable(generateDependencyTree: true)
	public final class Seam: Instantiable {
	    public init(panel: Panel, holder: Holder) {
	        self.panel = panel
	        self.holder = holder
	    }

	    @Instantiated public let panel: Panel
	    @Instantiated public let holder: Holder
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(fulfillingAdditionalTypes: [Part.self])
	public final class PartImpl: Instantiable, Part {
	    public init(token: Token?) {
	        self.token = token
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	}

	@Instantiable
	public final class Owner: Instantiable {
	    public init(token: Token?, seam: Seam) {
	        self.token = token
	        self.seam = seam
	    }

	    @Received(onlyIfAvailable: true) public let token: Token?
	    @Instantiated public let seam: Seam
	}

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(owner: Owner) {
	        self.owner = owner
	    }

	    @Instantiated public let owner: Owner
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

	extension Root {
	    public convenience init() {
	        func __safeDI_partBuilder_Seam_Panel_Scope() -> Seam.__safeDI_PartCarrier_Panel<any Part> {
	            .init(holder: { values_token in __safeDI_partBuilder_Seam_Holder_Scope(token: values_token) })
	        }
	        func __safeDI_partBuilder_Seam_Holder_Scope(token: Token?) -> Seam.__safeDI_PartCarrier_Holder<any Part> {
	            .init(part: {
	                let part: any Part = PartImpl(token: token)
	                return part
	            })
	        }
	        func __safeDI_owner() -> Owner {
	            func __safeDI_seam() -> Seam {
	                _ = Seam.__safeDI_Seam_A880D401E14DBAEE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	                func __safeDI_partBuilder_Seam() -> Seam.__safeDI_PartCarrier<any Part> {
	                    .init(panel: __safeDI_partBuilder_Seam_Panel_Scope(), holder: { values_panel in __safeDI_partBuilder_Seam_Holder_Scope(token: nil) })
	                }
	                return Seam(__safeDI_partBuilder: __safeDI_partBuilder_Seam())
	            }
	            let seam: Seam = __safeDI_seam()
	            return Owner(token: nil, seam: seam)
	        }
	        let owner: Owner = __safeDI_owner()
	        self.init(owner: owner)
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
	        func __safeDI_partBuilder_Seam_Panel_Scope() -> Seam.__safeDI_PartCarrier_Panel<any Part> {
	            .init(holder: { values_token in __safeDI_partBuilder_Seam_Holder_Scope(token: values_token) })
	        }
	        func __safeDI_partBuilder_Seam_Holder_Scope(token: Token?) -> Seam.__safeDI_PartCarrier_Holder<any Part> {
	            .init(part: {
	                let part: any Part = PartImpl(token: token)
	                return part
	            })
	        }
	        func __safeDI_owner() -> Owner {
	            func __safeDI_seam() -> Seam {
	                _ = Seam.__safeDI_Seam_A880D401E14DBAEE.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
	                func __safeDI_partBuilder_Seam() -> Seam.__safeDI_PartCarrier<any Part> {
	                    .init(panel: __safeDI_partBuilder_Seam_Panel_Scope(), holder: { values_panel in __safeDI_partBuilder_Seam_Holder_Scope(token: nil) })
	                }
	                return Seam(__safeDI_partBuilder: __safeDI_partBuilder_Seam())
	            }
	            let seam: Seam = __safeDI_seam()
	            return Owner(token: nil, seam: seam)
	        }
	        let owner: Owner = __safeDI_owner()
	        self.init(owner: owner)
	    }
	}
	"""

	/// What release 2.4.5 wrote for `Feature` in the same run.
	private static let release245FeatureCode = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif

	extension Seam {
	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_PartCarrier<__safeDI_Built> {
	        public let panel: __safeDI_PartCarrier_Panel<__safeDI_Built>
	        public let holder: (Panel) -> __safeDI_PartCarrier_Holder<__safeDI_Built>

	        public init(panel: __safeDI_PartCarrier_Panel<__safeDI_Built>, holder: @escaping (Panel) -> __safeDI_PartCarrier_Holder<__safeDI_Built>) {
	            self.panel = panel
	            self.holder = holder
	        }
	    }

	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_PartCarrier_Panel<__safeDI_Built> {
	        public let holder: (Token) -> __safeDI_PartCarrier_Holder<__safeDI_Built>

	        public init(holder: @escaping (Token) -> __safeDI_PartCarrier_Holder<__safeDI_Built>) {
	            self.holder = holder
	        }
	    }

	    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
	    nonisolated public final class __safeDI_PartCarrier_Holder<__safeDI_Built> {
	        public let part: () -> __safeDI_Built

	        public init(part: @escaping () -> __safeDI_Built) {
	            self.part = part
	        }
	    }

	    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
	    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
	    public convenience init(__safeDI_partBuilder: __safeDI_PartCarrier<any Part>) {
	        let __safeDI_partBuilder_panel = __safeDI_partBuilder.panel
	        @inline(never) func __safeDI_holder(__safeDI_partBuilder_holder: __safeDI_PartCarrier_Holder<any Part>) -> Holder {
	            let part: any Part = __safeDI_partBuilder_holder.part()
	            return Holder(part: part)
	        }
	        @inline(never) func __safeDI_panel() -> Panel {
	            let token = Token()
	            let __safeDI_partBuilder_holder = __safeDI_partBuilder_panel.holder(token)
	            let holder: Holder = __safeDI_holder(__safeDI_partBuilder_holder: __safeDI_partBuilder_holder)
	            return Panel(holder: holder, token: token)
	        }
	        let panel: Panel = __safeDI_panel()
	        let __safeDI_partBuilder_holder = __safeDI_partBuilder.holder(panel)
	        let holder: Holder = __safeDI_holder(__safeDI_partBuilder_holder: __safeDI_partBuilder_holder)
	        self.init(panel: panel, holder: holder)
	    }
	}

	extension Seam {
	    public enum __safeDI_Seam_A880D401E14DBAEE {}
	}
	"""

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome, all beyond the default run's seeds: the scheduled run
	/// judges them. A fix that clears one fails `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` there, so the entry goes
	/// with the fix.
	static let knownIssues: [UInt64: GraphFuzzerUnansweredReceiveOracle.Outcome] = [
		// `Owner`, on a cycle through `Back`, which builds `token` by value, receives it only if available, and `Panel` builds
		// it lazily: the second lap's function takes `token` by value, and its call of `Seam` hands the fill
		// `token.map { value in LazilyInstantiated({ value }) }`, mapping a value that is not optional. Fails the same with
		// the fix reverted (seed 79, beneath `Middle`'s unanswered receive too, failed first on that).
		52: .generatedCodeDoesNotCompile(causeLine: "App: App+SafeDI.swift:43:177: error: value of type 'S52_Token' has no member 'map'"),
		79: .generatedCodeDoesNotCompile(causeLine: "App: App+SafeDI.swift:47:177: error: value of type 'S79_Token' has no member 'map'"),
		84: .generatedCodeDoesNotCompile(causeLine: "App: App.swift:35:177: error: value of type 'S84_Token' has no member 'map'"),
	]

	// MARK: Private

	/// The seeds the draw's shape checks read, which generate nothing.
	private static let shapeSeedCount: UInt64 = 100
	/// The seeds the default run generates and judges: the fewest that hold `judgedSeedFloor` judged graphs and
	/// `reFindingSeedFloor` seeds that re-find the fix (seeds 1, 7, 8 and 9).
	private static let defaultFloorSeedCount: UInt64 = 10
	/// The seeds the tests that generate judge: `defaultFloorSeedCount`, or the count `SAFEDI_UNANSWERED_RECEIVE_COUNT`
	/// sets for the scheduled run.
	private static var floorSeedCount: UInt64 {
		ProcessInfo.processInfo.environment["SAFEDI_UNANSWERED_RECEIVE_COUNT"].flatMap(UInt64.init) ?? defaultFloorSeedCount
	}

	/// Half of the seeds judged: the tool accepts every one of the first 100 today.
	private static var acceptedSeedFloor: Int {
		Int(floorSeedCount / 2)
	}

	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The floor on the seeds judged that re-find the fix.
	private static let reFindingSeedFloor = 3
	/// Every seed of the first 100 that fails with the fix reverted and passes with it.
	private static let allReFindingSeeds: [UInt64] = [1, 7, 8, 9, 11, 15, 20, 23, 24, 31, 40, 41, 43, 45, 61, 62, 71, 72, 76, 87, 93, 96, 98, 99]
	/// The re-finding seeds among those judged (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static var reFindingSeeds: [UInt64] {
		allReFindingSeeds.filter { $0 < floorSeedCount }
	}
}
