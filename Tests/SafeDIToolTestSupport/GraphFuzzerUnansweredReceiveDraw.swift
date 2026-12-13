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

/// The unanswered receive draw: a filled seam call beneath a type that receives the fill's label only if available.
/// `Seam` (feature module, `generateDependencyTree: true`) builds `Panel` and `Holder`, in either order; `Panel` builds
/// `Holder` too, and now and then `token`, by value or as a `LazilyInstantiated`; `Holder` holds a place, `part: any Part`,
/// which `PartImpl` (app module) fills, so every graph's fill is in another module than its seam. `PartImpl` reads `token`
/// only if available, under its own label or renamed (`currentToken`). So the fill is reached on two routes, the seam's own
/// `holder` and `Panel`'s, and where `Panel` builds `token` the fill's function takes it as a parameter, which the route
/// from the seam's own level hands from the caller's scope. `Root` (app) builds `Owner`, directly or through `Middle`, and
/// `token` itself now and then, before or after; `Owner` builds `Seam` by value or through an `Instantiator`. `Owner`
/// receives `token` only if available, requires it (only where `Root` builds it), or does not receive it, and `Middle`
/// does not exist, receives nothing, or receives `token` only if available. A receive only if available that nothing
/// answers binds nothing: its type is built handed `nil`. Where `Root` builds no `token`, `Owner` is now and then on a
/// cycle: it builds `Back` through an `Instantiator`, and `Back` builds `token` and `Owner` again through an
/// `Instantiator`, so `Owner`'s function takes `token` as a parameter, `nil` on the first lap and `Back`'s on the second.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What each probe reads, as 2.4.5 builds it: the `PartImpl` of the seam's own `holder` reads `Root`'s `token` where `Root`
/// builds one, else `nil`; the `PartImpl` beneath `Panel` reads `Panel`'s `token` (its instance, for the lazy form) where
/// `Panel` builds one, else as the first; and `Owner` and `Middle`, where they receive `token`, read `Root`'s or `nil`. On a
/// cycle's second lap each read that would be `nil` on the first reads `Back`'s `token`.
///
/// Cells not drawn, each with its reason:
/// - `PartImpl` requiring `token`: the seam's own route has no `token` where `Root` builds none, which the tool rejects, as
///   2.4.5 does; where `Root` builds one, a required read is the corpus's plain fill read, which the hole draw draws.
/// - `Owner` or `Middle` receiving `token` renamed: the rename declares another label, which no read of `token` meets.
/// - `Owner` forwarded `token`: a forward binds a value, so the climb stops at it with or without the fix, and a forwarded
///   optional is no shape SafeDI calls safe.
/// - `Root` building `token` lazily or only if available: each answers `Owner`'s receive, the sibling the draw's `Root`
///   building `token` by value covers; the lazy read of a route's level is drawn on `Panel`.
/// - `Owner` on a cycle beneath a `token` of `Root`'s: `Back` would declare the label again along the branch, a
///   discouraged shape, and the first lap is the draw's `Root` building `token`.
/// - Mocks: node records make no mock world's filled call (`seam-hole-fills.md`), so a mock of this shape builds the seam
///   inline.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerUnansweredReceiveOracle`): what each probe reads follows from the draw alone, as 2.4.5 reads it.
///
/// The default run judges seeds 0 to 9; the scheduled run (`SAFEDI_UNANSWERED_RECEIVE_COUNT`, 100 seeds) judges the rest,
/// among them the known issues 52, 79 and 84: `Owner` on a cycle through `Back` beside `Panel`'s lazy `token`, whose
/// second lap hands the fill a by-value `token` mapped as an optional, which does not compile (`Tests/GraphFuzzerFindings.md`).
enum GraphFuzzerUnansweredReceiveDraw {
	/// "Unanswer" in ASCII.
	static let randomSeedMask: UInt64 = 0x556E616E73776572

	/// How a type holds the type it builds.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
	}

	/// How `Panel` declares `token`.
	enum PanelToken: CaseIterable, Equatable {
		case none
		case value
		case lazy
	}

	/// How a type between `Root` and the seam call receives `token`.
	enum Receive: CaseIterable, Equatable {
		case none
		case onlyIfAvailable
		/// `@Received let token: Token`, only where `Root` builds it.
		case required
	}

	/// `Middle`, a type between `Root` and `Owner`.
	enum Middle: CaseIterable, Equatable {
		case absent
		case receivesNothing
		case receivesOnlyIfAvailable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Root` builds `token`.
		let rootBuildsToken: Bool
		/// Whether `Root` declares `token` before the type it builds the seam beneath.
		let rootDeclaresTokenFirst: Bool
		/// `Middle`, between `Root` and `Owner`.
		let middle: Middle
		/// How `Owner` receives `token`.
		let ownerReceive: Receive
		/// How `Owner` holds `Seam`.
		let ownerSeamForm: Form
		/// Whether `Owner` is on a cycle through `Back`, which builds `token` (only where `Root` builds none).
		let ownerOnCycle: Bool
		/// Whether `Seam` declares `panel` before `holder`.
		let seamDeclaresPanelFirst: Bool
		/// How `Panel` declares `token`.
		let panelToken: PanelToken
		/// Whether `PartImpl` receives `token` under another label (`currentToken`).
		let partReceiveRenamed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label of `PartImpl`'s receive.
		var partReceiveLabel: String {
			partReceiveRenamed ? "currentToken" : "token"
		}

		/// Whether this is the shape of the fix: a type between `Root` and the seam call receives `token` only if
		/// available, nothing provides it, and `Panel`'s route, built first, binds it, so the fill's function takes it as a
		/// parameter. With `holder` first every graph built the same with the fix reverted. On a cycle the first lap is
		/// built so; the second hands `Back`'s `token`.
		var isTheFixShape: Bool {
			!rootBuildsToken && seamDeclaresPanelFirst && panelToken != .none && (ownerReceive == .onlyIfAvailable || middle == .receivesOnlyIfAvailable)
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
		let rootBuildsToken = random.percentChance(35)
		let ownerReceive: Receive = if rootBuildsToken {
			random.element(of: Receive.allCases)
		} else {
			random.percentChance(70) ? .onlyIfAvailable : .none
		}
		let panelToken: PanelToken = random.percentChance(20) ? .none : (random.percentChance(30) ? .lazy : .value)
		return Draw(
			seed: seed,
			rootBuildsToken: rootBuildsToken,
			rootDeclaresTokenFirst: random.percentChance(50),
			middle: random.element(of: Middle.allCases),
			ownerReceive: ownerReceive,
			ownerSeamForm: random.percentChance(50) ? .instantiator : .value,
			ownerOnCycle: !rootBuildsToken && random.percentChance(30),
			seamDeclaresPanelFirst: random.percentChance(50),
			panelToken: panelToken,
			partReceiveRenamed: random.percentChance(30),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let token = "\(prefix)Token"
		let part = "\(prefix)Part"
		var feature = "import SafeDI\n\npublic protocol \(part): AnyObject {}\n\n" + declaration(of: "Token", prefix: prefix, members: [])
		feature += "\n" + declaration(of: "Holder", prefix: prefix, members: [Member(attribute: "@Instantiated", label: "part", type: "any \(part)")])
		var panelMembers = [Member(attribute: "@Instantiated", label: "holder", type: "\(prefix)Holder")]
		switch draw.panelToken {
		case .none:
			break
		case .value:
			panelMembers.append(Member(attribute: "@Instantiated", label: "token", type: token))
		case .lazy:
			panelMembers.append(Member(attribute: "@Instantiated", label: "token", type: "LazilyInstantiated<\(token)>"))
		}
		feature += "\n" + declaration(of: "Panel", prefix: prefix, members: panelMembers)
		let seamPanel = Member(attribute: "@Instantiated", label: "panel", type: "\(prefix)Panel")
		let seamHolder = Member(attribute: "@Instantiated", label: "holder", type: "\(prefix)Holder")
		feature += "\n" + declaration(of: "Seam", prefix: prefix, members: draw.seamDeclaresPanelFirst ? [seamPanel, seamHolder] : [seamHolder, seamPanel], macro: "@Instantiable(generateDependencyTree: true)")

		let partReceive = if draw.partReceiveRenamed {
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"token\", ofType: \(token).self, onlyIfAvailable: true)", label: "currentToken", type: token + "?")
		} else {
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: token + "?")
		}
		var app = "import Feature\nimport SafeDI\n\n"
		app += declaration(of: "PartImpl", prefix: prefix, members: [partReceive], macro: "@Instantiable(fulfillingAdditionalTypes: [\(part).self])", conformances: ", \(part)")
		var ownerMembers = [Member]()
		switch draw.ownerReceive {
		case .none:
			break
		case .onlyIfAvailable:
			ownerMembers.append(Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: token + "?"))
		case .required:
			ownerMembers.append(Member(attribute: "@Received", label: "token", type: token))
		}
		ownerMembers.append(draw.ownerSeamForm == .value ? Member(attribute: "@Instantiated", label: "seam", type: "\(prefix)Seam") : Member(attribute: "@Instantiated", label: "seamBuilder", type: "Instantiator<\(prefix)Seam>"))
		if draw.ownerOnCycle {
			ownerMembers.append(Member(attribute: "@Instantiated", label: "backBuilder", type: "Instantiator<\(prefix)Back>"))
			app += "\n" + declaration(of: "Back", prefix: prefix, members: [
				Member(attribute: "@Instantiated", label: "token", type: token),
				Member(attribute: "@Instantiated", label: "ownerBuilder", type: "Instantiator<\(prefix)Owner>"),
			])
		}
		app += "\n" + declaration(of: "Owner", prefix: prefix, members: ownerMembers)
		let ownerMember = Member(attribute: "@Instantiated", label: "owner", type: "\(prefix)Owner")
		let rootChild: Member
		switch draw.middle {
		case .absent:
			rootChild = ownerMember
		case .receivesNothing:
			app += "\n" + declaration(of: "Middle", prefix: prefix, members: [ownerMember])
			rootChild = Member(attribute: "@Instantiated", label: "middle", type: "\(prefix)Middle")
		case .receivesOnlyIfAvailable:
			app += "\n" + declaration(of: "Middle", prefix: prefix, members: [Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: token + "?"), ownerMember])
			rootChild = Member(attribute: "@Instantiated", label: "middle", type: "\(prefix)Middle")
		}
		var rootMembers = [rootChild]
		if draw.rootBuildsToken {
			let rootToken = Member(attribute: "@Instantiated", label: "token", type: token)
			rootMembers = draw.rootDeclaresTokenFirst ? [rootToken, rootChild] : [rootChild, rootToken]
		}
		app += "\n" + declaration(of: "Root", prefix: prefix, members: rootMembers, macro: "@Instantiable(isRoot: true)")
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each binds `Root` as `n0` and the instances on its path from it, and names the instance
	/// a read is, by identity. Where `Owner` is on a cycle, each probe of `Owner`'s tree is made again on the second lap.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let firstOwner = draw.middle == .absent ? "n0.owner" : "n0.middle.owner"
		var laps = [(name: String, statements: [String], candidates: [(expression: String, name: String)], nothingAbove: String)]()
		if draw.rootBuildsToken {
			laps.append(("", ["let owner = \(firstOwner)"], [("n0.token", "n0.token")], "n0.token"))
		} else {
			laps.append(("", ["let owner = \(firstOwner)"], [], "nil"))
		}
		if draw.ownerOnCycle {
			laps.append(("back owner ", ["let back = \(firstOwner).backBuilder.instantiate()", "let owner = back.ownerBuilder.instantiate()"], [("back.token", "back.token")], "back.token"))
		}
		/// Statements that name `read`, a `Token`, by `candidates`.
		func naming(_ candidates: [(expression: String, name: String)]) -> [String] {
			candidates.map { "if read === \($0.expression) { return \"\($0.name)\" }" } + ["return \"other\""]
		}
		func probe(name: String, statements: [String], expected: String) -> ProbePath {
			ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		let seamStep = draw.ownerSeamForm == .value ? "owner.seam" : "owner.seamBuilder.instantiate()"
		func partRead(through holder: String) -> [String] {
			[
				"guard let part = \(holder).part as? \(prefix)PartImpl else { return \"not PartImpl\" }",
				"guard let read = part.\(draw.partReceiveLabel) else { return \"nil\" }",
			]
		}
		var probes = [ProbePath]()
		for lap in laps {
			let prelude = ["let n0 = \(prefix)Root()"] + lap.statements + ["let seam = \(seamStep)"]
			var panelCandidates = lap.candidates
			switch draw.panelToken {
			case .none:
				break
			case .value:
				panelCandidates.insert(("seam.panel.token", "panel.token"), at: 0)
			case .lazy:
				panelCandidates.insert(("seam.panel.token.instance", "panel.token"), at: 0)
			}
			probes.append(probe(name: "\(lap.name)seam holder part \(draw.partReceiveLabel)", statements: prelude + partRead(through: "seam.holder") + naming(lap.candidates), expected: lap.nothingAbove))
			probes.append(probe(name: "\(lap.name)seam panel holder part \(draw.partReceiveLabel)", statements: prelude + partRead(through: "seam.panel.holder") + naming(panelCandidates), expected: draw.panelToken == .none ? lap.nothingAbove : "panel.token"))
			switch draw.ownerReceive {
			case .none:
				break
			case .onlyIfAvailable:
				probes.append(probe(name: "\(lap.name)owner token", statements: ["let n0 = \(prefix)Root()"] + lap.statements + ["guard let read = owner.token else { return \"nil\" }"] + naming(lap.candidates), expected: lap.nothingAbove))
			case .required:
				probes.append(probe(name: "\(lap.name)owner token", statements: ["let n0 = \(prefix)Root()"] + lap.statements + ["let read = owner.token"] + naming(lap.candidates), expected: lap.nothingAbove))
			}
		}
		if draw.middle == .receivesOnlyIfAvailable {
			let candidates: [(expression: String, name: String)] = draw.rootBuildsToken ? [("n0.token", "n0.token")] : []
			probes.append(probe(name: "middle token", statements: ["let n0 = \(prefix)Root()", "guard let read = n0.middle.token else { return \"nil\" }"] + naming(candidates), expected: draw.rootBuildsToken ? "n0.token" : "nil"))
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

/// The judge of a graph of `GraphFuzzerUnansweredReceiveDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerUnansweredReceiveOracle {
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
	static func isAccepted(_ draw: GraphFuzzerUnansweredReceiveDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "unanswered receive seed \(draw.seed)", modules: GraphFuzzerUnansweredReceiveDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerUnansweredReceiveDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerUnansweredReceiveDraw.Draw],
		probePaths: (GraphFuzzerUnansweredReceiveDraw.Draw) -> [GraphFuzzerUnansweredReceiveDraw.ProbePath] = GraphFuzzerUnansweredReceiveDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "unanswered receive seed \($0.seed)", modules: GraphFuzzerUnansweredReceiveDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("unanswered-receive-draw-\(UUID().uuidString)")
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
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerUnansweredReceiveDraw.ProbePath]) throws -> Outcome {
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
