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

/// The nil-closer draw (`GraphFuzzerNilCloserDraw`): a loop closer that calls a function reading a label only as `nil`,
/// below a type that forwards a label of that name as another type, judged by the template's oracle
/// (`GraphFuzzerTemplateOracle`).
///
/// The template's tests (`SafeDIToolGraphFuzzerTemplateDrawTests`) each have a counterpart here of the same name, or a
/// reason: `generate_readsTheServiceRootBuilt_whenALeafOfTheFeatureModuleIsBuiltInASendableInstantiator` pins the
/// template's own shape, and this draw's shape is pinned whole by the two `generate_buildsEveryReaderWithNil_…` tests;
/// `outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget` and
/// `probePaths_throw_whenTheGraphHasMorePathsThanTheLimit` belong to the optional nearest-declaration part, which this
/// draw does not use.
struct SafeDIToolGraphFuzzerNilCloserDrawTests {
	@Test
	func draw_isTheSameGraph_whenDrawnTwiceFromOneSeed() {
		for seed in UInt64(0)..<Self.floorSeedCount {
			let first = GraphFuzzerNilCloserDraw.draw(seed: seed)
			let second = GraphFuzzerNilCloserDraw.draw(seed: seed)
			#expect(first == second, "Seed \(seed)")
			#expect(GraphFuzzerNilCloserDraw.modules(of: first).map(\.swiftFileContentByFilePath) == GraphFuzzerNilCloserDraw.modules(of: second).map(\.swiftFileContentByFilePath), "Seed \(seed)")
			#expect(GraphFuzzerNilCloserDraw.probePaths(of: first) == GraphFuzzerNilCloserDraw.probePaths(of: second), "Seed \(seed)")
		}
	}

	@Test
	func draw_drawsEachShapeOfTheDraw_inTheFloorsSeeds() {
		let draws = (UInt64(0)..<Self.floorSeedCount).map(GraphFuzzerNilCloserDraw.draw(seed:))
		for form in GraphFuzzerNilCloserDraw.Form.allCases {
			#expect(draws.contains { $0.rootHubForm == form && $0.isTheFixShape }, "root \(form)")
		}
		// Each of the five builders plain and erased, in loops of plain and of `Sendable` types: the reader is built through
		// a plain `Instantiator`, whose `nil` read the probe reads directly, and through an erased one.
		for isSendable in [false, true] {
			for builder in 0..<5 {
				for wrapper in GraphFuzzerNilCloserDraw.Wrapper.allCases {
					#expect(draws.contains { $0.isSendable == isSendable && $0.builders[builder].wrapper == wrapper && $0.isTheFixShape }, "sendable \(isSendable) builder \(builder) \(wrapper)")
				}
			}
		}
		// `Reader`'s closer declared before and after its builder of `Forwarder`, and each order of `Hub`'s and
		// `Forwarder`'s properties.
		#expect(draws.contains { $0.readerDeclaresCloserFirst && $0.isTheFixShape })
		#expect(draws.contains { !$0.readerDeclaresCloserFirst && $0.isTheFixShape })
		#expect(Set(draws.map(\.readerOrder)).count == 6)
		#expect(Set(draws.map(\.hubOrder)).count == 2)
		#expect(Set(draws.map(\.forwarderOrder)).count == 2)
		// Reads across the module boundary and within one module, each in the fix's shape, and in one file and a file per type.
		for loopInFeatureModule in [false, true] {
			#expect(draws.contains { $0.isTheFixShape && $0.loopInFeatureModule == loopInFeatureModule }, "feature \(loopInFeatureModule)")
			for declaresEachTypeInItsOwnFile in [false, true] {
				#expect(draws.contains { $0.loopInFeatureModule == loopInFeatureModule && $0.declaresEachTypeInItsOwnFile == declaresEachTypeInItsOwnFile }, "feature \(loopInFeatureModule) own files \(declaresEachTypeInItsOwnFile)")
			}
		}
		#expect(draws.contains { $0.isTheFixShape && $0.loopInFeatureModule && $0.declaresEachTypeInItsOwnFile })
		for integration in MultiModuleIntegration.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.integration == integration }, "integration \(integration)")
		}
		for forwardedSpelling in GraphFuzzerNilCloserDraw.ForwardedSpelling.allCases {
			#expect(draws.contains { $0.isTheFixShape && $0.forwardedSpelling == forwardedSpelling }, "forwarded \(forwardedSpelling)")
		}
		#expect(draws.count(where: \.isTheFixShape) >= Self.judgedSeedFloor, "The fix's shape is drawn at least as often as the judged floor")
	}

	/// The fix's shape is drawn in exactly the seeds recorded as refused with the closer filter reverted, and seed 13. The
	/// list is recorded, not run here: with the filter reverted, `outcomes_failOnlyAsKnownIssues_inTheFloorsSeeds` failed on
	/// exactly `seedsRefusedWithTheFixReverted`, and the tool generated every other seed's roots. Of the fix's shape, only
	/// seed 13 (`Reader`'s closer declared first, `Hub`'s builder of `Reader` before `Mate`'s, types not `Sendable`) is
	/// generated with the filter reverted too.
	@Test
	func draw_drawsTheFixsShape_inExactlyTheSeedsRecordedAsRefusedWithTheFixRevertedAndSeedThirteen() {
		let seeds = (UInt64(0)..<Self.floorSeedCount).filter { GraphFuzzerNilCloserDraw.draw(seed: $0).isTheFixShape }
		#expect(seeds == (Self.seedsRefusedWithTheFixReverted + [13]).sorted())
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func isAccepted_acceptsAtLeastTheFloor_ofTheFloorsSeeds() async throws {
		let seeds = Array(UInt64(0)..<Self.floorSeedCount)
		let accepted = try await GraphFuzzerOracle.valuesInOrder(of: seeds, concurrent: ProcessInfo.processInfo.activeProcessorCount) { seed in
			try await GraphFuzzerNilCloserDraw.isAccepted(GraphFuzzerNilCloserDraw.draw(seed: seed))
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
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: seeds.map(GraphFuzzerNilCloserDraw.draw(seed:)))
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
		// With the closer filter reverted (`valueReads[target].contains(label)` in `escapingReadsOfBody`,
		// TypeKeyBody+Reads.swift), the tool refuses each of these seeds' roots ("production root tree (kind notLaidOut)");
		// with the fix, each is generated, compiles, and reads `nnnnnf`: every `Reader`'s `hub` is `nil`.
		#expect(!Self.reFindingSeeds.isEmpty)
		let draws = Self.reFindingSeeds.map(GraphFuzzerNilCloserDraw.draw(seed:))
		for draw in draws {
			#expect(draw.isTheFixShape, "Seed \(draw.seed) is not of the fix's shape")
		}
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: draws)
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			#expect(outcome == .passed, "Seed \(seed) fails: \(outcome)")
		}
	}

	/// The oracle fails a graph whose probe expects what the graph does not read, so a pass means the values were compared.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryProbeExpectsAnotherInstance() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilCloserDraw.draw(seed:))) { draw in
			GraphFuzzerNilCloserDraw.probePaths(of: draw).map { GraphFuzzerNilCloserDraw.ProbePath(name: $0.name, expression: $0.expression, expected: "a read the draw never makes") }
		}
		for (seed, outcome) in zip(Self.reFindingSeeds, outcomes) {
			guard case .readsOtherValues = outcome else {
				Issue.record("Seed \(seed) is not failed by a probe that expects another instance: \(outcome)")
				continue
			}
		}
	}

	/// The probe tells `Forwarder`'s read of the `Hub` it is handed apart from `Root`'s: a `Forwarder` handed `Root`'s
	/// `hub` instead of the second `Hub` reads `o` where the draw reads `f`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenTheForwarderIsHandedAnotherHub() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: [GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])]) { draw in
			GraphFuzzerNilCloserDraw.probePaths(of: draw).map { GraphFuzzerNilCloserDraw.ProbePath(name: $0.name, expression: $0.expression.replacingOccurrences(of: "forwarderBuilder.instantiate(forwarded)", with: "forwarderBuilder.instantiate(hub)"), expected: $0.expected) }
		}
		#expect(outcomes == [.readsOtherValues(causeLine: "Root reader hub: reads String \"nnnnno\" where the draw reads nnnnnf")])
	}

	/// The probe tells a `Reader` handed a value of `hub` apart from one handed `nil`: generated code that builds every
	/// `Reader` with another `Reader` as its `hub` reads `v` five times where the draw reads `n`.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_readOtherValues_whenEveryReaderIsHandedAValue() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: [GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode.split(separator: "\n", omittingEmptySubsequences: false).map { line in
				guard line.contains("Reader("), line.contains("hub: nil"), let call = line.components(separatedBy: "return ").last else { return String(line) }
				return line.replacingOccurrences(of: "hub: nil", with: "hub: " + call)
			}.joined(separator: "\n")
		})
		#expect(outcomes == [.readsOtherValues(causeLine: "Root reader hub: reads String \"vvvvvf\" where the draw reads nnnnnf")])
	}

	/// A graph with no probe is not judged: it does not pass and does not count toward the judged floor, and the graphs
	/// beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Judges values, which the comparator compiles only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayNoProbes_whenAGraphHasNoProbe() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilCloserDraw.draw(seed:))) { draw in
			draw.seed == Self.reFindingSeeds[0] ? [] : GraphFuzzerNilCloserDraw.probePaths(of: draw)
		}
		#expect(outcomes == [.noProbes] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
		#expect(!GraphFuzzerTemplateOracle.Outcome.noProbes.isJudged)
	}

	/// The oracle fails a graph whose generated code does not compile, so a pass means the code was compiled.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDoesNotCompile_whenTheGeneratedCodeIsBroken() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: [GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate let brokenOnPurpose: Int = \"not an integer\"\n"
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"App: App+SafeDI.swift:43:36: error: cannot convert value of type 'String' to specified type 'Int'"#)])
	}

	/// The oracle fails a graph whose generated code draws a warning its fixture does not, with `ExistentialAny` on.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayGeneratedCodeDrawsWarning_whenTheGeneratedCodeDropsAnAny() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: [GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])], editingGeneratedCode: { generatedCode in
			generatedCode + "\nprivate protocol DrawsAWarningOnPurpose {}\nprivate func drawsAWarningOnPurpose(_ value: DrawsAWarningOnPurpose) {}\n"
		})
		#expect(outcomes == [.generatedCodeDrawsWarning(causeLine: "App: App+SafeDI.swift:44:46: warning: use of protocol 'DrawsAWarningOnPurpose' as a type must be written 'any DrawsAWarningOnPurpose'; this will be an error in a future Swift language mode [#ExistentialAny]")])
	}

	/// Where compile verification is off, nothing judges what a graph builds, so no accepted graph passes.
	@Test(.enabled(if: !compileVerificationIsEnabled, "Shows what the oracle says when compile verification is disabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_sayValuesWereNotJudged_whenCompileVerificationIsDisabled() async throws {
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilCloserDraw.draw(seed:)))
		#expect(outcomes == Self.reFindingSeeds.map { _ in .valuesNotJudged })
	}

	/// The template's oracle, which judges this draw, says a graph the tool refuses is rejected, with the tool's error.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_reject_whenTheToolRefusesTheGraph() async throws {
		let draw = GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])
		let graph = Self.graph(of: draw, addingToApp: "Stray.swift", content: """
		@Instantiable(isRoot: true)
		public final class Stray: Instantiable {
		    public init(leaf: StrayLeaf) {
		        self.leaf = leaf
		    }

		    @Instantiated public let leaf: StrayLeaf
		}

		@Instantiable
		public final class StrayLeaf: Instantiable {
		    public init(missing: StrayMissing) {
		        self.missing = missing
		    }

		    @Received public let missing: StrayMissing
		}

		public final class StrayMissing {}
		""")
		let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [graph])
		#expect(outcomes == [.rejected(causeLine: "Stray.swift:16:5: error: @Received property `missing: StrayMissing` is not @Instantiated or @Forwarded in chain: Stray -> StrayLeaf. No @Instantiable declaration fulfills `StrayMissing`, so SafeDI cannot instantiate it. Decorate `StrayMissing`, or an extension of it, with @Instantiable, or list `StrayMissing` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let missing: StrayMissing` on `Stray` or on another type in the chain to fix. Or declare `@Forwarded let missing: StrayMissing` on a type below `Stray` in the chain, and pass the value to the `Instantiator` that builds that type.")])
	}

	/// The template's oracle compiles each graph of a batch that does not compile alone, so that the failure is the
	/// broken graph's and the graphs beside it are judged as usual.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles generated code, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_failOnlyTheBrokenGraph_whenItsBatchDoesNotCompile() async throws {
		let brokenPrefix = GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0]).typePrefix
		let outcomes = try await GraphFuzzerNilCloserDraw.outcomes(of: Self.reFindingSeeds.map(GraphFuzzerNilCloserDraw.draw(seed:)), editingGeneratedCode: { generatedCode in
			generatedCode.contains(brokenPrefix) ? generatedCode + "\nprivate let brokenOnPurpose: Int = \"not an integer\"\n" : generatedCode
		})
		#expect(outcomes == [.generatedCodeDoesNotCompile(causeLine: #"App: App+SafeDI.swift:43:36: error: cannot convert value of type 'String' to specified type 'Int'"#)] + Self.reFindingSeeds.dropFirst().map { _ in .passed })
	}

	/// The template's oracle reports a fixture that does not compile on its own as the draw's error, never as a failure
	/// of the generated code.
	@Test(.enabled(if: compileVerificationIsEnabled, "Compiles the fixture, which happens only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func outcomes_throw_whenTheFixtureDoesNotCompileOnItsOwn() async throws {
		let draw = GraphFuzzerNilCloserDraw.draw(seed: Self.reFindingSeeds[0])
		let graph = Self.graph(of: draw, addingToApp: "Broken.swift", content: "let fixtureBrokenOnPurpose: Int = \"not an integer\"\n")
		do {
			let outcomes = try await GraphFuzzerTemplateOracle.outcomes(of: [graph])
			Issue.record("A fixture that does not compile is judged: \(outcomes)")
		} catch let error as GraphFuzzerInfrastructureError {
			#expect(GraphFuzzerTemplateOracle.causeLine(of: error.description) == #"The fixture of graph 0 does not compile on its own: input_1_Broken.swift:2:35: error: cannot convert value of type 'String' to specified type 'Int'"#)
		}
	}

	/// `draw`'s graph with its own probes and one more file in its `App` module.
	private static func graph(of draw: GraphFuzzerNilCloserDraw.Draw, addingToApp fileName: String, content: String) -> GraphFuzzerTemplateOracle.Graph {
		let modules = GraphFuzzerNilCloserDraw.modules(of: draw).map { module in
			module.name == "App"
				? ModuleFixture(name: module.name, packageName: module.packageName, swiftFileContentByFilePath: module.swiftFileContentByFilePath.merging([fileName: content]) { first, _ in first }, dependencies: module.dependencies)
				: module
		}
		return GraphFuzzerTemplateOracle.Graph(name: "nil closer seed \(draw.seed)", modules: modules, integration: draw.integration, probePaths: GraphFuzzerNilCloserDraw.probePaths(of: draw))
	}

	// MARK: The fix's own graph

	/// The fix's smallest graph, generated whole, and its values compared with what release 2.4.5's generated code builds:
	/// the loop in `Feature`, `Root` in `App`. `Hub` builds `Reader` through an `Instantiator` and `Forwarder` through an
	/// erased builder, and `Mate` erased; the closers of the loops through `Reader` call `Reader`'s function, which reads
	/// `hub` only as `nil`, beneath `Forwarder`'s forwarded `hub`. The line refuses the root ("production root tree (kind
	/// notLaidOut)"); the fixed tool hands that function no `hub`, so `Reader`'s function is one function of the root.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func generate_buildsEveryReaderWithNil_whenLoopClosersOfTheFeatureModuleCallAReaderBeneathAForwardedHub() async throws {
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
	func generate_buildsEveryReaderWithNil_whenLoopClosersOfTheFeatureModuleCallAReaderBeneathAForwardedHubUnderTheSwiftPackagePlugin() async throws {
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

	/// The five reads of `Reader`'s `hub` and `Forwarder`'s read of its own, as the draw's probe takes them.
	private static let fixProbe = "{ () -> String in let root = Root(); let hub = root.hub; let reader = hub.readerBuilder.instantiate(); let forwarded = reader.hubBuilder.instantiate(); let forwarder = reader.forwarderBuilder.instantiate(forwarded); let readerBelowForwarder = forwarder.anyReaderBuilder.instantiate().value; let readerClosedByReader = forwarded.readerBuilder.instantiate(); let mate = hub.anyMateBuilder.instantiate().value; let readerClosedByMate = mate.hubBuilder.instantiate().readerBuilder.instantiate(); let readerClosedBelowForwarder = readerBelowForwarder.hubBuilder.instantiate().readerBuilder.instantiate(); let reads = [reader, readerBelowForwarder, readerClosedByReader, readerClosedByMate, readerClosedBelowForwarder].map { $0.hub == nil ? \"n\" : \"v\" }.joined(); return reads + (forwarder.hub === forwarded ? \"f\" : \"o\") }()"

	private static let featureSource = """
	import SafeDI

	@Instantiable
	public final class Hub: Instantiable {
	    public init(anyMateBuilder: ErasedInstantiator<(), AnyMate>, readerBuilder: Instantiator<Reader>) {
	        self.anyMateBuilder = anyMateBuilder
	        self.readerBuilder = readerBuilder
	    }

	    @Instantiated(fulfilledByType: "Mate", erasedToConcreteExistential: true) public let anyMateBuilder: ErasedInstantiator<(), AnyMate>
	    @Instantiated public let readerBuilder: Instantiator<Reader>
	}

	@Instantiable
	public final class Mate: Instantiable {
	    public init(hubBuilder: Instantiator<Hub>) {
	        self.hubBuilder = hubBuilder
	    }

	    @Instantiated public let hubBuilder: Instantiator<Hub>
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(hub: Reader?, forwarderBuilder: Instantiator<Forwarder>, hubBuilder: Instantiator<Hub>) {
	        self.hub = hub
	        self.forwarderBuilder = forwarderBuilder
	        self.hubBuilder = hubBuilder
	    }

	    @Received(onlyIfAvailable: true) public let hub: Reader?
	    @Instantiated public let forwarderBuilder: Instantiator<Forwarder>
	    @Instantiated public let hubBuilder: Instantiator<Hub>
	}

	@Instantiable
	public final class Forwarder: Instantiable {
	    public init(anyReaderBuilder: ErasedInstantiator<(), AnyReader>, hub: Hub) {
	        self.anyReaderBuilder = anyReaderBuilder
	        self.hub = hub
	    }

	    @Instantiated(fulfilledByType: "Reader", erasedToConcreteExistential: true) public let anyReaderBuilder: ErasedInstantiator<(), AnyReader>
	    @Forwarded public let hub: Hub
	}

	public final class AnyMate {
	    public init(_ value: Mate) {
	        self.value = value
	    }

	    public let value: Mate
	}

	public final class AnyReader {
	    public init(_ value: Reader) {
	        self.value = value
	    }

	    public let value: Reader
	}
	"""

	private static let appSource = """
	import Feature
	import SafeDI

	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hub: Hub) {
	        self.hub = hub
	    }

	    @Instantiated public let hub: Hub
	}
	"""

	/// What the fixed tool generates for `App`: one function of the root per type, each `Reader` built with `nil`.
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
	        func __safeDI_hub() -> Hub {
	            let anyMateBuilder = ErasedInstantiator<(), AnyMate> {
	                AnyMate(__safeDI_anyMateBuilder())
	            }
	            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	            return Hub(anyMateBuilder: anyMateBuilder, readerBuilder: readerBuilder)
	        }
	        func __safeDI_anyMateBuilder() -> Mate {
	            let hubBuilder = Instantiator<Hub>(__safeDI_hub)
	            return Mate(hubBuilder: hubBuilder)
	        }
	        func __safeDI_readerBuilder() -> Reader {
	            let forwarderBuilder = Instantiator<Forwarder> {
	                __safeDI_forwarderBuilder(hub: $0)
	            }
	            let hubBuilder = Instantiator<Hub>(__safeDI_hub)
	            return Reader(hub: nil, forwarderBuilder: forwarderBuilder, hubBuilder: hubBuilder)
	        }
	        func __safeDI_forwarderBuilder(hub: Hub) -> Forwarder {
	            let anyReaderBuilder = ErasedInstantiator<(), AnyReader> {
	                AnyReader(__safeDI_readerBuilder())
	            }
	            return Forwarder(anyReaderBuilder: anyReaderBuilder, hub: hub)
	        }
	        let hub: Hub = __safeDI_hub()
	        self.init(hub: hub)
	    }
	}
	"""

	/// What release 2.4.5's `SafeDITool generate` wrote for `App`, run on the fixture per module as Bazel runs it, on
	/// 2026-12-13 (the value kit's `SafeDITool-2.4.5`).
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
	        func __safeDI_hub() -> Hub {
	            func __safeDI_anyMateBuilder(hub: Reader?) -> Mate {
	                func __safeDI_hubBuilder(hub: Reader?) -> Hub {
	                    let anyMateBuilder = ErasedInstantiator<(), AnyMate> {
	                        AnyMate(__safeDI_anyMateBuilder(hub: hub))
	                    }
	                    func __safeDI_readerBuilder() -> Reader {
	                        func __safeDI_forwarderBuilder(hub: Hub) -> Forwarder {
	                            func __safeDI_anyReaderBuilder() -> Reader {
	                                let forwarderBuilder = Instantiator<Forwarder> {
	                                    __safeDI_forwarderBuilder(hub: $0)
	                                }
	                                let hubBuilder = Instantiator<Hub> {
	                                    __safeDI_hubBuilder(hub: nil)
	                                }
	                                return Reader(hub: nil, forwarderBuilder: forwarderBuilder, hubBuilder: hubBuilder)
	                            }
	                            let anyReaderBuilder = ErasedInstantiator<(), AnyReader> {
	                                AnyReader(__safeDI_anyReaderBuilder())
	                            }
	                            return Forwarder(anyReaderBuilder: anyReaderBuilder, hub: hub)
	                        }
	                        let forwarderBuilder = Instantiator<Forwarder> {
	                            __safeDI_forwarderBuilder(hub: $0)
	                        }
	                        let hubBuilder = Instantiator<Hub> {
	                            __safeDI_hubBuilder(hub: hub)
	                        }
	                        return Reader(hub: hub, forwarderBuilder: forwarderBuilder, hubBuilder: hubBuilder)
	                    }
	                    let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	                    return Hub(anyMateBuilder: anyMateBuilder, readerBuilder: readerBuilder)
	                }
	                let hubBuilder = Instantiator<Hub> {
	                    __safeDI_hubBuilder(hub: hub)
	                }
	                return Mate(hubBuilder: hubBuilder)
	            }
	            let anyMateBuilder = ErasedInstantiator<(), AnyMate> {
	                AnyMate(__safeDI_anyMateBuilder(hub: nil))
	            }
	            func __safeDI_readerBuilder(hub: Reader?) -> Reader {
	                func __safeDI_forwarderBuilder(hub: Hub) -> Forwarder {
	                    func __safeDI_anyReaderBuilder() -> Reader {
	                        let forwarderBuilder = Instantiator<Forwarder> {
	                            __safeDI_forwarderBuilder(hub: $0)
	                        }
	                        func __safeDI_hubBuilder() -> Hub {
	                            func __safeDI_anyMateBuilder() -> Mate {
	                                let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                                return Mate(hubBuilder: hubBuilder)
	                            }
	                            let anyMateBuilder = ErasedInstantiator<(), AnyMate> {
	                                AnyMate(__safeDI_anyMateBuilder())
	                            }
	                            let readerBuilder = Instantiator<Reader> {
	                                __safeDI_readerBuilder(hub: nil)
	                            }
	                            return Hub(anyMateBuilder: anyMateBuilder, readerBuilder: readerBuilder)
	                        }
	                        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                        return Reader(hub: nil, forwarderBuilder: forwarderBuilder, hubBuilder: hubBuilder)
	                    }
	                    let anyReaderBuilder = ErasedInstantiator<(), AnyReader> {
	                        AnyReader(__safeDI_anyReaderBuilder())
	                    }
	                    return Forwarder(anyReaderBuilder: anyReaderBuilder, hub: hub)
	                }
	                let forwarderBuilder = Instantiator<Forwarder> {
	                    __safeDI_forwarderBuilder(hub: $0)
	                }
	                func __safeDI_hubBuilder() -> Hub {
	                    func __safeDI_anyMateBuilder() -> Mate {
	                        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                        return Mate(hubBuilder: hubBuilder)
	                    }
	                    let anyMateBuilder = ErasedInstantiator<(), AnyMate> {
	                        AnyMate(__safeDI_anyMateBuilder())
	                    }
	                    let readerBuilder = Instantiator<Reader> {
	                        __safeDI_readerBuilder(hub: hub)
	                    }
	                    return Hub(anyMateBuilder: anyMateBuilder, readerBuilder: readerBuilder)
	                }
	                let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                return Reader(hub: hub, forwarderBuilder: forwarderBuilder, hubBuilder: hubBuilder)
	            }
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(hub: nil)
	            }
	            return Hub(anyMateBuilder: anyMateBuilder, readerBuilder: readerBuilder)
	        }
	        let hub: Hub = __safeDI_hub()
	        self.init(hub: hub)
	    }
	}
	"""

	/// What release 2.4.5 wrote for `Feature` in the same run: its imports alone, as `Feature` declares no root.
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
	/// None: every one of the floor's 50 seeds passes.
	static let knownIssues: [UInt64: GraphFuzzerTemplateOracle.Outcome] = [:]

	// MARK: Private

	private static let floorSeedCount: UInt64 = 50
	/// Half of the 50 of the 50 the tool accepts today.
	private static let acceptedSeedFloor = 25
	/// The floor on the graphs whose values the oracle compares (`fuzzer-corpora.md`, "Floors beside the pins").
	private static let judgedSeedFloor = 10
	/// The seeds that fail with the fix reverted and pass with it (`outcomes_pass_forTheSeedsThatReFindTheFix`). Seed 1:
	/// `Root` builds `Hub` lazily, `Hub` builds `Reader` through a plain `Instantiator` and `Forwarder` builds it erased,
	/// `Forwarder` forwarding `hub` as `Hub`; seed 9: a `Sendable` loop, `Hub`'s builder of `Reader` erased and
	/// `Forwarder`'s plain, `hub` forwarded as `Hub?`; seed 11: `Root` holds `Hub` by value, `Hub`'s builder of `Reader`
	/// plain and `Forwarder`'s erased, `hub` forwarded as `any Hubbing`.
	private static let reFindingSeeds: [UInt64] = [1, 9, 11]
	/// The floor's seeds whose roots the tool refuses with the fix reverted ("production root tree (kind notLaidOut)"):
	/// 22 of the 50, each of the fix's shape (`Hub` and `Forwarder` build `Reader` through different wrappers). The 28
	/// others are generated with the fix reverted too: the 27 whose two builders of `Reader` share a wrapper, and seed 13.
	private static let seedsRefusedWithTheFixReverted: [UInt64] = [1, 9, 11, 12, 15, 16, 18, 19, 20, 21, 24, 25, 26, 30, 32, 36, 39, 40, 41, 42, 43, 48]
}
