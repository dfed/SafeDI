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

/// The draw of a public mock whose `@Sendable` function or actor argument builds a type another parent builds too. `App`'s
/// `Root` (`generateMock: .public`) builds `X` along two paths: through `A1` (and `A2`, two levels deep) and through `B1`.
/// Each path reaches `X` by an `Edge`: by value, through a plain or `Sendable` instantiator, through a lazy wrapper, or as an
/// actor's argument (the holder of `X` on that path, or two levels deep its first type, is an actor). A `SendableInstantiator`
/// builds `X` in a `@Sendable` function, and an actor's argument is built in a function of its own; either reads the
/// overrides of the nodes beneath it through locals its public mock extracts (an extraction), so where the other path builds
/// `X` outside it, every body that places `X` must bind the locals its record reads. `X` now and then takes a parameter with
/// a default value (`title`) and builds `Leaf`, a type of `Kit`. Every type's name starts with `N<seed>_` (`typePrefix`), so
/// that the comparator compiles many seeds' graphs into one batch.
///
/// Where `X` builds `Leaf`, each probe overrides `Leaf` on one readable path (`B1`'s, else `A1`'s) through `Root`'s
/// `SafeDIOverrides` with a closure that returns one `Leaf` made before the mock, and reads by identity the `Leaf` each
/// readable path's `X` holds: 2.4.5 reads the overriding `Leaf` on the overridden path ("override") and another on the
/// other path ("other"). Where both paths are readable, a probe reads whether the two paths' `X` are one instance: 2.4.5
/// builds two ("two"). A path through an actor is not readable: an actor's property is read only with `await`, and a probe is
/// a synchronous expression.
///
/// Every graph has two parents of `X`, one at the end of each path. The declaration order of the two paths in `Root` is
/// drawn (`rootDeclaresBFirst`).
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// Cells not drawn, each with its reason:
/// - An internal mock (`generateMock: true`): it extracts no locals for a `@Sendable` function or an actor, so the fix's rule
///   has nothing to bind there; the family run beside the fix found its 120 graphs equal to 2.4.5's on the line already.
/// - A received `X`: nothing beneath the receiver builds it, so no body places it.
/// - Erased instantiators: they build `X` through the same function and extraction as `Instantiator` and
///   `SendableInstantiator`.
/// - `SendableLazilyInstantiated`: its function is `@Sendable` as a `SendableInstantiator`'s is, and the family run judged
///   `LazilyInstantiated` and `SendableInstantiator` beside it.
/// - `Leaf` with a default-valued parameter of its own: the family's `leafField` cells read no extraction local the
///   `title` cells do not, and they were equal to 2.4.5 on the line and with the fix.
/// - A seam beneath `X`: the fix binds locals of `Root`'s own extraction, and `Leaf` in `Kit` stands for a type of another
///   module beneath it.
/// - Another module's public mock beneath `X` whose hole a type of `App` fills: the fix refuses it, and it did not compile
///   before the fix; `mock_refusesRoot_whenCallOfAnotherModulesPublicMockFillsPlaceBeneathTypeBuiltOutsideExtraction` pins the
///   refusal, and it is a queue row of its own ("safeDIBuilder read unbound outside a cycle").
/// - The cycle-slot form (an extraction inside a lazy cycle): the fix refuses it, and it does not compile on the line; it is
///   a queue row of its own ("cycle slot").
/// - Spellings of `X`'s type (closure, optional, tuple, `any P`, nested, generic, typealias): the fix changes which locals a
///   body binds, never how a type is spelled. Only a plain class is drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerNilMockArgumentsOracle`).
///
/// Cost: the ordinary suite judges 100 seeds (`SafeDIToolGraphFuzzerNilMockArgumentsDrawTests`), with its other tests
/// about 60 s of processor time in a debug build.
enum GraphFuzzerNilMockArgumentsDraw {
	/// "NilMockA" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E696C4D6F636B41

	/// How a path reaches `X`.
	enum Edge: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy
		case actor

		/// Whether the mock builds `X` beneath this edge in an extraction: a `@Sendable` function or an actor's argument.
		var isExtraction: Bool {
			switch self {
			case .sendableInstantiator, .actor:
				true
			case .value, .instantiator, .lazy:
				false
			}
		}

		/// The property's type for `type` across this edge. An actor's edge holds the type by value.
		func spelling(of type: String) -> String {
			switch self {
			case .value, .actor:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes across this edge, after the property's label.
		var step: String {
			switch self {
			case .value, .actor:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How the path through `A1` reaches `X`.
		let edgeA: Edge
		/// How the path through `B1` reaches `X`.
		let edgeB: Edge
		/// Whether the path through `A1` goes through `A2` too.
		let pathAIsTwoDeep: Bool
		/// Where the two-deep path's edge is: `Root`'s `a1` (or `A1` an actor) where true, else `A2`'s `x` (or `A2` an actor).
		let pathAEdgeIsFirst: Bool
		/// Whether `X`'s initializer takes `title: String = "d"`.
		let xTakesDefault: Bool
		/// Whether `X` builds `Leaf`.
		let xBuildsLeaf: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// Whether `Root` declares `b1` before `a1`.
		let rootDeclaresBFirst: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"N\(seed)_"
		}

		/// Whether this is the shape of the fix: an extraction builds `X` on one path, and the other path builds `X` too,
		/// outside it, so the bodies that place `X` read locals another body extracts.
		var isTheFixShape: Bool {
			edgeA.isExtraction || edgeB.isExtraction
		}

		/// Whether a probe can read the path through `A1` without `await`.
		var pathAIsReadable: Bool {
			edgeA != .actor
		}

		/// Whether a probe can read the path through `B1` without `await`.
		var pathBIsReadable: Bool {
			edgeB != .actor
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
			edgeA: random.element(of: Edge.allCases),
			edgeB: random.element(of: Edge.allCases),
			pathAIsTwoDeep: random.percentChance(40),
			pathAEdgeIsFirst: random.percentChance(50),
			xTakesDefault: random.percentChance(50),
			xBuildsLeaf: random.percentChance(70),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			rootDeclaresBFirst: random.percentChance(30),
		)
	}

	/// The modules of `draw`: `Kit`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let kit = """
		import SafeDI

		public protocol \(prefix)Marking: AnyObject, Sendable {}

		@Instantiable
		public final class \(prefix)Leaf: Instantiable, Sendable {
		    public init() {}
		}

		"""
		var xParameters = [(label: String, type: String)]()
		if draw.xBuildsLeaf {
			xParameters.append(("leaf", "\(prefix)Leaf"))
		}
		var declarations = [declaration(of: "\(prefix)X", properties: xParameters.map { ("@Instantiated", $0.label, $0.type) }, defaultTitle: draw.xTakesDefault)]
		// The path through `A1`: `Root` → `A1` → `X`, or `Root` → `A1` → `A2` → `X`.
		let pathA = draw.pathAIsTwoDeep ? ["A1", "A2"] : ["A1"]
		for (index, name) in pathA.enumerated() {
			let next = index + 1 < pathA.count ? pathA[index + 1] : "X"
			let holdsX = next == "X"
			let edgeIsHere = draw.pathAIsTwoDeep ? (draw.pathAEdgeIsFirst ? index == 0 : holdsX) : true
			let type = holdsX && edgeIsHere ? draw.edgeA.spelling(of: "\(prefix)X") : "\(prefix)\(next)"
			declarations.append(declaration(of: "\(prefix)\(name)", properties: [("@Instantiated", next.lowercased(), type)], isActor: draw.edgeA == .actor && edgeIsHere))
		}
		declarations.append(declaration(of: "\(prefix)B1", properties: [("@Instantiated", "x", draw.edgeB.spelling(of: "\(prefix)X"))], isActor: draw.edgeB == .actor))
		let a1Type = draw.pathAIsTwoDeep && draw.pathAEdgeIsFirst ? draw.edgeA.spelling(of: "\(prefix)A1") : "\(prefix)A1"
		var rootProperties = [("@Instantiated", "a1", a1Type), ("@Instantiated", "b1", "\(prefix)B1")]
		if draw.rootDeclaresBFirst {
			rootProperties.reverse()
		}
		declarations.append(declaration(of: "\(prefix)Root", properties: rootProperties, generatesPublicMock: true))
		let app = """
		import Kit
		import SafeDI

		\(declarations.joined(separator: "\n"))
		"""
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": kit]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Kit"]),
		]
	}

	/// One type of `App`: a class, or an actor, that stores each of its properties and, where `defaultTitle`, a `title` its
	/// initializer defaults.
	private static func declaration(of name: String, properties: [(attribute: String, label: String, type: String)], isActor: Bool = false, defaultTitle: Bool = false, generatesPublicMock: Bool = false) -> String {
		var parameters = properties.map { "\($0.label): \($0.type)" }
		var assignments = properties.map { "self.\($0.label) = \($0.label)" }
		var stored = properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		if defaultTitle {
			parameters.append("title: String = \"d\"")
			assignments.append("self.title = title")
			stored.append("    public let title: String")
		}
		let attribute = generatesPublicMock ? "@Instantiable(generateMock: .public)" : "@Instantiable"
		let kind = isActor ? "public actor \(name): Instantiable" : "public final class \(name): Instantiable, @unchecked Sendable"
		return """
		\(attribute)
		\(kind) {
		    public init(\(parameters.joined(separator: ", "))) {
		\(assignments.map { "        " + $0 }.joined(separator: "\n"))
		    }

		\(stored.joined(separator: "\n"))
		}

		"""
	}

	/// The expression that reads, from `n0`, the `X` the path through `A1` builds.
	static func pathAExpression(of draw: Draw) -> String {
		guard draw.pathAIsTwoDeep else { return "n0.a1.x\(draw.edgeA.step)" }
		return draw.pathAEdgeIsFirst ? "n0.a1\(draw.edgeA.step).a2.x" : "n0.a1.a2.x\(draw.edgeA.step)"
	}

	/// The expression that reads, from `n0`, the `X` the path through `B1` builds.
	static func pathBExpression(of draw: Draw) -> String {
		"n0.b1.x\(draw.edgeB.step)"
	}

	/// The probes of `draw`'s graph. Where `X` builds `Leaf`, each overrides `Leaf` on `B1`'s path where it is readable, else
	/// on `A1`'s, with a closure returning one `Leaf` made first, and names by identity the `Leaf` each readable path's `X`
	/// holds: 2.4.5 reads the overriding `Leaf` on the overridden path and another on the other. Where both paths are
	/// readable, one more reads whether they built one `X`: 2.4.5 builds two.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		var probes = [ProbePath]()
		if draw.xBuildsLeaf, draw.pathAIsReadable || draw.pathBIsReadable {
			let overridesPathB = draw.pathBIsReadable
			let leafOverride = ".init(leaf: { marked })"
			let overrides = if overridesPathB {
				".init(b1: .init(x: \(leafOverride)))"
			} else if draw.pathAIsTwoDeep {
				".init(a1: .init(a2: .init(x: \(leafOverride))))"
			} else {
				".init(a1: .init(x: \(leafOverride)))"
			}
			func probe(named name: String, reading read: String, expected: String) -> ProbePath {
				let statements = [
					"let marked = \(prefix)Leaf()",
					"let n0 = \(prefix)Root.mock(safeDIOverrides: \(overrides))",
					"let n2 = \(read).leaf",
					"if n2 === marked { return \"override\" }",
					"return \"other\"",
				]
				return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
			}
			if draw.pathBIsReadable {
				probes.append(probe(named: "b1 x leaf overridden", reading: pathBExpression(of: draw), expected: "override"))
			}
			if draw.pathAIsReadable {
				probes.append(probe(named: "a1 x leaf", reading: pathAExpression(of: draw), expected: overridesPathB ? "other" : "override"))
			}
		}
		if draw.pathAIsReadable, draw.pathBIsReadable {
			let statements = [
				"let n0 = \(prefix)Root.mock()",
				"if \(pathAExpression(of: draw)) === \(pathBExpression(of: draw)) { return \"one\" }",
				"return \"two\"",
			]
			probes.append(ProbePath(name: "a1 x and b1 x two instances", expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: "two"))
		}
		return probes
	}
}

/// The judge of a graph of `GraphFuzzerNilMockArgumentsDraw`, built from the shared oracles alone. The tool generates each module
/// as the draw's integration runs it, as Bazel does (`.moduleInfo`) or as the SwiftPM plugin does (`.swiftPackagePlugin`); the
/// shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, once for all accepted graphs of one layout (the modules' names, packages and dependencies, which the
/// integration does not change, so the graphs of both integrations share one compile of each module), with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerNilMockArgumentsOracle {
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
	static func isAccepted(_ draw: GraphFuzzerNilMockArgumentsDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "nil mock arguments seed \(draw.seed)", modules: GraphFuzzerNilMockArgumentsDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerNilMockArgumentsDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerNilMockArgumentsDraw.Draw],
		probePaths: (GraphFuzzerNilMockArgumentsDraw.Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] = GraphFuzzerNilMockArgumentsDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "nil mock arguments seed \($0.seed)", modules: GraphFuzzerNilMockArgumentsDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("nil-mock-arguments-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerNilMockArgumentsDraw.ProbePath]) throws -> Outcome {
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
