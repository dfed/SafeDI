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

/// The draw of a mutual pair of loop members each lacking the other's builder, read through a deep override of a mock
/// (`T3.mock(t2Builder.t3Builder.t8Builder.t4Builder)`). `T3` builds `T2` and `T8` through instantiators; `T2` builds `T3`
/// and `T4`; `T8` builds `T4` and `T3`; `T4` receives `t2Builder` and `t8Builder`. So `T2` makes `t8Builder` again
/// though its type does not declare it, and `T8` makes `t2Builder` again: each takes the mate it lacks from its callers,
/// as 2.4.5 and 2.4.6 do, so a `T4` built a lap round reads the override its caller's place holds. Every type's name
/// starts with `M<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// Choices: how `T4` receives `t8Builder` (`MateReceive`: plainly, renamed through `fulfilledByDependencyNamed:`, or only
/// if available); whether `t8Builder` is an `ErasedInstantiator` wherever it is declared or received (`mateErased`);
/// whether `T3` builds a second loop beside the pair (`U` and `V`, which build each other and `Side`, which receives both:
/// `loopBeside`); whether `T4` has a mock of its own too, a second mock world holding the pair (`alsoMocksT4`); whether
/// `T2`'s and `T3`'s properties are declared in reverse (`membersReversed`), and the types in reverse
/// (`declarationsReversed`); whether the loop's types are declared in the feature module, which `App`'s production root
/// `Host` builds across the module boundary, or in `App` (`loopInFeatureModule`).
///
/// Each probe overrides, through `T3`'s `SafeDIOverrides`, the builder of the `T4` that the `T8` of the `T3` that `T2`
/// builds again builds (`t2Builder.t3Builder.t8Builder.t4Builder`), with a closure that builds `T4` as its initializer does
/// and remembers it, and reads by identity a `T4`: the one that `T8` builds, and the one built by the `T8` that a `T4`
/// beneath the `T2` that `T3` builds again receives, which `T2`'s function takes from that `T3`. 2.4.5 reads the
/// overriding instance at both ("override"). With the fix reverted, `T2`'s function makes `t8Builder` again at its own
/// place, whose entered places a lap has collapsed by then, so that `T8` reads the mock root's configuration and builds
/// another `T4` ("other"), or the mock does not compile.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// Two parents: `T4` is built by two parents in every graph, `T2` and `T8`, and the probes read one of each's.
/// The declaration order: both orders of the types (`declarationsReversed`) and of `T2`'s and `T3`'s properties
/// (`membersReversed`) are drawn.
///
/// Cells not drawn, each with its reason:
/// - A pair that is not mutual (a member lacking a mate that lacks nothing, or a ring of three or more), a member lacking
///   two mates, or a world where any member lacking a mate is unpaired: the fix leaves them on the line's layout, which
///   differs from 2.4.5 there (board row read-v4, cause member-lacks-two-or-more-mates-builders); their probes would be
///   known issues of a defect this fix does not touch.
/// - A loop around the pair (`T2` building a `Hub` that builds `T3`) and a mock of the loop beside it: they differ from
///   2.4.5 on the line and with the fix alike (the generated family, lanes of the r157 fix), a defect of its own.
/// - `@Sendable` mates (`SendableInstantiator`, `SendableErasedInstantiator`): the fix leaves them on the line's layout,
///   whose code does not compile there; a row of its own.
/// - Lazy wrappers of a mate: a lazily instantiated loop of builders is a dependency cycle the tool rejects.
/// - A public mock of the pair, a seam call and an entry call: a public mock promotes the mates, which the fix leaves on
///   the line's layout (`isPromotedByPublicMock`, the hand test
///   `mock_makesPromotedMateAgainAtMembersTop_whenPublicMockPromotesTheMateTheMemberLacks`); the pair holds no seam or
///   hole, so no seam call or fill exists in it.
/// - `T4`'s own mock where it receives `t8Builder` only if available: refused (`notLaidOut`) on the line with the fix and
///   without it, where 2.4.5 generates it (the generated family's two-optional-none-T4 graphs), a defect of its own.
/// - Nested cycles: `loopBeside` puts a second loop beneath the mock root; a cycle nested inside the pair's own loop is
///   a ring, the first cell above.
/// - Spellings of the mate's type (a typealias, a nested or generic type, `any P`, another module's): the rule finds a
///   member's mate by its declaration and label (`undeclaredMateLabel(of:makingAgain:)`, NodeRecords.swift), never by
///   how its type is spelled, so a spelling changes no choice the fix makes.
/// - An only-if-available owner (`@Instantiated(onlyIfAvailable: true) let t8Builder: Instantiator<T8>?` on `T3`),
///   received by `T4` only if available or, as a required receive of that optional declaration, required: in both the
///   fix hands `T2`'s function the caller's `t8Builder` as a parameter, as 2.4.5 does, checked by hand on the two
///   one-module graphs with the r157 fix's tool.
/// - A type's own property against the tree's: a member that declares the mate itself lacks no mate, so the rule leaves it
///   alone; `T3` declares `t2Builder` and `t8Builder` itself in every graph.
/// - Module boundaries inside the loop: its types name each other, so they cannot be split across modules; only the root
///   `Host` crosses the boundary (`loopInFeatureModule`).
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerMutualLoopMatesOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerMutualLoopMatesDrawTests`), with its other tests
/// about 285 s of processor time in a debug build.
enum GraphFuzzerMutualLoopMatesDraw {
	/// "MutLoopM" in ASCII.
	static let randomSeedMask: UInt64 = 0x4D75744C6F6F704D

	/// How `T4` receives `t8Builder`.
	enum MateReceive: CaseIterable, Equatable {
		/// `@Received`, under the label `t8Builder`.
		case plain
		/// `@Received(fulfilledByDependencyNamed: "t8Builder", …)`, under the label `otherT8`.
		case renamed
		/// `@Received(onlyIfAvailable: true)`, of an optional builder.
		case onlyIfAvailable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let mateReceive: MateReceive
		/// Whether `t8Builder` is an `ErasedInstantiator<(), T8>` wherever it is declared or received.
		let mateErased: Bool
		/// Whether `T3` also builds a loop of `U` and `V` beside the pair.
		let loopBeside: Bool
		/// Whether `T4` generates a mock too.
		let alsoMocksT4: Bool
		/// Whether `T2`'s and `T3`'s properties are declared in reverse order.
		let membersReversed: Bool
		/// Whether the types are declared in reverse order.
		let declarationsReversed: Bool
		/// Whether the loop's types are declared in `Feature`, beneath `App`'s `Host`, rather than in `App`.
		let loopInFeatureModule: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"M\(seed)_"
		}

		/// Whether this is the shape of the fix, read from the declarations the draw spells: `T3` builds `T2` and `T8`, each of
		/// which builds `T3` and `T4` and lacks the other's builder, and `T4` receives both, a mutual pair of loop members.
		var isTheFixShape: Bool {
			let declarations = GraphFuzzerMutualLoopMatesDraw.loopDeclarations(of: self)
			func labels(of type: String, attribute: String) -> Set<String> {
				Set(declarations.first { $0.type == type }?.members.filter { $0.attribute.hasPrefix(attribute) }.map(\.dependencyName) ?? [])
			}
			let pairBuilders: Set = ["t3Builder", "t4Builder"]
			return labels(of: "T3", attribute: "@Instantiated").isSuperset(of: ["t2Builder", "t8Builder"])
				&& labels(of: "T2", attribute: "@Instantiated").union(labels(of: "T2", attribute: "@Received")) == pairBuilders
				&& labels(of: "T8", attribute: "@Instantiated").union(labels(of: "T8", attribute: "@Received")) == pairBuilders
				&& labels(of: "T4", attribute: "@Received") == ["t2Builder", "t8Builder"]
		}

		/// The label `T4` receives `t8Builder` under.
		var mateReceiveLabel: String {
			mateReceive == .renamed ? "otherT8" : "t8Builder"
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
		let mateReceive = random.element(of: MateReceive.allCases)
		let mateErased = random.percentChance(30)
		let loopBeside = random.percentChance(40)
		// `T4`'s own mock, where it receives `t8Builder` only if available, is refused on the line with the fix and
		// without it (`notLaidOut`), where 2.4.5 generates it: a defect of its own, so it is not drawn.
		let alsoMocksT4 = random.percentChance(40) && mateReceive != .onlyIfAvailable
		return Draw(
			seed: seed,
			mateReceive: mateReceive,
			mateErased: mateErased,
			loopBeside: loopBeside,
			alsoMocksT4: alsoMocksT4,
			membersReversed: random.percentChance(50),
			declarationsReversed: random.percentChance(50),
			loopInFeatureModule: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The loop's declarations of `draw`, in the draw's property order and before `declarationsReversed` applies.
	private static func loopDeclarations(of draw: Draw) -> [(type: String, members: [Member], macro: String)] {
		let prefix = draw.typePrefix
		let t8Type = draw.mateErased ? "ErasedInstantiator<(), \(prefix)T8>" : "Instantiator<\(prefix)T8>"
		let t8Attribute = draw.mateErased ? "@Instantiated(fulfilledByType: \"\(prefix)T8\")" : "@Instantiated"
		let t4MateReceive = switch draw.mateReceive {
		case .plain:
			Member(attribute: "@Received", label: "t8Builder", type: t8Type)
		case .renamed:
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"t8Builder\", ofType: \(t8Type).self)", label: "otherT8", type: t8Type)
		case .onlyIfAvailable:
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "t8Builder", type: t8Type + "?")
		}
		func builder(_ type: String) -> Member {
			Member(attribute: "@Instantiated", label: type.prefix(1).lowercased() + type.dropFirst() + "Builder", type: "Instantiator<\(prefix)\(type)>")
		}
		func ordered(_ members: [Member]) -> [Member] {
			draw.membersReversed ? members.reversed() : members
		}
		var declarations = [
			(type: "T2", members: ordered([builder("T3"), builder("T4")]), macro: "@Instantiable"),
			(type: "T3", members: ordered([builder("T2"), Member(attribute: t8Attribute, label: "t8Builder", type: t8Type)] + (draw.loopBeside ? [builder("U"), builder("V")] : [])), macro: "@Instantiable(generateMock: true)"),
			(type: "T8", members: [builder("T4"), builder("T3")], macro: "@Instantiable"),
			(type: "T4", members: [Member(attribute: "@Received", label: "t2Builder", type: "Instantiator<\(prefix)T2>"), t4MateReceive], macro: draw.alsoMocksT4 ? "@Instantiable(generateMock: true)" : "@Instantiable"),
		]
		if draw.loopBeside {
			declarations += [
				(type: "U", members: [builder("V"), builder("Side")], macro: "@Instantiable"),
				(type: "V", members: [builder("U"), builder("Side")], macro: "@Instantiable"),
				(type: "Side", members: [Member(attribute: "@Received", label: "uBuilder", type: "Instantiator<\(prefix)U>"), Member(attribute: "@Received", label: "vBuilder", type: "Instantiator<\(prefix)V>")], macro: "@Instantiable"),
			]
		}
		return declarations
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		var loop = loopDeclarations(of: draw).map { declaration(of: $0.type, prefix: prefix, members: $0.members, macro: $0.macro) }
		if draw.declarationsReversed {
			loop.reverse()
		}
		let host = declaration(of: "Host", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "t3Builder", type: "Instantiator<\(prefix)T3>")], macro: "@Instantiable(isRoot: true)")
		let marking = "public protocol \(prefix)Marking: AnyObject {}\n"
		let feature = "import SafeDI\n\n" + marking + (draw.loopInFeatureModule ? "\n" + loop.joined(separator: "\n") : "")
		// `Host` builds the loop across the module boundary. Beside the loop in one module, a production root leaves `T2`'s
		// mock configuration without a `t3Builder` field, on the fix's head as in 2.4.5 (whose `T2`, `T3` and `T8`
		// configurations there hold the same fields), so the probe's override would be spelled otherwise there: `Host` is
		// declared only where the loop is in `Feature`.
		let app = "import Feature\nimport SafeDI\n\n" + (draw.loopInFeatureModule ? host : loop.joined(separator: "\n"))
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: `T3`'s mock with the deep override of `T4`'s builder, read at two `T4`s that override
	/// reaches, where 2.4.5 reads the overriding instance: the one the `T8` that the `T3` that `T2` builds again builds, and
	/// the one the `T8` builds that a `T4` a lap further down receives, which `T2`'s function takes from its caller, that
	/// `T3`.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let t4Arguments = "t2Builder: t2Builder, \(draw.mateReceiveLabel): t8Builder"
		let overrides = "t2Builder: .init(t3Builder: .init(t8Builder: .init(t4Builder: { t2Builder, t8Builder in let built = \(prefix)T4(\(t4Arguments)); box.built = built; return built })))"
		let receivedMate = draw.mateReceive == .onlyIfAvailable ? "guard let received = n4.t8Builder else { return \"nil\" }; let n5 = received.instantiate()" : "let n5 = n4.\(draw.mateReceiveLabel).instantiate()"
		func probe(named name: String, reading reads: [String]) -> ProbePath {
			let statements = [
				"final class Box { var built: AnyObject? }",
				"let box = Box()",
				"let n0 = \(prefix)T3.mock(safeDIOverrides: .init(\(overrides)))",
				"let n1 = n0.t2Builder.instantiate()",
				"let n2 = n1.t3Builder.instantiate()",
			] + reads + [
				"return read === box.built ? \"override\" : \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: "override")
		}
		return [
			probe(named: "T3.mock(t2Builder.t3Builder.t8Builder.t4Builder) at T3 t2Builder t3Builder t8Builder t4Builder", reading: [
				"let n3 = n2.t8Builder.instantiate()",
				"let read = n3.t4Builder.instantiate()",
			]),
			probe(named: "T3.mock(t2Builder.t3Builder.t8Builder.t4Builder) at T3 t2Builder t3Builder t2Builder t4Builder \(draw.mateReceiveLabel) t4Builder", reading: [
				"let n3 = n2.t2Builder.instantiate()",
				"let n4 = n3.t4Builder.instantiate()",
				receivedMate,
				"let read = n5.t4Builder.instantiate()",
			]),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String

		/// The label of the dependency the member names: the label a rename fulfills it from, else its own.
		var dependencyName: String {
			guard let range = attribute.range(of: "fulfilledByDependencyNamed: \"") else {
				return label
			}
			return String(attribute[range.upperBound...].prefix { $0 != "\"" })
		}
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerMutualLoopMatesDraw`, built from the shared oracles alone. The tool generates each module
/// as the draw's integration runs it, as Bazel does (`.moduleInfo`) or as the SwiftPM plugin does (`.swiftPackagePlugin`); the
/// shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, once for all accepted graphs of one layout (the modules' names, packages and dependencies, which the
/// integration does not change, so the graphs of both integrations share one compile of each module), with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerMutualLoopMatesOracle {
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
	static func isAccepted(_ draw: GraphFuzzerMutualLoopMatesDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "mutual loop mates seed \(draw.seed)", modules: GraphFuzzerMutualLoopMatesDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerMutualLoopMatesDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerMutualLoopMatesDraw.Draw],
		probePaths: (GraphFuzzerMutualLoopMatesDraw.Draw) -> [GraphFuzzerMutualLoopMatesDraw.ProbePath] = GraphFuzzerMutualLoopMatesDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "mutual loop mates seed \($0.seed)", modules: GraphFuzzerMutualLoopMatesDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("mutual-loop-mates-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerMutualLoopMatesDraw.ProbePath]) throws -> Outcome {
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
