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

/// The "loop's own overrides" draw: a loop of builders whose home is the mock root, built again beneath a level of another
/// type whose function takes its own `safeDIOverrides`. `Root` (`generateMock: true`) builds `noteBuilder`,
/// `editorBuilder` and `Folder` (by value as `folder`, or through an `Instantiator` as `folderBuilder`), in one of six
/// orders. `Note` builds itself again (`noteBuilder`), or `Page`, which builds `Note` again (`pageBuilder`), and receives
/// `editorBuilder`; `Page` receives it too. `Editor` receives `noteBuilder`, required or only if available, and builds
/// `spellChecker` by value, so its configuration is a struct that `Root`'s overrides hold. `Folder` builds `noteBuilder`,
/// and now and then `editorBuilder` itself. The loop's builders are all of one wrapper: `Instantiator`,
/// `SendableInstantiator`, or the erased twin of either (`Wrapper`); `Note` now and then takes a default-valued `stamp`, which makes the root hand its loop a struct of the
/// members' fields (`MockLoopLevels.plainStructByLevel`), and now and then has a public mock (`generateMock: .public`).
/// `SpellChecker` lives in the feature module in half the graphs, so the mock reads a configuration of another module's
/// type, and the loop's types (`Note`, `Editor`, `Page`) do now and then, beneath the app module's `Root` and `Folder`. Every type's name starts with `S<seed>_` (`typePrefix`), so that the comparator compiles many seeds' graphs into
/// one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// What each probe reads, as 2.4.5 reads it: each probe calls `Root.mock` with an override of `editorBuilder`'s
/// `spellChecker` that returns one `marker`, and names whether an `Editor` on its path holds that marker (`override`) or a
/// `SpellChecker` of its own (`fresh`). 2.4.5's `mock()` binds one `editorBuilder`, whose `Editor` reads `mock()`'s own
/// field, and every `Note` and `Page` beneath `Root` captures it, also beneath `Folder`, so every probe reads `override`;
/// where `Folder` builds `editorBuilder` itself, the `Note`s beneath `Folder` receive `Folder`'s, which reads `Folder`'s own
/// field, left to its default, so they read `fresh`.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn. `Root` declares its three properties in each of six orders (`rootOrder`).
/// - A type reached under two parents: drawn. `Root` and `Folder` both build `noteBuilder`, and `Folder` builds
///   `editorBuilder` itself now and then (`folderBuildsEditor`), the neighbor whose `Note`s read `Folder`'s own field.
///   `Folder` is held by value or through an `Instantiator` (`rootHoldsFolderThroughInstantiator`), and the loop runs
///   through `Page` now and then (`loopThroughPage`).
/// - Required, optional and only if available: drawn. `Editor` receives `noteBuilder` required or only if available
///   (`editorReceivesNoteOnlyIfAvailable`); `Note` and `Page` receive `editorBuilder`, the field the fix reads, required or
///   only if available (`noteReceivesEditorOnlyIfAvailable`); and `Note` takes a default-valued `stamp` now and then
///   (`noteTakesStamp`), which makes the root hand its loop a struct of the members' fields.
/// - The wrapper the loop holds: drawn for `Instantiator`, `SendableInstantiator`, `ErasedInstantiator` and
///   `SendableErasedInstantiator` (`Wrapper`), whose loops take the plain and the `Sendable` struct.
/// - What the receiver holds: `Editor` and `Page` hold the builder itself (`Instantiator<Note>`, `Instantiator<Editor>`),
///   the only thing a loop of builders hands its members.
/// - Mock forms: drawn. `Note` has a public mock now and then (`notePublicMock`), so the loop is laid out by an internal
///   and by a public `mock()`.
/// - Module boundary: drawn. `SpellChecker` is in the feature module in half the graphs (`spellCheckerInFeatureModule`),
///   so the mock reads a configuration of another module's type, and of its own module's in the rest. The loop's types
///   are in the feature module now and then (`loopInFeatureModule`), so the app module's mock rebinds a loop of another
///   module's types, and `Folder`, the level that hides `mock()`'s overrides, is too (`folderInFeatureModule`).
/// - Integrations: both are drawn, `.moduleInfo` as Bazel and Tuist run the tool in half the graphs and
///   `.swiftPackagePlugin` in the rest (`integration`); the fix's smallest graph is compared whole under each.
/// - The fixed shape's neighbouring cases: a level whose configuration has the field itself (`folderBuildsEditor`), the
///   loop read only beneath the root, and every wrapper is drawn beside the fixed one (`isTheFixShape`).
///
/// Cells not drawn, each with its reason:
/// - The spelling of a property's type: the loop's and `Editor`'s types are spelled one way. The fix chooses which
///   overrides a field is read from by the level that places it and whether that level's configuration has the field
///   (`MockLoopLevels.levelsHidingMockOverrides`), never by a type's spelling, and the field's name, the only spelling it
///   writes, is the label's. A required receive spelled other than its declaration is rejected as 2.4.5 rejects it
///   (`SafeDIToolGraphFuzzerTemplateDrawTests.outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`);
///   an optional closure received only if available is another dependency
///   (`SafeDIToolGraphFuzzerTemplateDrawTests.outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`).
/// - The lazy wrappers as the loop's builders: a cycle closes only through an instantiator ("Dependency cycles" in the
///   Manual), and a lazy wrapper is no builder (`ScopeGenerator.isBuilder`), so it makes no loop for the mock root to
///   rebind.
/// - A public mock of a `Note` that builds itself again through a `SendableInstantiator` or a `SendableErasedInstantiator`
///   (`notePublicMock` without `loopThroughPage`): the tool refuses that `Note`'s own public mock ("mock built after records refused (notLaidOut)")
///   on the base this fix starts from as with the fix, so the refusal is pre-existing and owned by the records' layout of
///   a public mock's world (queued as its own row), not by this fix.
/// - A position inside a fill: no seam is drawn, so no seam fill exists in the shape; the fix is in mock lowering, which a
///   seam's own tree does not reach.
/// - The type's own property versus the tree's: `Folder` building `editorBuilder` itself is that cell, and it is drawn
///   above; `Editor` builds `spellChecker` by value only, the configuration the overrides hold.
/// - A required receive of `Instantiator<Note>?` where `Note` builds `noteBuilder` by value: an unsupported shape ("Unsupported
///   shapes get no test or draw", `test-design.md`), which 2.4.5 rejects.
/// - Production: the fix is in mock code only. The fix graph's whole output, `Root`'s production initializer with it, is
///   compared by `SafeDIToolGraphFuzzerLoopOwnOverridesDrawTests.generate_writesTheFixedCode_whenBazelRunsTheTool`, which
///   fails if the production code changes.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerLoopOwnOverridesOracle`).
enum GraphFuzzerLoopOwnOverridesDraw {
	/// "LoopOwnO" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F704F776E4F

	/// How the loop's builders hold the type they build.
	enum Wrapper: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case erasedInstantiator
		case sendableErasedInstantiator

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

		/// The attribute of a property that instantiates `type` through this wrapper: an erased instantiator names the type
		/// it builds.
		func instantiatedAttribute(of type: String) -> String {
			switch self {
			case .instantiator, .sendableInstantiator:
				"@Instantiated"
			case .erasedInstantiator, .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(type)\")"
			}
		}

		/// Whether the wrapper is `Sendable`, so the types it builds are too.
		var isSendable: Bool {
			switch self {
			case .instantiator, .erasedInstantiator:
				false
			case .sendableInstantiator, .sendableErasedInstantiator:
				true
			}
		}

		/// The erased twin of this wrapper.
		var erased: Wrapper {
			switch self {
			case .instantiator, .erasedInstantiator:
				.erasedInstantiator
			case .sendableInstantiator, .sendableErasedInstantiator:
				.sendableErasedInstantiator
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How the loop's builders (`noteBuilder`, `pageBuilder`, `editorBuilder`) hold their types.
		let wrapper: Wrapper
		/// Whether `Note` builds `Page`, which builds `Note` again, rather than building `Note` again itself.
		let loopThroughPage: Bool
		/// Whether `Note` takes a default-valued `stamp`.
		let noteTakesStamp: Bool
		/// Whether `Note` has a public mock.
		let notePublicMock: Bool
		/// Whether `Root` holds `Folder` through an `Instantiator` (`folderBuilder`) rather than by value (`folder`).
		let rootHoldsFolderThroughInstantiator: Bool
		/// Whether `Editor` receives `noteBuilder` only if available.
		let editorReceivesNoteOnlyIfAvailable: Bool
		/// Whether `Folder` builds `editorBuilder` itself.
		let folderBuildsEditor: Bool
		/// Whether `SpellChecker` is declared in the feature module rather than in the app module (always, where the loop is).
		let spellCheckerInFeatureModule: Bool
		/// Whether the loop's types (`Note`, `Editor`, `Page`) are declared in the feature module, beneath the app module's
		/// `Root` and `Folder`.
		let loopInFeatureModule: Bool
		/// Whether `Folder`, the level whose function takes its own overrides, is declared in the feature module too (always
		/// with the loop's types, which it builds).
		let folderInFeatureModule: Bool
		/// Whether `Note` and `Page` receive `editorBuilder` only if available, as an optional.
		let noteReceivesEditorOnlyIfAvailable: Bool
		/// Which of the six orders `Root` declares its three properties in.
		let rootOrder: Int
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label of `Root`'s `Folder`.
		var folderLabel: String {
			rootHoldsFolderThroughInstantiator ? "folderBuilder" : "folder"
		}

		/// Whether this is the shape of the fix: a `Note` beneath `Folder` reads `mock()`'s own `editorBuilder` field.
		var isTheFixShape: Bool {
			!folderBuildsEditor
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
		let unerasedWrapper: Wrapper = random.percentChance(70) ? .instantiator : .sendableInstantiator
		let loopThroughPage = random.percentChance(40)
		let noteTakesStamp = random.percentChance(40)
		// A public mock of a `Note` that builds itself again through a `Sendable` instantiator is a cell not drawn.
		let notePublicMock = random.percentChance(30) && (unerasedWrapper == .instantiator || loopThroughPage)
		let rootHoldsFolderThroughInstantiator = random.percentChance(50)
		let editorReceivesNoteOnlyIfAvailable = random.percentChance(50)
		let folderBuildsEditor = random.percentChance(20)
		let spellCheckerInFeatureModule = random.percentChance(50)
		let rootOrder = random.integer(in: 0...5)
		let integration: MultiModuleIntegration = random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin
		// Drawn last, so that the fields above stay what earlier seeds drew.
		let wrapper = random.percentChance(30) ? unerasedWrapper.erased : unerasedWrapper
		let folderInFeatureModule = random.percentChance(35)
		let loopInFeatureModule = random.percentChance(30) || folderInFeatureModule
		let noteReceivesEditorOnlyIfAvailable = random.percentChance(30)
		return Draw(
			seed: seed,
			wrapper: wrapper,
			loopThroughPage: loopThroughPage,
			noteTakesStamp: noteTakesStamp,
			notePublicMock: notePublicMock,
			rootHoldsFolderThroughInstantiator: rootHoldsFolderThroughInstantiator,
			editorReceivesNoteOnlyIfAvailable: editorReceivesNoteOnlyIfAvailable,
			folderBuildsEditor: folderBuildsEditor,
			spellCheckerInFeatureModule: spellCheckerInFeatureModule || loopInFeatureModule,
			loopInFeatureModule: loopInFeatureModule,
			folderInFeatureModule: folderInFeatureModule,
			noteReceivesEditorOnlyIfAvailable: noteReceivesEditorOnlyIfAvailable,
			rootOrder: rootOrder,
			integration: integration,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let wrapper = draw.wrapper
		let sendable = wrapper.isSendable ? ", Sendable" : ""
		let spellChecker = declaration(of: "SpellChecker", prefix: prefix, members: [], conformances: ", Sendable")
		var feature = "import SafeDI\n\npublic final class \(prefix)Stamp: Sendable {\n    public init() {}\n}\n"
		var app = "import Feature\nimport SafeDI\n"
		var loop = ""
		if draw.spellCheckerInFeatureModule {
			feature += "\n" + spellChecker
		} else {
			app += "\n" + spellChecker
		}
		let noteBuilder = Member(attribute: wrapper.instantiatedAttribute(of: "\(prefix)Note"), label: "noteBuilder", type: wrapper.spelling(of: "\(prefix)Note"))
		let editorBuilder = Member(attribute: wrapper.instantiatedAttribute(of: "\(prefix)Editor"), label: "editorBuilder", type: wrapper.spelling(of: "\(prefix)Editor"))
		let receivedEditorBuilder = draw.noteReceivesEditorOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "editorBuilder", type: wrapper.spelling(of: "\(prefix)Editor") + "?")
			: Member(attribute: "@Received", label: "editorBuilder", type: wrapper.spelling(of: "\(prefix)Editor"))
		let folder = draw.rootHoldsFolderThroughInstantiator
			? Member(attribute: "@Instantiated", label: "folderBuilder", type: "Instantiator<\(prefix)Folder>")
			: Member(attribute: "@Instantiated", label: "folder", type: "\(prefix)Folder")
		let rootMembers = [noteBuilder, editorBuilder, folder]
		let orders = [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
		app += "\n" + declaration(of: "Root", prefix: prefix, members: orders[draw.rootOrder].map { rootMembers[$0] }, macro: "@Instantiable(isRoot: true, generateMock: true)")
		let folderDeclaration = "\n" + declaration(of: "Folder", prefix: prefix, members: [noteBuilder] + (draw.folderBuildsEditor ? [editorBuilder] : []), conformances: sendable)
		if draw.folderInFeatureModule {
			feature += folderDeclaration
		} else {
			app += folderDeclaration
		}
		let noteLoop = draw.loopThroughPage
			? Member(attribute: wrapper.instantiatedAttribute(of: "\(prefix)Page"), label: "pageBuilder", type: wrapper.spelling(of: "\(prefix)Page"))
			: noteBuilder
		loop += "\n" + declaration(of: "Note", prefix: prefix, members: [noteLoop, receivedEditorBuilder], macro: draw.notePublicMock ? "@Instantiable(generateMock: .public)" : "@Instantiable", conformances: sendable, stamp: draw.noteTakesStamp ? "stamp: \(prefix)Stamp = \(prefix)Stamp()" : nil)
		if draw.loopThroughPage {
			loop += "\n" + declaration(of: "Page", prefix: prefix, members: [noteBuilder, receivedEditorBuilder], conformances: sendable)
		}
		let receivedNoteBuilder = draw.editorReceivesNoteOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "noteBuilder", type: wrapper.spelling(of: "\(prefix)Note") + "?")
			: Member(attribute: "@Received", label: "noteBuilder", type: wrapper.spelling(of: "\(prefix)Note"))
		loop += "\n" + declaration(of: "Editor", prefix: prefix, members: [receivedNoteBuilder, Member(attribute: "@Instantiated", label: "spellChecker", type: "\(prefix)SpellChecker")], conformances: sendable)
		if draw.loopInFeatureModule {
			feature += loop
		} else {
			app += loop
		}
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each calls `Root.mock` with `editorBuilder`'s `spellChecker` overridden to return one
	/// `marker`, binds the instances on its path from the mock as `instance<index>`, and names whether the `Editor` it reaches holds
	/// the marker.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let folderStep = draw.rootHoldsFolderThroughInstantiator ? ".folderBuilder.instantiate()" : ".folder"
		let lap = draw.loopThroughPage ? [".pageBuilder.instantiate()", ".noteBuilder.instantiate()"] : [".noteBuilder.instantiate()"]
		let beneathFolder = draw.folderBuildsEditor ? "fresh" : "override"
		let editorsNote = draw.editorReceivesNoteOnlyIfAvailable ? ".noteBuilder?.instantiate()" : ".noteBuilder.instantiate()"
		let notesEditor = draw.noteReceivesEditorOnlyIfAvailable ? ".editorBuilder?.instantiate()" : ".editorBuilder.instantiate()"
		func probe(_ name: String, _ steps: [String], expected: String) -> ProbePath {
			var statements = [
				"let marker = \(prefix)SpellChecker()",
				"let instance0 = \(prefix)Root.mock(safeDIOverrides: .init(editorBuilder: .init(spellChecker: { marker })))",
			]
			for (index, step) in steps.enumerated() {
				statements.append(step.contains("?") ? "guard let instance\(index + 1) = instance\(index)\(step) else { return \"nil\" }" : "let instance\(index + 1) = instance\(index)\(step)")
			}
			statements.append("return instance\(steps.count).spellChecker === marker ? \"override\" : \"fresh\"")
			return ProbePath(name: name, expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()", expected: expected)
		}
		return [
			probe("Root editorBuilder", [".editorBuilder.instantiate()"], expected: "override"),
			probe("Root noteBuilder editorBuilder", [".noteBuilder.instantiate()", notesEditor], expected: "override"),
			probe("Root noteBuilder lap editorBuilder", [".noteBuilder.instantiate()"] + lap + [notesEditor], expected: "override"),
			probe("Root \(draw.folderLabel) noteBuilder editorBuilder", [folderStep, ".noteBuilder.instantiate()", notesEditor], expected: beneathFolder),
			probe("Root \(draw.folderLabel) noteBuilder lap editorBuilder", [folderStep, ".noteBuilder.instantiate()"] + lap + [notesEditor], expected: beneathFolder),
			probe("Root editorBuilder noteBuilder editorBuilder", [".editorBuilder.instantiate()", editorsNote, notesEditor], expected: "override"),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, prefix: String, members: [Member], macro: String = "@Instantiable", conformances: String = "", stamp: String? = nil) -> String {
		let parameters = (members.map { "\($0.label): \($0.type)" } + (stamp.map { [$0] } ?? [])).joined(separator: ", ")
		var lines = [macro, "public final class \(prefix)\(type): Instantiable\(conformances) {", "    public init(\(parameters)) {"]
		lines += members.map { "        self.\($0.label) = \($0.label)" }
		lines += ["    }", ""]
		lines += members.map { "    \($0.attribute) public let \($0.label): \($0.type)" }
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerLoopOwnOverridesDraw`, the template's (`GraphFuzzerTemplateOracle`) renamed,
/// built from the shared oracles alone. The tool generates each module
/// under the graph's drawn integration (`Graph.integration`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLoopOwnOverridesOracle {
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
	static func isAccepted(_ draw: GraphFuzzerLoopOwnOverridesDraw.Draw) async throws -> Bool {
		try await generation(of: Graph(name: "loop own overrides seed \(draw.seed)", modules: GraphFuzzerLoopOwnOverridesDraw.modules(of: draw), integration: draw.integration, probePaths: [])).isAccepted
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerLoopOwnOverridesDraw.ProbePath]
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerLoopOwnOverridesDraw.Draw],
		probePaths: (GraphFuzzerLoopOwnOverridesDraw.Draw) -> [GraphFuzzerLoopOwnOverridesDraw.ProbePath] = GraphFuzzerLoopOwnOverridesDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "loop own overrides seed \($0.seed)", modules: GraphFuzzerLoopOwnOverridesDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
		let directory = TestTemporaryDirectory.root.appendingPathComponent("loop-own-overrides-draw-\(UUID().uuidString)")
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
		guard let failure = compilation.failure else {
			return batch.map { graph in
				let prefix = "g\(graph.index)_"
				let warning = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }.map { "\(module.moduleName): " + causeLine(of: $0) }
				}.first
				return (graph.index, warning.map { Outcome.generatedCodeDrawsWarning(causeLine: $0) })
			}
		}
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
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerLoopOwnOverridesDraw.ProbePath]) throws -> Outcome {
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
