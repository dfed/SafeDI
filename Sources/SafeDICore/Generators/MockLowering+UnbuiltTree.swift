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

/// A mock root `generateMockCode` builds no generator tree for: an internal mock no call in whose tree needs it
/// (`MockRootTreeChecks.callsThatNeedTree`), whose world answers its tree's names (`MockTreeNamesFromWorld`), and that no check of its tree needs
/// (`MockRootTreeChecks`), laid out from node records where a test turns them on
/// (`NodeRecordsObservation.laysOutMockRoots`). Everything its lowering reads comes from its world and the signature the
/// world's names lower (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`). Where its records refuse it, its tree is
/// built after all, from its promotion (`DependencyTreeGenerator.PromotedMockRoot`), and lowered as every other root's.
/// It holds the root's world, whose frozen table shares its storage with the other mock roots' tables, until the root is
/// lowered. A root the mock worlds' pre-pass can decide clean before it is named is named from its world's top graph
/// (`MockWorldsTopGraphNaming`), and holds no world built whole: its lowering builds one only where its clean records
/// refuse it (`worldBuiltWhole(reading:)`).
struct UnbuiltMockRoot: Sendable {
	/// The root of the mock root's world, with the receives only if available its promotion passes `nil`.
	let worldRoot: MockWorldRoot
	/// The graph the root was named from, which its complete names read the root's level of; `nil` for a root made
	/// before its names (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
	/// made from the rows graph, which its world's top graph names once its world is laid out (`MockWorldsSharing.NamingLater`).
	private(set) var namedFrom: NamingGraph?
	/// The names of the root's tree and the inputs of its parameters, both read from its world.
	private(set) var treeNames: ScopeGenerator.TreeNames
	private(set) var inputs: MockRootParameterInputs
	/// The children the root's level builds, in build order, read off the world (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:at:declaring:)`).
	let childrenInBuildOrder: [Property]
	/// The loop of builders each of `childrenInBuildOrder` is a member of, in their order, -1 for none.
	let loopsOfChildren: [Int32]
	/// The position of each of `childrenInBuildOrder` among them in a tree without places (`TypeFactsEdge.inlinePosition`).
	let inlinePositionsOfChildren: [Int32]
	/// The parameters of `mock()` other than its overrides, lowered from the world's names and inputs.
	private(set) var signature: MockLowering.RootSignature
	/// The nodes of the root's level, in build order, read off the world.
	let rootLevelNodes: [MockLowering.LevelNode]
	/// The members of the root's loops of builders the root's level binds no wrapper of: read only inside their loop, and
	/// not by the mocked type's construction.
	let loopMembersBoundNowhere: Set<Property>
	/// The types the root's world builds that another module generates a public mock for, each built inline, since a root
	/// whose tree holds a call keeps it (`MockRootTreeChecks.holdsCall`). The module's check of hand-written mocks named like
	/// such a mock reads them, as it reads the types the trees of the other roots reach (`generateMockCode`).
	let foreignPublicMockTypesBuiltInline: Set<TypeDescription>
	/// The declaration of the root's type in the rows graph the root was made from before its names
	/// (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`), whose
	/// own imports are those of the root's file where its world takes no rows and it is one call of its own type's home
	/// (`MockWorldsSharing.imports(ofCleanMockedType:calledHomeRows:homes:rowsDeclaration:rowsVisited:)`); `nil` for a
	/// root named from a graph.
	let rowsDeclaration: DeclarationID?
	/// The calls of other modules' public mocks in the root's tree whose tiers omit a parameter, in the tree's order, read
	/// from its world where its records say it holds one (`MockRootTreeChecks.holdsCallOmittingParameter`), else empty: a
	/// public mock left unbuilt takes the parameters they omit that nothing else in its tree receives on no tier
	/// (`ScopeGenerator.noTierParameters(ofCalls:leftOut:)`), as its tree would.
	var omittingPublicMockCalls = [PublicMockCall]()
	/// The modules of the types that receive each label in a public mock's tree, where the root is named from the facts of
	/// the module's mock roots (`MockParameterFacts`); `nil` for any other, whose world lists them.
	var receiverModulesByLabel: ScopeGenerator.ReceiverModules?
	/// Whether the root's tree's names were read (`named(_:worldRoot:spelledAs:from:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:declarationVisits:nameListReader:)`).
	/// `false` for a root that may be one call of its own type's home, made before any name is read
	/// (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`): its
	/// tree's names are none, and its signature takes nothing beside its overrides, until its world is laid out and it is
	/// named.
	var isNamed: Bool {
		namedFrom != nil || releasedTopGraph
	}

	/// Whether the root was named from its world's top graph and has since released it (`releasingTopGraph()`): its
	/// `namedFrom` is then `nil`, and its names are the pre-pass's (`MockWorldsSharing.names(ofMockedType:)`).
	private(set) var releasedTopGraph = false

	/// The graph a root left unbuilt is named from.
	enum NamingGraph: Sendable {
		/// Its world built whole, which its node records are made from too where its world is not clean.
		case worldBuiltWhole(TypeFactsGraph)
		/// Its world's top graph (`MockWorldsSharedGraph.World.topGraph`), which holds the root's level as the world built
		/// whole does, each frontier answering for its shared subtree.
		case topGraph(TypeFactsGraph)

		var graph: TypeFactsGraph {
			switch self {
			case let .worldBuiltWhole(graph), let .topGraph(graph):
				graph
			}
		}
	}

	/// This root, a public mock's, with `builders` in its inputs: the builders its facts shape for its own hole sites
	/// (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:namesMemberBindings:planParameters:)`), which its
	/// signature is lowered again with, so that `mock()` takes them and its records bind each site from its builder, as the
	/// tree's build carries the builders it shapes (`buildMockRootTree`).
	func takingBuilders(_ builders: DependencyTreeGenerator.ShapedBuilders, of instantiable: Instantiable, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> UnbuiltMockRoot {
		var root = self
		root.inputs.mockBuilders = builders
		root.signature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: treeNames, inputs: root.inputs)
		return root
	}

	/// This root with no override of `dropped`, properties its tree instantiates only if available that nothing fulfills,
	/// its signature lowered again without them, so that every type that declares one binds it to `nil`.
	func droppingOverrides(of dropped: Set<Property>, of instantiable: Instantiable, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> UnbuiltMockRoot {
		guard !dropped.isEmpty else { return self }
		var names = treeNames.names
		names.unavailableDependencyProperties.removeAll { dropped.contains($0) }
		names.unavailableDependencyPropertiesUncertainVisitsName = []
		names.unavailableDependencyPropertiesOnlyUncertainVisitsName = []
		var root = self
		root.treeNames = ScopeGenerator.TreeNames(names: names, mockedTypeUncoveredProperties: treeNames.mockedTypeUncoveredProperties)
		root.signature = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: root.treeNames, inputs: inputs)
		return root
	}

	/// Drops the top graph the root was named from, which holds the world's top declarations until the root is lowered:
	/// the driver releases it where the pre-pass holds the root's complete names, so that the module does not hold every
	/// world's top graph while the last roots are lowered. A root named from its world built whole keeps it, since its
	/// lowering reads its records from it.
	mutating func releasingTopGraph() {
		if case .topGraph = namedFrom {
			namedFrom = nil
			releasedTopGraph = true
		}
	}

	/// The world of the mock root whose world's root is `worldRoot`, built whole: the one place a mock root left unbuilt
	/// builds it, for its names where its world is not decided clean, for its lowering where its clean records refuse it,
	/// and for the oracles that compare a clean root with its world built whole.
	/// Its records' facts are read from, and made into, `recordFacts`: the driver's store for the module's mock graphs, or
	/// one that reads it frozen (`TypeFactsRecordFacts.ByRecord`).
	/// A world whose places of one hole type are read apart by the public mock built inline above them is built again with
	/// `inlinePlaceBuilderReads` (`TypeFactsInlinePlaceBuilderReads`).
	static func worldBuiltWhole(of worldRoot: ConstructionScope, inlinePlaceBuilderReads: TypeFactsInlinePlaceBuilderReads? = nil, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		TypeFactsGraph(root: worldRoot, forMockGeneration: true, inlinePlaceBuilderReads: inlinePlaceBuilderReads, recordFacts: &recordFacts)
	}

	/// The hole sites of a public mock's own, with the builders `mock()` takes for them; `nil` for a root with none.
	func ownHoles() -> SeamHoles? {
		inputs.mockBuilders.flatMap { builders in
			builders.holes.isEmpty ? nil : SeamHoles(holes: builders.holes, builders: builders.builders, callRoutes: builders.callRoutes, routeMembersBySite: builders.routeMembersBySite)
		}
	}

	/// The loops of a public mock's world, as the keys of the answers its functions' re-entries are written by
	/// (`LoopReentryAnswers`); none where the mock holds no hole site of its own, or its world no cycle.
	func loopReentryShapes(recordFacts: inout TypeFactsRecordFacts.ByRecord) -> [LoopReentryShape] {
		guard inputs.mockBuilders.map({ !$0.holes.isEmpty }) ?? false else { return [] }
		let world = worldBuiltWhole(recordFacts: &recordFacts)
		guard (0..<Int32(world.declarationCount)).contains(where: world.isOnCycle) else { return [] }
		return LoopReentryPlan(bodies: LoopReentryPlan.bodies(ofCallsOf: world), in: world).shapes
	}

	/// The root's world built whole, as `worldBuiltWhole(recordFacts:)` gives it, outside the driver's serial phase: the
	/// facts the module's mock graphs made of its records are read from `moduleRecordFacts`.
	func worldBuiltWhole(reading moduleRecordFacts: TypeFactsRecordFacts.ByRecord.Frozen) -> TypeFactsGraph {
		var recordFacts = TypeFactsRecordFacts.ByRecord(reading: moduleRecordFacts)
		return worldBuiltWhole(recordFacts: &recordFacts)
	}

	/// The root's world built whole: the one it was named from, or else built now (`worldBuiltWhole(of:recordFacts:)`),
	/// making the facts of its records in `recordFacts`, the module's store in the driver's serial phase.
	func worldBuiltWhole(recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		switch namedFrom {
		case let .worldBuiltWhole(world):
			return world
		case .topGraph, nil:
			// Counted as the naming's is (`namedFromWorld`), so a root named from its top graph, or not named, that is then
			// lowered from its world built whole shows as a world built.
			let world = Self.worldBuiltWhole(of: worldRoot.scope, recordFacts: &recordFacts)
			GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
			return world
		}
	}

	/// Why a mock root keeps its generator tree, for the observation that counts the roots left unbuilt.
	enum Refusal: String, Sendable {
		/// A check of the tree the root's scopes say can find something there (`MockRootTreeChecks.needingTree`).
		case treeCheck
		/// The world does not answer the tree's names, or its signature (`MockTreeNamesFromWorld`).
		case treeNames
		/// An erased instantiator whose first generic argument is not the forwarded properties of the type it builds, an
		/// error the tree's build reports (`ErasedInstantiatorForwardedPropertiesMismatchError`).
		case erasedInstantiator
		/// A public mock whose facts do not read the builders of its own hole sites
		/// (`DependencyTreeGenerator.publicMockBuilders(of:names:childrenInBuildOrder:tree:in:mockDefaults:publicMockContext:namesMemberBindings:planParameters:)`), which its
		/// tree's build shapes.
		case publicMockHoles
	}

	/// The checks of `promoted`'s tree under which its root is left unbuilt: its scopes' checks, with the calls that fill
	/// builders left to the world it is named from where it asks its world for its fills. A public mock asks it only for the
	/// places of its own hole sites, which its world lays out with its calls, and `asksWorldForFills` is never true beside it.
	/// No check keeps the tree: a root whose checks walked it (`MockRootTreeChecks.checkedFillsInTree`) and that is named
	/// from its world built whole is refused only where its world's fills find something or one is built in a `@Sendable`
	/// function its edge does not open (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callParts:callerModule:compilesGeneratedMocks:)`).
	static func treeChecksLeavingTreeUnbuilt(_ promoted: DependencyTreeGenerator.PromotedMockRoot) -> MockRootTreeChecks {
		let scopeChecks = promoted.scopeTreeChecks
		return scopeChecks.asksWorldForFills ? scopeChecks.leavingFilledCallsToWorld() : scopeChecks
	}

	/// Whether a root reads its world's join while the roots are named, the one decision of the mock driver's batch that
	/// makes those worlds' top graphs before any root is named
	/// (`DependencyTreeGenerator.generateMockCode`) and of the reads themselves
	/// (`leavingTreeUnbuilt(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:)`,
	/// and a root that keeps its tree): `treeChecks` are its checks where it can be left unbuilt
	/// (`treeChecksLeavingTreeUnbuilt(_:)`), `nil` where it keeps its tree. Where some world holds an erased
	/// instantiator that forwards other properties (`scansForErasedInstantiators`), every root reads it, one left unbuilt as
	/// its world names it and one that keeps its tree beside its tree; otherwise only a root that asks its world for its
	/// fills, where roots are named from their worlds' top graphs (`namesFromTopGraphs`), reads it, to answer its fills.
	static func readsJoinWhileNamed(treeChecks: MockRootTreeChecks?, scansForErasedInstantiators: Bool, namesFromTopGraphs: Bool) -> Bool {
		if scansForErasedInstantiators {
			true
		} else {
			namesFromTopGraphs && treeChecks?.asksWorldForFills == true
		}
	}

	/// What a root whose calls fill builders hands the world that answers whether they need its tree: what the module
	/// answered once of each call's fills, and whether the module's fold cleared the root's `Sendable` captures, its fills'
	/// trees included (`TypeFactsWorldAnswersFold`), so that the joined answer needs no world built whole
	/// (`MockWorldJoin.filledCallsNeedNoTree(answeredByCall:callParts:capturesClearedByFold:)`).
	typealias FilledCalls = (answeredByCall: [PublicMockCallKey: Bool], callParts: MockWorldsCallParts, capturesClearedByFold: Bool, callerModule: ModuleIdentity, compilesGeneratedMocks: Bool)

	/// Whether a mock root is left unbuilt (`leavingTreeUnbuilt(_:filledCalls:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:isolation:)`).
	enum Outcome {
		case leftUnbuilt(UnbuiltMockRoot)
		/// `worldBuiltWhole` is the world the root was built whole to be named from before it was refused
		/// (`namedFromWorld`), `nil` where none was built.
		case keepsTree(Refusal, worldBuiltWhole: TypeFactsGraph? = nil)
	}

	/// The mock root `promoted` holds, left unbuilt, or why it keeps its tree. `declaredTypeNames` are the names of the types the module sees, through which the tree's build compares an erased
	/// instantiator's first generic argument with the forwarded properties of the type it builds. `foreignPublicMockTypes` are
	/// the types whose public mocks other modules declare that this module sees, which the world may build inline.
	/// A public mock left unbuilt reads its plan and findings from its world
	/// (`DependencyTreeGenerator.publicMockOfWorld(of:unbuilt:mockDefaults:publicMockContext:)`); one whose tree holds a call, or a
	/// fill, keeps its tree as an internal mock does (`MockRootTreeChecks.holdsCall`, `MockTreeNamesFromWorld`); one whose
	/// tree holds hole sites of its own is left unbuilt with the builders its facts shape for them.
	static func leavingTreeUnbuilt(_ promoted: DependencyTreeGenerator.PromotedMockRoot, filledCalls: FilledCalls, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, graphs: inout MockWorldsGraph?, topGraphNaming: inout MockWorldsTopGraphNaming?, worldsBuiltWhole: inout Int, recordFacts: inout TypeFactsRecordFacts.ByRecord, isolation _: isolated (any Actor)? = #isolation) async -> Outcome {
		let instantiable = promoted.instantiable
		let isPublicMock = instantiable.generateMock == .public
		// The calls that fill builders are left to the world the root is named from, which answers whether they need the
		// tree once it is built (`namedFromWorld`), so the root's world is built once for both.
		let treeChecks = treeChecksLeavingTreeUnbuilt(promoted)
		// The join is read as the batch before the naming decided, which made its top graph.
		let join = readsJoinWhileNamed(treeChecks: treeChecks, scansForErasedInstantiators: scansForErasedInstantiators, namesFromTopGraphs: topGraphNaming != nil) ? await graphs?.makingJoin(ofMockedType: instantiable.concreteInstantiable) : nil
		// A root whose world the pre-pass can decide clean before it is named is named from its top graph, with no world
		// built whole. One whose calls that fill builders were left to its world is, where its world's join answers for them
		// (`MockWorldsTopGraphNaming.namedAnsweringFilledCalls(_:join:answeredByCall:flatParameterMockDefaults:foreignPublicMockTypes:graphs:)`);
		// any other root that holds a call, which the top graphs' naming was not shown to name, has its world built whole.
		// A root named so reads its world's top graph, which is made where no reader made it before, the root's world being laid
		// out; the join of a root named from its world is read, and its top graph made, only where some world holds an
		// erased instantiator that forwards other properties. A public mock is named from its world alone
		// (`namedFromWorld`, which answers for its root), as the top graphs' naming does not name one.
		if treeChecks.asksWorldForFills {
			if !isPublicMock, let join, let outcome = await topGraphNaming?.namedAnsweringFilledCalls(promoted, join: join, answeredByCall: filledCalls.answeredByCall, capturesClearedByFold: filledCalls.capturesClearedByFold, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes, graphs: &graphs) {
				return outcome
			}
		} else if !isPublicMock, !treeChecks.holdsCall, let outcome = await topGraphNaming?.named(promoted, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes, graphs: &graphs) {
			return outcome
		}
		return namedFromWorld(promoted, flatParameterMockDefaults: flatParameterMockDefaults, declaredTypeNames: declaredTypeNames, scansForErasedInstantiators: scansForErasedInstantiators, foreignPublicMockTypes: foreignPublicMockTypes, join: scansForErasedInstantiators ? join : nil, answersPublicMockRoot: isPublicMock, filledCalls: treeChecks.asksWorldForFills ? filledCalls : treeChecks.checkedFillsInTree ? (answeredByCall: [:], callParts: filledCalls.callParts, capturesClearedByFold: filledCalls.capturesClearedByFold, callerModule: filledCalls.callerModule, compilesGeneratedMocks: filledCalls.compilesGeneratedMocks) : nil, worldsBuiltWhole: &worldsBuiltWhole, recordFacts: &recordFacts)
	}

	/// The mock root `promoted` holds, named from its world alone, or why its world cannot name it: every reason a root
	/// keeps its tree but a public mock, a call of another module's public mock in the module, and a check of its tree
	/// (`leavingTreeUnbuilt(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:)`, whose
	/// `foreignPublicMockTypes` it takes for the types the world builds inline). The mock worlds' pre-pass names a
	/// root that keeps its tree with it (`DependencyTreeGenerator.mockWorldsSharing(graphs:unbuiltMockRoots:treeMockRootsNamedFromWorld:treeRootRefusals:promotedReceivedByType:flatParameterMockDefaults:cycleEdges:sendableConfigurationTypeNames:actorScan:sendableConfigurations:)`),
	/// since those reasons are the tree's own, not the world's names': the world names a public mock or a root that
	/// calls one no more than it does unbuilt (`MockTreeNamesFromWorld.Refusal`).
	/// `scansForErasedInstantiators` is `false` where the mock worlds' columns found no such erased instantiator in any
	/// world (`MockWorldsGraph.holdsErasedInstantiatorForwardingOtherProperties`); where it is `true`, the root's own world
	/// answers, from `join`, its world's join with the columns, where the module built them, and else from its world built
	/// whole. `worldsBuiltWhole` counts the world this builds whole.
	static func namedFromWorld(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, join: MockWorldJoin?, answersPublicMockRoot: Bool = false, filledCalls: FilledCalls? = nil, worldBuiltWhole builtWorld: TypeFactsGraph? = nil, worldsBuiltWhole: inout Int, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> Outcome {
		// The world built whole already, where the driver built it for the root's tree's checks, else built here.
		let world = builtWorld ?? worldBuiltWhole(of: promoted.worldRoot, recordFacts: &recordFacts)
		worldsBuiltWhole += 1
		GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
		// A root whose checks walked its tree for its fills, or whose calls that fill builders were left to its world
		// (`MockRootTreeChecks.leavingFilledCallsToWorld()`), is refused where its world's fills find something, whose
		// finding production reports, or where its world builds a fill in a `@Sendable` function its edge does not open,
		// whose builder's name the records do not spell yet: `filledCalls` is `nil` for every other root.
		if let filledCalls {
			GenerationWork.record(1, by: .askingMockRootWorld)
			guard world.filledCallsNeedNoTree(answeredByCall: filledCalls.answeredByCall, callParts: filledCalls.callParts, callerModule: filledCalls.callerModule, compilesGeneratedMocks: filledCalls.compilesGeneratedMocks) else { return .keepsTree(.treeCheck, worldBuiltWhole: world) }
		}
		var declarationVisits = 0
		var noNameListReader: MockWorldsTreeNameListReader?
		guard let named = named(
			promoted.instantiable,
			worldRoot: MockWorldRoot(scope: promoted.worldRoot, receivesPassedNil: promoted.receivesPassedNil),
			spelledAs: promoted.allReceived,
			from: .worldBuiltWhole(world),
			flatParameterMockDefaults: flatParameterMockDefaults,
			// A type with a public mock that the world builds inline, as it builds any other type, is no call, so nothing above
			// keeps the root for it.
			foreignPublicMockTypesBuiltInline: foreignPublicMockTypes.isEmpty ? [] : Set((0..<Int32(world.declarationCount)).compactMap { declaration in
				let type = world.scope(of: declaration).instantiable.concreteInstantiable
				return foreignPublicMockTypes.contains(type) ? type : nil
			}),
			declarationVisits: &declarationVisits,
			nameListReader: &noNameListReader,
			answersPublicMockRoot: answersPublicMockRoot,
			surfacedByPublicMockCalls: promoted.instantiable.generateMock == .public ? [] : promoted.surfacedByPublicMockCalls,
		) else { return .keepsTree(.treeNames, worldBuiltWhole: world) }
		// The tree's build reports an erased instantiator whose first generic argument is not the forwarded properties of the
		// type it builds, so a root whose world holds one keeps its tree to report it. The world's places are the tree's,
		// each checked as the tree checks a child it builds, through no other module's names
		// (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`); a hole's fill, which the tree checks through
		// its hole's modules, is no place of a mock root's world.
		guard !scansForErasedInstantiators || !(join?.holdsErasedInstantiatorForwardingOtherProperties ?? MockWorldsSharedColumns.holdsErasedInstantiatorForwardingOtherProperties(inWorld: world, declaredTypeNames: declaredTypeNames)) else {
			return .keepsTree(.erasedInstantiator, worldBuiltWhole: world)
		}
		return .leftUnbuilt(named)
	}

	/// The root of `instantiable`, whose world's root is `worldRoot`, named from `graph`, its world built whole or its
	/// world's top graph, every name read by one rule from either: its tree's names, what its tree receives (spelled by
	/// `allReceived`, what its promotion binds) and its level builds, the signature those lower, its level's nodes and the
	/// loop members bound nowhere. `nil` where the graph does not answer its tree's names, or its root receives a property
	/// `allReceived` holds no spelling of. `nameListReader` reads the names beneath a top graph's frontiers, `nil` for a
	/// world built whole.
	static func named(
		_ instantiable: Instantiable,
		worldRoot: MockWorldRoot,
		spelledAs allReceived: Set<Property>,
		from graph: NamingGraph,
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		foreignPublicMockTypesBuiltInline: Set<TypeDescription>,
		declarationVisits: inout Int,
		nameListReader: inout MockWorldsTreeNameListReader?,
		answersPublicMockRoot: Bool = false,
		surfacedByPublicMockCalls: Set<Property> = [],
	) -> UnbuiltMockRoot? {
		let world = graph.graph
		GenerationWork.record(1, by: .namingMockRoots)
		guard case let .names(names) = MockTreeNamesFromWorld.treeNames(of: instantiable, world: world, declarationVisits: &declarationVisits, nameListReader: &nameListReader, answersPublicMockRoot: answersPublicMockRoot) else { return nil }
		let rootInputs = MockTreeNamesFromWorld.rootInputs(ofWorld: world, spelledAs: allReceived, surfacedByPublicMockCalls: surfacedByPublicMockCalls, leavesOutReceivesBoundNowhere: true)
		let inputs = rootInputs.inputs.readingUnbuiltDependencies(of: names.names)
		return UnbuiltMockRoot(
			worldRoot: worldRoot,
			namedFrom: graph,
			treeNames: names,
			inputs: inputs,
			childrenInBuildOrder: rootInputs.childrenInBuildOrder,
			loopsOfChildren: rootInputs.loopsOfChildren,
			inlinePositionsOfChildren: rootInputs.inlinePositionsOfChildren,
			signature: ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: names, inputs: inputs),
			rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: world),
			loopMembersBoundNowhere: loopMembersBoundNowhere(of: instantiable, inWorld: world),
			foreignPublicMockTypesBuiltInline: foreignPublicMockTypesBuiltInline,
			rowsDeclaration: nil,
		)
	}

	/// The root of `instantiable`, whose world's root is `worldRoot`, made from `declaration`, its type's declaration in
	/// `rows`, the mock worlds' rows graph (`MockWorldsCandidacies.rowsDeclaration(of:)`), before any name of its tree is
	/// read and with no world's top graph, where the facts say its `mock()` may be one call of its own type's home
	/// (`MockWorldsCandidacy.candidate`): its tree instantiates nothing it does not build and receives nothing, so its
	/// signature takes nothing beside its overrides, which is lowered here from no tree names and what the declaration's
	/// subtree receives and its children (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:at:declaring:)`), and its
	/// level's nodes are read off the declaration's edges, which are the root's. No loop member is bound nowhere: a shared
	/// declaration takes part in no loop of builders (`MockWorldsTable`). Its names are read only where its world is laid
	/// out (`MockWorldsSharing`), and a root left out of the rows is lowered as one call of its own type's home from this
	/// signature (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
	static func beforeNames(_ instantiable: Instantiable, worldRoot: MockWorldRoot, rows: TypeFactsGraph, declaration: DeclarationID, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], foreignPublicMockTypesBuiltInline: Set<TypeDescription>) -> UnbuiltMockRoot {
		let rootInputs = MockTreeNamesFromWorld.rootInputs(ofWorld: rows, spelledAs: [], at: declaration, declaring: worldRoot.scope.propertiesToDeclare)
		let noTreeNames = ScopeGenerator.TreeNames(
			names: ScopeGenerator.MockTreeNames(rootProperties: [], mockedTypeUncoveredDependencies: [], uncoveredDependencies: [], namesDeclaredInBuilderFunctions: NamesBoundInMockTree(), builderFunctionNames: NamesBoundInMockTree()),
			mockedTypeUncoveredProperties: [],
		)
		return UnbuiltMockRoot(
			worldRoot: worldRoot,
			namedFrom: nil,
			treeNames: noTreeNames,
			inputs: rootInputs.inputs,
			childrenInBuildOrder: rootInputs.childrenInBuildOrder,
			loopsOfChildren: rootInputs.loopsOfChildren,
			inlinePositionsOfChildren: rootInputs.inlinePositionsOfChildren,
			signature: ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: noTreeNames, inputs: rootInputs.inputs),
			rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: rows, at: declaration),
			loopMembersBoundNowhere: [],
			foreignPublicMockTypesBuiltInline: foreignPublicMockTypesBuiltInline,
			rowsDeclaration: declaration,
		)
	}

	/// The members of the root's loops of builders read only inside their loop that the construction does not read, which
	/// the root's level binds no wrapper of, as `ScopeGenerator`'s `loopMembersReadOnlyInsideTheirLoop()` finds them: the
	/// construction reads each dependency it receives or instantiates, the child of that exact property, or, where there
	/// is none, the child of its other form. Read from the root's edges in `world`, the root's world built whole or its
	/// world's top graph, which holds the root's edges as the world built whole does.
	static func loopMembersBoundNowhere(of instantiable: Instantiable, inWorld world: TypeFactsGraph) -> Set<Property> {
		let rootEdges = world.edgeFacts(from: 0)
		let childProperties = Set(rootEdges.compactMap { world.property(of: $0.child) })
		var constructionReadProperties = Set<Property>()
		var constructionReadUnwrappedProperties = Set<Property>()
		for dependency in instantiable.dependencies {
			switch dependency.source {
			case .received, .instantiated:
				if childProperties.contains(dependency.property) {
					constructionReadProperties.insert(dependency.property)
				} else {
					constructionReadUnwrappedProperties.insert(dependency.property.asUnwrappedProperty)
				}
			case .aliased, .forwarded:
				continue
			}
		}
		let membersReadOutsideTheirLoop = Set(world.rootLoopMembersReadOutsideTheirLoop)
		return Set(rootEdges.compactMap { edge -> Property? in
			guard edge.loop >= 0,
			      !membersReadOutsideTheirLoop.contains(edge.child),
			      let property = world.property(of: edge.child),
			      !constructionReadProperties.contains(property),
			      !constructionReadUnwrappedProperties.contains(property.asUnwrappedProperty)
			else { return nil }
			return property
		})
	}
}

/// The complete names of a mock root left unbuilt (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`): what the records of
/// its world read of its lowering (`MockRootNames`), and the names its level binds, from which the names apart come.
struct UnbuiltMockRootNames: Sendable {
	let names: MockRootNames
	let levelNames: MockLowering.RootLevelNames
	/// What the root binds before its nodes, as its records read it (`NodeRecords.mockRootBindings(outerDeclarations:in:)`),
	/// which the rows of the mock worlds' shared graph answer a receive only if available from (`MockWorldsRows`).
	let rootBindings: [Property]
}

extension UnbuiltMockRoot {
	/// The root's complete names: those its signature lowers, and the names apart its level binds
	/// (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), read from its world and its signature alone,
	/// so that the module's mock generation can name every root left unbuilt before any root is lowered, and the root's
	/// lowering (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`) reads the same names. The configurations of
	/// the `Sendable` form are the module's, `sendableConfigurationTypeNames`, unioned over every mock root before any is
	/// named, which the root's lowering reads too, so a row made from these names reads what its world built whole reads.
	/// `nil` for a root made before its names, which has none until its world's top graph names it.
	func completeNames(of instantiable: Instantiable, cycleEdges: Set<ScopeGenerator.CycleEdge>, sendableConfigurationTypeNames: Set<String>) -> UnbuiltMockRootNames? {
		namedFrom.map { Self.completeNames(of: instantiable, signature: signature, rootLevelNodes: rootLevelNodes, loopMembersBoundNowhere: loopMembersBoundNowhere, receivesPassedNil: worldRoot.receivesPassedNil, inWorld: $0.graph, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
	}

	/// The complete names of the mock root of `instantiable` whose `mock()` takes `signature`, read from `world`: the root's
	/// world built whole, or its world's top graph (`UnbuiltMockRoot.NamingGraph`), each with the level's nodes,
	/// `rootLevelNodes`, and `loopMembersBoundNowhere` read from it.
	static func completeNames(
		of instantiable: Instantiable,
		signature: MockLowering.RootSignature,
		rootLevelNodes: [MockLowering.LevelNode],
		loopMembersBoundNowhere: Set<Property>,
		receivesPassedNil: MockReceivesPassedNil,
		inWorld world: TypeFactsGraph,
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
	) -> UnbuiltMockRootNames {
		var names = MockRootNames(
			unavailableDependencyOverrides: signature.onlyIfAvailableOverrides.compactMap { override in signature.unavailableDependencyOverrideNames[override.receivedProperty].map { (override.receivedProperty, $0) } },
			onlyIfAvailableOverrideNames: Dictionary(
				signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }.map { ($0.receivedProperty.label, $0.name) },
				uniquingKeysWith: { first, _ in first },
			),
			flatReceivedParameterNames: instantiable.generateMock == .public ? [:] : Dictionary(
				signature.flatReceivedParameters.map { ($0.property.asUnwrappedProperty, $0.name) },
				uniquingKeysWith: { first, _ in first },
			),
			passedUpBuilderNames: signature.passedUpBuilderNames,
			uncoveredParameterNames: Dictionary(
				signature.uncoveredRootParameters.filter { !$0.isSendableAutoclosure }.map { ($0.property, $0.label) },
				uniquingKeysWith: { first, _ in first },
			),
			edgesConfigurationsLeaveOut: cycleEdges,
			placeBuilderBindings: signature.builderDeclarationsAndPlaceBindings.placeBuilderBindings,
			fillPlaceBuilderBindings: signature.builderDeclarationsAndPlaceBindings.fillPlaceBuilderBindings,
			uncoveredAutoclosureBindings: signature.uncoveredAutoclosureBindings,
			wrapperBindingNames: signature.lazilyInstantiatedBindingNamesByLabelAndType,
			loopMembersBoundNowhere: loopMembersBoundNowhere,
			filledCallBuilders: signature.filledCallBuildersByFamily,
			receivesPassedNil: receivesPassedNil,
		)
		names.labelsPassedNilByPublicMockCalls = instantiable.generateMock == .public ? [] : signature.labelsPassedNilByPublicMockCalls
		names.publicMockReceivedParameterNames = instantiable.generateMock == .public ? Dictionary(
			signature.flatReceivedParameters.map { ($0.property.asUnwrappedProperty, $0.name) },
			uniquingKeysWith: { first, _ in first },
		) : [:]
		// What the root's lowering declares its records inside (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
		let level = MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: rootLevelNodes)
		names.namesApart = level.names.namesApart
		names.sendableConfigurationTypeNames = sendableConfigurationTypeNames
		var namedWorld = world
		namedWorld.mockRootNames = names
		return UnbuiltMockRootNames(names: names, levelNames: level.names, rootBindings: NodeRecords.mockRootBindings(outerDeclarations: level.outerDeclarations, in: namedWorld))
	}

	/// The imports the mock of `instantiable` takes outside its tree (`ScopeGenerator.fulfillersOfMockOutsideTree(mockDefaults:)`),
	/// its parameters classified from its world's names.
	func fulfillersOfMockOutsideTree(of instantiable: Instantiable, mockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]) -> Set<FulfillerImports.Fulfiller> {
		ScopeGenerator.fulfillersOfMockOutsideTree(of: instantiable, mockDefaults: mockDefaults) { mockDefaults in
			ScopeGenerator.mockRootParameters(instantiable: instantiable, mockDefaults: mockDefaults, treeNames: treeNames.names, inputs: inputs)
		}
	}
}

extension MockLowering {
	/// The names the level of the mock root of `instantiable`, whose `mock()` takes `signature`, binds, and what the root's
	/// body is declared inside (`outerDeclarations(of:)` around the receives the level binds again), read from the nodes of
	/// the level alone (`rootLevelNodes(ofWorld:)`), in the order the root builds them. A world's top graph holds its root's
	/// level as the world built whole does (`TypeFactsGraph(topOf:forMockGeneration:frontierRows:)` cuts only beneath a
	/// shared row, and the root is no row), so the mock worlds' pre-pass reads a world's outer declarations from it
	/// (`MockWorldsSharing.outerDeclarations(ofMockedType:)`) by the rule a root left unbuilt is named by.
	static func rootLevelDeclarations(of instantiable: Instantiable, signature: RootSignature, rootLevelNodes: [LevelNode]) -> (names: RootLevelNames, outerDeclarations: [Property]) {
		let levelNames = rootLevelNames(of: rootLevelNodes, besideNamesTaken: RootLevelNamesTaken(of: signature), renamesAbove: rootRenamesAbove(of: instantiable, signature: signature))
		let receivesBoundAgain = rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties(of: rootLevelNodes), bodyIndent: "").receivesBoundAgain
		return (levelNames, outerDeclarations(around: receivesBoundAgain, outerDeclarations(of: instantiable, signature: signature)))
	}

	/// What `mock()` binds of its `@Sendable` autoclosure parameters before its nodes, in the order the walk binds them
	/// (`lowerMockRootWithTree(of:context:worldRoot:)`): each parameter read into its local
	/// (`RootSignature.autoclosureLocals`), then the value of each the mocked type instantiates, bound from its local, or, for
	/// a place of a seam's own mock, from its builder, in the order the type declares them. Each with the declaration it makes, which node records read.
	static func rootAutoclosureBindings(of instantiable: Instantiable, signature: RootSignature) -> [(line: String, declaration: Property)] {
		let bindings = signature.uncoveredAutoclosureBindings
		// The mocked type's own places of a seam's own mock are bound from their builders there too, as the walk binds them
		// (`ScopeGenerator.SendableAutoclosureParameter.binding`).
		let placeBuilderBindings = signature.builderDeclarationsAndPlaceBindings.placeBuilderBindings
		let rootPlaces = Set(signature.passedUpBuilders.flatMap { $0.places.map(\.property) })
		return signature.autoclosureLocals + mockedTypeUncoveredProperties(of: instantiable, signature: signature).compactMap { property in
			((rootPlaces.contains(property) ? placeBuilderBindings[property] : nil) ?? bindings[property]).map { (line: $0.text, declaration: $0.property) }
		}
	}

	/// What the body of the mock of a root left unbuilt is declared inside, around the mocked type's own receives bound
	/// again: the parameters of `mock()`, the names it binds its place builders under and the builders a call passes up
	/// (`RootSignature.builderDeclarationsAndPlaceBindings`), the local each `@Sendable` autoclosure parameter is read into
	/// and the value of each the mocked type instantiates (`rootAutoclosureBindings(of:signature:)`), each override of what its tree
	/// receives only if available that something fulfills, then each override of a dependency nothing fulfills, and after
	/// the receives bound again, the wrappers it makes of the instances it takes.
	static func outerDeclarations(of instantiable: Instantiable, signature: RootSignature) -> (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]) {
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		var before = signature.parameters.map(\.declaration)
		before += signature.builderDeclarationsAndPlaceBindings.declarations
		before += passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature).map(\.declaration)
		before += rootAutoclosureBindings(of: instantiable, signature: signature).map(\.declaration)
		before += overridesBoundBeforeNodes.map { Property(label: $0.name, typeDescription: $0.typeDescription) }
		before += unavailableDependencyOverrides.map { Property(label: signature.unavailableDependencyOverrideNames[$0.receivedProperty] ?? $0.name, typeDescription: $0.typeDescription) }
		return (before, signature.lazilyInstantiatedBindings.map { Property(label: $0.name, typeDescription: $0.boundType) })
	}

	/// What the body of a mock root's records is declared inside: `declarations`, around `receivesBoundAgain`, the mocked
	/// type's own receives bound again (`RootBindings.receivesBoundAgain`). The root's names
	/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`) and its lowering read it alike.
	static func outerDeclarations(around receivesBoundAgain: [Property], _ declarations: (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property])) -> [Property] {
		var outerDeclarations = declarations.beforeReceivesBoundAgain
		outerDeclarations += receivesBoundAgain
		outerDeclarations += declarations.afterReceivesBoundAgain
		return outerDeclarations
	}

	/// The mocked type's receives only if available its construction is passed `nil`, as the walk of its tree reads them
	/// off its root's generator (`Scope`'s `unavailableOptionalProperties`): each a required receive of its label pins
	/// wherever the type is built, which production passes `nil` though the root binds a form of it (nothing is above the
	/// mocked type to pin it from above), and each that neither the type's own created properties nor the root's level bind
	/// a form of: the parameters of `mock()`, the bindings of its overrides, the wrappers it makes of the instances it takes,
	/// and the level's nodes.
	static func rootUnavailableProperties(of instantiable: Instantiable, signature: RootSignature, nodeProperties: Set<Property>, receivesPassedNil: MockReceivesPassedNil) -> Set<Property> {
		let declaredProperties = nodeProperties
			.union(signature.properties)
			.union(signature.onlyIfAvailableOverrides.map(\.receivedProperty))
			// The wrappers `mock()` makes of the instances it takes, under the labels they wrap.
			.union(signature.lazilyInstantiatedBindingNamesByLabelAndType.flatMap { label, names in names.keys.map { Property(label: label, typeDescription: $0) } })
			.union(instantiable.dependencies.filter { !$0.source.isReceived }.map(\.property))
		let boundForms = Set(declaredProperties.flatMap { CycleParameter.forms(providedBy: $0) })
		let concreteType = instantiable.concreteInstantiable
		return Set(instantiable.dependencies.compactMap { dependency -> Property? in
			guard dependency.source == .received(onlyIfAvailable: true),
			      receivesPassedNil.pinnedWhereverBuilt[dependency.property.label]?[concreteType]?.contains(dependency.property) == true
			      || !boundForms.contains(dependency.property)
			else { return nil }
			return dependency.property
		})
	}
}

extension ScopeGenerator {
	/// The mock of `instantiable`, whose tree `root` leaves unbuilt, laid out from the node records of its world, or `nil`
	/// where they refuse it, and its tree must be built: what the walk of its tree writes
	/// (`lowerMockRootWithTree(of:context:worldRoot:)`) where node records lay it out, every input read from its world and
	/// its signature, and `names`, the root's complete names (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`). A refusal is
	/// reported to no test, since the walk of the tree built after asks node records again. Where `cleanWorld` is given,
	/// the pre-pass decided the root's world clean (`MockWorldsSharing.cleanWorld(ofMockedType:)`): its records are those of
	/// its top graph with its rows, and no world is built whole; `nil` then says those records refuse it, and the driver
	/// lowers it again from its world built whole. A root laid out from its clean world holds no configuration record yet:
	/// it comes with its walk of its configured nodes (`MockLowering.RootSurface.cleanConfigurationWalk`), whose records the
	/// module makes once every root is lowered.
	///
	/// A root made before its names, whose world takes no rows, is lowered with `names` `nil`, only as one call of its own
	/// type's home: its signature takes nothing beside its overrides (`UnbuiltMockRoot.beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
	/// so the names its level binds are read from that signature and the level's nodes alone
	/// (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), and no record of its world is made; `nil`
	/// where that call does not lay it out, and the root is named.
	static func lowerUnbuiltMockRoot(_ root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames?, context: MockContext, cleanWorld: MockWorldsSharing.CleanWorld? = nil, ownHomeCallWorld: MockWorldsSharing.OwnHomeCallWorld? = nil, prelaidRows: PrelaidRows? = nil, refused: (NodeRecordRefusal) -> Void = { _ in }) throws -> (result: MockLowering.Result, cleanConfigurationWalk: MockConfigurationWalk?)? {
		if let lowered = mockBuildingNothingElse(of: instantiable, context: context) {
			return (lowered, nil)
		}
		let (signature, nodeProperties, unavailableProperties) = rootReads(of: instantiable, root: root, context: context)
		let bodyIndent = "\(standardIndent)\(standardIndent)"
		// `mock()` binds what it takes before its nodes as the walk does, with no builder a call passes up: each override of
		// what its tree receives only if available that something fulfills, then the wrappers it makes of the instances it
		// takes and the mocked type's own receives bound again under their labels, which the one rule the walk reads gives
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`) from the names the world's
		// level binds.
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		// A public mock's plan, from the names its level binds its children under, as the walk of a tree plans it
		// (`lowerMockRootWithTree(of:context:worldRoot:)`), and the names its records read of it. Its root is named from its
		// world built whole (`UnbuiltMockRoot.leavingTreeUnbuilt`), so no clean world lays it out.
		let publicMockRoot = publicMockRoot(of: instantiable, root: root, context: context)
		// A root of a clean world whose type has a home it may call, and whose `mock()` binds from its signature exactly what
		// the home captures, is one call of that home (`MockHomes.oneCall(of:signature:overridesBoundBeforeNodes:rootNodeProperties:)`): the
		// home's body is the type's row's, built from the same declarations as the root's body, so the call builds what that
		// body would, in the same order, from the same overrides' members and the same values. A home whose row's function
		// takes more than its configuration and what it captures is no such call: its row was laid out where a type above
		// passes it those values, which the root binds itself, so the call would hand the home nothing for them.
		let builders = (signature.filledCallBuilderDeclarations + signature.placeOnlyBuilderDeclarations).sorted { $0.label < $1.label }
		// What the call reads of the world: a root with no names reads `ownHomeCallWorld`, with no top graph; a named root
		// reads its clean world.
		let homeWorld = names == nil ? ownHomeCallWorld : cleanWorld?.ownHomeCallWorld
		let ownHome: MockHomes.OneCall? = if homeWorld != nil, unavailableProperties.isEmpty, let homes = prelaidRows?.homes {
			ownHomeCall(of: instantiable, among: homes, signature: signature, overridesBoundBeforeNodes: overridesBoundBeforeNodes, rootNodeProperties: nodeProperties, context: context)
		} else {
			nil
		}
		let levelNames = names?.levelNames ?? MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		let rootBindings = { (levelNames: MockLowering.RootLevelNames) in
			MockLowering.rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: bodyIndent)
		}
		var laidOut = try statementsWithoutRecords(of: instantiable, isNamed: names != nil, levelNames: levelNames, rootBindings: rootBindings, publicMock: publicMockRoot?.names, builders: publicMockRoot?.plan.filledCallBuildersByFamily ?? signature.inlinePlaceBuildersByFamily, ownHome: ownHome, homeWorld: homeWorld, context: context)
		if laidOut == nil, let names {
			laidOut = try namedRootStatements(of: instantiable, root: root, names: names, signature: signature, levelNames: levelNames, rootBindings: rootBindings, publicMockRoot: publicMockRoot, ownHome: ownHome, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidRows, refused: refused)
		}
		guard let laidOut else { return nil }
		return loweredUnbuiltMockRoot(of: instantiable, root: root, signature: signature, layout: laidOut.layout, publicMockRoot: publicMockRoot, overridesBoundBeforeNodes: overridesBoundBeforeNodes, unavailableDependencyOverrides: unavailableDependencyOverrides, unavailableProperties: unavailableProperties, builders: builders, bodyIndent: bodyIndent, fulfillersOfWorldBuiltWhole: laidOut.fulfillersOfWorldBuiltWhole, context: context)
	}

	/// The mock of `instantiable` where it builds nothing but the mocked type itself, or `nil` where it may build more. Kept
	/// out of `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt`
	/// holds.
	@inline(never)
	private static func mockBuildingNothingElse(of instantiable: Instantiable, context: MockContext) -> MockLowering.Result? {
		// A type with no dependencies and no default-valued parameter is one call of its construction (`lowerMockRoot(context:worldRoot:promotion:)`),
		// but for a public mock, whose tiers and guard its plan writes.
		if instantiable.generateMock != .public, instantiable.dependencies.isEmpty, (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false {
			MockLowering.Result(code: mockWithoutTree(of: instantiable, context: context))
		} else if instantiable.generateMock == .public, let publicMockContext = context.publicMockContext {
			publicMockWithoutTree(ifBuildingNothingButTypeOf: instantiable, publicMockContext: publicMockContext, context: context)
		} else {
			nil
		}
	}

	/// What the mock of `instantiable`, a root left unbuilt as `root`, is laid out from beside its records: its signature,
	/// with its overrides bound as the bodies of the module's types read them where it is written from those, what its
	/// level's nodes bind, and what its construction is passed `nil` for. Kept out of `lowerUnbuiltMockRoot`'s frame
	/// (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds: a function that reads a member of
	/// `context` holds copies of all of it.
	@inline(never)
	private static func rootReads(of instantiable: Instantiable, root: UnbuiltMockRoot, context: MockContext) -> (signature: MockLowering.RootSignature, nodeProperties: Set<Property>, unavailableProperties: Set<Property>) {
		let signature = context.typeBodies == nil ? root.signature : root.signature.bindingOverridesAsTypeBodiesReadThem(of: instantiable)
		let nodeProperties = MockLowering.nodeProperties(of: root.rootLevelNodes)
		let unavailableProperties = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: nodeProperties, receivesPassedNil: root.worldRoot.receivesPassedNil)
			.union(context.typeBodies == nil ? [] : signature.propertiesWithoutOverride(amongUnavailable: root.rootLevelNodes))
		return (signature, nodeProperties, unavailableProperties)
	}

	/// The statements of the mock of `instantiable` where no record of its world is made: written from the bodies of the
	/// module's types, or, for a root with no names, the call of its own type's home. The fulfillers are those its file
	/// imports for the bodies. Kept out of `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which its ceiling in
	/// `Scripts/async-frame-ceilings.txt` holds.
	@inline(never)
	private static func statementsWithoutRecords(of instantiable: Instantiable, isNamed: Bool, levelNames: MockLowering.RootLevelNames, rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, publicMock: PublicMockRootNames?, builders: [MockFilledCallBuilder.Family: MockFilledCallBuilder], ownHome: MockHomes.OneCall?, homeWorld: MockWorldsSharing.OwnHomeCallWorld?, context: MockContext) throws -> (layout: MockLowering.RootStatements, fulfillersOfWorldBuiltWhole: Set<FulfillerImports.Fulfiller>?)? {
		if let typeBodies = context.typeBodies, let fromTypeBodies = try MockLowering.typeBodyStatements(of: instantiable, from: typeBodies, bindings: rootBindings(levelNames), publicMock: publicMock, builders: builders) {
			(fromTypeBodies.statements, fromTypeBodies.fulfillers)
		} else if !isNamed, let ownHome, let homeWorld {
			MockLowering.ownHomeCallStatements(ownHome: ownHome, bindings: rootBindings(levelNames), homeWorld: homeWorld).map { ($0, nil) }
		} else {
			// A root with no names is laid out only as one call of its own type's home, read with no world, or not at all. No
			// test reaches the "not at all": a root has no names only where its world is left out of the rows, which needs its
			// own home, and a world left out whose home the pass of rows does not spell is the layout oracle's difference
			// (`MockWorldsLayout.swift:82`, `layoutReport(isDeclaredInModule:homes:)`: "left out with no home the pass of rows
			// spells"); every left-out root the layout tests build, `SafeDIToolMockWorldsLayoutTests`'
			// `mock_leavesWorldOutOfRows_whenRootIsOneCallOfOwnHome` among them, has its home spelled. So a
			// `nil` flows on as it is, and a root it leaves so is built from its tree
			// (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`).
			nil
		}
	}

	/// The one call of its own type's home that the mock of `instantiable` is, or `nil` where it is none. Kept out of
	/// `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds.
	@inline(never)
	private static func ownHomeCall(of instantiable: Instantiable, among homes: MockHomes, signature: MockLowering.RootSignature, overridesBoundBeforeNodes: [OnlyIfAvailableOverride], rootNodeProperties: Set<Property>, context: MockContext) -> MockHomes.OneCall? {
		// A clean world's rows share nothing a cycle reaches, so its root enters none; the signature settles what the home
		// captures, which the row's facts leave to it.
		guard let home = homes.homeByType[instantiable.concreteInstantiable],
		      home.takesOnlyItsConfiguration,
		      MockHomes.oneCallDeclarationFacts(of: instantiable, sendableConfigurationTypeNames: context.sendableConfigurationTypeNames, rootOnCycle: false) == nil,
		      [.oneCall, .laidOut(.captureBoundByNode)].contains(homes.table.oneCallRowFacts(ofRow: home.row, mockAttributes: instantiable.mockAttributes))
		else { return nil }
		return MockOneCallObservation.observed(MockHomes.oneCall(of: home, signature: signature, overridesBoundBeforeNodes: overridesBoundBeforeNodes, rootNodeProperties: rootNodeProperties), root: instantiable.concreteInstantiable)
	}

	/// The lowering of `root`, a root of `instantiable` its records laid out as `layout`: `mock()`'s bindings before its
	/// nodes, then a public mock's tiers or an internal mock's body. Kept out of `lowerUnbuiltMockRoot`'s frame
	/// (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds: it runs after the layout returns,
	/// so its frame is never on the stack beneath the layout's.
	@inline(never)
	private static func loweredUnbuiltMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, signature: MockLowering.RootSignature, layout: MockLowering.RootStatements, publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)?, overridesBoundBeforeNodes: [OnlyIfAvailableOverride], unavailableDependencyOverrides: [OnlyIfAvailableOverride], unavailableProperties: Set<Property>, builders: [(label: String, declaration: String)], bodyIndent: String, fulfillersOfWorldBuiltWhole: Set<FulfillerImports.Fulfiller>?, context: MockContext) -> (result: MockLowering.Result, cleanConfigurationWalk: MockConfigurationWalk?) {
		// `mock()` first binds each builder it takes apart from its label, in label order, then binds the mocked
		// type's own receive of one again under its label, as the walk does. Each adapter of a builder to a call that passes it
		// up in a form that takes a value is bound after the builders, which it calls. Each `@Sendable`
		// autoclosure parameter is then read into its local, and the value of each the mocked type instantiates bound from it,
		// as the walk binds them before the overrides. A public mock takes each override as a `T? = nil` parameter of `mock()`
		// under its name, which declares it, as the walk reads it
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`): only an internal mock binds it,
		// but for one a forwarded value stands in for, which a public mock binds again under the parameter's own name.
		// A builder only for the places its calls fill, or for places inside their fills, is bound apart so too, as the walk
		// binds it before the root's nodes.
		let passedUpBuilderLabels = Set(signature.passedUpBuilders.map(\.label))
		let builderNamesApart = signature.passedUpBuilders.map { (label: $0.label, internalName: $0.internalName) }
			+ signature.seamMockBuilders.filter { !passedUpBuilderLabels.contains($0.label) }.map { (label: $0.label, internalName: $0.internalName) }
		var bindingLines = builderNamesApart
			.filter { $0.internalName != $0.label }
			.enumerated()
			.sorted { ($0.element.label, $0.offset) < ($1.element.label, $1.offset) }
			.map { "\(bodyIndent)let \($0.element.internalName) = \($0.element.label)" }
		bindingLines += MockLowering.passedUpBuilderAdapterLines(of: signature, bodyIndent: bodyIndent)
		bindingLines += MockLowering.passedUpBuilderReceivesBoundAgain(of: instantiable, signature: signature, bodyIndent: bodyIndent).map(\.line)
		bindingLines += MockLowering.rootAutoclosureBindings(of: instantiable, signature: signature).map { "\(bodyIndent)\($0.line)" }
		let overridesSource = publicMockRoot == nil ? "\(ReservedName.mockOverridesParameterName)." : ""
		// A public mock binds only parameters again, which it takes whether something reads them or not.
		let unreadNames = publicMockRoot == nil ? layout.bindings.namesOfValuesUnread : []
		let overridesRead = root.inputs.overridesRead(among: overridesBoundBeforeNodes)
		// Each comes before the binding under the override’s own name, which hides a public mock’s parameter.
		bindingLines += overridesRead.compactMap { override in
			guard override.forwardedParameterName != nil, let name = override.nameBesideForwardedValue, !layout.bindings.namesOfValuesUnread.contains(name) else { return nil }
			return "\(bodyIndent)let \(name): \(override.typeDescription.asSource) = \(overridesSource)\(override.name)"
		}
		bindingLines += signature.overridesBound(among: overridesRead, leavingOut: unreadNames).filter { publicMockRoot == nil || $0.forwardedParameterName != nil }.map { override in
			"\(bodyIndent)let \(override.name): \(override.typeDescription.asSource) = \(overridesSource)\(override.name)\(override.forwardedParameterName.map { " ?? \($0)" } ?? "")"
		}
		bindingLines += overridesRead.compactMap { override in
			guard let name = override.nameOfWrapperAroundInstance, let wrapper = override.typeOfWrapperAroundInstance, !layout.bindings.namesOfValuesUnread.contains(name) else { return nil }
			return "\(bodyIndent)let \(name) = \(wrapper.asSource) { \(override.name)?.\(Dependency.lazilyInstantiatedInstancePropertyName) }"
		}
		bindingLines += unavailableDependencyOverrides.map { override in
			"\(bodyIndent)let \(signature.unavailableDependencyOverrideNames[override.receivedProperty] ?? override.name): \(override.typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.name)"
		}
		bindingLines += signature.lazilyInstantiatedBindingLines(leavingOut: unreadNames, indent: bodyIndent)
		bindingLines += layout.bindings.receiverBindingLines
		var homeClaims = layout.homeClaims
		homeClaims?.prefix = MockHomeClaims.itemCount(of: bindingLines)
		if !layout.statements.isEmpty {
			bindingLines.append(layout.statements)
		}
		// The mocked type is passed the instance of each lazy wrapper at the root's level it reads by value, and of each wrapper
		// a public mock takes in place of what it receives by value, as the walk passes the instances its root's generators
		// declare (`rootInstancesReadByValue(of:among:)`).
		let instancesReadByValue = MockLowering.rootInstancesReadByValue(of: instantiable, among: Set(root.rootLevelNodes.compactMap { node -> Property? in
			switch node {
			case let .property(property, _): property.asLazilyInstantiatedInstanceProperty
			case let .alias(property): property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			case .other: nil
			}
		}).union(signature.instancesReadThroughWrapperParameters))
		if let publicMockRoot {
			// A public mock's tiers, overrides and guard, as the walk of a tree writes them (`MockLowering+PublicMocks.swift`).
			let lowered = publicMock(of: instantiable, plan: publicMockRoot.plan, publicMockContext: publicMockRoot.context, signature: signature, surface: layout.surface, bindingLines: bindingLines, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context)
			return (MockLowering.Result(code: lowered.code, configurations: lowered.configurations, calledHomeRows: layout.calledHomeRows, homeClaims: homeClaims, moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse, fulfillersOfWorldBuiltWhole: fulfillersOfWorldBuiltWhole), nil)
		}
		return (
			MockLowering.Result(
				code: mockWithTree(of: instantiable, signature: signature, surface: layout.surface, bindingLines: bindingLines, builders: builders, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context, returnsFromBindingLines: layout.callsOwnHome),
				configurations: layout.surface.configurations,
				calledHomeRows: layout.calledHomeRows,
				homeClaims: homeClaims,
				moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse,
				fulfillersOfWorldBuiltWhole: fulfillersOfWorldBuiltWhole,
				laidOutStatements: layout.statements,
			),
			layout.surface.cleanConfigurationWalk,
		)
	}

	/// The statements of `root`, a named root of `instantiable`, laid out from its clean world's top graph with its rows or
	/// from its world built whole, and the fulfillers of that world built whole where a public mock reads its imports from
	/// it; `nil` where its records do not lay it out. Kept out of `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which
	/// otherwise holds the world through the whole lowering and outgrows its ceiling in `Scripts/async-frame-ceilings.txt`.
	@inline(never)
	private static func namedRootStatements(of instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames, signature: MockLowering.RootSignature, levelNames: MockLowering.RootLevelNames, rootBindings: (MockLowering.RootLevelNames) -> MockLowering.RootBindings, publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)?, ownHome: MockHomes.OneCall?, context: MockContext, cleanWorld: MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows?, refused: (NodeRecordRefusal) -> Void) throws -> (layout: MockLowering.RootStatements, fulfillersOfWorldBuiltWhole: Set<FulfillerImports.Fulfiller>?)? {
		var fulfillersOfWorldBuiltWhole: Set<FulfillerImports.Fulfiller>?
		// A clean world's records are its top graph's with its rows, so no world is built whole for it; any other root's
		// are its world's built whole, the one it was named from where it was.
		var world = cleanWorld?.topGraph ?? root.worldBuiltWhole(reading: context.moduleRecordFacts)
		// A public mock's file reads its imports from the declarations of the world it is laid out from where that world is
		// built whole, as a tree's walk reads them from its nodes: no clean world's shared graph answers them.
		if publicMockRoot != nil, cleanWorld == nil {
			var fulfillers = Set<FulfillerImports.Fulfiller>()
			for declaration in world.graph.nodes {
				fulfillers.formUnion(MockWorldsOwnImports.fulfillers(of: declaration))
			}
			GenerationWork.record(world.graph.nodes.count, by: .collectingTypesOfATree)
			fulfillersOfWorldBuiltWhole = fulfillers
		}
		world.mockRootNames = names.names
		world.publicMockCallParts = context.publicMockCallParts
		let inlinePlaceBuildersByFamily = signature.inlinePlaceBuildersByFamily
		// A type with another module's public mock that the world builds inline, not as a call, may build a place of it from a
		// builder a call of an internal mock passes up, which `mock()` binds (as 2.4.6's tree walk did). A public mock passes
		// no builder up: its calls hand theirs its own struct (`ScopeGenerator.seamMockBuilders`).
		let readsPassedUpBuilderInline = !signature.passedUpBuilders.isEmpty && !root.foreignPublicMockTypesBuiltInline.isEmpty && (0..<Int32(world.declarationCount)).contains { declaration in
			world.construction(of: declaration) != .publicMockCall && root.foreignPublicMockTypesBuiltInline.contains(world.scope(of: declaration).instantiable.concreteInstantiable)
		}
		var outerDeclarations = MockLowering.outerDeclarations(of: instantiable, signature: signature)
		// A builder a call passes up is in scope under its label and, bound apart, under its internal name, as the walk
		// declares it (`lowerMockRootWithTree(of:context:worldRoot:)`). A call that fills other builders too binds it again
		// under the label its leaf receives it as where that differs, before the call (`MockLowering.Walk.publicMockCallNode`),
		// which its places read.
		for builder in signature.passedUpBuilders {
			for property in builder.properties.prefix(1) {
				let builderType = property.typeDescription.strippingEscaping
				outerDeclarations.beforeReceivesBoundAgain.append(Property(label: builder.label, typeDescription: builderType))
				if builder.internalName != builder.label {
					outerDeclarations.beforeReceivesBoundAgain.append(Property(label: builder.internalName, typeDescription: builderType))
				}
			}
			for property in builder.properties where property.label != builder.label && property.label != builder.internalName {
				outerDeclarations.beforeReceivesBoundAgain.append(Property(label: property.label, typeDescription: property.typeDescription.strippingEscaping))
			}
		}
		if let publicMockRoot {
			world.mockRootNames.publicMock = publicMockRoot.names
			world.mockRootNames.loopReentries = context.loopReentries
			// Its calls read each builder under the internal name its plan gives it.
			world.mockRootNames.filledCallBuilders = publicMockRoot.plan.filledCallBuildersByFamily
			// It takes each child it promotes as an optional parameter, `T? = nil` whether the child is optional or not
			// (`ScopeGenerator.publicMockParameterProperty(of:)`), which the child reads first
			// (`NodeRecords.publicMockPromotedAlternative(named:of:)`).
			outerDeclarations.beforeReceivesBoundAgain += publicMockRoot.names.promotedProperties.sorted().map { property in
				Property(label: publicMockRoot.names.promotedParameterNames[property] ?? property.label, typeDescription: ScopeGenerator.publicMockParameterProperty(of: property).typeDescription)
			}
			// It takes each builder its facts shape under the builder's internal name, whose member for their case its calls that
			// pass a place up read (`NodeRecords.publicMockCallInputs`), as a seam's root declares them
			// (`ScopeGenerator.seamRootBodyDeclarations(of:seamRoot:)`).
			outerDeclarations.beforeReceivesBoundAgain += (root.inputs.mockBuilders?.builders ?? []).map { Property(label: $0.internalName, typeDescription: $0.parameterType) }
		}
		// An internal mock's places of other modules' public mocks its world builds inline read the builders its calls
		// fill or pass up (`MockLowering.inlinePlaceBuilders(in:builders:foreignPublicMocks:)`), whatever their labels, so
		// its records bind what the walk binds and no call binds other than nodes: such a root names each place's builder
		// wherever one of its types is built inline beside a call that passes a builder up, as where the module calls none
		// of them. A clean world's top graph ends at frontiers whose rows every world shares, in which no place may read one
		// world's builder, so such a root is lowered from its world built whole; and a world that does not say which builder
		// a place reads is built again, reading it from above (`TypeFactsInlinePlaceBuilderReads`), with the names the root
		// was named by: the reads it adds name nothing.
		if publicMockRoot == nil, !inlinePlaceBuildersByFamily.isEmpty, readsPassedUpBuilderInline || !root.foreignPublicMockTypesBuiltInline.isSubset(of: context.foreignPublicMockTypesCalled) {
			guard cleanWorld == nil else { return nil }
			var inlinePlaceBuilders = try MockLowering.inlinePlaceBuilders(in: world, builders: inlinePlaceBuildersByFamily, foreignPublicMocks: context.foreignPublicMocks)
			if let reads = inlinePlaceBuilders.readsToBuildWorldWith {
				var recordFacts = TypeFactsRecordFacts.ByRecord(reading: context.moduleRecordFacts)
				let mockRootNames = world.mockRootNames
				world = UnbuiltMockRoot.worldBuiltWhole(of: root.worldRoot.scope, inlinePlaceBuilderReads: reads, recordFacts: &recordFacts)
				GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
				world.mockRootNames = mockRootNames
				world.publicMockCallParts = context.publicMockCallParts
				inlinePlaceBuilders = try MockLowering.inlinePlaceBuilders(in: world, builders: inlinePlaceBuildersByFamily, foreignPublicMocks: context.foreignPublicMocks)
			}
			world.mockRootNames.inlinePlaceBuilders = inlinePlaceBuilders.byDeclaration
			world.mockRootNames.inlinePlaceBuildersByVariant = inlinePlaceBuilders.byVariant
		}
		let laidOut = try nodeRecordsMockStatements(
			of: instantiable,
			world: world,
			levelNames: levelNames,
			rootBindings: rootBindings,
			sendableConfigurationTypeNames: context.sendableConfigurationTypeNames,
			outerDeclarations: outerDeclarations,
			handWrittenMockDefaultParameters: context.handWrittenMockDefaultParameters,
			cleanWorld: cleanWorld,
			prelaidRows: cleanWorld == nil ? nil : prelaidRows,
			ownHome: ownHome,
			// A public mock declares its entered places itself: its body is emitted per tier.
			declaresEnteredPlacesInModule: publicMockRoot == nil,
			// A public mock's own hole sites are bound from the builders `mock()` takes, as the walk's records bind them
			// (`lowerMockRootWithTree(of:context:worldRoot:)`).
			mockRootHoles: root.ownHoles(),
			refused: refused,
		)
		return laidOut.map { (layout: $0, fulfillersOfWorldBuiltWhole: fulfillersOfWorldBuiltWhole) }
	}

	/// The nodes of the level of `root` that the public mock of `instantiable` takes parameters for
	/// (`publicMockPromotedProperties(of:amongRootLevelProperties:)`), in generation order, each with the name its level
	/// binds it under.
	static func publicMockPromotedNodes(of instantiable: Instantiable, root: UnbuiltMockRoot) -> [(property: Property, name: String)] {
		let builtProperties: [Property?] = root.rootLevelNodes.map { node in
			guard case let .property(property, isUnavailableDependency: false) = node else { return nil }
			return property
		}
		let promotedProperties = Set(publicMockPromotedProperties(of: instantiable, amongRootLevelProperties: builtProperties.compactMap(\.self)))
		let bindingNames = MockLowering.levelBindingNames(of: root.rootLevelNodes, besideParametersKeepingTheirLabels: MockLowering.RootLevelNamesTaken(of: root.signature).parametersKeepingTheirLabels)
		return zip(builtProperties, bindingNames).compactMap { property, bindingName in
			guard let property, let bindingName, promotedProperties.contains(property) else { return nil }
			return (property: property, name: bindingName)
		}
	}

	/// The plan of the public mock of `instantiable`, a root left unbuilt as `root`, and the names its records read of it
	/// (`PublicMockRootNames`), or `nil` for a root that is no public mock. Its world holds no call but one that fills every
	/// builder it takes (`MockTreeNamesFromWorld`), whose families the plan takes optional builders of, named as a tree's
	/// plan names them (`publicMockFilledFamilies(ofWorldNames:)`); it takes the builders its facts shape for its own hole sites,
	/// which its inputs hold (`UnbuiltMockRoot.takingBuilders(_:of:flatParameterMockDefaults:)`); its children are its
	/// level's nodes, bound under the names its level binds them by, as the walk binds a tree's children. Kept out of
	/// `lowerUnbuiltMockRoot`'s frame (`@inline(never)`), which its ceiling in `Scripts/async-frame-ceilings.txt` holds.
	@inline(never)
	private static func publicMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, context: MockContext) -> (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? {
		guard instantiable.generateMock == .public, let publicMockContext = context.publicMockContext else { return nil }
		let signature = root.signature
		let promotedNodes = publicMockPromotedNodes(of: instantiable, root: root)
		var plan = publicMockPlan(
			of: instantiable,
			signature: signature,
			promotedNodes: promotedNodes,
			builders: root.inputs.mockBuilders,
			receiverModulesByLabel: root.receiverModulesByLabel ?? receiverModules(ofTypesBuiltFrom: MockTreeNamesFromWorld.builtInstantiables(ofWorld: root.worldBuiltWhole(reading: context.moduleRecordFacts)), context: publicMockContext),
			filledFamilies: publicMockFilledFamilies(ofWorldNames: root.treeNames.names),
			hasOverrides: root.rootLevelNodes.contains { node in
				if case .property(_, isUnavailableDependency: false) = node {
					true
				} else {
					false
				}
			},
			context: context,
			publicMockContext: publicMockContext,
		)
		plan.noTierParameters = ScopeGenerator.noTierParameters(
			ofCalls: root.omittingPublicMockCalls,
			leftOut: ScopeGenerator.receivedOnlyByPublicMockCallsLeftOut(
				receivedOnlyByPublicMockCalls: root.inputs.receivedOnlyByPublicMockCalls,
				passedByPublicMockCalls: root.inputs.passedByPublicMockCalls,
				labelsReadInsideSendableFunctions: root.inputs.passedByPublicMockCallLabelsReadInsideSendableFunctions,
			),
		)
		return (
			plan,
			publicMockContext,
			PublicMockRootNames(configurationTypeNameByType: publicMockContext.configurationTypeNameByType, promotedProperties: Set(promotedNodes.map(\.property)), promotedParameterNames: plan.promotedParameterNames, instancesReadThroughWrapperParameters: signature.instancesReadThroughWrapperParameters),
		)
	}
}

/// What a test observes of the mock roots `generateMockCode` builds no generator tree for (`UnbuiltMockRoot`).
public enum MockRootTreeSkipObservation {
	/// Handed each mock root's outcome where node records lay mock roots out, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockRootTreeSkipReport) -> Void>?
}

/// One mock root's outcome (`MockRootTreeSkipObservation`).
public struct MockRootTreeSkipReport: Sendable, Equatable {
	/// The outcome of a root left unbuilt whose records laid it out.
	public static let leftUnbuilt = "left unbuilt"
	/// The outcome of a root left unbuilt whose records refused it, whose tree was built after.
	public static let builtAfterRecordsRefused = "built after its records refused"

	public init(root: String, outcome: String) {
		self.root = root
		self.outcome = outcome
	}

	/// The mocked type.
	public let root: String
	/// `leftUnbuilt`, `builtAfterRecordsRefused`, or why the root kept its tree (`UnbuiltMockRoot.Refusal`).
	public let outcome: String
}

/// The oracle of a clean lowering (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`), where a
/// test observes node records, the rows or the sharing: the root whose world the pre-pass decides clean is lowered from
/// its world built whole too, which `recordsWorldBuiltWhole` hands the observers of the rows and the sharing, tagged as the
/// oracle's. Holds that function only.
struct CleanLoweringOracle: Sendable {
	let recordsWorldBuiltWhole: TaskLocalFunction<@Sendable (TypeDescription, MockWorldBuiltWhole) -> Void>?
	/// Where the pre-pass leaves worlds out of the rows, the pre-pass made with every world laid out and its pass of rows
	/// without homes, from which the oracle lays out a root left out without homes, as the module did before any world was
	/// left out.
	let everyWorldLaidOut: (sharing: MockWorldsSharing, prelaidRows: PrelaidRows?)?
}

/// How a mock root left unbuilt was lowered (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`).
struct UnbuiltMockRootLowering: Sendable {
	/// Which records the root's statements were laid out from.
	enum Path: Equatable, Sendable {
		/// The records of its world built whole: the pre-pass did not run, or decided the world built whole.
		case worldBuiltWhole
		/// The records of its clean world's top graph with its rows, with no world built whole.
		case cleanWorld
		/// The records of its world built whole, after the records of its clean world refused it.
		case worldBuiltWholeAfterCleanWorldRefused
	}

	/// What a root laid out from its clean world waits on for the module's configuration step
	/// (`DependencyTreeGenerator.settlingCleanConfigurations(of:mockedTypes:configurations:handWrittenMockDefaultParameters:)`):
	/// its walk of its configured nodes, `nil` for a root that configures none, and, where the oracle ran, the lowering of
	/// its world built whole, `nil` inside where that is refused. Held from the root's lowering until that step.
	struct CleanConfigurations: Sendable {
		let walk: MockConfigurationWalk?
		let oraclesLowering: MockLowering.Result??
		/// Where the oracle ran and the root calls homes, its code laid out without homes, which the oracle compares in its
		/// place; `nil` inside where the root is refused without homes.
		let codeWithoutHomes: String??
	}

	/// The root's code, or `nil` where its records refuse it and its tree is built. A root laid out from its clean world
	/// holds no configuration record until the module's configuration step.
	let result: MockLowering.Result?
	let path: Path
	/// Where `result` is `nil`, the refusal of the records the root's tree is built after; `nil` for a root with no names
	/// whose world's own home was not laid out, which no test reaches (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`).
	var refusal: NodeRecordRefusal?
	/// Where the oracle ran and the clean world's lowering is not its world built whole's, how they differ, once the
	/// module's configuration step has compared them.
	var oracleDifference: String?
	/// For a root laid out from its clean world, until the module's configuration step.
	var cleanConfigurations: CleanConfigurations?
}

extension DependencyTreeGenerator {
	/// The lowering of `root`, the mock root of `instantiable` left unbuilt, named `names`: from `cleanWorld`, its clean world,
	/// where the pre-pass decided it clean, with no world built whole, or else from its world built whole, which a root whose
	/// clean records refuse it falls back to. Where `oracle` is given, a clean root is lowered from its world built whole too,
	/// which the module's configuration step compares it with once its records are made.
	/// A clean root reads each row `prelaidRows`, the module's pass of rows, laid out (`TypeKeyBody.modulePassOfRows(_:)`).
	///
	/// A root made before its names whose world takes no rows has `names` `nil`, and is lowered with none as one call of its
	/// own type's home, reading `ownHomeCallWorld` and no top graph, or else its tree is built; only the oracle names it and
	/// asks its clean world, as no work of generation's, once this lowering has returned
	/// (`oracleOfLoweringWithoutNames(_:of:nameRoot:cleanWorld:prelaidRows:context:oracle:)`), so that no lowering nests in
	/// another's frame. `cleanWorld` is asked only of a named root.
	///
	/// Never inlined: the task-local scopes it sets stay in a synchronous frame of their own (Swift 6.2 frees a synchronous
	/// scope inlined into an async caller out of order).
	@inline(never)
	static func lowering(of root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames?, cleanWorld cleanWorldOfRoot: () -> MockWorldsSharing.CleanWorld?, ownHomeCallWorld: MockWorldsSharing.OwnHomeCallWorld?, prelaidRows: PrelaidRows?, context: ScopeGenerator.MockContext, oracle: CleanLoweringOracle?) throws -> UnbuiltMockRootLowering {
		guard context.typeBodies == nil else {
			// Written from the bodies of the module's types, which read no name of the root's world.
			let lowered = try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: nil, context: context)
			return UnbuiltMockRootLowering(result: lowered?.result, path: .worldBuiltWhole, oracleDifference: nil)
		}
		guard let names else {
			// Where the pass of rows spells no home the root may call, `clean` is `nil`, and the caller names the root and
			// lowers it again as a named root (`DependencyTreeGenerator.generateMockCode`'s lowering of the roots left unbuilt).
			let clean = try ownHomeCallWorld.flatMap { try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: nil, context: context, ownHomeCallWorld: $0, prelaidRows: prelaidRows) }
			// The oracle's lowering of the root named is its caller's, once this returns.
			return UnbuiltMockRootLowering(result: clean?.result, path: clean == nil ? .worldBuiltWhole : .cleanWorld, oracleDifference: nil, cleanConfigurations: clean.map { .init(walk: $0.cleanConfigurationWalk, oraclesLowering: nil, codeWithoutHomes: nil) })
		}
		// The lowering of the world built whole, with the refusal of its records where they refuse it.
		let lowerWorldBuiltWhole: @Sendable () throws -> (result: MockLowering.Result?, refusal: NodeRecordRefusal?) = {
			var refusal: NodeRecordRefusal?
			let result = try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, refused: { refusal = $0 })?.result
			return (result, result == nil ? refusal : nil)
		}
		guard let cleanWorld = cleanWorldOfRoot() else {
			let lowered = try lowerWorldBuiltWhole()
			return UnbuiltMockRootLowering(result: lowered.result, path: .worldBuiltWhole, refusal: lowered.refusal, oracleDifference: nil)
		}
		let clean = try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidRows)
		// The oracle's world built whole is no work of generation's (`GenerationWork.Step.buildingTypeFactsGraphs`).
		let oraclesWorldBuiltWhole = try oracle.map { oracle in
			try GenerationWork.$observer.withValue(nil) {
				try MockWorldsRowsObservation.$recordsWorldBuiltWhole.withValue(oracle.recordsWorldBuiltWhole) { try lowerWorldBuiltWhole() }
			}
		}
		let oraclesLowering: MockLowering.Result?? = oraclesWorldBuiltWhole.map(\.result)
		guard let clean else {
			// A root whose clean records refuse it is laid out from its world built whole, which the oracle built already.
			let lowered = try oraclesWorldBuiltWhole ?? lowerWorldBuiltWhole()
			return UnbuiltMockRootLowering(result: lowered.result, path: .worldBuiltWholeAfterCleanWorldRefused, refusal: lowered.refusal, oracleDifference: nil)
		}
		// A lowering that calls homes differs from the world built whole by those calls, so the oracle compares the world
		// built whole with the clean lowering that calls none.
		let codeWithoutHomes: String?? = if oraclesLowering != nil, var prelaidWithoutHomes = prelaidRows, prelaidWithoutHomes.homes != nil {
			try {
				// A root whose world takes no rows is laid out without homes from the rows of every world.
				if cleanWorld.isLeftOutOfRows, let everyWorldLaidOut = oracle?.everyWorldLaidOut {
					return try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: everyWorldLaidOut.sharing.cleanWorld(ofMockedType: instantiable.concreteInstantiable), prelaidRows: everyWorldLaidOut.prelaidRows).map(\.result.code)
				}
				prelaidWithoutHomes.homes = nil
				return try ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidWithoutHomes).map(\.result.code)
			}()
		} else {
			nil
		}
		return UnbuiltMockRootLowering(result: clean.result, path: .cleanWorld, oracleDifference: nil, cleanConfigurations: .init(walk: clean.cleanConfigurationWalk, oraclesLowering: oraclesLowering, codeWithoutHomes: codeWithoutHomes))
	}

	/// The oracle of a root lowered with no names (`lowering(of:of:names:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`),
	/// whose lowering's `cleanConfigurations` it completes: it names the root (`nameRoot`) and lowers it named, no work of
	/// generation's, and hands on that lowering's world built whole, which the module's configuration step compares the
	/// lowering with no names with. The caller runs it once the lowering with no names has returned, so that the named
	/// lowering never nests in another's frame: a lowering's frame is on the deepest chain of a mock root's
	/// (`async-frame-ceilings.txt`). Never inlined, for the task-local scopes it sets, as `lowering`.
	@inline(never)
	static func oracleOfLoweringWithoutNames(_ cleanConfigurations: UnbuiltMockRootLowering.CleanConfigurations, of instantiable: Instantiable, nameRoot: () -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)?, cleanWorld: () -> MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows?, context: ScopeGenerator.MockContext, oracle: CleanLoweringOracle) throws -> UnbuiltMockRootLowering.CleanConfigurations {
		let oracles = try MockWorldsSharedGraph.$standsInForTests.withValue(true) {
			try GenerationWork.$observer.withValue(nil) { nameRoot() }.flatMap { try Self.lowering(of: $0.root, of: instantiable, names: $0.names, cleanWorld: cleanWorld, ownHomeCallWorld: nil, prelaidRows: prelaidRows, context: context, oracle: oracle).cleanConfigurations }
		}
		return .init(walk: cleanConfigurations.walk, oraclesLowering: oracles?.oraclesLowering, codeWithoutHomes: oracles?.codeWithoutHomes)
	}

	/// The module's configuration step for the roots left unbuilt, once every one is lowered: `lowerings`, the lowering of
	/// the root of each of `mockedTypes`, with each root laid out from its clean world settled, and that root's surface
	/// over `configurations`, the module's one set of configuration records, by mocked type. Serially, in mocked type order,
	/// each such root's walk takes the entries of its frontier positions (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`),
	/// made where none is yet, so no entry is made twice in the module: every entry is made, since a row's configuration
	/// reads only built places (`MockWorldsConfigurationRecords.childFieldSources(ofRow:with:in:)`). Where the oracle ran, each root's code and its surface expanded whole, as the tree
	/// lists its records, are compared with its world built whole's, and a difference is reported to the test that
	/// observes node records.
	static func settlingCleanConfigurations(
		of lowerings: [UnbuiltMockRootLowering],
		mockedTypes: [TypeDescription],
		configurations: inout MockWorldsConfigurationRecords,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
	) -> (lowerings: [UnbuiltMockRootLowering], surfaces: [TypeDescription: MockWorldConfigurationSurface]) {
		var settled = lowerings
		var surfaces = [TypeDescription: MockWorldConfigurationSurface]()
		for index in lowerings.indices.sorted(by: { mockedTypes[$0] < mockedTypes[$1] }) {
			guard let cleanConfigurations = lowerings[index].cleanConfigurations, let result = lowerings[index].result else { continue }
			settled[index].cleanConfigurations = nil
			var configurationsExpandedWhole = result.configurations
			if let walk = cleanConfigurations.walk {
				let surface = configurations.surface(of: walk, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters)
				surfaces[mockedTypes[index]] = surface
				if cleanConfigurations.oraclesLowering != nil {
					var expandedOnThisPath = [Bool](repeating: false, count: configurations.entries.count)
					configurationsExpandedWhole = configurations.records(expanding: surface.items, expanded: &expandedOnThisPath, skipsExpanded: false)
				}
			}
			guard let oraclesLowering = cleanConfigurations.oraclesLowering else { continue }
			let mockedType = mockedTypes[index].asSource
			// The code without homes, where the root calls any; `nil` where the root is refused without them.
			let comparedCode: String? = MockWorldsOracleMutation.current == .dropsCleanLoweringsCode ? nil : cleanConfigurations.codeWithoutHomes ?? result.code
			let difference = comparedCode.map { Self.difference(ofCleanLowering: MockLowering.Result(code: $0, configurations: configurationsExpandedWhole), from: oraclesLowering, of: mockedType) } ?? "\(mockedType): its clean world lays out with homes but not without them"
			settled[index].oracleDifference = difference
			if let difference {
				var report = NodeRecordsReport(root: mockedType, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: [difference], recordCount: 0, treeForcers: [])
				report.isMockRoot = true
				NodeRecordsObservation.observer?(report)
			}
		}
		return (settled, surfaces)
	}

	/// How `clean`, the lowering of a root's clean world, differs from `whole`, the lowering of its world built whole, or
	/// `nil` where they are equal (code and configuration records), starting with `mockedType`.
	private static func difference(ofCleanLowering clean: MockLowering.Result, from whole: MockLowering.Result?, of mockedType: String) -> String? {
		guard let whole else { return "\(mockedType): laid out from its clean world, but its world built whole is refused" }
		// Code and configuration records only: what the module declares once of the places entered is read from the root's
		// lowering, never from the oracle's.
		return clean.code == whole.code && clean.configurations == whole.configurations ? nil : "\(mockedType): its clean world lays out otherwise than its world built whole, \(clean.configurations == whole.configurations ? "configurations alike" : "configurations apart"):\n\(clean.code)\nagainst\n\(whole.code)"
	}
}

extension MockLowering {
	/// Whether `mock()` of `instantiable` takes a parameter of the declaration's: a forwarded property or a default-valued
	/// argument; or the type has no dependency and no default-valued argument, so its mock is one call of its
	/// construction, never of a home. Read by a root's candidacy to take no rows (`MockWorldsCandidacy`).
	static func mockTakesParameterOfDeclaration(_ instantiable: Instantiable) -> Bool {
		(instantiable.dependencies.isEmpty && (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false)
			|| instantiable.dependencies.contains(where: { $0.source == .forwarded })
			|| !ScopeGenerator.defaultValuedMockParameterArguments(of: instantiable).isEmpty
	}
}
