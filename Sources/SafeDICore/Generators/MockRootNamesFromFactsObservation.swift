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

/// What a test observes of a mock root's names read from per-type facts beside the names read today from its whole world
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:)`,
/// `UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`), where it sets `observer`: the oracle
/// that every fact replacing a world read must keep empty.
///
/// The mock worlds' pre-pass (`DependencyTreeGenerator.mockWorldsSharing(graphs:unbuiltMockRoots:treeMockRootsNamedFromWorld:treeRootRefusals:promotedReceivedByType:flatParameterMockDefaults:cycleEdges:sendableConfigurationTypeNames:actorScan:sendableConfigurations:)`)
/// hands it one report per module, once every root left unbuilt is named and before any root is lowered. Only a test sets
/// it; unset, the pre-pass makes no projection.
public enum MockRootNamesFromFactsObservation {
	/// Handed the report of each module's mock worlds' pre-pass, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockRootNamesFromFactsReport) -> Void>?
}

/// A mock root's names as plain strings, so that two ways of naming a root are compared for meaning through this
/// projection alone, never through a synthesized `==` of a type that carries diagnostic payload. Every list is in
/// declaration or build order where the names have one, and sorted otherwise, so no order of a `Set` or a `Dictionary`
/// reaches it.
public struct MockRootNamesProjection: Equatable, Sendable {
	/// The parameters of `mock()` before its overrides, in the order `mock()` declares them (`MockLowering.RootSignature.parameters`),
	/// each `<kind> <label>: <type as mock() declares it>`, then ` = <default>` where it has one, then ` named <name>`, the
	/// name `mock()` binds it under.
	public var flatParameters: [String]
	/// The children the root's level builds, in build order, each `<label>: <type>`.
	public var childrenInBuildOrder: [String]
	/// What the root's tree receives from above it (`MockRootParameterInputs.receivedProperties`), sorted.
	public var receivedProperties: [String]
	/// Of those, what some receiver requires, sorted.
	public var requiredReceivedProperties: [String]
	/// Of those, what every receiver receives only if available, unwrapped, sorted.
	public var onlyIfAvailableUnwrappedReceivedProperties: [String]
	/// The receives only if available the mock passes `nil` (`MockReceivesPassedNil`), sorted.
	public var receivesPassedNil: [String]
	/// The names the root's level binds apart from their labels (`MockLowering.RootLevelNames.namesApart`), each
	/// `<label>: <type> as <name>`, sorted.
	public var namesApart: [String]
	/// The names the level's property nodes are bound under, sorted.
	public var propertyNodeBindingNames: [String]
	/// The names apart the level's aliases are bound under, sorted.
	public var aliasBindingNamesApart: [String]
	/// The name a receive of each label and type is handed where `mock()` names its parameter or override apart
	/// (`MockLowering.RootSignature.renamesByLabelAndType`), each `<label>: <type> as <name>`, sorted.
	public var renames: [String]
	/// What the root binds before its nodes (`UnbuiltMockRootNames.rootBindings`), in the order its records read them.
	public var rootBindings: [String]
	/// The names the root's tree declares `@escaping` (`MockLowering.RootSignature.typesDeclaredEscaping`), sorted.
	public var typesDeclaredEscaping: [String]
	/// The members of the root's loops of builders its level binds no wrapper of (`UnbuiltMockRoot.loopMembersBoundNowhere`),
	/// sorted.
	public var loopMembersBoundNowhere: [String]
	/// The properties of the property nodes at the root's level of the tree's names (`ScopeGenerator.MockTreeNames.rootProperties`), in order.
	public var treeRootProperties: [String]
	/// The mocked type's own dependencies the mock cannot build (`MockTreeNames.mockedTypeUncoveredDependencies`), in its
	/// declaration order, each `<label>: <type> instantiates <type>`.
	public var mockedTypeUncoveredDependencies: [String]
	/// Every dependency the mock cannot build (`MockTreeNames.uncoveredDependencies`), in the order the tree's walk first
	/// meets it, each `<label>: <type> instantiates <type>`, then whether it is hidden where referenced, whether a type built
	/// in a `@Sendable` builder function instantiates it, and the types that create it, in order.
	public var uncoveredDependencies: [String]
	/// The labels the tree's builder functions declare (`MockTreeNames.namesDeclaredInBuilderFunctions`) that the root can
	/// ask about, sorted: every one for a type that generates its dependency tree, else those with an underscore
	/// (`MockWorldsTreeNameLists.canBeAsked(_:)`).
	public var namesDeclaredInBuilderFunctions: [String]
	/// The names of the tree's builder functions (`MockTreeNames.builderFunctionNames`), sorted, for a type that generates
	/// its dependency tree, the one kind of root that asks about them; empty for any other.
	public var builderFunctionNames: [String]
	/// What the tree instantiates only if available that nothing fulfills, outside every `@Sendable` builder function
	/// (`MockTreeNames.unavailableDependencyProperties`), in the order the tree's walk first meets them.
	public var unavailableDependencyProperties: [String]
	/// The sites of holes at the root's level (`MockTreeNames.rootHoleSiteProperties`), in order.
	public var rootHoleSiteProperties: [String]

	/// Each field, named, in the order `differences(from:ofMockedType:)` compares them.
	public var fields: [(name: String, values: [String])] {
		[
			("flatParameters", flatParameters),
			("childrenInBuildOrder", childrenInBuildOrder),
			("receivedProperties", receivedProperties),
			("requiredReceivedProperties", requiredReceivedProperties),
			("onlyIfAvailableUnwrappedReceivedProperties", onlyIfAvailableUnwrappedReceivedProperties),
			("receivesPassedNil", receivesPassedNil),
			("namesApart", namesApart),
			("propertyNodeBindingNames", propertyNodeBindingNames),
			("aliasBindingNamesApart", aliasBindingNamesApart),
			("renames", renames),
			("rootBindings", rootBindings),
			("typesDeclaredEscaping", typesDeclaredEscaping),
			("loopMembersBoundNowhere", loopMembersBoundNowhere),
			("treeRootProperties", treeRootProperties),
			("mockedTypeUncoveredDependencies", mockedTypeUncoveredDependencies),
			("uncoveredDependencies", uncoveredDependencies),
			("namesDeclaredInBuilderFunctions", namesDeclaredInBuilderFunctions),
			("builderFunctionNames", builderFunctionNames),
			("unavailableDependencyProperties", unavailableDependencyProperties),
			("rootHoleSiteProperties", rootHoleSiteProperties),
		]
	}

	/// One line per field in which `fromFacts` differs from these names, today's, in field order, each naming
	/// `mockedType` and the field, with both values: empty where they agree.
	public func differences(from fromFacts: MockRootNamesProjection, ofMockedType mockedType: String) -> [String] {
		zip(fields, fromFacts.fields).compactMap { today, facts in
			today.values == facts.values ? nil : "\(mockedType) \(today.name): today [\(today.values.joined(separator: ", "))], from facts [\(facts.values.joined(separator: ", "))]"
		}
	}
}

/// What the mock worlds' pre-pass of one module hands `MockRootNamesFromFactsObservation`.
public struct MockRootNamesFromFactsReport: Equatable, Sendable {
	/// One mock root of the module.
	public struct Root: Equatable, Sendable {
		/// The mocked type.
		public let mockedType: String
		/// Why the root keeps its generator tree (`UnbuiltMockRoot.Refusal`), or `nil` for a root left unbuilt, and for one
		/// whose run leaves no tree unbuilt (`MockRootTreeSkipObservation.leavesTreesUnbuilt`).
		public let keepsTreeReason: String?
		/// Whether the root keeps its generator tree, which then has no projection.
		public let keepsTree: Bool
		/// Why the mock worlds' pre-pass builds the root's world whole (`MockWorldSharingReport.BuiltWholeReason`), so that no
		/// fact names it, or `nil` for a root whose world is clean and for one that keeps its tree.
		public let builtWholeReason: String?
		/// The projection of the names the root is named with today, from its whole world; `nil` for a root that keeps its tree.
		public let today: MockRootNamesProjection?
		/// The projection of its names from per-type facts: every field named from its world's top graph rather than its
		/// whole world (`TopGraphNaming`), but the signature's tree names, which are today's; `nil` where no fact names the
		/// root, a root whose world the pre-pass builds whole.
		public let fromFacts: MockRootNamesProjection?
		/// Each field in which the two projections differ (`MockRootNamesProjection.differences(from:ofMockedType:)`).
		public let differences: [String]
		/// What the root's tree receives from above it read from the rows' reads and its top graph's root record alone
		/// (`receivedProperties(ofCleanWorld:in:root:)`), sorted; `nil` where no fact names the root. The top graph's row 0
		/// holds what its frontier's rows read, so `fromFacts.receivedProperties` makes this union redundant; it is kept beside
		/// it to show the gap between the rows' reads and the root's receives.
		public let rowsReceivedProperties: [String]?
		/// How many rows' reads from above the facts read for the root: each row its frontier calls take, once, so the work
		/// per root is its frontier calls and its own record, never the rows beneath them. 0 where no fact names the root.
		public let rowReadsVisited: Int
		/// How many declarations the graph the root's names from facts are read from holds: its world's top graph, the root's
		/// own declarations and its frontier's leaves, never a declaration beneath a frontier. 0 where no fact names the root.
		public let declarationsVisitedNamingFromFacts: Int
		/// How many declarations the walks of the root's tree names from facts visited
		/// (`MockTreeNamesFromWorld.treeNames(of:world:declarationVisits:)` over its top graph), a frontier once for its
		/// whole subtree. 0 where no fact names the root.
		public let treeNamesDeclarationVisits: Int
		/// How many shared declarations the root's tree names from facts read the builder function names and declared labels
		/// of (`MockWorldsTreeNameListReader`): each declaration beneath one of the root's frontiers, once, however many
		/// paths or frontiers reach it. 0 where no fact names the root.
		public let sharedDeclarationsVisited: Int
		/// How many shared declarations the root's tree names from facts visited for the properties bound to `nil` beneath
		/// its frontiers outside every `@Sendable` builder function (`MockWorldsTreeNameListReader.readUnavailable(from:meet:)`):
		/// each declaration the frontiers' shared tails lead to, once. 0 where no fact names the root.
		public var unavailableDeclarationsVisited = 0
		/// How many runs of uncovered dependencies the root's tree names from facts visited beneath its frontiers
		/// (`MockWorldsUncoveredRunsReader`), each run once per kind of read. 0 where no fact names the root.
		public var uncoveredRunsVisited = 0
		/// What the root's world needs imported for the types it builds as today's fold over its world reads it
		/// (`TypeFactsImports.init(root:buildingMock:)`, as `MockRootTreeFacts.Folded` does), each `<module> for <type>`,
		/// sorted; empty for a root that keeps its tree.
		public let importsToday: [String]
		/// The same read from facts as the root's one file read them before homes (`MockWorldsSharing.importsBeneathFrontiers(ofCleanMockedType:)`),
		/// `nil` where no fact names the root: each own declaration of its world's top graph that builds a type, and the own
		/// imports of the shared declarations beneath each frontier, which the shared graph holds once per declaration
		/// (`MockWorldsOwnImports`).
		public let importsFromFacts: [String]?
	}

	/// The line in `differences` where a root's imports from facts differ from today's, `nil` where they agree.
	public static func importsDifference(today: [String], fromFacts: [String], ofMockedType mockedType: String) -> String? {
		today == fromFacts ? nil : "\(mockedType) imports: today [\(today.joined(separator: ", "))], from facts [\(fromFacts.joined(separator: ", "))]"
	}

	/// The concrete types whose configuration the mocks of the roots left unbuilt read in a `Sendable` scope, as the module
	/// reads them: folded once for the module over the declarations the roots' worlds reach
	/// (`TypeFactsSendableConfigurations.typeNames(ofWorldsRootedAt:folds:)`), sorted.
	public let sendableConfigurationTypeNamesFromFacts: [String]
	/// The same as the union of the folds of each of those roots' worlds whole (`TypeFactsSendableConfigurations.init(root:mockedTypeIsActor:)`),
	/// as the module read them before, sorted.
	public let sendableConfigurationTypeNamesFoldedWhole: [String]
	/// How the two differ (`sendableConfigurationsDifference(foldedWhole:fromFacts:)`), `nil` where they agree.
	public let sendableConfigurationsDifference: String?
	/// How many folds of a declaration on no cycle of keys the module's fold made: each at most once inside a `Sendable`
	/// scope and once outside one, however many roots reach it.
	public let declarationsFoldedForSendableConfigurations: Int
	/// How many folds of a component of keys as one the module's fold made: each at most once per context.
	public let componentsFoldedForSendableConfigurations: Int
	/// How many times the module's fold laid a component of keys out per path from where a world enters it, as the fold
	/// of the world whole does, since folding it as one does not decide it.
	public let componentsLaidOutPerPathForSendableConfigurations: Int

	/// The line `sendableConfigurationsDifference` holds where the module's `Sendable` configuration names from facts differ
	/// from the union of the worlds' folds whole, `nil` where they agree.
	public static func sendableConfigurationsDifference(foldedWhole: [String], fromFacts: [String]) -> String? {
		foldedWhole == fromFacts ? nil : "Sendable configurations: folded whole [\(foldedWhole.joined(separator: ", "))], from facts [\(fromFacts.joined(separator: ", "))]"
	}

	/// For each root left unbuilt whose lowering's actor scan answered from the bits of its world's root
	/// (`TypeFactsActorFold.readsSendableFieldBeneathActor(ofWorldRootedAt:)`) differs from the scan of its world built whole,
	/// the line `actorScanDifference(wholeWorld:fromFacts:ofMockedType:)` makes, in mocked type order.
	public let actorScanDifferences: [String]
	/// The roots left unbuilt whose actor scan from facts finds a `Sendable` field beneath an actor, in mocked type order.
	public let rootsReadingSendableFieldBeneathActor: [String]
	/// How many declarations the module's actor fold visited: each declaration a world reaches once, however many worlds
	/// reach it.
	public let actorScanDeclarationsVisited: Int

	/// The line in `actorScanDifferences` where a root's actor scan from facts differs from its world's built whole, `nil`
	/// where they agree.
	public static func actorScanDifference(wholeWorld: Bool, fromFacts: Bool, ofMockedType mockedType: String) -> String? {
		wholeWorld == fromFacts ? nil : "\(mockedType) reads a Sendable field beneath an actor: world built whole \(wholeWorld), from facts \(fromFacts)"
	}

	/// How many declarations of the mock worlds' shared graph have their own imports read (`MockWorldsOwnImports`): each
	/// once, however many roots reach it.
	public let sharedDeclarationsImportsAreFoldedFor: Int
	/// How many fulfillers the shared graph holds for its declarations' own imports, each declaration's once: it grows
	/// with the shared declarations, not with the depth beneath them.
	public let sharedImportsHeld: Int

	/// Each mock root of the module, in mocked type order.
	public let roots: [Root]
	/// How many declarations the one pass of the mock worlds' shared graph that computes what a root's tree names read
	/// beneath each shared declaration visited (`MockWorldsSharedGraph.treeNamesDeclarationVisits`): one per shared
	/// declaration, whatever the number of roots that share it.
	public let treeNamesBeneathDeclarationVisits: Int
	/// How many own names the shared declarations hold for the roots' builder function names and declared labels
	/// (`MockWorldsTreeNameLists.namesHeld`): each declaration's own, never a copy of its subtree's.
	public let treeNameListsHeld: Int
	/// How many entries and pointers the runs of uncovered dependencies hold (`MockWorldsSharedGraph.uncoveredDependencyEntriesHeld`),
	/// and how many the shared tails of properties bound to `nil` outside every `@Sendable` builder function hold
	/// (`unavailablePropertyEntriesHeld`), each entry and edge once, never a copy of a subtree's.
	public let uncoveredDependencyEntriesHeld: Int
	public let unavailablePropertyEntriesHeld: Int
}

extension MockRootNamesProjection {
	/// The projection of the names `root`, a mock root left unbuilt, is named with today: its signature and inputs, read
	/// from its world, and `names`, its complete names.
	init(namesOf root: UnbuiltMockRoot, names: UnbuiltMockRootNames) {
		self.init(
			signature: root.signature,
			inputs: root.inputs,
			childrenInBuildOrder: root.childrenInBuildOrder,
			receivesPassedNil: root.worldRoot.receivesPassedNil,
			names: names,
			loopMembersBoundNowhere: root.loopMembersBoundNowhere,
			treeNames: root.treeNames.names,
			asksEveryName: root.worldRoot.scope.instantiable.generatesDependencyTree,
		)
	}

	/// The projection of a mock root's names: `signature`, what `mock()` takes, `inputs` and `childrenInBuildOrder`, what its
	/// tree receives and its level builds, `receivesPassedNil`, what its promotion passes `nil`, `names`, its complete
	/// names, `loopMembersBoundNowhere`, and `treeNames`, the names of its tree the signature is lowered from, of which only
	/// those the root can ask about are projected: every name where it `asksEveryName`, as a type that generates its
	/// dependency tree does, and otherwise the declared labels `MockWorldsTreeNameLists.canBeAsked(_:)` keeps and no builder
	/// function name, which are all a name read from its top graph holds beneath its frontiers.
	init(signature: MockLowering.RootSignature, inputs: MockRootParameterInputs, childrenInBuildOrder: [Property], receivesPassedNil: MockReceivesPassedNil, names: UnbuiltMockRootNames, loopMembersBoundNowhere: Set<Property>, treeNames: ScopeGenerator.MockTreeNames, asksEveryName: Bool) {
		var flatParameters = [String]()
		for (kind, parameters) in [
			("forwarded", signature.forwardedParameters),
			("default", signature.rootDefaultParameters),
			("received", signature.flatReceivedParameters),
			("uncovered", signature.uncoveredParameters),
		] {
			for parameter in parameters {
				var line = "\(kind) \(parameter.property.label): \(parameter.typeSource ?? parameter.property.typeDescription.asSource)"
				if let defaultExpression = parameter.defaultExpression {
					line += " = \(defaultExpression)"
				}
				line += " named \(parameter.name)"
				flatParameters.append(line)
			}
		}
		var receivesPassedNilLines = receivesPassedNil.labelsPinnedFromAbove.map { "\($0) pinned from above" }
		for propertiesByType in receivesPassedNil.pinnedWhereverBuilt.values {
			for (type, properties) in propertiesByType {
				receivesPassedNilLines += properties.map { "\($0.asSource) pinned wherever \(type.asSource) is built" }
			}
		}
		// Every uncovered dependency is instantiated, so its property and the type it instantiates name it.
		func dependency(_ dependency: Dependency) -> String {
			"\(dependency.property.asSource) instantiates \(dependency.asInstantiatedType.asSource)"
		}
		let uncoveredDependencies = treeNames.uncoveredDependencies.map { uncovered in
			"\(dependency(uncovered.dependency)) hidden: \(uncovered.isHiddenWhereReferenced) sendable: \(uncovered.isInstantiatedInSendableFunction) creatingTypes: [\(uncovered.creatingTypes.map(\.asSource).joined(separator: ", "))]"
		}
		self.init(
			flatParameters: flatParameters,
			childrenInBuildOrder: childrenInBuildOrder.map(\.asSource),
			receivedProperties: inputs.receivedProperties.map(\.asSource).sorted(),
			requiredReceivedProperties: inputs.requiredReceivedProperties.map(\.asSource).sorted(),
			onlyIfAvailableUnwrappedReceivedProperties: inputs.onlyIfAvailableUnwrappedReceivedProperties.map(\.asSource).sorted(),
			receivesPassedNil: receivesPassedNilLines.sorted(),
			namesApart: Self.lines(of: names.levelNames.namesApart),
			propertyNodeBindingNames: names.levelNames.propertyNodeBindingNames.sorted(),
			aliasBindingNamesApart: names.levelNames.aliasBindingNamesApart.sorted(),
			renames: Self.lines(of: signature.renamesByLabelAndType),
			rootBindings: names.rootBindings.map(\.asSource),
			typesDeclaredEscaping: signature.typesDeclaredEscaping.map(\.asSource).sorted(),
			loopMembersBoundNowhere: loopMembersBoundNowhere.map(\.asSource).sorted(),
			treeRootProperties: treeNames.rootProperties.map(\.asSource),
			mockedTypeUncoveredDependencies: treeNames.mockedTypeUncoveredDependencies.map(dependency),
			uncoveredDependencies: uncoveredDependencies,
			namesDeclaredInBuilderFunctions: treeNames.namesDeclaredInBuilderFunctions.filter { asksEveryName || MockWorldsTreeNameLists.canBeAsked($0) }.sorted(),
			builderFunctionNames: asksEveryName ? treeNames.builderFunctionNames.sorted() : [],
			unavailableDependencyProperties: treeNames.unavailableDependencyProperties.map(\.asSource),
			rootHoleSiteProperties: treeNames.rootHoleSiteProperties.map(\.asSource),
		)
	}

	/// Each name of `namesByLabelAndType`, `<label>: <type> as <name>`, sorted.
	private static func lines(of namesByLabelAndType: [String: [TypeDescription: String]]) -> [String] {
		namesByLabelAndType.flatMap { label, namesByType in
			namesByType.map { type, name in "\(label): \(type.asSource) as \(name)" }
		}.sorted()
	}
}

extension MockRootNamesFromFactsReport {
	/// What naming a clean root from its world's top graph reads beside the pre-pass, which the driver hands it only where a
	/// test observes the names from facts.
	/// How the module's `Sendable` configuration names were folded, which the driver hands the report: from facts once for
	/// the module, and as the union of the folds of each root left unbuilt's world whole, which only the report's oracle folds.
	struct SendableConfigurations: Sendable {
		let fromFacts: Set<String>
		let foldedWhole: Set<String>
		let folds: TypeFactsSendableConfigurations.ModuleFolds
		/// The actor scan's differences and visits (`MockRootNamesFromFactsReport.actorScanDifferences`), set once the
		/// module's names are known.
		var actorScanDifferences = [String]()
		var rootsReadingSendableFieldBeneathActor = [String]()
		var actorScanDeclarationsVisited = 0
	}

	struct TopGraphNaming {
		/// What each root left unbuilt binds of what its trees receive (`PromotedMockRoot.allReceived`), by mocked type, which
		/// spells what the top graph's root receives as it spells what the world built whole's does.
		let promotedReceivedByType: [TypeDescription: Set<Property>]
		let flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]
		let cycleEdges: Set<ScopeGenerator.CycleEdge>
		let sendableConfigurationTypeNames: Set<String>
	}

	/// The report of `sharing`'s mock roots: each root left unbuilt among `unbuiltMockRoots`, projected from today's names,
	/// and, where the pre-pass decides its world clean, from the names `topGraphNaming` makes of its world's top graph; and
	/// each root that keeps its tree with `treeRootRefusals`' reason for it, in the order of `sharing.worlds`, mocked type
	/// order; and the module's `Sendable` configuration names as `sendableConfigurations` holds them.
	init(sharing: MockWorldsSharing, unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)], treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal], topGraphNaming: TopGraphNaming, sendableConfigurations: SendableConfigurations) {
		sendableConfigurationTypeNamesFromFacts = sendableConfigurations.fromFacts.sorted()
		sendableConfigurationTypeNamesFoldedWhole = sendableConfigurations.foldedWhole.sorted()
		sendableConfigurationsDifference = Self.sendableConfigurationsDifference(foldedWhole: sendableConfigurationTypeNamesFoldedWhole, fromFacts: sendableConfigurationTypeNamesFromFacts)
		declarationsFoldedForSendableConfigurations = sendableConfigurations.folds.declarations
		componentsFoldedForSendableConfigurations = sendableConfigurations.folds.components
		componentsLaidOutPerPathForSendableConfigurations = sendableConfigurations.folds.componentsLaidOutPerPath
		actorScanDifferences = sendableConfigurations.actorScanDifferences
		rootsReadingSendableFieldBeneathActor = sendableConfigurations.rootsReadingSendableFieldBeneathActor
		actorScanDeclarationsVisited = sendableConfigurations.actorScanDeclarationsVisited
		var unbuiltByType = [TypeDescription: (instantiable: Instantiable, unbuilt: UnbuiltMockRoot)]()
		for (instantiable, unbuilt) in unbuiltMockRoots {
			unbuiltByType[instantiable.concreteInstantiable] = (instantiable, unbuilt)
		}
		// One reader of the shared declarations' name lists for every root, in turn.
		var nameListReader: MockWorldsTreeNameListReader? = MockWorldsTreeNameListReader(lists: sharing.shared.treeNameLists)
		roots = sharing.worlds.enumerated().map { index, world in
			let mockedType = world.mockedType.asSource
			// No root reaches this report that keeps its tree because its world holds an erased instantiator whose first generic
			// argument is not the forwarded properties of the type it builds (`UnbuiltMockRoot.Refusal.erasedInstantiator`),
			// though the table shares such a declaration as any other (`MockWorldsTable` excludes none for it): the tree its
			// root keeps reports the mismatch as it is built (`ErasedInstantiatorForwardedPropertiesMismatchError`), which ends
			// the module's mock generation (`generateMockCode`, at `buildMockRootTree`) before its mock worlds' pre-pass. So no
			// fact names that reason here; a root named from facts before its tree's build is decided needs it.
			guard let (instantiable, unbuilt) = unbuiltByType[world.mockedType], world.level != nil else {
				return Root(mockedType: mockedType, keepsTreeReason: treeRootRefusals[world.mockedType]?.rawValue, keepsTree: true, builtWholeReason: nil, today: nil, fromFacts: nil, differences: [], rowsReceivedProperties: nil, rowReadsVisited: 0, declarationsVisitedNamingFromFacts: 0, treeNamesDeclarationVisits: 0, sharedDeclarationsVisited: 0, importsToday: [], importsFromFacts: nil)
			}
			// Today's names are those of the root's world built whole: where production named the root from its top graph, the
			// world is built whole here, for the oracle alone.
			let promotedReceived = topGraphNaming.promotedReceivedByType[world.mockedType] ?? []
			// `nil` where that world refuses the tree names its top graph gave production.
			let namedWhole: UnbuiltMockRoot? = switch unbuilt.namedFrom {
			case .worldBuiltWhole: unbuilt
			case .topGraph: Self.namedFromWorldBuiltWhole(of: instantiable, root: unbuilt, promotedReceived: promotedReceived, naming: topGraphNaming)
			}
			let today = namedWhole.map { MockRootNamesProjection(namesOf: $0, names: $0.completeNames(of: instantiable, cycleEdges: topGraphNaming.cycleEdges, sendableConfigurationTypeNames: topGraphNaming.sendableConfigurationTypeNames)) }
			let importsToday = GenerationWork.$observer.withValue(nil) {
				TypeFactsImports(root: unbuilt.worldRoot.scope, buildingMock: true).fulfillers.map(\.line).sorted()
			}
			// Only a world the pre-pass decides clean has rows to read the facts from.
			let builtWholeReason = sharing.reasonWorldIsBuiltWhole(ofWorld: index)
			guard builtWholeReason == nil else {
				return Root(mockedType: mockedType, keepsTreeReason: nil, keepsTree: false, builtWholeReason: builtWholeReason?.rawValue, today: today, fromFacts: nil, differences: [], rowsReceivedProperties: nil, rowReadsVisited: 0, declarationsVisitedNamingFromFacts: 0, treeNamesDeclarationVisits: 0, sharedDeclarationsVisited: 0, importsToday: importsToday, importsFromFacts: nil)
			}
			let (rowsReceivedProperties, rowReadsVisited) = Self.receivedProperties(ofCleanWorld: index, in: sharing, root: unbuilt)
			let topGraph = sharing.shared.standInWorld(ofWorld: index).topGraph
			var treeNamesDeclarationVisits = 0
			let fromFacts = Self.namesFromTopGraph(topGraph, of: instantiable, root: unbuilt, promotedReceived: promotedReceived, naming: topGraphNaming, treeNamesDeclarationVisits: &treeNamesDeclarationVisits, nameListReader: &nameListReader)
			// The clean root's imports from its top graph and beneath its frontiers, as its one file read them before homes moved rows elsewhere.
			let importsFromFacts = sharing.importsBeneathFrontiers(ofCleanMockedType: world.mockedType).map { $0.map(\.line).sorted() }
			let namesDifferences = today.map { today in
				fromFacts.map { today.differences(from: $0, ofMockedType: mockedType) } ?? ["\(mockedType): its top graph refuses its tree names, or receives a property its promotion binds no spelling of"]
			} ?? ["\(mockedType): its top graph names its tree, but its world built whole refuses its tree names"]
			return Root(
				mockedType: mockedType,
				keepsTreeReason: nil,
				keepsTree: false,
				builtWholeReason: nil,
				today: today,
				fromFacts: fromFacts,
				differences: namesDifferences + [importsFromFacts.flatMap { Self.importsDifference(today: importsToday, fromFacts: $0, ofMockedType: mockedType) }].compactMap(\.self),
				rowsReceivedProperties: rowsReceivedProperties,
				rowReadsVisited: rowReadsVisited,
				declarationsVisitedNamingFromFacts: topGraph.declarationCount,
				treeNamesDeclarationVisits: treeNamesDeclarationVisits,
				sharedDeclarationsVisited: nameListReader?.sharedDeclarationsVisited ?? 0,
				unavailableDeclarationsVisited: nameListReader?.unavailableDeclarationsVisited ?? 0,
				uncoveredRunsVisited: nameListReader?.uncoveredRunsVisited ?? 0,
				importsToday: importsToday,
				importsFromFacts: importsFromFacts,
			)
		}
		treeNamesBeneathDeclarationVisits = sharing.shared.treeNamesDeclarationVisits
		treeNameListsHeld = sharing.shared.treeNameLists.namesHeld
		uncoveredDependencyEntriesHeld = sharing.shared.uncoveredDependencyEntriesHeld
		unavailablePropertyEntriesHeld = sharing.shared.unavailablePropertyEntriesHeld
		sharedDeclarationsImportsAreFoldedFor = sharing.shared.graph.graph.nodes.count
		sharedImportsHeld = sharing.shared.ownImports.heldCount
	}

	/// The root of `instantiable` that production named from its top graph, `root`, named again from its world built whole
	/// (`UnbuiltMockRoot.worldBuiltWhole(of:)`), as the oracle's today, or `nil` where that world refuses its tree names.
	private static func namedFromWorldBuiltWhole(of instantiable: Instantiable, root: UnbuiltMockRoot, promotedReceived: Set<Property>, naming: TopGraphNaming) -> UnbuiltMockRoot? {
		GenerationWork.$observer.withValue(nil) {
			var declarationVisits = 0
			var noNameListReader: MockWorldsTreeNameListReader?
			return UnbuiltMockRoot.named(
				instantiable,
				worldRoot: root.worldRoot,
				spelledAs: promotedReceived,
				from: .worldBuiltWhole(UnbuiltMockRoot.worldBuiltWhole(of: root.worldRoot.scope)),
				flatParameterMockDefaults: naming.flatParameterMockDefaults,
				foreignPublicMockTypesBuiltInline: root.foreignPublicMockTypesBuiltInline,
				declarationVisits: &declarationVisits,
				nameListReader: &noNameListReader,
			)
		}
	}

	/// The projection of the names of `root`, the mock root of `instantiable` left unbuilt, read from `topGraph`, its clean
	/// world's top graph, with no world built whole: what its tree receives and its level builds
	/// (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:)`, spelled by `promotedReceived`), the signature those inputs
	/// lower, the level's nodes, the complete names, and the loop members bound nowhere, each by the rule today's names are
	/// read by from the world built whole. A frontier of the top graph is a leaf that holds its shared subtree's rows by value
	/// (`TypeFactsGraph.FrontierRows`), and every reader here reads the root's record and its edges, whose children are the
	/// root's own (`MockWorldsTable.topDeclarations(ofWorld:)`), and row 0, which folds the frontier's rows. The signature's
	/// tree names are the top graph's too (`MockTreeNamesFromWorld.treeNames(of:world:declarationVisits:)`), in which a
	/// frontier answers for its subtree from the shared graph's one pass (`TypeFactsGraph.FrontierRows.TreeNames`), so no
	/// input is read from the world built whole. `treeNamesDeclarationVisits` counts the declarations those names' walks
	/// visit, and `nameListReader`, the module's one, reads the names beneath the frontiers. `nil` where the top graph refuses the root's tree names.
	private static func namesFromTopGraph(_ topGraph: TypeFactsGraph, of instantiable: Instantiable, root: UnbuiltMockRoot, promotedReceived: Set<Property>, naming: TopGraphNaming, treeNamesDeclarationVisits: inout Int, nameListReader: inout MockWorldsTreeNameListReader?) -> MockRootNamesProjection? {
		guard case let .names(treeNames) = MockTreeNamesFromWorld.treeNames(of: instantiable, world: topGraph, declarationVisits: &treeNamesDeclarationVisits, nameListReader: &nameListReader) else { return nil }
		let rootInputs = MockTreeNamesFromWorld.rootInputs(ofWorld: topGraph, spelledAs: promotedReceived)
		return projection(ofRoot: root, of: instantiable, fromTopGraph: topGraph, treeNames: treeNames, rootInputs: rootInputs, naming: naming)
	}

	/// The projection of `root`'s names lowered from `topGraph`'s `treeNames` and `rootInputs`.
	private static func projection(ofRoot root: UnbuiltMockRoot, of instantiable: Instantiable, fromTopGraph topGraph: TypeFactsGraph, treeNames: ScopeGenerator.TreeNames, rootInputs: (inputs: MockRootParameterInputs, childrenInBuildOrder: [Property]), naming: TopGraphNaming) -> MockRootNamesProjection {
		let signature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: naming.flatParameterMockDefaults, tree: treeNames, inputs: rootInputs.inputs)
		let rootLevelNodes = MockLowering.rootLevelNodes(ofWorld: topGraph)
		let loopMembersBoundNowhere = UnbuiltMockRoot.loopMembersBoundNowhere(of: instantiable, inWorld: topGraph)
		let names = UnbuiltMockRoot.completeNames(
			of: instantiable,
			signature: signature,
			rootLevelNodes: rootLevelNodes,
			loopMembersBoundNowhere: loopMembersBoundNowhere,
			receivesPassedNil: root.worldRoot.receivesPassedNil,
			inWorld: topGraph,
			cycleEdges: naming.cycleEdges,
			sendableConfigurationTypeNames: naming.sendableConfigurationTypeNames,
		)
		return MockRootNamesProjection(
			signature: signature,
			inputs: rootInputs.inputs,
			childrenInBuildOrder: rootInputs.childrenInBuildOrder,
			receivesPassedNil: root.worldRoot.receivesPassedNil,
			names: names,
			loopMembersBoundNowhere: loopMembersBoundNowhere,
			treeNames: treeNames.names,
			asksEveryName: instantiable.generatesDependencyTree,
		)
	}

	/// What the subtree of the root of the clean world at `index` receives from above it, each `<label>: <type>`, sorted, read
	/// from what the pre-pass computes and no world built whole: the reads from above of the rows its frontier calls take
	/// (`MockWorldsRows.Row.reads`), each without the labels the calling top declaration declares, and the reads from above of
	/// its top graph's root record (`TypeFactsGraph.reads(of:)` of the top graph's root, whose frontier is a leaf holding the
	/// shared graph's rows of it by value), each without the labels the root's level declares: its children
	/// and its forwarded properties. What `mock()` binds before its nodes is not taken away: those bindings are the flat
	/// parameters and overrides of what the tree receives, so taking them away would leave nothing received. A read nothing
	/// types is spelled `<label>: <no type>`. Returns the rows read too, each once.
	private static func receivedProperties(ofCleanWorld index: Int, in sharing: MockWorldsSharing, root: UnbuiltMockRoot) -> (properties: [String], rowReadsVisited: Int) {
		let sharedWorld = sharing.shared.standInWorld(ofWorld: index)
		let topGraph = sharedWorld.topGraph
		var rootLabels = Set(root.childrenInBuildOrder.map(\.label))
		rootLabels.formUnion(root.signature.forwardedParameters.map(\.property.label))
		func spelling(of read: RowRead) -> String {
			read.type.map { Property(label: read.label, typeDescription: $0).asSource } ?? "\(read.label): <no type>"
		}
		// The root's record is no function, so no outcome of its reads types them: each takes the form the root's tree
		// receives, as a row types a read only if available.
		var properties = Set<String>()
		for readID in topGraph.reads(of: topGraph.rootDeclaration) {
			let read = topGraph.read(readID)
			let label = topGraph.text(ofLabel: read.label)
			switch read.channel {
			case .value, .optional, .optionalValue:
				if !rootLabels.contains(label) {
					properties.insert(spelling(of: RowRead(label: label, isPassed: false, type: topGraph.receivedForm(of: readID, by: topGraph.rootDeclaration)?.typeDescription)))
				}
			case .alias, .madeAgain, .mock, .carrier, .fill, .family, .override:
				continue
			}
		}
		let rowOfVariant = sharing.rows.rowOfVariantByWorld[index]
		var rowsRead = Set<Int32>()
		for call in sharedWorld.frontierCalls {
			guard let row = rowOfVariant.row(of: call.sharedVariant), rowsRead.insert(row).inserted else { continue }
			let hiddenLabels = rootLabels.union(topGraph.edges(from: topGraph.declaration(of: call.caller)).compactMap { topGraph.property(of: $0)?.label })
			properties.formUnion(sharing.rows.rows[Int(row)].reads.filter { !hiddenLabels.contains($0.label) }.map(spelling(of:)))
		}
		return (properties.sorted(), rowsRead.count)
	}
}
