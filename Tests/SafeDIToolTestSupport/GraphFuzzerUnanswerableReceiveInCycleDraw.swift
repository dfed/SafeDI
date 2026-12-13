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

/// The draw of a read only if available that no declaration of its label answers, inside a loop of builders built
/// several ways. `C` receives `a` only if available as an `Other?`, which no declaration of `a` provides; `A` and `C`
/// build each other through a builder (`LoopWrapper`), a loop of builders. `Root` declares `a: A`, so the loop is built
/// from `Root`'s `a`, from `Root`'s `c` where it declares one (`rootBuildsC`), and from the `inner: A` of each `B<i>`
/// (one or two, `secondB`), which receives `Root`'s `a` only if available as an `A?`, as required, or not at all
/// (`BReceive`). In the fix's shape the tool refused the root ("production root tree (kind notLaidOut)"): the facts
/// handed `C` the answer `B<i>` reads, through calls that bind nothing for `a`, so a function took `a` typed from `C`'s
/// read and a call passed the root's `A`. 2.4.5 passes `nil` to every `C`. Where `C` receives `a` as an `A?`
/// (`CReceive.answerable`) the root's `a` answers it, as a control.
///
/// Each probe builds `Root()` and reads one receive by identity: each `C`'s `a`, along every way the loop is built and
/// once around the loop, and each `B<i>`'s `a`. 2.4.5 reads `Root`'s `a` at each `B<i>`'s; at `C`'s it reads `nil` where
/// no declaration answers it, and where `Root`'s `a` does (`CReceive.answerable`), `nil` beneath `Root`'s `a` itself,
/// the declaration being built, and `Root`'s `a` beneath `Root`'s `c` and each `B<i>`. More choices move the shape: `A`, `C` and `Other` declared in the feature module or
/// beside `Root` (`loopInFeatureModule`), `Root` declaring `a` first or last (`rootDeclaresAFirst`), the loop's types
/// declared before or after `Root` (`loopDeclaredFirst`), and the integration that runs the tool.
///
/// The axes drawn: `C`'s read answerable or not (`CReceive`); declaration order (`rootDeclaresAFirst`,
/// `loopDeclaredFirst`); `C` reached under several parents (beneath `A`, beneath each `B<i>`'s `inner`, and from `Root`'s
/// `c`: `rootBuildsC`, `secondB`); the builder of the loop (`LoopWrapper`, four); the receive of `a` above the loop, only
/// if available, required or absent (`BReceive`); the module of the loop, `Root`'s own or the feature module beneath it
/// (`loopInFeatureModule`); and the integration (`MultiModuleIntegration`, both).
///
/// Cells not drawn, each with its reason:
/// - `Root` holding `a` as a wrapper (`Instantiator<A>`, `ErasedInstantiator`, `LazilyInstantiated<A>`,
///   `SendableLazilyInstantiated<A>`, or a `Sendable` instantiator) rather than an `A`: a wrapper adds only forms of `A`
///   to the forms the world declares for `a` (`formsDeclaredByLabel`), and the fix asks only whether a receive's forms
///   meet that set. `C`'s `Other?` meets no form of `A` whichever wrapper `Root` holds, so its answer is the drawn
///   cell's, `nil`; which wrapper answers the control's `A?` read is the form table's rule (`OnlyIfAvailableForm`), which
///   the fix does not change.
/// - `Root` holding `a` optional (`@Instantiated(onlyIfAvailable: true) let a: A?`) or as a rename of another of its
///   properties (`@Received(fulfilledByDependencyNamed:ofType:)`): either declares `a` with forms of `A` only, which
///   `C`'s `Other?` meets no more than an `A`'s, so the drawn cell's answer, as for a wrapper above. A root takes nothing
///   else from outside (the macro's `isRoot` check), so it receives or forwards no other `a`.
/// - `C` receiving `a` required (`@Received let a: Other?` or `Other`): nothing provides an `Other` under `a`, so the
///   receive is unfulfilled and the tool rejects the graph before any layout; and a required read is not the read only
///   if available the fix answers (`read.channel` optional).
/// - `C` spelling its read otherwise: a closure, a `@Sendable` closure or an optional closure (`(() -> Other)?`,
///   `(@Sendable () -> Other)?`), a tuple (`(Other, Other)?`), an existential (`(any P)?`), a nested type
///   (`Outer.Inner?`), a generic (`Box<Other>?`), a typealias of any of these, or another module's spelling
///   (`Feature.Other?`). The fix reads the facts' forms of the read (`formsRead(by:)`), the same function for every
///   spelling, and none of these names a form a declaration of `a` provides, so each takes the drawn cell's answer, `nil`,
///   as 2.4.5 passes for a read nothing provides. A read only if available is always optional, which the macro requires.
/// - A lazy wrapper around the loop: `LazilyInstantiated` builds its instance once, so it closes no loop of builders,
///   and a loop of values is rejected as a cycle (`SafeDIToolCycleTests`).
/// - A mock root: a mock root hands its tree its own value of every read from above (`rootHandsValues`), so the facts
///   take none of the caller's answer, and the fix leaves mock worlds alone; the mock of `Root` is not generated here.
/// - The loop inside a fill: a fill's field is a declaration only its own call sees, so the fix leaves fill fields' labels
///   out (`fillFields`). A seam whose handed `a` is the world's declaration is the hand test
///   `generate_passesTheHandedValueToEveryC_whenSeamIsHandedTheLabelThatASiblingDeclaresAsAnotherType`.
/// - A type other than `Root` above the loop declaring `a` (instantiating, forwarding or renaming into it), which also
///   covers a type reached under two parents of which only one, not the root, provides the label, and `a` declared
///   again inside the loop by `A`: the line and this fix still refuse it where 2.4.5 passes `nil`, a cause of its own with
///   its own queue row; a draw of it would only show the refusal. `C` instantiating `a` itself makes it `C`'s own
///   property, which reads nothing from above.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerUnanswerableReceiveInCycleOracle`).
enum GraphFuzzerUnanswerableReceiveInCycleDraw {
	/// "UnansRcv" in ASCII.
	static let randomSeedMask: UInt64 = 0x556E616E73526376

	/// How `A` holds `C` and `C` holds `A`: the builder of the loop.
	enum LoopWrapper: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case erasedInstantiator
		case sendableErasedInstantiator

		/// The property's attribute: an erased instantiator names the type it builds.
		func attribute(building type: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(type)\")"
			case .instantiator, .sendableInstantiator:
				"@Instantiated"
			}
		}

		func spelling(of type: String) -> String {
			switch self {
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .erasedInstantiator:
				"ErasedInstantiator<(), \(type)>"
			case .sendableErasedInstantiator:
				"SendableErasedInstantiator<(), \(type)>"
			}
		}
	}

	/// How `C` receives `a`, only if available.
	enum CReceive: CaseIterable, Equatable {
		/// As an `Other?`, which no declaration of `a` provides: the fix's case.
		case unanswerable
		/// As an `A?`, which `Root`'s `a` provides.
		case answerable
	}

	/// How each `B<i>` receives `a`.
	enum BReceive: CaseIterable, Equatable {
		/// `@Received(onlyIfAvailable: true)`, as an `A?`: the fix's case.
		case onlyIfAvailable
		/// `@Received`, as an `A`.
		case required
		/// Not at all.
		case absent
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let loopWrapper: LoopWrapper
		let cReceive: CReceive
		let bReceive: BReceive
		/// Whether `Root` declares `c: C` too, a second way into the loop.
		let rootBuildsC: Bool
		/// Whether a second `B` (`B1`) builds the loop too.
		let secondB: Bool
		/// Whether `A`, `C` and `Other` are declared in the feature module rather than beside `Root`.
		let loopInFeatureModule: Bool
		/// Whether `Root` declares `a` before its other properties.
		let rootDeclaresAFirst: Bool
		/// Whether the loop's types are declared before `Root` in the module that holds both.
		let loopDeclaredFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"U\(seed)_"
		}

		/// The `B`s of the graph.
		var bCount: Int {
			secondB ? 2 : 1
		}

		/// Whether this is the shape of the fix: `C`'s read no declaration answers, beneath a `B` that reads the same label
		/// only if available in a form the root's declaration provides, with the loop entered from `Root`'s `c` too.
		var isTheFixShape: Bool {
			cReceive == .unanswerable && bReceive == .onlyIfAvailable && rootBuildsC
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
			loopWrapper: random.element(of: LoopWrapper.allCases),
			// The fix's case in three graphs in five of each choice, so the floor's seeds hold it often.
			cReceive: random.percentChance(75) ? .unanswerable : .answerable,
			bReceive: random.percentChance(70) ? .onlyIfAvailable : random.element(of: [.required, .absent]),
			rootBuildsC: random.percentChance(60),
			secondB: random.percentChance(50),
			loopInFeatureModule: random.percentChance(50),
			rootDeclaresAFirst: random.percentChance(50),
			loopDeclaredFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let wrapper = draw.loopWrapper
		let sendable = ", @unchecked Sendable"
		let other = "public final class \(prefix)Other: Sendable {\n    public init() {}\n}\n"
		let a = declaration(of: "A", prefix: prefix, members: [Member(attribute: wrapper.attribute(building: "\(prefix)C"), label: "cBuilder", type: wrapper.spelling(of: "\(prefix)C"))], conformances: sendable)
		let cReceiveType = draw.cReceive == .unanswerable ? "\(prefix)Other?" : "\(prefix)A?"
		let c = declaration(of: "C", prefix: prefix, members: [
			Member(attribute: wrapper.attribute(building: "\(prefix)A"), label: "aBuilder", type: wrapper.spelling(of: "\(prefix)A")),
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "a", type: cReceiveType),
		], conformances: sendable)
		let loop = [other, a, c].joined(separator: "\n")
		let bs = (0..<draw.bCount).map { index in
			let receive: [Member] = switch draw.bReceive {
			case .onlyIfAvailable:
				[Member(attribute: "@Received(onlyIfAvailable: true)", label: "a", type: "\(prefix)A?")]
			case .required:
				[Member(attribute: "@Received", label: "a", type: "\(prefix)A")]
			case .absent:
				[]
			}
			return declaration(of: "B\(index)", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "inner", type: "\(prefix)A")] + receive)
		}.joined(separator: "\n")
		let aMember = Member(attribute: "@Instantiated", label: "a", type: "\(prefix)A")
		let otherMembers = (draw.rootBuildsC ? [Member(attribute: "@Instantiated", label: "c", type: "\(prefix)C")] : [])
			+ (0..<draw.bCount).map { Member(attribute: "@Instantiated", label: "b\($0)", type: "\(prefix)B\($0)") }
		let root = declaration(of: "Root", prefix: prefix, members: draw.rootDeclaresAFirst ? [aMember] + otherMembers : otherMembers + [aMember], macro: "@Instantiable(isRoot: true)")
		// `Marking` is there for the check that the compile fails a warning, which spells it without `any`.
		var feature = "import SafeDI\n\npublic protocol \(prefix)Marking: AnyObject, Sendable {}\n\n"
		var app = "import Feature\nimport SafeDI\n\n"
		if draw.loopInFeatureModule {
			feature += loop
			app += [root, bs].joined(separator: "\n")
		} else {
			app += (draw.loopDeclaredFirst ? [loop, root, bs] : [root, bs, loop]).joined(separator: "\n")
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each builds `Root()`, walks to one receive, and names the instance it reads by
	/// identity: `node0.a` for `Root`'s `a`, `nil`, or another.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		// Beneath `Root`'s `a`, the declaration being built answers a read only if available none, so 2.4.5 passes `nil`
		// there whatever `C` reads it as; elsewhere `Root`'s `a` answers it where its form is read.
		let cExpected = draw.cReceive == .unanswerable ? "nil" : "node0.a"
		func probe(named name: String, reading read: String, isOptional: Bool, expected: String) -> ProbePath {
			let statements = [
				"let node0 = \(prefix)Root()",
				isOptional ? "guard let read = \(read) else { return \"nil\" }" : "let read = \(read)",
				"return (read as AnyObject) === node0.a ? \"node0.a\" : \"other\"",
			]
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		var probes = [
			probe(named: "Root a cBuilder a", reading: "node0.a.cBuilder.instantiate().a", isOptional: true, expected: "nil"),
			probe(named: "Root a cBuilder aBuilder cBuilder a", reading: "node0.a.cBuilder.instantiate().aBuilder.instantiate().cBuilder.instantiate().a", isOptional: true, expected: "nil"),
		]
		if draw.rootBuildsC {
			probes.append(probe(named: "Root c a", reading: "node0.c.a", isOptional: true, expected: cExpected))
			probes.append(probe(named: "Root c aBuilder cBuilder a", reading: "node0.c.aBuilder.instantiate().cBuilder.instantiate().a", isOptional: true, expected: cExpected))
		}
		for index in 0..<draw.bCount {
			probes.append(probe(named: "Root b\(index) inner cBuilder a", reading: "node0.b\(index).inner.cBuilder.instantiate().a", isOptional: true, expected: cExpected))
			switch draw.bReceive {
			case .onlyIfAvailable:
				probes.append(probe(named: "Root b\(index) a", reading: "node0.b\(index).a", isOptional: true, expected: "node0.a"))
			case .required:
				probes.append(probe(named: "Root b\(index) a", reading: "node0.b\(index).a", isOptional: false, expected: "node0.a"))
			case .absent:
				break
			}
		}
		return probes
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable", conformances: String = "") -> String {
		let parameters = members.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerUnanswerableReceiveInCycleDraw`, built from the shared oracles alone. The tool generates each module
/// as the draw's integration runs it, as Bazel does (`.moduleInfo`) or as the SwiftPM plugin does (`.swiftPackagePlugin`); the
/// shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, once for all accepted graphs of one layout (the modules' names, packages and dependencies, which the
/// integration does not change, so the graphs of both integrations share one compile of each module), with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerUnanswerableReceiveInCycleOracle {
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
	static func isAccepted(_ draw: GraphFuzzerUnanswerableReceiveInCycleDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "unanswerable receive in cycle seed \(draw.seed)", modules: GraphFuzzerUnanswerableReceiveInCycleDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerUnanswerableReceiveInCycleDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerUnanswerableReceiveInCycleDraw.Draw],
		probePaths: (GraphFuzzerUnanswerableReceiveInCycleDraw.Draw) -> [GraphFuzzerUnanswerableReceiveInCycleDraw.ProbePath] = GraphFuzzerUnanswerableReceiveInCycleDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "unanswerable receive in cycle seed \($0.seed)", modules: GraphFuzzerUnanswerableReceiveInCycleDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("unanswerable-receive-in-cycle-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerUnanswerableReceiveInCycleDraw.ProbePath]) throws -> Outcome {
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
