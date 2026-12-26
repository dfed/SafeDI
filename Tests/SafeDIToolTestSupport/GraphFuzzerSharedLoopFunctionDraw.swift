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

/// The "root builders sharing one loop function" draw: a production root, `Root`, in the app module, holding builders of
/// one or more copies of one loop. In copy `n`, `T5xn` forwards `t3` and builds `T4xn` and `T6xn`; `T4xn` forwards `t3`
/// again, reads it through the rename `t3Alias` and receives `t6Builder`; `T6xn` forwards `t5`, reads `t3Alias` and
/// receives `t4Builder`, which closes the loop. `Root` holds one to three builders of each copy's `T5xn`, each in one of
/// four wrappers (`Wrapper`: plain, `Sendable`, erased and `Sendable` erased instantiators); where two or more of one copy
/// are each `Sendable`, or each not, their bodies share one function (a `Sendable` builder's function is `@Sendable`, so
/// it stays apart from a plain one's). The shared function's read of `t3Alias` from inside `T6xn`, in each of its kinds, resolves
/// otherwise at the loop sibling `T4xn`, which forwards `t3` itself: the root's first layout is refused there, and the root
/// is laid out again, nested. The line before that retry refused every such root; 2.4.5 generates it. Each of the loop's three receives
/// takes a drawn kind (`ReceiveKind`): `T4xn.t3Alias` and `T4xn.t6Builder` required or only if available, and
/// `T6xn.t3Alias` required, required of the optional form, or only if available, the optional form where `T5xn` forwards
/// `t3` as `T3xn?`. `Root`'s builders are declared in a drawn order; the copies are in the feature module in most graphs
/// and in the app module in the rest, in one file or a file per copy. Every type's name starts with `S<seed>_`
/// (`typePrefix`), so that the comparator compiles many seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What each probe reads, as 2.4.5 reads it: for each copy, four routes through its loop from each of `Root`'s builders of
/// it, a builder instantiated with a fresh `T3xn`, `forwarded`, and `T4xn` with another, `other`. `T4xn.t3Alias` reads
/// `T4xn`'s own `t3`, `other`; a `T6xn` built from `T5xn`'s `t6Builder`, directly, through `T4xn`'s `t6Builder`, or through
/// a loop mate `T4xn` that `T6xn`'s `t4Builder` builds, reads `T5xn`'s `t3`, `forwarded`. Every route gives a `t`, so the
/// probe reads `tttt` per builder.
///
/// Cells not drawn, each with its reason:
/// - A lazy builder (`LazilyInstantiated<T5xn>`, `SendableLazilyInstantiated<T5xn>`): a lazy wrapper hands its type no
///   forwarded value, and `T5xn` forwards `t3`, so the tool rejects it (`instantiableHasForwardedProperty`), as 2.4.5 does.
///   `T5xn` cannot drop `t3`: the loop's reads of `t3Alias` are what row 190 is about.
/// - `T4xn.t3Alias` or `T4xn.t6Builder` required of the optional form: `T4xn` forwards `t3` as `T3xn` and `T5xn` declares
///   `t6Builder` as a plain `Instantiator`, so no optional declaration exists for either, and the tool rejects the receive
///   as not instantiated, as 2.4.5 does. `T6xn.t3Alias` of the optional form is drawn, beneath a `T3xn?` forwarded.
/// - `T6xn.t3Alias` required (of `T3xn`) where `T5xn` forwards `T3xn?`: not instantiated, as above.
/// - `T6xn.t4Builder` only if available: it is the receive that closes the loop, and `T4xn`'s `t6Builder`, drawn in both
///   kinds, is the other side of the same mutual receive.
/// - `Optional<T3xn>`, a typealias, a nested or a module-qualified name, or any other spelling of a received type than its
///   declaration's: the tool rejects it ("Did you mean …?"), as 2.4.5 does; the loop's types are plain classes, so no
///   tuple, closure or generic spelling arises.
/// - An erased builder that erases to a protocol (`ErasedInstantiator<T3xn, any Making>`): erasure is the wrapper's, drawn
///   with the concrete type; the shared function returns `T5xn` either way.
/// - Mocks: the shape is production's, and the fix is in the production root's layout.
/// - `Root` in the feature module: a root in a module its loop's module depends on is the same read with the import
///   reversed; both orders of declaration within one module are drawn by the app-module graphs.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerSharedLoopFunctionOracle`): what each probe reads follows from the draw alone.
///
/// Cost: the ordinary suite judges 50 seeds (`SafeDIToolGraphFuzzerSharedLoopFunctionDrawTests`), with its other tests
/// about 80 s of processor time in a debug build.
enum GraphFuzzerSharedLoopFunctionDraw {
	/// "ShareLop" in ASCII.
	static let randomSeedMask: UInt64 = 0x53686172654C6F70

	/// How `Root` holds a builder of a copy's `T5xn`.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case erasedInstantiator
		case sendableErasedInstantiator

		/// Whether the builder's function is `@Sendable`, which it shares only with another `Sendable` builder's.
		var isSendable: Bool {
			switch self {
			case .sendableInstantiator, .sendableErasedInstantiator:
				true
			case .instantiator, .erasedInstantiator:
				false
			}
		}

		/// The property's attribute in `Root`: an erased instantiator names the type it builds.
		func attribute(builtType: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(builtType)\")"
			case .instantiator, .sendableInstantiator:
				"@Instantiated"
			}
		}

		func spelling(of type: String, forwarding forwardedType: String) -> String {
			switch self {
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .erasedInstantiator:
				"ErasedInstantiator<\(forwardedType), \(type)>"
			case .sendableErasedInstantiator:
				"SendableErasedInstantiator<\(forwardedType), \(type)>"
			}
		}
	}

	/// How a loop member receives what it reads.
	enum ReceiveKind: CaseIterable, Equatable {
		/// `@Received`, of the declaration's type.
		case required
		/// `@Received`, of an optional type, beneath an optional declaration.
		case requiredOptional
		/// `@Received(onlyIfAvailable: true)`, of an optional type.
		case onlyIfAvailable
	}

	/// One builder `Root` holds: of copy `copy`'s `T5x<copy>`, labeled `t<kind>Builder<copy>`, in `wrapper`.
	struct Builder: Equatable {
		let kind: Int
		let copy: Int
		let wrapper: Wrapper

		var label: String {
			"t\(kind)Builder\(copy)"
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How many copies of the loop the graph declares.
		let copyCount: Int
		/// `Root`'s builders, in declaration order.
		let builders: [Builder]
		/// How `T4xn` receives `t3Alias`: required or only if available.
		let t4AliasKind: ReceiveKind
		/// How `T4xn` receives `t6Builder`: required or only if available.
		let t6BuilderKind: ReceiveKind
		/// How `T6xn` receives `t3Alias`; required of the optional form exactly where `T5xn` forwards `T3xn?`.
		let t6AliasKind: ReceiveKind
		/// Whether `T5xn` forwards `t3` as `T3xn?`.
		let t5ForwardsOptional: Bool
		/// Whether the copies are declared in the feature module, rather than in the app module beside `Root`.
		let loopInFeatureModule: Bool
		/// Whether each copy is in a file of its own, `Copy<n>.swift`, rather than in one file.
		let declaresEachCopyInItsOwnFile: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The builders of copy `copy`, in declaration order.
		func builders(ofCopy copy: Int) -> [Builder] {
			builders.filter { $0.copy == copy }
		}

		/// Whether two or more of `Root`'s builders of copy `copy`'s `T5x<n>` are each `Sendable`, or each not, so that their
		/// bodies share one function.
		func sharesALoopFunction(ofCopy copy: Int) -> Bool {
			let sendable = builders(ofCopy: copy).map(\.wrapper.isSendable)
			return sendable.count(where: \.self) > 1 || sendable.count(where: !) > 1
		}

		/// Whether the builders of some copy share one function.
		var sharesALoopFunction: Bool {
			(1...copyCount).contains(where: sharesALoopFunction(ofCopy:))
		}

		/// Whether this is the shape of the fix: the shape whose graphs fail with the fix reverted.
		var isTheFixShape: Bool {
			sharesALoopFunction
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
		let copyCount = random.integer(in: 1...3)
		var builders = [Builder]()
		for copy in 1...copyCount {
			// One copy in six is built by one builder alone, which shares no function.
			let builderCount = random.integer(in: 0...5) == 0 ? 1 : random.integer(in: 2...3)
			for kind in [1, 5, 7].prefix(builderCount) {
				builders.append(Builder(kind: kind, copy: copy, wrapper: random.element(of: Wrapper.allCases)))
			}
		}
		// Fisher–Yates, from the draw's own stream.
		for index in builders.indices.reversed() where index > 0 {
			builders.swapAt(index, random.integer(in: 0...index))
		}
		let t6AliasKind = random.element(of: ReceiveKind.allCases)
		let t5ForwardsOptional = switch t6AliasKind {
		case .required:
			false
		case .requiredOptional:
			true
		case .onlyIfAvailable:
			random.percentChance(30)
		}
		return Draw(
			seed: seed,
			copyCount: copyCount,
			builders: builders,
			t4AliasKind: random.percentChance(50) ? .onlyIfAvailable : .required,
			t6BuilderKind: random.percentChance(50) ? .onlyIfAvailable : .required,
			t6AliasKind: t6AliasKind,
			t5ForwardsOptional: t5ForwardsOptional,
			loopInFeatureModule: random.percentChance(75),
			declaresEachCopyInItsOwnFile: random.percentChance(40),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let members = draw.builders.map { builder in
			let builtType = "\(prefix)T5x\(builder.copy)"
			let forwardedType = "\(prefix)T3x\(builder.copy)" + (draw.t5ForwardsOptional ? "?" : "")
			return Member(attribute: builder.wrapper.attribute(builtType: builtType), label: builder.label, type: builder.wrapper.spelling(of: builtType, forwarding: forwardedType))
		}
		let root = declaration(of: "Root", prefix: prefix, members: members, macro: "@Instantiable(isRoot: true)")
		let copies = (1...draw.copyCount).map { copy(draw: draw, index: $0) }
		var loopFiles = [String: String]()
		if draw.declaresEachCopyInItsOwnFile {
			for (index, copy) in copies.enumerated() {
				loopFiles["Copy\(index + 1).swift"] = "import SafeDI\n\n" + copy
			}
		} else {
			loopFiles["Loop.swift"] = "import SafeDI\n\n" + copies.joined(separator: "\n")
		}
		var featureFiles = ["Feature.swift": "import SafeDI\n"]
		var appFiles = ["App.swift": "import Feature\nimport SafeDI\n\n" + root]
		if draw.loopInFeatureModule {
			featureFiles.merge(loopFiles) { first, _ in first }
		} else {
			appFiles.merge(loopFiles.mapValues { "import Feature\n" + $0 }) { first, _ in first }
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: featureFiles),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: appFiles, dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: for each copy, four routes through its loop from each of `Root`'s builders of it, in
	/// their declaration order, a `t` for each route whose `t3Alias` is the `t3` it should be, an `f` for each other, and
	/// a space between builders.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let t6Builder = draw.t6BuilderKind == .onlyIfAvailable ? "t6Builder?" : "t6Builder"
		return (1...draw.copyCount).map { copy in
			let builders = draw.builders(ofCopy: copy)
			let routes = builders.map { builder in
				"{ () -> String in let t5 = root.\(builder.label).instantiate(forwarded); let t4 = t5.t4Builder.instantiate(other); let t6: \(prefix)T6x\(copy)? = t4.\(t6Builder).instantiate(nil); let mate = t6?.t4Builder.instantiate(other); return [t4.t3Alias === other, t6?.t3Alias === forwarded, t5.t6Builder.instantiate(nil).t3Alias === forwarded, mate?.\(t6Builder).instantiate(t5).t3Alias === forwarded].map { $0 ? \"t\" : \"f\" }.joined() }()"
			}
			return ProbePath(
				name: "copy \(copy)",
				expression: "{ () -> String in let root = \(prefix)Root(); let forwarded = \(prefix)T3x\(copy)(); let other = \(prefix)T3x\(copy)(); return [\(routes.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: builders.map { _ in "tttt" }.joined(separator: " "),
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}

	/// The receive of `label`, of `type`, in `kind`; `renamedFrom` names the label a rename reads.
	private static func receive(_ kind: ReceiveKind, label: String, type: String, renamedFrom source: String? = nil) -> Member {
		let optionalType = kind == .required ? type : type + "?"
		var arguments = [String]()
		if let source {
			arguments += ["fulfilledByDependencyNamed: \"\(source)\"", "ofType: \(kind == .requiredOptional ? optionalType : type).self"]
		}
		if kind == .onlyIfAvailable {
			arguments.append("onlyIfAvailable: true")
		}
		return Member(attribute: arguments.isEmpty ? "@Received" : "@Received(\(arguments.joined(separator: ", ")))", label: label, type: optionalType)
	}

	private static func copy(draw: Draw, index: Int) -> String {
		let prefix = draw.typePrefix
		let t3 = "\(prefix)T3x\(index)"
		let t4 = "\(prefix)T4x\(index)"
		let t5 = "\(prefix)T5x\(index)"
		let t6 = "\(prefix)T6x\(index)"
		return [
			declaration(of: "T3x\(index)", prefix: prefix, members: []),
			declaration(of: "T5x\(index)", prefix: prefix, members: [
				Member(attribute: "@Received(onlyIfAvailable: true)", label: "t5", type: "\(t4)?"),
				Member(attribute: "@Forwarded", label: "t3", type: draw.t5ForwardsOptional ? "\(t3)?" : t3),
				Member(attribute: "@Instantiated", label: "t4Builder", type: "Instantiator<\(t4)>"),
				Member(attribute: "@Instantiated", label: "t6Builder", type: "Instantiator<\(t6)>"),
			]),
			declaration(of: "T4x\(index)", prefix: prefix, members: [
				receive(draw.t4AliasKind, label: "t3Alias", type: t3, renamedFrom: "t3"),
				Member(attribute: "@Forwarded", label: "t3", type: t3),
				receive(draw.t6BuilderKind, label: "t6Builder", type: "Instantiator<\(t6)>"),
			]),
			declaration(of: "T6x\(index)", prefix: prefix, members: [
				Member(attribute: "@Forwarded", label: "t5", type: "\(t5)?"),
				Member(attribute: "@Instantiated", label: "t3Builder", type: "Instantiator<\(t3)>"),
				receive(draw.t6AliasKind, label: "t3Alias", type: t3, renamedFrom: "t3"),
				Member(attribute: "@Received", label: "t4Builder", type: "Instantiator<\(t4)>"),
			]),
		].joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerSharedLoopFunctionDraw`, built from the shared oracles alone. The tool generates
/// each module as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerSharedLoopFunctionOracle {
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
	static func isAccepted(_ draw: GraphFuzzerSharedLoopFunctionDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "shared loop function seed \(draw.seed)", modules: GraphFuzzerSharedLoopFunctionDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerSharedLoopFunctionDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerSharedLoopFunctionDraw.Draw],
		probePaths: (GraphFuzzerSharedLoopFunctionDraw.Draw) -> [GraphFuzzerSharedLoopFunctionDraw.ProbePath] = GraphFuzzerSharedLoopFunctionDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "shared loop function seed \($0.seed)", modules: GraphFuzzerSharedLoopFunctionDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("shared-loop-function-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerSharedLoopFunctionDraw.ProbePath]) throws -> Outcome {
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
