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

/// The draw of a cycle variant's reads of a label it takes no parameter of (`GraphFuzzerVariantReadsRootStatementDraw`),
/// judged by `GraphFuzzerVariantReadsRootStatementOracle`.
struct SafeDIToolGraphFuzzerVariantReadsRootStatementDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerVariantReadsRootStatementDraw.draw(seed: seed)
			let second = GraphFuzzerVariantReadsRootStatementDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerVariantReadsRootStatementDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerVariantReadsRootStatementDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerVariantReadsRootStatementDraw.probePaths(of: first) == GraphFuzzerVariantReadsRootStatementDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:))
		let lazyDetails = draws.compactMap { draw -> (draw: GraphFuzzerVariantReadsRootStatementDraw.Draw, shape: GraphFuzzerVariantReadsRootStatementDraw.LazyDetail)? in
			guard case let .lazyDetail(lazyDetail) = draw.shape else { return nil }
			return (draw, lazyDetail)
		}
		let flowCycles = draws.compactMap { draw -> (draw: GraphFuzzerVariantReadsRootStatementDraw.Draw, shape: GraphFuzzerVariantReadsRootStatementDraw.FlowCycle)? in
			guard case let .flowCycle(flowCycle) = draw.shape else { return nil }
			return (draw, flowCycle)
		}
		// Each wrapper of `detail` with each builder the tool accepts beside it, in a mock and in production.
		for detailWrapper in GraphFuzzerVariantReadsRootStatementDraw.DetailWrapper.allCases {
			for detailBuilderSendable in detailWrapper == .lazy ? [false] : [false, true] {
				for mock in [false, true] {
					#expect(lazyDetails.contains { $0.shape.detailWrapper == detailWrapper && $0.shape.detailBuilderSendable == detailBuilderSendable && $0.draw.mock == mock }, "detail \(detailWrapper) sendable builder \(detailBuilderSendable) mock \(mock)")
				}
			}
		}
		for receiveRenamed in [false, true] {
			#expect(lazyDetails.contains { $0.shape.receiveRenamed == receiveRenamed && $0.draw.isTheFixShape }, "badge renamed \(receiveRenamed) in the fix's shape")
		}
		#expect(lazyDetails.contains { $0.shape.homeDeclaresDetailFirst && $0.draw.isTheFixShape })
		#expect(lazyDetails.contains { !$0.shape.homeDeclaresDetailFirst && $0.draw.isTheFixShape })
		#expect(lazyDetails.contains { $0.shape.cardDeclaresBadgeFirst && $0.draw.isTheFixShape })
		#expect(lazyDetails.contains { !$0.shape.cardDeclaresBadgeFirst && $0.draw.isTheFixShape })
		// Each receive of `Panel` and each label of `Card`'s, with each builder, in a mock and in production.
		for panelReceive in GraphFuzzerVariantReadsRootStatementDraw.PanelReceive.allCases {
			#expect(flowCycles.contains { $0.shape.panelReceive == panelReceive }, "panel receive \(panelReceive)")
		}
		for cardReceiveRenamed in [false, true] {
			for buildersSendable in [false, true] {
				for mock in [false, true] {
					#expect(flowCycles.contains { $0.shape.cardReceiveRenamed == cardReceiveRenamed && $0.shape.buildersSendable == buildersSendable && $0.draw.mock == mock }, "card renamed \(cardReceiveRenamed) sendable builders \(buildersSendable) mock \(mock)")
				}
			}
		}
		#expect(flowCycles.contains { $0.shape.stepDeclaresCardFirst })
		#expect(flowCycles.contains { !$0.shape.stepDeclaresCardFirst })
		#expect(flowCycles.contains { $0.shape.cardDeclaresBuilderFirst })
		#expect(flowCycles.contains { !$0.shape.cardDeclaresBuilderFirst })
		// The other order of `Flow`'s members, of `Panel`'s, and of both, each the draw's known issue today.
		#expect(flowCycles.contains { $0.shape.flowDeclaresCardBuilderFirst && !$0.shape.panelDeclaresStepBuilderFirst })
		#expect(flowCycles.contains { !$0.shape.flowDeclaresCardBuilderFirst && $0.shape.panelDeclaresStepBuilderFirst })
		#expect(flowCycles.contains { $0.shape.flowDeclaresCardBuilderFirst && $0.shape.panelDeclaresStepBuilderFirst })
		#expect(Set(Self.knownIssues.keys) == Set(flowCycles.filter(\.shape.declaresMembersInOtherOrder).map(\.draw.seed)), "The known issues are the graphs of the other order")
		for featureTypesReversed in [false, true] {
			#expect(lazyDetails.contains { $0.draw.featureTypesReversed == featureTypesReversed && $0.draw.isTheFixShape }, "lazy detail reversed \(featureTypesReversed)")
			#expect(flowCycles.contains { $0.draw.featureTypesReversed == featureTypesReversed }, "flow cycle reversed \(featureTypesReversed)")
		}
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
			try await GraphFuzzerVariantReadsRootStatementOracle.isAccepted(GraphFuzzerVariantReadsRootStatementDraw.draw(seed: seed))
		}
		let acceptedCount = accepted.count(where: \.self)
		#expect(acceptedCount >= Self.acceptedSeedFloor, "\(acceptedCount) of \(seeds.count) accepted")
		// Each shape of the fix on its own: a mock of a lazy `detail` and a `flowCycle` graph.
		let acceptedDraws = zip(seeds, accepted).filter(\.1).map { GraphFuzzerVariantReadsRootStatementDraw.draw(seed: $0.0) }
		let acceptedLazyDetailFixes = acceptedDraws.count {
			if case .lazyDetail = $0.shape {
				$0.isTheFixShape
			} else {
				false
			}
		}
		let acceptedFlowCycles = acceptedDraws.count {
			if case .flowCycle = $0.shape {
				true
			} else {
				false
			}
		}
		#expect(acceptedLazyDetailFixes >= Self.acceptedSeedFloorOfEachShape, "\(acceptedLazyDetailFixes) mocks of a lazy detail of the fix's shape accepted")
		#expect(acceptedFlowCycles >= Self.acceptedSeedFloorOfEachShape, "\(acceptedFlowCycles) flow cycle graphs accepted")
	}

	/// Each roll the draw stands on in place of a unit test is accepted at least `acceptedSeedFloorOfEachRoll` times: each
	/// wrapper of `detail` with each builder the tool accepts beside it, in a mock and in production, and each value of every
	/// other roll. The tool alone decides acceptance, so these seeds cost no compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsEachRollAtLeastTheFloor_ofTheRollsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.rollFloorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerVariantReadsRootStatementOracle.isAccepted(GraphFuzzerVariantReadsRootStatementDraw.draw(seed: seed))
		}
		let acceptedDraws = zip(seeds, accepted).filter(\.1).map { GraphFuzzerVariantReadsRootStatementDraw.draw(seed: $0.0) }
		let lazyDetails = acceptedDraws.compactMap { draw -> (draw: GraphFuzzerVariantReadsRootStatementDraw.Draw, shape: GraphFuzzerVariantReadsRootStatementDraw.LazyDetail)? in
			guard case let .lazyDetail(lazyDetail) = draw.shape else { return nil }
			return (draw, lazyDetail)
		}
		let flowCycles = acceptedDraws.compactMap { draw -> (draw: GraphFuzzerVariantReadsRootStatementDraw.Draw, shape: GraphFuzzerVariantReadsRootStatementDraw.FlowCycle)? in
			guard case let .flowCycle(flowCycle) = draw.shape else { return nil }
			return (draw, flowCycle)
		}
		var acceptedCountByRoll = [(roll: String, count: Int)]()
		for detailWrapper in GraphFuzzerVariantReadsRootStatementDraw.DetailWrapper.allCases {
			for detailBuilderSendable in detailWrapper == .lazy ? [false] : [false, true] {
				for mock in [false, true] {
					acceptedCountByRoll.append(("detail \(detailWrapper) sendable builder \(detailBuilderSendable) mock \(mock)", lazyDetails.count { $0.shape.detailWrapper == detailWrapper && $0.shape.detailBuilderSendable == detailBuilderSendable && $0.draw.mock == mock }))
				}
			}
		}
		for value in [false, true] {
			acceptedCountByRoll += [
				("badge renamed \(value)", lazyDetails.count { $0.shape.receiveRenamed == value }),
				("home declares detail first \(value)", lazyDetails.count { $0.shape.homeDeclaresDetailFirst == value }),
				("card declares badge first \(value)", lazyDetails.count { $0.shape.cardDeclaresBadgeFirst == value }),
				("card renamed \(value)", flowCycles.count { $0.shape.cardReceiveRenamed == value }),
				("sendable builders \(value)", flowCycles.count { $0.shape.buildersSendable == value }),
				("step declares card first \(value)", flowCycles.count { $0.shape.stepDeclaresCardFirst == value }),
				("card declares builder first \(value)", flowCycles.count { $0.shape.cardDeclaresBuilderFirst == value }),
				("lazy detail reversed \(value)", lazyDetails.count { $0.draw.featureTypesReversed == value }),
				("flow cycle reversed \(value)", flowCycles.count { $0.draw.featureTypesReversed == value }),
				("flow cycle mock \(value)", flowCycles.count { $0.draw.mock == value }),
			]
		}
		for panelReceive in GraphFuzzerVariantReadsRootStatementDraw.PanelReceive.allCases {
			acceptedCountByRoll.append(("panel receive \(panelReceive)", flowCycles.count { $0.shape.panelReceive == panelReceive }))
		}
		for integration in MultiModuleIntegration.allCases {
			acceptedCountByRoll.append(("integration \(integration)", acceptedDraws.count { $0.integration == integration }))
		}
		for (roll, count) in acceptedCountByRoll {
			#expect(count >= Self.acceptedSeedFloorOfEachRoll, "\(roll): \(count) of \(seeds.count) accepted")
		}
	}

	/// Judges every seed of the floor, in one batch of the comparator, so that each failure is a known issue and each known
	/// issue still fails as it says.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: seeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:)))
		#expect(Self.knownIssues.keys.allSatisfy { $0 < Self.floorSeedCount }, "Every known issue is among the seeds judged")
		// A draw whose oracle judges nothing fails here.
		let judgedCount = outcomes.count(where: \.isJudged)
		#expect(judgedCount >= Self.judgedSeedFloor, "\(judgedCount) of \(seeds.count) judged")
		for (seed, outcome) in zip(seeds, outcomes) {
			#expect(outcome == Self.knownIssues[seed] ?? .passed, "Seed \(seed) fails otherwise than its known issue says: \(outcome)")
		}
	}

	/// Each seed here is refused with its fix reverted and passes with it. With the read from the root's statement reverted
	/// (`TypeKeyLayout.lookUp`), seeds 3 and 20, mocks of a `SendableLazilyInstantiated` `detail` with a
	/// `SendableInstantiator` `detailBuilder` (moduleInfo and the plugin), read "SafeDI cannot yet generate code for
	/// `S3_Home`: mock built after records refused (notLaidOut)"; with the `nil` from a cycle function reverted
	/// (`argumentPassingNilInsideCycleFunctionTakingNone`), seeds 1, 7, 25 and 28, `flowCycle` graphs (a mock and production,
	/// `Instantiator` and `SendableInstantiator` builders, moduleInfo and the plugin), read "SafeDI cannot yet generate code
	/// for `S1_App`: production root tree (kind notLaidOut)". With the fix, each generates, compiles, and reads what 2.4.5
	/// reads at every probe.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_pass_forTheSeedsThatReFindTheFix() async throws {
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		// Both fixes: a mock of a lazy `detail`, and a `flowCycle` graph.
		#expect(draws.contains {
			if case .lazyDetail = $0.shape {
				true
			} else {
				false
			}
		})
		#expect(draws.contains {
			if case .flowCycle = $0.shape {
				true
			} else {
				false
			}
		})
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:))) { draw in
			GraphFuzzerVariantReadsRootStatementDraw.probePaths(of: draw).map { GraphFuzzerVariantReadsRootStatementDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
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
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerVariantReadsRootStatementDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerVariantReadsRootStatementOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: [GraphFuzzerVariantReadsRootStatementDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"Feature: Feature.swift:11:28: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// In a batch of graphs, the oracle fails only the graph whose generated code does not compile, with its own cause, and
	/// judges the rest: a batch that fails to compile is compiled again one graph at a time.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyTheBrokenGraph_whenOneGraphOfABatchDoesNotCompile() async throws {
		let brokenSeed = Self.reFindingSeeds[0]
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:)), editingGeneratedCode: { generatedCode in
			generatedCode.contains("S\(brokenSeed)_App") ? generatedCode + "\nlet brokenOnPurpose: Int = \"not an integer\"\n" : generatedCode
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"App: App.swift:347:28: error: cannot convert value of type 'String' to specified type 'Int'"#)] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: [GraphFuzzerVariantReadsRootStatementDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nfunc drawsAWarningOnPurpose(_ described: CustomStringConvertible) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "Feature: Feature.swift:11:42: warning: use of protocol 'CustomStringConvertible' as a type must be written 'any CustomStringConvertible'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerVariantReadsRootStatementOracle.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerVariantReadsRootStatementDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	// MARK: The fix's own graph

	/// The smallest graph of the second fix, generated whole, and its values compared with what release 2.4.5's generated
	/// code builds: a `Card` that a `Flow` builds through `cardBuilder` is passed `nil`, the `Card` a `Step` builds is
	/// passed that `Step`'s `flow`, and `Panel`'s `flow` is `nil`. The first fix's smallest graph is a mock, whose whole
	/// output `SafeDIToolMockVariantReadsRootStatementTests` compares.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_passesNilFromCycleFunction_whenACardOfTheFeatureModuleIsBuiltByTheFlowBeingBuilt() async throws {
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
			probes: [DifferentialValueProbe("App()")],
			filesToDelete: &filesToDelete,
		)
	}

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class Step: Instantiable, @unchecked Sendable {
	    public init(card: Card, flow: Flow) {
	        self.card = card
	        self.flow = flow
	    }

	    @Instantiated public let card: Card
	    @Instantiated public let flow: Flow
	}

	@Instantiable
	public final class Panel: Instantiable, @unchecked Sendable {
	    public init(nextFlowBuilder: Instantiator<Flow>, stepBuilder: Instantiator<Step>, flow: Flow?) {
	        self.nextFlowBuilder = nextFlowBuilder
	        self.stepBuilder = stepBuilder
	        self.flow = flow
	    }

	    @Instantiated public let nextFlowBuilder: Instantiator<Flow>
	    @Instantiated public let stepBuilder: Instantiator<Step>
	    @Received(onlyIfAvailable: true) public let flow: Flow?
	}

	@Instantiable
	public final class Flow: Instantiable, @unchecked Sendable {
	    public init(panelBuilder: Instantiator<Panel>, cardBuilder: Instantiator<Card>) {
	        self.panelBuilder = panelBuilder
	        self.cardBuilder = cardBuilder
	    }

	    @Instantiated public let panelBuilder: Instantiator<Panel>
	    @Instantiated public let cardBuilder: Instantiator<Card>
	}

	@Instantiable
	public final class Card: Instantiable, @unchecked Sendable {
	    public init(nextStepBuilder: Instantiator<Step>, flow: Flow?) {
	        self.nextStepBuilder = nextStepBuilder
	        self.flow = flow
	    }

	    @Instantiated public let nextStepBuilder: Instantiator<Step>
	    @Received(onlyIfAvailable: true) public let flow: Flow?
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class App: Instantiable, @unchecked Sendable {
	    public init(flowBuilder: Instantiator<Flow>) {
	        self.flowBuilder = flowBuilder
	    }

	    @Instantiated public let flowBuilder: Instantiator<Flow>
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

	extension App {
	    public convenience init() {
	        func __safeDI_flowBuilder() -> Flow {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(flow: nil)
	            }
	            let cardBuilder = Instantiator<Card> {
	                __safeDI_cardBuilder(flow: nil)
	            }
	            return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	        }
	        func __safeDI_panelBuilder(flow: Flow?) -> Panel {
	            let nextFlowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
	            let stepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	            return Panel(nextFlowBuilder: nextFlowBuilder, stepBuilder: stepBuilder, flow: nil)
	        }
	        func __safeDI_cardBuilder(flow: Flow?) -> Card {
	            let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	            return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	        }
	        func __safeDI_nextStepBuilder() -> Step {
	            let flow: Flow = __safeDI_flowBuilder()
	            let card: Card = __safeDI_cardBuilder(flow: flow)
	            return Step(card: card, flow: flow)
	        }
	        let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
	        self.init(flowBuilder: flowBuilder)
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

	extension App {
	    public convenience init() {
	        func __safeDI_flowBuilder() -> Flow {
	            func __safeDI_panelBuilder(flow: Flow?) -> Panel {
	                func __safeDI_nextFlowBuilder() -> Flow {
	                    let panelBuilder = Instantiator<Panel> {
	                        __safeDI_panelBuilder(flow: flow)
	                    }
	                    func __safeDI_cardBuilder(flow: Flow?) -> Card {
	                        func __safeDI_nextStepBuilder() -> Step {
	                            func __safeDI_flow() -> Flow {
	                                let panelBuilder = Instantiator<Panel> {
	                                    __safeDI_panelBuilder(flow: nil)
	                                }
	                                let cardBuilder = Instantiator<Card> {
	                                    __safeDI_cardBuilder(flow: nil)
	                                }
	                                return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                            }
	                            let flow: Flow = __safeDI_flow()
	                            func __safeDI_card() -> Card {
	                                let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                                return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                            }
	                            let card: Card = __safeDI_card()
	                            return Step(card: card, flow: flow)
	                        }
	                        let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                        return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                    }
	                    let cardBuilder = Instantiator<Card> {
	                        __safeDI_cardBuilder(flow: flow)
	                    }
	                    return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                }
	                let nextFlowBuilder = Instantiator<Flow>(__safeDI_nextFlowBuilder)
	                func __safeDI_stepBuilder() -> Step {
	                    func __safeDI_flow() -> Flow {
	                        let panelBuilder = Instantiator<Panel> {
	                            __safeDI_panelBuilder(flow: nil)
	                        }
	                        func __safeDI_cardBuilder() -> Card {
	                            func __safeDI_nextStepBuilder() -> Step {
	                                let flow: Flow = __safeDI_flow()
	                                func __safeDI_card() -> Card {
	                                    let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                                    return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                                }
	                                let card: Card = __safeDI_card()
	                                return Step(card: card, flow: flow)
	                            }
	                            let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                            return Card(nextStepBuilder: nextStepBuilder, flow: nil)
	                        }
	                        let cardBuilder = Instantiator<Card>(__safeDI_cardBuilder)
	                        return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                    }
	                    let flow: Flow = __safeDI_flow()
	                    func __safeDI_card(flow: Flow?) -> Card {
	                        func __safeDI_nextStepBuilder() -> Step {
	                            func __safeDI_flow() -> Flow {
	                                let panelBuilder = Instantiator<Panel> {
	                                    __safeDI_panelBuilder(flow: nil)
	                                }
	                                func __safeDI_cardBuilder() -> Card {
	                                    let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                                    return Card(nextStepBuilder: nextStepBuilder, flow: nil)
	                                }
	                                let cardBuilder = Instantiator<Card>(__safeDI_cardBuilder)
	                                return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                            }
	                            let flow: Flow = __safeDI_flow()
	                            let card: Card = __safeDI_card(flow: flow)
	                            return Step(card: card, flow: flow)
	                        }
	                        let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                        return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                    }
	                    let card: Card = __safeDI_card(flow: flow)
	                    return Step(card: card, flow: flow)
	                }
	                let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
	                return Panel(nextFlowBuilder: nextFlowBuilder, stepBuilder: stepBuilder, flow: flow)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(flow: nil)
	            }
	            func __safeDI_cardBuilder(flow: Flow?) -> Card {
	                func __safeDI_nextStepBuilder() -> Step {
	                    func __safeDI_flow() -> Flow {
	                        func __safeDI_panelBuilder() -> Panel {
	                            func __safeDI_nextFlowBuilder() -> Flow {
	                                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                                let cardBuilder = Instantiator<Card> {
	                                    __safeDI_cardBuilder(flow: nil)
	                                }
	                                return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                            }
	                            let nextFlowBuilder = Instantiator<Flow>(__safeDI_nextFlowBuilder)
	                            func __safeDI_stepBuilder() -> Step {
	                                let flow: Flow = __safeDI_flow()
	                                func __safeDI_card() -> Card {
	                                    let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                                    return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                                }
	                                let card: Card = __safeDI_card()
	                                return Step(card: card, flow: flow)
	                            }
	                            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
	                            return Panel(nextFlowBuilder: nextFlowBuilder, stepBuilder: stepBuilder, flow: nil)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                        let cardBuilder = Instantiator<Card> {
	                            __safeDI_cardBuilder(flow: nil)
	                        }
	                        return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	                    }
	                    let flow: Flow = __safeDI_flow()
	                    func __safeDI_card() -> Card {
	                        let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                        return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	                    }
	                    let card: Card = __safeDI_card()
	                    return Step(card: card, flow: flow)
	                }
	                let nextStepBuilder = Instantiator<Step>(__safeDI_nextStepBuilder)
	                return Card(nextStepBuilder: nextStepBuilder, flow: flow)
	            }
	            let cardBuilder = Instantiator<Card> {
	                __safeDI_cardBuilder(flow: nil)
	            }
	            return Flow(panelBuilder: panelBuilder, cardBuilder: cardBuilder)
	        }
	        let flowBuilder = Instantiator<Flow>(__safeDI_flowBuilder)
	        self.init(flowBuilder: flowBuilder)
	    }
	}
	"""

	/// What release 2.4.5 wrote for `Feature` in the same run: its imports alone, as `Feature` declares no root.
	private static let release245FeatureCode = generatedFileHeader + "#if canImport(SafeDI)\nimport SafeDI\n#endif\n\n"

	// MARK: Known issues

	/// The seeds whose graphs fail today, each with its outcome. A fix that clears one fails
	/// `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds`, so the entry goes with the fix.
	/// Each is a `flowCycle` graph whose `Flow` or `Panel` declares its members in the other order, which the tool refuses
	/// where 2.4.5 generates it (the draw's own documentation says why).
	static let knownIssues: [UInt64: GraphFuzzerVariantReadsRootStatementOracle.Outcome] = [
		29: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S29_App`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		36: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S36_App`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		45: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S45_App`: production root tree (kind notLaidOut). Please file an issue with this graph."),
		46: .rejected(causeLine: "App.swift:4:1: error: SafeDI cannot yet generate code for `S46_App`: production root tree (kind notLaidOut). Please file an issue with this graph."),
	]

	// MARK: Private

	/// Enough seeds that each shape of the fix is drawn at least `acceptedSeedFloorOfEachShape` times (43 of the 75: 10
	/// mocks of a lazy `detail`, 33 `flowCycle` graphs), at a default run of about 45 seconds: a mock whose cycles enter
	/// places of the plain form declares their types at file scope, so its graph compiles and is compared apart.
	private static let floorSeedCount: UInt64 = 75
	/// Half of the 71 of the 75 the tool accepts today.
	private static let acceptedSeedFloor = 35
	/// The floor on the accepted graphs of each shape of the fix (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let acceptedSeedFloorOfEachShape = 10
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// Enough seeds that each roll is accepted at least `acceptedSeedFloorOfEachRoll` times
	/// (`isAccepted_acceptsEachRollAtLeastTheFloor_ofTheRollsSeeds`, about 25 seconds), the rarest being a `Detail` held by
	/// value beside a plain `detailBuilder` in production, 16 of the 600.
	private static let rollFloorSeedCount: UInt64 = 600
	/// The floor on the accepted graphs of each roll (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let acceptedSeedFloorOfEachRoll = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`).
	private static let reFindingSeeds: [UInt64] = [1, 3, 7, 20, 25, 28]
}
