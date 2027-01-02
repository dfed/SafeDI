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

// MARK: - Paths

/// One module of a path the differential value comparator builds: the module's fixture, the code SafeDI generated
/// for it, and how the compiler names it, as `ModuleCompileSources` describes a module the verifier compiles, with
/// the fixture given as file contents rather than files.
struct DifferentialValueModule {
	/// - Parameters:
	///   - name: The module's name, which the probes import.
	///   - dependencyModuleNames: The names of the path's modules this one imports, each listed before it in the path.
	///   - fixtureFiles: The fixture's files by name. `import SafeDI` is prepended to each, as the verifier does.
	///   - generatedFiles: The files SafeDI generated for the module, by name.
	///   - mockConditionalCompilation: The condition the module's generated mocks are wrapped in, which the compile
	///     defines so the mocks compile too. `DEBUG` is always defined.
	///   - swiftLanguageMode: The `-swift-version` the module compiles in; the probes compile in Swift 6.
	init(
		name: String,
		packageName: String? = nil,
		dependencyModuleNames: [String] = [],
		fixtureFiles: [String: String],
		generatedFiles: [String: String] = [:],
		activeCompilationConditions: [String] = [],
		mockConditionalCompilation: String? = nil,
		swiftLanguageMode: String = "6",
	) {
		self.name = name
		self.packageName = packageName
		self.dependencyModuleNames = dependencyModuleNames
		self.fixtureFiles = fixtureFiles
		self.generatedFiles = generatedFiles
		self.activeCompilationConditions = activeCompilationConditions
		self.mockConditionalCompilation = mockConditionalCompilation
		self.swiftLanguageMode = swiftLanguageMode
	}

	var name: String
	var packageName: String?
	var dependencyModuleNames: [String]
	var fixtureFiles: [String: String]
	var generatedFiles: [String: String]
	var activeCompilationConditions: [String]
	var mockConditionalCompilation: String?
	var swiftLanguageMode: String

	/// Everything about the module but its files: the modules of graphs whose paths have one layout compile as one.
	struct Layout: Hashable {
		let name: String
		let packageName: String?
		let dependencyModuleNames: [String]
		let activeCompilationConditions: [String]
		let mockConditionalCompilation: String?
		let swiftLanguageMode: String
	}

	var layout: Layout {
		Layout(
			name: name,
			packageName: packageName,
			dependencyModuleNames: dependencyModuleNames,
			activeCompilationConditions: activeCompilationConditions,
			mockConditionalCompilation: mockConditionalCompilation,
			swiftLanguageMode: swiftLanguageMode,
		)
	}
}

/// One way of building a graph: its modules in dependency order, each with its fixture and generated code. A
/// feature's path and the known-right path are each compiled into an executable of their own, so their modules may
/// share names, and a path split across modules compares against the same graph in one module.
///
/// The comparator sees only stored properties, a type's own and its superclasses'. A fixture it can judge stores
/// every dependency and every default-valued parameter a type takes, and an extension's `instantiate(…)` passes each
/// of its parameters to the type it returns, which stores them; each of its classes stores a creation stamp, so that
/// the comparator sees an instance a lazily instantiated wrapper's closure captures, built before the wrapper
/// (`DifferentialValueCreationStamp`). `GraphFuzzerGenerator.fixture(forSeed:storingEveryParameter:)` gives the
/// fuzzer's graphs that shape. A stored closure that takes and
/// returns nothing is described by the sample closure it is or calls; any other as `(Function)`, whatever it does, so
/// that two of those always agree: a fixture that needs one judged stores what the closure determines, such as what it
/// returns. A set, or a dictionary whose
/// keys or values hold class instances, is compared by kind and count only: a fixture that needs its elements judged
/// stores them in an array.
struct DifferentialValuePath {
	init(modules: [DifferentialValueModule], runtimeSource: DifferentialValueRuntimeSource? = nil) {
		self.modules = modules
		self.runtimeSource = runtimeSource
	}

	/// A path of one module, named as the standalone verifier names the module it compiles.
	init(
		fixtureFiles: [String: String],
		generatedFiles: [String: String] = [:],
		activeCompilationConditions: [String] = [],
		mockConditionalCompilation: String? = nil,
		swiftLanguageMode: String = "6",
	) {
		self.init(modules: [
			DifferentialValueModule(
				name: standaloneVerificationModuleName,
				fixtureFiles: fixtureFiles,
				generatedFiles: generatedFiles,
				activeCompilationConditions: activeCompilationConditions,
				mockConditionalCompilation: mockConditionalCompilation,
				swiftLanguageMode: swiftLanguageMode,
			),
		])
	}

	let modules: [DifferentialValueModule]

	/// The SafeDI release whose runtime and macros the path compiles against, or `nil` for this checkout's.
	let runtimeSource: DifferentialValueRuntimeSource?

	/// The names of the path's modules `module` depends on, directly or through another, in the path's order: the
	/// modules a compile of it searches, since a module's compiled interface names the modules it imports.
	func moduleNames(dependedOnBy module: DifferentialValueModule) -> [String] {
		var names = Set<String>()
		var pending = module.dependencyModuleNames
		while let name = pending.popLast() {
			guard names.insert(name).inserted else { continue }
			pending += modules.first { $0.name == name }?.dependencyModuleNames ?? []
		}
		return modules.map(\.name).filter(names.contains)
	}
}

/// The contract a fixture follows so that the comparator sees whether the generated code built a lazily instantiated
/// wrapper's instance up front, by capturing an instance built before the wrapper or by reading the wrapper early: a
/// fixture declares one counter per path (`counterDeclaration(named:)`), in a module every stamped type's module
/// imports, and each class it declares stores a stamp drawn from it (`property(counterNamed:)`), a stored property
/// labeled `label` of type `Int`. The describer never prints the stamp. When it reads a wrapper's instance last, it
/// marks the instance `(built before the probe's value)` if the instance is a class instance stamped before the
/// probe's value that the value does not hold through stored properties, wherever the description first showed it.
/// A stored property's initial value is set when the initializer begins, after its arguments are built, so generated
/// code stamps the probe's value after everything it builds for it, and everything the describer builds, calling an
/// instantiator or reading an instance, is stamped after the value. An instance the value holds is built up front
/// by design, as a mock builds one the mocked type takes by value, and two paths differ on it by identity. Where the
/// probe's value is stamped, a `LazilyInstantiated` wrapper's line does not say `already instantiated`, since the
/// probe's own instantiator calls can read the instance before the wrapper is met; the instance's mark says it
/// instead, so one early build is one mark.
///
/// What the stamps leave unseen: the dependencies of a lazily built instance, and the class instances a lazily built
/// value that is not a class holds, are not judged, because a mock builds the dependencies its tree receives up
/// front by design and hands them to lazily built instances (`let x = X(); LazilyInstantiated { B(x: x) }`), so
/// judging them would mark correct paths; an instance built early inside an instantiator the probe calls is stamped
/// after the probe's value and passes; and a probe whose value is not a stamped class, such as a struct, gets no
/// stamp marks, and its wrappers say `already instantiated` as an unstamped fixture's do. A fixture without stamps is
/// described as before. `GraphFuzzerGenerator.fixture(forSeed:storingEveryParameter: true)` stamps every class of
/// the graph.
enum DifferentialValueCreationStamp {
	/// The label of the stored property that holds a type's stamp.
	static let label = "differentialValueCreationStamp"

	/// The stored property each stamped class declares, drawing its stamp from the counter `counterName` declares.
	static func property(counterNamed counterName: String) -> String {
		"let \(label) = \(counterName).next()"
	}

	/// The label of the stored property that gives a structure an identity.
	static let identityLabel = "differentialValueIdentity"

	/// The stored property that gives a structure an identity, and with it a stamp: an object of the class `typeName`. Two
	/// structures of one type and equal contents read alike without it, so that one built anew passes for one handed on.
	static func identityProperty(ofTypeNamed typeName: String) -> String {
		"let \(identityLabel) = \(typeName)()"
	}

	/// The class of the objects `identityProperty(ofTypeNamed:)` stores, which draw their stamps from the counter `counterName`
	/// declares.
	static func identityDeclaration(ofTypeNamed typeName: String, counterNamed counterName: String) -> String {
		"""
		public final class \(typeName): Sendable {
			public init() {}

			\(property(counterNamed: counterName))
		}
		"""
	}

	/// The counter a fixture declares once, which every stamped class of a path draws from.
	static func counterDeclaration(named counterName: String) -> String {
		"""
		public enum \(counterName) {
			nonisolated(unsafe) private static var lastStamp = 0

			public static func next() -> Int {
				lastStamp += 1
				return lastStamp
			}
		}
		"""
	}
}

/// A Swift expression the comparator evaluates in each path, such as `Root()` or `Feature.mock()`, whose value it
/// describes under `name`. The expression is compiled in a module that `@testable import`s every module of the
/// path, so it may name internal declarations, such as a generated `mock()`.
struct DifferentialValueProbe: Equatable {
	/// A probe named by its expression.
	init(_ expression: String) {
		self.init(name: expression, expression: expression)
	}

	/// - Parameter knownRightExpression: The expression the known-right path evaluates instead, where the two paths
	///   take the same value through different declarations, such as a public mock's parameter and an internal mock's
	///   override; `nil` when both evaluate `expression`.
	/// - Parameter followedLabels: The labels that lead from the probe's value to what the probe is about, such as the place
	///   it overrides. Paths that leave them at different labels are told apart, however alike the last calls above them
	///   are (`DifferentialValueLimits`).
	init(name: String, expression: String, knownRightExpression: String? = nil, followedLabels: [String] = []) {
		self.name = name
		self.expression = expression
		self.knownRightExpression = knownRightExpression
		self.followedLabels = followedLabels
	}

	let name: String
	let expression: String
	let knownRightExpression: String?
	let followedLabels: [String]

	/// The expression the path in `role` evaluates.
	func expression(in role: DifferentialValuePathRole?) -> String {
		switch role {
		case .knownRight:
			knownRightExpression ?? expression
		case .feature, nil:
			expression
		}
	}
}

/// A value of `type` the describer calls an instantiator with when `type` is the instantiator's `ForwardedProperties`:
/// `expression`, a Swift expression evaluated in the probe executable each time the describer calls such an
/// instantiator, so that each call takes a value of its own. The expression wraps each class instance it builds in
/// `differentialValueSample(_:)`, which the describer then describes as `<4> T (sample)`, without what it holds: a
/// sample's contents are the harness's, not the generated code's, and a builder a sample holds is never called.
struct DifferentialValueSample: Equatable {
	let type: String
	let expression: String
}

/// Two Swift expressions that build one value in one path, by two ways the path holds side by side, such as a type's
/// generated `mock()` and the production build of the same tree: the feature's expression and the known-right one,
/// described under one name, `name`. The two must build disjoint objects, so that no `(seen in probe …)` mark crosses
/// them.
///
/// Where the two read lazily instantiated values at other times before they are described, as a mock with overrides and a
/// production build whose builders share one reading do, `ignoresWhetherInstancesWereRead` leaves out of the comparison
/// whether a wrapper’s instance was read already. Which instance it is, and the order in which the instances are created,
/// are compared all the same. So is whether it was built before the probe's value, which only an object can say: where the
/// expressions build a tuple, an instance that one of them builds too early shows in the order alone.
struct DifferentialValueProbePair: Equatable {
	init(name: String, featureExpression: String, knownRightExpression: String, ignoresWhetherInstancesWereRead: Bool = false) {
		self.name = name
		self.featureExpression = featureExpression
		self.knownRightExpression = knownRightExpression
		self.ignoresWhetherInstancesWereRead = ignoresWhetherInstancesWereRead
	}

	let name: String
	let featureExpression: String
	let knownRightExpression: String
	let ignoresWhetherInstancesWereRead: Bool
}

/// The instances whose creation order a graph's comparison judges, where it judges only what the mocked type's own
/// subtree builds: the instances the known-right path's description reaches from the probe's value without passing a
/// property that its class does not build, as `labelsNotBuiltByTypeName` names them. A received property and a rename
/// hold an instance built outside the class, before the mocked type in production, and an instance read last is a
/// wrapper's, so neither is reached through them; one reached again through a property its holder builds is.
/// Two orders a mock may keep while 2.4.9's engine does not exist yet (`.claude/rules/fuzzer-value-oracles.md`). It can
/// also leave out the instances of named types wherever they are, and judge every other instance.
struct DifferentialValueCreationOrderScope: Equatable {
	init(labelsNotBuiltByTypeName: [String: Set<String>]?, typeNamesLeftOut: Set<String> = [], holeFills: DifferentialValueHoleFills? = nil) {
		self.labelsNotBuiltByTypeName = labelsNotBuiltByTypeName
		self.typeNamesLeftOut = typeNamesLeftOut
		self.holeFills = holeFills
	}

	/// The labels of each class's received and renamed properties, by the class's type name as the describer prints it,
	/// whose instances the order leaves out with everything beneath them; `nil` to judge every instance.
	let labelsNotBuiltByTypeName: [String: Set<String>]?
	/// The type names, as the describer prints them, whose instances, with what they build, the order leaves out wherever
	/// they are: in the comparison of mocks laid out from node records with the tree's, the instance of a
	/// `LazilyInstantiated` that a cycle of builders reads, which with what it builds may be created at its first read, as
	/// production does, instead of at the builder call, as the tree's mock does; every other pair keeps its order
	/// (numbered difference 49).
	let typeNamesLeftOut: Set<String>
	/// The values that fill a hole, whose instances, with what they build, the order leaves out (`DifferentialValueHoleFills`),
	/// or `nil` for a graph without holes.
	let holeFills: DifferentialValueHoleFills?
}

/// Where a graph's holes are filled, for the creation order: an instance is a hole's fill where its type is declared in a
/// module that the module declaring the nearest typed instance above it does not see. Generated code builds a fill once
/// every value its builder is handed exists, after siblings production builds later: a seam's body builds the fill itself
/// after its later siblings (A4), and a public mock builds the child whose subtree reaches the fill after its other
/// children (A3), as 2.4.4 does. Both mirror production after the deletion (debt rows A3 and A4 of
/// board/match-the-tree-debt.md); until then the order leaves out the instances that move with the fill.
struct DifferentialValueHoleFills: Equatable {
	/// The module that declares each type, by its name as the describer prints it.
	let moduleByTypeName: [String: String]
	/// The modules each module sees: itself and every module it imports, directly or not.
	let modulesSeenByModule: [String: Set<String>]
	/// The public mock types, whose child on the path to a fill moves with the fill, with everything beneath it; `nil` where
	/// only the fill moves, as in a seam's body.
	let holderTypeNames: Set<String>?

	/// The module that declares the type the describer prints as `typeName`, read by its innermost name for a nested type.
	func module(declaring typeName: String) -> String? {
		moduleByTypeName[typeName] ?? typeName.split(separator: ".").last.flatMap { moduleByTypeName[String($0)] }
	}
}

/// One graph of a batch: its two paths, the probes that describe what each builds, and the differences between them
/// that the comparison exempts. A batch compiles the graphs whose paths have one layout into one executable per path,
/// so their declarations must not clash, as the graph fuzzer's per-seed type-name prefixes keep them apart; their
/// files may share names. A module that every graph of the batch holds alike, with the same files, is compiled once,
/// so the graphs share its declarations and the instances its static properties hold, as they would share an
/// instance from a module outside the path.
///
/// A graph of probe pairs (`init(name:path:probePairs:exemptions:)`) holds both ways in one path: its batch compiles
/// that path once and links one executable, which describes each pair's two expressions one after the other, and each
/// feature expression is compared with its known-right expression as two paths' probes are. Paired graphs batch only
/// with paired graphs.
struct DifferentialValueGraph {
	init(
		name: String,
		feature: DifferentialValuePath,
		knownRight: DifferentialValuePath,
		probes: [DifferentialValueProbe],
		samples: [DifferentialValueSample] = [],
		exemptions: [DifferentialValueDifference] = [],
		judgesRetention: Bool = false,
		creationOrderScope: DifferentialValueCreationOrderScope? = nil,
		keepsDescriptions: Bool = true,
	) {
		self.name = name
		self.feature = feature
		self.knownRight = knownRight
		self.probes = probes
		knownRightProbes = nil
		probesIgnoringWhetherInstancesWereRead = []
		self.samples = samples
		self.exemptions = exemptions
		self.judgesRetention = judgesRetention
		self.creationOrderScope = creationOrderScope
		self.keepsDescriptions = keepsDescriptions
	}

	/// A graph whose one path builds each pair's two expressions.
	init(
		name: String,
		path: DifferentialValuePath,
		probePairs: [DifferentialValueProbePair],
		samples: [DifferentialValueSample] = [],
		exemptions: [DifferentialValueDifference] = [],
		creationOrderScope: DifferentialValueCreationOrderScope? = nil,
	) {
		self.name = name
		feature = path
		knownRight = path
		probes = probePairs.map { DifferentialValueProbe(name: $0.name, expression: $0.featureExpression) }
		knownRightProbes = probePairs.map { DifferentialValueProbe(name: $0.name, expression: $0.knownRightExpression) }
		probesIgnoringWhetherInstancesWereRead = Set(probePairs.filter(\.ignoresWhetherInstancesWereRead).map(\.name))
		self.samples = samples
		self.exemptions = exemptions
		judgesRetention = false
		self.creationOrderScope = creationOrderScope
		keepsDescriptions = true
	}

	let name: String
	let feature: DifferentialValuePath
	let knownRight: DifferentialValuePath
	/// The feature path's probes, which a graph of two paths describes in the known-right path too.
	let probes: [DifferentialValueProbe]
	/// The known-right expression of each of `probes`, in a graph of probe pairs, or `nil` in a graph of two paths.
	let knownRightProbes: [DifferentialValueProbe]?
	/// The names of the probes that don’t compare whether an instance was read already
	/// (`DifferentialValueProbePair.ignoresWhetherInstancesWereRead`).
	let probesIgnoringWhetherInstancesWereRead: Set<String>
	/// The sample values each path's describer calls an instantiator with forwarded properties with.
	let samples: [DifferentialValueSample]
	let exemptions: [DifferentialValueDifference]
	/// Whether each probe's describer also judges what each wrapper the probe's value holds keeps alive once the value is
	/// released (`DifferentialValueRetentionDifference`).
	let judgesRetention: Bool
	/// The instances whose creation order each probe's comparison judges, or `nil` for every instance it paired.
	let creationOrderScope: DifferentialValueCreationOrderScope?
	/// Whether the comparison keeps both paths' descriptions, which take over a gigabyte each for the longest graphs. A
	/// caller that reads only what differs leaves them out, and both read as empty.
	let keepsDescriptions: Bool

	/// Whether the graph holds probe pairs in one path.
	var isPaired: Bool {
		knownRightProbes != nil
	}
}

/// How far the comparator lets each probe run.
struct DifferentialValueLimits: Equatable {
	/// - Parameters:
	///   - probeTimeLimitInSeconds: How long a probe may run before the probe executable is stopped, which fails the
	///     path's description: far longer than any batched fuzzer graph's probe takes.
	///   - traversalsPerProbe: How many wrappers a probe traverses at most, so that a description cannot grow
	///     exponentially with the builders each type holds: about eleven times what the busiest probe of the fuzzer's
	///     corpora traversed when it was set, 908, which keeps a probe that runs away cheap in a batch of hundreds of
	///     graphs. A seed whose probes need more is compared on its own with `isolatedFuzzerGraph`. A probe that spends
	///     them on either path fails its graph's comparison, unless an exemption accepts each node where it did.
	///   - traversalContextLength: When set, a wrapper is traversed only the first time a probe meets it, by its owner
	///     type and property and by the stored properties that lead to it from the call before, beneath the same last calls,
	///     this many of them. It bounds a probe of a small graph whose loops of builders re-enter one another, whose paths
	///     otherwise multiply with each lap, by the number of such contexts, at the price of not judging a place that differs
	///     from an earlier one only further up. A probe that names `followedLabels` also tells apart where
	///     a path leaves them, which multiplies its contexts by the number of labels.
	///   - countsInstancesNotMet: Whether two probes also differ where they count other numbers of the stamped instances built between the first
	///     and the last it met that it did not meet (`DifferentialValueCreationStamp`): what a builder builds and throws
	///     away, which no line shows.
	init(probeTimeLimitInSeconds: Int = 60, traversalsPerProbe: Int = 10_000, traversalContextLength: Int? = nil, countsInstancesNotMet: Bool = false) {
		self.probeTimeLimitInSeconds = probeTimeLimitInSeconds
		self.traversalsPerProbe = traversalsPerProbe
		self.traversalContextLength = traversalContextLength
		self.countsInstancesNotMet = countsInstancesNotMet
	}

	/// The limits of a fuzzer seed whose value graphs are compared on their own
	/// (`GraphFuzzerOracle.valueComparisons(of:isolatingValueGraphsOf:)`), for the seeds listed by name because their
	/// probes traverse more wrappers than the default allows (a seed isolated because its value-oracle fixture is known
	/// not to compile gets them too, and never runs a probe): seed 391 of the seam corpus, whose `S391_Root0()` traverses
	/// 130,726 through a chain of hole draws that re-enter one another, and runs for up to 23 seconds on a ten-core Mac.
	/// 200,000 is the smallest round budget above it with half again as many to spare, and 300 seconds keeps the time
	/// limit far above the probe. Every other graph keeps the default, so that a probe that runs away there still stops
	/// at 10,000 traversals and the batch stays fast; the seed takes two to three minutes to fuzz on its own.
	static let isolatedFuzzerGraph = DifferentialValueLimits(probeTimeLimitInSeconds: 300, traversalsPerProbe: 200_000)

	/// The limits of a graph compared on its own whose loops of builders re-enter one another in so many orders that
	/// describing each meeting of a builder spends even `isolatedFuzzerGraph`'s traversals, after minutes and gigabytes:
	/// each builder is called once beneath the same last calls. A round of a loop is told from the rounds before by those
	/// calls, so a value that is wrong from a later round on still differs, and an instance built and thrown away is
	/// counted. Which builder object a type holds is not compared, as everywhere (`Documentation/Manual.md`, instantiators
	/// received from above).
	static let loopsOfBuildersFuzzerGraph = DifferentialValueLimits(probeTimeLimitInSeconds: 300, traversalsPerProbe: 200_000, traversalContextLength: 5, countsInstancesNotMet: true)

	let probeTimeLimitInSeconds: Int
	let traversalsPerProbe: Int
	let traversalContextLength: Int?
	let countsInstancesNotMet: Bool

	/// These limits with `traversalContextLength`.
	func tellingContextsApart(byCalls traversalContextLength: Int?) -> Self {
		Self(
			probeTimeLimitInSeconds: probeTimeLimitInSeconds,
			traversalsPerProbe: traversalsPerProbe,
			traversalContextLength: traversalContextLength,
			countsInstancesNotMet: countsInstancesNotMet,
		)
	}
}

// MARK: - Results

/// A node at which a probe's two descriptions differ: the probe, the path of labels from the probe's value to the
/// node, and the node's line in each description, or `(absent)` where a description has no such node. A `(seen)`
/// line names where the instance it refers to was first seen. What lies beneath a node that differs is part of
/// that difference and is not compared: the contents of a second instance where one was shared, for example. An
/// exemption is a difference equal to this one: the comparator matches it by content, never by text that appears in
/// its message.
struct DifferentialValueDifference: Equatable, CustomStringConvertible {
	let probe: String
	/// The labels that lead to the line in the known-right path’s description, whose identities they name, or in the
	/// feature path’s where the known-right path lacks the line.
	let path: [String]
	let feature: String
	let knownRight: String

	/// What stands for the line that one of the two paths lacks.
	static let absent = "(absent)"
	/// The path of the one difference that a probe has where its objects are created in another order.
	static let creationOrderPath = ["creation order"]
	/// The path of the difference that a probe has where its two values are built with more or fewer objects that it doesn’t
	/// meet.
	static let instancesNotMetPath = ["instances not met"]

	/// Whether this is a second sight of an object that differs where both paths first meet it, one of `differences`: both
	/// say that the same object stands here as there, which is as it should be wherever the first sight is.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func repeatsFirstSight(amongst differences: [Self]) -> Bool {
		// An object’s first sight is named from the root alone: wrappers’ instances are numbered apart on the two paths.
		guard feature == knownRight, let firstPath = feature.firstMatch(of: #/ \(seen, first at (<1> .+)\)$/#)?.output.1 else { return false }
		return differences.contains { $0.probe == probe && $0.path.joined(separator: " > ") == firstPath }
	}

	var description: String {
		"probe `\(probe)` at \(path.joined(separator: " > ")):\n  feature:     \(feature)\n  known right: \(knownRight)"
	}
}

/// What a graph that judges retention (`DifferentialValueGraph.judgesRetention`) prints for each experiment, and how the
/// comparator reads it.
enum DifferentialValueRetention {
	/// What each experiment's line starts with: `retained holding <path>: <Type> (2); …`, or `…: nothing`. Types are
	/// separated by semicolons, since a generic type's name holds commas.
	static let linePrefix = "retained holding "

	/// The name of the experiment that holds no wrapper.
	static let holdingNothing = "nothing"

	/// What the comparator found of one probe's retention experiments.
	struct Judgment: Equatable {
		/// Each type of which the feature path keeps more instances alive than the known-right path, in an experiment both
		/// paths ran.
		var differences = [DifferentialValueRetentionDifference]()
		/// The experiments holding a wrapper that both paths ran: the probe's retention is judged only when there is one.
		var pairedWrapperExperimentCount = 0
		/// The names of those experiments, the labels on the way to the wrapper each held, in the feature path's order.
		var pairedWrapperExperimentNames = [String]()
		/// The experiments only one path ran, which judge nothing.
		var unpairedExperimentCount = 0
	}

	/// The experiments of a probe's description, in order, each with the instances it keeps alive per type.
	static func experiments(in lines: [Substring]) -> [(name: String, kept: [String: Int])] {
		var experiments = [(name: String, kept: [String: Int])]()
		for line in lines {
			let rest = line.dropFirst(linePrefix.count)
			guard let separator = rest.range(of: ": ") else { continue }
			var counts = [String: Int]()
			for entry in rest[separator.upperBound...].components(separatedBy: "; ") where entry.hasSuffix(")") {
				guard let open = entry.range(of: " (", options: .backwards), let count = Int(entry[open.upperBound...].dropLast()) else { continue }
				counts[String(entry[..<open.lowerBound])] = count
			}
			experiments.append((String(rest[..<separator.lowerBound]), counts))
		}
		return experiments
	}

	/// For each experiment both descriptions hold, each type of which the feature path keeps more instances alive than the
	/// known-right path, in the order of the feature path's experiments and then of the types' names; with how many
	/// experiments holding a wrapper both paths ran, and how many only one ran.
	static func judgment(probe: String, feature: [Substring], knownRight: [Substring]) -> Judgment {
		let featureExperiments = experiments(in: feature)
		let knownRightExperiments = experiments(in: knownRight)
		let featureNames = Set(featureExperiments.map(\.name))
		var knownRightCounts = [String: [String: Int]]()
		for experiment in knownRightExperiments {
			knownRightCounts[experiment.name] = experiment.kept
		}
		var judgment = Judgment()
		judgment.unpairedExperimentCount = knownRightExperiments.filter { !featureNames.contains($0.name) }.count
		for (experiment, kept) in featureExperiments {
			guard let knownRightKept = knownRightCounts[experiment] else {
				judgment.unpairedExperimentCount += 1
				continue
			}
			if experiment != holdingNothing {
				judgment.pairedWrapperExperimentCount += 1
				judgment.pairedWrapperExperimentNames.append(experiment)
			}
			for (typeName, count) in kept.sorted(by: { $0.key < $1.key }) where count > knownRightKept[typeName, default: 0] {
				judgment.differences.append(DifferentialValueRetentionDifference(probe: probe, holding: experiment, typeName: typeName, featureCount: count, knownRightCount: knownRightKept[typeName, default: 0]))
			}
		}
		return judgment
	}
}

/// A type of which a probe's value, built by the feature path, keeps more instances alive than the known-right path's
/// once the value is released while something holds `holding` – `nothing`, or the wrapper the labels name, with what one
/// call of it builds: the feature retains what the known-right path frees.
struct DifferentialValueRetentionDifference: Equatable, CustomStringConvertible {
	let probe: String
	let holding: String
	let typeName: String
	let featureCount: Int
	let knownRightCount: Int

	/// The type, what is held and both counts are written in one run of text after the probe's name, so that a known
	/// issue's signature can name them all.
	var description: String {
		"probe `\(probe)` keeps \(typeName) alive holding \(holding) once the probe's value is released: \(featureCount) on the feature path, \(knownRightCount) on the known-right path"
	}
}

/// The order in which two paths create the objects of one probe, by the identities of the feature path.
struct DifferentialValueCreationOrders {
	/// The feature path’s objects.
	let feature: [String]
	/// The known-right path’s objects that pair with one of the feature path.
	let knownRight: [String]
	/// Those of `knownRight` that a lazily instantiated wrapper makes.
	var lazyInstances = Set<String>()

	/// The feature path’s objects that the known-right path has no partner of.
	var objectsOnlyOfFeature: Set<String> {
		Set(feature).subtracting(knownRight)
	}

	/// Whether the feature path creates `object` after just those paired objects that the known-right path creates it after,
	/// without a look at `objectsLeftOut`.
	func createsAsOnKnownRight(_ object: String, leavingOut objectsLeftOut: Set<String> = []) -> Bool {
		func objectsBefore(in order: [String]) -> Set<String>? {
			order.firstIndex(of: object).map { Set(order[..<$0]).intersection(knownRight).subtracting(objectsLeftOut) }
		}
		return objectsBefore(in: knownRight) != nil && objectsBefore(in: feature) == objectsBefore(in: knownRight)
	}
}

/// What the comparator found: each path's canonical description, and every difference between them that the
/// comparison does not exempt, probe by probe. The paths agree when there is none.
struct DifferentialValueComparison {
	init(featureDescription: String, knownRightDescription: String, differences: [DifferentialValueDifference], differsOnlyInLaterLazyInstances: Bool = false, differencesBeyondLaterLazyInstances: [DifferentialValueDifference] = [], retentionJudgments: [(probe: String, judgment: DifferentialValueRetention.Judgment)] = [], unopenedBuilderTypes: [String] = [], creationOrders: [DifferentialValueCreationOrders] = []) {
		self.featureDescription = featureDescription
		self.knownRightDescription = knownRightDescription
		self.differences = differences
		self.differsOnlyInLaterLazyInstances = differsOnlyInLaterLazyInstances
		self.differencesBeyondLaterLazyInstances = differencesBeyondLaterLazyInstances
		self.retentionJudgments = retentionJudgments
		self.unopenedBuilderTypes = unopenedBuilderTypes
		self.creationOrders = creationOrders
	}

	let featureDescription: String
	let knownRightDescription: String
	let differences: [DifferentialValueDifference]
	/// Whether every probe that differs differs only in its creation order, and there only in instances of lazily
	/// instantiated wrappers that the feature path creates later (`ProbeComparison.differsOnlyInLaterLazyInstances`).
	/// `differences` still names each such order.
	let differsOnlyInLaterLazyInstances: Bool
	/// `differences`, without each creation order in which the feature path only creates instances of lazily instantiated
	/// wrappers later, and with what `differences` leaves out beside samples of different places: that the objects are
	/// created in another order once two such samples count as a pair, and each value that only one path hands a builder.
	/// Whoever accepts one of `differences` reads these (`GraphFuzzerReleaseRule`).
	let differencesBeyondLaterLazyInstances: [DifferentialValueDifference]
	/// For a graph that judges retention, what the comparator found of each probe's retention experiments, by probe name,
	/// in the order of the probes.
	let retentionJudgments: [(probe: String, judgment: DifferentialValueRetention.Judgment)]
	/// The type of each builder the describer met and did not call, on the path that has more of them, because nothing
	/// gives it the values they take (`DescribedLine.unopenedBuilderMarker`): what each builds is not compared, though the two
	/// paths’ lines agree.
	let unopenedBuilderTypes: [String]
	/// The order in which the objects of each probe that differs are created.
	let creationOrders: [DifferentialValueCreationOrders]

	/// Whether either path’s description stops before the end of what the builders were handed. Only a comparison that keeps
	/// the descriptions tells.
	var spendsHandedArgumentTraversals: Bool {
		[featureDescription, knownRightDescription].contains { $0.contains(DescribedLine.spentHandedArgumentTraversals) }
	}

	/// For a graph that judges retention, each type the feature path keeps alive more of than the known-right path.
	var retentionDifferences: [DifferentialValueRetentionDifference] {
		retentionJudgments.flatMap(\.judgment.differences)
	}

	/// The probes whose retention the comparator judged: those with an experiment holding a wrapper that both paths ran.
	var retentionJudgedProbes: [String] {
		retentionJudgments.filter { $0.judgment.pairedWrapperExperimentCount > 0 }.map(\.probe)
	}

	/// The labels of the wrappers held by retention experiments both paths ran, over every probe: the last label on each
	/// experiment's way to the wrapper it held.
	var retentionPairedWrapperLabels: Set<String> {
		Set(retentionJudgments.flatMap(\.judgment.pairedWrapperExperimentNames).compactMap { $0.split(separator: ".").last.map(String.init) })
	}

	/// How many retention experiments only one path ran, over every probe.
	var unpairedRetentionExperimentCount: Int {
		retentionJudgments.reduce(0) { $0 + $1.judgment.unpairedExperimentCount }
	}

	/// The differences that are not among `exemptions`: an exemption removes exactly the differences equal to it,
	/// with everything beneath its node, and every other difference remains.
	func differences(exempting exemptions: [DifferentialValueDifference]) -> [DifferentialValueDifference] {
		differences.filter { !exemptions.contains($0) }
	}

	/// Both descriptions, for a message that shows the whole of what each path built.
	var report: String {
		"Feature path:\n\(featureDescription)Known-right path:\n\(knownRightDescription)"
	}
}

/// What the comparator found for one graph of a batch: the comparison of its probes, or why one of its paths could
/// not be described on its own.
struct DifferentialValueGraphComparison {
	let name: String
	let result: Result<DifferentialValueComparison, DifferentialValueOracleError>
}

/// Which of a comparison's paths something belongs to.
enum DifferentialValuePathRole: String, Equatable {
	case feature
	case knownRight

	/// How a message names the path.
	var name: String {
		switch self {
		case .feature:
			"feature"
		case .knownRight:
			"known-right"
		}
	}
}

/// Why the comparator could not describe or compare a path: the SafeDI runtime or a module of the path does not
/// compile, the probes do not compile, the probes did not run to completion, such as a probe that trapped or ran past
/// the time limit, or a probe spent its traversals at a node no exemption accepts, beneath which nothing is compared.
struct DifferentialValueOracleError: Error, CustomStringConvertible {
	enum Stage: Equatable {
		case locatingBuildArtifacts
		case compilingRuntime
		case compilingModule(String)
		case compilingProbes
		case runningProbes
	}

	/// The path the error belongs to, or `nil` for one that belongs to no path: locating the build artifacts or
	/// compiling the runtime, which every path shares, describing a path on its own, or a probe that spent its
	/// traversals at the same node on both paths.
	let path: DifferentialValuePathRole?
	let stage: Stage
	let description: String
	/// Whether a probe spent its traversals, so that the graph may compare under a larger
	/// `DifferentialValueLimits` on its own.
	var spentTraversals = false
}

// MARK: - Oracle

/// Compares what two paths build for one graph by value: each path is compiled, with the SafeDI runtime, into an
/// executable that evaluates each probe and prints a canonical description of its value, and the two descriptions
/// are compared node by node.
///
/// The description shows a value's stored properties in declaration order, a superclass's first, each by its label
/// and: for a class instance, an identity numbered by first visit within its probe (`<2> A`, then `<2> A (seen)`),
/// so two references to one instance print the same number and a second instance a new one, with `(seen in probe
/// …)` on an instance an earlier probe of the same graph held; `nil` for an optional without a value, and the value
/// of one with a value; the type and children of a struct, tuple, collection, or enum; and a leaf's dynamic type and
/// its `String(reflecting:)` (`String "default"`). Some values are described otherwise, so that every run describes
/// them alike: an `AnyHashable` as the value it wraps, `Data` by its bytes, and a pointer or `ObjectIdentifier` as
/// `(address)`. A type is named without a leading qualifier that names one of the path's modules, and without the
/// `(extension in App):` the runtime writes before a type declared in an extension in one of them, and a private,
/// fileprivate, or local type with `(private)` where the runtime prints an address, so a graph split across modules
/// compares against the same graph in one module. The elements of a set or dictionary that hold no class instance
/// are described in the order of their own descriptions.
///
/// Stated limits: a closure that neither is nor calls a sample closure is described as `(Function)`, so such closures
/// compare only as present or `nil`; a set, or a
/// dictionary whose keys or values hold class instances, is described as `(not compared: set of 3 class instances)`,
/// compared by kind and count only, since which of several alike instances is described first would follow hash
/// order; an instance an earlier probe held is identified by that probe alone, so two such instances agree; another
/// leaf whose debug description holds an address or a hash-ordered collection is not canonical; an
/// instantiator with forwarded properties of which the graph registers no sample and `DifferentialValueSampleWriter`
/// can write none is not traversed, a sample is shown without what it holds, and two samples of a structure or
/// enumeration case that holds nothing are alike; a wrapper that limits with a `traversalContextLength`
/// met beneath the same calls before is not traversed; how often an instance was built, and in what order, is not seen,
/// so an instance built and discarded is invisible, as is a reordering; when an instance was built is judged only for a
/// lazily built class instance itself, against the probe's value, as `DifferentialValueCreationStamp` states with what
/// that leaves unseen; and in a fixture without creation stamps, an instance a `LazilyInstantiated` or
/// `SendableLazilyInstantiated` closure captures, built before the wrapper, and a `SendableLazilyInstantiated` instance
/// read before the describer met the
/// wrapper pass too, unless something else holds that instance, which its identity then shows.
///
/// SafeDI's instantiators are classes that take no identity of their own: whether two receivers hold one instantiator or
/// two that build the same thing is not compared, since `Documentation/Manual.md` promises only that each `instantiate()`
/// builds the same thing, so each meeting of one is described, and called, alike, and never says `(seen)`. What it builds
/// keeps its identity. An instantiator, erased or not, with no forwarded properties is called twice, and each instance it returns described beneath it (`instantiate()`, `instantiate()
/// again`), so a builder that hands out one instance, or that captures one built outside it, differs from one that
/// builds anew on each call; beneath a second call each instantiator is called once. One with forwarded properties is
/// called so with a sample value of them, a fresh one each call (`instantiate(sample)`, `instantiate(sample) again`): the
/// one the graph registers (`DifferentialValueSample`), or else one `DifferentialValueSampleWriter` writes from the
/// path’s own declarations. The describer shows a sample’s class instances, and the strings and numbers it holds, as
/// `<4> T (sample)` without what they hold, and `(seen)` where it meets one again, so that what each receiver beneath the
/// call is handed, its own call’s sample, another call’s or an earlier round’s, is compared. A `LazilyInstantiated` or `SendableLazilyInstantiated` is SafeDI's storage, whose value is its instance,
/// created once at first read, so it is compared by its instance: it takes no identity of its own, and never says
/// `(seen)`, but every meeting of it takes a number of its own and reads its instance after the rest of the probe's
/// value (`<4>.instance: <8> C`, then `<6>.instance: <8> C (seen)` where another meeting finds that instance again),
/// under the calls on the path where the wrapper was met. So a wrapper shared by two holders and two wrappers around
/// one instance describe alike, and two wrappers around two instances where the other path shares one differ at the
/// second instance. A wrapper's state is the one its first meeting in the probe found. Where the probe's value stores a creation stamp,
/// an instance read last that was built before that value, and that the value does not hold, says so (`<4>.instance:
/// <8> C (built before the probe's value)`), so that one early read, or one instance a closure captures, is one
/// difference at that line, whichever wrapper kind built it. Otherwise a `LazilyInstantiated` whose instance was
/// read before the describer met it says so (`(already instantiated, instance read last)`), and a
/// `SendableLazilyInstantiated` keeps its state in a `Mutex`, which `Mirror` cannot see into. A wrapper whose owner
/// type and property are on the path twice already is not traversed
/// (`(not called: …)`), so a cycle, through instantiators or lazily instantiated wrappers, is unrolled once and its
/// cycle-closing builder called. Each probe traverses at most `DifferentialValueLimits.traversalsPerProbe` wrappers,
/// past which a wrapper is reported as not traversed, so a description cannot grow exponentially with the builders
/// each type holds; and a probe that runs past `DifferentialValueLimits.probeTimeLimitInSeconds` stops the probe
/// executable, which fails its path's description and, in a batch, its graph alone.
///
/// Two descriptions are compared node by node, children by label, with each identity one path numbers paired with
/// the identity the other path numbers at the same node: every node whose line differs is a difference, and what
/// lies beneath it is not compared, so a difference that adds or removes an instance renumbers nothing after it. Two
/// lines that differ only in when an instance was built, by `already instantiated` or `(built before the probe's value)`,
/// still pair, and what lies beneath them, the instance a wrapper refers to, and every later reference to either are
/// compared as usual, so an exemption of the line accepts the early build alone. A node at which a probe spent its
/// traversals, on either path, has nothing beneath it to compare, so it fails its graph's comparison with a
/// `DifferentialValueOracleError`, unless an exemption equal to the difference there accepts it: the node's two
/// lines, which agree when both paths spent their traversals there. One beneath a difference is part of that
/// difference.
///
/// Nothing is compiled when `compileVerificationIsEnabled` is `false`: `compare` and `describe` then return `nil`.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum DifferentialValueOracle {
	/// Describes `probes` in each path and compares the descriptions, exempting `exemptions`.
	/// - Returns: The comparison, or `nil` when compile verification is disabled.
	static func compare(
		feature: DifferentialValuePath,
		knownRight: DifferentialValuePath,
		probes: [DifferentialValueProbe],
		samples: [DifferentialValueSample] = [],
		exempting exemptions: [DifferentialValueDifference] = [],
		limits: DifferentialValueLimits = DifferentialValueLimits(),
		filesToDelete: inout [URL],
	) async throws -> DifferentialValueComparison? {
		guard compileVerificationIsEnabled else { return nil }
		let graph = DifferentialValueGraph(name: "", feature: feature, knownRight: knownRight, probes: probes, samples: samples, exemptions: exemptions)
		return try await results(of: [graph], limits: limits, memo: .current, filesToDelete: &filesToDelete)[0].get()
	}

	/// Compares each of `graphs`, exempting its exemptions, compiling the graphs whose paths have one layout into one
	/// executable per path, so that a batch costs one compile and link of each path beside its graphs' own code, and a
	/// graph added to a batch costs a fraction of comparing it on its own. Graphs whose generated code declares one type of
	/// a module's are in batches of their own, since they can't compile together. Each graph's probes are described as on their
	/// own: numbering and every `(seen …)` mark start afresh at each graph. When a batch does not compile or run, each
	/// of its graphs is compared on its own, so that a failure is its graph's, at the cost of comparing each alone; a
	/// graph whose probe spent its traversals fails alone, without the batch being compared again.
	/// - Parameter memo: Where what each executable printed is read from and kept, by default the one the environment
	///   names. A test that counts the executables a comparison compiles passes `nil`.
	/// - Returns: Each graph's comparison, in the order of `graphs`, or `nil` when compile verification is disabled.
	static func compare(
		graphs: [DifferentialValueGraph],
		limits: DifferentialValueLimits = DifferentialValueLimits(),
		memo: DifferentialValueOutputMemo? = .current,
		filesToDelete: inout [URL],
	) async throws -> [DifferentialValueGraphComparison]? {
		guard compileVerificationIsEnabled else { return nil }
		// The batches are compared side by side, since each is compiled and run by processes of its own, of which
		// `ProcessSlots` runs one per core. What they return is read in the order of the batches, so the comparisons, and
		// which batch's error is thrown when several fail, are those of comparing one batch after another.
		let batches = batchesByLayout(of: graphs)
		var batchWork = await withTaskGroup(of: (batchIndex: Int, work: FileLeavingWork<[Result<DifferentialValueComparison, DifferentialValueOracleError>]>).self) { group in
			for (batchIndex, batch) in batches.enumerated() {
				let batchGraphs = batch.map { graphs[$0] }
				group.addTask {
					await (batchIndex, collectingFilesToDelete { try await results(of: batchGraphs, limits: limits, memo: memo, filesToDelete: &$0) })
				}
			}
			var batchWork = [(batchIndex: Int, work: FileLeavingWork<[Result<DifferentialValueComparison, DifferentialValueOracleError>]>)]()
			for await finished in group {
				batchWork.append(finished)
			}
			return batchWork
		}
		batchWork.sort { $0.batchIndex < $1.batchIndex }
		for (_, work) in batchWork {
			filesToDelete.append(contentsOf: work.filesToDelete)
		}
		var comparisons = [(index: Int, comparison: DifferentialValueGraphComparison)]()
		for (batchIndex, work) in batchWork {
			let batch = batches[batchIndex]
			let batchResults = try work.result.get()
			for (index, result) in zip(batch, batchResults) {
				comparisons.append((index, DifferentialValueGraphComparison(name: graphs[index].name, result: result)))
			}
		}
		return comparisons.sorted { $0.index < $1.index }.map(\.comparison)
	}

	/// Describes `probes` in `path`, for a test that pins what one path builds.
	///
	/// The count of the instances not met is left out where `limits` don't judge it: it says nothing of a value, and two paths
	/// that build equal values may differ in it.
	/// - Returns: The description, or `nil` when compile verification is disabled.
	/// - Parameter samples: The sample values the describer calls an instantiator with forwarded properties with.
	static func describe(
		_ path: DifferentialValuePath,
		probes: [DifferentialValueProbe],
		samples: [DifferentialValueSample] = [],
		limits: DifferentialValueLimits = DifferentialValueLimits(),
		filesToDelete: inout [URL],
	) async throws -> String? {
		guard compileVerificationIsEnabled else { return nil }
		let description = try await describe(path, role: nil, probeGroups: [ProbeGroup(probes: probes, samples: samples, path: path)], limits: limits, memo: .current, filesToDelete: &filesToDelete)
		guard !limits.countsInstancesNotMet else { return description }
		return description.split(separator: "\n", omittingEmptySubsequences: false)
			.filter { !$0.hasPrefix(DescribedProbe.instancesNotMetPrefix) }
			.joined(separator: "\n")
	}

	// MARK: Private

	/// One graph's probes, and the sample values its describer calls an instantiator with forwarded properties with.
	private struct ProbeGroup {
		init(probes: [DifferentialValueProbe], samples: [DifferentialValueSample], path: DifferentialValuePath, judgesRetention: Bool = false) {
			self.probes = probes
			self.samples = samples
			writtenSamples = DifferentialValueSampleWriter(path: path).forwardedPropertiesSamples
			self.judgesRetention = judgesRetention
		}

		let probes: [DifferentialValueProbe]
		let samples: [DifferentialValueSample]
		/// The samples written from the path's own declarations, for the types `samples` holds none of.
		let writtenSamples: [DifferentialValueSample]
		/// Whether each probe's describer also runs the retention experiments (`DifferentialValueGraph.judgesRetention`).
		let judgesRetention: Bool
	}

	private struct Runtime {
		/// The directory holding `SafeDI.swiftmodule`, `SafeDI.o`, and the describer's module and object file.
		let directory: URL
		let macrosToolPath: URL
	}

	/// The modules of two graphs' paths, by layout, and whether the graphs hold probe pairs in one path: graphs with
	/// the same compile in one batch.
	private struct GraphLayout: Hashable {
		let feature: [DifferentialValueModule.Layout]
		let knownRight: [DifferentialValueModule.Layout]
		let featureRuntimeSource: DifferentialValueRuntimeSource?
		let knownRightRuntimeSource: DifferentialValueRuntimeSource?
		let isPaired: Bool
	}

	/// The module that holds the describer, which every probe executable imports.
	private static let describerModuleName = "DifferentialValueDescriber"

	/// The SafeDI runtime and the describer, compiled once per process into a directory removed when the process
	/// exits. The SafeDI runtime is compiled from `Sources/SafeDI` because no build layout provides its object file in
	/// one place: SwiftPM's build systems put the module's objects in different places, and the test bundle the graph
	/// fuzzer's CI shards run carries only the `.swiftmodule`.
	private static let runtime = SharedTestWork { try await compileRuntime(source: nil) }

	/// The runtimes of other SafeDI releases, each compiled once per process, into a directory under
	/// `TestTemporaryDirectory.root`, which is removed when the process exits.
	private static let releaseRuntimes = ReleaseRuntimes()

	/// The work that compiles each release's runtime, one per release, so that the graphs of one release share it.
	private actor ReleaseRuntimes {
		func work(for source: DifferentialValueRuntimeSource) -> SharedTestWork<Runtime> {
			if let work = workBySource[source] {
				return work
			} else {
				let work = SharedTestWork { try await DifferentialValueOracle.compileRuntime(source: source) }
				workBySource[source] = work
				return work
			}
		}

		private var workBySource = [DifferentialValueRuntimeSource: SharedTestWork<Runtime>]()
	}

	/// The runtime a path compiles against: this checkout's, or the release's its runtime source names.
	private static func runtime(for source: DifferentialValueRuntimeSource?) async throws -> Runtime {
		if let source {
			try await releaseRuntimes.work(for: source).value
		} else {
			try await runtime.value
		}
	}

	/// The artifacts a compile of generated code uses to build against a path's runtime: the directory holding the
	/// runtime's `SafeDI.swiftmodule`, which the comparator compiles once per process and release, and its macros tool.
	static func runtimeArtifacts(for source: DifferentialValueRuntimeSource?) async throws -> SafeDIBuildArtifacts {
		let runtime = try await runtime(for: source)
		return SafeDIBuildArtifacts(swiftModuleSearchPath: runtime.directory, safeDIMacrosToolPath: runtime.macrosToolPath)
	}

	private static func compileRuntime(source: DifferentialValueRuntimeSource?) async throws -> Runtime {
		let macrosToolPath: URL
		let runtimeDirectory: URL
		if let source {
			macrosToolPath = source.macrosToolPath
			runtimeDirectory = source.runtimeSourcesDirectory
		} else if let artifacts = SafeDIBuildArtifactLocator.locate() {
			macrosToolPath = artifacts.safeDIMacrosToolPath
			runtimeDirectory = checkoutRuntimeSourcesDirectory
		} else {
			throw DifferentialValueOracleError(
				path: nil,
				stage: .locatingBuildArtifacts,
				description: "Could not locate SafeDI build artifacts for the differential value comparator. Build the package before running tests.",
			)
		}
		let directory = TestTemporaryDirectory.root.appendingPathComponent("safedi-differential-runtime-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		if source == nil {
			runtimeDirectoryToRemoveAtExit = directory
			atexit {
				if let directory = runtimeDirectoryToRemoveAtExit {
					try? FileManager.default.removeItem(at: directory)
				}
			}
		}
		let describerFile = directory.appendingPathComponent("\(describerModuleName).swift")
		try describerSource.write(to: describerFile, atomically: true, encoding: .utf8)
		for (moduleName, sources) in [("SafeDI", try runtimeSources(in: runtimeDirectory)), (describerModuleName, [describerFile])] {
			let result = try await compileSwift(
				sources: sources,
				outputDirectory: directory,
				artifacts: SafeDIBuildArtifacts(swiftModuleSearchPath: directory, safeDIMacrosToolPath: macrosToolPath),
				moduleName: moduleName,
				emitsModule: true,
				parsesAsLibrary: true,
			)
			guard result.exitCode == 0 else {
				throw DifferentialValueOracleError(
					path: nil,
					stage: .compilingRuntime,
					description: "The differential value comparator's `\(moduleName)` module does not compile:\n\(result.stderr)",
				)
			}
		}
		return Runtime(directory: directory, macrosToolPath: macrosToolPath)
	}

	/// The directory of this checkout's `SafeDI` target, found from this file's location in the package.
	private static var checkoutRuntimeSourcesDirectory: URL {
		URL(fileURLWithPath: #filePath)
			.deletingLastPathComponent()
			.deletingLastPathComponent()
			.deletingLastPathComponent()
			.appendingPathComponent("Sources")
			.appendingPathComponent("SafeDI")
	}

	/// The Swift files of a `SafeDI` target's directory.
	private static func runtimeSources(in runtimeDirectory: URL) throws -> [URL] {
		try FileManager.default
			.subpathsOfDirectory(atPath: runtimeDirectory.path)
			.filter { $0.hasSuffix(".swift") }
			.sorted()
			.map { runtimeDirectory.appendingPathComponent($0) }
	}

	/// The indices of `graphs`, grouped by the layout of their paths, two graphs whose generated code declares one type
	/// of a module's apart, since their modules can't compile as one (`GraphFuzzerCompileBatches`): each group in the order
	/// of `graphs` and the groups in the order of their first graph.
	private static func batchesByLayout(of graphs: [DifferentialValueGraph]) -> [[Int]] {
		GraphFuzzerCompileBatches.batches(
			ofLayouts: graphs.map { graph in
				GraphLayout(
					feature: graph.feature.modules.map(\.layout),
					knownRight: graph.knownRight.modules.map(\.layout),
					featureRuntimeSource: graph.feature.runtimeSource,
					knownRightRuntimeSource: graph.knownRight.runtimeSource,
					isPaired: graph.isPaired,
				)
			},
			moduleTypeNames: graphs.map { graph in
				GraphFuzzerCompileBatches.moduleTypeNames(in: graph.feature.modules).union(GraphFuzzerCompileBatches.moduleTypeNames(in: graph.knownRight.modules))
			},
		)
	}

	/// What work done beside other work returned or threw, with the files it left to delete.
	private struct FileLeavingWork<Value: Sendable>: Sendable {
		let result: Result<Value, any Error>
		let filesToDelete: [URL]
	}

	/// Runs `work` with a list of its own for the files it leaves, so that work done beside other work hands its files
	/// back even when it throws.
	private static func collectingFilesToDelete<Value: Sendable>(_ work: (inout [URL]) async throws -> Value) async -> FileLeavingWork<Value> {
		var filesToDelete = [URL]()
		do {
			let value = try await work(&filesToDelete)
			return FileLeavingWork(result: .success(value), filesToDelete: filesToDelete)
		} catch {
			return FileLeavingWork(result: .failure(error), filesToDelete: filesToDelete)
		}
	}

	/// Compares `graphs`, whose paths have one layout, in one executable per path – one in all for graphs of probe
	/// pairs – or, when that fails to compile or run, each graph on its own.
	private static func results(
		of graphs: [DifferentialValueGraph],
		limits: DifferentialValueLimits,
		memo: DifferentialValueOutputMemo?,
		filesToDelete: inout [URL],
	) async throws -> [Result<DifferentialValueComparison, DifferentialValueOracleError>] {
		do {
			let featureSections: [DescribedProbeSection]
			let knownRightSections: [DescribedProbeSection]
			if graphs.allSatisfy(\.isPaired) {
				// One path, which describes each pair's feature expression and then its known-right expression. A failure to
				// compile or run it is the feature path's, so that the batch falls back to each graph on its own.
				let probeGroups = graphs.map { graph in
					ProbeGroup(probes: zip(graph.probes, graph.knownRightProbes ?? []).flatMap { [$0, $1] }, samples: graph.samples, path: graph.feature)
				}
				let pairedSections = try await describedSections(of: merging(graphs.map(\.feature)), role: .feature, probeGroups: probeGroups, limits: limits, memo: memo, filesToDelete: &filesToDelete)
				featureSections = pairedSections.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
				knownRightSections = pairedSections.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)
			} else {
				let featureProbeGroups = graphs.map { ProbeGroup(probes: $0.probes, samples: $0.samples, path: $0.feature, judgesRetention: $0.judgesRetention) }
				let knownRightProbeGroups = graphs.map { ProbeGroup(probes: $0.probes, samples: $0.samples, path: $0.knownRight, judgesRetention: $0.judgesRetention) }
				// The two paths share no file, so they are described side by side. The feature path's error is thrown first,
				// as when the known-right path was described only after it.
				let featurePath = merging(graphs.map(\.feature))
				let knownRightPath = merging(graphs.map(\.knownRight))
				async let featureWork = collectingFilesToDelete { try await describedSections(of: featurePath, role: .feature, probeGroups: featureProbeGroups, limits: limits, memo: memo, filesToDelete: &$0) }
				async let knownRightWork = collectingFilesToDelete { try await describedSections(of: knownRightPath, role: .knownRight, probeGroups: knownRightProbeGroups, limits: limits, memo: memo, filesToDelete: &$0) }
				let (describedFeature, describedKnownRight) = await (featureWork, knownRightWork)
				filesToDelete.append(contentsOf: describedFeature.filesToDelete + describedKnownRight.filesToDelete)
				featureSections = try describedFeature.result.get()
				knownRightSections = try describedKnownRight.result.get()
			}
			var start = 0
			var results = [Result<DifferentialValueComparison, DifferentialValueOracleError>]()
			for graph in graphs {
				let range = start..<(start + graph.probes.count)
				start = range.upperBound
				// Each graph's sections are read as trees only while it is compared, since the trees of a batch of graphs with
				// long descriptions take gigabytes. Batches are compared side by side, so a graph whose trees alone are that
				// large also waits until no other such graph is being compared.
				let lineCount = zip(featureSections[range], knownRightSections[range]).reduce(0) { count, sections in
					sections.0.agreesInEveryJudgedLine(with: sections.1, judgingInstancesNotMet: limits.countsInstancesNotMet) ? count : count + sections.0.lines.count + sections.1.lines.count
				}
				let isLongDescription = lineCount > longDescriptionLineCount
				if isLongDescription {
					await longDescriptionSlot.acquire(for: Test.current?.id)
				}
				results.append(result(of: graph, feature: featureSections[range], knownRight: knownRightSections[range], limits: limits))
				if isLongDescription {
					await longDescriptionSlot.release()
				}
			}
			return results
		} catch let error as DifferentialValueOracleError where error.path != nil {
			guard graphs.count > 1 else { return [.failure(error)] }
			var resultsOfEachGraph = [Result<DifferentialValueComparison, DifferentialValueOracleError>]()
			for graph in graphs {
				resultsOfEachGraph += try await results(of: [graph], limits: limits, memo: memo, filesToDelete: &filesToDelete)
			}
			return resultsOfEachGraph
		}
	}

	/// The lines of both descriptions of one graph above which it is compared only while no other such graph is.
	private static let longDescriptionLineCount = 200_000
	/// The one place in which a graph with more lines than `longDescriptionLineCount` is compared.
	private static let longDescriptionSlot = ProcessSlots(count: 1)

	/// Compares one graph. It reads the sections of a probe as trees, which are gone when it returns, only where the two
	/// paths' sections aren't the same text.
	private static func result(
		of graph: DifferentialValueGraph,
		feature featureSections: ArraySlice<DescribedProbeSection>,
		knownRight knownRightSections: ArraySlice<DescribedProbeSection>,
		limits: DifferentialValueLimits,
	) -> Result<DifferentialValueComparison, DifferentialValueOracleError> {
		let probes = zip(featureSections, knownRightSections).map { feature, knownRight in
			let ignoresReads = graph.probesIgnoringWhetherInstancesWereRead.contains(knownRight.name)
			return ComparedProbe(feature: ignoresReads ? feature.withoutWhetherInstancesWereRead : feature, knownRight: ignoresReads ? knownRight.withoutWhetherInstancesWereRead : knownRight, of: graph, judgingInstancesNotMet: limits.countsInstancesNotMet)
		}
		let retentionJudgments = graph.judgesRetention ? probes.map { probe in
			(probe: probe.name, judgment: DifferentialValueRetention.judgment(probe: probe.name, feature: probe.featureRetentionLines, knownRight: probe.knownRightRetentionLines))
		} : []
		let spentTraversals = probes.flatMap(\.spentTraversals).filter { !graph.exemptions.contains($0.difference) }
		if let firstSpentTraversal = spentTraversals.first {
			return .failure(error(spending: firstSpentTraversal, otherSpentTraversalCount: spentTraversals.count - 1, limits: limits))
		} else {
			let differingProbes = probes.filter { !$0.differences.isEmpty }
			return .success(DifferentialValueComparison(
				featureDescription: probes.map(\.featureText).joined(),
				knownRightDescription: probes.map(\.knownRightText).joined(),
				differences: probes.flatMap(\.differences).filter { !graph.exemptions.contains($0) },
				differsOnlyInLaterLazyInstances: !differingProbes.isEmpty && differingProbes.allSatisfy(\.differsOnlyInLaterLazyInstances),
				differencesBeyondLaterLazyInstances: probes.flatMap(\.differencesBeyondLaterLazyInstances).filter { !graph.exemptions.contains($0) },
				retentionJudgments: retentionJudgments,
				unopenedBuilderTypes: probes.flatMap(\.unopenedBuilderTypes),
				creationOrders: probes.compactMap(\.creationOrders),
			))
		}
	}

	/// The paths of graphs with one layout as one path, each graph's files named apart by its place among them, except
	/// in a module every graph holds alike, whose files are compiled once.
	private static func merging(_ paths: [DifferentialValuePath]) -> DifferentialValuePath {
		DifferentialValuePath(modules: paths[0].modules.indices.map { moduleIndex in
			var module = paths[0].modules[moduleIndex]
			let isHeldAlikeByEveryGraph = paths.allSatisfy { path in
				path.modules[moduleIndex].fixtureFiles == module.fixtureFiles && path.modules[moduleIndex].generatedFiles == module.generatedFiles
			}
			guard !isHeldAlikeByEveryGraph else {
				return module
			}
			module.fixtureFiles = [:]
			module.generatedFiles = [:]
			for (graphIndex, path) in paths.enumerated() {
				for (fileName, contents) in path.modules[moduleIndex].fixtureFiles {
					module.fixtureFiles["\(graphIndex)_\(fileName)"] = contents
				}
				for (fileName, contents) in path.modules[moduleIndex].generatedFiles {
					module.generatedFiles["\(graphIndex)_\(fileName)"] = contents
				}
			}
			return module
		}, runtimeSource: paths[0].runtimeSource)
	}

	/// The error of a graph whose probe spent its traversals at a node no exemption accepts, the first in probe order and
	/// then in the order the descriptions print their nodes, beneath which nothing is compared.
	private static func error(
		spending spentTraversal: ProbeComparison.SpentTraversal,
		otherSpentTraversalCount: Int,
		limits: DifferentialValueLimits,
	) -> DifferentialValueOracleError {
		let pathName = switch spentTraversal.path {
		case .feature:
			"The feature path's"
		case .knownRight:
			"The known-right path's"
		case nil:
			"Both paths'"
		}
		let difference = spentTraversal.difference
		let others = otherSpentTraversalCount > 0
			? "\nOther nodes where the graph's probes spent their traversals, each accepted only by an exemption of its own: \(otherSpentTraversalCount)"
			: ""
		return DifferentialValueOracleError(
			path: spentTraversal.path,
			stage: .runningProbes,
			description: "\(pathName) probe `\(difference.probe)` spent its \(limits.traversalsPerProbe) traversals at \(difference.path.joined(separator: " > ")), so nothing beneath it is compared. Raise `DifferentialValueLimits.traversalsPerProbe`, or accept it with an exemption equal to this difference:\n\(difference)\(others)",
			spentTraversals: true,
		)
	}

	/// Describes `path` and splits its description into each probe's section, named as the probe is, failing when the
	/// description does not hold one section per probe.
	private static func describedSections(
		of path: DifferentialValuePath,
		role: DifferentialValuePathRole,
		probeGroups: [ProbeGroup],
		limits: DifferentialValueLimits,
		memo: DifferentialValueOutputMemo?,
		filesToDelete: inout [URL],
	) async throws -> [DescribedProbeSection] {
		let probes = probeGroups.flatMap(\.probes)
		let description = try await describe(path, role: role, probeGroups: probeGroups, limits: limits, memo: memo, filesToDelete: &filesToDelete)
		let sections = DescribedProbe.sections(of: description)
		guard sections.count == probes.count else {
			throw DifferentialValueOracleError(
				path: role,
				stage: .runningProbes,
				description: "The \(role.name) path's probes printed \(sections.count) probe headings for \(probes.count) probes, as when a fixture prints one:\n\(lastLines(of: description))",
			)
		}
		return zip(probes, sections).map { probe, section in
			DescribedProbeSection(name: probe.name, heading: section.heading, lines: section.lines)
		}
	}

	/// Compiles each module of `path` against the runtime, with testing enabled so that the probes can name internal
	/// declarations, then compiles and links the probes into an executable, runs it, and returns what it printed.
	private static func describe(
		_ path: DifferentialValuePath,
		role: DifferentialValuePathRole?,
		probeGroups: [ProbeGroup],
		limits: DifferentialValueLimits,
		memo: DifferentialValueOutputMemo?,
		filesToDelete: inout [URL],
	) async throws -> String {
		let pathName = role.map { "\($0.name) path" } ?? "path"
		let run = try await compileAndRun(
			path,
			pathName: pathName,
			role: role,
			main: probesSource(moduleNames: path.modules.map(\.name), role: role, probeGroups: probeGroups, limits: limits),
			executableModuleName: "DifferentialValueProbes",
			memo: memo,
			filesToDelete: &filesToDelete,
		)
		guard run.exitCode == 0 else {
			// The describer sets an alarm for each probe, so a probe that runs past its time limit ends the process with
			// `SIGALRM`, after the heading of the probe that was running.
			let headingCount = run.stdout.split(separator: "\n").count { $0.hasPrefix("probe ") }
			let runningProbe = probeGroups.flatMap(\.probes).prefix(headingCount).last.map(\.name) ?? ""
			let failure = run.exitCode == SIGALRM
				? "probe `\(runningProbe)` did not finish within its time limit, \(limits.probeTimeLimitInSeconds) s"
				: "probes did not run to completion (exit status \(run.exitCode))"
			throw DifferentialValueOracleError(
				path: role,
				stage: .runningProbes,
				description: "The \(pathName)'s \(failure):\n\(run.stderr.trimmingCharacters(in: .newlines))\nDescribed before it stopped:\n\(lastLines(of: run.stdout))",
			)
		}
		return run.stdout
	}

	/// Compiles each module of `path` as the comparator does, links it with `main`, the body of a `main.swift` that every
	/// module of the path is `@testable import`ed into, runs the program, and returns what it printed, for a test that
	/// judges what generated code does at run time beyond the values it builds, such as which instances are still alive.
	/// - Parameters:
	///   - optimized: Whether to compile the path and the program with `-O`, as a release build does.
	///   - memo: Where what the program printed is read from and kept, by default the one the environment names.
	/// - Returns: What the program printed, or `nil` when compile verification is disabled.
	static func output(
		of path: DifferentialValuePath,
		running main: String,
		optimized: Bool = false,
		memo: DifferentialValueOutputMemo? = .current,
		filesToDelete: inout [URL],
	) async throws -> String? {
		guard compileVerificationIsEnabled else { return nil }
		let imports = (["import SafeDI"] + path.modules.map { "@testable import \($0.name)" }).joined(separator: "\n")
		let run = try await compileAndRun(path, pathName: "path", role: nil, main: imports + "\n\n" + main, executableModuleName: optimized ? "DifferentialValueOptimizedProgram" : "DifferentialValueProgram", optimized: optimized, memo: memo, filesToDelete: &filesToDelete)
		guard run.exitCode == 0 else {
			throw DifferentialValueOracleError(
				path: nil,
				stage: .runningProbes,
				description: "The program did not run to completion (exit status \(run.exitCode)):\n\(run.stderr.trimmingCharacters(in: .newlines))\nPrinted before it stopped:\n\(lastLines(of: run.stdout))",
			)
		}
		return run.stdout
	}

	/// Compiles each module of `path` against the runtime, with testing enabled so that `main` can name internal
	/// declarations, then compiles and links `main` into an executable and runs it.
	private static func compileAndRun(
		_ path: DifferentialValuePath,
		pathName: String,
		role: DifferentialValuePathRole?,
		main: String,
		executableModuleName: String,
		optimized: Bool = false,
		memo: DifferentialValueOutputMemo?,
		filesToDelete: inout [URL],
	) async throws -> SwiftCompileResult {
		// What the program printed in an earlier run, when a memo holds it: then nothing is compiled, the runtime
		// included, and nothing run (`DifferentialValueOutputMemo`).
		var memoKey: String?
		if let memo {
			memoKey = await outputMemoKey(of: path, main: main, executableModuleName: executableModuleName)
			if let memoKey {
				if let output = memo.output(for: memoKey) {
					return SwiftCompileResult(exitCode: 0, stdout: output, stderr: "")
				}
			} else {
				memo.countRunWithoutAKey()
			}
		}
		let runtime = try await runtime(for: path.runtimeSource)
		let directory = TestTemporaryDirectory.root.appendingPathComponent("safedi-differential-\(role?.rawValue ?? "path")-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		filesToDelete.append(directory)

		var moduleDirectoriesByName = [String: URL]()
		var objectFiles = [URL]()
		for module in path.modules {
			let moduleDirectory = directory.appendingPathComponent(module.name)
			try FileManager.default.createDirectory(at: moduleDirectory, withIntermediateDirectories: true)
			var sources = [URL]()
			for (fileName, contents) in module.fixtureFiles.sorted(by: { $0.key < $1.key }) {
				let file = moduleDirectory.appendingPathComponent("fixture_\(fileName.replacingOccurrences(of: "/", with: "_"))")
				try ("import SafeDI\n" + contents).write(to: file, atomically: true, encoding: .utf8)
				sources.append(file)
			}
			for (fileName, contents) in module.generatedFiles.sorted(by: { $0.key < $1.key }) {
				let file = moduleDirectory.appendingPathComponent(fileName.replacingOccurrences(of: "/", with: "_"))
				try ("import SafeDI\n" + contents).write(to: file, atomically: true, encoding: .utf8)
				sources.append(file)
			}
			let result = try await compileSwift(
				sources: sources,
				outputDirectory: moduleDirectory,
				artifacts: SafeDIBuildArtifacts(swiftModuleSearchPath: runtime.directory, safeDIMacrosToolPath: runtime.macrosToolPath),
				activeCompilationConditions: module.activeCompilationConditions + [module.mockConditionalCompilation].compactMap(\.self),
				moduleName: module.name,
				packageName: module.packageName,
				emitsModule: true,
				moduleSearchPaths: path.moduleNames(dependedOnBy: module).compactMap { moduleDirectoriesByName[$0] },
				enablesTesting: true,
				parsesAsLibrary: true,
				swiftLanguageMode: module.swiftLanguageMode,
				optimized: optimized,
			)
			guard result.exitCode == 0 else {
				throw DifferentialValueOracleError(
					path: role,
					stage: .compilingModule(module.name),
					description: "The \(pathName)'s module `\(module.name)` does not compile:\n\(result.stderr)",
				)
			}
			moduleDirectoriesByName[module.name] = moduleDirectory
			objectFiles.append(moduleDirectory.appendingPathComponent("\(module.name).o"))
		}

		let probesFile = directory.appendingPathComponent("main.swift")
		try main.write(to: probesFile, atomically: true, encoding: .utf8)
		let executable = directory.appendingPathComponent("probes")
		var linkArguments = swiftCompilerCommand.arguments + [
			"-o", executable.path,
			"-module-name", executableModuleName,
			"-swift-version", "6",
			"-I", runtime.directory.path,
		] + (optimized ? ["-O"] : [])
		for module in path.modules {
			linkArguments.append(contentsOf: ["-I", moduleDirectoriesByName[module.name]!.path])
		}
		linkArguments.append(probesFile.path)
		linkArguments.append(contentsOf: objectFiles.map(\.path))
		linkArguments.append(runtime.directory.appendingPathComponent("SafeDI.o").path)
		linkArguments.append(runtime.directory.appendingPathComponent("\(describerModuleName).o").path)
		let link = try await runSwiftCompiler(arguments: linkArguments, compiling: "the \(pathName)'s probes")
		guard link.exitCode == 0 else {
			throw DifferentialValueOracleError(
				path: role,
				stage: .compilingProbes,
				description: "The \(pathName)'s probes do not compile:\n\(link.stderr)",
			)
		}

		let run = try await runProcess(executable, arguments: [])
		if run.exitCode == 0, let memo, let memoKey {
			memo.record(run.stdout, for: memoKey)
		}
		return run
	}

	/// The key `DifferentialValueOutputMemo` keeps the program's output under, or `nil` when what the program depends
	/// on cannot be described: the compiler, or a source of the harness or of the runtime that cannot be read.
	private static func outputMemoKey(of path: DifferentialValuePath, main: String, executableModuleName: String) async -> String? {
		guard let build = await CompileCheckBuild.description,
		      let harness = try? await outputMemoHarnessDescriptions.work(for: path.runtimeSource).value
		else { return nil }
		return try? DifferentialValueOutputMemo.key(of: path, main: main, executableModuleName: executableModuleName, harness: harness, build: build)
	}

	/// The harness description of each runtime's programs, read once per process.
	private static let outputMemoHarnessDescriptions = OutputMemoHarnessDescriptions()

	private actor OutputMemoHarnessDescriptions {
		func work(for source: DifferentialValueRuntimeSource?) -> SharedTestWork<String> {
			if let work = workBySource[source] {
				return work
			} else {
				let work = SharedTestWork {
					try DifferentialValueOutputMemo.harnessDescription(
						runtimeSourcesDirectory: source?.runtimeSourcesDirectory ?? DifferentialValueOracle.checkoutRuntimeSourcesDirectory,
						macrosTool: source?.macrosToolPath,
						describerSource: DifferentialValueOracle.describerSource,
					)
				}
				workBySource[source] = work
				return work
			}
		}

		private var workBySource = [DifferentialValueRuntimeSource?: SharedTestWork<String>]()
	}

	/// The last hundred lines of `output`, which a probe that never finishes can make enormous.
	private static func lastLines(of output: String) -> String {
		let lines = output.split(separator: "\n", omittingEmptySubsequences: false)
		let lineCount = 100
		return lines.count > lineCount + 1
			? "(\(lines.count - lineCount - 1) earlier lines left out)\n" + lines.suffix(lineCount + 1).joined(separator: "\n")
			: output
	}

	/// The `main.swift` of a path's probe executable: a call describing each probe, with the expression the path in
	/// `role` evaluates, each graph's probes after a call that begins the graph and registers its sample values.
	private static func probesSource(moduleNames: [String], role: DifferentialValuePathRole?, probeGroups: [ProbeGroup], limits: DifferentialValueLimits) -> String {
		let imports = moduleNames.map { "@testable import \($0)" }.joined(separator: "\n")
		let moduleNameLiterals = moduleNames.map(swiftStringLiteral(of:)).joined(separator: ", ")
		let probeCalls = probeGroups.map { group in
			(["describer.beginGraph()"] + group.samples.map { sample in
				"describer.registerSample(of: (\(sample.type)).self) { \(sample.expression) }"
			} + group.writtenSamples.map { sample in
				"describer.registerWrittenSample(of: (\(sample.type)).self) { \(sample.expression) }"
			} + group.probes.map { probe in
				"describer.describe(probe: \(swiftStringLiteral(of: probe.name))\(group.judgesRetention ? ", judgingRetention: true" : "")\(probe.followedLabels.isEmpty ? "" : ", followedLabels: [\(probe.followedLabels.map(swiftStringLiteral(of:)).joined(separator: ", "))]")) { (\(probe.expression(in: role))) as Any }"
			}).joined(separator: "\n")
		}.joined(separator: "\n")
		return """
		import Foundation
		import SafeDI
		import \(describerModuleName)
		\(imports)

		let describer = Describer(moduleNames: [\(moduleNameLiterals)], probeTimeLimitInSeconds: \(limits.probeTimeLimitInSeconds), traversalsPerProbe: \(limits.traversalsPerProbe), traversalContextLength: \(limits.traversalContextLength.map(String.init) ?? "nil"))
		\(probeCalls)

		"""
	}

	/// `string` as a Swift string literal on one line.
	private static func swiftStringLiteral(of string: String) -> String {
		"\"" + string
			.replacingOccurrences(of: "\\", with: "\\\\")
			.replacingOccurrences(of: "\"", with: "\\\"")
			.replacingOccurrences(of: "\n", with: "\\n")
			.replacingOccurrences(of: "\r", with: "\\r")
			.replacingOccurrences(of: "\t", with: "\\t")
			+ "\""
	}

	/// The describer's module, compiled once per process and imported by every probe executable. It writes every line
	/// to standard output as it is made, with `write(2)`, which buffers nothing, so that a probe that traps leaves the
	/// description up to it. It names no C stream: Glibc imports `stdout` as a mutable global, which Swift 6 rejects.
	private static let describerSource = #"""
	import SafeDI
	#if canImport(Glibc)
	import Glibc
	#elseif canImport(Darwin)
	import Darwin
	#endif

	/// The class instances the probes' sample values are, each with its name, if it has one, and kept alive so that no
	/// later object takes its identifier. Only the probe executable's main thread reads or writes it.
	nonisolated(unsafe) private var sampleObjects = [ObjectIdentifier: (object: AnyObject, name: String?, showsWhatItHolds: Bool)]()

	/// `value`, marked as a sample value when it is a class instance, so that the describer shows it without what it
	/// holds: `<4> T (sample)`, or `<4> T (sample name)` for a sample with a name, which tells apart two samples of one
	/// type a probe hands to two parameters. What it holds follows where `showsWhatItHolds`: a value an override builds of
	/// what generated code hands it shows what that was. A structure is marked by the object that gives it an identity
	/// (`DifferentialValueCreationStamp.identityProperty(ofTypeNamed:)`), if it stores one, and then shows only that object
	/// unless `showsWhatItHolds`; one without such an object always shows what it holds.
	public func differentialValueSample<V>(_ value: V, named name: String? = nil, showingWhatItHolds showsWhatItHolds: Bool = false) -> V {
		let mirror = Mirror(reflecting: value)
		if mirror.displayStyle == .class {
			let object = value as AnyObject
			sampleObjects[ObjectIdentifier(object)] = (object, name, showsWhatItHolds)
		} else if let identity = mirror.children.first(where: { $0.label == "\#(DifferentialValueCreationStamp.identityLabel)" })?.value {
			let object = identity as AnyObject
			sampleObjects[ObjectIdentifier(object)] = (object, name, showsWhatItHolds)
		}
		return value
	}

	/// What the builders of the current probe were handed to make each class instance a probe writes a builder of, and
	/// whether the instance shows it itself. The object is kept alive so that no later one takes its identifier. Only the
	/// probe executable's main thread reads or writes it.
	nonisolated(unsafe) private var handedArguments = [ObjectIdentifier: (object: AnyObject, arguments: [Any], areShown: Bool)]()
	/// Whether `handedArguments` takes what builders are handed: a retention experiment must not keep it alive.
	nonisolated(unsafe) private var recordsHandedArguments = false

	/// `value`, which a builder a probe writes makes when it is handed `arguments`. The describer shows them after the rest
	/// of the probe, so that two paths that call builders of different places tell whether those were handed equal values
	/// too. `areShown` is whether `value` holds the arguments and is described with them.
	public func differentialValue<V>(_ value: V, handed arguments: [Any], areShown: Bool = false) -> V {
		if recordsHandedArguments, let object = Describer.markedInstance(of: value) {
			handedArguments[ObjectIdentifier(object)] = (object, arguments, areShown)
		}
		return value
	}

	/// The creation stamp of the instance the current probe took its value from (`differentialValue(heldBy:_:)`), if the
	/// probe did and its class stores one. Only the probe executable's main thread reads or writes it.
	nonisolated(unsafe) private var holderStamp: Int?

	/// What `value` takes from `holder`, an instance one path builds only to reach the probe's value, such as a root whose
	/// property the other path builds by itself. The describer leaves this one instance out of the instances built that the
	/// probe did not meet; whatever else the path builds still counts.
	public func differentialValue<Holder: AnyObject, Value>(heldBy holder: Holder, _ value: (Holder) -> Value) -> Value {
		holderStamp = Describer.creationStamp(of: holder)
		return value(holder)
	}

	/// How many samples `differentialValueOpeningNumber()` has numbered in the current probe. Only the probe executable's
	/// main thread reads or writes it.
	nonisolated(unsafe) private var openingCount = 0

	/// The next number, for a forwarded value that has no identity, such as an `Int` or a `String`: each call of an
	/// instantiator is handed a value of its own, so that a round that reads another round's value differs. The numbers
	/// start anew at each probe.
	public func differentialValueOpeningNumber() -> Int {
		openingCount += 1
		return openingCount
	}

	/// The number that stands for the sample `name`: the same at each call, and another for another name of the same length,
	/// so that two numbers that change places differ.
	public func differentialValueNumber(named name: String) -> Int {
		name.utf8.reduce(7) { ($0 * 31 + Int($1)) % 999_983 }
	}

	/// A sample value of a type whose values have no identity, such as a string: the value `make` returns for an opening
	/// number. The describer shows it as it shows a class instance, `<4> String (sample)` and then `<4> String (seen)`, so
	/// that a value of another opening, another builder's or an earlier round's, is a difference, and one path's further
	/// samples renumber nothing in the other's.
	public func differentialValueNumberedSample<V: Hashable>(_ make: (Int) -> V) -> V {
		let value = make(differentialValueOpeningNumber())
		numberedSampleTypes.insert(ObjectIdentifier(V.self))
		numberedSamples[AnyHashable(value)] = DifferentialValueSampleObject()
		return value
	}

	/// A sample closure that takes and returns nothing. Two closures can't be told apart, so this one says which it is when
	/// the describer calls it: it stands for a sample object of its own.
	public func differentialValueAction(named name: String? = nil) -> @Sendable () -> Void {
		let sample = differentialValueSample(DifferentialValueSampleObject(), named: name)
		let identifier = ObjectIdentifier(sample)
		sampleActionCount += 1
		return { calledSampleAction = identifier }
	}

	/// How many sample closures the current probe made, and the sample the last one called stands for. Only the probe
	/// executable's main thread reads or writes them.
	nonisolated(unsafe) private var sampleActionCount = 0
	nonisolated(unsafe) private var calledSampleAction: ObjectIdentifier?

	/// An object that stands for a sample: for one taken as `AnyObject`, or for a numbered value, whose identity it is.
	public final class DifferentialValueSampleObject {
		public init() {}
	}

	/// The current probe's numbered samples, each with the object that stands for it, and their types. Only the probe
	/// executable's main thread reads or writes them, as `sampleObjects`.
	nonisolated(unsafe) private var numberedSamples = [AnyHashable: DifferentialValueSampleObject]()
	nonisolated(unsafe) private var numberedSampleTypes = Set<ObjectIdentifier>()

	/// A value a sample holds in a builder the describer never calls and generated code never reaches, since the
	/// describer shows a sample without what it holds.
	public func differentialValueUnreachableSample<V>() -> V {
		fatalError("A sample value's builder was called.")
	}

	/// How the describer traverses a SafeDI wrapper it meets.
	enum WrapperTraversal {
		/// Calls the builder, with a sample value when `takesSample`.
		case instantiate(() -> Any, takesSample: Bool)
		/// Reads the wrapper's instance after the rest of the probe's value. `isInstantiated` is whether the instance
		/// was read before the describer met the wrapper.
		case readInstanceLast(() -> Any, isInstantiated: Bool)
		case notTraversed(String)
	}

	/// The builder of the registered sample value of a type, by the type's identifier.
	typealias SampleBuilders = [ObjectIdentifier: () -> Any]

	protocol DescribedWrapper: AnyObject {
		func wrapperTraversal(samples: SampleBuilders) -> WrapperTraversal
	}

	/// How an instantiator whose `ForwardedProperties` are `ForwardedProperties` is traversed: called with nothing, or
	/// with a sample value of its forwarded properties when the graph registered one.
	private func instantiatorTraversal<ForwardedProperties>(
		of _: ForwardedProperties.Type,
		samples: SampleBuilders,
		instantiate: @escaping (ForwardedProperties) -> Any,
	) -> WrapperTraversal {
		if let noForwardedProperties = () as? ForwardedProperties {
			.instantiate({ instantiate(noForwardedProperties) }, takesSample: false)
		} else if let sample = samples[ObjectIdentifier(ForwardedProperties.self)] {
			// `registerSample(of:_:)` keys each builder by the type it builds, so the cast succeeds.
			.instantiate({ (sample() as? ForwardedProperties).map(instantiate) as Any }, takesSample: true)
		} else {
			.notTraversed("forwarded arguments")
		}
	}

	extension Instantiator: DescribedWrapper {
		func wrapperTraversal(samples: SampleBuilders) -> WrapperTraversal {
			instantiatorTraversal(of: T.ForwardedProperties.self, samples: samples) { self.instantiate($0) }
		}
	}

	extension SendableInstantiator: DescribedWrapper {
		func wrapperTraversal(samples: SampleBuilders) -> WrapperTraversal {
			instantiatorTraversal(of: T.ForwardedProperties.self, samples: samples) { self.instantiate($0) }
		}
	}

	extension ErasedInstantiator: DescribedWrapper {
		func wrapperTraversal(samples: SampleBuilders) -> WrapperTraversal {
			instantiatorTraversal(of: ForwardedProperties.self, samples: samples) { self.instantiate($0) }
		}
	}

	extension SendableErasedInstantiator: DescribedWrapper {
		func wrapperTraversal(samples: SampleBuilders) -> WrapperTraversal {
			instantiatorTraversal(of: ForwardedProperties.self, samples: samples) { self.instantiate($0) }
		}
	}

	extension LazilyInstantiated: DescribedWrapper {
		func wrapperTraversal(samples _: SampleBuilders) -> WrapperTraversal {
			// `Mirror` shows the wrapper's private `state`, whose case is `instantiated` once the instance was read, and the
			// state of what creates the instance for every thread, where the wrapper carries that: `created` once anyone read it.
			let wrapper = Mirror(reflecting: self)
			let states = [wrapper.descendant("state"), wrapper.descendant("sharedValue", "some", "state")]
			let isInstantiated = states.contains { state in
				state.map { ["instantiated", "created"].contains(Mirror(reflecting: $0).children.first?.label) } ?? false
			}
			return .readInstanceLast({ self.instance }, isInstantiated: isInstantiated)
		}
	}

	extension SendableLazilyInstantiated: DescribedWrapper {
		func wrapperTraversal(samples _: SampleBuilders) -> WrapperTraversal {
			// The wrapper keeps its state in a `Mutex`, which `Mirror` cannot see into.
			.readInstanceLast({ self.instance }, isInstantiated: false)
		}
	}

	/// Describes the value of each probe, writing each line to standard output as it is made. A describer that renders
	/// an element of a set or dictionary, to order the collection's elements, keeps its lines instead.
	public final class Describer {
		/// - Parameters:
		///   - moduleNames: The path's modules, whose leading qualifiers type names leave out.
		///   - probeTimeLimitInSeconds: How long each probe may run before `SIGALRM` stops the process.
		///   - traversalsPerProbe: How many wrappers each probe traverses at most.
		///   - traversalContextLength: How many calls above a wrapper tell its meetings apart (`DifferentialValueLimits`).
		public init(moduleNames: [String], probeTimeLimitInSeconds: UInt32, traversalsPerProbe: Int, traversalContextLength: Int?) {
			moduleQualifiers = (["Swift", "SafeDI"] + moduleNames).map { "\($0)." }
			self.probeTimeLimitInSeconds = probeTimeLimitInSeconds
			self.traversalsPerProbe = traversalsPerProbe
			self.traversalContextLength = traversalContextLength
			writesToStandardOutput = true
			Self.letTheAlarmStopTheProcess()
		}

		/// Unblocks `SIGALRM` and restores its default action, which stops the process. A process starts with the
		/// signal mask of the thread that spawned it, and with the signals its parent ignored still ignored. Apple's
		/// Foundation resets both when it spawns a process; swift-corelibs-foundation does not, and on Linux the tests
		/// spawn this executable from Swift concurrency's threads, each of which libdispatch has block every signal but
		/// a few faults. The alarm would then stay pending, and a probe that never finishes would never stop.
		private static func letTheAlarmStopTheProcess() {
			var alarmSignal = sigset_t()
			sigemptyset(&alarmSignal)
			sigaddset(&alarmSignal, SIGALRM)
			pthread_sigmask(SIG_UNBLOCK, &alarmSignal, nil)
			_ = signal(SIGALRM, SIG_DFL)
		}

		private init(renderingFor describer: Describer) {
			moduleQualifiers = describer.moduleQualifiers
			probeTimeLimitInSeconds = 0
			traversalsPerProbe = 0
			traversalContextLength = describer.traversalContextLength
			writesToStandardOutput = false
		}

		/// Begins a graph's probes: no instance an earlier graph's probe held is marked as seen in its probes, and no
		/// sample value an earlier graph registered is used. A builder of a string or an integer has a sample in every graph:
		/// registered here, it is compiled once and not with each graph.
		public func beginGraph() {
			probeByIdentity.removeAll()
			samples.removeAll()
			registerSample(of: String.self) { "sample" }
			registerSample(of: Int.self) { 0 }
		}

		/// Registers `make`, which builds a value of `type`, as the sample value to call an instantiator whose
		/// `ForwardedProperties` are `type` with, each call with a value of its own.
		/// A sample that is a string or an integer is numbered anew for each call, whatever `make` returns, so that no two
		/// calls take one value.
		public func registerSample<V>(of type: V.Type, _ make: @escaping () -> V) {
			samples[ObjectIdentifier(type)] = {
				let value = make()
				if let text = value as? String, V.self == String.self {
					return differentialValueNumberedSample { "\(text) \($0)" }
				} else if V.self == Int.self {
					return differentialValueNumberedSample { 1_000_000 + $0 }
				} else {
					return value
				}
			}
		}

		/// Registers `make` as `registerSample(of:_:)` does, unless the graph registered a sample of `type` itself.
		public func registerWrittenSample<V>(of type: V.Type, _ make: @escaping () -> V) {
			guard samples[ObjectIdentifier(type)] == nil else { return }
			registerSample(of: type, make)
		}

		/// - Parameter judgingRetention: Whether to judge, after describing the probe's value, what each SafeDI wrapper it
		///   holds keeps alive once the value is released (`describeRetention(of:)`).
		/// - Parameter followedLabels: The labels that lead to what the probe is about (`DifferentialValueProbe`).
		public func describe(probe name: String, judgingRetention: Bool = false, followedLabels: [String] = [], value: () -> Any) {
			alarm(probeTimeLimitInSeconds)
			probeName = name
			numberedSamples.removeAll()
			sampleActionCount = 0
			numberedSampleTypes.removeAll()
			openingCount = 0
			holderStamp = nil
			handedArguments.removeAll()
			recordsHandedArguments = true
			numbersByIdentity.removeAll()
			numbersGiven = 0
			numbersByCreationStamp.removeAll()
			isInstantiatedAtFirstMeetingByWrapper.removeAll()
			traversalsLeft = traversalsPerProbe
			traversedContexts.removeAll()
			self.followedLabels = followedLabels
			emit("probe \(Self.oneLine(name))")
			let probeValue = value()
			self.probeValue = probeValue
			probeStamp = Self.creationStamp(of: probeValue)
			objectsTheProbesValueHolds = nil
			describe(probeValue, label: "", owner: "probe", indent: 0)
			describeDeferredInstances()
			describeCreationOrder()
			describeInstancesNotMet()
			describeHandedArguments()
			self.probeValue = nil
			recordsHandedArguments = false
			if judgingRetention {
				describeRetention(of: value)
			}
		}

		// MARK: Retention

		/// A class instance a retention experiment met, which the experiment does not keep alive.
		private struct WeaklyHeldObject {
			weak var object: AnyObject?
			let typeName: String
		}

		/// How many of the wrappers a probe's value holds `describeRetention(of:)` holds, one experiment each, at most.
		private static let retentionExperimentsPerProbe = 24

		/// How many values the walk for a probe's wrappers (`retentionTargets(of:)`) visits at most, since it follows every
		/// way to an instance a value shares.
		private static let retentionWalkVisitLimit = 4_096

		/// What the line of each retention experiment starts with, which the comparator reads apart from the description.
		private static let retentionLinePrefix = "\#(DifferentialValueRetention.linePrefix)"

		/// Builds the probe's value again for each experiment, holds nothing or one SafeDI wrapper the value holds
		/// through stored properties, with what one call of it builds or its instance, releases the value, and prints,
		/// per type, how many of the class instances the value and what is held hold through stored properties are
		/// still alive though what is held does not reach them through stored properties: `retained holding <path>:
		/// <Type> (2); …`. The wrappers are taken in the order a walk of the value's stored properties meets them, once
		/// along each way to them, and named by the labels on that way, so the two paths' experiments pair by that name
		/// whichever instances either path shares. Instances only a closure holds are not counted.
		private func describeRetention(of make: () -> Any) {
			emitRetention(holdingWrapperAt: nil, named: "nothing", make: make)
			for (index, path) in retentionTargetPaths(of: make).enumerated() {
				emitRetention(holdingWrapperAt: index, named: path, make: make)
			}
		}

		private func retentionTargetPaths(of make: () -> Any) -> [String] {
			let value = make()
			return Self.retentionTargets(of: value).map(\.path)
		}

		private func emitRetention(holdingWrapperAt index: Int?, named name: String, make: () -> Any) {
			let experiment = retentionExperiment(holdingWrapperAt: index, make: make)
			// What the experiment holds stays alive until every instance is counted. An instance that what is held reaches
			// through stored properties is held, not kept alive, so that a path whose held value holds more instances, which
			// the description reports, keeps no more alive for it.
			let countsByType = withExtendedLifetime(experiment.held) {
				var heldObjects = [ObjectIdentifier: WeaklyHeldObject]()
				for held in experiment.held {
					collectWeaklyHeldObjects(of: held, into: &heldObjects)
				}
				var countsByType = [String: Int]()
				for object in experiment.objects {
					guard let instance = object.object, heldObjects[ObjectIdentifier(instance)] == nil else { continue }
					countsByType[object.typeName, default: 0] += 1
				}
				return countsByType
			}
			let kept = countsByType.sorted { $0.key < $1.key }.map { "\($0.key) (\($0.value))" }.joined(separator: "; ")
			emit("\(Self.retentionLinePrefix)\(name): \(kept.isEmpty ? "nothing" : kept)")
		}

		/// Builds the probe's value, notes every class instance it holds through stored properties, and returns what the
		/// experiment holds, so that the value is released when this function returns.
		private func retentionExperiment(holdingWrapperAt index: Int?, make: () -> Any) -> (objects: [WeaklyHeldObject], held: [Any]) {
			let value = make()
			var objects = [ObjectIdentifier: WeaklyHeldObject]()
			collectWeaklyHeldObjects(of: value, into: &objects)
			var held = [Any]()
			let targets = index == nil ? [] : Self.retentionTargets(of: value)
			if let index, index < targets.count {
				let wrapper = targets[index].wrapper
				held.append(wrapper)
				switch wrapper.wrapperTraversal(samples: samples) {
				case let .instantiate(instantiate, _):
					let built = instantiate()
					collectWeaklyHeldObjects(of: built, into: &objects)
					held.append(built)
				case let .readInstanceLast(read, _):
					let instance = read()
					collectWeaklyHeldObjects(of: instance, into: &objects)
					held.append(instance)
				case .notTraversed:
					break
				}
			}
			return (Array(objects.values), held)
		}

		/// The SafeDI wrappers `value` holds through stored properties, in the order a walk of its stored properties meets
		/// them, without calling or reading any, each named by the labels on its way, at most
		/// `retentionExperimentsPerProbe`. The walk follows every way to an instance, ending a way only where it meets an
		/// instance it is already inside, so that a wrapper is named by each way to it whether or not a path shares the
		/// instances on those ways: two paths whose values agree name the same wrappers alike, and their experiments pair.
		/// It stops after `retentionWalkVisitLimit` visits, at the same place on both paths when their values agree. A set's
		/// or a dictionary's elements are left out, since hash order would decide their order.
		private static func retentionTargets(of value: Any) -> [(path: String, wrapper: any DescribedWrapper)] {
			var targets = [(path: String, wrapper: any DescribedWrapper)]()
			var instancesOnTheWay = Set<ObjectIdentifier>()
			var visitCount = 0
			func visit(_ value: Any, path: [String]) {
				guard targets.count < retentionExperimentsPerProbe, visitCount < retentionWalkVisitLimit else { return }
				visitCount += 1
				if let wrapper = value as? any DescribedWrapper {
					targets.append((path.joined(separator: "."), wrapper))
				} else if type(of: value) == AnyHashable.self, let hashable = value as? AnyHashable {
					visit(hashable.base, path: path)
				} else {
					let mirror = Mirror(reflecting: value)
					switch mirror.displayStyle {
					case .class, .foreignReference:
						let identifier = ObjectIdentifier(value as AnyObject)
						guard instancesOnTheWay.insert(identifier).inserted else { return }
						let children = mirrorsOfClassHierarchy(startingAt: mirror).reversed().flatMap { Array($0.children) }
						for (index, child) in children.enumerated() where child.label != creationStampLabel {
							visit(child.value, path: path + [child.label ?? "\(index)"])
						}
						instancesOnTheWay.remove(identifier)
					case .optional:
						if let some = mirror.children.first {
							visit(some.value, path: path)
						}
					case .struct, .tuple, .collection, .enum:
						for (index, child) in mirror.children.enumerated() {
							visit(child.value, path: path + [child.label ?? "\(index)"])
						}
					case .set, .dictionary, nil:
						break
					@unknown default:
						break
					}
				}
			}
			visit(value, path: [])
			return targets
		}

		/// Notes each class instance `value` is or holds through stored properties, wrappers' included, without keeping
		/// any alive.
		private func collectWeaklyHeldObjects(of value: Any, into objects: inout [ObjectIdentifier: WeaklyHeldObject]) {
			let mirror = Mirror(reflecting: value)
			if type(of: value) == AnyHashable.self, let hashable = value as? AnyHashable {
				collectWeaklyHeldObjects(of: hashable.base, into: &objects)
			} else if mirror.displayStyle == .class || mirror.displayStyle == .foreignReference {
				let object = value as AnyObject
				guard objects[ObjectIdentifier(object)] == nil else { return }
				objects[ObjectIdentifier(object)] = WeaklyHeldObject(object: object, typeName: typeName(of: value))
				for child in Self.mirrorsOfClassHierarchy(startingAt: mirror).flatMap({ Array($0.children) }) {
					collectWeaklyHeldObjects(of: child.value, into: &objects)
				}
			} else {
				for child in mirror.children {
					collectWeaklyHeldObjects(of: child.value, into: &objects)
				}
			}
		}

		/// An instance of a `LazilyInstantiated` wrapper to read after the rest of the probe's value, with the calls in
		/// force where the wrapper was met.
		private struct DeferredInstance {
			let number: Int
			let read: () -> Any
			let callsOnPath: [String]
			let routedCallsOnPath: [String]
			let following: FollowedLabels
			let isInsideSecondCall: Bool
		}

		/// A class instance a builder a probe wrote made, with what the builder was handed and the calls in force where the
		/// instance was met.
		private struct InstanceHandedArguments {
			let number: Int
			let arguments: [Any]
			let callsOnPath: [String]
			let routedCallsOnPath: [String]
			let following: FollowedLabels
			let isInsideSecondCall: Bool
		}

		/// How many wrappers a probe traverses at most to describe what its builders were handed.
		private static let handedArgumentTraversalsPerProbe = 2_000

		/// How many of the labels a probe follows a path begins with, and whether it leads elsewhere after them.
		private struct FollowedLabels {
			mutating func follow(_ label: String, in followedLabels: [String]) {
				if !hasLeft, followedLabels.indices.contains(count), followedLabels[count] == label {
					count += 1
				} else {
					hasLeft = true
				}
			}

			var description: String {
				"\(count) followed\(hasLeft ? ", then left" : "")"
			}

			private var count = 0
			private var hasLeft = false
		}

		/// The label of the stored property that holds a fixture class's creation stamp, which is never described.
		private static let creationStampLabel = "\#(DifferentialValueCreationStamp.label)"

		/// What the line of an instance read last adds when the instance was built before the probe's value.
		private static let builtBeforeProbesValueNote = "\#(DescribedLine.builtBeforeProbesValueNote)"

		private let moduleQualifiers: [String]
		private let probeTimeLimitInSeconds: UInt32
		private let traversalsPerProbe: Int
		private let traversalContextLength: Int?
		/// Each context the current probe traversed a wrapper in: the last calls above it, then its own.
		private var traversedContexts = Set<[String]>()
		/// The labels that lead to what the current probe is about.
		private var followedLabels = [String]()
		private let writesToStandardOutput: Bool
		/// A rendering describer's lines.
		private var renderedLines = [String]()
		private var probeName = ""
		/// Each object met in the current probe, numbered by first visit.
		private var numbersByIdentity = [ObjectIdentifier: Int]()
		/// How many numbers the current probe gave: to objects and to meetings of lazily instantiated wrappers.
		private var numbersGiven = 0
		/// Whether each lazily instantiated wrapper met in the current probe was instantiated when it was first met.
		private var isInstantiatedAtFirstMeetingByWrapper = [ObjectIdentifier: Bool]()
		/// The creation stamp and number of each stamped object met in the current probe, in the order first met.
		private var numbersByCreationStamp = [(stamp: Int, number: Int)]()
		/// Every object numbered in any probe, kept alive so that no later object takes its identifier.
		private var numberedObjects = [AnyObject]()
		/// The probe of the current graph whose value each object was first met in.
		private var probeByIdentity = [ObjectIdentifier: String]()
		private var deferredInstances = [DeferredInstance]()
		private var instancesHandedArguments = [InstanceHandedArguments]()
		/// Whether what the probe's builders were handed is being described, where a sample's line names no place.
		private var isDescribingHandedArguments = false
		/// The current graph's sample values, by the type each builds.
		private var samples = SampleBuilders()
		/// The wrappers being traversed, each as `<owner type>.<label>`.
		private var callsOnPath = [String]()
		/// The labels of the stored properties from the last call's value, or the probe's, to the value being described.
		private var labelsSinceLastCall = [String]()
		/// How far the path up to the last call keeps to `followedLabels`.
		private var followingAtLastCall = FollowedLabels()
		/// `callsOnPath`, each with the labels that lead to it from the call before it: `Row.builder by reader.renamed.builder`.
		/// One call's value may hold two instances of a type, whose builders are one owner type's property.
		private var routedCallsOnPath = [String]()
		/// Whether an instantiator's second call is being described, beneath which each instantiator is called once.
		private var isInsideSecondCall = false
		private var traversalsLeft = 0
		/// The current probe's value, which the generated code under comparison built.
		private var probeValue: Any?
		/// The creation stamp of the current probe's value, when it is a class instance that stores one. Generated code
		/// builds what the value holds before the value, and the describer builds everything it builds after it.
		private var probeStamp: Int?
		/// The class instances the current probe's value holds through stored properties, without calling an
		/// instantiator or reading a lazily instantiated instance, found when first needed.
		private var objectsTheProbesValueHolds: Set<ObjectIdentifier>?

		/// Describes `value`, adding `note` to the line of the class instance it is, or holds as an optional.
		private func describe(_ value: Any, label: String, owner: String, indent: Int, note: String = "") {
			let prefix = String(repeating: "  ", count: indent) + (label.isEmpty ? "" : "\(label): ")
			if type(of: value) == AnyHashable.self, let hashable = value as? AnyHashable {
				// An `AnyHashable` is described as the value it wraps, so that a set it wraps is described in order.
				describe(hashable.base, label: label, owner: owner, indent: indent, note: note)
			} else if let wrapper = value as? any DescribedWrapper {
				describe(wrapper: wrapper, prefix: prefix, label: label, owner: owner, indent: indent)
			} else {
				describe(nonWrapper: value, prefix: prefix, label: label, owner: owner, indent: indent, note: note)
			}
		}

		private func describe(wrapper: any DescribedWrapper, prefix: String, label: String, owner: String, indent: Int) {
			// An optional wrapper casts to the wrapper it holds, whose type names it.
			let typeName = typeName(of: wrapper)
			let call = "\(owner).\(label)"
			// An instantiator takes no identity of its own: whether two receivers hold one instantiator or two that build the
			// same thing is not a promise (`Documentation/Manual.md`, instantiators received from above), so each meeting of
			// one is described, and called, alike. What it builds keeps its identity.
			/// What starts the wrapper's line, or `nil` once its line is written, as a sample's is.
			func lineStart() -> String? {
				guard let sampleNote = Self.sampleNote(of: wrapper) else { return "\(prefix)\(typeName)" }
				emit("\(prefix)\(typeName) \(sampleNote)")
				return nil
			}
			switch wrapper.wrapperTraversal(samples: samples) {
			case let .instantiate(instantiate, takesSample):
				guard let lineStart = lineStart() else { return }
				if let reason = reasonNotToTraverse(call, verb: "called") {
					emit("\(lineStart) (not called: \(reason))")
				} else {
					emit(lineStart)
					traversalsLeft -= 1
					callsOnPath.append(call)
					routedCallsOnPath.append(routed(call))
					let followingAtPreviousCall = followingAtLastCall
					followingAtLastCall = following
					let labelsToWrapper = labelsSinceLastCall
					labelsSinceLastCall = []
					let callLabel = takesSample ? "instantiate(sample)" : "instantiate()"
					describe(instantiate(), label: callLabel, owner: typeName, indent: indent + 1)
					if !isInsideSecondCall {
						isInsideSecondCall = true
						describe(instantiate(), label: "\(callLabel) again", owner: typeName, indent: indent + 1)
						isInsideSecondCall = false
					}
					callsOnPath.removeLast()
					routedCallsOnPath.removeLast()
					labelsSinceLastCall = labelsToWrapper
					followingAtLastCall = followingAtPreviousCall
				}
			case let .readInstanceLast(read, isInstantiatedNow):
				// A lazily instantiated wrapper is SafeDI's storage, whose value is its instance, created once at first read:
				// it takes no identity of its own, and every meeting of it reads its instance last, which the instance's
				// identity numbers, `(seen)` from the second meeting of one instance on, so another wrapper around the same
				// instance describes as a shared one does, and two wrappers around two instances differ at the second
				// instance. The wrapper's number names the meeting alone, which pairs the instance read last with the other
				// path's. Its state is the one its first meeting found, before the describer read it.
				let number = meetingNumber()
				let wrapperIdentifier = ObjectIdentifier(wrapper)
				let isInstantiated = isInstantiatedAtFirstMeetingByWrapper[wrapperIdentifier] ?? isInstantiatedNow
				isInstantiatedAtFirstMeetingByWrapper[wrapperIdentifier] = isInstantiated
				numberedObjects.append(wrapper)
				// Where the probe's value is stamped, its instance's stamp tells whether it was built early, and the state
				// is not written: the probe's own instantiator calls can have read the instance before the wrapper is met.
				let state = isInstantiated && probeStamp == nil ? "already instantiated, " : ""
				if let reason = reasonNotToTraverse(call, verb: "read") {
					emit("\(prefix)<\(number)> \(typeName) (\(state)instance not read: \(reason))")
				} else {
					emit("\(prefix)<\(number)> \(typeName) (\(state)instance read last)")
					traversalsLeft -= 1
					deferredInstances.append(DeferredInstance(number: number, read: read, callsOnPath: callsOnPath + [call], routedCallsOnPath: routedCallsOnPath + [routed(call)], following: following, isInsideSecondCall: isInsideSecondCall))
				}
			case let .notTraversed(reason):
				guard let lineStart = lineStart() else { return }
				emit("\(lineStart)\#(DescribedLine.unopenedBuilderMarker)\(reason))")
			}
		}

		/// `call`, the wrapper being described, with the labels that lead to it from the last call's value.
		private func routed(_ call: String) -> String {
			"\(call) by \(labelsSinceLastCall.joined(separator: "."))"
		}

		/// Why a wrapper met as `call` is not traversed: it is being traversed twice on the path already, or the probe's
		/// traversals are spent, which the oracle finds by the line's end, `DescribedLine.spentTraversalsSuffix`.
		private func reasonNotToTraverse(_ call: String, verb: String) -> String? {
			if callsOnPath.filter({ $0 == call }).count >= 2 {
				"\(call) is being \(verb) twice on this path"
			} else if traversalsLeft <= 0 {
				isDescribingHandedArguments
					? "\#(DescribedLine.spentHandedArgumentTraversals)"
					: "the probe's \(traversalsPerProbe) traversals are spent"
			} else if let traversalContextLength, !traversedContexts.insert(routedCallsOnPath.suffix(traversalContextLength) + [routed(call), following.description, isInsideSecondCall ? "second call" : "first call"]).inserted {
				"\(call) was \(verb) beneath the same \(traversalContextLength) calls"
			} else {
				nil
			}
		}

		/// How far the current path keeps to `followedLabels`. Generated code may read one override at several places, and the
		/// last calls alone don't tell the paths to them apart.
		private var following: FollowedLabels {
			var following = followingAtLastCall
			for label in labelsSinceLastCall where label != "some" {
				following.follow(label, in: followedLabels)
			}
			return following
		}

		private func describe(nonWrapper value: Any, prefix: String, label: String, owner: String, indent: Int, note: String) {
			let typeName = typeName(of: value)
			if let sample = numberedSample(value) {
				let (number, isFirstVisit, _) = identity(of: sample)
				emit("\(prefix)<\(number)> \(typeName)\(note) (\(isFirstVisit ? "sample" : "seen"))")
			} else if Self.namesAnAddress(typeName) {
				emit("\(prefix)\(typeName) (address)")
			} else if Self.dataTypeNames.contains(String(reflecting: type(of: value))), let bytes = value as? any Collection<UInt8> {
				emit("\(prefix)Data \(bytes.count) bytes \(Self.hexadecimal(Array(bytes)))")
			} else {
				describe(mirrored: value, typeName: typeName, prefix: prefix, label: label, owner: owner, indent: indent, note: note)
			}
		}

		/// The object that stands for `value` when it is a numbered sample of the current probe. A description that only
		/// orders the elements of a collection shows the value itself.
		private func numberedSample(_ value: Any) -> DifferentialValueSampleObject? {
			guard writesToStandardOutput, numberedSampleTypes.contains(ObjectIdentifier(type(of: value))), let hashable = value as? AnyHashable else { return nil }
			return numberedSamples[hashable]
		}

		private func describe(mirrored value: Any, typeName: String, prefix: String, label: String, owner: String, indent: Int, note: String) {
			let mirror = Mirror(reflecting: value)
			switch mirror.displayStyle {
			case .class, .foreignReference:
				let (number, isFirstVisit, annotation) = identity(of: value as AnyObject)
				if isFirstVisit {
					noteHandedArguments(of: value as AnyObject, number: number)
				}
				if isFirstVisit, isDescribingHandedArguments, handedArguments[ObjectIdentifier(value as AnyObject)] != nil {
					emit("\(prefix)<\(number)> \(typeName)\(annotation)\(note) (sample)")
				} else if isFirstVisit, let sampleNote = Self.sampleNote(of: value as AnyObject) {
					emit("\(prefix)<\(number)> \(typeName)\(annotation)\(note) \(sampleNote)")
					if sampleObjects[ObjectIdentifier(value as AnyObject)]?.showsWhatItHolds == true {
						describe(children: storedProperties(of: mirror), owner: typeName, indent: indent + 1)
					}
				} else if isFirstVisit {
					emit("\(prefix)<\(number)> \(typeName)\(annotation)\(note)")
					describe(children: storedProperties(of: mirror), owner: typeName, indent: indent + 1)
				} else {
					emit("\(prefix)<\(number)> \(typeName)\(note) (seen)")
				}
			case .optional:
				if let some = mirror.children.first {
					describe(some.value, label: label, owner: owner, indent: indent, note: note)
				} else {
					emit("\(prefix)nil")
				}
			case .struct, .tuple, .collection:
				emit("\(prefix)\(typeName)")
				let identityOfSample = mirror.children.first { child in
					child.label == "\#(DifferentialValueCreationStamp.identityLabel)" && sampleObjects[ObjectIdentifier(child.value as AnyObject)]?.showsWhatItHolds == false
				}
				describe(children: identityOfSample.map { [$0] } ?? Array(mirror.children), owner: typeName, indent: indent + 1)
			case .set:
				describe(unorderedChildren: Array(mirror.children), kind: "set", typeName: typeName, prefix: prefix, indent: indent)
			case .dictionary:
				describe(unorderedChildren: Array(mirror.children), kind: "dictionary", typeName: typeName, prefix: prefix, indent: indent)
			case .enum:
				if let payload = mirror.children.first {
					emit("\(prefix)\(typeName).\(payload.label ?? "")")
					describe(payload.value, label: payload.label ?? "", owner: typeName, indent: indent + 1)
				} else {
					emit("\(prefix)\(typeName).\(String(describing: value))")
				}
			case nil:
				if value is Any.Type {
					emit(prefix + unqualified(String(reflecting: value)))
				} else if let sample = Self.sample(calledBy: value) {
					let (number, isFirstVisit, _) = identity(of: sample.object)
					emit("\(prefix)\(typeName) <\(number)>\(isFirstVisit ? " (sample\(sample.name.map { " \($0)" } ?? ""))" : " (seen)")")
				} else {
					emit("\(prefix)\(typeName) \(String(reflecting: value))")
				}
			@unknown default:
				// `Mirror.DisplayStyle` is not frozen: a style this describer does not know shows its value as a leaf.
				emit("\(prefix)\(typeName) \(String(reflecting: value))")
			}
		}

		/// A class instance's stored properties: its superclasses', the root class's first, then its own, without its
		/// creation stamp.
		private func storedProperties(of mirror: Mirror) -> [Mirror.Child] {
			Self.mirrorsOfClassHierarchy(startingAt: mirror)
				.reversed()
				.flatMap { Array($0.children) }
				.filter { $0.label != Self.creationStampLabel }
		}

		/// The mirror of a class instance, then the mirror of each of its superclasses.
		private static func mirrorsOfClassHierarchy(startingAt mirror: Mirror) -> [Mirror] {
			var mirrors = [mirror]
			while let superclassMirror = mirrors[mirrors.count - 1].superclassMirror {
				mirrors.append(superclassMirror)
			}
			return mirrors
		}

		/// What the line of `object` ends with when it is a sample value `differentialValueSample(_:named:)` marked:
		/// `(sample)`, or `(sample name)`.
		private static func sampleNote(of object: AnyObject) -> String? {
			sampleObjects[ObjectIdentifier(object)].map { sample in
				sample.name.map { "(sample \($0))" } ?? "(sample)"
			}
		}

		/// The sample `value` stands for when it is, or calls, one of the current probe's sample closures. No closure is
		/// called in a probe that made none.
		///
		/// Only a closure that returns nothing can be called here: a mirror hands a stored closure on as it is stored, and
		/// Swift 6.2.3 then calls one that returns a value the wrong way, which crashes.
		private static func sample(calledBy value: Any) -> (object: AnyObject, name: String?)? {
			guard sampleActionCount > 0, let action = (value as? () -> Void) ?? (value as? @Sendable () -> Void) else { return nil }
			calledSampleAction = nil
			action()
			return calledSampleAction.flatMap { sampleObjects[$0] }.map { (object: $0.object, name: $0.name) }
		}

		/// The class instance `value` is, or holds as an optional.
		private static func classInstance(of value: Any) -> AnyObject? {
			let mirror = Mirror(reflecting: value)
			switch mirror.displayStyle {
			case .class:
				return value as AnyObject
			case .optional:
				return mirror.children.first.flatMap { classInstance(of: $0.value) }
			case .foreignReference, .struct, .tuple, .collection, .set, .dictionary, .enum, nil:
				return nil
			@unknown default:
				return nil
			}
		}

		/// The creation stamp of the class instance `value` is, or holds as an optional, if its class stores one.
		fileprivate static func creationStamp(of value: Any) -> Int? {
			classInstance(of: value).flatMap { object in
				mirrorsOfClassHierarchy(startingAt: Mirror(reflecting: object))
					.lazy
					.compactMap { $0.children.first { $0.label == creationStampLabel }?.value as? Int }
					.first
			}
		}

		/// Whether `instance`, the instance of a lazily instantiated wrapper read last, is a class instance built before
		/// the probe's value that the value does not hold. Generated code builds such an instance when the wrapper is
		/// first read, which the describer's own instantiator calls and reads do after the value was built. An instance
		/// the value holds is built up front by design, as a mock builds one the mocked type takes by value, and a path
		/// that holds it differs from one that does not by its identity.
		private func isBuiltBeforeTheProbesValue(_ instance: Any) -> Bool {
			guard let probeStamp, let object = Self.classInstance(of: instance), let stamp = Self.creationStamp(of: object), stamp < probeStamp else {
				return false
			}
			return !objectsHeldByTheProbesValue().contains(ObjectIdentifier(object))
		}

		private func objectsHeldByTheProbesValue() -> Set<ObjectIdentifier> {
			if let objectsTheProbesValueHolds {
				return objectsTheProbesValueHolds
			} else {
				var objects = Set<ObjectIdentifier>()
				if let probeValue {
					Self.collectObjects(heldBy: probeValue, into: &objects)
				}
				objectsTheProbesValueHolds = objects
				return objects
			}
		}

		/// Adds the class instances `value` is or holds through stored properties to `objects`, stopping at SafeDI's
		/// wrappers, whose instances only calling or reading them reaches.
		private static func collectObjects(heldBy value: Any, into objects: inout Set<ObjectIdentifier>) {
			if value is any DescribedWrapper {
				// The wrapper's builder or instance is the describer's to reach.
			} else if type(of: value) == AnyHashable.self, let hashable = value as? AnyHashable {
				collectObjects(heldBy: hashable.base, into: &objects)
			} else {
				let mirror = Mirror(reflecting: value)
				switch mirror.displayStyle {
				case .class, .foreignReference:
					guard objects.insert(ObjectIdentifier(value as AnyObject)).inserted else { return }
					for child in mirrorsOfClassHierarchy(startingAt: mirror).flatMap({ Array($0.children) }) {
						collectObjects(heldBy: child.value, into: &objects)
					}
				case .optional, .struct, .tuple, .collection, .set, .dictionary, .enum, nil:
					for child in mirror.children {
						collectObjects(heldBy: child.value, into: &objects)
					}
				@unknown default:
					for child in mirror.children {
						collectObjects(heldBy: child.value, into: &objects)
					}
				}
			}
		}

		private func describe(children: [Mirror.Child], owner: String, indent: Int) {
			for (index, child) in children.enumerated() {
				labelsSinceLastCall.append(child.label ?? "\(index)")
				describe(child.value, label: child.label ?? "\(index)", owner: owner, indent: indent)
				labelsSinceLastCall.removeLast()
			}
		}

		/// The elements of a set or dictionary. When they hold no class instance, they are described in the order of
		/// their descriptions, each labeled by its place in that order. Otherwise they are not compared: which of several
		/// alike instances is described first, and so how each is numbered, would follow hash order.
		private func describe(unorderedChildren children: [Mirror.Child], kind: String, typeName: String, prefix: String, indent: Int) {
			if children.contains(where: { holdsClassInstance($0.value) }) {
				emit("\(prefix)\(typeName) (not compared: \(kind) of \(children.count) class instances)")
			} else {
				emit("\(prefix)\(typeName)")
				let elements = children
					.map { (value: $0.value, rendering: rendering(of: $0.value)) }
					.sorted { $0.rendering < $1.rendering }
				for (index, element) in elements.enumerated() {
					describe(element.value, label: "\(index)", owner: typeName, indent: indent + 1)
				}
			}
		}

		/// Whether `value` is, or holds, a class instance, a SafeDI wrapper among them.
		private func holdsClassInstance(_ value: Any) -> Bool {
			let mirror = Mirror(reflecting: value)
			switch mirror.displayStyle {
			case .class, .foreignReference:
				return true
			case .optional, .struct, .tuple, .collection, .set, .dictionary, .enum, nil:
				return mirror.children.contains { holdsClassInstance($0.value) }
			@unknown default:
				return mirror.children.contains { holdsClassInstance($0.value) }
			}
		}

		/// What a value that holds no class instance is described as, alone.
		private func rendering(of value: Any) -> String {
			let renderer = Describer(renderingFor: self)
			renderer.describe(value, label: "", owner: "element", indent: 0)
			return renderer.renderedLines.joined(separator: "\n")
		}

		private func describeDeferredInstances() {
			var index = 0
			while index < deferredInstances.count {
				let deferred = deferredInstances[index]
				index += 1
				callsOnPath = deferred.callsOnPath
				routedCallsOnPath = deferred.routedCallsOnPath
				followingAtLastCall = deferred.following
				isInsideSecondCall = deferred.isInsideSecondCall
				let instance = deferred.read()
				// Marked here, where it is read last, whichever line saw it first, so that one early build is one
				// difference at one line.
				let note = isBuiltBeforeTheProbesValue(instance) ? Self.builtBeforeProbesValueNote : ""
				describe(instance, label: "<\(deferred.number)>.instance", owner: "<\(deferred.number)>", indent: 0, note: note)
			}
			callsOnPath = []
			routedCallsOnPath = []
			followingAtLastCall = FollowedLabels()
			isInsideSecondCall = false
			deferredInstances.removeAll()
		}

		/// Describes what each builder a probe wrote was handed: `<4>.handed0: Values` for the first argument of the builder
		/// that made `<4>`. It comes after all else, so that it numbers nothing anew, and names no place: two paths that call
		/// builders of different places, a difference shown above, agree here when they hand them equal values.
		private func describeHandedArguments() {
			isDescribingHandedArguments = true
			traversalsLeft = min(traversalsPerProbe, Self.handedArgumentTraversalsPerProbe)
			var index = 0
			while index < instancesHandedArguments.count {
				let instance = instancesHandedArguments[index]
				index += 1
				for (position, argument) in instance.arguments.enumerated() {
					callsOnPath = instance.callsOnPath
					routedCallsOnPath = instance.routedCallsOnPath
					followingAtLastCall = instance.following
					isInsideSecondCall = instance.isInsideSecondCall
					let label = "<\(instance.number)>\#(DescribedLine.handedLabelPart)\(position)"
					describe(argument, label: label, owner: "handed", indent: 0)
				}
				describeDeferredInstances()
			}
			instancesHandedArguments.removeAll()
			handedArguments.removeAll()
			isDescribingHandedArguments = false
		}

		/// Notes `object`, numbered `number`, to describe what the builder that made it was handed.
		private func noteHandedArguments(of object: AnyObject, number: Int) {
			guard let handed = handedArguments[ObjectIdentifier(object)], isDescribingHandedArguments || !handed.areShown else { return }
			instancesHandedArguments.append(InstanceHandedArguments(number: number, arguments: handed.arguments, callsOnPath: callsOnPath, routedCallsOnPath: routedCallsOnPath, following: following, isInsideSecondCall: isInsideSecondCall))
		}

		/// The object that marks `value`: the class instance it is, or holds as an optional, or the one that gives a structure
		/// its identity.
		fileprivate static func markedInstance(of value: Any) -> AnyObject? {
			classInstance(of: value) ?? Mirror(reflecting: value).children.first { $0.label == "\#(DifferentialValueCreationStamp.identityLabel)" }.map { $0.value as AnyObject }
		}

		/// The order in which the stamped objects the probe met were initialized, each by its number: `creation order: <3>
		/// <1> <2>`. Two paths that build equal values build them in one order, whatever their stamps are: the stamps of a
		/// path also count what its other probes built. Nothing where the probe met no stamped object.
		private func describeCreationOrder() {
			guard !numbersByCreationStamp.isEmpty else { return }
			emit("creation order: " + numbersByCreationStamp.sorted { $0.stamp < $1.stamp }.map { "<\($0.number)>" }.joined(separator: " "))
		}

		/// How many stamped instances were initialized between the first and the last the probe met without the probe
		/// meeting them, such as one a builder builds and throws away: `instances not met: 1`. The instance the probe took
		/// its value from (`differentialValue(heldBy:_:)`) is not one of them. Nothing where the probe met no stamped
		/// object.
		private func describeInstancesNotMet() {
			let stamps = numbersByCreationStamp.map(\.stamp)
			guard let firstStamp = stamps.min(), let lastStamp = stamps.max() else { return }
			let isHolderBetween = holderStamp.map { firstStamp < $0 && $0 < lastStamp && !stamps.contains($0) } ?? false
			emit("instances not met: \(lastStamp - firstStamp + 1 - stamps.count - (isHolderBetween ? 1 : 0))")
		}

		/// The next number of the current probe, which numbers each object at its first visit and each meeting of a lazily
		/// instantiated wrapper.
		private func meetingNumber() -> Int {
			numbersGiven += 1
			return numbersGiven
		}

		/// The number of `object` in the current probe, whether this visit is its first, and what a first visit adds:
		/// the earlier probe of the graph whose value held it.
		private func identity(of object: AnyObject) -> (number: Int, isFirstVisit: Bool, annotation: String) {
			let identifier = ObjectIdentifier(object)
			if let number = numbersByIdentity[identifier] {
				return (number, false, "")
			} else {
				let number = meetingNumber()
				numbersByIdentity[identifier] = number
				numberedObjects.append(object)
				if let stamp = Self.creationStamp(of: object) {
					numbersByCreationStamp.append((stamp: stamp, number: number))
				}
				let earlierProbe = probeByIdentity[identifier]
				probeByIdentity[identifier] = earlierProbe ?? probeName
				return (number, true, earlierProbe.map { " (seen in probe \(Self.oneLine($0)))" } ?? "")
			}
		}

		private func typeName(of value: Any) -> String {
			unqualified(String(reflecting: type(of: value)))
		}

		/// `qualifiedName` without a leading qualifier that names a module of the path, without the runtime's
		/// `(extension in <module>):` before a type declared in an extension in such a module, and with `(private)` where
		/// the runtime names the context of a private, fileprivate, or local type by its address:
		/// `Swift.Array<App.Outer.Inner>` is `Array<Outer.Inner>`, `App.App.Inner` is `App.Inner`,
		/// `(extension in App):Core.Thing.Inner` is `Thing.Inner`, `(extension in Foundation):Swift.String.Encoding` is
		/// `(extension in Foundation):String.Encoding`, and `App.(unknown context at $1021957f0).Helper` is
		/// `(private).Helper`.
		private func unqualified(_ qualifiedName: String) -> String {
			let extensionPrefix = "(extension in "
			var result = ""
			var remaining = Substring(qualifiedName)
			var startsQualifiedName = true
			while let character = remaining.first {
				if remaining.hasPrefix("(unknown context at $"), let end = remaining.firstIndex(of: ")") {
					result += "(private)"
					remaining = remaining[remaining.index(after: end)...]
					startsQualifiedName = false
				} else if startsQualifiedName, remaining.hasPrefix(extensionPrefix), let end = remaining.firstIndex(of: ")"), remaining[end...].hasPrefix("):") {
					// The extension's module, then the extended type's qualified name, which may begin with another extension.
					let extensionEnd = remaining.index(end, offsetBy: 2)
					if !moduleQualifiers.contains("\(remaining[remaining.index(remaining.startIndex, offsetBy: extensionPrefix.count)..<end]).") {
						result += remaining[..<extensionEnd]
					}
					remaining = remaining[extensionEnd...]
				} else if startsQualifiedName, let qualifier = moduleQualifiers.first(where: { remaining.hasPrefix($0) }) {
					remaining = remaining.dropFirst(qualifier.count)
					startsQualifiedName = false
				} else {
					result.append(character)
					startsQualifiedName = !(character.isLetter || character.isNumber || character == "_" || character == ".")
					remaining = remaining.dropFirst()
				}
			}
			return orderingCompositions(in: result)
		}

		/// `name` with the protocols of each composition in alphabetical order: the runtime lists them by the modules that
		/// declare them, so one composition reads `Zebra & Apple` where the app is split and `Apple & Zebra` in one module. A composition
		/// with a generic class among its members is ordered by the words around ` & ` alone, alike in both builds, and one with
		/// a private protocol, whose name ends in ` in _…)`, isn’t ordered
		/// (`compare_acceptsAGraphSplitAcrossModules_whenATypeNamesACompositionOfTheModulesProtocols`).
		private func orderingCompositions(in name: String) -> String {
			guard name.contains("&") else { return name }
			var result = ""
			var protocols = [String]()
			var word = ""
			var remaining = Substring(name)
			while let character = remaining.first {
				if character.isLetter || character.isNumber || character == "_" || character == "." {
					word.append(character)
					remaining = remaining.dropFirst()
				} else if !word.isEmpty, remaining.hasPrefix(" & ") {
					protocols.append(word)
					word = ""
					remaining = remaining.dropFirst(3)
				} else {
					result += (protocols + [word]).sorted().joined(separator: " & ")
					protocols = []
					word = ""
					result.append(character)
					remaining = remaining.dropFirst()
				}
			}
			return result + (protocols + [word]).sorted().joined(separator: " & ")
		}

		/// The names Foundation's `Data` has: on Apple platforms, and in swift-foundation, which Linux's Foundation
		/// re-exports.
		private static let dataTypeNames: Set<String> = ["Foundation.Data", "FoundationEssentials.Data"]

		/// Whether a value of the type named `typeName` is an address, which differs from run to run.
		private static func namesAnAddress(_ typeName: String) -> Bool {
			typeName == "ObjectIdentifier"
				|| typeName == "OpaquePointer"
				|| (typeName.hasPrefix("Unsafe") && typeName.contains("Pointer"))
				|| typeName.hasPrefix("AutoreleasingUnsafeMutablePointer")
		}

		private static func hexadecimal(_ bytes: [UInt8]) -> String {
			let digits = Array("0123456789abcdef")
			return String(bytes.flatMap { [digits[Int($0 >> 4)], digits[Int($0 & 0xF)]] })
		}

		/// `name` on one line, its line breaks and tabs escaped.
		private static func oneLine(_ name: String) -> String {
			name
				.replacing("\\", with: "\\\\")
				.replacing("\n", with: "\\n")
				.replacing("\r", with: "\\r")
				.replacing("\t", with: "\\t")
		}

		private func emit(_ line: String) {
			guard writesToStandardOutput else {
				renderedLines.append(line)
				return
			}
			let bytes = Array((line + "\n").utf8)
			var offset = 0
			while offset < bytes.count {
				let written = bytes.withUnsafeBufferPointer { write(STDOUT_FILENO, $0.baseAddress! + offset, $0.count - offset) }
				if written > 0 {
					offset += written
				} else if written < 0, errno == EINTR {
					continue
				} else {
					// A description that loses a line would compare as another value: end the run as a failure instead.
					exit(74)
				}
			}
		}
	}

	"""#
}

/// The directory `DifferentialValueOracle` compiled the SafeDI runtime into, removed when the process exits.
nonisolated(unsafe) private var runtimeDirectoryToRemoveAtExit: URL?

/// Another SafeDI release's runtime, which a `DifferentialValuePath` compiles against in place of this checkout's: the
/// directory of that release's `SafeDI` target's sources, and its built macros tool.
struct DifferentialValueRuntimeSource: Hashable, Sendable {
	let runtimeSourcesDirectory: URL
	let macrosToolPath: URL
}

// MARK: - Comparing descriptions

/// A line of a description: `<indentation><label>: <value>`, or, first in its probe, the probe's value alone.
private struct DescribedLine {
	init(_ line: Substring, isProbeValue: Bool) {
		let indentation = line.prefix { $0 == " " }.count
		let text = line.dropFirst(indentation)
		let separator = isProbeValue ? nil : text.range(of: ": ")
		let value = separator.map { text[$0.upperBound...] } ?? text
		indent = indentation / 2
		self.text = text
		label = separator.map { String(text[..<$0.lowerBound]) } ?? ""
		if value.hasPrefix("<"), let end = value.firstIndex(of: ">") {
			let afterIdentity = value[value.index(after: end)...].dropFirst()
			let isSeen = afterIdentity.hasSuffix(Self.seenSuffix)
			identity = String(value[value.index(after: value.startIndex)..<end])
			self.isSeen = isSeen
			rest = isSeen ? afterIdentity.dropLast(Self.seenSuffix.count) : afterIdentity
		} else {
			identity = nil
			isSeen = false
			rest = value
		}
	}

	static let seenSuffix = " (seen)"
	/// How the describer ends the line of a wrapper it does not traverse because the probe's traversals are spent.
	static let spentTraversalsSuffix = " traversals are spent)"
	/// What the describer writes after the type of a wrapper it does not call because it has no value to hand it.
	static let unopenedBuilderMarker = " (not traversed: "

	let indent: Int
	/// The line without its indentation.
	let text: Substring
	let label: String
	/// The number of the identity the value begins with: `4` in `<4> A`.
	let identity: String?
	/// Whether the value refers to an instance seen earlier in its probe.
	let isSeen: Bool
	/// The value without its identity and `(seen)`.
	let rest: Substring

	/// The type the value's line names, before what the describer adds in parentheses: `A` in `<4> A (sample)`.
	var typeName: String {
		String(rest.range(of: " (").map { rest[..<$0.lowerBound] } ?? rest)
	}

	/// Whether the line is a wrapper the describer did not traverse because the probe's traversals were spent, so that
	/// nothing beneath it is described.
	var spendsTraversals: Bool {
		rest.hasSuffix(Self.spentTraversalsSuffix)
	}

	/// The value without its identity, `(seen)`, and what the describer writes about when an instance was built: the
	/// `already instantiated, ` of a lazily instantiated wrapper whose instance was read before it was described, and
	/// the `(built before the probe's value)` of an instance read last.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	var restWithoutWhenBuilt: String {
		String(rest)
			.replacing(Self.alreadyInstantiatedNote, with: " (instance ")
			.replacing(Self.builtBeforeProbesValueNote, with: "")
	}

	/// What the describer writes on the line of a wrapper whose instance was read before it was met, up to what it says of
	/// every wrapper.
	static let alreadyInstantiatedNote = " (already instantiated, instance "

	/// What the describer adds to the line of an instance read last that was built before the probe's value, before
	/// any `(seen)`.
	static let builtBeforeProbesValueNote = " (built before the probe's value)"

	/// The number of the wrapper whose instance a line read last describes, `6` for `<6>.instance`, or of the instance whose
	/// builder was handed what a line describes, `6` for `<6>.handed0`.
	var deferredWrapperToken: String {
		String(label.dropFirst().prefix { $0 != ">" })
	}

	/// What the label of a line that describes what a builder was handed holds between the instance's number and the
	/// argument's position.
	static let handedLabelPart = ".handed"

	/// What pairs a top-level line with the other path's, `token` being its number there.
	func topLevelKey(token: String) -> String {
		token + (handedArgument ?? "")
	}

	/// Which argument a top-level line describes, `.handed0`, or `nil` for the probe's value and an instance read last.
	var handedArgument: String? {
		guard indent == 0, label.hasPrefix("<"), let end = label.firstIndex(of: ">") else { return nil }
		let part = label[label.index(after: end)...]
		return part.hasPrefix(Self.handedLabelPart) ? String(part) : nil
	}

	/// Why the describer does not traverse a wrapper once what the builders were handed took its own traversals. The rest
	/// of the probe is compared whole, so it is no reason to call the probe incomplete.
	static let spentHandedArgumentTraversals = "the traversals of what the builders were handed are spent"

	/// Whether the line is a wrapper left alone for `spentHandedArgumentTraversals`.
	var spendsHandedArgumentTraversals: Bool {
		rest.hasSuffix(": \(Self.spentHandedArgumentTraversals))")
	}

	/// The value without the name of the sample it is: `A (sample)` for `<4> A (sample first > second)`.
	var restWithoutSampleName: Substring {
		rest.range(of: " (sample ").map { rest[..<$0.lowerBound] + " (sample)" } ?? rest
	}
}

/// A probe's section of a description, as the description printed it.
private struct DescribedProbeSection {
	/// The probe's name, which its heading prints on one line.
	let name: String
	let heading: Substring
	/// The lines beneath the heading.
	let lines: [Substring]

	/// Whether both sections hold the same lines and neither probe spent its traversals, so that every node agrees: equal
	/// text numbers equal identities alike. Most graphs' sections do, and the trees of a long one take gigabytes. The
	/// count of the instances not met may differ where the limits don't judge it.
	func agreesInEveryJudgedLine(with other: DescribedProbeSection, judgingInstancesNotMet: Bool) -> Bool {
		lines.count == other.lines.count
			&& zip(lines, other.lines).allSatisfy { line, otherLine in
				line == otherLine || (!judgingInstancesNotMet && [line, otherLine].allSatisfy { $0.hasPrefix(DescribedProbe.instancesNotMetPrefix) })
			}
			&& !lines.contains { $0.hasSuffix(DescribedLine.spentTraversalsSuffix) }
	}

	/// The section without the describer’s note on each wrapper whose instance was read before the wrapper was met.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	var withoutWhetherInstancesWereRead: DescribedProbeSection {
		DescribedProbeSection(name: name, heading: heading, lines: lines.map { line in
			line.contains(DescribedLine.alreadyInstantiatedNote) ? Substring(line.replacing(DescribedLine.alreadyInstantiatedNote, with: " (instance ")) : line
		})
	}

	/// The line of each retention experiment, which is read apart from the description of the probe's value.
	var retentionLines: [Substring] {
		lines.filter { $0.hasPrefix(DifferentialValueRetention.linePrefix) }
	}

	/// The type of each builder the section’s lines name without what it builds, in the lines’ order.
	var unopenedBuilderTypes: [String] {
		valueLines.compactMap { line in
			line.range(of: DescribedLine.unopenedBuilderMarker).map { marker in
				let builder = String(line[..<marker.lowerBound]).trimmingCharacters(in: .whitespaces)
				return builder.range(of: ": ").map { String(builder[$0.upperBound...]) } ?? builder
			}
		}
	}

	/// The lines that describe the probe's value.
	var valueLines: [Substring] {
		lines.filter { !$0.hasPrefix(DifferentialValueRetention.linePrefix) && !$0.hasPrefix(DescribedProbe.creationOrderPrefix) && !$0.hasPrefix(DescribedProbe.instancesNotMetPrefix) }
	}

	/// The section as the description printed it, heading included, without the lines that don't describe the value.
	var text: String {
		([heading] + valueLines).map { "\($0)\n" }.joined()
	}
}

/// What the comparison of one probe's two sections found.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
private struct ComparedProbe {
	init(feature: DescribedProbeSection, knownRight: DescribedProbeSection, of graph: DifferentialValueGraph, judgingInstancesNotMet: Bool) {
		name = knownRight.name
		featureRetentionLines = feature.retentionLines
		knownRightRetentionLines = knownRight.retentionLines
		if feature.agreesInEveryJudgedLine(with: knownRight, judgingInstancesNotMet: judgingInstancesNotMet) {
			differences = []
			differsOnlyInLaterLazyInstances = false
			differencesBeyondLaterLazyInstances = []
			spentTraversals = []
			creationOrders = nil
		} else {
			var comparison = ProbeComparison(feature: DescribedProbe(feature), knownRight: DescribedProbe(knownRight), creationOrderScope: graph.creationOrderScope, judgesInstancesNotMet: judgingInstancesNotMet)
			comparison.compare()
			differences = comparison.differences
			differsOnlyInLaterLazyInstances = comparison.differsOnlyInLaterLazyInstances
			differencesBeyondLaterLazyInstances = comparison.differencesBeyondLaterLazyInstances
			spentTraversals = comparison.spentTraversals
			creationOrders = comparison.creationOrders
		}
		unopenedBuilderTypes = [feature.unopenedBuilderTypes, knownRight.unopenedBuilderTypes].max { $0.count < $1.count } ?? []
		featureText = graph.keepsDescriptions ? feature.text : ""
		knownRightText = graph.keepsDescriptions ? knownRight.text : ""
	}

	let name: String
	let featureText: String
	let knownRightText: String
	let featureRetentionLines: [Substring]
	let knownRightRetentionLines: [Substring]
	let differences: [DifferentialValueDifference]
	let differsOnlyInLaterLazyInstances: Bool
	let differencesBeyondLaterLazyInstances: [DifferentialValueDifference]
	let spentTraversals: [ProbeComparison.SpentTraversal]
	/// The order in which each path creates its objects, or `nil` where the probe doesn’t differ.
	let creationOrders: DifferentialValueCreationOrders?
	let unopenedBuilderTypes: [String]
}

/// A probe's section of a description, as a tree of its lines: the probe's value, then each instance read last.
private struct DescribedProbe {
	/// A description split at its `probe <name>` headings.
	static func sections(of description: String) -> [(heading: Substring, lines: [Substring])] {
		var sections = [(heading: Substring, lines: [Substring])]()
		for line in description.split(separator: "\n", omittingEmptySubsequences: false).dropLast() {
			if line.hasPrefix("probe ") {
				sections.append((line, []))
			} else if !sections.isEmpty {
				sections[sections.count - 1].lines.append(line)
			}
		}
		return sections
	}

	init(_ section: DescribedProbeSection) {
		let allRawLines = section.lines
		name = section.name
		// The order the probe's stamped objects were initialized in is read apart too, once their identities are paired.
		creationOrder = allRawLines.last { $0.hasPrefix(Self.creationOrderPrefix) }.map { line in
			line.dropFirst(Self.creationOrderPrefix.count).split(separator: " ").map { String($0.dropFirst().dropLast()) }
		} ?? []
		// So is how many instances were built that the probe did not meet.
		instancesNotMet = allRawLines.last { $0.hasPrefix(Self.instancesNotMetPrefix) }.map(String.init)
		let rawLines = section.valueLines
		var lines = [DescribedLine]()
		var children = [[Int]]()
		var parents = [Int?]()
		var topLevel = [Int]()
		var firstVisitIndexByToken = [String: Int]()
		var enclosing = [(indent: Int, index: Int)]()
		for rawLine in rawLines {
			let line = DescribedLine(rawLine, isProbeValue: lines.isEmpty)
			let index = lines.count
			while let last = enclosing.last, last.indent >= line.indent {
				enclosing.removeLast()
			}
			if let parent = enclosing.last {
				children[parent.index].append(index)
				parents.append(parent.index)
			} else {
				topLevel.append(index)
				parents.append(nil)
			}
			if let identity = line.identity, !line.isSeen {
				firstVisitIndexByToken[identity] = index
			}
			lines.append(line)
			children.append([])
			enclosing.append((line.indent, index))
		}
		self.lines = lines
		self.children = children
		self.parents = parents
		self.topLevel = topLevel
		self.firstVisitIndexByToken = firstVisitIndexByToken
	}

	/// A child of a line, keyed by its label and how many earlier children have that label.
	struct ChildKey: Hashable {
		let label: String
		let occurrence: Int
	}

	let name: String
	/// The identity of each stamped object the probe met, in the order the objects were initialized
	/// (`Describer.describeCreationOrder()`).
	let creationOrder: [String]
	/// What the line of the creation order starts with.
	static let creationOrderPrefix = "creation order: "
	/// The line that counts the instances built that the probe did not meet (`Describer.describeInstancesNotMet()`), if the
	/// probe met a stamped object.
	let instancesNotMet: String?
	/// What the line of the instances not met starts with.
	static let instancesNotMetPrefix = "instances not met: "
	let lines: [DescribedLine]
	let children: [[Int]]
	/// The line each line lies beneath, or `nil` for a top-level line.
	let parents: [Int?]
	/// The probe's value, then each instance read last.
	let topLevel: [Int]
	/// The line of the first visit of each identity.
	let firstVisitIndexByToken: [String: Int]

	/// The labels from the probe's value to a line, the top-level line named by its text or its label. It is read for a
	/// difference alone, since the paths of every line of a deep description take many times the memory of its lines.
	func path(of index: Int) -> [String] {
		var labels = [String]()
		var current = index
		while let parent = parents[current] {
			labels.append(lines[current].label)
			current = parent
		}
		let topLevelLine = lines[current]
		if let argument = topLevelLine.handedArgument, let instance = firstVisitIndexByToken[topLevelLine.deferredWrapperToken] {
			labels.append(String(argument.dropFirst()))
			return path(of: instance) + labels.reversed()
		}
		labels.append(topLevelLine.label.isEmpty ? String(topLevelLine.text) : topLevelLine.label)
		return labels.reversed()
	}

	func keyedChildren(of index: Int) -> [(key: ChildKey, index: Int)] {
		var occurrences = [String: Int]()
		return children[index].map { childIndex in
			let label = lines[childIndex].label
			let occurrence = occurrences[label, default: 0]
			occurrences[label] = occurrence + 1
			return (ChildKey(label: label, occurrence: occurrence), childIndex)
		}
	}

	/// A line as a difference shows it: a `(seen)` line names where the instance it refers to was first seen.
	/// The identities `scope` judges the creation order of (`DifferentialValueCreationOrderScope`): those reached from the
	/// probe's value through properties their holders build, each followed from its first visit.
	func tokensBuilt(leavingOut labelsNotBuiltByTypeName: [String: Set<String>]) -> Set<String> {
		var firstVisitIndexByToken = [String: Int]()
		for (index, line) in lines.enumerated() where !line.isSeen {
			if let identity = line.identity, firstVisitIndexByToken[identity] == nil {
				firstVisitIndexByToken[identity] = index
			}
		}
		var reached = Set<String>()
		var visited = Set<Int>()
		var pending = [topLevel[0]]
		while let index = pending.popLast() {
			guard visited.insert(index).inserted else { continue }
			let line = lines[index]
			if let identity = line.identity {
				reached.insert(identity)
				if line.isSeen, let firstVisit = firstVisitIndexByToken[identity] {
					pending.append(firstVisit)
				}
			}
			let labelsNotBuilt = labelsNotBuiltByTypeName[line.typeName] ?? []
			for child in children[index] where !labelsNotBuilt.contains(lines[child].label) {
				pending.append(child)
			}
		}
		return reached
	}

	/// The instances that move with a hole's fill (`DifferentialValueHoleFills`), with what they build.
	func tokens(movingWith holeFills: DifferentialValueHoleFills) -> Set<String> {
		var tops = Set<Int>()
		var ancestorTokens = Set<String>()
		for index in lines.indices where !lines[index].isSeen {
			guard let module = holeFills.module(declaring: lines[index].typeName) else { continue }
			var above = parents[index]
			while let candidate = above, holeFills.module(declaring: lines[candidate].typeName) == nil {
				above = parents[candidate]
			}
			guard let holder = above, let holderModule = holeFills.module(declaring: lines[holder].typeName), !(holeFills.modulesSeenByModule[holderModule] ?? [holderModule]).contains(module) else { continue }
			var top = index
			if let holderTypeNames = holeFills.holderTypeNames {
				var path = index
				while let parent = parents[path], !holderTypeNames.contains(lines[parent].typeName) {
					path = parent
				}
				if parents[path] != nil {
					top = path
				}
			} else {
				// The seam body builds the fill after the later siblings of each instance above it that the seam's
				// module builds, so each of those finishes after those siblings too.
				var ancestor = above
				while let candidate = ancestor, !(holeFills.module(declaring: lines[candidate].typeName).map { holeFills.modulesSeenByModule[$0] ?? [$0] } ?? []).contains(module) {
					if let identity = lines[candidate].identity {
						ancestorTokens.insert(identity)
					}
					ancestor = parents[candidate]
				}
			}
			tops.insert(top)
		}
		return tokens(beneath: tops).union(ancestorTokens)
	}

	/// The instances of the types named `typeNames`, with what they build: every instance first described beneath one.
	func tokens(ofTypesNamed typeNames: Set<String>) -> Set<String> {
		tokens(beneath: Set(lines.indices.filter { typeNames.contains(lines[$0].typeName) }))
	}

	/// The instances of lazily instantiated wrappers, each named by a line read last.
	var tokensOfLazyInstances: Set<String> {
		Set(topLevel.dropFirst().filter { lines[$0].handedArgument == nil }.compactMap { lines[$0].identity })
	}

	/// The instances first described at `indices` or beneath them.
	private func tokens(beneath indices: Set<Int>) -> Set<String> {
		var tokens = Set<String>()
		var pending = indices.filter { !lines[$0].isSeen }.sorted()
		var visited = Set<Int>()
		while let index = pending.popLast() {
			guard !lines[index].isSeen, visited.insert(index).inserted else { continue }
			if let identity = lines[index].identity {
				tokens.insert(identity)
			}
			pending.append(contentsOf: children[index])
		}
		return tokens
	}

	func differenceText(of index: Int) -> String {
		let line = lines[index]
		guard line.isSeen, let identity = line.identity else { return String(line.text) }
		let firstVisit = firstVisitIndexByToken[identity].map { ", first at \(path(of: $0).joined(separator: " > "))" } ?? ""
		return "\(line.text.dropLast(DescribedLine.seenSuffix.count)) (seen\(firstVisit))"
	}
}

/// Compares one probe's two descriptions node by node, children by label, pairing the identity each path numbers at
/// a node with the identity the other numbers there.
private struct ProbeComparison {
	init(feature: DescribedProbe, knownRight: DescribedProbe, creationOrderScope: DifferentialValueCreationOrderScope? = nil, judgesInstancesNotMet: Bool) {
		self.feature = feature
		self.knownRight = knownRight
		self.creationOrderScope = creationOrderScope
		self.judgesInstancesNotMet = judgesInstancesNotMet
	}

	/// A compared node at which the probe spent its traversals, on one path or both, so nothing beneath it is compared.
	struct SpentTraversal {
		/// The node's lines on each path, which agree when the probe spent its traversals there on both.
		let difference: DifferentialValueDifference
		/// The path that spent its traversals there, or `nil` for both.
		let path: DifferentialValuePathRole?
	}

	private(set) var differences = [DifferentialValueDifference]()
	private(set) var differencesBeyondLaterLazyInstances = [DifferentialValueDifference]()
	/// The compared nodes at which the probe spent its traversals, in the order the descriptions print them. A node
	/// beneath a difference is not compared, so one there is part of that difference.
	private(set) var spentTraversals = [SpentTraversal]()

	/// Whether the probe's one difference is its creation order, and the feature path only creates instances of lazily
	/// instantiated wrappers later there: every value and every object is the same, as many instances were built that the
	/// probe did not meet, all other objects are initialized in one order, what a lazy instance is built from among them,
	/// and nothing that moved comes before one of them that it follows on the known-right path. A wrapper that returns an
	/// object built outside it describes as one that builds its instance, so such an object counts as the wrapper's
	/// instance here.
	var differsOnlyInLaterLazyInstances: Bool {
		guard createsOnlyLazyInstancesLater else { return false }
		return differences.count == 1 && spentTraversals.isEmpty
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func compare() {
		compareTrees(from: .both(feature.topLevel[0], knownRight.topLevel[0]))
		// An instance read last pairs with the other path's instance of the wrapper its wrapper paired with. One whose
		// wrapper paired with nothing lies beneath a difference already recorded. A line a fixture printed has no
		// wrapper and pairs with nothing.
		let featureDeferredIndexByToken = Dictionary(feature.topLevel.dropFirst().map { (feature.lines[$0].topLevelKey(token: feature.lines[$0].deferredWrapperToken), $0) }, uniquingKeysWith: { first, _ in first })
		let knownRightDeferredIndices = knownRight.topLevel.dropFirst()
		let firstHandedIndex = knownRightDeferredIndices.firstIndex { knownRight.lines[$0].handedArgument != nil } ?? knownRightDeferredIndices.endIndex
		compareDeferred(knownRightDeferredIndices[..<firstHandedIndex], featureIndexByKey: featureDeferredIndexByToken)
		let creationOrder = differenceInCreationOrder()
		if let creationOrder {
			differences.append(creationOrder.difference)
			createsOnlyLazyInstancesLater = creationOrder.movesOnlyLazyInstancesLater
		}
		if judgesInstancesNotMet, feature.instancesNotMet != knownRight.instancesNotMet {
			let absent = DifferentialValueDifference.absent
			differences.append(DifferentialValueDifference(probe: knownRight.name, path: DifferentialValueDifference.instancesNotMetPath, feature: feature.instancesNotMet ?? absent, knownRight: knownRight.instancesNotMet ?? absent))
		}
		// What the builders were handed is described last. Two that make samples of different places, a difference recorded
		// above, are a pair here.
		isComparingHandedArguments = true
		for (featureToken, knownRightToken) in tokensOfDifferentSamples where knownRightTokenByFeatureToken[featureToken] == nil && featureTokenByKnownRightToken[knownRightToken] == nil {
			knownRightTokenByFeatureToken[featureToken] = knownRightToken
			featureTokenByKnownRightToken[knownRightToken] = featureToken
		}
		if creationOrder?.movesOnlyLazyInstancesLater != false, let creationOrderOfAllPairs = differenceInCreationOrder(), !creationOrderOfAllPairs.movesOnlyLazyInstancesLater {
			differencesBeyondLaterLazyInstances.append(creationOrderOfAllPairs.difference)
		}
		compareDeferred(knownRightDeferredIndices[firstHandedIndex...], featureIndexByKey: featureDeferredIndexByToken)
		noteArgumentsOnlyOnePathHands()
		differencesBeyondLaterLazyInstances = differences.filter { !createsOnlyLazyInstancesLater || $0 != creationOrder?.difference } + differencesBeyondLaterLazyInstances
	}

	// MARK: Private

	/// Compares the trees beneath the top-level lines `knownRightIndices`, each with the feature path's line of its partner.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareDeferred(_ knownRightIndices: ArraySlice<Int>, featureIndexByKey: [String: Int]) {
		for knownRightIndex in knownRightIndices {
			let line = knownRight.lines[knownRightIndex]
			if let featureToken = featureTokenByKnownRightToken[line.deferredWrapperToken], let featureIndex = featureIndexByKey[line.topLevelKey(token: featureToken)] {
				compareTrees(from: .both(featureIndex, knownRightIndex))
			}
		}
	}

	private enum NodePair {
		case both(Int, Int)
		case featureOnly(Int)
		case knownRightOnly(Int)
	}

	private let feature: DescribedProbe
	private let knownRight: DescribedProbe
	private let creationOrderScope: DifferentialValueCreationOrderScope?
	/// Whether another count of the instances not met is a difference (`DifferentialValueLimits.countsInstancesNotMet`).
	private let judgesInstancesNotMet: Bool
	/// Whether the creation orders differ, and only in wrappers' instances that the feature path creates later.
	private var createsOnlyLazyInstancesLater = false
	private var knownRightTokenByFeatureToken = [String: String]()
	private var featureTokenByKnownRightToken = [String: String]()
	/// The identities of each two samples of one type that stand for different places, on the feature path and on the
	/// known-right path.
	private var tokensOfDifferentSamples = [(feature: String, knownRight: String)]()
	/// Whether what the builders were handed is being compared, which the describer describes after the rest.
	private var isComparingHandedArguments = false
	/// The known-right identities of the instances whose lines differ only in when the instance was built, a difference
	/// already recorded at that line, which the creation order therefore leaves out.
	private var tokensBuiltAtAnotherTime = Set<String>()

	/// Compares the trees beneath `root` in the order the describer printed them, so that each identity is paired at
	/// its first visit before a reference to it is compared.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareTrees(from root: NodePair) {
		var pairs = [root]
		while let pair = pairs.popLast() {
			switch pair {
			case let .both(featureIndex, knownRightIndex):
				if feature.lines[featureIndex].spendsHandedArgumentTraversals || knownRight.lines[knownRightIndex].spendsHandedArgumentTraversals {
					continue
				}
				let agreement = agreement(featureIndex, knownRightIndex)
				let featureSpends = feature.lines[featureIndex].spendsTraversals
				let knownRightSpends = knownRight.lines[knownRightIndex].spendsTraversals
				if featureSpends || knownRightSpends {
					spentTraversals.append(SpentTraversal(
						difference: difference(at: pair),
						path: featureSpends == knownRightSpends ? nil : featureSpends ? .feature : .knownRight,
					))
				} else {
					switch agreement {
					case .agree:
						pairs += alignedChildren(of: featureIndex, and: knownRightIndex).reversed()
					case .differOnlyInWhenBuilt:
						differences.append(difference(at: pair))
						if let identity = knownRight.lines[knownRightIndex].identity {
							tokensBuiltAtAnotherTime.insert(identity)
						}
						pairs += alignedChildren(of: featureIndex, and: knownRightIndex).reversed()
					case .differ:
						differences.append(difference(at: pair))
					}
				}
			case .featureOnly, .knownRightOnly:
				differences.append(difference(at: pair))
			}
		}
	}

	private enum Agreement {
		case agree
		/// The lines differ only in what the describer writes about when an instance was built, a difference at the
		/// line alone: what lies beneath it, the instance a wrapper's line refers to, and every later reference to
		/// either are compared as usual.
		case differOnlyInWhenBuilt
		case differ
	}

	/// How two lines agree, pairing their identities when both are first visits that agree, or that differ only in
	/// when an instance was built.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func agreement(_ featureIndex: Int, _ knownRightIndex: Int) -> Agreement {
		let featureLine = feature.lines[featureIndex]
		let knownRightLine = knownRight.lines[knownRightIndex]
		switch (featureLine.identity, knownRightLine.identity) {
		case (nil, nil):
			return featureLine.rest == knownRightLine.rest ? .agree : .differ
		case let (featureToken?, knownRightToken?):
			guard featureLine.isSeen == knownRightLine.isSeen else { return .differ }
			if featureLine.isSeen {
				// An instance first met beneath a difference has no partner, and the difference is recorded there.
				if isComparingHandedArguments, knownRightTokenByFeatureToken[featureToken] == nil, featureTokenByKnownRightToken[knownRightToken] == nil {
					return featureLine.rest == knownRightLine.rest ? .agree : .differ
				}
				guard featureLine.restWithoutWhenBuilt == knownRightLine.restWithoutWhenBuilt, knownRightTokenByFeatureToken[featureToken] == knownRightToken else {
					return .differ
				}
				return featureLine.rest == knownRightLine.rest ? .agree : .differOnlyInWhenBuilt
			} else if featureLine.restWithoutWhenBuilt == knownRightLine.restWithoutWhenBuilt {
				knownRightTokenByFeatureToken[featureToken] = knownRightToken
				featureTokenByKnownRightToken[knownRightToken] = featureToken
				return featureLine.rest == knownRightLine.rest ? .agree : .differOnlyInWhenBuilt
			} else {
				if featureLine.restWithoutSampleName == knownRightLine.restWithoutSampleName {
					tokensOfDifferentSamples.append((featureToken, knownRightToken))
				}
				return .differ
			}
		case (_?, nil), (nil, _?):
			return .differ
		}
	}

	/// The children of two lines that agree, paired by key in the known-right path's order, then the feature path's
	/// children it has no child for.
	private func alignedChildren(of featureIndex: Int, and knownRightIndex: Int) -> [NodePair] {
		let featureChildren = feature.keyedChildren(of: featureIndex)
		let knownRightChildren = knownRight.keyedChildren(of: knownRightIndex)
		let featureIndexByKey = Dictionary(uniqueKeysWithValues: featureChildren.map { ($0.key, $0.index) })
		let knownRightKeys = Set(knownRightChildren.map(\.key))
		return knownRightChildren.map { child in
			featureIndexByKey[child.key].map { .both($0, child.index) } ?? .knownRightOnly(child.index)
		} + featureChildren.filter { !knownRightKeys.contains($0.key) }.map { .featureOnly($0.index) }
	}

	/// The difference a node pair shows: each path's line, or `(absent)` where a path has no such node.
	/// Two paths that build equal values initialize the objects the comparison paired in one order. An object paired
	/// with nothing lies beneath a difference already recorded, and an object whose line differs only in when it was
	/// built is that difference, so either is left out on both paths, so that one early build stays one difference.
	/// Each object is named by its identity on the known-right path.
	private func differenceInCreationOrder() -> (difference: DifferentialValueDifference, movesOnlyLazyInstancesLater: Bool)? {
		let judged = creationOrderScope?.labelsNotBuiltByTypeName.map(knownRight.tokensBuilt(leavingOut:))
		let typeNamesLeftOut = creationOrderScope?.typeNamesLeftOut ?? []
		let tokensLeftOut = (typeNamesLeftOut.isEmpty ? [] : knownRight.tokens(ofTypesNamed: typeNamesLeftOut))
			.union(creationOrderScope?.holeFills.map(knownRight.tokens(movingWith:)) ?? [])
		let featureOrder = feature.creationOrder.compactMap { knownRightTokenByFeatureToken[$0] }.filter { !tokensBuiltAtAnotherTime.contains($0) && judged?.contains($0) != false && !tokensLeftOut.contains($0) }
		let paired = Set(featureOrder)
		let knownRightOrder = knownRight.creationOrder.filter(paired.contains)
		let featureOrderOfBoth = featureOrder.filter(Set(knownRightOrder).contains)
		guard featureOrderOfBoth != knownRightOrder else { return nil }
		func line(_ order: [String]) -> String {
			DescribedProbe.creationOrderPrefix + order.map { "<\($0)>" }.joined(separator: " ")
		}
		return (
			difference: DifferentialValueDifference(probe: knownRight.name, path: DifferentialValueDifference.creationOrderPath, feature: line(featureOrderOfBoth), knownRight: line(knownRightOrder)),
			movesOnlyLazyInstancesLater: feature.instancesNotMet == knownRight.instancesNotMet && Self.order(featureOrderOfBoth, movesOnly: knownRight.tokensOfLazyInstances, laterThan: knownRightOrder),
		)
	}

	/// Every object of each path in the order in which it is created, those of the known-right path by the feature path’s
	/// identity of the object each pairs with.
	var creationOrders: DifferentialValueCreationOrders {
		DifferentialValueCreationOrders(
			feature: feature.creationOrder,
			knownRight: knownRight.creationOrder.compactMap { featureTokenByKnownRightToken[$0] },
			lazyInstances: Set(knownRight.tokensOfLazyInstances.compactMap { featureTokenByKnownRightToken[$0] }),
		)
	}

	/// Notes each argument that one path alone hands the builder of two paired instances. `compareDeferred(_:featureIndexByKey:)`
	/// reads only the arguments that both hand it.
	private mutating func noteArgumentsOnlyOnePathHands() {
		func argumentKeys(of probe: DescribedProbe, tokenOnKnownRightPath: (String) -> String?) -> [(key: String, index: Int)] {
			probe.topLevel.dropFirst().filter { probe.lines[$0].handedArgument != nil }.compactMap { index in
				tokenOnKnownRightPath(probe.lines[index].deferredWrapperToken).map { (probe.lines[index].topLevelKey(token: $0), index) }
			}
		}
		let featureArguments = argumentKeys(of: feature) { knownRightTokenByFeatureToken[$0] }
		let knownRightArguments = argumentKeys(of: knownRight) { featureTokenByKnownRightToken[$0] == nil ? nil : $0 }
		let featureKeys = Set(featureArguments.map(\.key))
		let knownRightKeys = Set(knownRightArguments.map(\.key))
		differencesBeyondLaterLazyInstances += knownRightArguments.filter { !featureKeys.contains($0.key) }.map { difference(at: .knownRightOnly($0.index)) }
		differencesBeyondLaterLazyInstances += featureArguments.filter { !knownRightKeys.contains($0.key) }.map { difference(at: .featureOnly($0.index)) }
	}

	/// Whether `order` is `earlierOrder` with some of `movableTokens` moved to a later place: the tokens that may not move
	/// have one order, and each of the others follows at least as many of them as before. Two movable tokens that change
	/// places are the earlier one moved later.
	private static func order(_ order: [String], movesOnly movableTokens: Set<String>, laterThan earlierOrder: [String]) -> Bool {
		func countsBefore(in order: [String]) -> [String: Int] {
			var fixedTokenCount = 0
			var counts = [String: Int]()
			for token in order {
				if movableTokens.contains(token) {
					counts[token] = fixedTokenCount
				} else {
					fixedTokenCount += 1
				}
			}
			return counts
		}
		guard order.filter({ !movableTokens.contains($0) }) == earlierOrder.filter({ !movableTokens.contains($0) }) else { return false }
		let countsInOrder = countsBefore(in: order)
		return countsBefore(in: earlierOrder).allSatisfy { token, count in countsInOrder[token, default: 0] >= count }
	}

	private func difference(at pair: NodePair) -> DifferentialValueDifference {
		let absent = DifferentialValueDifference.absent
		return switch pair {
		case let .both(featureIndex, knownRightIndex):
			DifferentialValueDifference(probe: knownRight.name, path: knownRight.path(of: knownRightIndex), feature: feature.differenceText(of: featureIndex), knownRight: knownRight.differenceText(of: knownRightIndex))
		case let .featureOnly(featureIndex):
			DifferentialValueDifference(probe: knownRight.name, path: feature.path(of: featureIndex), feature: feature.differenceText(of: featureIndex), knownRight: absent)
		case let .knownRightOnly(knownRightIndex):
			DifferentialValueDifference(probe: knownRight.name, path: knownRight.path(of: knownRightIndex), feature: absent, knownRight: knownRight.differenceText(of: knownRightIndex))
		}
	}
}

// MARK: - Assertion

/// Records an `Issue` for each difference between what the feature path and the known-right path build for
/// `probes`, except those equal to one of `exemptions`, with both descriptions, and throws when a probe spends its
/// `limits`' traversals at a node no exemption accepts. Use it beside a full `==` comparison of the generated code: a
/// value the feature path builds differently is a defect the code comparison can pass.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
func expectDifferentialValuesAgree(
	feature: DifferentialValuePath,
	knownRight: DifferentialValuePath,
	probes: [DifferentialValueProbe],
	exempting exemptions: [DifferentialValueDifference] = [],
	limits: DifferentialValueLimits = DifferentialValueLimits(),
	filesToDelete: inout [URL],
	sourceLocation: SourceLocation = #_sourceLocation,
) async throws {
	guard let comparison = try await DifferentialValueOracle.compare(feature: feature, knownRight: knownRight, probes: probes, exempting: exemptions, limits: limits, filesToDelete: &filesToDelete) else { return }
	for difference in comparison.differences {
		Issue.record(
			"The feature path builds other values than the known-right path for \(difference)\n\(comparison.report)",
			sourceLocation: sourceLocation,
		)
	}
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension DifferentialValuePath {
	/// The modules of a multi-module test, `modules`, each with the fixture files `executeSafeDIToolMultiModuleTest` wrote
	/// for it and the files `output` holds that the tool generated for it.
	init(output: MultiModuleTestOutput, modules: [ModuleFixture]) throws {
		try self.init(modules: modules.map { module in
			let sourceDirectory = output.fixtureRoot.appendingPathComponent(module.packageName).appendingPathComponent("Sources").appendingPathComponent(module.name)
			var fixtureFiles = [String: String]()
			for fileName in try FileManager.default.contentsOfDirectory(atPath: sourceDirectory.path) where fileName.hasSuffix(".swift") {
				fixtureFiles[fileName] = try String(contentsOf: sourceDirectory.appendingPathComponent(fileName), encoding: .utf8)
			}
			return DifferentialValueModule(
				name: module.name,
				packageName: module.packageName,
				dependencyModuleNames: module.dependencies,
				fixtureFiles: fixtureFiles,
				generatedFiles: output.modules[module.name]?.generatedFiles ?? [:],
				swiftLanguageMode: module.compilerSettings.swiftLanguageMode,
			)
		})
	}
}

// MARK: - Graph fuzzer

extension DifferentialValuePath {
	/// One module holding a fuzzer graph's fixture, with its files named as `executeSafeDIToolTest` names them, and
	/// the files the tool generated for it; or, for a graph split across modules, each of its modules, with the
	/// generated files keyed by the module's name.
	init(fixture: GraphFuzzerFixture, generatedFiles: [String: String]) {
		guard let fileModules = fixture.modules else {
			// In the seam module's package, as the oracle compiles a graph in one module, so that `package` compiles.
			self.init(modules: [DifferentialValueModule(
				name: standaloneVerificationModuleName,
				packageName: GraphFuzzerModule.seamModule.packageName,
				fixtureFiles: Dictionary(uniqueKeysWithValues: zip(fixture.fileNames, fixture.swiftFileContent)),
				generatedFiles: generatedFiles,
			)])
			return
		}
		let presentModules = Set(fileModules)
		let modulesWithoutPackage = fixture.modulesOmittingPackageName
		let fileNames = fixture.fileNames
		self.init(modules: GraphFuzzerModule.allCases.filter(presentModules.contains).map { module in
			DifferentialValueModule(
				name: module.name,
				// A module without a package compiles without `-package-name`, as the oracle compiles it.
				packageName: modulesWithoutPackage.contains(module) ? nil : module.packageName,
				dependencyModuleNames: module.dependencies.filter(presentModules.contains).map(\.name),
				fixtureFiles: Dictionary(uniqueKeysWithValues: fileModules.indices.filter { fileModules[$0] == module }.map { (fileNames[$0], fixture.swiftFileContent[$0]) }),
				generatedFiles: Dictionary(uniqueKeysWithValues: generatedFiles.compactMap { fileName, contents in
					fileName.hasPrefix(module.name + "/") ? (String(fileName.dropFirst(module.name.count + 1)), contents) : nil
				}),
			)
		})
	}
}

extension GraphFuzzerFixture {
	/// A probe constructing each root of the graph, in declaration order, then one calling the generated `mock()` of
	/// each mocked type whose parameters, if it has any, all have default values, in file name order, followed, for a
	/// `.public` type that takes `name: String? = …`, by one passing it a value (`publicMockTypesTakingOwnOptionalName`).
	/// A mock with a required parameter has no probe here: `requiredParameterMockProbes(generatedFiles:)` has them.
	/// A root's `spellSeamBuilder`, `spellHostBuilder` and `aliasSeamBuilder`, instantiators whose types forward a value,
	/// each get a probe calling it with a sample value of its own, so that the seam's tree beneath, and the seam call's
	/// arguments, are judged too.
	func differentialValueProbes(generatedFiles: [String: String]) -> [DifferentialValueProbe] {
		var probes = [DifferentialValueProbe]()
		let spelledType = swiftFileContent.lazy.flatMap(GraphFuzzerSourceLine.lines).compactMap { line -> String? in
			guard case let .property(attribute, label, type) = line, attribute == "@Forwarded", label == GraphFuzzerSpelling.label else { return nil }
			return type
		}.first
		let spelledSample = spelledType.flatMap(GraphFuzzerSpelling.spelling(ofType:))?.sampleExpression(prefix: typeNamePrefix)
		for content in swiftFileContent {
			var previousAttributeDeclaresRoot = false
			var rootName: String?
			for line in GraphFuzzerSourceLine.lines(of: content) {
				switch line {
				case let .instantiableAttribute(arguments):
					previousAttributeDeclaresRoot = arguments.contains("isRoot: true")
					rootName = nil
				case let .typeDeclaration(name):
					if previousAttributeDeclaresRoot {
						probes.append(DifferentialValueProbe("\(name)()"))
						rootName = name
					}
					previousAttributeDeclaresRoot = false
				case let .property(_, label, _):
					previousAttributeDeclaresRoot = false
					guard let rootName else { continue }
					switch label {
					case "spellSeamBuilder", "spellHostBuilder":
						if let spelledSample {
							probes.append(DifferentialValueProbe("\(rootName)().\(label).instantiate(\(spelledSample))"))
						}
					case "aliasSeamBuilder":
						probes.append(DifferentialValueProbe("\(rootName)().\(label).instantiate(\(typeNamePrefix)AliasValue())"))
					case "proofHostBuilder":
						// The host's forwarded values, each a plain type's instance: the one value, or a tuple of them in
						// label order, as `ForwardedProperties` spells them.
						let hostName = rootName.hasSuffix("ProofOtherRoot") ? "ProofOtherHost" : "ProofHost"
						let samples = forwardedProperties(ofTypeNamed: typeNamePrefix + hostName).sorted { $0.label < $1.label }.map { property in
							(label: property.label, value: Self.sampleExpression(ofForwardedType: property.type))
						}
						// A host whose values are all received rather than forwarded is built through an instantiator that takes nothing.
						let argument = samples.isEmpty ? "" : samples.count == 1 ? samples[0].value : "(\(samples.map { "\($0.label): \($0.value)" }.joined(separator: ", ")))"
						probes.append(DifferentialValueProbe("\(rootName)().\(label).instantiate(\(argument))"))
					default:
						continue
					}
				case .instantiateMethod, .other:
					previousAttributeDeclaresRoot = false
				}
			}
		}
		if let probe = handWrittenRetentionProbe(generatedFiles: generatedFiles) ?? publicMockHandWrittenRetentionProbe(generatedFiles: generatedFiles) {
			probes.append(probe)
		}
		if let probe = publicMockUnbuildableValueProbe(generatedFiles: generatedFiles) {
			probes.append(probe)
		}
		if let probe = publicMockOuterFulfillerProbe(generatedFiles: generatedFiles) {
			probes.append(probe)
		}
		let mockFileSuffix = "+SafeDIMock.swift"
		let typesTakingOwnOptionalName = publicMockTypesTakingOwnOptionalName
		for (fileName, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) where fileName.hasSuffix(mockFileSuffix) && GraphFuzzerMockOverrides.takesNoRequiredParameter(contents) {
			// A split graph's generated files are keyed by their module's name.
			let mockedType = String(fileName.dropLast(mockFileSuffix.count).split(separator: "/").last ?? "")
			probes.append(DifferentialValueProbe("\(mockedType).mock()"))
			if typesTakingOwnOptionalName.contains(mockedType) {
				probes.append(DifferentialValueProbe("\(mockedType).mock(name: \"probe\")"))
			}
		}
		return probes
	}

	/// The probes that call each generated mock with a required parameter, each required parameter a sample of its type
	/// (`GraphFuzzerSampleValues`) named by the parameter, each public mock another module calls, and the mocks that require
	/// a parameter of a type without a sample, which nothing calls.
	/// `differentialValueProbes(generatedFiles:)` leaves both out, since the corpora's own oracles pair such a mock with a
	/// mirror; release acceptance has two releases to compare and calls them.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func requiredParameterMockProbes(generatedFiles: [String: String]) -> (probes: [DifferentialValueProbe], mocksWithoutSamples: [String]) {
		let mockFileSuffix = "+SafeDIMock.swift"
		// A public mock for other modules' release builds is no conditional code, so it stands in the type's own file.
		let ownFileSuffix = "+SafeDI.swift"
		var publicMockParametersByTypeName = [String: [GraphFuzzerMirrorProperty]]()
		for (fileName, contents) in generatedFiles where contents.contains("public static func mock(") {
			for suffix in [mockFileSuffix, ownFileSuffix] where fileName.hasSuffix(suffix) {
				let mockedType = String(fileName.dropLast(suffix.count).split(separator: "/").last ?? "")
				publicMockParametersByTypeName[mockedType] = GraphFuzzerMockOverrides.requiredParameters(contents)
			}
		}
		let samples = GraphFuzzerSampleValues(fixture: self, model: GraphFuzzerMockMirrorModel(fixture: self, readsExistentialAndQualifiedSpellings: true), includesGraphsSplitAcrossModules: true, publicMockParametersByTypeName: publicMockParametersByTypeName)
		var probes = [DifferentialValueProbe]()
		var mocksWithoutSamples = [String]()
		for (fileName, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) where fileName.hasSuffix(mockFileSuffix) && !GraphFuzzerMockOverrides.takesNoRequiredParameter(contents) || fileName.hasSuffix(ownFileSuffix) && contents.contains("public static func mock(") {
			// A split graph's generated files are keyed by their module's name.
			let mockedType = String(fileName.dropLast(fileName.hasSuffix(ownFileSuffix) ? ownFileSuffix.count : mockFileSuffix.count).split(separator: "/").last ?? "")
			let arguments = GraphFuzzerMockOverrides.requiredParameters(contents).map { parameter in
				// An `@autoclosure` parameter takes what its function returns.
				let returnType = parameter.type.contains("@autoclosure") ? GraphFuzzerSampleValues.functionSignature(of: parameter.type)?.returnType : nil
				return samples.expression(ofType: returnType ?? parameter.type, named: parameter.label).map { "\(parameter.label): \($0)" }
			}
			if arguments.allSatisfy({ $0 != nil }) {
				probes.append(DifferentialValueProbe("\(mockedType).mock(\(arguments.compactMap(\.self).joined(separator: ", ")))"))
			} else {
				mocksWithoutSamples.append(mockedType)
			}
		}
		return (probes, mocksWithoutSamples)
	}

	/// A probe calling each generated mock that takes values its tree receives only if available, with a sample of every
	/// such value it can be handed and of each parameter it requires, each sample named by its parameter, so that an
	/// override that reaches no receiver, or a receiver handed the required value in its place, differs. A probe's name
	/// lists what it hands, so two releases' probes are compared where both mocks take the same.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func optionalOverrideProbes(generatedFiles: [String: String]) -> [DifferentialValueProbe] {
		let samples = GraphFuzzerSampleValues(fixture: self, model: GraphFuzzerMockMirrorModel(fixture: self, readsExistentialAndQualifiedSpellings: true), includesGraphsSplitAcrossModules: true)
		let mockFileSuffix = "+SafeDIMock.swift"
		return generatedFiles.sorted { $0.key < $1.key }.filter { $0.key.hasSuffix(mockFileSuffix) }.compactMap { fileName, contents in
			let optionalValues = GraphFuzzerMockOverrides.overrideFields(contents).filter(GraphFuzzerMockOverrides.isOnlyIfAvailableOverride).compactMap { field in
				samples.expression(ofType: field.type, named: field.label).flatMap { $0 == "nil" ? nil : (label: field.label, sample: $0) }
			}
			let requiredParameters = GraphFuzzerMockOverrides.requiredParameters(contents)
			let requiredValues = requiredParameters.compactMap { parameter -> (label: String, sample: String)? in
				// An argument of an autoclosure is the value the closure returns.
				let argumentType = parameter.type.contains("@autoclosure") ? GraphFuzzerSampleValues.functionSignature(of: parameter.type)?.returnType : parameter.type
				return argumentType.flatMap { samples.expression(ofType: $0, named: parameter.label) }.map { (label: parameter.label, sample: $0) }
			}
			guard !optionalValues.isEmpty, requiredValues.count == requiredParameters.count else { return nil }
			let mockedType = String(fileName.dropLast(mockFileSuffix.count))
			let overrides = "safeDIOverrides: .init(\(optionalValues.map { "\($0.label): \($0.sample)" }.joined(separator: ", ")))"
			return DifferentialValueProbe(
				name: "\(mockedType).mock(\((requiredValues.map { "\($0.label):" } + ["safeDIOverrides:"] + optionalValues.map { "\($0.label):" }).joined(separator: " ")))",
				expression: "\(mockedType).mock(\((requiredValues.map { "\($0.label): \($0.sample)" } + [overrides]).joined(separator: ", ")))",
				knownRightExpression: nil,
			)
		}
	}

	/// What the name of the probe that builds the seam corpus's `RetainHome` through a hand-written builder ends with,
	/// which `GraphFuzzerRetentionCounts.judgedThroughHandWrittenBuilder` reads.
	static let handWrittenBuilderProbeNameSuffix = " built through a hand-written builder"

	/// A probe building `RetainHome`, the seam of `GraphFuzzerGenerator`'s retention draw, through a builder written by
	/// hand that reads nothing, beside the inline build of the same tree, `RetainRoot().retainHome`, so that the retention
	/// oracle judges what a hand-written builder keeps alive. The root only the inline build makes is not counted as an
	/// instance the probe did not meet (`differentialValue(heldBy:_:)`). `nil` when the graph has no such seam, when its
	/// fill reads a value, which a builder that reads nothing cannot hand it (a value it is forwarded is the place's, which
	/// the builder takes), or when no readable initializer of the seam takes the builder.
	///
	/// The probe calls the readable initializer, which every seam module of the corpus generates, as a person does, and
	/// writes the builder as its type takes it: `{ RetainLive() }` where the type is a closure that takes nothing, `() -> T`
	/// or `@Sendable () -> T` (the builder takes a builder struct, which the readable initializer makes from it), and
	/// `{ ticket in RetainLive(retainTicket: ticket) }` otherwise, where it is a wrapper's `Builder` (the place is held in
	/// an erased instantiator that forwards `retainTicket`). A readable initializer of another form leaves the probe
	/// uncompiled, and every graph that has it fails as `valueComparatorCouldNotDescribeGraph`, rather than the probe
	/// dropping out. The long run pins how many
	/// graphs the probe judged (`GraphFuzzerRetentionCounts.judgedThroughHandWrittenBuilder`).
	private func handWrittenRetentionProbe(generatedFiles: [String: String]) -> DifferentialValueProbe? {
		let homeName = typeNamePrefix + "RetainHome"
		let liveName = typeNamePrefix + "RetainLive"
		var liveReadsValue = false
		var declaresHome = false
		for content in swiftFileContent {
			var typeName: String?
			for line in GraphFuzzerSourceLine.lines(of: content) {
				switch line {
				case let .typeDeclaration(name):
					typeName = name
					declaresHome = declaresHome || name == homeName
				case let .property(attribute, _, _) where typeName == liveName:
					// A value `RetainLive` is forwarded is what the place hands it, which the hand-written builder takes too: not a read.
					if attribute != "@Forwarded" {
						liveReadsValue = true
					}
				case .instantiableAttribute, .instantiateMethod, .property, .other:
					break
				}
			}
		}
		let initializerPrefix = "public convenience init("
		guard declaresHome, !liveReadsValue,
		      let homeFile = generatedFiles.first(where: { $0.key.hasSuffix("/\(homeName)+SafeDI.swift") })?.value,
		      let initializerLine = homeFile.split(separator: "\n").lazy.map({ $0.trimmingCharacters(in: .whitespaces) }).first(where: { $0.hasPrefix(initializerPrefix) && !$0.hasPrefix(initializerPrefix + "__safeDI_") }),
		      // A label equal to another parameter's ends with `_`.
		      let separator = initializerLine.range(of: "Builder_*: ", options: .regularExpression)
		else { return nil }
		let label = initializerLine[initializerLine.index(initializerLine.startIndex, offsetBy: initializerPrefix.count)..<initializerLine.index(separator.upperBound, offsetBy: -2)]
		let parameterType = initializerLine[separator.upperBound...]
		let takesNothing = parameterType.hasPrefix("@escaping () -> ") || parameterType.hasPrefix("@escaping @Sendable () -> ")
		// Otherwise the builder is of a wrapper's `Builder` type, which takes the value the place forwards, as `RetainLive` does.
		let builder = if takesNothing {
			"{ \(liveName)() }"
		} else {
			"{ ticket in \(liveName)(retainTicket: ticket) }"
		}
		return DifferentialValueProbe(
			name: homeName + Self.handWrittenBuilderProbeNameSuffix,
			expression: "\(homeName)(\(label): \(builder))",
			knownRightExpression: "differentialValue(heldBy: \(typeNamePrefix)RetainRoot()) { $0.retainHome }",
		)
	}

	/// A probe building `RetainHome`, the public mock of `GraphFuzzerPublicMockDraw`'s retention draw, through its `mock()`
	/// with a builder written by hand that reads nothing, `{ RetainLive() }`, beside the known-right path's
	/// `RetainApp.mock().retainHome`, which fills the place inline; `nil` when the graph has no such mock, when its fill reads a value,
	/// or when `mock()` keeps the builder over its enum, which a person's builder would have to take. The probe takes the
	/// seam's probe name (`handWrittenBuilderProbeNameSuffix`), so the long run counts it with the seam's.
	private func publicMockHandWrittenRetentionProbe(generatedFiles: [String: String]) -> DifferentialValueProbe? {
		let homeName = typeNamePrefix + "RetainHome"
		let liveName = typeNamePrefix + "RetainLive"
		var liveReadsValue = false
		var declaresHome = false
		for content in swiftFileContent {
			var typeName: String?
			for line in GraphFuzzerSourceLine.lines(of: content) {
				switch line {
				case let .typeDeclaration(name):
					typeName = name
					declaresHome = declaresHome || name == homeName
				case .property where typeName == liveName:
					liveReadsValue = true
				case .instantiableAttribute, .instantiateMethod, .property, .other:
					break
				}
			}
		}
		guard declaresHome, !liveReadsValue,
		      let label = GraphFuzzerPublicMockBuilders.labelsTakingNothing(of: homeName, in: generatedFiles).first
		else { return nil }
		return DifferentialValueProbe(
			name: homeName + Self.handWrittenBuilderProbeNameSuffix,
			expression: "\(homeName).mock(\(label): { \(liveName)() })",
			knownRightExpression: "differentialValue(heldBy: \(typeNamePrefix)RetainApp.mock()) { $0.retainHome }",
		)
	}

	/// The `.public` types of the public mock corpus that build through their initializer and take its optional-typed
	/// default `name: String? = …`, each of whose mocks taking no required parameter a probe calls with a value of its own,
	/// `mock(name: "probe")`: both paths take it as a parameter of `mock()`, the public mock as the internal mock does,
	/// whatever the type's isolation and whether it builds anything. A public mock that held the default in
	/// `SafeDIOverrides`, as it once did for a type on no actor that builds a dependency
	/// (`GraphFuzzerPublicMockDrawFeature.ownOptionalDefaultOnNonisolatedTypeThatBuilds`), does not compile the call:
	/// with that placement restored, seeds 10, 25 and 31 fail as `valueComparatorCouldNotDescribeGraph`.
	private var publicMockTypesTakingOwnOptionalName: Set<String> {
		var typeNames = Set<String>()
		for content in swiftFileContent {
			var pendingArguments: String?
			var current: (name: String, arguments: String, readsInitializer: Bool)?
			for rawLine in content.split(separator: "\n") {
				let line = rawLine.trimmingCharacters(in: .whitespaces)
				defer {
					pendingArguments = line.hasPrefix("@Instantiable") ? line : nil
				}
				if let arguments = pendingArguments, let classRange = line.range(of: "final class ") {
					current = (String(line[classRange.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" }), arguments, true)
				} else if let type = current, type.readsInitializer, line.contains("init(") {
					// The type's initializer, the first `init(` beneath its declaration.
					current?.readsInitializer = false
					if type.arguments.contains("generateMock: .public"), !type.arguments.contains("customMockName:"), line.contains("(name: String? = ") || line.contains(", name: String? = ") {
						typeNames.insert(type.name)
					}
				}
			}
		}
		return typeNames
	}

	/// A probe calling the generated `mock()` of `UnbuildableScreen`, the consumer the public mock corpus's draw of a value a
	/// mock cannot build declares (`GraphFuzzerPublicMockDrawFeature.unbuildableValuePublicMockCall`), with a value of its
	/// own: that `mock()` takes the value as a required parameter, so no other probe calls it, and the probe compares what
	/// each path hands `UnbuildableCache`, which a call of a tier that omits the value would leave `nil`. The value is
	/// `UnbuildableFilter`'s, or an array literal where the draw spells the value's type
	/// `GraphFuzzerPublicMockDraw.unreadableUnbuildableValueType`, whose graph the tool accepts only with the omission walk
	/// broken. `nil` when the graph has no such consumer, or the tool generated no mock of it.
	private func publicMockUnbuildableValueProbe(generatedFiles: [String: String]) -> DifferentialValueProbe? {
		let screenName = typeNamePrefix + "UnbuildableScreen"
		guard generatedFiles.keys.contains(where: { $0 == "\(screenName)+SafeDIMock.swift" || $0.hasSuffix("/\(screenName)+SafeDIMock.swift") }) else { return nil }
		let isUnreadable = swiftFileContent.contains { $0.contains("let unbuildableFilter: \(GraphFuzzerPublicMockDraw.unreadableUnbuildableValueType)\n") }
		let value = isUnreadable ? "[1, 2, 3]" : "\(typeNamePrefix)UnbuildableFilter()"
		return DifferentialValueProbe("\(screenName).mock(unbuildableFilter: \(value))")
	}

	/// A probe calling the generated `mock()` of `OuterScreen`, the consumer the public mock corpus's draw of a dependency
	/// only the calling module can construct declares (`GraphFuzzerPublicMockDrawFeature.outerFulfillerPublicMockCall`), with
	/// the `outerLabel` it takes as a required parameter, so that no other probe calls it: the probe compares whether each
	/// path hands `OuterAlpha` and `OuterBeta` one `OuterClock`. `nil` when the graph has no such consumer, or the tool
	/// generated no mock of it.
	private func publicMockOuterFulfillerProbe(generatedFiles: [String: String]) -> DifferentialValueProbe? {
		let screenName = typeNamePrefix + "OuterScreen"
		guard generatedFiles.keys.contains(where: { $0 == "\(screenName)+SafeDIMock.swift" || $0.hasSuffix("/\(screenName)+SafeDIMock.swift") }) else { return nil }
		return DifferentialValueProbe("\(screenName).mock(outerLabel: \"probe\")")
	}

	/// A value of `type`, a plain type a host forwards, the same in every run: a standard type's fixed value, or the
	/// plain type's own instance.
	private static func sampleExpression(ofForwardedType type: String) -> String {
		switch type {
		case "Swift.Int":
			"0"
		case "Swift.String":
			"\"\""
		case "Foundation.Date":
			"Foundation.Date(timeIntervalSinceReferenceDate: 0)"
		case "Foundation.UUID":
			"Foundation.UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))"
		default:
			"\(type)()"
		}
	}

	/// The `@Forwarded` properties of the type named `typeName`, in declaration order.
	private func forwardedProperties(ofTypeNamed typeName: String) -> [(label: String, type: String)] {
		var properties = [(label: String, type: String)]()
		for content in swiftFileContent {
			var isInType = false
			for line in GraphFuzzerSourceLine.lines(of: content) {
				switch line {
				case let .typeDeclaration(name):
					isInType = name == typeName
				case let .property(attribute, label, type) where isInType && attribute == "@Forwarded":
					properties.append((label, type))
				case .instantiableAttribute, .instantiateMethod, .property, .other:
					break
				}
			}
		}
		return properties
	}
}
