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

/// A mock root `generateMockCode` builds no generator tree for: an internal mock whose tree holds no call
/// (`MockRootTreeChecks.holdsCall`), whose world answers its tree's names (`MockTreeNamesFromWorld`), and that no check of its tree needs
/// (`MockRootTreeChecks`), laid out from node records where a test turns them on
/// (`NodeRecordsObservation.laysOutMockRoots`). Everything its lowering reads comes from its world and the signature the
/// world's names lower (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`). Where its records refuse it, its tree is
/// built after all, from its promotion (`DependencyTreeGenerator.PromotedMockRoot`), and lowered as every other root's.
/// It holds the root's world, whose frozen table shares its storage with the other mock roots' tables, until the root is
/// lowered. A root the mock worlds' pre-pass can decide clean before it is named is named from its world's top graph
/// (`MockWorldsTopGraphNaming`), and holds no world built whole: its lowering builds one only where its clean records
/// refuse it (`worldBuiltWhole()`).
struct UnbuiltMockRoot: Sendable {
	/// The root of the mock root's world, with the receives only if available its promotion passes `nil`.
	let worldRoot: MockWorldRoot
	/// The graph the root was named from, which its complete names read the root's level of.
	let namedFrom: NamingGraph
	/// The names of the root's tree and the inputs of its parameters, both read from its world.
	let treeNames: ScopeGenerator.TreeNames
	let inputs: MockRootParameterInputs
	/// The children the root's level builds, in build order, read off the world (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:)`).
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
	static func worldBuiltWhole(of worldRoot: ConstructionScope) -> TypeFactsGraph {
		TypeFactsGraph(root: worldRoot, forMockGeneration: true)
	}

	/// The root's world built whole: the one it was named from, or else built now (`worldBuiltWhole(of:)`).
	func worldBuiltWhole() -> TypeFactsGraph {
		switch namedFrom {
		case let .worldBuiltWhole(world):
			world
		case .topGraph:
			Self.worldBuiltWhole(of: worldRoot.scope)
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
	}

	/// Whether a mock root is left unbuilt (`leavingTreeUnbuilt(_:worldAnswers:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:topGraphNaming:worldsBuiltWhole:)`).
	enum Outcome {
		case leftUnbuilt(UnbuiltMockRoot)
		case keepsTree(Refusal)
	}

	/// The mock root `promoted` holds, left unbuilt, or why it keeps its tree. `worldAnswers` are the world's
	/// answers to the tree's checks (`DependencyTreeGenerator.worldAnswers(of:boundProperties:instancesReadThroughWrapperParameters:)`).
	/// `declaredTypeNames` are the names of the types the module sees, through which the tree's build compares an erased
	/// instantiator's first generic argument with the forwarded properties of the type it builds. `foreignPublicMockTypes` are
	/// the types whose public mocks other modules declare that this module sees, which the world may build inline.
	/// A public mock left unbuilt reads its plan and findings from its world
	/// (`DependencyTreeGenerator.publicMockOfWorld(of:unbuilt:mockDefaults:publicMockContext:)`); one whose tree holds a call, or a
	/// hole, keeps its tree as an internal mock does (`MockRootTreeChecks.holdsCall`, `MockTreeNamesFromWorld`).
	static func leavingTreeUnbuilt(_ promoted: DependencyTreeGenerator.PromotedMockRoot, worldAnswers: MockRootWorldAnswers?, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, topGraphNaming: inout MockWorldsTopGraphNaming?, worldsBuiltWhole: inout Int) -> Outcome {
		let instantiable = promoted.instantiable
		let isPublicMock = instantiable.generateMock == .public
		let treeChecks = worldAnswers.map { promoted.scopeTreeChecks.answering(fromWorld: $0) } ?? promoted.scopeTreeChecks
		guard treeChecks.needingTree.isEmpty else { return .keepsTree(.treeCheck) }
		// A root whose world the pre-pass can decide clean before it is named is named from its top graph, with no world
		// built whole. A public mock is named from its world built whole, which its plan and findings read.
		if !isPublicMock, let outcome = topGraphNaming?.named(promoted, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypes: foreignPublicMockTypes) {
			return outcome
		}
		return namedFromWorld(promoted, flatParameterMockDefaults: flatParameterMockDefaults, declaredTypeNames: declaredTypeNames, scansForErasedInstantiators: scansForErasedInstantiators, foreignPublicMockTypes: foreignPublicMockTypes, answersPublicMockRoot: isPublicMock, worldsBuiltWhole: &worldsBuiltWhole)
	}

	/// The mock root `promoted` holds, named from its world alone, or why its world cannot name it: every reason a root
	/// keeps its tree but a public mock, a call of another module's public mock in the module, and a check of its tree
	/// (`leavingTreeUnbuilt(_:worldAnswers:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:topGraphNaming:worldsBuiltWhole:)`, whose
	/// `foreignPublicMockTypes` it takes for the types the world builds inline). The mock worlds' pre-pass names a
	/// root that keeps its tree with it (`DependencyTreeGenerator.mockWorldsSharing(unbuiltMockRoots:treeWorldRootsByType:treeMockRootsNamedFromWorld:cycleEdges:sendableConfigurationTypeNames:)`),
	/// since those reasons are the tree's own, not the world's names': the world names a public mock or a root that
	/// calls one no more than it does unbuilt (`MockTreeNamesFromWorld.Refusal`).
	/// `scansForErasedInstantiators` is `false` where one pass over the module's mock worlds' graphs found no such erased
	/// instantiator in any world (`holdsErasedInstantiatorForwardingOtherProperties(in:declaredTypeNames:)`), and
	/// `worldsBuiltWhole` counts the world this builds whole.
	static func namedFromWorld(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], declaredTypeNames: DeclaredTypeNames, scansForErasedInstantiators: Bool, foreignPublicMockTypes: Set<TypeDescription>, answersPublicMockRoot: Bool = false, worldsBuiltWhole: inout Int) -> Outcome {
		let world = worldBuiltWhole(of: promoted.worldRoot)
		worldsBuiltWhole += 1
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
		// The tree's build reports an erased instantiator whose first generic argument is not the forwarded properties of the
		// type it builds, so a root whose world holds one keeps its tree to report it. The world's places are the tree's,
		// each checked as the tree checks a child it builds, through no other module's names
		// (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`); a hole's fill, which the tree checks through
		// its hole's modules, is no place of a mock root's world.
		guard !scansForErasedInstantiators || !(0..<Int32(world.declarationCount)).contains(where: { forwardsOtherProperties($0, in: world, declaredTypeNames: declaredTypeNames) }) else { return .keepsTree(.erasedInstantiator) }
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
		guard case let .names(names) = MockTreeNamesFromWorld.treeNames(of: instantiable, world: world, declarationVisits: &declarationVisits, nameListReader: &nameListReader, answersPublicMockRoot: answersPublicMockRoot),
		      let rootInputs = MockTreeNamesFromWorld.rootInputs(ofWorld: world, spelledAs: allReceived)
		else { return nil }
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
		)
	}

	/// Whether `declaration` of `world` is an erased instantiator whose first generic argument is not the forwarded
	/// properties of the type it builds, as the tree checks a child it builds (`ScopeGenerator.validateForwardedProperties(ofChildBuilding:as:)`).
	private static func forwardsOtherProperties(_ declaration: DeclarationID, in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		switch world.kind(of: declaration) {
		case .erasedInstantiator, .sendableErasedInstantiator:
			!(world.property(of: declaration)?.firstGenericMatchesForwardedProperties(of: world.scope(of: declaration).instantiable, declaringModuleNames: [], declaredTypeNames: declaredTypeNames) ?? true)
		case .constant, .alias, .hole, .instantiator, .sendableInstantiator, .lazy, .sendableLazy:
			false
		}
	}

	/// Whether any world of the module's mock worlds holds an erased instantiator whose first generic argument is not the
	/// forwarded properties of the type it builds: one pass over the shared graph's declarations and each top graph's own,
	/// every declaration of every world once. Which root keeps its tree for it, and so which tree reports it first, is left
	/// to each root's own scan, which runs wherever this finds one.
	static func holdsErasedInstantiatorForwardingOtherProperties(in shared: MockWorldsSharedGraph, declaredTypeNames: DeclaredTypeNames) -> Bool {
		(0..<Int32(shared.graph.declarationCount)).contains { forwardsOtherProperties($0, in: shared.graph, declaredTypeNames: declaredTypeNames) }
			|| shared.worlds.contains { world in
				var isFrontier = [Bool](repeating: false, count: world.topGraph.declarationCount)
				for (topNode, _) in world.frontierNodes {
					isFrontier[Int(topNode)] = true
				}
				return (0..<Int32(world.topGraph.declarationCount)).contains { !isFrontier[Int($0)] && forwardsOtherProperties($0, in: world.topGraph, declaredTypeNames: declaredTypeNames) }
			}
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
/// named, from each world's top graph, where the module shares its mock worlds (`MockWorldsSharing.Graphs`). A root is
/// such a root where its world's own graph holds no hole and no cycle through its root
/// (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`) and the table shares its calls into the shared graph
/// (`MockWorldsSharedGraph.World.builtWholeReason` is `nil`); every other root is named from its world built whole
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:worldsBuiltWhole:)`).
/// Its refusals are decided before any facts are built for the root: a public mock and a check of its tree from its
/// promotion, an erased instantiator from one pass over the graphs, which, where it finds one, names every root from its
/// world built whole (`init(graphs:scansForErasedInstantiators:)` is `nil`), and its tree's names from its top graph,
/// each frontier answering for its shared subtree (`TypeFactsGraph.FrontierRows.TreeNames`).
/// It holds the graphs and the module's one reader of the names beneath the frontiers, for as long as `generateMockCode`
/// names its roots.
struct MockWorldsTopGraphNaming {
	/// `nil` where the module shares no mock worlds, or where `scansForErasedInstantiators` says some world holds an erased
	/// instantiator whose first generic argument is not the forwarded properties of the type it builds.
	init?(graphs: MockWorldsSharing.Graphs?, scansForErasedInstantiators: Bool) {
		guard let graphs, !scansForErasedInstantiators else { return nil }
		self.graphs = graphs
		nameListReader = MockWorldsTreeNameListReader(lists: graphs.shared.treeNameLists)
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
	mutating func named(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], foreignPublicMockTypes: Set<TypeDescription>) -> UnbuiltMockRoot.Outcome? {
		guard let index = indexByMockedType[promoted.instantiable.concreteInstantiable] else { return nil }
		let sharedWorld = graphs.shared.worlds[index]
		guard MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: sharedWorld) == nil, sharedWorld.builtWholeReason == nil else { return nil }
		let topGraph = sharedWorld.topGraph
		let named = UnbuiltMockRoot.named(
			promoted.instantiable,
			worldRoot: MockWorldRoot(scope: promoted.worldRoot, receivesPassedNil: promoted.receivesPassedNil),
			spelledAs: promoted.allReceived,
			from: .topGraph(topGraph),
			flatParameterMockDefaults: flatParameterMockDefaults,
			foreignPublicMockTypesBuiltInline: foreignPublicMockTypes.isEmpty ? [] : Set(topGraph.typesBeneath.columns(inRow: 0).compactMap { type in
				foreignPublicMockTypes.contains(topGraph.typeTable[Int(type)]) ? topGraph.typeTable[Int(type)] : nil
			}),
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

	private let graphs: MockWorldsSharing.Graphs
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
	func completeNames(of instantiable: Instantiable, cycleEdges: Set<ScopeGenerator.CycleEdge>, sendableConfigurationTypeNames: Set<String>) -> UnbuiltMockRootNames {
		Self.completeNames(of: instantiable, signature: signature, rootLevelNodes: rootLevelNodes, loopMembersBoundNowhere: loopMembersBoundNowhere, receivesPassedNil: worldRoot.receivesPassedNil, inWorld: namedFrom.graph, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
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
	static func lowerUnbuiltMockRoot(_ root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames, context: MockContext, cleanWorld: MockWorldsSharing.CleanWorld? = nil, prelaidRows: PrelaidRows? = nil) -> (result: MockLowering.Result, cleanConfigurationWalk: MockConfigurationWalk?)? {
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
		// A clean world's records are its top graph's with its rows, so no world is built whole for it; any other root's are
		// its world's built whole, the one it was named from where it was.
		var world = cleanWorld?.topGraph ?? root.worldBuiltWhole()
		world.mockRootNames = names.names
		// A public mock's plan, from the names its level binds its children under, as the walk of a tree plans it
		// (`lowerMockRootWithTree(of:context:worldRoot:)`), and the names its records read of it. Its root is named from its
		// world built whole (`UnbuiltMockRoot.leavingTreeUnbuilt`), so no clean world lays it out.
		let publicMockRoot: (plan: PublicMockPlan, context: PublicMockContext, names: PublicMockRootNames)? = if let publicMockContext = context.publicMockContext {
			publicMockRoot(of: instantiable, root: root, publicMockContext: publicMockContext, context: context)
		} else {
			nil
		}
		var outerDeclarations = MockLowering.outerDeclarations(of: signature)
		if let publicMockRoot {
			world.mockRootNames.publicMock = publicMockRoot.names
			// It takes each child it promotes as an optional parameter, which the child reads first
			// (`NodeRecords.publicMockPromotedAlternative(named:of:)`).
			outerDeclarations.beforeReceivesBoundAgain += publicMockRoot.names.promotedProperties.sorted().map { property in
				Property(label: publicMockRoot.names.promotedParameterNames[property] ?? property.label, typeDescription: .optional(property.typeDescription))
			}
		}
		// A root of a clean world whose type has a home it may call, and whose `mock()` takes and binds nothing beside its
		// overrides, is one call of that home: the home's body is the type's row's, built from the same declarations as the
		// root's body, so the call builds what that body would, in the same order, from the same overrides' members.
		let builders = signature.placeOnlyBuilderDeclarations.sorted { $0.label < $1.label }
		let ownHome: MockHomes.Home? = if cleanWorld != nil, let home = prelaidRows?.homes?.homeByType[instantiable.concreteInstantiable], home.capturedLabels.isEmpty, MockHomes.may(callFromAttributes: instantiable.mockAttributes, home), signature.parameters.isEmpty, signature.onlyIfAvailableOverrides.isEmpty, signature.lazilyInstantiatedBindings.isEmpty, builders.isEmpty, unavailableProperties.isEmpty, !context.sendableConfigurationTypeNames.contains(instantiable.concreteInstantiable.asSource) {
			home
		} else {
			nil
		}
		guard let layout = nodeRecordsMockStatements(
			of: instantiable,
			world: world,
			levelNames: names.levelNames,
			// A root left unbuilt holds no call, so no call binds a builder (`MockRootTreeChecks.holdsCall`).
			bindsOnlyNodesBesideNames: MockLowering.bindsOnlyNodesBesideNames(of: instantiable, signature: signature, callsBindNothing: true),
			rootBindings: { levelNames in
				MockLowering.rootBindings(of: levelNames, instantiable: instantiable, signature: signature, nodeProperties: nodeProperties, bodyIndent: bodyIndent)
			},
			sendableConfigurationTypeNames: context.sendableConfigurationTypeNames,
			outerDeclarations: outerDeclarations,
			handWrittenMockDefaultParameters: context.handWrittenMockDefaultParameters,
			reportsRefusal: false,
			cleanWorld: cleanWorld,
			prelaidRows: cleanWorld == nil ? nil : prelaidRows,
			ownHome: ownHome,
		) else { return nil }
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
			receiverModulesByLabel: receiverModules(ofTypesBuiltFrom: MockTreeNamesFromWorld.builtInstantiables(ofWorld: root.worldBuiltWhole()), context: publicMockContext),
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

/// The oracle of a clean lowering (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:prelaidRows:context:oracle:)`), where a
/// test observes node records, the rows or the sharing: the root whose world the pre-pass decides clean is lowered from
/// its world built whole too, which `recordsWorldBuiltWhole` hands the observers of the rows and the sharing, tagged as the
/// oracle's. Holds that function only.
struct CleanLoweringOracle: Sendable {
	let recordsWorldBuiltWhole: TaskLocalFunction<@Sendable (TypeDescription, MockWorldBuiltWhole) -> Void>?
}

/// How a mock root left unbuilt was lowered (`DependencyTreeGenerator.lowering(of:of:names:cleanWorld:prelaidRows:context:oracle:)`).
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
	/// (`DependencyTreeGenerator.settlingCleanConfigurations(of:mockedTypes:configurations:handWrittenMockDefaultParameters:lowerWorldBuiltWhole:)`):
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
	static func lowering(of root: UnbuiltMockRoot, of instantiable: Instantiable, names: UnbuiltMockRootNames, cleanWorld: MockWorldsSharing.CleanWorld?, prelaidRows: PrelaidRows?, context: ScopeGenerator.MockContext, oracle: CleanLoweringOracle?) -> UnbuiltMockRootLowering {
		func lowerWorldBuiltWhole() -> MockLowering.Result? {
			ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context)?.result
		}
		guard let cleanWorld else {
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
				prelaidWithoutHomes.homes = nil
				return ScopeGenerator.lowerUnbuiltMockRoot(root, of: instantiable, names: names, context: context, cleanWorld: cleanWorld, prelaidRows: prelaidWithoutHomes).map(\.result.code)
			}()
		} else {
			nil
		}
		return UnbuiltMockRootLowering(result: clean.result, path: .cleanWorld, oracleDifference: nil, cleanConfigurations: .init(walk: clean.cleanConfigurationWalk, oraclesLowering: oraclesLowering, codeWithoutHomes: codeWithoutHomes))
	}

	/// The module's configuration step for the roots left unbuilt, once every one is lowered: `lowerings`, the lowering of
	/// the root of each of `mockedTypes`, with each root laid out from its clean world settled, and that root's surface
	/// over `configurations`, the module's one set of configuration records, by mocked type. Serially, in mocked type order,
	/// each such root's walk takes the entries of its frontier positions (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`),
	/// made where none is yet, so no entry is made twice in the module; a root whose entries are refused is laid out from
	/// its world built whole after all (`lowerWorldBuiltWhole`, handed the root's index), as its lowering lays out a root
	/// whose clean records refuse it. Where the oracle ran, each root's code and its surface expanded whole, as the tree
	/// lists its records, are compared with its world built whole's, and a difference is reported to the test that
	/// observes node records.
	static func settlingCleanConfigurations(
		of lowerings: [UnbuiltMockRootLowering],
		mockedTypes: [TypeDescription],
		configurations: inout MockWorldsConfigurationRecords,
		handWrittenMockDefaultParameters: [TypeDescription: [ScopeGenerator.DefaultParameter]],
		lowerWorldBuiltWhole: (Int) -> MockLowering.Result?,
	) -> (lowerings: [UnbuiltMockRootLowering], surfaces: [TypeDescription: MockWorldConfigurationSurface]) {
		var settled = lowerings
		var surfaces = [TypeDescription: MockWorldConfigurationSurface]()
		for index in lowerings.indices.sorted(by: { mockedTypes[$0] < mockedTypes[$1] }) {
			guard let cleanConfigurations = lowerings[index].cleanConfigurations, let result = lowerings[index].result else { continue }
			settled[index].cleanConfigurations = nil
			var configurationsExpandedWhole = result.configurations
			if let walk = cleanConfigurations.walk {
				guard let surface = configurations.surface(of: walk, handWrittenMockDefaultParameters: handWrittenMockDefaultParameters) else {
					settled[index] = UnbuiltMockRootLowering(result: cleanConfigurations.oraclesLowering ?? lowerWorldBuiltWhole(index), path: .worldBuiltWholeAfterCleanWorldRefused, oracleDifference: nil)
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
		return clean == whole ? nil : "\(mockedType): its clean world lays out otherwise than its world built whole, \(clean.configurations == whole.configurations ? "configurations alike" : "configurations apart"):\n\(clean.code)\nagainst\n\(whole.code)"
	}
}
