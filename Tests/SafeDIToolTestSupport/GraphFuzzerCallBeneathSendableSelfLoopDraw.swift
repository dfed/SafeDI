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

/// The draw of group 141: a call of another module's public mock beneath a mock that builds itself again through a
/// `SendableInstantiator`. `LapBadge` (feature) declares `generateMock: .public` and an internal initializer, now and then
/// with a default-valued parameter it keeps (`flag`); `LapPanel` (app) declares a mock, internal or public, builds itself
/// again through `SendableInstantiator<LapPanel>` (`lapPanelBuilder`), and builds `LapBadge` by value, through an
/// `Instantiator` or through a `SendableInstantiator` (`Wrapper`), declared before or after its own builder. So the call
/// of `LapBadge.mock()` is built at the mock's root and inside the `@Sendable` function of `LapPanel`'s loop, each of which
/// reads `LapBadge`'s override from its own overrides: the root's `SafeDIOverrides`, and the configuration the loop entered.
/// Both modules set `mockConditionalCompilation: nil`, so that the compile check, which sets no condition, compiles the mocks.
///
/// What each probe reads, as 2.4.5's generated mocks read it and as "Overriding a mock's dependencies" in the Manual says: a
/// `LapBadge` its own `mock()` builds (its `flag` is the default, `true`) at the root and one and two laps into the loop
/// where nothing is overridden; the instance the root's override returns at the root; and the instance an override in the
/// loop's configuration returns one lap into the loop.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// Cells not drawn, each with its reason:
/// - `LapPanel` beside `LapBadge` in one module: `LapBadge` is then built inline, not called, and the fix changes only the
///   places a call of another module's public mock takes; the public mock corpus draws inline builds beneath loops.
/// - Erased and lazy wrappers of `LapBadge` and of the loop: each reaches the same call function and the same entered
///   configuration as the instantiator of the same `Sendable` form, which the draw holds.
/// - A production root: the defect is in mock code alone, and production code of this shape builds no configuration.
/// - The call inside a fill beneath the loop: `LapBadge` declares no hole, so nothing fills it; a call made inside another
///   public mock's fill is the fills' own cause (queue row 96-2, a hole of a call inside a fill is not carried up), which
///   fails on the line and with this fix alike, and waits on the fills' owner.
/// - The call beneath a type between `LapPanel` and it, inside the loop (`Row` building `LapBadge`): the line and this fix
///   both fail it while 2.4.5 compiles it, a cause of its own (queue rows r141f-r25 and r141f-r12, found by this fix's
///   reader); drawing it would only add known issues this fix does not touch.
/// - `LapBadge` received rather than built (required, of the optional form, or only if available), inside the loop from
///   the root or from a type between: likewise a separate cause the line and this fix fail alike (queue rows r141f-r09,
///   r141f-r24 and r141f-r14). A received `LapBadge` is no call, so the places this fix clears are not its.
/// - `LapBadge` built under two parents (the root and `LapPanel`, or two mocks): the fix decides for each call declaration
///   alone (`NodeRecords+MockEnteredSlots.swift`, the public mock call filter), so a second parent adds a second call of the
///   drawn kind and no new decision; the root's own call outside the loop is what the root probes read.
/// - `LapBadge` spelled otherwise than its plain name: a generic type cannot declare a public mock (the macro's
///   `publicMockOnGenericType`, `FixableInstantiableError.swift`); a typealias names no `@Instantiable` type, so the property
///   is a hole the mock takes rather than a call (the tool reports a public mock's hole of an internal alias), which this fix
///   does not reach; `any P` through `fulfillingAdditionalTypes` needs an erased builder,
///   left out above; and a nested type changes only how the call is spelled, which the public mock corpus draws, not which
///   places the call takes.
/// - `LapBadge` instantiated only if available (`@Instantiated(onlyIfAvailable: true)`): a type built only if available is
///   one nothing builds; it is passed `nil` or a received instance, so no call of `LapBadge`'s mock is built and the places
///   this fix clears are not reached.
/// - A closure, `@Sendable` closure, optional closure or tuple spelling of `LapBadge`'s property: none names an
///   `@Instantiable` type, so the property is a hole the mock takes, never a call of another module's public mock.
/// - A type beneath `LapBadge` in its own tree: `LapBadge`'s public mock builds its own tree in its own module, and the
///   call passes it only `LapBadge`'s override; what `LapBadge`'s tree builds is the public mock's, not the caller's places.
/// - Differing mock conditions in the two modules: a consumer's mock then cannot call the public mock ("Calling a public
///   mock from another module"), as in the public mock corpus.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerCallBeneathSendableSelfLoopOracle`).
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerCallBeneathSendableSelfLoopDrawTests`), with its
/// other tests about 55 s of processor time in a debug build.
enum GraphFuzzerCallBeneathSendableSelfLoopDraw {
	/// "pmkSlLap" in ASCII.
	static let randomSeedMask: UInt64 = 0x706D6B536C4C6170

	/// How `LapPanel` holds `LapBadge`.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator

		/// The property's label in `LapPanel`, which is also the label of its override.
		var label: String {
			switch self {
			case .value:
				"lapBadge"
			case .instantiator, .sendableInstantiator:
				"lapBadgeBuilder"
			}
		}

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			}
		}

		/// The step a probe takes from `LapPanel` to the built `LapBadge`.
		var step: String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator, .sendableInstantiator:
				".\(label).instantiate()"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `LapPanel`'s mock is public (`.public`) rather than internal (`true`).
		let panelMockIsPublic: Bool
		/// How `LapPanel` holds `LapBadge`.
		let badgeWrapper: Wrapper
		/// Whether `LapPanel` declares `LapBadge`'s property before its own builder.
		let badgeDeclaredFirst: Bool
		/// Whether `LapBadge`'s initializer takes `flag: Bool = true`, which it keeps.
		let badgeTakesDefault: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the shape of the fix: the shape whose graphs fail with the fix reverted.
		var isTheFixShape: Bool {
			badgeWrapper != .value
		}
	}

	/// A read of one probe: its name, its expression, and what it reads by the draw.
	struct ProbePath: Equatable {
		let name: String
		let expression: String
		let expected: String
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let panelMockIsPublic = random.percentChance(50)
		let badgeWrapper = random.element(of: Wrapper.allCases)
		let badgeDeclaredFirst = random.percentChance(50)
		let badgeTakesDefault = random.percentChance(50)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		return Draw(
			seed: seed,
			panelMockIsPublic: panelMockIsPublic,
			badgeWrapper: badgeWrapper,
			badgeDeclaredFirst: badgeDeclaredFirst,
			badgeTakesDefault: badgeTakesDefault,
			integration: integration,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own, each with a
	/// `SafeDIConfiguration.swift` that sets `mockConditionalCompilation: nil`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let badgeType = "\(prefix)LapBadge"
		let panelType = "\(prefix)LapPanel"
		let configuration = "import SafeDI\n\n#SafeDIConfiguration(mockConditionalCompilation: nil)\n"
		var badge = ["@Instantiable(generateMock: .public)", "public final class \(badgeType): Instantiable, @unchecked Sendable {"]
		if draw.badgeTakesDefault {
			badge += ["    init(flag: Bool = true) {", "        self.flag = flag", "    }", "", "    public let flag: Bool"]
		} else {
			badge += ["    init() {}"]
		}
		badge += ["}", ""]
		let panelBuilder = (label: "lapPanelBuilder", type: "SendableInstantiator<\(panelType)>")
		let badgeMember = (label: draw.badgeWrapper.label, type: draw.badgeWrapper.spelling(of: badgeType))
		let members = draw.badgeDeclaredFirst ? [badgeMember, panelBuilder] : [panelBuilder, badgeMember]
		var panel = ["@Instantiable(generateMock: \(draw.panelMockIsPublic ? ".public" : "true"))", "public final class \(panelType): Instantiable, @unchecked Sendable {"]
		panel.append("    public init(" + members.map { "\($0.label): \($0.type)" }.joined(separator: ", ") + ") {")
		panel += members.map { "        self.\($0.label) = \($0.label)" }
		panel += ["    }", ""]
		panel += members.map { "    @Instantiated public let \($0.label): \($0.type)" }
		panel += ["}", ""]
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: [
				"Feature.swift": "import SafeDI\n\n" + badge.joined(separator: "\n"),
				"SafeDIConfiguration.swift": configuration,
			]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: [
				"App.swift": "import Feature\nimport SafeDI\n\n" + panel.joined(separator: "\n"),
				"SafeDIConfiguration.swift": configuration,
			], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each builds `LapPanel`'s mock as `n0`, and names what the `LapBadge` it reaches is.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let panel = "\(prefix)LapPanel"
		let step = draw.badgeWrapper.step
		let label = draw.badgeWrapper.label
		// A `LapBadge` nothing overrides is its own mock's: its kept default where it takes one.
		let built = draw.badgeTakesDefault ? "badge.flag ? \"mock, flag true\" : \"mock, flag false\"" : "\"mock\""
		let expectedBuilt = draw.badgeTakesDefault ? "mock, flag true" : "mock"
		func read(_ name: String, _ statements: [String], expected: String) -> ProbePath {
			ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		return [
			read("root \(label)", ["let n0 = \(panel).mock()", "let badge = n0\(step)", "return \(built)"], expected: expectedBuilt),
			read("loop \(label)", ["let n0 = \(panel).mock()", "let badge = n0.lapPanelBuilder.instantiate()\(step)", "return \(built)"], expected: expectedBuilt),
			read("second lap \(label)", ["let n0 = \(panel).mock()", "let badge = n0.lapPanelBuilder.instantiate().lapPanelBuilder.instantiate()\(step)", "return \(built)"], expected: expectedBuilt),
			read("root override \(label)", ["let made = \(prefix)LapBadge.mock()", "let n0 = \(panel).mock(safeDIOverrides: .init(\(label): { made }))", "return n0\(step) === made ? \"root override\" : \"other\""], expected: "root override"),
			read("loop override \(label)", ["let made = \(prefix)LapBadge.mock()", "let n0 = \(panel).mock(safeDIOverrides: .init(lapPanelBuilder: .init(\(label): { made })))", "return n0.lapPanelBuilder.instantiate()\(step) === made ? \"loop override\" : \"other\""], expected: "loop override"),
		]
	}
}

/// The judge of a graph of `GraphFuzzerCallBeneathSendableSelfLoopDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerCallBeneathSendableSelfLoopOracle {
	/// How a graph fared: accepted and judged sound, accepted and not judged, or the first way it failed.
	enum Outcome: Equatable {
		case passed
		/// The tool accepts the graph, and nothing compiled it or judged what it builds: compile verification is off.
		case valuesNotJudged
		case rejected(causeLine: String)
		case generatedCodeDoesNotCompile(causeLine: String)
		case generatedCodeDrawsWarning(causeLine: String)
		case probesDoNotRun(causeLine: String)
		case readsOtherValues(causeLine: String)
		/// The graph compiled and has no probe, so nothing judged what it builds: it neither passes nor counts toward a
		/// judged floor, and one such graph does not stop the rest of a draw.
		case noProbes

		/// Whether the oracle compared what the graph builds with the draw.
		var isJudged: Bool {
			switch self {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun, .noProbes:
				false
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerCallBeneathSendableSelfLoopDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "call beneath Sendable self-loop seed \(draw.seed)", modules: GraphFuzzerCallBeneathSendableSelfLoopDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerCallBeneathSendableSelfLoopDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerCallBeneathSendableSelfLoopDraw.Draw],
		probePaths: (GraphFuzzerCallBeneathSendableSelfLoopDraw.Draw) -> [GraphFuzzerCallBeneathSendableSelfLoopDraw.ProbePath] = GraphFuzzerCallBeneathSendableSelfLoopDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "call beneath Sendable self-loop seed \($0.seed)", modules: GraphFuzzerCallBeneathSendableSelfLoopDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
	}

	/// Judges each of `graphs`, in their order, as `outcomes(of:probePaths:editingGeneratedCode:)` judges a draw's.
	static func outcomes(of graphs: [Graph], editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 }) async throws -> [Outcome] {
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: graphs, concurrent: ProcessInfo.processInfo.activeProcessorCount) { graph in
			try await generation(of: graph, editingGeneratedCode: editingGeneratedCode)
		}
		var outcomes = [Outcome?](repeating: nil, count: graphs.count)
		var accepted = [(index: Int, modules: [GeneratedModule])]()
		for (index, generation) in generations.enumerated() {
			switch generation {
			case let .rejected(causeLine):
				outcomes[index] = .rejected(causeLine: causeLine)
			case let .accepted(modules):
				accepted.append((index, modules))
			}
		}
		guard compileVerificationIsEnabled else {
			return outcomes.map { $0 ?? .valuesNotJudged }
		}
		// One compile of each module for every graph of one layout; a graph's files carry its index (`g<index>_`).
		var compiled = [(index: Int, modules: [GeneratedModule])]()
		for batch in Dictionary(grouping: accepted, by: { $0.modules.map(\.layout) }).values.sorted(by: { $0[0].index < $1[0].index }) {
			for (index, outcome) in try await compileOutcomes(of: batch) {
				if let outcome {
					outcomes[index] = outcome
				} else if let graph = batch.first(where: { $0.index == index }) {
					compiled.append(graph)
				}
			}
		}
		compiled.sort { $0.index < $1.index }
		// A graph with no probe compiled, and nothing compares what it builds.
		for graph in compiled where graphs[graph.index].probePaths.isEmpty {
			outcomes[graph.index] = .noProbes
		}
		compiled.removeAll { graphs[$0.index].probePaths.isEmpty }
		let valueGraphs = compiled.map { graph in
			DifferentialValueGraph(
				name: graphs[graph.index].name,
				path: DifferentialValuePath(modules: graph.modules.map { $0.valueModule(prefix: "") }),
				probePairs: graphs[graph.index].probePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: valueGraphs, filesToDelete: &filesToDelete) ?? []
		for (graph, comparison) in zip(compiled, comparisons) {
			outcomes[graph.index] = try outcome(of: comparison.result, probePaths: graphs[graph.index].probePaths)
		}
		return outcomes.map { $0 ?? .valuesNotJudged }
	}

	/// One module of an accepted graph: its fixture's files and the code generated for it, both by file name.
	private struct GeneratedModule: Sendable {
		let name: String
		let packageName: String
		let dependencies: [String]
		let fixtureFiles: [String: String]
		let generatedFiles: [String: String]

		/// What a batch of graphs must share to compile together: each module's name, package and dependencies.
		var layout: String {
			"\(name) \(packageName) \(dependencies.joined(separator: ","))"
		}

		/// The module for the value comparator, its files' names starting with `prefix`.
		func valueModule(prefix: String) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(uniqueKeysWithValues: fixtureFiles.map { (prefix + $0.key, $0.value) }),
				generatedFiles: Dictionary(uniqueKeysWithValues: generatedFiles.map { (prefix + $0.key, $0.value) }),
			)
		}
	}

	/// What the tool made of one graph: the error it reported, or each module's files and generated code.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case accepted([GeneratedModule])

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .accepted:
				true
			}
		}
	}

	private static func generation(of graph: Graph, editingGeneratedCode: (String) -> String = { $0 }) async throws -> Generation {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The batched compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: graph.modules, integration: graph.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		return try .accepted(graph.modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return GeneratedModule(
				name: module.name,
				packageName: module.packageName,
				dependencies: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode),
			)
		})
	}

	/// Compiles `batch`, graphs of one layout, with the shared compile check (`verifyModulesCompile`): each module of every
	/// graph in one compile, with `-package-name`, `ExistentialAny` and the verifier's warning filter. A warning is its
	/// graph's by the prefix of its file's name. When the batch does not compile, each graph is compiled alone, so that a
	/// failure is its own graph's.
	/// - Returns: Each graph's outcome by its index: `nil` for one that compiled without a warning in its generated code.
	private static func compileOutcomes(of batch: [(index: Int, modules: [GeneratedModule])]) async throws -> [(Int, Outcome?)] {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let directory = TestTemporaryDirectory.root.appendingPathComponent("call-beneath-sendable-self-loop-draw-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)
		var sources = [ModuleCompileSources]()
		for (moduleIndex, module) in batch[0].modules.enumerated() {
			var inputFiles = [URL]()
			var generatedFiles = [String: String]()
			for graph in batch {
				let prefixed = graph.modules[moduleIndex].valueModule(prefix: "g\(graph.index)_")
				for (fileName, content) in prefixed.fixtureFiles.sorted(by: { $0.key < $1.key }) {
					let file = directory.appendingPathComponent(module.name).appendingPathComponent(fileName)
					try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
					try content.write(to: file, atomically: true, encoding: .utf8)
					inputFiles.append(file)
				}
				generatedFiles.merge(prefixed.generatedFiles) { first, _ in first }
			}
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				inputSwiftFiles: inputFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return batch.map { ($0.index, .valuesNotJudged) }
		}
		if let failure = compilation.failure {
			guard batch.count > 1 else {
				// Fixture source that does not compile on its own is the draw's error, not the generator's.
				if case let .inputsFailedOnTheirOwn(result) = failure.failure {
					throw GraphFuzzerInfrastructureError(description: "The fixture of graph \(batch[0].index) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
				}
				return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
			}
			var outcomes = [(Int, Outcome?)]()
			for graph in batch {
				try await outcomes += compileOutcomes(of: [graph])
			}
			return outcomes
		}
		return batch.map { graph in
			let prefix = "g\(graph.index)_"
			for module in compilation.modules {
				if let warning = module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }) {
					return (graph.index, .generatedCodeDrawsWarning(causeLine: "\(module.moduleName): " + causeLine(of: warning)))
				}
			}
			return (graph.index, nil)
		}
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerCallBeneathSendableSelfLoopDraw.ProbePath]) throws -> Outcome {
		switch result {
		case let .success(comparison):
			guard let difference = comparison.differences.first else { return .passed }
			let expected = probePaths.first { $0.name == difference.probe }?.expected ?? "(no probe)"
			return .readsOtherValues(causeLine: "\(difference.probe): reads \(difference.feature) where the draw reads \(expected)")
		case let .failure(error):
			switch error.stage {
			case let .compilingModule(moduleName):
				return .generatedCodeDoesNotCompile(causeLine: "\(moduleName): " + causeLine(of: firstErrorLine(of: error.description)))
			case .compilingProbes, .runningProbes:
				return .probesDoNotRun(causeLine: causeLine(of: firstErrorLine(of: error.description)))
			case .locatingBuildArtifacts, .compilingRuntime:
				throw error
			}
		}
	}

	/// The first line of `details`, with every path cut to its file name, so that it names no directory of one run.
	static func causeLine(of details: String) -> String {
		String(details.prefix { $0 != "\n" })
			.replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
			// The batched compile's names of one graph's files (`g<index>_`).
			.replacingOccurrences(of: #"(^|[\s_/])g[0-9]+_"#, with: "$1", options: .regularExpression)
	}

	/// The first line of `output` that reports an error, or its first line where none does.
	private static func firstErrorLine(of output: String) -> String {
		let lines = output.components(separatedBy: "\n")
		return lines.first { $0.contains("error:") } ?? lines.first { !$0.isEmpty } ?? ""
	}

	private static func deleting(_ files: [URL]) {
		for file in files {
			try? FileManager.default.removeItem(at: file)
		}
	}
}
