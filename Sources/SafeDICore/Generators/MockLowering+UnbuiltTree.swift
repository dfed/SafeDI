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
	let namedFrom: NamingGraph?
	/// The names of the root's tree and the inputs of its parameters, both read from its world.
	let treeNames: ScopeGenerator.TreeNames
	let inputs: MockRootParameterInputs
	/// The children the root's level builds, in build order, read off the world (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:at:declaring:)`).
	let childrenInBuildOrder: [Property]
	/// The parameters of `mock()` other than its overrides, lowered from the world's names and inputs.
	let signature: MockLowering.RootSignature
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
	/// Whether the root's tree's names were read (`named(_:worldRoot:spelledAs:from:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:declarationVisits:nameListReader:)`).
	/// `false` for a root that may be one call of its own type's home, made before any name is read
	/// (`beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`): its
	/// tree's names are none, and its signature takes nothing beside its overrides, until its world is laid out and it is
	/// named.
	var isNamed: Bool {
		namedFrom != nil
	}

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

	/// The world of the mock root whose world's root is `worldRoot`, built whole: the one place a mock root left unbuilt
	/// builds it, for its names where its world is not decided clean, for its lowering where its clean records refuse it,
	/// and for the oracles that compare a clean root with its world built whole.
	/// Its records' facts are read from, and made into, `recordFacts`: the driver's store for the module's mock graphs, or
	/// one that reads it frozen (`TypeFactsRecordFacts.ByRecord`).
	static func worldBuiltWhole(of worldRoot: ConstructionScope, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		TypeFactsGraph(root: worldRoot, forMockGeneration: true, recordFacts: &recordFacts)
	}

	/// The root's world built whole: the one it was named from, or else built now (`worldBuiltWhole(of:recordFacts:)`),
	/// reading the facts the module's mock graphs made of its records from `moduleRecordFacts`.
	func worldBuiltWhole(reading moduleRecordFacts: TypeFactsRecordFacts.ByRecord.Frozen) -> TypeFactsGraph {
		switch namedFrom {
		case let .worldBuiltWhole(world):
			return world
		case .topGraph, nil:
			// Counted as the naming's is (`namedFromWorld`), so a root named from its top graph, or not named, that is then
			// lowered from its world built whole shows as a world built.
			let world = Self.worldBuiltWhole(of: worldRoot.scope, reading: moduleRecordFacts)
			GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
			return world
		}
	}

	/// The root's world built whole, as `worldBuiltWhole(reading:)` gives it, in the driver's serial phase: a world built
	/// now makes the facts of its records in `recordFacts`, the module's store.
	func worldBuiltWhole(recordFacts: inout TypeFactsRecordFacts.ByRecord) -> TypeFactsGraph {
		switch namedFrom {
		case let .worldBuiltWhole(world):
			return world
		case .topGraph, nil:
			let world = Self.worldBuiltWhole(of: worldRoot.scope, recordFacts: &recordFacts)
			GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
			return world
		}
	}

	/// The world of the mock root whose world's root is `worldRoot`, built whole, outside the driver's serial phase: its
	/// records' facts are read from `moduleRecordFacts`, and those it lacks made for this world alone.
	static func worldBuiltWhole(of worldRoot: ConstructionScope, reading moduleRecordFacts: TypeFactsRecordFacts.ByRecord.Frozen) -> TypeFactsGraph {
		var recordFacts = TypeFactsRecordFacts.ByRecord(reading: moduleRecordFacts)
		return worldBuiltWhole(of: worldRoot, recordFacts: &recordFacts)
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
	}

	/// The checks of `promoted`'s tree under which its root can be left unbuilt, or `nil` where a check keeps its tree
	/// (`Refusal.treeCheck`): its scopes' checks, answered from `worldAnswers` where its world answers them, with the calls
	/// that fill builders left to the world it is named from where it asks its world for its fills and is no public mock,
	/// whose calls keep its tree as the seam's walk lays them out. `worldAnswers` is `nil` for a root that asks its world for
	/// its fills, which reads no other answer of it.
	static func treeChecksLeavingTreeUnbuilt(_ promoted: DependencyTreeGenerator.PromotedMockRoot, worldAnswers: MockRootWorldAnswers?) -> MockRootTreeChecks? {
		let answeredChecks = worldAnswers.map { promoted.scopeTreeChecks.answering(fromWorld: $0) } ?? promoted.scopeTreeChecks
		let treeChecks = answeredChecks.asksWorldForFills && promoted.instantiable.generateMock != .public ? answeredChecks.leavingFilledCallsToWorld() : answeredChecks
		guard treeChecks.needingTree.isEmpty, !treeChecks.callsThatNeedTree else { return nil }
		return treeChecks
	}

	/// Whether a root reads its world's join while the roots are named, the one decision of the mock driver's batch that
	/// makes those worlds' top graphs before any root is named
	/// (`DependencyTreeGenerator.generateMockCode`) and of the reads themselves
	/// (`leavingTreeUnbuilt(_:worldAnswers:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:)`,
	/// and a root that keeps its tree): `treeChecks` are its checks where it can be left unbuilt
	/// (`treeChecksLeavingTreeUnbuilt(_:worldAnswers:)`), `nil` where it keeps its tree. Where some world holds an erased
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

	/// Whether a mock root is left unbuilt (`leavingTreeUnbuilt(_:worldAnswers:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:)`).
	enum Outcome {
		case leftUnbuilt(UnbuiltMockRoot)
		case keepsTree(Refusal)
	}

	/// The mock root `promoted` holds, left unbuilt, or why it keeps its tree. `worldAnswers` are the world's
	/// answers to the tree's checks (`DependencyTreeGenerator.worldAnswers(of:boundProperties:instancesReadThroughWrapperParameters:fold:)`).
	/// `declaredTypeNames` are the names of the types the module sees, through which the tree's build compares an erased
	/// instantiator's first generic argument with the forwarded properties of the type it builds. `foreignPublicMockTypes` are
	/// the types whose public mocks other modules declare that this module sees, which the world may build inline.
	/// A public mock left unbuilt reads its plan and findings from its world
	/// (`DependencyTreeGenerator.publicMockOfWorld(of:unbuilt:mockDefaults:publicMockContext:)`); one whose tree holds a call, or a
	/// hole, keeps its tree as an internal mock does (`MockRootTreeChecks.holdsCall`, `MockTreeNamesFromWorld`).
	static func leavingTreeUnbuilt(_ promoted: DependencyTreeGenerator.PromotedMockRoot, worldAnswers: MockRootWorldAnswers?, filledCalls: (answeredByCall: [PublicMockCallKey: Bool], callerModule: ModuleIdentity, compilesGeneratedMocks: Bool), flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, graphs: inout MockWorldsGraph?, topGraphNaming: inout MockWorldsTopGraphNaming?, worldsBuiltWhole: inout Int, recordFacts: inout TypeFactsRecordFacts.ByRecord, isolation _: isolated (any Actor)? = #isolation) async -> Outcome {
		let instantiable = promoted.instantiable
		let isPublicMock = instantiable.generateMock == .public
		// The calls that fill builders are left to the world the root is named from, which answers whether they need the
		// tree once it is built (`namedFromWorld`), so the root's world is built once for both.
		guard let treeChecks = treeChecksLeavingTreeUnbuilt(promoted, worldAnswers: worldAnswers) else { return .keepsTree(.treeCheck) }
		// The join is read as the batch before the naming decided, which made its top graph.
		let join = readsJoinWhileNamed(treeChecks: treeChecks, scansForErasedInstantiators: scansForErasedInstantiators, namesFromTopGraphs: topGraphNaming != nil) ? await graphs?.makingJoin(ofMockedType: instantiable.concreteInstantiable) : nil
		// A root whose world the pre-pass can decide clean before it is named is named from its top graph, with no world
		// built whole. One whose calls that fill builders were left to its world is, where its world's join answers for them
		// (`MockWorldsTopGraphNaming.namedAnsweringFilledCalls(_:join:answeredByCall:flatParameterMockDefaults:foreignPublicMockTypes:graphs:)`);
		// any other root that holds a call, which the top graphs' naming was not shown to name, has its world built whole.
		// A root named so reads its world's top graph, which is made where no reader made it before, the root's world being laid
		// out; the join of a root named from its world is read, and its top graph made, only where some world holds an
		// erased instantiator that forwards other properties.
		if treeChecks.asksWorldForFills {
			if let join, let outcome = await topGraphNaming?.namedAnsweringFilledCalls(promoted, join: join, answeredByCall: filledCalls.answeredByCall, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes, graphs: &graphs) {
				return outcome
			}
		} else if !isPublicMock, !treeChecks.holdsCall, let outcome = await topGraphNaming?.named(promoted, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes, graphs: &graphs) {
			return outcome
		}
		return namedFromWorld(promoted, flatParameterMockDefaults: flatParameterMockDefaults, declaredTypeNames: declaredTypeNames, scansForErasedInstantiators: scansForErasedInstantiators, foreignPublicMockTypes: foreignPublicMockTypes, join: scansForErasedInstantiators ? join : nil, answersPublicMockRoot: isPublicMock, filledCalls: treeChecks.asksWorldForFills ? filledCalls : nil, worldsBuiltWhole: &worldsBuiltWhole, recordFacts: &recordFacts)
	}

	/// The mock root `promoted` holds, named from its world alone, or why its world cannot name it: every reason a root
	/// keeps its tree but a public mock, a call of another module's public mock in the module, and a check of its tree
	/// (`leavingTreeUnbuilt(_:worldAnswers:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:graphs:topGraphNaming:worldsBuiltWhole:recordFacts:)`, whose
	/// `foreignPublicMockTypes` it takes for the types the world builds inline). The mock worlds' pre-pass names a
	/// root that keeps its tree with it (`DependencyTreeGenerator.mockWorldsSharing(graphs:unbuiltMockRoots:treeMockRootsNamedFromWorld:treeRootRefusals:promotedReceivedByType:flatParameterMockDefaults:cycleEdges:sendableConfigurationTypeNames:actorScan:sendableConfigurations:)`),
	/// since those reasons are the tree's own, not the world's names': the world names a public mock or a root that
	/// calls one no more than it does unbuilt (`MockTreeNamesFromWorld.Refusal`).
	/// `scansForErasedInstantiators` is `false` where the mock worlds' columns found no such erased instantiator in any
	/// world (`MockWorldsGraph.holdsErasedInstantiatorForwardingOtherProperties`); where it is `true`, the root's own world
	/// answers, from `join`, its world's join with the columns, where the module built them, and else from its world built
	/// whole. `worldsBuiltWhole` counts the world this builds whole.
	static func namedFromWorld(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, join: MockWorldJoin?, answersPublicMockRoot: Bool = false, filledCalls: (answeredByCall: [PublicMockCallKey: Bool], callerModule: ModuleIdentity, compilesGeneratedMocks: Bool)? = nil, worldsBuiltWhole: inout Int, recordFacts: inout TypeFactsRecordFacts.ByRecord) -> Outcome {
		let world = worldBuiltWhole(of: promoted.worldRoot, recordFacts: &recordFacts)
		worldsBuiltWhole += 1
		GenerationWork.record(world.declarationCount, by: .buildingMockRootWorld)
		// A root whose calls that fill builders were left to its world (`MockRootTreeChecks.leavingFilledCallsToWorld()`)
		// keeps its tree where the world finds they need it: `filledCalls` is `nil` for every other root.
		if let filledCalls {
			GenerationWork.record(1, by: .askingMockRootWorld)
			guard world.filledCallsNeedNoTree(answeredByCall: filledCalls.answeredByCall, callerModule: filledCalls.callerModule, compilesGeneratedMocks: filledCalls.compilesGeneratedMocks) else { return .keepsTree(.treeCheck) }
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
		) else { return .keepsTree(.treeNames) }
		// A builder `mock()` takes for the places its calls fill that it binds apart from its label is bound before its
		// nodes, which the walk writes (`ScopeGenerator.filledCallBuilders(of:context:seamMockBuilders:optionalBuilderNames:)`).
		guard named.signature.seamMockBuilders.allSatisfy({ $0.internalName == $0.label }) else { return .keepsTree(.treeNames) }
		// The tree's build reports an erased instantiator whose first generic argument is not the forwarded properties of the
		// type it builds, so a root whose world holds one keeps its tree to report it. The world's places are the tree's,
		// each checked as the tree checks a child it builds, through no other module's names
		// (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`); a hole's fill, which the tree checks through
		// its hole's modules, is no place of a mock root's world.
		guard !scansForErasedInstantiators || !(join?.holdsErasedInstantiatorForwardingOtherProperties ?? MockWorldsSharedColumns.holdsErasedInstantiatorForwardingOtherProperties(inWorld: world, declaredTypeNames: declaredTypeNames)) else {
			return .keepsTree(.erasedInstantiator)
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
	) -> UnbuiltMockRoot? {
		let world = graph.graph
		GenerationWork.record(1, by: .namingMockRoots)
		guard case let .names(names) = MockTreeNamesFromWorld.treeNames(of: instantiable, world: world, declarationVisits: &declarationVisits, nameListReader: &nameListReader, answersPublicMockRoot: answersPublicMockRoot) else { return nil }
		let rootInputs = MockTreeNamesFromWorld.rootInputs(ofWorld: world, spelledAs: allReceived)
		return UnbuiltMockRoot(
			worldRoot: worldRoot,
			namedFrom: graph,
			treeNames: names,
			inputs: rootInputs.inputs,
			childrenInBuildOrder: rootInputs.childrenInBuildOrder,
			signature: ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: flatParameterMockDefaults, tree: names, inputs: rootInputs.inputs),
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
			names: ScopeGenerator.MockTreeNames(rootProperties: [], mockedTypeUncoveredDependencies: [], uncoveredDependencies: [], namesDeclaredInBuilderFunctions: [], builderFunctionNames: []),
			mockedTypeUncoveredProperties: [],
		)
		return UnbuiltMockRoot(
			worldRoot: worldRoot,
			namedFrom: nil,
			treeNames: noTreeNames,
			inputs: rootInputs.inputs,
			childrenInBuildOrder: rootInputs.childrenInBuildOrder,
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

/// The naming of the mock roots left unbuilt whose worlds the mock worlds' pre-pass can decide clean before any root is
/// named, from each world's top graph, where the module shares its mock worlds (`MockWorldsGraph`). A root is
/// such a root where its world's own graph holds no hole and no cycle through its root
/// (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`), whether or not the table shares its calls into the shared graph,
/// which only the layout's rounds tell; every other root is named from its world built whole
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`).
/// Its refusals are decided before any facts are built for the root: a public mock and a check of its tree from its
/// promotion, an erased instantiator from one pass over the graphs, which, where it finds one, names every root from its
/// world built whole (`init(graphs:scansForErasedInstantiators:)` is `nil`), and its tree's names from its top graph,
/// each frontier answering for its shared subtree (`TypeFactsGraph.FrontierRows.TreeNames`). Where the mocks call their
/// types' homes, a root the facts say may be one call of its own type's home (`MockWorldsCandidacies`) and whose reach
/// in the rows graph refuses nothing (`MockTreeNamesFromWorld.reachesBeforeNames(of:world:from:)`) is not named here,
/// and its world's top graph is not read: it is made before names from its type's declaration in the rows graph
/// (`UnbuiltMockRoot.beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
/// and named only where its world is laid out (`MockWorldsSharing`).
/// It holds the candidacies, the rows graph's union facts once a root asks them, and the module's one reader
/// of the names beneath the frontiers, for as long as `generateMockCode` names its roots.
struct MockWorldsTopGraphNaming {
	/// `nil` where the module shares no mock worlds, or where `scansForErasedInstantiators` says some world holds an erased
	/// instantiator whose first generic argument is not the forwarded properties of the type it builds.
	/// `candidacies` are the module's (`MockWorldsCandidacies`), `nil` where the mocks call no home.
	init?(graphs: MockWorldsGraph?, candidacies: MockWorldsCandidacies?, scansForErasedInstantiators: Bool) {
		guard let graphs, !scansForErasedInstantiators else { return nil }
		self.candidacies = candidacies
		nameListReader = MockWorldsTreeNameListReader(lists: graphs.shared.treeNameLists, labelsDeclaredInFillsByCall: graphs.labelsDeclaredInFillsByCall, callParts: graphs.callParts)
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in graphs.worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
	}

	/// The mock root `promoted` holds, named from its world's top graph, or why it keeps its tree; `nil` where its world is
	/// not one the pre-pass can decide clean before it is named, which its world built whole names.
	/// `foreignPublicMockTypes` are the types whose public mocks other modules declare that this module sees: those its
	/// world builds inline are read from the types built beneath its top graph's root, a frontier's from its shared subtree.
	/// `graphs` are the module's, whose top graph of the root's world is made where the root is named from it, which the round
	/// that lays the world out takes; a candidate made before names makes none.
	mutating func named(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], foreignPublicMockTypes: Set<TypeDescription>, graphs: inout MockWorldsGraph?, isolation _: isolated (any Actor)? = #isolation) async -> UnbuiltMockRoot.Outcome? {
		guard let index = indexByMockedType[promoted.instantiable.concreteInstantiable], graphs != nil else { return nil }
		let worldRoot = MockWorldRoot(scope: promoted.worldRoot, receivesPassedNil: promoted.receivesPassedNil)
		// A candidate is decided and made from its type's declaration in the rows graph, and named only once its world is
		// laid out: its world's top graph is not read.
		let candidacy = candidacies?.beforeNames(of: promoted)
		if candidacy == .candidate, case let .declaration(declaration, in: rows, treeNames: _)? = candidacies?.rowsDeclaration(of: promoted), MockTreeNamesFromWorld.reachesBeforeNames(of: promoted.instantiable, world: rows, from: declaration) {
			let foreignPublicMockTypesBuiltInline: Set<TypeDescription>
			if foreignPublicMockTypes.isEmpty {
				foreignPublicMockTypesBuiltInline = []
			} else {
				let unionFacts = rowsUnionFacts ?? rows.unionFacts()
				rowsUnionFacts = unionFacts
				foreignPublicMockTypesBuiltInline = Set(unionFacts.typesBeneath.columns(inRow: Int(declaration)).compactMap { type in
					foreignPublicMockTypes.contains(rows.typeTable[Int(type)]) ? rows.typeTable[Int(type)] : nil
				})
			}
			return .leftUnbuilt(UnbuiltMockRoot.beforeNames(promoted.instantiable, worldRoot: worldRoot, rows: rows, declaration: declaration, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypesBuiltInline: foreignPublicMockTypesBuiltInline))
		}
		if case let .laidOut(reason)? = candidacy, reason.isWantOfFact {
			GenerationWork.record(1, by: .refusingMockWorldCandidatesForWantOfFact)
		}
		// Whether the table shares the world's calls is a fact of its seeds, which only the loop's rounds make: a root laid out
		// whose world's calls are built whole is named here, and its world takes no rows once a round adds it
		// (`MockWorldsRows`), so it is lowered from its world built whole with these names.
		guard let world = await graphs?.madeWorld(ofWorld: index), MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: world) == nil else { return nil }
		let topGraph = world.topGraph
		GenerationWork.record(1, by: .readingTopGraphsBeforeNames)
		let foreignPublicMockTypesBuiltInline: Set<TypeDescription> = foreignPublicMockTypes.isEmpty ? [] : Set(topGraph.unionFacts().typesBeneath.columns(inRow: 0).compactMap { type in
			foreignPublicMockTypes.contains(topGraph.typeTable[Int(type)]) ? topGraph.typeTable[Int(type)] : nil
		})
		let named = UnbuiltMockRoot.named(
			promoted.instantiable,
			worldRoot: worldRoot,
			spelledAs: promoted.allReceived,
			from: .topGraph(topGraph),
			flatParameterMockDefaults: flatParameterMockDefaults,
			foreignPublicMockTypesBuiltInline: foreignPublicMockTypesBuiltInline,
			declarationVisits: &treeNamesDeclarationVisits,
			nameListReader: &nameListReader,
		)
		// The reader holds only the reads of the root it last started.
		sharedDeclarationsRead += nameListReader?.sharedDeclarationsVisited ?? 0
		return named.map(UnbuiltMockRoot.Outcome.leftUnbuilt) ?? .keepsTree(.treeNames)
	}

	/// How many declarations the top graphs' tree names visited.
	private(set) var treeNamesDeclarationVisits = 0
	/// How many shared declarations the top graphs' tree names read beneath their frontiers, each once per root
	/// (`MockWorldsTreeNameListReader`): the subtree beneath a frontier is read again for every root that reaches it.
	private(set) var sharedDeclarationsRead = 0

	private let candidacies: MockWorldsCandidacies?
	/// The rows graph's union facts, folded once, where the first candidate's world builds a type another module's public
	/// mock is of.
	private var rowsUnionFacts: TypeFactsGraph.UnionFacts?
	private let indexByMockedType: [TypeDescription: Int]
	private var nameListReader: MockWorldsTreeNameListReader?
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
			passedUpBuilderNames: signature.passedUpBuilderNames,
			uncoveredParameterNames: Dictionary(
				signature.uncoveredRootParameters.filter { !$0.isSendableAutoclosure }.map { ($0.property, $0.label) },
				uniquingKeysWith: { first, _ in first },
			),
			edgesConfigurationsLeaveOut: cycleEdges,
			placeBuilderBindings: [:],
			wrapperBindingNames: signature.lazilyInstantiatedBindingNamesByLabelAndType,
			loopMembersBoundNowhere: loopMembersBoundNowhere,
			filledCallBuilders: signature.filledCallBuildersByFamily,
			receivesPassedNil: receivesPassedNil,
		)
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
		return (levelNames, outerDeclarations(around: receivesBoundAgain, outerDeclarations(of: signature)))
	}

	/// What the body of the mock of a root left unbuilt is declared inside, around the mocked type's own receives bound
	/// again: the parameters of `mock()`, each override of what its tree receives only if available that something
	/// fulfills, then each override of a dependency nothing fulfills, and after the receives bound again, the wrappers it
	/// makes of the instances it takes.
	static func outerDeclarations(of signature: RootSignature) -> (beforeReceivesBoundAgain: [Property], afterReceivesBoundAgain: [Property]) {
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		var before = signature.parameters.map { Property(label: $0.name, typeDescription: $0.property.typeDescription) }
		before += overridesBoundBeforeNodes.map { Property(label: $0.name, typeDescription: $0.typeDescription) }
		before += unavailableDependencyOverrides.map { Property(label: $0.name, typeDescription: $0.typeDescription) }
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
	static func lowerUnbuiltMockRoot(_ root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames?, context: MockContext, cleanWorld: MockWorldsSharing.CleanWorld? = nil, ownHomeCallWorld: MockWorldsSharing.OwnHomeCallWorld? = nil, prelaidRows: PrelaidRows? = nil) -> (result: MockLowering.Result, cleanConfigurationWalk: MockConfigurationWalk?)? {
		// A type with no dependencies and no default-valued parameter is one call of its construction (`lowerMockRoot(context:worldRoot:promotion:)`),
		// but for a public mock, whose tiers and guard its plan writes.
		if instantiable.generateMock != .public, instantiable.dependencies.isEmpty, (instantiable.mockInitializer ?? instantiable.initializer)?.arguments.contains(where: \.hasDefaultValue) == false {
			return (MockLowering.Result(code: mockWithoutTree(of: instantiable, context: context)), nil)
		}
		if instantiable.generateMock == .public, let publicMockContext = context.publicMockContext, let lowered = publicMockWithoutTree(ifBuildingNothingButTypeOf: instantiable, publicMockContext: publicMockContext, context: context) {
			return (lowered, nil)
		}
		let signature = root.signature
		let bodyIndent = "\(standardIndent)\(standardIndent)"
		// `mock()` binds what it takes before its nodes as the walk does, with no builder a call passes up: each override of
		// what its tree receives only if available that something fulfills, then the wrappers it makes of the instances it
		// takes and the mocked type's own receives bound again under their labels, which the one rule the walk reads gives
		// (`MockLowering.rootBindings(of:instantiable:signature:nodeProperties:bodyIndent:)`) from the names the world's
		// level binds.
		let overridesBoundBeforeNodes = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] == nil }
		let unavailableDependencyOverrides = signature.onlyIfAvailableOverrides.filter { signature.unavailableDependencyOverrideNames[$0.receivedProperty] != nil }
		let nodeProperties = MockLowering.nodeProperties(of: root.rootLevelNodes)
		let unavailableProperties = MockLowering.rootUnavailableProperties(of: instantiable, signature: signature, nodeProperties: nodeProperties, receivesPassedNil: root.worldRoot.receivesPassedNil)
		// A public mock's plan, from the names its level binds its children under, as the walk of a tree plans it
		// (`lowerMockRootWithTree(of:context:worldRoot:)`), and the names its records read of it. Its root is named from its
		// world built whole (`UnbuiltMockRoot.leavingTreeUnbuilt`), so no clean world lays it out.
		let publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? = if let publicMockContext = context.publicMockContext {
			publicMockRoot(of: instantiable, root: root, publicMockContext: publicMockContext, context: context)
		} else {
			nil
		}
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
		// A clean world's rows share nothing a cycle reaches, so its root enters none; the signature settles what the home
		// captures, which the row's facts leave to it.
		let ownHome: MockHomes.OneCall? = if homeWorld != nil, let homes = prelaidRows?.homes, let home = homes.homeByType[instantiable.concreteInstantiable], home.takesOnlyItsConfiguration, MockHomes.oneCallDeclarationFacts(of: instantiable, sendableConfigurationTypeNames: context.sendableConfigurationTypeNames, rootOnCycle: false) == nil, [.oneCall, .laidOut(.captureBoundByNode)].contains(homes.table.oneCallRowFacts(ofRow: home.row, mockAttributes: instantiable.mockAttributes)), unavailableProperties.isEmpty {
			MockOneCallObservation.observed(MockHomes.oneCall(of: home, signature: signature, overridesBoundBeforeNodes: overridesBoundBeforeNodes, rootNodeProperties: nodeProperties), root: instantiable.concreteInstantiable)
		} else {
			nil
		}
		let levelNames = names?.levelNames ?? MockLowering.rootLevelDeclarations(of: instantiable, signature: signature, rootLevelNodes: root.rootLevelNodes).names
		// No call of a root left unbuilt passes a builder up, and no builder `mock()` takes for the places its calls fill
		// is bound apart from its label (`UnbuiltMockRoot.leavingTreeUnbuilt`), so none binds one.
		let bindsOnlyNodesBesideNames = MockLowering.bindsOnlyNodesBesideNames(of: instantiable, signature: signature, callsBindNothing: true)
		let rootBindings = { (levelNames: MockLowering.RootLevelNames) in
			MockLowering.rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: bodyIndent)
		}
		let laidOut: MockLowering.RootStatements?
		if names == nil {
			// A root with no names is laid out only as one call of its own type's home, read with no world, or not at all.
			let bindings = rootBindings(levelNames)
			laidOut = if let ownHome, let homeWorld {
				MockLowering.ownHomeCallStatements(ownHome: ownHome, bindings: bindings, bindsOnlyNodes: MockLowering.bindsOnlyNodes(besideNames: bindsOnlyNodesBesideNames, bindings: bindings), homeWorld: homeWorld)
			} else {
				nil
			}
		} else {
			// A clean world's records are its top graph's with its rows, so no world is built whole for it; any other root's
			// are its world's built whole, the one it was named from where it was.
			var world = cleanWorld?.topGraph ?? root.worldBuiltWhole(reading: context.moduleRecordFacts)
			if let names {
				world.mockRootNames = names.names
			}
			world.publicMockCallParts = context.publicMockCallParts
			var outerDeclarations = MockLowering.outerDeclarations(of: signature)
			if let publicMockRoot {
				world.mockRootNames.publicMock = publicMockRoot.names
				// It takes each child it promotes as an optional parameter, which the child reads first
				// (`NodeRecords.publicMockPromotedAlternative(named:of:)`).
				outerDeclarations.beforeReceivesBoundAgain += publicMockRoot.names.promotedProperties.sorted().map { property in
					Property(label: publicMockRoot.names.promotedParameterNames[property] ?? property.label, typeDescription: .optional(property.typeDescription))
				}
			}
			laidOut = nodeRecordsMockStatements(
				of: instantiable,
				world: world,
				levelNames: levelNames,
				bindsOnlyNodesBesideNames: bindsOnlyNodesBesideNames,
				rootBindings: rootBindings,
				sendableConfigurationTypeNames: context.sendableConfigurationTypeNames,
				outerDeclarations: outerDeclarations,
				handWrittenMockDefaultParameters: context.handWrittenMockDefaultParameters,
				reportsRefusal: false,
				cleanWorld: cleanWorld,
				prelaidRows: cleanWorld == nil ? nil : prelaidRows,
				ownHome: ownHome,
				declaresEnteredPlacesInModule: true,
			)
		}
		guard let layout = laidOut else { return nil }
		var bindingLines = overridesBoundBeforeNodes.map { override in
			"\(bodyIndent)let \(override.name): \(override.typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.name)"
		}
		bindingLines += unavailableDependencyOverrides.map { override in
			"\(bodyIndent)let \(override.name): \(override.typeDescription.asSource) = \(ReservedName.mockOverridesParameterName).\(override.name)"
		}
		bindingLines += signature.lazilyInstantiatedBindingLines(indent: bodyIndent)
		bindingLines += layout.bindings.receiverBindingLines
		var homeClaims = layout.homeClaims
		homeClaims?.prefix = MockHomeClaims.itemCount(of: bindingLines)
		if !layout.statements.isEmpty {
			bindingLines.append(layout.statements)
		}
		// The mocked type is passed the instance of each lazy wrapper at the root's level it reads by value, as the walk passes
		// the instances its root's generators declare (`rootInstancesReadByValue(of:among:)`).
		let instancesReadByValue = MockLowering.rootInstancesReadByValue(of: instantiable, among: Set(root.rootLevelNodes.compactMap { node -> Property? in
			switch node {
			case let .property(property, _): property.asLazilyInstantiatedInstanceProperty
			case let .alias(property): property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			case .other: nil
			}
		}))
		if let publicMockRoot {
			// A public mock's tiers, overrides and guard, as the walk of a tree writes them (`MockLowering+PublicMocks.swift`).
			let lowered = publicMock(of: instantiable, plan: publicMockRoot.plan, publicMockContext: publicMockRoot.context, signature: signature, surface: layout.surface, bindingLines: bindingLines, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context)
			return (MockLowering.Result(code: lowered.code, configurations: lowered.configurations, calledHomeRows: layout.calledHomeRows, homeClaims: homeClaims), nil)
		}
		return (
			MockLowering.Result(
				code: mockWithTree(of: instantiable, signature: signature, surface: layout.surface, bindingLines: bindingLines, builders: builders, rootRenames: layout.bindings.renames, unavailableProperties: unavailableProperties, instancesReadByValue: instancesReadByValue, context: context, returnsFromBindingLines: layout.callsOwnHome),
				configurations: layout.surface.configurations,
				calledHomeRows: layout.calledHomeRows,
				homeClaims: homeClaims,
				moduleEnteredPlacesUse: layout.moduleEnteredPlacesUse,
			),
			layout.surface.cleanConfigurationWalk,
		)
	}

	/// The plan of the public mock of `instantiable`, a root left unbuilt as `root`, and the names its records read of it
	/// (`PublicMockRootNames`), or `nil` for a root that is no public mock. Its world holds no hole and no call
	/// (`MockTreeNamesFromWorld`), so the plan takes no builder and fills no family; its children are its level's nodes,
	/// bound under the names its level binds them by, as the walk binds a tree's children.
	private static func publicMockRoot(of instantiable: Instantiable, root: UnbuiltMockRoot, publicMockContext: PublicMockContext, context: MockContext) -> (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? {
		guard instantiable.generateMock == .public else { return nil }
		let signature = root.signature
		var builtProperties = [Property?]()
		for node in root.rootLevelNodes {
			if case let .property(property, isUnavailableDependency: false) = node {
				builtProperties.append(property)
			} else {
				builtProperties.append(nil)
			}
		}
		let promotedProperties = Set(publicMockPromotedProperties(of: instantiable, amongRootLevelProperties: builtProperties.compactMap(\.self)))
		let rootBindingNames = MockLowering.levelBindingNames(of: root.rootLevelNodes, besideParametersKeepingTheirLabels: MockLowering.RootLevelNamesTaken(of: signature).parametersKeepingTheirLabels)
		let plan = publicMockPlan(
			of: instantiable,
			signature: signature,
			promotedNodes: zip(builtProperties, rootBindingNames).compactMap { property, bindingName in
				guard let property, let bindingName, promotedProperties.contains(property) else { return nil }
				return (property: property, name: bindingName)
			},
			builders: nil,
			receiverModulesByLabel: receiverModules(ofTypesBuiltFrom: MockTreeNamesFromWorld.builtInstantiables(ofWorld: root.worldBuiltWhole(reading: context.moduleRecordFacts)), context: publicMockContext),
			filledFamilies: nil,
			hasOverrides: builtProperties.contains { $0 != nil },
			context: context,
			publicMockContext: publicMockContext,
		)
		return (
			plan,
			publicMockContext,
			PublicMockRootNames(configurationTypeNameByType: publicMockContext.configurationTypeNameByType, promotedProperties: promotedProperties, promotedParameterNames: plan.promotedParameterNames),
		)
	}
}

/// What a test observes of the mock roots `generateMockCode` builds no generator tree for (`UnbuiltMockRoot`).
public enum MockRootTreeSkipObservation {
	/// Whether a mock root that node records may lay out with no tree is left unbuilt, where node records lay mock roots
	/// out (`NodeRecordsObservation.laysOutMockRoots`). On unless a test turns it off, to compare a root's code with and
	/// without its tree.
	@TaskLocal public static var leavesTreesUnbuilt = true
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

/// The oracle of a clean lowering (`DependencyTreeGenerator.lowering(of:of:names:nameRoot:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`), where a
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

/// How a mock root left unbuilt was lowered (`DependencyTreeGenerator.lowering(of:of:names:nameRoot:cleanWorld:ownHomeCallWorld:prelaidRows:context:oracle:)`).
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
		/// Lays the root out from its world built whole, for a root whose entries the module's configuration step refuses
		/// and that the oracle did not lower already. It holds the root, its names and the mock context, which the module
		/// holds until that step anyway, and dies with these configurations once the step settles the root.
		let lowerWorldBuiltWhole: @Sendable () -> MockLowering.Result?
	}

	/// The root's code, or `nil` where its records refuse it and its tree is built. A root laid out from its clean world
	/// holds no configuration record until the module's configuration step.
	let result: MockLowering.Result?
	let path: Path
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
	/// own type's home, reading `ownHomeCallWorld` and no top graph, or else its tree is built; only the oracle names it
	/// (`nameRoot`) and asks its clean world, as no work of generation's. `cleanWorld` is asked only of a named root, or by
	/// the oracle.
	static func lowering(of root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames?, nameRoot: () -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)?, cleanWorld cleanWorldOfRoot: () -> MockWorldsSharing.CleanWorld?, ownHomeCallWorld: MockWorldsSharing.OwnHomeCallWorld?, prelaidRows: PrelaidRows?, context: ScopeGenerator.MockContext, oracle: CleanLoweringOracle?) -> UnbuiltMockRootLowering {
		guard let names else {
			// Where its world's records refuse it, its tree is built, as for every root whose records refuse it.
			guard let clean = ownHomeCallWorld.flatMap({ ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: nil, context: context, ownHomeCallWorld: $0, prelaidRows: prelaidRows) }) else {
				return UnbuiltMockRootLowering(result: nil, path: .worldBuiltWhole, oracleDifference: nil)
			}
			// The oracle lowers the root named, no work of generation's, and hands on its world built whole, which the module's
			// configuration step compares the lowering with no names with.
			let oracles = oracle.flatMap { _ in
				MockWorldsSharedGraph.$standsInForTests.withValue(true) {
					GenerationWork.$observer.withValue(nil) { nameRoot() }.flatMap { Self.lowering(of: $0.root, of: instantiable, names: $0.names, nameRoot: nameRoot, cleanWorld: cleanWorldOfRoot, ownHomeCallWorld: nil, prelaidRows: prelaidRows, context: context, oracle: oracle).cleanConfigurations }
				}
			}
			return UnbuiltMockRootLowering(result: clean.result, path: .cleanWorld, oracleDifference: nil, cleanConfigurations: .init(walk: clean.cleanConfigurationWalk, oraclesLowering: oracles?.oraclesLowering, codeWithoutHomes: oracles?.codeWithoutHomes, lowerWorldBuiltWhole: { nil }))
		}
		let lowerWorldBuiltWhole: @Sendable () -> MockLowering.Result? = {
			ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context)?.result
		}
		guard let cleanWorld = cleanWorldOfRoot() else {
			return UnbuiltMockRootLowering(result: lowerWorldBuiltWhole(), path: .worldBuiltWhole, oracleDifference: nil)
		}
		let clean = ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidRows)
		// The oracle's world built whole is no work of generation's (`GenerationWork.Step.buildingTypeFactsGraphs`).
		let oraclesLowering: MockLowering.Result?? = oracle.map { oracle in
			GenerationWork.$observer.withValue(nil) {
				MockWorldsRowsObservation.$recordsWorldBuiltWhole.withValue(oracle.recordsWorldBuiltWhole) { lowerWorldBuiltWhole() }
			}
		}
		guard let clean else {
			// A root whose clean records refuse it is laid out from its world built whole, which the oracle built already.
			return UnbuiltMockRootLowering(result: oraclesLowering ?? lowerWorldBuiltWhole(), path: .worldBuiltWholeAfterCleanWorldRefused, oracleDifference: nil)
		}
		// A lowering that calls homes differs from the world built whole by those calls, so the oracle compares the world
		// built whole with the clean lowering that calls none.
		let codeWithoutHomes: String?? = if oraclesLowering != nil, var prelaidWithoutHomes = prelaidRows, prelaidWithoutHomes.homes != nil {
			{
				// A root whose world takes no rows is laid out without homes from the rows of every world.
				if cleanWorld.isLeftOutOfRows, let everyWorldLaidOut = oracle?.everyWorldLaidOut {
					return ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: everyWorldLaidOut.sharing.cleanWorld(ofMockedType: instantiable.concreteInstantiable), prelaidRows: everyWorldLaidOut.prelaidRows).map(\.result.code)
				}
				prelaidWithoutHomes.homes = nil
				return ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidWithoutHomes).map(\.result.code)
			}()
		} else {
			nil
		}
		return UnbuiltMockRootLowering(result: clean.result, path: .cleanWorld, oracleDifference: nil, cleanConfigurations: .init(walk: clean.cleanConfigurationWalk, oraclesLowering: oraclesLowering, codeWithoutHomes: codeWithoutHomes, lowerWorldBuiltWhole: lowerWorldBuiltWhole))
	}

	/// The module's configuration step for the roots left unbuilt, once every one is lowered: `lowerings`, the lowering of
	/// the root of each of `mockedTypes`, with each root laid out from its clean world settled, and that root's surface
	/// over `configurations`, the module's one set of configuration records, by mocked type. Serially, in mocked type order,
	/// each such root's walk takes the entries of its frontier positions (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`),
	/// made where none is yet, so no entry is made twice in the module; a root whose entries are refused is laid out from
	/// its world built whole after all (`CleanConfigurations.lowerWorldBuiltWhole`), as its lowering lays out a root
	/// whose clean records refuse it. Where the oracle ran, each root's code and its surface expanded whole, as the tree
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
				guard let surface = configurations.surface(of: walk, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else {
					settled[index] = UnbuiltMockRootLowering(result: cleanConfigurations.oraclesLowering ?? cleanConfigurations.lowerWorldBuiltWhole(), path: .worldBuiltWholeAfterCleanWorldRefused, oracleDifference: nil)
					continue
				}
				surfaces[mockedTypes[index]] = surface
				if cleanConfigurations.oraclesLowering != nil {
					var expandedOnThisPath = [Bool](repeating: false, count: configurations.entries.count)
					configurationsExpandedWhole = configurations.records(expanding: surface.items, expanded: &expandedOnThisPath, skipsExpanded: false)
				}
			}
			guard let oraclesLowering = cleanConfigurations.oraclesLowering else { continue }
			let mockedType = mockedTypes[index].asSource
			// The code without homes, where the root calls any; `nil` where the root is refused without them.
			let comparedCode: String? = cleanConfigurations.codeWithoutHomes ?? result.code
			let difference = comparedCode.map { Self.difference(ofCleanLowering: MockLowering.Result(code: $0, configurations: configurationsExpandedWhole), from: oraclesLowering, of: mockedType) } ?? "\(mockedType): its clean world lays out with homes but not without them"
			settled[index].oracleDifference = difference
			if let difference {
				var report = NodeRecordsReport(root: mockedType, refusal: nil, everyRefusal: [], isLaidOutFromNodeRecords: true, differences: [difference], recordCount: 0, treePlaceCount: 0, treeForcers: [])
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
