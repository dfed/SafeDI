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

/// The draw of a call of another module's public mock built inside a mock's `@Sendable` cycle function. `Feed` declares
/// `Badge` (`generateMock: .public`), which takes no overrides. `App`'s `Root` (`generateMock: .public`) builds `Panel`
/// through a `SendableInstantiator`, and `Panel` builds itself again the same way, so `Panel`'s function is `@Sendable`
/// and takes the places its cycle enters; `Panel` builds `Badge` in one of five wrappers (`BadgeForm`: by value, plain and
/// `Sendable` instantiators, and the two lazy wrappers). Each of `Badge`, `Panel` and `Root` may take a parameter with a
/// default value, which makes a node's function take the places too. The closure that overrides `Badge`'s call is
/// `@Sendable` in `Panel`'s configuration, and the function that builds `Badge` takes it as such; taken as a plain
/// closure with the places, it is not `Sendable`, and the mock does not compile. Every type's name starts with `P<seed>_`
/// (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// Three more choices put `Badge` under more than one parent and move the declarations: `Root` may build a `Badge` of
/// its own in `Panel`'s form (`rootAlsoBuildsBadge`), so the mock is called from `Root`'s plain body and from `Panel`'s
/// `@Sendable` function; `Panel` may open `Card` through a `SendableInstantiator`, and `Card` open `Panel` again and
/// build a `Badge` of its own (`cardMemberBuildsBadge`), so two members of one `@Sendable` cycle each build it; and
/// `Panel` (with `Card`) may be declared before `Root` in `App`'s file (`panelDeclaredFirst`).
///
/// Each probe overrides `Badge`'s calls through `Root`'s `SafeDIOverrides` (`panelBuilder`'s field for `Badge`, and
/// `Root`'s own field) with a closure that returns one `Badge` made before the mock, and reads by identity one `Badge`:
/// the one the `Panel` that `Root`'s `panelBuilder` builds holds, and `Root`'s own, where 2.4.5 reads the overriding
/// instance ("override"); and that `Panel`'s `Card`'s, which no field reaches, since `Panel`'s configuration leaves
/// `Card`'s out where the cycle closes through it, so 2.4.5 reads another instance ("other").
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest; every graph crosses the module boundary, as the call is another module's mock.
///
/// Cells not drawn, each with its reason:
/// - A call whose mock takes overrides: its overrides are not a closure, and the fix spells only a closure's type; that
///   shape does not compile on the line for another reason ("`Badge.SafeDIOverrides` does not conform to `Sendable`"),
///   a queue row of its own.
/// - `Badge` received by `Panel`, required or only if available: `Panel`'s function then builds no call, so nothing
///   takes the closure.
/// - Erased instantiators of `Badge`: they build the call through the same function and closure as `Instantiator`.
/// - `Badge` beneath a type of the boundary or inside a fill: the shape has no seam or hole; the call is built where the
///   places are entered, which is the read the fix changes.
/// - A plain (not `Sendable`) cycle around the call: its places are not `Sendable`, so its closure keeps the plain form;
///   such a cycle building a `SendableInstantiator<Badge>` fails on the line in left-out configurations, a queue row of
///   its own.
/// - `Badge` as `Panel`'s own property versus a property of the tree above `Panel` (received): a received `Badge` is not
///   built in `Panel`'s function, so no call there takes the closure (the received cell above).
/// - Spellings of the property's type: a closure, a `@Sendable` closure, an optional closure and a tuple name no
///   `@Instantiable` type, so no public mock call builds them. `any P` (`fulfilledByType:`), a nested type, a generic
///   argument and a typealias change only the type the override closure returns, as `publicMockCallOverrideType` spells it
///   for the line; the fix adds `@Sendable` around that spelling and changes nothing inside it, so a spelling the line
///   gets right stays right. Only a plain class is drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerSendableLoopPublicCallOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerSendableLoopPublicCallDrawTests`), with its other
/// tests about 105 s of processor time in a debug build.
enum GraphFuzzerSendableLoopPublicCallDraw {
	/// "SLoopPub" in ASCII.
	static let randomSeedMask: UInt64 = 0x534C6F6F70507562

	/// How `Panel` holds `Badge`.
	enum BadgeForm: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy
		case sendableLazy

		/// The property's label in `Panel`, which names its field in `Panel`'s configuration too.
		var label: String {
			switch self {
			case .value:
				"badge"
			case .instantiator, .sendableInstantiator:
				"badgeBuilder"
			case .lazy, .sendableLazy:
				"lazyBadge"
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
			case .lazy:
				"LazilyInstantiated<\(type)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from `Panel` to the built `Badge`.
		var step: String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator, .sendableInstantiator:
				".\(label).instantiate()"
			case .lazy, .sendableLazy:
				".\(label).instance"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Badge`'s initializer takes `stamp: Stamp = Stamp()`.
		let badgeTakesDefault: Bool
		/// Whether `Panel`'s initializer takes `stamp: Stamp = Stamp()`.
		let panelTakesDefault: Bool
		/// Whether `Root`'s initializer takes `stamp: Stamp = Stamp()`.
		let rootTakesDefault: Bool
		/// How `Panel` holds `Badge`.
		let badgeForm: BadgeForm
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Root` builds a `Badge` of its own too (`rootBadge…`, in `Panel`'s form), so `Badge`'s mock is called
		/// under two parents: `Root`'s plain body and `Panel`'s `@Sendable` function.
		let rootAlsoBuildsBadge: Bool
		/// Whether `Panel` opens `Card` through a `SendableInstantiator`, and `Card` opens `Panel` again and builds a `Badge`
		/// of its own (`cardBadge…`, in `Panel`'s form): two members of one `@Sendable` cycle each build `Badge`.
		let cardMemberBuildsBadge: Bool
		/// Whether `Panel` (and `Card`) are declared before `Root` in `App`'s file.
		let panelDeclaredFirst: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"P\(seed)_"
		}

		/// Whether this is the shape of the fix: `Badge`, whose mock takes a parameter with a default value, is built in a
		/// function of its own, which then takes the places with the closure that overrides it. Built by value, `Badge` is
		/// built in `Panel`'s function, and without the parameter its function takes no places.
		var isTheFixShape: Bool {
			badgeTakesDefault && badgeForm != .value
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
		return Draw(
			seed: seed,
			badgeTakesDefault: random.percentChance(50),
			panelTakesDefault: random.percentChance(50),
			rootTakesDefault: random.percentChance(50),
			badgeForm: random.element(of: BadgeForm.allCases),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			// Drawn after every choice above, so adding them changed no earlier choice of any seed.
			rootAlsoBuildsBadge: random.percentChance(50),
			cardMemberBuildsBadge: random.percentChance(50),
			panelDeclaredFirst: random.percentChance(50),
		)
	}

	/// The modules of `draw`: `Feed`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let stamp = "stamp: \(prefix)Stamp = \(prefix)Stamp()"
		let feed = """
		import SafeDI

		public protocol \(prefix)Marking: AnyObject, Sendable {}

		public final class \(prefix)Stamp: Sendable {
		    public init() {}
		}

		@Instantiable(generateMock: .public)
		public final class \(prefix)Badge: Instantiable, Sendable {
		    init(\(draw.badgeTakesDefault ? stamp : "")) {}
		}

		"""
		let form = draw.badgeForm
		let badgeType = form.spelling(of: "\(prefix)Badge")
		let cardBuilder = "cardBuilder: SendableInstantiator<\(prefix)Card>"
		let panelParameters = ["panelBuilder: SendableInstantiator<\(prefix)Panel>", "\(form.label): \(badgeType)"] + (draw.cardMemberBuildsBadge ? [cardBuilder] : []) + (draw.panelTakesDefault ? [stamp] : [])
		let rootBadgeLabel = rootBadgeLabel(of: form)
		let rootParameters = ["panelBuilder: SendableInstantiator<\(prefix)Panel>"] + (draw.rootAlsoBuildsBadge ? ["\(rootBadgeLabel): \(badgeType)"] : []) + (draw.rootTakesDefault ? [stamp] : [])
		let rootBadgeAssignment = draw.rootAlsoBuildsBadge ? "\n        self.\(rootBadgeLabel) = \(rootBadgeLabel)" : ""
		let rootBadgeDeclaration = draw.rootAlsoBuildsBadge ? "\n    @Instantiated public let \(rootBadgeLabel): \(badgeType)" : ""
		let root = """
		@Instantiable(generateMock: .public)
		public final class \(prefix)Root: Instantiable {
		    public init(\(rootParameters.joined(separator: ", "))) {
		        self.panelBuilder = panelBuilder\(rootBadgeAssignment)
		    }

		    @Instantiated public let panelBuilder: SendableInstantiator<\(prefix)Panel>\(rootBadgeDeclaration)
		}
		"""
		let cardAssignment = draw.cardMemberBuildsBadge ? "\n        self.cardBuilder = cardBuilder" : ""
		let cardDeclaration = draw.cardMemberBuildsBadge ? "\n    @Instantiated public let \(cardBuilder)" : ""
		let panel = """
		@Instantiable
		public final class \(prefix)Panel: Instantiable, @unchecked Sendable {
		    public init(\(panelParameters.joined(separator: ", "))) {
		        self.panelBuilder = panelBuilder
		        self.\(form.label) = \(form.label)\(cardAssignment)
		    }

		    @Instantiated public let panelBuilder: SendableInstantiator<\(prefix)Panel>
		    @Instantiated public let \(form.label): \(badgeType)\(cardDeclaration)
		}
		"""
		let cardBadgeLabel = memberBadgeLabel(of: form, prefix: "card")
		let card = """
		@Instantiable
		public final class \(prefix)Card: Instantiable, @unchecked Sendable {
		    public init(panelBuilder: SendableInstantiator<\(prefix)Panel>, \(cardBadgeLabel): \(badgeType)) {
		        self.panelBuilder = panelBuilder
		        self.\(cardBadgeLabel) = \(cardBadgeLabel)
		    }

		    @Instantiated public let panelBuilder: SendableInstantiator<\(prefix)Panel>
		    @Instantiated public let \(cardBadgeLabel): \(badgeType)
		}
		"""
		let cycle = draw.cardMemberBuildsBadge ? [panel, card] : [panel]
		let declarations = draw.panelDeclaredFirst ? cycle + [root] : [root] + cycle
		let app = """
		import Feed
		import SafeDI

		\(declarations.joined(separator: "\n\n"))

		"""
		return [
			ModuleFixture(name: "Feed", packageName: "feedpkg", swiftFileContentByFilePath: ["Badge.swift": feed]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["Root.swift": app], dependencies: ["Feed"]),
		]
	}

	/// The label of `Root`'s own `Badge` in `form`, where it builds one (`rootAlsoBuildsBadge`).
	static func rootBadgeLabel(of form: BadgeForm) -> String {
		memberBadgeLabel(of: form, prefix: "root")
	}

	/// The label of a type's own `Badge` in `form`, `prefix` and `form`'s label joined: a label of its own, since one
	/// label declared again along one root-to-leaf branch is a discouraged shape.
	static func memberBadgeLabel(of form: BadgeForm, prefix: String) -> String {
		prefix + form.label.prefix(1).uppercased() + String(form.label.dropFirst())
	}

	/// The probes of `draw`'s graph: each overrides `Badge`'s calls with a closure returning one `Badge` made first, and
	/// names by identity the `Badge` the first `Panel` holds, its `Card`'s where it opens one, and `Root`'s own where
	/// `Root` builds one too: 2.4.5 reads the overriding `Badge` at `Panel`'s and `Root`'s, and another at `Card`'s.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let form = draw.badgeForm
		let rootBadgeLabel = rootBadgeLabel(of: form)
		let cardBadgeLabel = memberBadgeLabel(of: form, prefix: "card")
		let overrides = "panelBuilder: .init(\(form.label): { marked })" + (draw.rootAlsoBuildsBadge ? ", \(rootBadgeLabel): { marked }" : "")
		func probe(named name: String, reading read: String, expected: String = "override") -> ProbePath {
			let statements = [
				"let marked = \(prefix)Badge.mock()",
				"let n0 = \(prefix)Root.mock(safeDIOverrides: .init(\(overrides)))",
				read,
				"if n2 === marked { return \"override\" }",
				"return \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		// The step from a holder to its `Badge` without the label: `.instantiate()`, `.instance` or nothing.
		let badgeStep = String(form.step.dropFirst(form.label.count + 1))
		var probes = [probe(named: "Root panelBuilder \(form.label) overridden", reading: "let n2 = n0.panelBuilder.instantiate()\(form.step)")]
		if draw.cardMemberBuildsBadge {
			// `Panel`'s configuration leaves `Card`'s out (the cycle closes through it), so no field of `Root`'s overrides
			// reaches `Card`'s `Badge`: 2.4.5 builds it with its own mock, another instance than the overriding one.
			probes.append(probe(named: "Root panelBuilder cardBuilder \(cardBadgeLabel) another instance than Panel's override", reading: "let n2 = n0.panelBuilder.instantiate().cardBuilder.instantiate().\(cardBadgeLabel)\(badgeStep)", expected: "other"))
		}
		if draw.rootAlsoBuildsBadge {
			probes.append(probe(named: "Root \(rootBadgeLabel) overridden", reading: "let n2 = n0.\(rootBadgeLabel)\(badgeStep)"))
		}
		return probes
	}
}

/// The judge of a graph of `GraphFuzzerSendableLoopPublicCallDraw`, built from the shared oracles alone. The tool generates each module
/// as the draw's integration runs it, as Bazel does (`.moduleInfo`) or as the SwiftPM plugin does (`.swiftPackagePlugin`); the
/// shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, once for all accepted graphs of one layout (the modules' names, packages and dependencies, which the
/// integration does not change, so the graphs of both integrations share one compile of each module), with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSendableLoopPublicCallOracle {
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
	static func isAccepted(_ draw: GraphFuzzerSendableLoopPublicCallDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "sendable loop public call seed \(draw.seed)", modules: GraphFuzzerSendableLoopPublicCallDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerSendableLoopPublicCallDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerSendableLoopPublicCallDraw.Draw],
		probePaths: (GraphFuzzerSendableLoopPublicCallDraw.Draw) -> [GraphFuzzerSendableLoopPublicCallDraw.ProbePath] = GraphFuzzerSendableLoopPublicCallDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "sendable loop public call seed \($0.seed)", modules: GraphFuzzerSendableLoopPublicCallDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("sendable-loop-public-call-draw-\(UUID().uuidString)")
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
				} else {
					return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
				}
			}
			var outcomes = [(Int, Outcome?)]()
			for graph in batch {
				try await outcomes += compileOutcomes(of: [graph])
			}
			return outcomes
		} else {
			return batch.map { graph in
				let prefix = "g\(graph.index)_"
				// The first module's warning about this graph's files, in module order.
				let warning = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }).map { "\(module.moduleName): " + causeLine(of: $0) }
				}.first
				return (graph.index, warning.map { .generatedCodeDrawsWarning(causeLine: $0) })
			}
		}
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerSendableLoopPublicCallDraw.ProbePath]) throws -> Outcome {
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
