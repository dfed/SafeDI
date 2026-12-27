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

// TEMPLATE: Copy this file and `SafeDIToolGraphFuzzerTemplateDrawTests.swift` to start a draw for a fix, renaming
// `Template` to the draw's name in both. Every line marked `TEMPLATE:` is yours to fill; the rest is the rules of
// "Drawing a change" (`fuzzer-corpora.md`) already built: a stream of its own, graphs split across two modules, every
// seed's graph judged in one batched compile, a judged floor, the seeds that re-find the fix, and the check that the
// oracle can fail. Delete the `TEMPLATE:` comments once filled.

/// The template draw: a value built in a feature module's type, received two levels down through a type of the app module.
/// `Root` (app) builds `Service` (feature) as `service`, by value or only if available (`Service?`), and `Screen` (app) in
/// one of seven wrappers (`Wrapper`: by value, plain, `Sendable` and erased instantiators, a `Sendable` erased
/// instantiator, and the two lazy wrappers); `Screen` builds `Leaf` in one of the seven too, a `Sendable` one or by value
/// when `Root`'s wrapper of `Screen` is `Sendable`, which makes `Screen` `Sendable`; and `Leaf` receives
/// `service` in one of three kinds (`ReceiveKind`: required, required of the optional form, only if available), under its
/// own label or renamed (`fulfilledByDependencyNamed: "service"`, `currentService`), and, renamed and only if available,
/// now and then erased to `(any Servicing)?`. `Leaf` lives in the feature module in most graphs and in the app module in
/// the rest, so a graph reads across the module boundary or within one module. `Service` and `Leaf` are `Sendable`, which
/// the `Sendable` wrappers need, and every type's name starts with `S<seed>_` (`typePrefix`), so that the comparator compiles many
/// seeds' graphs into one batch.
///
/// The tool runs on the modules as Bazel runs it (`.moduleInfo`) in half the graphs, and as the SwiftPM plugin does
/// (`.swiftPackagePlugin`) in the rest.
///
/// The axes of the shape matrix, each drawn or argued:
/// - Declaration order: drawn (`rootDeclaresServiceFirst` puts `service` before or after `screen` in `Root`).
/// - The wrapper the holder holds: `Root`'s of `Screen` and `Screen`'s of `Leaf` are drawn, each in all seven.
/// - What the receiver holds of the received value: `Leaf` holds `service` itself; a receive of a lazy wrapper or an
///   instantiator of `Service` would need `Root` to declare that wrapper, another dependency than the instance this
///   example reads. A fix about the received wrapper draws it as this draw draws the holders' wrappers.
/// - A position inside a fill: the shape holds no seam and no public mock, so no fill exists in it; a fix in a fill draws
///   the seam or public mock that makes one.
/// - A type reached under two parents: covered by a hand-written test under both integrations
///   (`outcomes_pass_whenALeafIsBuiltBeneathTwoParents`), not drawn: a second parent only adds steps above the read,
///   which the draw's single path judges.
/// - The type's own property versus the tree's: `Leaf` only receives `service`. A `Leaf` that builds its own `Service`
///   reads that one by the nearest-declaration rule, a different read from the one under test; the optional part below
///   judges nearest declarations on its own graph.
/// - The spelling of the property's type: `Service`, `Service?` and `(any Servicing)?` are drawn. A required receive
///   spelled as a typealias, a module-qualified or a nested name, a generic type, a `@Sendable` closure (taken `@escaping` by the initializer) or a tuple is
///   rejected as 2.4.5 rejects it (`outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`); a plain
///   closure cannot be a stored property of the `Sendable` `Leaf`. An optional closure received only if available is
///   another dependency, which reads `nil` as in 2.4.5
///   (`outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`). Both tests run under both
///   integrations. `Optional<Service>` received only
///   if available is a macro error ("must be optional, spelled with `?`", `FixableInjectableError`), which no tool run
///   sees.
/// - The fixed shape's neighbouring cases: the other receive kinds, the other wrappers, a rename and an erased receive,
///   and the read within one module as well as across the boundary are drawn beside the fixed one (`isTheFixShape`).
///
/// Cells not drawn, each with its reason:
/// - A required receive of `Service?` where `Root` builds `Service` by value: an unsupported shape ("Unsupported shapes
///   get no test or draw", `test-design.md`).
/// - An erased receive under its own label or not only if available: the macro rejects it.
/// - Mocks: the shape is production's, and a mock of it reads the same `service`; a fix in mock code draws `generateMock`
///   and probes through `mock()` in its own shape.
/// - A plain or lazy wrapper of `Leaf` beneath a `Sendable` wrapper of `Screen`: `Screen` must then be `Sendable`, which a
///   stored wrapper that is not `Sendable` cannot be (a Swift error, not a SafeDI input).
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerTemplateOracle`): what each `Leaf` reads follows from the draw alone, as 2.4.5 reads it: the `service`
/// `Root` built.
///
/// Cost: the ordinary suite judges 100 seeds (`SafeDIToolGraphFuzzerTemplateDrawTests`), with its other tests about
/// 50 s of processor time in a debug build.
// TEMPLATE: Measure your suite, and write its seeds and cost in the line above.
// TEMPLATE: Describe your shape here, what each probe reads by the draw in the terms of 2.4.5's output, and each cell of
// your shape matrix (`test-design.md`) the draw leaves out, with the rejection that rules it out. Argue each of these
// axes in a line, or draw it: declaration order; a type reached under two parents; the type's own property versus the
// tree's; and each spelling of the property's type (closure, `@Sendable` closure, optional closure, tuple, `any P`,
// nested, generic, typealias); and the fixed shape's neighbouring cases. Write each expected output a test compares
// with `==` as one literal, its header included, never joined from pieces; compare every module's whole
// `generatedFiles` in a case per integration. Add the draw's compiles to the "Ordinary suite" entry of
// `.claude/rules/fuzzer-overview.md`.
// TEMPLATE: The standard cells. Copy into your shape's documentation each line below whose condition holds for your
// draw, without the condition, and write a line of your own only for a cell these do not settle. Each line also goes in
// the hand-back's cell table (`fuzzer-corpora.md`), as argued, with this file's line of it.
// - Integrations (holds while the draw keeps `integration`): both are drawn, `.moduleInfo` as Bazel and Tuist run the
//   tool in half the graphs and `.swiftPackagePlugin` in the rest, and each hand test of a cell runs under both.
// - Module boundary (holds while the draw keeps a type in either module): the read across the boundary and the read
//   within one module are both drawn.
// - A position inside a fill (holds when the shape has no seam and no `generateMock: .public` type): no fill exists in
//   the shape; a fix in a fill draws the seam or public mock that makes one.
// - A type reached under two parents (holds when the fix does not choose between providers): a second parent adds
//   steps above the read and changes nothing at it; the template's
//   `outcomes_pass_whenALeafIsBuiltBeneathTwoParents` judges two parents on the shared oracle.
// - The type's own property versus the tree's (holds when the receiver only receives the label): a type that builds
//   its own value reads that one by the nearest-declaration rule, another read than the one under test, which
//   `GraphFuzzerNearestDeclarationProbes` judges on its own graphs
//   (`outcomes_pass_whenAPanelBuiltBeneathASecondHubReadsItsNearestGadget` fails without that judgment).
// - Spellings of a received property's type (holds when the fix does not read how a type is spelled): a required
//   receive spelled other than its declaration (a typealias, a module-qualified or nested name, a generic type, a
//   `@Sendable` closure or a tuple) is rejected as 2.4.5 rejects it
//   (`outcomes_reject_whenALeafSpellsARequiredReceiveOtherThanItsDeclaration`); a plain closure cannot be a stored
//   property of a `Sendable` type; an optional closure received only if available is another dependency, which reads
//   `nil` as in 2.4.5 (`outcomes_readNil_whenALeafReceivesAnOptionalClosureOfTheTypeOnlyIfAvailable`);
//   `Optional<T>` received only if available is a macro error, which no tool run sees.
// - An erased receive under its own label, or not only if available: the macro rejects it.
// - A required receive of `T?` where the provider builds `T` by value: an unsupported shape ("Unsupported shapes get no
//   test or draw", `test-design.md`).
// - A wrapper that is not `Sendable` stored in a `Sendable` type: a Swift error, not a SafeDI input.
// - Mocks (holds when the fix is in production code and the shape declares no `generateMock`): a mock of the shape
//   reads through its own code, which a fix there draws with `generateMock` and probes through `mock()`.
// - Production (holds when the fix is in mock code only): show that the shape's production code is unchanged with a
//   check you name: probes of the production root beside `mock()` in the draw's value batch, or the hand-back's
//   `values:` line, whose kit run compares every production probe with 2.4.5 in both modes on the head.
enum GraphFuzzerTemplateDraw {
	// TEMPLATE: A mask no other draw uses (`grep -rn randomSeedMask Tests/SafeDIToolTestSupport`), such as the draw's
	// name in ASCII.
	static let randomSeedMask: UInt64 = 0x54656D706C617465

	/// How `Root` holds `Screen`, and how `Screen` holds `Leaf`.
	// TEMPLATE: Draw every wrapper the fixed code meets, not only the one the defect was found in.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case erasedInstantiator
		case sendableErasedInstantiator
		case lazy
		case sendableLazy

		/// The label of a property holding `name` (`leaf`, `screen`) in this wrapper.
		func label(of name: String) -> String {
			switch self {
			case .value:
				name
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				name + "Builder"
			case .lazy, .sendableLazy:
				"lazy" + name.prefix(1).uppercased() + name.dropFirst()
			}
		}

		/// The property's attribute: an erased instantiator names the type it builds.
		func attribute(building type: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(type)\")"
			case .value, .instantiator, .sendableInstantiator, .lazy, .sendableLazy:
				"@Instantiated"
			}
		}

		/// Whether the wrapper is `Sendable`, which needs the type it builds, and so what that type holds, to be `Sendable`.
		var isSendable: Bool {
			switch self {
			case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
				true
			case .value, .instantiator, .erasedInstantiator, .lazy:
				false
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
			case .erasedInstantiator:
				"ErasedInstantiator<(), \(type)>"
			case .sendableErasedInstantiator:
				"SendableErasedInstantiator<(), \(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the holder to the built instance of `name`.
		func step(to name: String) -> String {
			switch self {
			case .value:
				".\(label(of: name))"
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				".\(label(of: name)).instantiate()"
			case .lazy, .sendableLazy:
				".\(label(of: name)).instance"
			}
		}
	}

	/// How `Leaf` receives `service`.
	enum ReceiveKind: CaseIterable, Equatable {
		/// `@Received`, of `Service`, beneath a `Service` built by value.
		case required
		/// `@Received`, of `Service?`, beneath a `Service?` built only if available.
		case requiredOptional
		/// `@Received(onlyIfAvailable: true)`, of `Service?`, beneath either.
		case onlyIfAvailable
	}

	/// One seed's draw, before it is spelled as source.
	// TEMPLATE: One field per choice your shape makes. Keep each a plain value, so that `==` compares draws.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Root` builds `service` only if available, as `Service?`.
		let rootServiceOnlyIfAvailable: Bool
		/// How `Root` holds `Screen`.
		let rootScreenWrapper: Wrapper
		/// How `Screen` holds `Leaf`.
		let screenLeafWrapper: Wrapper
		/// How `Leaf` receives `service`.
		let receiveKind: ReceiveKind
		/// Whether `Leaf` receives `service` under another label (`currentService`).
		let receiveRenamed: Bool
		/// Whether `Leaf`'s renamed receive only if available is erased to `(any Servicing)?`.
		let receiveErased: Bool
		/// Whether `Leaf` is declared in the feature module, beside `Service`, rather than in the app module.
		let leafInFeatureModule: Bool
		/// Whether `Root` declares `service` before `screen`.
		let rootDeclaresServiceFirst: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label of `Leaf`'s receive.
		var receiveLabel: String {
			receiveRenamed ? "currentService" : "service"
		}

		/// Whether this is the shape of the fix: the shape whose graphs fail with the fix reverted.
		// TEMPLATE: The fix's shape, as a predicate over the draw. `reFindingSeeds` must all have it.
		var isTheFixShape: Bool {
			leafInFeatureModule && screenLeafWrapper != .value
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
		// TEMPLATE: Draw each field. Give the fix's shape at least one graph in five, so that the floor's seeds hold it
		// many times over.
		let receiveKind = random.element(of: ReceiveKind.allCases)
		let rootServiceOnlyIfAvailable = switch receiveKind {
		case .required:
			false
		case .requiredOptional:
			true
		case .onlyIfAvailable:
			random.percentChance(50)
		}
		let receiveRenamed = random.percentChance(40)
		let rootScreenWrapper = random.element(of: Wrapper.allCases)
		// A `Sendable` wrapper of `Screen` needs `Screen` to be `Sendable`, so what it holds of `Leaf` must be too.
		let screenLeafWrappers = rootScreenWrapper.isSendable ? Wrapper.allCases.filter { $0 == .value || $0.isSendable } : Wrapper.allCases
		return Draw(
			seed: seed,
			rootServiceOnlyIfAvailable: rootServiceOnlyIfAvailable,
			rootScreenWrapper: rootScreenWrapper,
			screenLeafWrapper: random.element(of: screenLeafWrappers),
			receiveKind: receiveKind,
			receiveRenamed: receiveRenamed,
			receiveErased: receiveRenamed && receiveKind == .onlyIfAvailable && random.percentChance(50),
			leafInFeatureModule: random.percentChance(75),
			rootDeclaresServiceFirst: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `Feature`, and `App`, which depends on it, each in a package of its own.
	// TEMPLATE: Keep two modules or more, so that every graph is generated as Bazel generates each module
	// (`.moduleInfo`) and half of a shape's reads cross a module boundary.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let serviceType = "\(prefix)Service"
		let providedType = draw.rootServiceOnlyIfAvailable ? serviceType + "?" : serviceType
		let receive = switch (draw.receiveKind, draw.receiveRenamed) {
		case (.required, false), (.requiredOptional, false):
			Member(attribute: "@Received", label: "service", type: providedType)
		case (.required, true), (.requiredOptional, true):
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"service\", ofType: \(providedType).self)", label: "currentService", type: providedType)
		case (.onlyIfAvailable, false):
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "service", type: serviceType + "?")
		case (.onlyIfAvailable, true):
			Member(attribute: "@Received(fulfilledByDependencyNamed: \"service\", ofType: \(serviceType).self, onlyIfAvailable: true)", label: "currentService", type: draw.receiveErased ? "(any \(prefix)Servicing)?" : serviceType + "?")
		}
		let leaf = declaration(of: "Leaf", prefix: prefix, members: [receive], conformances: ", Sendable")
		var feature = "import SafeDI\n\npublic protocol \(prefix)Servicing: AnyObject, Sendable {}\n\n" + declaration(of: "Service", prefix: prefix, members: [], conformances: ", Sendable, \(prefix)Servicing")
		var app = "import Feature\nimport SafeDI\n\n"
		if draw.leafInFeatureModule {
			feature += "\n" + leaf
		} else {
			app += leaf + "\n"
		}
		let serviceMember = Member(attribute: draw.rootServiceOnlyIfAvailable ? "@Instantiated(onlyIfAvailable: true)" : "@Instantiated", label: "service", type: providedType)
		let screenMember = Member(attribute: draw.rootScreenWrapper.attribute(building: "\(prefix)Screen"), label: draw.rootScreenWrapper.label(of: "screen"), type: draw.rootScreenWrapper.spelling(of: "\(prefix)Screen"))
		app += declaration(of: "Root", prefix: prefix, members: draw.rootDeclaresServiceFirst ? [serviceMember, screenMember] : [screenMember, serviceMember], macro: "@Instantiable(isRoot: true)")
		app += "\n" + declaration(of: "Screen", prefix: prefix, members: [Member(attribute: draw.screenLeafWrapper.attribute(building: "\(prefix)Leaf"), label: draw.screenLeafWrapper.label(of: "leaf"), type: draw.screenLeafWrapper.spelling(of: "\(prefix)Leaf"))], conformances: draw.rootScreenWrapper.isSendable ? ", Sendable" : "")
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each binds the instances on its path from `Root` as `node<index>`, and names the
	/// instance above that the read is, by identity.
	// TEMPLATE: One probe per place your fix changes what is read, each with what 2.4.5 reads there. Compare by identity
	// (`===`) and return a name, so that a difference prints which instance was read instead.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let receiveIsOptional = draw.receiveKind != .required
		let statements = [
			"let node0 = \(prefix)Root()",
			"let node1 = node0\(draw.rootScreenWrapper.step(to: "screen"))",
			"let node2 = node1\(draw.screenLeafWrapper.step(to: "leaf"))",
			receiveIsOptional ? "guard let read = node2.\(draw.receiveLabel) else { return \"nil\" }" : "let read = node2.\(draw.receiveLabel)",
			draw.rootServiceOnlyIfAvailable ? "guard let provided = node0.service else { return \"other\" }" : "let provided = node0.service",
			"return (read as AnyObject) === provided ? \"node0.service\" : \"other\"",
		]
		return [ProbePath(
			name: "Root screen leaf \(draw.receiveLabel)",
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: "node0.service",
		)]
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

/// The judge of a graph of `GraphFuzzerTemplateDraw`, built from the shared oracles alone. The tool generates each module
/// as Bazel does (`.moduleInfo`); the shared compile check (`verifyModulesCompile`) compiles each module with its
/// generated code, with `-package-name`, `ExistentialAny` enabled and the verifier's warning filter, so that generated
/// code that does not compile, or draws a warning its fixture does not, fails the graph; and the shared value comparator
/// (`DifferentialValueOracle.compare(graphs:)`) runs every probe of every graph that compiled in one batch, each a pair of
/// the probe and the `String` the draw says it reads, so that a batch costs one compile of each module and one link.
// TEMPLATE: Nothing to fill below, beyond the rename.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerTemplateOracle {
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
	static func isAccepted(_ draw: GraphFuzzerTemplateDraw.Draw) async throws -> Bool {
		try await isAccepted(Graph(name: "template seed \(draw.seed)", modules: GraphFuzzerTemplateDraw.modules(of: draw), integration: draw.integration, probePaths: []))
	}

	/// Whether the tool accepts `graph`, without compiling anything: for a draw copied from the template that builds its
	/// own `Graph`s.
	static func isAccepted(_ graph: Graph) async throws -> Bool {
		try await generation(of: graph).isAccepted
	}

	/// The first line of the error the tool refuses `graph` with, or `nil` where it accepts it, without compiling anything.
	static func rejection(of graph: Graph) async throws -> String? {
		switch try await generation(of: graph) {
		case let .rejected(causeLine):
			causeLine
		case .accepted:
			nil
		}
	}

	/// One graph to judge: its name, its modules, and its probes with what each reads.
	struct Graph {
		let name: String
		let modules: [ModuleFixture]
		var integration: MultiModuleIntegration = .moduleInfo
		let probePaths: [GraphFuzzerTemplateDraw.ProbePath]
		/// Whether the oracle judges the roots as the draw writes them. A draw of a library’s actor sets it: under a root on the
		/// main actor, some of its generated code doesn’t compile (“task or actor isolated value cannot be sent”).
		var keepsRootIsolation = false

		/// The modules as the oracle judges them: every second graph has its roots on the main actor
		/// (`GraphFuzzerMainActorRoot`), unless `keepsRootIsolation` is set. Which graphs do follows from their names, which carry their seeds, so a seed judged
		/// alone is judged as it is in its batch.
		var judgedModules: [ModuleFixture] {
			guard !keepsRootIsolation, name.utf8.reduce(0, { $0 + Int($1) }).isMultiple(of: 2) else { return modules }
			return modules.map { $0.editingSwiftFiles(GraphFuzzerMainActorRoot.puttingRootsOnMainActor(in:)) }
		}
	}

	/// Judges each of `draws`' graphs, in the order of `draws`, by the probes `probePaths` gives. Where compile
	/// verification is disabled, a graph the tool accepts is `.valuesNotJudged`.
	/// - Parameters:
	///   - probePaths: The probes of a draw, by default the draw's own; the check that the value comparison can fail
	///     passes probes that expect what no graph reads.
	///   - editingGeneratedCode: An edit of each generated file before anything compiles it, by default none; the checks
	///     that the compile can fail pass one that breaks the code or adds a warning.
	static func outcomes(
		of draws: [GraphFuzzerTemplateDraw.Draw],
		probePaths: (GraphFuzzerTemplateDraw.Draw) -> [GraphFuzzerTemplateDraw.ProbePath] = GraphFuzzerTemplateDraw.probePaths(of:),
		editingGeneratedCode: @escaping @Sendable (String) -> String = { $0 },
	) async throws -> [Outcome] {
		try await outcomes(of: draws.map { Graph(name: "template seed \($0.seed)", modules: GraphFuzzerTemplateDraw.modules(of: $0), integration: $0.integration, probePaths: probePaths($0)) }, editingGeneratedCode: editingGeneratedCode)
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
				accepted.append((index, modules.map { $0.withModuleWideTypesNamed(for: index) }))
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

		/// The module with `graph` in the name of each type its generated code declares once for the module, such as the
		/// ones that hold what a mock's loops configure, so that a batch of graphs can share the module.
		func withModuleWideTypesNamed(for graph: Int) -> GeneratedModule {
			let declaration = /^(?:nonisolated )?(?:final class|class|struct|enum|protocol|actor) (__safeDI_\w+)/.anchorsMatchLineEndings()
			let names = Set(generatedFiles.values.flatMap { $0.matches(of: declaration).map { String($0.output.1) } }).sorted()
			guard !names.isEmpty else { return self }
			return GeneratedModule(
				name: name,
				packageName: packageName,
				dependencies: dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: generatedFiles.mapValues { code in
					code.replacing(/__safeDI_\w+/) { names.contains(String($0.output)) ? "\($0.output)_g\(graph)" : String($0.output) }
				},
			)
		}

		/// The module for the value comparator, its files' names starting with `prefix`.
		func valueModule(prefix: String) -> DifferentialValueModule {
			DifferentialValueModule(
				name: name,
				packageName: packageName,
				dependencyModuleNames: dependencies,
				fixtureFiles: Dictionary(fixtureFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
				generatedFiles: Dictionary(generatedFiles.map { (prefix + $0.key, $0.value) }, uniquingKeysWith: { first, _ in first }),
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
		let modules = graph.judgedModules
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The batched compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: graph.integration, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		// A module may import what its dependencies depend on, as the build systems let it, listed or not.
		var modulesBeneath = [String: [String]]()
		for module in modules {
			let beneath = module.dependencies + module.dependencies.flatMap { modulesBeneath[$0, default: []] }
			modulesBeneath[module.name] = modules.map(\.name).filter(beneath.contains)
		}
		return try .accepted(modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return GeneratedModule(
				name: module.name,
				packageName: module.packageName,
				dependencies: modulesBeneath[module.name, default: []],
				fixtureFiles: fixtureFiles,
				generatedFiles: (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode),
			)
		})
	}

	/// Compiles `batch`, graphs of one layout, with the shared compile check (`verifyModulesCompile`): each module of every
	/// graph in one compile, with `-package-name`, `ExistentialAny` and the verifier's warning filter. A warning is its
	/// graph's by the prefix of its file's name. When the batch does not compile, each half of it is compiled instead,
	/// down to one graph, so that a failure is its own graph's.
	/// - Returns: Each graph's outcome by its index: `nil` for one that compiled without a warning in its generated code.
	private static func compileOutcomes(of batch: [(index: Int, modules: [GeneratedModule])]) async throws -> [(Int, Outcome?)] {
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let directory = TestTemporaryDirectory.root.appendingPathComponent("template-draw-\(UUID().uuidString)")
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
				let warnings = compilation.modules.lazy.compactMap { module in
					module.generatedCodeWarnings.first(where: { $0.contains("/" + prefix) || $0.hasPrefix(prefix) }).map { "\(module.moduleName): " + causeLine(of: $0) }
				}
				if let warning = warnings.first {
					return (graph.index, .generatedCodeDrawsWarning(causeLine: warning))
				} else {
					return (graph.index, nil)
				}
			}
		}
		guard batch.count > 1 else {
			// Fixture source that does not compile on its own is the draw's error, not the generator's, unless it calls the
			// mock the tool generates, which it never compiles without.
			guard case let .inputsFailedOnTheirOwn(result) = failure.failure, !(result.stderr + result.stdout).contains("has no member 'mock'") else {
				return [(batch[0].index, .generatedCodeDoesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout))))]
			}
			throw GraphFuzzerInfrastructureError(description: "The fixture of graph \(batch[0].index) does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
		}
		let middle = batch.count / 2
		return try await compileOutcomes(of: Array(batch[..<middle])) + compileOutcomes(of: Array(batch[middle...]))
	}

	/// The outcome of one graph's comparison, whose pairs are `probePaths`' probes beside what the draw says each reads.
	private static func outcome(of result: Result<DifferentialValueComparison, DifferentialValueOracleError>, probePaths: [GraphFuzzerTemplateDraw.ProbePath]) throws -> Outcome {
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

/// An optional part of the template, for a production shape whose answer the Manual settles alone, without a mock: each
/// receiver holds the object of its label's nearest declaration above it ("`@Received`" in the Manual). It walks the
/// graph from `Root()` along every path that goes round each cycle at most `lapLimit` times, and for each received
/// property held by value names, by identity, the instance of the nearest type above on that path that instantiates the
/// label. A draw that uses it passes these probes as its `probePaths`.
// TEMPLATE: Optional. Use it when the expected read of every receiver follows from the nearest-declaration rule alone.
enum GraphFuzzerNearestDeclarationProbes {
	/// One property of a type of the graph.
	struct Property: Equatable {
		enum Kind: Equatable {
			case instantiated
			case received
		}

		/// How the property holds the type it names: by value, or through an `Instantiator` a probe calls.
		enum Form: Equatable {
			case value
			case instantiator
		}

		let label: String
		let type: String
		let kind: Kind
		let form: Form
	}

	/// The graph has more paths within `lapLimit` than `maximumProbeCount`: the probes would not judge every receiver.
	struct TooManyPathsError: Error, CustomStringConvertible {
		let probeCount: Int
		let maximumProbeCount: Int

		var description: String {
			"\(probeCount) probes past the limit of \(maximumProbeCount): lower `lapLimit` or raise `maximumProbeCount`"
		}
	}

	/// The probes of the graph whose types hold `propertiesByType`, from `root`: one for each received property held by
	/// value, on every path that visits no type more than `lapLimit + 1` times, shortest paths first.
	/// - Throws: `TooManyPathsError` when there are more than `maximumProbeCount`, so that no receiver is left unjudged.
	static func probePaths(root: String, propertiesByType: [String: [Property]], lapLimit: Int = 2, maximumProbeCount: Int = 200) throws -> [GraphFuzzerTemplateDraw.ProbePath] {
		var probes = [(length: Int, probe: GraphFuzzerTemplateDraw.ProbePath)]()
		func visit(_ types: [String], _ steps: [Property]) throws {
			let type = types[types.count - 1]
			for read in propertiesByType[type] ?? [] where read.kind == .received && read.form == .value {
				let holders = types.indices.dropLast().filter { index in
					(propertiesByType[types[index]] ?? []).contains { $0.kind == .instantiated && $0.form == .value && $0.label == read.label && $0.type == read.type }
				}
				guard let nearest = holders.last else { continue }
				var statements = ["let node0 = \(root)()"]
				for (index, step) in steps.enumerated() {
					statements.append("let node\(index + 1) = node\(index).\(step.label)" + (step.form == .instantiator ? ".instantiate()" : ""))
				}
				statements.append("let read = node\(steps.count).\(read.label)")
				statements.append("return " + holders.reversed().map { "read === node\($0).\(read.label) ? \"node\($0).\(read.label)\" : " }.joined() + "\"other\"")
				probes.append((steps.count, GraphFuzzerTemplateDraw.ProbePath(
					name: ([root] + steps.map(\.label) + [read.label]).joined(separator: " "),
					expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
					expected: "node\(nearest).\(read.label)",
				)))
				guard probes.count <= maximumProbeCount else {
					throw TooManyPathsError(probeCount: probes.count, maximumProbeCount: maximumProbeCount)
				}
			}
			for step in propertiesByType[type] ?? [] where propertiesByType[step.type] != nil && types.count(where: { $0 == step.type }) <= lapLimit {
				try visit(types + [step.type], steps + [step])
			}
		}
		try visit([root], [])
		return probes.indices.sorted { (probes[$0].length, $0) < (probes[$1].length, $1) }.map { probes[$0].probe }
	}
}
