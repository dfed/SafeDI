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
/// `Root` (app) builds `Service` (feature) as `service`, by value or only if available (`Service?`), and `Screen` (app) by
/// value or through an `Instantiator`; `Screen` builds `Leaf` in one of seven wrappers (`Wrapper`: by value, plain,
/// `Sendable` and erased instantiators, a `Sendable` erased instantiator, and the two lazy wrappers), and `Leaf` receives
/// `service` in one of three kinds (`ReceiveKind`: required, required of the optional form, only if available), under its
/// own label or renamed (`fulfilledByDependencyNamed: "service"`, `currentService`), and, renamed and only if available,
/// now and then erased to `(any Servicing)?`. `Leaf` lives in the feature module in most graphs and in the app module in
/// the rest, so a graph reads across the module boundary or within one module. `Service` and `Leaf` are `Sendable`, which
/// the `Sendable` wrappers need, and every type's name starts with `S<seed>_` (`typePrefix`), so that the comparator compiles many
/// seeds' graphs into one batch.
///
/// Cells not drawn, each with its reason: a required receive of `Service?` where `Root` builds `Service` by value, which
/// the tool rejects as not instantiated, as 2.4.5 does; `Optional<Service>` and other spellings of one type than the
/// declaration's, which the tool rejects ("Did you mean `service: Service?`?"); an erased receive under its own label or
/// not only if available, which the macro rejects.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is its own
/// (`GraphFuzzerTemplateOracle`): what each `Leaf` reads follows from the draw alone, as 2.4.5 reads it: the `service`
/// `Root` built.
// TEMPLATE: Describe your shape here, what each probe reads by the draw in the terms of 2.4.5's output, and each cell of
// your shape matrix (`test-design.md`) the draw leaves out, with the rejection that rules it out.
enum GraphFuzzerTemplateDraw {
	// TEMPLATE: A mask no other draw uses (`grep -rn randomSeedMask Tests/SafeDIToolTestSupport`), such as the draw's
	// name in ASCII.
	static let randomSeedMask: UInt64 = 0x54656D706C617465

	/// How `Root` holds `Screen`.
	enum Form: CaseIterable, Equatable {
		case value
		case instantiator
	}

	/// How `Screen` holds `Leaf`.
	// TEMPLATE: Draw every wrapper the fixed code meets, not only the one the defect was found in.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case erasedInstantiator
		case sendableErasedInstantiator
		case lazy
		case sendableLazy

		/// The property's label in `Screen`.
		var label: String {
			switch self {
			case .value:
				"leaf"
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				"leafBuilder"
			case .lazy, .sendableLazy:
				"lazyLeaf"
			}
		}

		/// The property's attribute in `Screen`: an erased instantiator names the type it builds.
		func attribute(prefix: String) -> String {
			switch self {
			case .erasedInstantiator, .sendableErasedInstantiator:
				"@Instantiated(fulfilledByType: \"\(prefix)Leaf\")"
			case .value, .instantiator, .sendableInstantiator, .lazy, .sendableLazy:
				"@Instantiated"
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

		/// The step a probe takes from the holder to the built instance.
		var step: String {
			switch self {
			case .value:
				".\(label)"
			case .instantiator, .sendableInstantiator, .erasedInstantiator, .sendableErasedInstantiator:
				".\(label).instantiate()"
			case .lazy, .sendableLazy:
				".\(label).instance"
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
		let rootScreenForm: Form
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
		return Draw(
			seed: seed,
			rootServiceOnlyIfAvailable: rootServiceOnlyIfAvailable,
			rootScreenForm: random.percentChance(50) ? .instantiator : .value,
			screenLeafWrapper: random.element(of: Wrapper.allCases),
			receiveKind: receiveKind,
			receiveRenamed: receiveRenamed,
			receiveErased: receiveRenamed && receiveKind == .onlyIfAvailable && random.percentChance(50),
			leafInFeatureModule: random.percentChance(75),
			rootDeclaresServiceFirst: random.percentChance(50),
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
		let screenMember = Member(attribute: "@Instantiated", label: draw.rootScreenForm == .value ? "screen" : "screenBuilder", type: draw.rootScreenForm == .value ? "\(prefix)Screen" : "Instantiator<\(prefix)Screen>")
		app += declaration(of: "Root", prefix: prefix, members: draw.rootDeclaresServiceFirst ? [serviceMember, screenMember] : [screenMember, serviceMember], macro: "@Instantiable(isRoot: true)")
		app += "\n" + declaration(of: "Screen", prefix: prefix, members: [Member(attribute: draw.screenLeafWrapper.attribute(prefix: prefix), label: draw.screenLeafWrapper.label, type: draw.screenLeafWrapper.spelling(of: "\(prefix)Leaf"))])
		return [
			ModuleFixture(name: "Feature", packageName: "featurepkg", swiftFileContentByFilePath: ["Feature.swift": feature]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": app], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: each binds the instances on its path from `Root` as `n<index>`, and names the
	/// instance above that the read is, by identity.
	// TEMPLATE: One probe per place your fix changes what is read, each with what 2.4.5 reads there. Compare by identity
	// (`===`) and return a name, so that a difference prints which instance was read instead.
	static func probePaths(of draw: Draw) -> [ProbePath] {
		let prefix = draw.typePrefix
		let receiveIsOptional = draw.receiveKind != .required
		let statements = [
			"let n0 = \(prefix)Root()",
			"let n1 = n0" + (draw.rootScreenForm == .value ? ".screen" : ".screenBuilder.instantiate()"),
			"let n2 = n1\(draw.screenLeafWrapper.step)",
			receiveIsOptional ? "guard let read = n2.\(draw.receiveLabel) else { return \"nil\" }" : "let read = n2.\(draw.receiveLabel)",
			draw.rootServiceOnlyIfAvailable ? "guard let provided = n0.service else { return \"other\" }" : "let provided = n0.service",
			"if (read as AnyObject) === provided { return \"n0.service\" }",
			"return \"other\"",
		]
		return [ProbePath(
			name: "Root screen leaf \(draw.receiveLabel)",
			expression: "{ () -> String in " + statements.joined(separator: "; ") + " }()",
			expected: "n0.service",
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

		/// Whether the oracle compared what the graph builds with the draw.
		var isJudged: Bool {
			switch self {
			case .passed, .readsOtherValues:
				true
			case .valuesNotJudged, .rejected, .generatedCodeDoesNotCompile, .generatedCodeDrawsWarning, .probesDoNotRun:
				false
			}
		}
	}

	/// Whether the tool accepts `draw`'s graph, without compiling anything.
	static func isAccepted(_ draw: GraphFuzzerTemplateDraw.Draw) async throws -> Bool {
		try await generation(of: draw, compiles: false).isAccepted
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
		let generations = try await GraphFuzzerOracle.valuesInOrder(of: draws, concurrent: ProcessInfo.processInfo.activeProcessorCount) { draw in
			try await generation(of: draw, editingGeneratedCode: editingGeneratedCode)
		}
		var graphs = [DifferentialValueGraph]()
		var probePathsOfGraphs = [[GraphFuzzerTemplateDraw.ProbePath]]()
		for (draw, generation) in zip(draws, generations) {
			guard case let .compiled(path) = generation else { continue }
			let drawProbePaths = probePaths(draw)
			graphs.append(DifferentialValueGraph(
				name: "template seed \(draw.seed)",
				path: path,
				probePairs: drawProbePaths.map { DifferentialValueProbePair(name: $0.name, featureExpression: $0.expression, knownRightExpression: "\"\($0.expected)\"") },
			))
			probePathsOfGraphs.append(drawProbePaths)
		}
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let comparisons = try await DifferentialValueOracle.compare(graphs: graphs, filesToDelete: &filesToDelete)
		var judgedOutcomes = zip(comparisons ?? [], probePathsOfGraphs).makeIterator()
		return try generations.map { generation in
			switch generation {
			case let .rejected(causeLine):
				return .rejected(causeLine: causeLine)
			case let .doesNotCompile(causeLine):
				return .generatedCodeDoesNotCompile(causeLine: causeLine)
			case let .drawsWarning(causeLine):
				return .generatedCodeDrawsWarning(causeLine: causeLine)
			case .acceptedNotCompiled:
				return .valuesNotJudged
			case .compiled:
				// The comparator returns no comparison where compile verification is off.
				guard let judged = judgedOutcomes.next() else { return .valuesNotJudged }
				return try outcome(of: judged.0.result, probePaths: judged.1)
			}
		}
	}

	/// What the tool and the compile made of one graph: the error the tool reported, the first error or warning of the
	/// compile, or the paths of the modules and the code generated for them.
	private enum Generation: Sendable {
		case rejected(causeLine: String)
		case doesNotCompile(causeLine: String)
		case drawsWarning(causeLine: String)
		/// The tool accepts the graph, and nothing compiled it: compile verification is off, or the caller asked only
		/// whether the tool accepts it.
		case acceptedNotCompiled
		case compiled(DifferentialValuePath)

		var isAccepted: Bool {
			switch self {
			case .rejected:
				false
			case .doesNotCompile, .drawsWarning, .acceptedNotCompiled, .compiled:
				true
			}
		}
	}

	private static func generation(of draw: GraphFuzzerTemplateDraw.Draw, editingGeneratedCode: (String) -> String = { $0 }, compiles: Bool = true) async throws -> Generation {
		let modules = GraphFuzzerTemplateDraw.modules(of: draw)
		var filesToDelete = [URL]()
		defer { deleting(filesToDelete) }
		let output: MultiModuleTestOutput
		do {
			// The shared compile check below compiles the generated code as the tool's own would, and the edit of the checks
			// that it can fail applies before it.
			output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		} catch let error as SafeDIToolMultiModuleTestError {
			return .rejected(causeLine: causeLine(of: error.description))
		}
		guard compiles else { return .acceptedNotCompiled }
		var sources = [ModuleCompileSources]()
		var valueModules = [DifferentialValueModule]()
		for module in modules {
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			let fileNames = try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path).filter { $0.hasSuffix(".swift") }.sorted()
			let generatedFiles = (output.modules[module.name]?.generatedFiles ?? [:]).mapValues(editingGeneratedCode)
			sources.append(ModuleCompileSources(
				moduleName: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				inputSwiftFiles: fileNames.map { sourceDirectory.appendingPathComponent($0) },
				generatedFiles: generatedFiles,
				activeCompilationConditions: [],
				mockConditionalCompilation: nil,
			))
			var fixtureFiles = [String: String]()
			for fileName in fileNames {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			valueModules.append(DifferentialValueModule(name: module.name, packageName: module.packageName, dependencyModuleNames: module.dependencies, fixtureFiles: fixtureFiles, generatedFiles: generatedFiles))
		}
		guard let compilation = try await verifyModulesCompile(sources, recordsIssues: false, passedCheckCache: nil, filesToDelete: &filesToDelete) else {
			return .acceptedNotCompiled
		}
		if let failure = compilation.failure {
			// Fixture source that does not compile on its own is the draw's error, not the generator's.
			if case let .inputsFailedOnTheirOwn(result) = failure.failure {
				throw GraphFuzzerInfrastructureError(description: "Seed \(draw.seed)'s fixture does not compile on its own: " + firstErrorLine(of: result.stderr + result.stdout))
			}
			return .doesNotCompile(causeLine: "\(failure.moduleName): " + causeLine(of: firstErrorLine(of: failure.result.stderr + failure.result.stdout)))
		}
		if let warned = compilation.modules.first(where: { !$0.generatedCodeWarnings.isEmpty }) {
			return .drawsWarning(causeLine: "\(warned.moduleName): " + causeLine(of: warned.generatedCodeWarnings[0]))
		}
		return .compiled(DifferentialValuePath(modules: valueModules))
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
		String(details.prefix { $0 != "\n" }).replacingOccurrences(of: #"\S*/([^/\s]+\.swift)"#, with: "$1", options: .regularExpression)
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
