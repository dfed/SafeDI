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

/// The draw of a member of a mock root's loop that the root binds nowhere and a level beneath it binds. `A` receives
/// `bBuilder` (renamed `bBuilder2` in half the graphs) and builds the first level; `B` receives `aBuilder`, so `A` and
/// `B` are a loop through their builders (`Instantiator` or `SendableInstantiator`, `loopIsSendable`); the levels are
/// `C`, or a chain of one or two `D<n>` (`depth`) ending at `C`, the first held by value or through an instantiator
/// (`LevelForm`), the rest by value; and `C` builds `aBuilder` and, in most graphs, `bBuilder` too (`CBuilderForm`), so
/// `C`'s level binds the loop member `A` that `A`'s mock root binds nowhere. `A` is the mock root (`generateMock: true`),
/// or `Root` above it is (`rootAbove`), which builds `bBuilder` and `a`; `C` generates a mock of its own in some graphs
/// (`cGeneratesMock`). Every type is a `Sendable` final class, and its name starts with `M<seed>_` (`typePrefix`), so
/// that the comparator compiles many seeds' graphs into one batch; a type holding an `Instantiator` is
/// `@unchecked Sendable`.
///
/// Each probe overrides the mock root's `bBuilder` with a closure returning one `B` made before the mock (`viaRoot`)
/// and, where `C` builds `bBuilder`, `C`'s with another (`viaC`), then walks from the mock to `C` and reads by identity:
/// the `B` that `C`'s `aBuilder`'s `A` builds through its `bBuilder` (or `bBuilder2`), where 2.4.5 reads `viaC` when
/// `C` builds `bBuilder` and `viaRoot` otherwise (the nearest declaration of `bBuilder` above that `A`, which `A`'s
/// loop configuration carries); and, where `C` builds `bBuilder`, `C`'s own `bBuilder`'s `B`, `viaC` in 2.4.5.
///
/// The loop types are in `Feature`; `Root` is in `Feature` or in `App` (`rootInAppModule`), and `App` holds a root of
/// its own, `Host`, that builds nothing, so that every graph has two modules. The tool runs on the modules as Bazel
/// runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does (`.swiftPackagePlugin`) in the rest.
///
/// The axes of the shape matrix that are drawn:
/// - Integrations: `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and `.swiftPackagePlugin` in the rest.
/// - Module boundary: `Root` reads the loop across the boundary when it is in `App`, and within one module when it is in
///   `Feature`; a mock of `A` is in the loop's module, since `A` and `B` name each other and so share a module.
/// - The wrapper of the loop: `Instantiator` and `SendableInstantiator`.
/// - The wrapper of the first level: by value and both instantiators.
/// - The member bound by the level: `C` builds `aBuilder` in every graph (the fix's binding); `C`'s `bBuilder` is
///   built, received only if available, or absent, so `C`'s level binds one or both members.
/// - The levels between `A` and `C`: none, one or two.
/// - The mock root: `A`, renaming its receive or not, or `Root` above it; `C` generating a mock of its own or not.
/// - A type reached under two parents: `Root` builds `bBuilder` and `A` beneath it, so `B` is built at `Root` and
///   beneath `C`.
/// - The line's refusal (`isRefusedOnTheLine`): a `SendableInstantiator` level over a loop of `Instantiator`s where `C`
///   builds `bBuilder`, the draw's known issues.
///
/// Cells not drawn, each with its reason:
/// - An erased instantiator of the loop: it builds through the same function and configuration as `Instantiator`; a
///   lazy wrapper of the loop is a dependency cycle the tool rejects.
/// - Deeper levels in a wrapper: a level's form changes what holds it and nothing at `C`; they are by value.
/// - A second parent of `C`: it only adds steps above the read.
/// - The type's own property versus the tree's: `A` only receives `bBuilder`; `C` builds its own, which is what the probe
///   of `C`'s `A` reads, and a `C` that receives it is drawn.
/// - Declaration order: every type declares its members in one order; the fix makes the level's place a plan node of its
///   own, which no declaration order reaches.
/// - Spellings of a received property's type: the fix does not read how a type is spelled; a required receive spelled
///   other than its declaration is rejected as 2.4.5 rejects it, and `Optional<T>` received only if available is a
///   macro error, which no tool run sees.
/// - A `SendableInstantiator` level over a loop of `Instantiator`s where `C` does not build `bBuilder`: a builder that
///   is not `Sendable` is received inside a `@Sendable` function, which 2.4.5 rejects as the line does.
/// - A position inside a fill: the shape has no seam and no `generateMock: .public` type, so no fill exists in it.
/// - Production: the fix is in mock code only; the fix's hand-back `values:` line compares every production probe of its
///   family with 2.4.5 in both modes.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerRootLoopMemberOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerRootLoopMemberDrawTests`), with its other tests
/// about 285 s of processor time in a debug build.
enum GraphFuzzerRootLoopMemberDraw {
	/// "RootMemb" in ASCII.
	static let randomSeedMask: UInt64 = 0x526F6F744D656D62

	/// How `A` holds its first level.
	enum LevelForm: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
	}

	/// How `C` holds `bBuilder`, beside the `aBuilder` it builds in every graph.
	enum CBuilderForm: CaseIterable, Equatable {
		case instantiated
		case receivedOnlyIfAvailable
		case absent
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether the loop's builders are `SendableInstantiator`s, rather than `Instantiator`s.
		let loopIsSendable: Bool
		/// How `A` holds its first level.
		let levelForm: LevelForm
		/// Whether `A` receives `bBuilder` as `bBuilder2`.
		let renamed: Bool
		/// How `C` holds `bBuilder`.
		let cBuilderForm: CBuilderForm
		/// How many `D<n>` levels stand between `A` and `C`.
		let depth: Int
		/// Whether `C` generates a mock of its own.
		let cGeneratesMock: Bool
		/// Whether `Root`, above `A`, is the mock root, rather than `A`.
		let rootAbove: Bool
		/// Whether `Root` is declared in `App`, rather than beside the loop in `Feature`.
		let rootInAppModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"M\(seed)_"
		}

		/// The label of `A`'s receive of `bBuilder`.
		var aReceiveLabel: String {
			renamed ? "bBuilder2" : "bBuilder"
		}

		/// Whether this is the shape of the fix: `C` builds `bBuilder`, so its level binds both members, and the mock root
		/// binds `A`'s member nowhere, through a rename or a root above. With the fix reverted, `C`'s level calls `aBuilder`
		/// without declaring it, in every loop and level form the line generates ("cannot find 'aBuilder' in scope").
		var isTheFixShape: Bool {
			cBuilderForm == .instantiated && (renamed || rootAbove) && !isRefusedOnTheLine
		}

		/// Whether the line refuses the graph with the fix and without it ("mock built after records refused
		/// (notLaidOut)"), where 2.4.5 and 2.4.6 generate it: a `SendableInstantiator` level over a loop of
		/// `Instantiator`s (board cause fam-IS-instantiator-loop-sendable-level-notLaidOut), the draw's known issues.
		var isRefusedOnTheLine: Bool {
			!loopIsSendable && levelForm == .sendableInstantiator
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
		let loopIsSendable = random.percentChance(65)
		let cBuilderForm: CBuilderForm = random.percentChance(60) ? .instantiated : random.percentChance(50) ? .receivedOnlyIfAvailable : .absent
		// A `SendableInstantiator` level over a loop of `Instantiator`s receives a builder that is not `Sendable` inside a
		// `@Sendable` function wherever `C` does not build `bBuilder` itself, which 2.4.5 rejects as the line does.
		let sendableLevelAllowed = loopIsSendable || cBuilderForm == .instantiated
		let levelForm: LevelForm = random.percentChance(25) ? .instantiator : sendableLevelAllowed && random.percentChance(55) ? .sendableInstantiator : .value
		let renamed = random.percentChance(50)
		let depth = random.element(of: [0, 1, 2])
		let cGeneratesMock = random.percentChance(30)
		let rootAbove = random.percentChance(40)
		let rootInAppModule = rootAbove && random.percentChance(50)
		return Draw(
			seed: seed,
			loopIsSendable: loopIsSendable,
			levelForm: levelForm,
			renamed: renamed,
			cBuilderForm: cBuilderForm,
			depth: depth,
			cGeneratesMock: cGeneratesMock,
			rootAbove: rootAbove,
			rootInAppModule: rootInAppModule,
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The name of the level at `index` beneath `A`: `D0`, `D1` and so on, then `C`.
	static func levelType(at index: Int, of draw: Draw) -> String {
		index < draw.depth ? "D\(index)" : "C"
	}

	/// The label `A` holds its first level under, which names its field in `A`'s configuration too.
	static func firstLevelLabel(of draw: Draw) -> String {
		let label = lowercasedFirst(levelType(at: 0, of: draw))
		switch draw.levelForm {
		case .value:
			return label
		case .instantiator, .sendableInstantiator:
			return label + "Builder"
		}
	}

	/// The modules of `draw`: `Feature`, which holds the loop, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let loop = draw.loopIsSendable ? "SendableInstantiator" : "Instantiator"
		func wrapped(_ type: String) -> String {
			"\(loop)<\(prefix)\(type)>"
		}
		let receive = draw.renamed
			? Member(attribute: "@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: \(wrapped("B")).self)", label: "bBuilder2", type: wrapped("B"))
			: Member(attribute: "@Received", label: "bBuilder", type: wrapped("B"))
		let first = levelType(at: 0, of: draw)
		let firstType = switch draw.levelForm {
		case .value:
			"\(prefix)\(first)"
		case .instantiator:
			"Instantiator<\(prefix)\(first)>"
		case .sendableInstantiator:
			"SendableInstantiator<\(prefix)\(first)>"
		}
		var feature = [declaration(of: "A", prefix: prefix, members: [receive, Member(attribute: "@Instantiated", label: firstLevelLabel(of: draw), type: firstType)], macro: draw.rootAbove ? "@Instantiable" : "@Instantiable(generateMock: true)")]
		feature.append(declaration(of: "B", prefix: prefix, members: [Member(attribute: "@Received", label: "aBuilder", type: wrapped("A"))]))
		for index in 0..<draw.depth {
			let next = levelType(at: index + 1, of: draw)
			feature.append(declaration(of: "D\(index)", prefix: prefix, members: [Member(attribute: "@Instantiated", label: lowercasedFirst(next), type: "\(prefix)\(next)")]))
		}
		var cMembers = [Member(attribute: "@Instantiated", label: "aBuilder", type: wrapped("A"))]
		switch draw.cBuilderForm {
		case .instantiated:
			cMembers.append(Member(attribute: "@Instantiated", label: "bBuilder", type: wrapped("B")))
		case .receivedOnlyIfAvailable:
			cMembers.append(Member(attribute: "@Received(onlyIfAvailable: true)", label: "bBuilder", type: wrapped("B") + "?"))
		case .absent:
			break
		}
		feature.append(declaration(of: "C", prefix: prefix, members: cMembers, macro: draw.cGeneratesMock ? "@Instantiable(generateMock: true)" : "@Instantiable"))
		var app = [declaration(of: "Host", prefix: prefix, members: [], macro: "@Instantiable(isRoot: true)")]
		if draw.rootAbove {
			let root = declaration(of: "Root", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "bBuilder", type: wrapped("B")), Member(attribute: "@Instantiated", label: "a", type: "\(prefix)A")], macro: "@Instantiable(generateMock: true)")
			if draw.rootInAppModule {
				app.append(root)
			} else {
				feature.append(root)
			}
		}
		return [
			// `Marking` names no type of the graph; the check that a warning fails a graph spells it without `any`.
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": "import SafeDI\n\npublic protocol \(prefix)Marking: AnyObject {}\n\n" + feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Feature\nimport SafeDI\n\n" + app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each overrides the mock root's `bBuilder`, and `C`'s where `C` builds one, with a
	/// closure returning a `B` made first, walks to `C`, and names by identity the `B` read: through `C`'s `aBuilder`'s
	/// `A`, and `C`'s own where `C` builds one.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let loop = draw.loopIsSendable ? "SendableInstantiator" : "Instantiator"
		let cBuildsBBuilder = draw.cBuilderForm == .instantiated
		// The configuration of the first level down to `C`'s, which overrides `C`'s `bBuilder`.
		var levelConfiguration = ".init(bBuilder: { _ in viaC })"
		for index in stride(from: draw.depth - 1, through: 0, by: -1) {
			levelConfiguration = ".init(\(lowercasedFirst(levelType(at: index + 1, of: draw))): \(levelConfiguration))"
		}
		let levelOverride = cBuildsBBuilder ? ", \(firstLevelLabel(of: draw)): \(levelConfiguration)" : ""
		// `A`'s overrides name its first level before `bBuilder` where `A` receives `bBuilder` under its own label, and after it
		// where `A` renames it.
		let mock = if draw.rootAbove {
			"\(prefix)Root.mock(safeDIOverrides: .init(bBuilder: { _ in viaRoot }\(cBuildsBBuilder ? ", a: .init(\(firstLevelLabel(of: draw)): \(levelConfiguration))" : "")))"
		} else if draw.renamed || !cBuildsBBuilder {
			"\(prefix)A.mock(safeDIOverrides: .init(bBuilder: { _ in viaRoot }\(levelOverride)))"
		} else {
			"\(prefix)A.mock(safeDIOverrides: .init(\(firstLevelLabel(of: draw)): \(levelConfiguration), bBuilder: { _ in viaRoot }))"
		}
		let firstStep = switch draw.levelForm {
		case .value:
			".\(firstLevelLabel(of: draw))"
		case .instantiator, .sendableInstantiator:
			".\(firstLevelLabel(of: draw)).instantiate()"
		}
		var walk = (draw.rootAbove ? "n0.a" : "n0") + firstStep
		for index in 1..<(draw.depth + 1) {
			walk += ".\(lowercasedFirst(levelType(at: index, of: draw)))"
		}
		func probe(named name: String, reading read: String, expected: String) -> ProbePath {
			let statements = [
				"let viaRoot = \(prefix)B(aBuilder: \(loop)<\(prefix)A> { fatalError(\"never built\") })",
				"let viaC = \(prefix)B(aBuilder: \(loop)<\(prefix)A> { fatalError(\"never built\") })",
				"let n0 = \(mock)",
				"let read = \(read)",
				"if read === viaRoot { return \"viaRoot\" }",
				"if read === viaC { return \"viaC\" }",
				"return \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		var probes = [probe(named: "C aBuilder A \(draw.aReceiveLabel)", reading: "\(walk).aBuilder.instantiate().\(draw.aReceiveLabel).instantiate()", expected: cBuildsBBuilder ? "viaC" : "viaRoot")]
		if cBuildsBBuilder {
			probes.append(probe(named: "C bBuilder", reading: "\(walk).bBuilder.instantiate()", expected: "viaC"))
		}
		return probes
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func lowercasedFirst(_ name: String) -> String {
		name.prefix(1).lowercased() + name.dropFirst()
	}

	/// A type that holds an `Instantiator` is `@unchecked Sendable`, since a `SendableInstantiator` of it needs it to be
	/// `Sendable` and an `Instantiator` is not; every other type is `Sendable`.
	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		let sendable = members.contains { $0.type.hasPrefix("Instantiator<") } ? "@unchecked Sendable" : "Sendable"
		var lines = [macro, "public final class \(prefix)\(type): Instantiable, \(sendable) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerRootLoopMemberDraw`, built from the shared oracles alone. The tool generates each module
/// as the draw's integration runs it, as Bazel does (`.moduleInfo`) or as the SwiftPM plugin does (`.swiftPackagePlugin`); the
/// shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, once for all accepted graphs of one layout (the modules' names, packages and dependencies, which the
/// integration does not change, so the graphs of both integrations share one compile of each module), with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerRootLoopMemberOracle {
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
	static func isAccepted(_ draw: GraphFuzzerRootLoopMemberDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "root loop member seed \(draw.seed)", modules: GraphFuzzerRootLoopMemberDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerRootLoopMemberDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerRootLoopMemberDraw.Draw],
		probePaths: (GraphFuzzerRootLoopMemberDraw.Draw) -> [GraphFuzzerRootLoopMemberDraw.ProbePath] = GraphFuzzerRootLoopMemberDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "root loop member seed \($0.seed)", modules: GraphFuzzerRootLoopMemberDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("root-loop-member-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerRootLoopMemberDraw.ProbePath]) throws -> Outcome {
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
