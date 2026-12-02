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

/// The mock worlds' pre-pass: what a module's mock generation decides once, before it lowers any mock root, where
/// `NodeRecordsObservation.sharesMockWorlds` is on and the module has two mock roots or more. It holds the worlds'
/// table and shared graph (`MockWorldsTable`, `MockWorldsSharedGraph`), the rows of the shared graph made with each
/// world's names (`MockWorldsRows`), and the complete names of each mock root left unbuilt
/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`), which that root's lowering reads rather than naming the root again.
/// A root that keeps its generator tree is named from its world too where its world names it
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`), though its lowering still reads the names its walk
/// computes; where its world does not, its world takes no row (`MockWorldSharingReport.BuiltWholeReason.rootKeepsTree`).
///
/// Immutable and `Sendable`: the driver builds it on one task and hands it to every root's lowering through the closure
/// that lowers the roots. It holds the shared graph, every row's record, every world's top graph, and the rows'
/// configuration records with no entry for as long as `generateMockCode` keeps it: one module's mock generation. The
/// driver fills a copy of those records once every root is lowered (`MockWorldsConfigurationRecords`).
struct MockWorldsSharing: Sendable {
	/// One mock root's world, as the pre-pass is handed it.
	struct World: Sendable {
		let mockedType: TypeDescription
		/// The root of the world (`MockWorldRoot.scope`).
		let root: ConstructionScope
		/// The root's complete names, or `nil` for a root that keeps its generator tree and its world does not name.
		let names: UnbuiltMockRootNames?
		/// What the root's level is lowered from, `nil` exactly where `names` is: the mocked type's declaration and the
		/// `mock()` signature its world's names lower.
		let level: Level?

		struct Level: Sendable {
			let instantiable: Instantiable
			let signature: MockLowering.RootSignature
		}
	}

	/// - Parameter graphs: The table and shared graph of the module's mock worlds, built before any mock root is named.
	/// - Parameter worlds: Every mock root's world, in the order of `graphs.worlds`, the order the module lowers its mock roots.
	/// - Parameter actorScan: The module's actor fold of every world's declarations, with its `Sendable` configuration names.
	/// - Parameter isCandidate: Whether each world, in the order of `worlds`, may be left out of the rows where its type has
	///   a home of its own (`worldsLaidOut(startingFrom:isCandidate:state:adding:ownHomes:)`); `nil` lays out every world.
	/// - Parameter candidacyOracle: Each world's candidacy from facts beside today's from its names, only where a test
	///   observes the layout.
	/// - Parameter namingLater: The roots made before their names (`UnbuiltMockRoot.isNamed`), each named in the round that
	///   lays its world out, and never where its world takes no rows.
	/// - Parameter isDeclaredInModule: Whether a type is declared in the module's own files, which the homes read.
	init(graphs: MockWorldsGraph, worlds: [World], actorScan: TypeFactsActorFold, isCandidate: [Bool]? = nil, candidacyOracle: CandidacyOracle? = nil, namingLater: NamingLater? = nil, isDeclaredInModule: (Instantiable) -> Bool = { _ in true }) async {
		self.candidacyOracle = candidacyOracle
		self.namingLater = namingLater
		let table = graphs.table
		let sharedBeforeRounds = graphs.shared
		self.actorScan = actorScan
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		var indexByMockedType = [TypeDescription: Int]()
		var namesByMockedType = [TypeDescription: UnbuiltMockRootNames]()
		for (index, world) in worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
			namesByMockedType[world.mockedType] = world.names
		}
		// Each world's level facts are read from its top graph in the round that adds it, so a world left out of the rows
		// has none and reads no top graph (`outerDeclarations(ofWorld:)`).
		let outerDeclarationsByWorld = [[Property]?](repeating: nil, count: worlds.count)
		let rootBindingsByWorld = [[Property]](repeating: [], count: worlds.count)
		var state = LayoutState(
			builder: MockWorldsRows.Builder(shared: sharedBeforeRounds, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: rootBindingsByWorld),
			worlds: worlds,
			outerDeclarationsByWorld: outerDeclarationsByWorld,
			rootBindingsByWorld: rootBindingsByWorld,
			namesByMockedType: namesByMockedType,
		)
		// The one site that decides which worlds take rows: each round walks only the worlds it adds into one set of rows,
		// naming each root made before its names as its world is added.
		let isCandidate = isCandidate ?? [Bool](repeating: false, count: worlds.count)
		isLaidOut = await Self.worldsLaidOut(startingFrom: isCandidate.map { !$0 }, isCandidate: isCandidate, state: &state, adding: { state, added in
			// The round's worlds are added to the shared graph first, which makes the top graph of each that no reader made,
			// the round's batch at once, so that a root named here reads its world's top graph from its slot.
			await state.builder.addWorldsToSharedGraph(added)
			for index in added {
				guard let world = state.builder.shared.worldSlots[index] else { continue }
				if let named = namingLater?.named(ofWorld: index, world: world) {
					let mockedType = state.worlds[index].mockedType
					state.worlds[index] = World(mockedType: mockedType, root: state.worlds[index].root, names: named.names, level: World.Level(instantiable: named.instantiable, signature: named.root.signature))
					state.namesByMockedType[mockedType] = named.names
					state.rootsNamedInLayout[mockedType] = named.root
				}
				guard state.worlds[index].level != nil else { continue }
				let level = Self.levelFacts(of: state.worlds[index], topGraph: world.topGraph)
				state.outerDeclarationsByWorld[index] = level.outerDeclarations
				state.rootBindingsByWorld[index] = level.rootBindings
				if let names = state.worlds[index].names?.names {
					state.builder.setNames(names, rootBindings: level.rootBindings, ofWorld: index)
				}
			}
			state.builder.addWorlds(added)
			state.rounds.append(added)
		}, ownHomes: { state, leftOut in
			Self.ownHomes(of: leftOut, rows: state.builder.finished(), worlds: state.worlds, shared: state.builder.shared, indexByMockedType: indexByMockedType, isDeclaredInModule: isDeclaredInModule)
		})
		// The facts joined over the worlds laid out, once, after the last round.
		state.builder.finishJoinedFacts()
		let shared = state.builder.shared
		self.shared = shared
		self.worlds = state.worlds
		layoutRounds = state.rounds
		let rows = state.builder.finished()
		self.rows = rows
		self.rootBindingsByWorld = state.rootBindingsByWorld
		expandedRows = MockWorldsExpandedRows(rows: rows, namesByWorld: state.worlds.map { $0.names?.names }, frontierCallsByWorld: shared.worldSlots.map { $0?.frontierCalls ?? [] })
		configurations = MockWorldsConfigurationRecords(rows: rows)
		self.namesByMockedType = state.namesByMockedType
		rootsNamedInLayout = state.rootsNamedInLayout
		self.indexByMockedType = indexByMockedType
		self.outerDeclarationsByWorld = state.outerDeclarationsByWorld
	}

	/// What the layout loop holds while it adds worlds (`init(graphs:worlds:actorScan:isCandidate:candidacyOracle:namingLater:isDeclaredInModule:)`).
	private struct LayoutState {
		var builder: MockWorldsRows.Builder
		var worlds: [World]
		var outerDeclarationsByWorld: [[Property]?]
		var rootBindingsByWorld: [[Property]]
		var namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
		var rootsNamedInLayout = [TypeDescription: UnbuiltMockRoot]()
		var rounds = [[Int]]()
	}

	/// What `world`'s level gives, read from `topGraph`, its top graph, which holds the root's level, never from the world
	/// built whole: what its records are declared inside, `nil` for a root that keeps its tree and its world does not name,
	/// and what the root binds before its nodes, from the same level and the names it binds apart there, empty where the
	/// root is not named.
	private static func levelFacts(of world: World, topGraph: TypeFactsGraph) -> (outerDeclarations: [Property]?, rootBindings: [Property]) {
		let outerDeclarations = world.level.map { level in
			MockLowering.rootLevelDeclarations(of: level.instantiable, signature: level.signature, rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: topGraph)).outerDeclarations
		}
		guard let names = world.names?.names, let outerDeclarations else { return (outerDeclarations, []) }
		var namedTopGraph = topGraph
		namedTopGraph.mockRootNames = names
		return (outerDeclarations, NodeRecords.mockRootBindings(outerDeclarations: outerDeclarations, in: namedTopGraph))
	}

	/// The roots made before their names (`UnbuiltMockRoot.beforeNames(_:worldRoot:rows:declaration:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
	/// by world, with what naming one reads, so that the layout names a root only once its world is laid out. Holds those
	/// roots for as long as the pre-pass is kept.
	struct NamingLater: Sendable {
		init(rootsByWorld: [Int: (instantiable: Instantiable, root: UnbuiltMockRoot)], shared: MockWorldsSharedGraph, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], cycleEdges: Set<ScopeGenerator.CycleEdge>, sendableConfigurationTypeNames: Set<String>) {
			self.rootsByWorld = rootsByWorld
			self.shared = shared
			self.flatParameterMockDefaults = flatParameterMockDefaults
			self.cycleEdges = cycleEdges
			self.sendableConfigurationTypeNames = sendableConfigurationTypeNames
			// One world per mocked type: the driver promotes one mock root per concrete type
			// (`DependencyTreeGenerator.generateMockCode`'s `seen`), so no two worlds share a key.
			var worldByMockedType = [TypeDescription: Int]()
			for (index, root) in rootsByWorld {
				worldByMockedType[root.instantiable.concreteInstantiable] = index
			}
			self.worldByMockedType = worldByMockedType
		}

		let rootsByWorld: [Int: (instantiable: Instantiable, root: UnbuiltMockRoot)]
		private(set) var shared: MockWorldsSharedGraph
		let flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault]
		let cycleEdges: Set<ScopeGenerator.CycleEdge>
		let sendableConfigurationTypeNames: Set<String>
		/// The world of each root made before its names, by its mocked type, which `named(ofRootLeftOutOfRows:root:)` looks a
		/// root up in at once, rather than scanning every world for each root.
		private let worldByMockedType: [TypeDescription: Int]

		/// Drops every world's top graph its shared graph holds (`MockWorldsSharedGraph.droppingWorlds()`), once the worlds are
		/// handed out (`MockWorldsSharing.takingWorlds()`): a root named after it stands in for its world's.
		mutating func droppingTopGraphs() {
			shared.droppingWorlds()
		}

		/// The root of the world at `index` named from its top graph, that of `world`, the world a round added, with its
		/// complete names, or `nil` for a world whose root was named before.
		func named(ofWorld index: Int, world: MockWorldsSharedGraph.World) -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)? {
			rootsByWorld[index].flatMap { named($0.root, of: $0.instantiable, topGraph: world.topGraph) }
		}

		/// The same, of a world no round may have added, whose top graph is stood in for where no one made it
		/// (`MockWorldsSharedGraph.standInWorld(ofWorld:)`): only a test's oracle names a root so.
		func named(ofWorld index: Int) -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)? {
			rootsByWorld[index].flatMap { named($0.root, of: $0.instantiable, topGraph: shared.standInWorld(ofWorld: index).topGraph) }
		}

		/// `root`, the root of `instantiable` made before its names, whose world takes no rows, named for the oracle of its
		/// lowering with no names, counted in `GenerationWork.Step.namingMockRootsLeftOutOfRows`, which generation never
		/// records: it names no such root.
		func named(ofRootLeftOutOfRows instantiable: Instantiable, root: UnbuiltMockRoot) -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)? {
			GenerationWork.record(1, by: .namingMockRootsLeftOutOfRows)
			return worldByMockedType[instantiable.concreteInstantiable].flatMap { named(root, of: instantiable, topGraph: shared.standInWorld(ofWorld: $0).topGraph) }
		}

		/// `root`, made before its names from the rows graph, named from its world's top graph, `topGraph`, with its complete
		/// names. A root made before its names receives nothing, so it is spelled by no promotion. `nil` where the
		/// graph refuses its names, which a root whose reach refuses nothing and whose tree instantiates nothing it does not
		/// build cannot meet.
		private func named(_ root: UnbuiltMockRoot, of instantiable: Instantiable, topGraph: TypeFactsGraph) -> (instantiable: Instantiable, root: UnbuiltMockRoot, names: UnbuiltMockRootNames)? {
			var declarationVisits = 0
			var nameListReader: MockWorldsTreeNameListReader? = MockWorldsTreeNameListReader(lists: shared.treeNameLists)
			return UnbuiltMockRoot.named(
				instantiable,
				worldRoot: root.worldRoot,
				spelledAs: [],
				from: .topGraph(topGraph),
				flatParameterMockDefaults: flatParameterMockDefaults,
				foreignPublicMockTypesBuiltInline: root.foreignPublicMockTypesBuiltInline,
				declarationVisits: &declarationVisits,
				nameListReader: &nameListReader,
			).flatMap { named in
				named.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames).map { (instantiable, named, $0) }
			}
		}
	}

	/// What a clean world's lowering reads of the pre-pass (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`):
	/// the world's top graph, its calls into the shared graph, the module's rows, the row the world takes of each shared
	/// variant, the module's rows with their children placed, and the module's configuration records as the pre-pass made them, which the lowering reads without
	/// filling (`MockWorldsConfigurationRecords.frontier(rowByVariant:)`). It holds the top graph and refers to the
	/// module's rows and records, for as long as the root's lowering keeps it.
	///
	/// A class, so that a function that reads it holds one reference: as a struct it is about 16 KB, and a debug build
	/// gives each binding and optional of it a stack slot of its own, which took `ScopeGenerator.nodeRecordsMockStatements(of:world:levelNames:bindsOnlyNodesBesideNames:rootBindings:sendableConfigurationTypeNames:outerDeclarations:handWrittenMockDefaultParameters:reportsRefusal:cleanWorld:prelaidRows:ownHome:declaresEnteredPlacesInModule:mockRootHoles:)`
	/// past a stack of half a megabyte (`SafeDIToolPublicMockDeepHoleTests`).
	final class CleanWorld: Sendable {
		init(topGraph: TypeFactsGraph, frontierCalls: [MockWorldsSharedGraph.FrontierCall], rows: MockWorldsRows, rowOfVariant: MockWorldsRows.WorldRows, expandedRows: MockWorldsExpandedRows, configurations: MockWorldsConfigurationRecords, outerDeclarations: [Property], readsSendableFieldBeneathActor: Bool, isLeftOutOfRows: Bool) {
			self.topGraph = topGraph
			self.frontierCalls = frontierCalls
			self.rows = rows
			self.rowOfVariant = rowOfVariant
			self.expandedRows = expandedRows
			self.configurations = configurations
			self.outerDeclarations = outerDeclarations
			self.readsSendableFieldBeneathActor = readsSendableFieldBeneathActor
			self.isLeftOutOfRows = isLeftOutOfRows
		}

		/// The world's top graph (`MockWorldsSharedGraph.World.topGraph`), its names those of no root yet: the lowering
		/// gives it the root's.
		let topGraph: TypeFactsGraph
		let frontierCalls: [MockWorldsSharedGraph.FrontierCall]
		let rows: MockWorldsRows
		/// The row the world takes of each shared variant (`MockWorldsRows.rowOfVariantByWorld`).
		let rowOfVariant: MockWorldsRows.WorldRows
		/// The module's rows with their children placed, which the world's walk takes where their expansion reads no
		/// world's names (`MockWorldsExpandedRows`).
		let expandedRows: MockWorldsExpandedRows
		let configurations: MockWorldsConfigurationRecords
		/// What the world's records are declared inside, read from its top graph (`MockWorldsSharing.outerDeclarations(ofMockedType:)`).
		let outerDeclarations: [Property]
		/// Whether a type built beneath an actor's argument in the world reads a field of a configuration of the `Sendable`
		/// form, read from the bits of the world's root (`TypeFactsActorFold`), with no world built whole.
		let readsSendableFieldBeneathActor: Bool
		/// Whether the world takes no rows (`MockWorldsSharing.isLaidOut`), so that its root is one call of its own type's home.
		let isLeftOutOfRows: Bool

		/// What a call of the root's own type's home reads of this world (`OwnHomeCallWorld`).
		var ownHomeCallWorld: OwnHomeCallWorld {
			OwnHomeCallWorld(configurations: configurations, readsSendableFieldBeneathActor: readsSendableFieldBeneathActor)
		}

		/// The row each variant of the top graph takes, `nil` for a variant of the world's own.
		var rowByVariant: [Int32?] {
			var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
			for call in frontierCalls {
				rowByVariant[Int(call.frontierVariant)] = rowOfVariant.row(of: call.sharedVariant)
			}
			return rowByVariant
		}
	}

	/// The world of `mockedType`'s root where the pre-pass decides it clean (`reasonWorldIsBuiltWhole(ofWorld:)` is `nil`),
	/// else `nil`: its lowering lays it out from its top graph and its rows, and builds no world whole.
	///
	/// A world left out of the rows takes none (`isLaidOut`), so its root is lowered from its clean world only as one call
	/// of its own type's home, where `homes` gives that type one, and otherwise from its world built whole.
	///
	/// `handedOut` is the world its root was handed (`MockWorldsHandedOut`), where the driver handed the worlds out.
	func cleanWorld(ofMockedType mockedType: TypeDescription, homes: MockHomes? = nil, handedOut: MockWorldsSharedGraph.World? = nil) -> CleanWorld? {
		guard let index = indexByMockedType[mockedType], isLaidOut[index] || homes?.homeByType[mockedType] != nil, reasonWorldIsBuiltWhole(ofWorld: index) == nil, let outerDeclarations = outerDeclarations(ofMockedType: mockedType) else { return nil }
		let sharedWorld = handedOut ?? shared.standInWorld(ofWorld: index)
		return CleanWorld(topGraph: sharedWorld.topGraph, frontierCalls: sharedWorld.frontierCalls, rows: rows, rowOfVariant: rows.rowOfVariantByWorld[index], expandedRows: expandedRows, configurations: configurations, outerDeclarations: outerDeclarations, readsSendableFieldBeneathActor: actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: worlds[index].root), isLeftOutOfRows: !isLaidOut[index])
	}

	/// What the lowering of a root as one call of its own type's home reads of the pre-pass
	/// (`MockLowering.ownHomeCallStatements(of:ownHome:bindings:bindsOnlyNodes:homeWorld:)`): the module's configuration
	/// records, whose surface of the home's row is the root's overrides, and whether a type built beneath an actor's argument
	/// in the world reads a field of a configuration of the `Sendable` form, read from the bits of the world's root
	/// (`TypeFactsActorFold`). It reads no top graph. A class, as `CleanWorld` is, so that a copy is a reference; it refers to
	/// the module's records, for as long as the root's lowering keeps it.
	final class OwnHomeCallWorld: Sendable {
		let configurations: MockWorldsConfigurationRecords
		let readsSendableFieldBeneathActor: Bool

		init(configurations: MockWorldsConfigurationRecords, readsSendableFieldBeneathActor: Bool) {
			self.configurations = configurations
			self.readsSendableFieldBeneathActor = readsSendableFieldBeneathActor
		}
	}

	/// What the root of `mockedType` reads to be lowered with no names as one call of its own type's home, which `homes`
	/// gives it, or `nil` where it is no such root. A world left out of the rows is a candidate's, whose type's declaration
	/// in the rows graph a hole or a cycle through its root never reaches (`MockWorldsCandidacy.Reason.ownGraphBuiltWhole`),
	/// and no round seeds it, so nothing makes it built whole: it is read with no top graph. A world laid out is read as its
	/// clean world is (`cleanWorld(ofMockedType:homes:)`), from its slot.
	func ownHomeCallWorld(ofMockedType mockedType: TypeDescription, homes: MockHomes?) -> OwnHomeCallWorld? {
		guard let index = indexByMockedType[mockedType], homes?.homeByType[mockedType] != nil, worlds[index].level != nil, !isLaidOut[index] || reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		return OwnHomeCallWorld(configurations: configurations, readsSendableFieldBeneathActor: actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: worlds[index].root))
	}

	/// What the root of `mockedType`'s file needs imported for the types its own text builds where the pre-pass decides its
	/// world clean, else `nil`, read with no world built whole: each own declaration of its top graph that builds a type
	/// (`MockWorldsOwnImports.fulfillers(of:)`), the own imports of every row its file spells, which the shared graph holds
	/// once per declaration (`MockWorldsSharedGraph.ownImports`), and what each home its text calls (`calledHomeRows`) names
	/// in its call (`MockWorldsOwnImports.callFulfillers(of:)`). The rows its file spells are those its frontier calls take,
	/// descending through each to the rows it calls, up to a row it calls through a home, whose text is in the file that
	/// hosts the home (`importsOfHostedRows(_:homes:)`); a world that is one call of its own type's home spells no row.
	/// It visits the world's own declarations and the rows its file spells, each once, counted in `visited`
	/// (`GenerationWork.Step.collectingImportsOfLaidOutRoots`), and the rows among them in `rowsVisited`: never a row
	/// beneath a home it calls.
	///
	/// A world left out of the rows whose root is one call of its own type's home reads no top graph: its file's own
	/// imports are those of `rowsDeclaration`, the declaration of the root's type in the rows graph the root was made from
	/// (`UnbuiltMockRoot.rowsDeclaration`), and what the home's call names, one visit.
	///
	/// `ownImportsOfTopGraph` is what the world's own declarations need imported, read while its root held the world it was
	/// handed (`ownImportsOfTopGraph(of:)`), where the driver handed the worlds out.
	func imports(ofCleanMockedType mockedType: TypeDescription, calledHomeRows: [Int32], homes: MockHomes?, rowsDeclaration: DeclarationID?, ownImportsOfTopGraph: OwnImportsOfTopGraph? = nil, rowsVisited: inout Int) -> Set<FulfillerImports.Fulfiller>? {
		guard let index = indexByMockedType[mockedType] else { return nil }
		if !isLaidOut[index], let rowsDeclaration, let home = homes?.homeByType[mockedType], calledHomeRows.contains(home.row) {
			let graph = shared.graph
			var fulfillers = MockWorldsOwnImports.fulfillers(of: graph.graph.nodes[Int(rowsDeclaration)])
			for row in calledHomeRows {
				fulfillers.formUnion(MockWorldsOwnImports.callFulfillers(of: graph.graph.nodes[Int(graph.variants.node(of: Int(rows.rows[Int(row)].sharedVariant)))]))
			}
			GenerationWork.record(1, by: .collectingImportsOfLaidOutRoots)
			return fulfillers
		}
		return importsFromTopGraph(index: index, mockedType: mockedType, calledHomeRows: calledHomeRows, homes: homes, ownImportsOfTopGraph: ownImportsOfTopGraph, rowsVisited: &rowsVisited)
	}

	/// What a world's own declarations need imported, each declaration of its top graph that is no frontier
	/// (`MockWorldsOwnImports.fulfillers(of:)`), with how many declarations the top graph holds, which the imports' step
	/// counts: read from the world its root was handed, while the root holds it.
	struct OwnImportsOfTopGraph: Sendable {
		let fulfillers: Set<FulfillerImports.Fulfiller>
		let declarationCount: Int
	}

	/// What `sharedWorld`'s own declarations need imported (`OwnImportsOfTopGraph`).
	static func ownImportsOfTopGraph(of sharedWorld: MockWorldsSharedGraph.World) -> OwnImportsOfTopGraph {
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		for (node, declaration) in sharedWorld.topGraph.graph.nodes.enumerated() where !sharedWorld.isFrontier[node] {
			fulfillers.formUnion(MockWorldsOwnImports.fulfillers(of: declaration))
		}
		return OwnImportsOfTopGraph(fulfillers: fulfillers, declarationCount: sharedWorld.topGraph.graph.nodes.count)
	}

	/// The same, for a world read from its top graph: a world laid out, or one left out whose root is no one call of its
	/// own type's home.
	private func importsFromTopGraph(index: Int, mockedType: TypeDescription, calledHomeRows: [Int32], homes: MockHomes?, ownImportsOfTopGraph: OwnImportsOfTopGraph?, rowsVisited: inout Int) -> Set<FulfillerImports.Fulfiller>? {
		guard reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		let frontierCalls: [MockWorldsSharedGraph.FrontierCall]
		let ownImports: OwnImportsOfTopGraph
		if let ownImportsOfTopGraph, let handedOut = handedOutWorlds?[index] {
			frontierCalls = handedOut.frontierCalls
			ownImports = ownImportsOfTopGraph
		} else {
			let sharedWorld = shared.standInWorld(ofWorld: index)
			frontierCalls = sharedWorld.frontierCalls
			ownImports = Self.ownImportsOfTopGraph(of: sharedWorld)
		}
		var fulfillers = ownImports.fulfillers
		let graph = shared.graph
		let calledThroughHomes = Set(calledHomeRows)
		for row in calledHomeRows {
			fulfillers.formUnion(MockWorldsOwnImports.callFulfillers(of: graph.graph.nodes[Int(graph.variants.node(of: Int(rows.rows[Int(row)].sharedVariant)))]))
		}
		let callsOwnHome = homes?.homeByType[mockedType].map { calledThroughHomes.contains($0.row) } == true
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var spelledRowCount = 0
		var pending = callsOwnHome ? [] : frontierCalls.compactMap { rowOfVariant.row(of: $0.sharedVariant) }
		while let row = pending.popLast() {
			guard !isVisited[Int(row)], !calledThroughHomes.contains(row) else { continue }
			isVisited[Int(row)] = true
			spelledRowCount += 1
			fulfillers.formUnion(shared.ownImports.fulfillers(ofNode: graph.variants.node(of: Int(rows.rows[Int(row)].sharedVariant))))
			pending.append(contentsOf: rows.rows[Int(row)].callees)
		}
		rowsVisited += spelledRowCount
		GenerationWork.record(ownImports.declarationCount + spelledRowCount, by: .collectingImportsOfLaidOutRoots)
		return fulfillers
	}

	/// What the file that hosts homes needs imported for their texts, `rows`, each home's held rows
	/// (`MockHomes.Declaration.heldRows`): the own imports of each row its text spells, and what each home it calls names
	/// in its call. A home spells its held rows, the first its own, and every row they call that it calls through no home,
	/// which is written in the body that places it, having no function of its own. Each row a home spells is visited once
	/// per home (`GenerationWork.Step.collectingImportsOfHostedRows`), so a shared declaration is visited once per module
	/// unless two homes spell the same row that is no home.
	func importsOfHostedRows(_ rows: [[Int32]], homes: MockHomes) -> Set<FulfillerImports.Fulfiller> {
		let graph = shared.graph
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		var visited = 0
		for held in rows {
			let calledRows = held.first.flatMap { homes.declarationByRow[$0]?.calledRows } ?? []
			for called in calledRows {
				fulfillers.formUnion(MockWorldsOwnImports.callFulfillers(of: graph.graph.nodes[Int(graph.variants.node(of: Int(self.rows.rows[Int(called)].sharedVariant)))]))
			}
			let isHeld = Set(held)
			let calledThroughHomes = Set(calledRows).subtracting(isHeld)
			var isVisited = Set<Int32>()
			var pending = held.reversed().map(\.self)
			while let row = pending.popLast() {
				guard !calledThroughHomes.contains(row), isVisited.insert(row).inserted else { continue }
				visited += 1
				fulfillers.formUnion(shared.ownImports.fulfillers(ofNode: graph.variants.node(of: Int(self.rows.rows[Int(row)].sharedVariant))))
				pending.append(contentsOf: self.rows.rows[Int(row)].callees)
			}
		}
		GenerationWork.record(visited, by: .collectingImportsOfHostedRows)
		return fulfillers
	}

	/// What the root of `mockedType` needed imported before each file imported only what its own text uses: every
	/// shared declaration beneath each of its frontiers, whichever file spells it. Read only by the tests' oracles
	/// (`MockRootNamesFromFactsObservation`, `MockWorldImportsObservation`), which compare it with the world built whole
	/// and with the files' own imports.
	///
	/// `ownImportsOfTopGraph` is what the world's own declarations need imported, read while its root held the world it was
	/// handed (`ownImportsOfTopGraph(of:)`), where the driver handed the worlds out.
	func importsBeneathFrontiers(ofCleanMockedType mockedType: TypeDescription, ownImportsOfTopGraph: OwnImportsOfTopGraph? = nil) -> Set<FulfillerImports.Fulfiller>? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		if let ownImportsOfTopGraph, let handedOut = handedOutWorlds?[index] {
			return importsBeneathFrontiers(ownImports: ownImportsOfTopGraph.fulfillers, frontierSharedNodes: handedOut.frontierSharedNodes).fulfillers
		}
		let sharedWorld = shared.standInWorld(ofWorld: index)
		return importsBeneathFrontiers(ownImports: Self.ownImportsOfTopGraph(of: sharedWorld).fulfillers, frontierSharedNodes: sharedWorld.frontiers.map(\.sharedNode)).fulfillers
	}

	/// What the file of `mockedType`'s root imports for the types its world builds where the pre-pass builds that world
	/// whole (`reasonWorldIsBuiltWhole(ofWorld:)` gives a reason): its lowering spells every declaration of the world, so the
	/// file needs what each needs imported itself, its top graph's own declarations' and every shared declaration's beneath
	/// its frontiers (`MockWorldsOwnImports`), each read once from the column the shared graph holds for the module, where
	/// the fold over its world built whole (`TypeFactsImports.init(root:buildingMock:)`) made every declaration's fact
	/// again for each root that reaches it. A declaration's fact is its own, whichever root reaches it, so the two are
	/// equal, which the tests' oracle of the imports compares on every graph (`TypeFactsImportsObservation.comparesWalk`).
	///
	/// It reads the world its root was handed (`ownImportsOfTopGraph`, `HandedOutWorld.frontierSharedNodes`) where the driver
	/// handed the worlds out, and the world the shared graph holds otherwise (`MockWorldsSharedGraph.standInWorld(ofWorld:)`):
	/// `nil` where the pre-pass decides the world clean, or the type has no world here. It visits the top graph's declarations and each shared declaration beneath a frontier once,
	/// counted in `GenerationWork.Step.collectingImportsOfLaidOutRoots`.
	func imports(ofMockedTypeBuiltWhole mockedType: TypeDescription, ownImportsOfTopGraph: OwnImportsOfTopGraph?) -> Set<FulfillerImports.Fulfiller>? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) != nil else { return nil }
		let ownImports: OwnImportsOfTopGraph
		let frontierSharedNodes: [Int32]
		if let ownImportsOfTopGraph, let handedOut = handedOutWorlds?[index] {
			ownImports = ownImportsOfTopGraph
			frontierSharedNodes = handedOut.frontierSharedNodes
		} else {
			let sharedWorld = shared.standInWorld(ofWorld: index)
			ownImports = Self.ownImportsOfTopGraph(of: sharedWorld)
			frontierSharedNodes = sharedWorld.frontiers.map(\.sharedNode)
		}
		let imports = importsBeneathFrontiers(ownImports: ownImports.fulfillers, frontierSharedNodes: frontierSharedNodes)
		GenerationWork.record(ownImports.declarationCount + imports.sharedDeclarationsVisited, by: .collectingImportsOfLaidOutRoots)
		return imports.fulfillers
	}

	/// `ownImports`, what a world's own declarations need imported, with what every shared declaration beneath the world's
	/// frontiers, `frontierSharedNodes`, needs imported itself, and how many shared declarations it visited, each once.
	private func importsBeneathFrontiers(ownImports: Set<FulfillerImports.Fulfiller>, frontierSharedNodes: [Int32]) -> (fulfillers: Set<FulfillerImports.Fulfiller>, sharedDeclarationsVisited: Int) {
		var fulfillers = ownImports
		var pending = frontierSharedNodes
		let graph = shared.graph.graph
		var isVisited = [Bool](repeating: false, count: graph.nodes.count)
		var visited = 0
		while let node = pending.popLast() {
			guard !isVisited[Int(node)] else { continue }
			isVisited[Int(node)] = true
			visited += 1
			fulfillers.formUnion(shared.ownImports.fulfillers(ofNode: node))
			pending.append(contentsOf: graph.edges(from: Int(node)))
		}
		return (fulfillers, visited)
	}

	/// Why the world at `index` is built whole, read from the pre-pass alone, or `nil` where it is clean: what its own graph
	/// holds first, a hole and then a cycle through its root, since either keeps the table from sharing anything of the
	/// world whatever names it has (`MockWorldsTable`), a hole before a root that keeps its tree by ruling; then a root that
	/// keeps its tree and its world does not name, which holds no names to take rows with; then the table's reason
	/// (`MockWorldsSharedGraph.World.builtWholeReason`), a fact of the world's calls into the shared graph; then an edge the
	/// module's configurations leave out in its top graph or among the rows it takes, beneath which a row would read a
	/// field its parent's configuration lacks; and last a shared variant the world reaches that has no row, the world's own
	/// rows and those they call, which the walk of the rows finds before or after such an edge as it meets them. A refusal of node records at a
	/// declaration beneath the world's frontier is a row's (`MockWorldsRows.NoRowReason.refused`), so it is the last reason;
	/// one at a declaration of the world's own is the clean records' (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`),
	/// whose lowering then builds the world whole.
	func reasonWorldIsBuiltWhole(ofWorld index: Int) -> MockWorldSharingReport.BuiltWholeReason? {
		if let handedOut = handedOutWorlds?[index] {
			return handedOut.builtWholeReason
		}
		return reasonWorldIsBuiltWhole(ofWorld: index, sharedWorld: shared.standInWorld(ofWorld: index))
	}

	/// The same, of `sharedWorld`, the world at `index`.
	private func reasonWorldIsBuiltWhole(ofWorld index: Int, sharedWorld: MockWorldsSharedGraph.World) -> MockWorldSharingReport.BuiltWholeReason? {
		if let reason = Self.reasonOwnGraphIsBuiltWhole(of: sharedWorld) {
			return reason
		}
		guard worlds[index].level != nil else { return .rootKeepsTree }
		if let reason = sharedWorld.builtWholeReason {
			return reason
		}
		// A world left out of the rows is one call of its own type's home, which reads no row of the world's.
		guard isLaidOut[index] else { return nil }
		if let edgesLeftOut = namesByMockedType[worlds[index].mockedType]?.names.edgesConfigurationsLeaveOut, !edgesLeftOut.isEmpty, Self.topGraphHoldsFrontierBeneathEdge(among: edgesLeftOut, of: sharedWorld) {
			return .laysOutNodeBeneathEdgeConfigurationsLeaveOut
		}
		// Every row the world takes, its frontier's and those they call, holds a record, and calls no callee along an edge
		// the module's configurations leave out.
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var pending = sharedWorld.frontierCalls.map { rowOfVariant.row(of: $0.sharedVariant) }
		while let row = pending.popLast() {
			guard let row, case .success = rows.rows[Int(row)].content else { return .reachesSharedVariantThatIsNoRow }
			guard !isVisited[Int(row)] else { continue }
			isVisited[Int(row)] = true
			guard rows.rows[Int(row)].calleesLeftOut?.contains(true) != true else { return .laysOutNodeBeneathEdgeConfigurationsLeaveOut }
			pending += rows.rows[Int(row)].callees.map(Optional.some)
		}
		return nil
	}

	/// Whether a frontier of `sharedWorld`'s top graph is beneath an edge among `edgesLeftOut` below its root: such a row is
	/// laid out as if its parent's configuration had a field for it, which it lacks, since the rows are made for every
	/// world alike and record no edge above them (`MockWorldsConfigurationRecords`' `isBeneathCycleEdge`). The world's own
	/// declarations beneath such an edge are laid out right (`NodeRecords`' `hasConfigurationByDeclaration`).
	private static func topGraphHoldsFrontierBeneathEdge(among edgesLeftOut: Set<ScopeGenerator.CycleEdge>, of sharedWorld: MockWorldsSharedGraph.World) -> Bool {
		let graph = sharedWorld.topGraph.graph
		let root = Int(sharedWorld.topGraph.rootDeclaration)
		var pending = [Int]()
		for node in graph.nodes.indices where node != root && !sharedWorld.isFrontier[node] {
			let parentConcreteType = graph.nodes[node].scope.instantiable.concreteInstantiable.asSource
			for child in graph.edges(from: node) where edgesLeftOut.contains(ScopeGenerator.CycleEdge(parent: parentConcreteType, child: graph.nodes[Int(child)].scope.instantiable.concreteInstantiable.asSource)) {
				pending.append(Int(child))
			}
		}
		// A worklist, since the top graph keeps the cycles the table shares nothing beneath.
		var isVisited = [Bool](repeating: false, count: graph.nodes.count)
		while let node = pending.popLast() {
			guard !isVisited[node] else { continue }
			isVisited[node] = true
			guard !sharedWorld.isFrontier[node] else { return true }
			pending += graph.edges(from: node).map { Int($0) }
		}
		return false
	}

	/// Why `sharedWorld` is built whole for what its own graph holds, a hole and then a cycle through its root, or `nil`:
	/// the first of the reasons `reasonWorldIsBuiltWhole(ofWorld:)` gives, which the shared graph alone decides before any
	/// root is named.
	static func reasonOwnGraphIsBuiltWhole(of sharedWorld: MockWorldsSharedGraph.World) -> MockWorldSharingReport.BuiltWholeReason? {
		let topGraph = sharedWorld.topGraph
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.kind(of: $0) == .hole }) else { return .rootReachesHole }
		// The root's own declaration is on no cycle of its graph: a cycle through the root runs through a declaration that
		// builds the root's type again.
		let rootType = topGraph.scope(of: topGraph.rootDeclaration).instantiable.concreteInstantiable
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.isOnCycle($0) && topGraph.scope(of: $0).instantiable.concreteInstantiable == rootType }) else { return .rootOnCycle }
		return nil
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// Each world's candidacy to take no rows from facts (`MockWorldsCandidacy`), `nil` for a root that keeps its tree, beside
	/// whether today's predicate from its names (`MockLowering.mayBeOneCallOfOwnHome(_:of:names:sendableConfigurationTypeNames:)`)
	/// makes it a candidate, in the order of `worlds`: what the layout report compares, only where a test observes it.
	struct CandidacyOracle: Sendable {
		let fromFacts: [MockWorldsCandidacy?]
		let fromNames: [Bool]
		/// Each world's candidacy as its top graph gave it before the rows graph did (`MockWorldsCandidacy.fromTopGraph(of:sharedWorld:typesBuiltByShared:)`),
		/// once the module's `Sendable` configuration names are folded.
		let fromTopGraphs: [MockWorldsCandidacy?]
	}

	let candidacyOracle: CandidacyOracle?
	/// Whether each world takes rows, in the order of `worlds`: every world but those whose roots are one call of their own
	/// type's home (`worldsLaidOut(startingFrom:isCandidate:state:adding:ownHomes:)`).
	let isLaidOut: [Bool]
	/// The worlds each round of that loop walked, in order; read only by a test's report.
	let layoutRounds: [[Int]]
	/// What each world's mock root binds before its nodes, in the order of `worlds`, which its rows read.
	let rootBindingsByWorld: [[Property]]
	/// The module's actor fold of every world's declarations, which answers each clean world's scan (`CleanWorld.readsSendableFieldBeneathActor`).
	let actorScan: TypeFactsActorFold
	/// The worlds' shared graph, which holds each world's top graph until the driver hands them out
	/// (`takingWorlds()`).
	private(set) var shared: MockWorldsSharedGraph
	/// What the readers after the hand-out read of each world handed out (`takingWorlds()`), by its index in `worlds`:
	/// `nil` for a world handed out with no top graph, and `nil` throughout before the hand-out. One small entry per world,
	/// no top graph, held as long as the sharing is.
	private var handedOutWorlds: [HandedOutWorld?]?

	/// What a reader after the hand-out reads of a world handed out in place of its top graph: why it is built whole, read
	/// while the world was held, and its calls into the shared graph.
	private struct HandedOutWorld: Sendable {
		let builtWholeReason: MockWorldSharingReport.BuiltWholeReason?
		let frontierCalls: [MockWorldsSharedGraph.FrontierCall]
		/// The node in the shared graph of each of the world's frontiers, which a test's oracle of imports reads.
		let frontierSharedNodes: [Int32]
	}

	/// Hands each world out of the shared graph (`MockWorldsSharedGraph.takingWorlds()`), keeping of each only why it is
	/// built whole and its calls, so that each world's top graph is held by its root's lowering alone
	/// (`MockWorldsHandedOut`), and dropped with it. The readers after it read each world's root handed the world
	/// (`cleanWorld(ofMockedType:homes:handedOut:)`, `ownImportsOfTopGraph(of:)`); a reader that stands in for a world
	/// handed out counts it as for a world no round added.
	mutating func takingWorlds() -> MockWorldsHandedOut {
		let taken = shared.takingWorlds()
		namingLater?.droppingTopGraphs()
		rows.droppingWorlds()
		// The driver read each root named in the layout before the hand-out and releases its own copy's top graph.
		rootsNamedInLayout = [:]
		handedOutWorlds = taken.indices.map { index in
			taken[index].map { HandedOutWorld(builtWholeReason: reasonWorldIsBuiltWhole(ofWorld: index, sharedWorld: $0), frontierCalls: $0.frontierCalls, frontierSharedNodes: $0.frontiers.map(\.sharedNode)) }
		}
		return MockWorldsHandedOut(worlds: taken)
	}

	/// The index in `worlds` of `mockedType`'s world, which its root takes from `MockWorldsHandedOut`.
	func worldIndex(ofMockedType mockedType: TypeDescription) -> Int? {
		indexByMockedType[mockedType]
	}

	/// The rows of the shared graph, made with each world's names.
	private(set) var rows: MockWorldsRows
	/// Each row the worlds reach with its children placed, expanded once for the module (`MockWorldsExpandedRows`).
	let expandedRows: MockWorldsExpandedRows
	/// The configuration records of the rows, with no entry yet: the module's one set, which the driver fills serially
	/// once every root is lowered (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`).
	let configurations: MockWorldsConfigurationRecords
	/// Each world's root by its table ID, which a shared declaration's parent names (`MockWorldsSharedGraph.Parent.top`).
	let rootTableDeclarations: [Int32]
	/// What each world pins (`TypeFactsMockRootPins`), from its top graph, each frontier standing for its shared subtree with
	/// what the mock worlds' pin columns (`MockWorldsPinColumns`) fold beneath it once for the module, which the top graph's
	/// frontier rows carry, in the order of `worlds`. Found only where a test observes the sharing, whose report compares it
	/// with the world built whole: no lowering reads it.
	func pinsByWorld() -> [TypeFactsMockRootPins] {
		worlds.indices.map { shared.standInWorld(ofWorld: $0) }.map { world in
			TypeFactsMockRootPins(
				graph: world.topGraph.graph,
				root: 0,
				edgeIsFill: world.topGraph.edgeFacts.map(\.isFill),
				requiredSetsBeneath: world.topGraph.frontierRequiredSetsBeneath(of:),
				countingWorkAs: .findingMockRootPins,
			)
		}
	}

	/// The complete names of the root of `mockedType`'s world, `nil` for a root that keeps its generator tree and its world
	/// does not name.
	func names(ofMockedType mockedType: TypeDescription) -> UnbuiltMockRootNames? {
		namesByMockedType[mockedType]
	}

	/// What the body of the mock of `mockedType` is declared inside, the root's bindings around the receives its level binds
	/// again (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), read from its world's top graph with no
	/// world built whole; `nil` where its world does not name its root. A clean world's records are declared inside it
	/// (`CleanWorld.outerDeclarations`).
	///
	/// A world left out of the rows has none from the rounds; only a test's oracle asks it of one (`cleanWorld(ofMockedType:homes:)`
	/// of a root the oracle names), which stands in for its top graph (`MockWorldsSharedGraph.standInWorld(ofWorld:)`).
	func outerDeclarations(ofMockedType mockedType: TypeDescription) -> [Property]? {
		indexByMockedType[mockedType].flatMap(outerDeclarations(ofWorld:))
	}

	/// The same, of the world at `index` in `worlds`.
	func outerDeclarations(ofWorld index: Int) -> [Property]? {
		if let outerDeclarations = outerDeclarationsByWorld[index] {
			outerDeclarations
		} else {
			isLaidOut[index] || worlds[index].level == nil ? nil : Self.levelFacts(of: worlds[index], topGraph: shared.standInWorld(ofWorld: index).topGraph).outerDeclarations
		}
	}

	/// Each world's outer declarations from the round that added it (`outerDeclarations(ofMockedType:)`), in the order of
	/// `worlds`, `nil` for a world no round added.
	private let outerDeclarationsByWorld: [[Property]?]

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
	/// The roots made before their names that the layout named as it laid their worlds out, by mocked type, which their
	/// lowerings read in place of those made before (`rootNamedInLayout(ofMockedType:)`), before the worlds are handed out
	/// (`takingWorlds()`), which empties it.
	private var rootsNamedInLayout: [TypeDescription: UnbuiltMockRoot]
	/// What names the roots made before their names, which a pre-pass that lays out every world reads too.
	private(set) var namingLater: NamingLater?

	/// The root of `mockedType` the layout named as it laid its world out, or `nil` where it was named before or its world
	/// takes no rows.
	func rootNamedInLayout(ofMockedType mockedType: TypeDescription) -> UnbuiltMockRoot? {
		rootsNamedInLayout[mockedType]
	}

	let indexByMockedType: [TypeDescription: Int]
}

extension DependencyTreeGenerator {
	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`), made from `graphs`, or `nil` where there are none
	/// (`MockWorldsGraph`: sharing is off or fewer than two mock roots were promoted). Each root left unbuilt among `unbuiltMockRoots` is named
	/// here, and each root that keeps its tree where `treeMockRootsNamedFromWorld` holds the root its world names
	/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`), in the
	/// graphs' order. `treeRootRefusals` holds why each root that keeps its tree does, `promotedReceivedByType` what each
	/// root left unbuilt binds of what its trees receive (`PromotedMockRoot.allReceived`), and `sendableConfigurations` how
	/// the module's `Sendable` configuration names were folded, all three only where a test observes the roots' names from
	/// facts (`MockRootNamesFromFactsObservation`), whose report is made here, naming each clean root again from its top
	/// graph with `flatParameterMockDefaults`.
	static func mockWorldsSharing(
		graphs: MockWorldsGraph?,
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
		candidaciesBeforeNames: [TypeDescription: MockWorldsCandidacy]?,
		candidaciesFromTopGraphs: [TypeDescription: MockWorldsCandidacy]?,
		treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal],
		promotedReceivedByType: [TypeDescription: Set<Property>],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
		actorScan: TypeFactsActorFold?,
		sendableConfigurations: MockRootNamesFromFactsReport.SendableConfigurations,
		isDeclaredInModule: (Instantiable) -> Bool,
	) async -> MockWorldsSharing? {
		guard let graphs, let actorScan else { return nil }
		var unbuiltByType = [TypeDescription: (instantiable: Instantiable, unbuilt: UnbuiltMockRoot)]()
		for root in unbuiltMockRoots {
			unbuiltByType[root.instantiable.concreteInstantiable] = root
		}
		// Each world in the graphs' order: a root left unbuilt named here, and a root that keeps its tree named where its
		// world names it.
		let worlds = graphs.worlds.map { mockedType, root in
			if let (instantiable, unbuilt) = unbuiltByType[mockedType] {
				return MockWorldsSharing.World(
					mockedType: mockedType,
					root: root,
					// A root made before its names is named only where its world is laid out.
					names: unbuilt.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames),
					level: MockWorldsSharing.World.Level(instantiable: instantiable, signature: unbuilt.signature),
				)
			}
			let named = treeMockRootsNamedFromWorld[mockedType]
			return MockWorldsSharing.World(
				mockedType: mockedType,
				root: root,
				names: named.flatMap { $0.named.completeNames(of: $0.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) },
				level: named.map { MockWorldsSharing.World.Level(instantiable: $0.instantiable, signature: $0.named.signature) },
			)
		}
		// Where the mocks call their types' homes, a root left unbuilt is a candidate to take no rows where the facts that exist
		// before any root is named say it is one call of its own type's home, once the module's `Sendable` configuration names
		// are folded (`MockWorldsCandidacy`): what its lowering reads to call its home (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`).
		func folded(_ candidaciesByType: [TypeDescription: MockWorldsCandidacy]) -> [MockWorldsCandidacy?] {
			graphs.worlds.map { world in
				unbuiltByType[world.mockedType].flatMap { root in
					candidaciesByType[world.mockedType]?.afterSendableConfigurations(of: root.instantiable, worldRoot: world.root, sendableConfigurationTypeNames: sendableConfigurationTypeNames, actorScan: actorScan)
				}
			}
		}
		let candidacies = candidaciesBeforeNames.map(folded)
		let isCandidate = candidacies?.map { $0?.isCandidate ?? false }
		var unnamedRootsByWorld = [Int: (instantiable: Instantiable, root: UnbuiltMockRoot)]()
		for (index, world) in graphs.worlds.enumerated() {
			if let (instantiable, unbuilt) = unbuiltByType[world.mockedType], !unbuilt.isNamed {
				unnamedRootsByWorld[index] = (instantiable, unbuilt)
			}
		}
		let namingLater = MockWorldsSharing.NamingLater(rootsByWorld: unnamedRootsByWorld, shared: graphs.shared, flatParameterMockDefaults: flatParameterMockDefaults, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		// Where a test observes the layout, today's predicate from the roots' names, which its report compares with the facts'.
		let isCandidateFromNames: [Bool]? = candidacies == nil || MockWorldsLayoutObservation.observer == nil ? nil : MockWorldsSharedGraph.$standsInForTests.withValue(true) {
			let sharedGraph = graphs.shared.graph
			let typesBuiltByShared = Set((0..<Int32(sharedGraph.declarationCount)).map { sharedGraph.scope(of: $0).instantiable.concreteInstantiable })
			// Only under `MockWorldsLayoutObservation`: it seeds every world into a copy of the rounds, no work of generation's.
			let builtWholeReasons = graphs.shared.builtWholeReasonsSeedingEveryWorld()
			return worlds.enumerated().map { index, world in
				let sharedWorld = graphs.standInWorld(ofWorld: index, builtWholeReasons: builtWholeReasons)
				// A root made before its names is named here for the oracle alone.
				let named = GenerationWork.$observer.withValue(nil) { namingLater.named(ofWorld: index) }
				guard let (instantiable, unbuilt) = unbuiltByType[world.mockedType], let names = named?.names ?? world.names, typesBuiltByShared.contains(world.mockedType), MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: sharedWorld) == nil, sharedWorld.builtWholeReason == nil, !actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: world.root) else { return false }
				return MockLowering.mayBeOneCallOfOwnHome(named?.root ?? unbuilt, of: instantiable, names: names, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
			}
		}
		let sharing = await MockWorldsSharing(graphs: graphs, worlds: worlds, actorScan: actorScan, isCandidate: isCandidate, candidacyOracle: isCandidateFromNames.map { MockWorldsSharing.CandidacyOracle(fromFacts: candidacies ?? [], fromNames: $0, fromTopGraphs: candidaciesFromTopGraphs.map(folded) ?? []) }, namingLater: namingLater, isDeclaredInModule: isDeclaredInModule)
		// Where a test compares the roots' names with those read from per-type facts, every root left unbuilt is named here.
		if let observer = MockRootNamesFromFactsObservation.observer {
			observer(MockWorldsSharedGraph.$standsInForTests.withValue(true) { MockRootNamesFromFactsReport(
				sharing: sharing,
				unbuiltMockRoots: unbuiltMockRoots.map { ($0.instantiable, sharing.rootNamedInLayout(ofMockedType: $0.instantiable.concreteInstantiable) ?? $0.unbuilt) },
				treeRootRefusals: treeRootRefusals,
				topGraphNaming: MockRootNamesFromFactsReport.TopGraphNaming(
					promotedReceivedByType: promotedReceivedByType,
					flatParameterMockDefaults: flatParameterMockDefaults,
					cycleEdges: cycleEdges,
					sendableConfigurationTypeNames: sendableConfigurationTypeNames,
				),
				sendableConfigurations: sendableConfigurations,
			) })
		}
		return sharing
	}
}

/// The mock worlds' table and shared graph of a module (`MockWorldsTable`, `MockWorldsSharedGraph`), built once from the
/// world of every promoted mock root, in type order, before any root decides whether it keeps its tree, where
/// `NodeRecordsObservation.sharesMockWorlds` is on and two mock roots or more were promoted. The mock worlds' pre-pass
/// (`MockWorldsSharing`) takes them rather than building them again. `Sendable`: built on one task and changed only in the
/// driver's serial phase, where a reader before the rounds makes the top graph of a world it reads
/// (`makingJoin(ofMockedType:)`, `madeWorld(ofWorld:)`, `makeCallParts(callerModule:compilesGeneratedMocks:recordFacts:)`),
/// it holds the shared graph and those top graphs for as long as `generateMockCode` keeps it.
struct MockWorldsGraph: Sendable {
	/// - Parameters:
	///   - worlds: The mocked type and world root of each promoted mock root, in any order.
	///   - declaredTypeNames: The names of the types the module sees, which the columns' erased instantiators are checked
	///     through (`MockWorldsSharedColumns`).
	///   - recordFacts: The driver's store of record facts for the module's mock graphs, which the shared graph reads and
	///     makes into.
	init?(worlds: [(mockedType: TypeDescription, root: ConstructionScope)], declaredTypeNames: DeclaredTypeNames, recordFacts: inout TypeFactsRecordFacts.ByRecord) async {
		guard NodeRecordsObservation.sharesMockWorlds, worlds.count >= 2 else { return nil }
		let worlds = worlds.sorted { $0.mockedType < $1.mockedType }
		let table = MockWorldsTable(worlds: worlds)
		// The shared graph of no world: the layout's rounds add the worlds it lays out (`MockWorldsSharing`).
		let shared = await MockWorldsSharedGraph(table: table, recordFacts: &recordFacts)
		self.worlds = worlds
		self.table = table
		self.shared = shared
		let columns = MockWorldsSharedColumns(shared: shared.graph, declaredTypeNames: declaredTypeNames)
		self.columns = columns
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
		holdsErasedInstantiatorForwardingOtherProperties = Self.holdsErasedInstantiatorForwardingOtherProperties(table: table, shared: shared.graph, columns: columns)
	}

	/// Whether any world of `table` holds an erased instantiator whose first generic argument is not the forwarded
	/// properties of the type it builds, read with no top graph: each world's own declarations scanned
	/// (`MockWorldsSharedColumns.isErasedInstantiatorForwardingOtherProperties(_:declaredTypeNames:)`) and each frontier's
	/// column read, as each world's join reads its top graph's (`MockWorldJoin`), each declaration counted in
	/// `GenerationWork.Step.scanningMockWorldForErased`.
	private static func holdsErasedInstantiatorForwardingOtherProperties(table: MockWorldsTable, shared: TypeFactsGraph, columns: MockWorldsSharedColumns) -> Bool {
		var declarationsScanned = 0
		defer { GenerationWork.record(declarationsScanned, by: .scanningMockWorldForErased) }
		return (0..<table.worldCount).contains { world in
			table.topDeclarations(ofWorld: world).contains { id in
				declarationsScanned += 1
				return MockWorldsSharedColumns.isErasedInstantiatorForwardingOtherProperties(table.declaration(ofID: id), declaredTypeNames: columns.declaredTypeNames)
			} || table.frontierDeclarations(ofWorld: world).contains { id in
				declarationsScanned += 1
				// The shared graph is walked from every world's frontier declarations, so each is one of its nodes.
				return shared.graph.index(of: table.declaration(ofID: id)).map { columns.holdsErased[$0] } ?? false
			}
		}
	}

	/// The stand-in world at `index` with why it would be built whole for its calls, from `builtWholeReasons`
	/// (`MockWorldsSharedGraph.builtWholeReasonsSeedingEveryWorld()`): what the oracles of a test that observes the layout
	/// read, the candidacy of 031020b91 asking the world's calls.
	func standInWorld(ofWorld index: Int, builtWholeReasons: [MockWorldSharingReport.BuiltWholeReason?]) -> MockWorldsSharedGraph.World {
		let world = shared.standInWorld(ofWorld: index)
		return MockWorldsSharedGraph.World(topGraph: world.topGraph, frontiers: world.frontiers, isFrontier: world.isFrontier, frontierCalls: world.frontierCalls, top: world.top, topDeclarationByTableID: world.topDeclarationByTableID, builtWholeReason: builtWholeReasons[index])
	}

	/// The join of the world of `mockedType`'s root, from which a root its world does not decide clean reads its
	/// erased instantiators (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`),
	/// and a root named answering its filled calls reads its calls' answers
	/// (`MockWorldsTopGraphNaming.namedAnsweringFilledCalls(_:join:answeredByCall:flatParameterMockDefaults:foreignPublicMockTypes:graphs:)`),
	/// its world's top graph made where no reader made it before (`madeWorld(ofWorld:)`): a root that reads it is named
	/// before the rounds, so its world is laid out, and the round that adds it takes that top graph.
	mutating func makingJoin(ofMockedType mockedType: TypeDescription) async -> MockWorldJoin? {
		guard let index = indexByMockedType[mockedType] else { return nil }
		if topGraphsMadeBeforeNamesUnread.remove(index) != nil {
			GenerationWork.record(1, by: .readingMockWorldTopGraphsMadeBeforeNames)
		}
		return await MockWorldJoin(world: madeWorld(ofWorld: index), columns: columns)
	}

	/// The same, with no top graph made: a test's report reads it (`MockWorldColumnsObservation`), which stands in for the
	/// top graph of a world no reader made one for.
	func join(ofMockedType mockedType: TypeDescription) -> MockWorldJoin? {
		indexByMockedType[mockedType].map { MockWorldJoin(world: shared.standInWorld(ofWorld: $0), columns: columns) }
	}

	/// The world at `index` in `worlds` as a reader before the rounds reads it, its top graph made where no reader made it
	/// before, in a task of its own (`makeTopGraphs(ofWorlds:)`).
	mutating func madeWorld(ofWorld index: Int) async -> MockWorldsSharedGraph.World {
		await makeTopGraphs(ofWorlds: [index])
		return shared.standInWorld(ofWorld: index)
	}

	/// Makes the top graph of each world of `indexes`, by its index in `worlds`, that no reader made before, the batch at
	/// once (`MockWorldsSharedGraph.makeTopGraphs(ofWorlds:)`), for a reader before the rounds; the round that lays the
	/// world out takes it.
	@discardableResult
	mutating func makeTopGraphs(ofWorlds indexes: [Int]) async -> [Int] {
		await shared.makeTopGraphs(ofWorlds: indexes)
	}

	/// Drops every world's top graph this graph's shared graph holds (`MockWorldsSharedGraph.droppingWorlds()`), once the
	/// driver has handed the worlds of the pre-pass made from it to their roots' lowerings, which this graph is read no more
	/// by.
	mutating func droppingTopGraphs() {
		shared.droppingWorlds()
	}

	/// Makes the top graph of the world of each of `mockedTypes`, the batch at once (`makeTopGraphs(ofWorlds:)`): the worlds
	/// whose roots read their join while they are named, which the mock driver makes before its serial loop names any root,
	/// so that the loop makes none one after another. Each is kept by world, so the order of `mockedTypes` reaches nothing.
	mutating func makeTopGraphs(ofMockedTypes mockedTypes: [TypeDescription]) async {
		let made = await makeTopGraphs(ofWorlds: mockedTypes.compactMap { indexByMockedType[$0] })
		GenerationWork.record(made.count, by: .makingMockWorldTopGraphsBeforeNames)
		topGraphsMadeBeforeNamesUnread.formUnion(made)
	}

	/// The worlds whose top graphs the batch before the naming made (`makeTopGraphs(ofMockedTypes:)`) that no root has read
	/// yet (`makingJoin(ofMockedType:)`), so that each read is counted once. One index per world the batch made, held until
	/// its root reads it, and empty once every root is named; it holds no graph.
	private var topGraphsMadeBeforeNamesUnread = Set<Int>()

	/// Whether any world holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds: each world's join read once, its own declarations scanned and each frontier's column read
	/// (`MockWorldJoin`), so the module's one pass is bounded by the worlds' own declarations and the columns' fold. Where
	/// none does, no root scans its world for one (`UnbuiltMockRoot.namedFromWorld`), and the pre-pass names the roots its
	/// worlds decide clean from their top graphs (`MockWorldsTopGraphNaming`).
	let holdsErasedInstantiatorForwardingOtherProperties: Bool
	/// Each world's mocked type and root, in type order, the table's order of worlds.
	let worlds: [(mockedType: TypeDescription, root: ConstructionScope)]
	let table: MockWorldsTable
	private(set) var shared: MockWorldsSharedGraph
	/// What each shared declaration's subtree answers of a root's decision, folded once (`MockWorldsSharedColumns`).
	let columns: MockWorldsSharedColumns
	private let indexByMockedType: [TypeDescription: Int]
	/// The call parts of the module's calls of other modules' public mocks that fill places, one per call's key
	/// (`MockWorldsCallParts`): empty when the graph is built, filled by the driver in its serial phase, before any root is
	/// named, and read only after.
	var callParts = MockWorldsCallParts()
	/// Whether the fills of each call a part was made for have no finding the tree's check of fills would report
	/// (`TypeFactsGraph.filledCallFindsNothing(_:callerModule:compilesGeneratedMocks:)`), by the call's key, answered once
	/// for the module beside the part (`makeCallParts(callerModule:compilesGeneratedMocks:recordFacts:)`), so a root that makes the call
	/// judges its fills no more (`TypeFactsGraph.filledCallsNeedNoTree(answeredByCall:callerModule:compilesGeneratedMocks:)`).
	/// A key whose answer is each caller's own has none. Filled and read as `callParts` is.
	var filledCallsFindingNothing = [PublicMockCallKey: Bool]()
	/// The labels the trees of the fills of each call a part was made for declare
	/// (`MockTreeNamesFromWorld.readsLabelsDeclaredInFills(of:in:isVisitedInFill:namesDeclaredInFills:declarationVisits:)`),
	/// by the call's key, read once for the module beside the part, in the world built whole that answers
	/// `filledCallsFindingNothing`, so a root named from its top graph, which ends a fill's tree at each frontier, reads
	/// them here. A call whose fills' trees the world's names do not answer has none. Filled and read as `callParts` is.
	var labelsDeclaredInFillsByCall = [PublicMockCallKey: Set<String>]()

	/// The mocked type of each world a call part was made in, the first world of its key: the driver lowers those roots
	/// first, and stores the functions their calls' fills spell (`MockWorldsCallParts.store(fillFunctionCode:for:of:)`), which
	/// every other root that makes the call reads. Filled with `callParts`.
	var mockedTypesSpellingCallParts = Set<TypeDescription>()
}
