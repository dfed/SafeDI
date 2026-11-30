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
/// world's names (`MockWorldsRows`), what each world pins (`TypeFactsMockRootPins`, its frontier read from the pin
/// columns the module folds once, `MockWorldsPinColumns`), and the complete names of each mock root left unbuilt
/// (`UnbuiltMockRoot.completeNames(of:cycleEdges:sendableConfigurationTypeNames:)`), which that root's lowering reads rather than naming the root again.
/// A root that keeps its generator tree is named from its world too where its world names it
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`), though its lowering still reads the names its walk
/// computes; where its world does not, its world takes no row (`MockWorldSharingReport.BuiltWholeReason.rootKeepsTree`).
///
/// Immutable and `Sendable`: the driver builds it on one task and hands it to every root's lowering through the closure
/// that lowers the roots. It holds the shared graph, every row's record, every world's top graph and pins, and the rows'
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
	init(graphs: MockWorldsGraph, worlds: [World], actorScan: TypeFactsActorFold) {
		let table = graphs.table
		let shared = graphs.shared
		self.actorScan = actorScan
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		self.worlds = worlds
		self.shared = shared
		// What each world pins, from its top graph, each frontier standing for its shared subtree with what the pin columns
		// fold beneath it once for the module, which the top graph's frontier rows carry.
		pinsByWorld = shared.worlds.map { world in
			TypeFactsMockRootPins(
				graph: world.topGraph.graph,
				root: 0,
				edgeIsFill: world.topGraph.edgeFacts.map(\.isFill),
				requiredSetsBeneath: world.topGraph.frontierRequiredSetsBeneath(of:),
				countingWorkAs: .findingMockRootPins,
			)
		}
		var namesByMockedType = [TypeDescription: UnbuiltMockRootNames]()
		var indexByMockedType = [TypeDescription: Int]()
		var outerDeclarationsByWorld = [[Property]?]()
		var rootBindingsByWorld = [[Property]]()
		for (index, (world, sharedWorld)) in zip(worlds, shared.worlds).enumerated() {
			namesByMockedType[world.mockedType] = world.names
			indexByMockedType[world.mockedType] = index
			// Read from the world's top graph, which holds the root's level, never from the world built whole.
			let outerDeclarations = world.level.map { level in
				MockLowering.rootLevelDeclarations(of: level.instantiable, signature: level.signature, rootLevelNodes: MockLowering.rootLevelNodes(ofWorld: sharedWorld.topGraph)).outerDeclarations
			}
			outerDeclarationsByWorld.append(outerDeclarations)
			// What the root binds before its nodes, from the same level and the names it binds apart there.
			var namedTopGraph = sharedWorld.topGraph
			if let names = world.names?.names, let outerDeclarations {
				namedTopGraph.mockRootNames = names
				rootBindingsByWorld.append(NodeRecords.mockRootBindings(outerDeclarations: outerDeclarations, in: namedTopGraph))
			} else {
				rootBindingsByWorld.append([])
			}
		}
		let rows = MockWorldsRows(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: rootBindingsByWorld)
		self.rows = rows
		expandedRows = MockWorldsExpandedRows(rows: rows, namesByWorld: worlds.map { $0.names?.names }, frontierCallsByWorld: shared.worlds.map(\.frontierCalls))
		configurations = MockWorldsConfigurationRecords(rows: rows)
		self.namesByMockedType = namesByMockedType
		self.indexByMockedType = indexByMockedType
		self.outerDeclarationsByWorld = outerDeclarationsByWorld
	}

	/// What a clean world's lowering reads of the pre-pass (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`):
	/// the world's top graph, its calls into the shared graph, the module's rows, the row the world takes of each shared
	/// variant, the module's rows with their children placed, and the module's configuration records as the pre-pass made them, which the lowering reads without
	/// filling (`MockWorldsConfigurationRecords.frontier(rowByVariant:)`). It holds the top graph and refers to the
	/// module's rows and records, for as long as the root's lowering keeps it.
	struct CleanWorld: Sendable {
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
	func cleanWorld(ofMockedType mockedType: TypeDescription) -> CleanWorld? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil, let outerDeclarations = outerDeclarations(ofMockedType: mockedType) else { return nil }
		return CleanWorld(topGraph: shared.worlds[index].topGraph, frontierCalls: shared.worlds[index].frontierCalls, rows: rows, rowOfVariant: rows.rowOfVariantByWorld[index], expandedRows: expandedRows, configurations: configurations, outerDeclarations: outerDeclarations, readsSendableFieldBeneathActor: actorScan.readsSendableFieldBeneathActor(ofWorldRootedAt: worlds[index].root))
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
	func imports(ofCleanMockedType mockedType: TypeDescription, calledHomeRows: [Int32], homes: MockHomes?, rowsVisited: inout Int) -> Set<FulfillerImports.Fulfiller>? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		let sharedWorld = shared.worlds[index]
		var isFrontier = [Bool](repeating: false, count: sharedWorld.topGraph.graph.nodes.count)
		for frontier in sharedWorld.frontierNodes {
			isFrontier[Int(frontier.topNode)] = true
		}
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		for (node, declaration) in sharedWorld.topGraph.graph.nodes.enumerated() where !isFrontier[node] {
			fulfillers.formUnion(MockWorldsOwnImports.fulfillers(of: declaration))
		}
		let graph = shared.graph
		let calledThroughHomes = Set(calledHomeRows)
		for row in calledHomeRows {
			fulfillers.formUnion(MockWorldsOwnImports.callFulfillers(of: graph.graph.nodes[Int(graph.variants.node(of: Int(rows.rows[Int(row)].sharedVariant)))]))
		}
		let callsOwnHome = homes?.homeByType[mockedType].map { calledThroughHomes.contains($0.row) } == true
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var spelledRowCount = 0
		var pending = callsOwnHome ? [] : sharedWorld.frontierCalls.compactMap { rowOfVariant.row(of: $0.sharedVariant) }
		while let row = pending.popLast() {
			guard !isVisited[Int(row)], !calledThroughHomes.contains(row) else { continue }
			isVisited[Int(row)] = true
			spelledRowCount += 1
			fulfillers.formUnion(shared.ownImports.fulfillers(ofNode: graph.variants.node(of: Int(rows.rows[Int(row)].sharedVariant))))
			pending.append(contentsOf: rows.rows[Int(row)].callees)
		}
		rowsVisited += spelledRowCount
		GenerationWork.record(sharedWorld.topGraph.graph.nodes.count + spelledRowCount, by: .collectingImportsOfLaidOutRoots)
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
	func importsBeneathFrontiers(ofCleanMockedType mockedType: TypeDescription) -> Set<FulfillerImports.Fulfiller>? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		let sharedWorld = shared.worlds[index]
		var isFrontier = [Bool](repeating: false, count: sharedWorld.topGraph.graph.nodes.count)
		for frontier in sharedWorld.frontierNodes {
			isFrontier[Int(frontier.topNode)] = true
		}
		var fulfillers = Set<FulfillerImports.Fulfiller>()
		for (node, declaration) in sharedWorld.topGraph.graph.nodes.enumerated() where !isFrontier[node] {
			fulfillers.formUnion(MockWorldsOwnImports.fulfillers(of: declaration))
		}
		let graph = shared.graph.graph
		var isVisited = [Bool](repeating: false, count: graph.nodes.count)
		var pending = sharedWorld.frontierNodes.map(\.sharedNode)
		while let node = pending.popLast() {
			guard !isVisited[Int(node)] else { continue }
			isVisited[Int(node)] = true
			fulfillers.formUnion(shared.ownImports.fulfillers(ofNode: node))
			pending.append(contentsOf: graph.edges(from: Int(node)))
		}
		return fulfillers
	}

	/// Why the world at `index` is built whole, read from the pre-pass alone, or `nil` where it is clean: what its own graph
	/// holds first, a hole and then a cycle through its root, since either keeps the table from sharing anything of the
	/// world whatever names it has (`MockWorldsTable`), a hole before a root that keeps its tree by ruling; then a root that
	/// keeps its tree and its world does not name, which holds no names to take rows with; then the table's reason
	/// (`MockWorldsSharedGraph.World.builtWholeReason`), a fact of the world's calls into the shared graph; and last a shared
	/// variant the world reaches that has no row, the world's own rows and those they call. A refusal of node records at a
	/// declaration beneath the world's frontier is a row's (`MockWorldsRows.NoRowReason.refused`), so it is the last reason;
	/// one at a declaration of the world's own is the clean records' (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:expandedRows:outerDeclarations:)`),
	/// whose lowering then builds the world whole.
	func reasonWorldIsBuiltWhole(ofWorld index: Int) -> MockWorldSharingReport.BuiltWholeReason? {
		let sharedWorld = shared.worlds[index]
		if let reason = Self.reasonOwnGraphIsBuiltWhole(of: sharedWorld) {
			return reason
		}
		guard worlds[index].names != nil else { return .rootKeepsTree }
		if let reason = sharedWorld.builtWholeReason {
			return reason
		}
		// Every row the world takes, its frontier's and those they call, holds a record.
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var pending = sharedWorld.frontierCalls.map { rowOfVariant.row(of: $0.sharedVariant) }
		while let row = pending.popLast() {
			guard let row, case .success = rows.rows[Int(row)].content else { return .reachesSharedVariantThatIsNoRow }
			guard !isVisited[Int(row)] else { continue }
			isVisited[Int(row)] = true
			pending += rows.rows[Int(row)].callees.map(Optional.some)
		}
		return nil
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
	/// The module's actor fold of every world's declarations, which answers each clean world's scan (`CleanWorld.readsSendableFieldBeneathActor`).
	let actorScan: TypeFactsActorFold
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
	/// Each row the worlds reach with its children placed, expanded once for the module (`MockWorldsExpandedRows`).
	let expandedRows: MockWorldsExpandedRows
	/// The configuration records of the rows, with no entry yet: the module's one set, which the driver fills serially
	/// once every root is lowered (`MockWorldsConfigurationRecords.surface(of:handWrittenMockDefaultParameters:)`).
	let configurations: MockWorldsConfigurationRecords
	/// Each world's root by its table ID, which a shared declaration's parent names (`MockWorldsSharedGraph.Parent.top`).
	let rootTableDeclarations: [Int32]
	/// What each world pins (`TypeFactsMockRootPins`), from its top graph and the mock worlds' pin columns
	/// (`MockWorldsPinColumns`), in the order of `worlds`. Read today only where a test observes the sharing, which
	/// compares it with the world built whole.
	let pinsByWorld: [TypeFactsMockRootPins]

	/// The complete names of the root of `mockedType`'s world, `nil` for a root that keeps its generator tree and its world
	/// does not name.
	func names(ofMockedType mockedType: TypeDescription) -> UnbuiltMockRootNames? {
		namesByMockedType[mockedType]
	}

	/// What the body of the mock of `mockedType` is declared inside, the root's bindings around the receives its level binds
	/// again (`MockLowering.rootLevelDeclarations(of:signature:rootLevelNodes:)`), read from its world's top graph with no
	/// world built whole; `nil` where its world does not name its root. A clean world's records are declared inside it
	/// (`CleanWorld.outerDeclarations`).
	func outerDeclarations(ofMockedType mockedType: TypeDescription) -> [Property]? {
		indexByMockedType[mockedType].flatMap { outerDeclarationsByWorld[$0] }
	}

	/// Each world's outer declarations (`outerDeclarations(ofMockedType:)`), in the order of `worlds`.
	let outerDeclarationsByWorld: [[Property]?]

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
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
		treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal],
		promotedReceivedByType: [TypeDescription: Set<Property>],
		flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
		actorScan: TypeFactsActorFold?,
		sendableConfigurations: MockRootNamesFromFactsReport.SendableConfigurations,
	) -> MockWorldsSharing? {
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
					names: unbuilt.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames),
					level: MockWorldsSharing.World.Level(instantiable: instantiable, signature: unbuilt.signature),
				)
			}
			let named = treeMockRootsNamedFromWorld[mockedType]
			return MockWorldsSharing.World(
				mockedType: mockedType,
				root: root,
				names: named.map { $0.named.completeNames(of: $0.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) },
				level: named.map { MockWorldsSharing.World.Level(instantiable: $0.instantiable, signature: $0.named.signature) },
			)
		}
		let sharing = MockWorldsSharing(graphs: graphs, worlds: worlds, actorScan: actorScan)
		// Where a test compares the roots' names with those read from per-type facts, every root left unbuilt is named here.
		if let observer = MockRootNamesFromFactsObservation.observer {
			observer(MockRootNamesFromFactsReport(
				sharing: sharing,
				unbuiltMockRoots: unbuiltMockRoots,
				treeRootRefusals: treeRootRefusals,
				topGraphNaming: MockRootNamesFromFactsReport.TopGraphNaming(
					promotedReceivedByType: promotedReceivedByType,
					flatParameterMockDefaults: flatParameterMockDefaults,
					cycleEdges: cycleEdges,
					sendableConfigurationTypeNames: sendableConfigurationTypeNames,
				),
				sendableConfigurations: sendableConfigurations,
			))
		}
		return sharing
	}
}

/// The mock worlds' table and shared graph of a module (`MockWorldsTable`, `MockWorldsSharedGraph`), built once from the
/// world of every promoted mock root, in type order, before any root decides whether it keeps its tree, where
/// `NodeRecordsObservation.sharesMockWorlds` is on and two mock roots or more were promoted. The mock worlds' pre-pass
/// (`MockWorldsSharing`) takes them rather than building them again. Immutable and `Sendable`: built on one task, it holds
/// the shared graph and every world's top graph for as long as `generateMockCode` keeps it.
struct MockWorldsGraph: Sendable {
	/// - Parameters:
	///   - worlds: The mocked type and world root of each promoted mock root, in any order.
	///   - declaredTypeNames: The names of the types the module sees, which the columns' erased instantiators are checked
	///     through (`MockWorldsSharedColumns`).
	///   - recordFacts: The driver's store of record facts for the module's mock graphs, which the shared graph reads and
	///     makes into.
	init?(worlds: [(mockedType: TypeDescription, root: ConstructionScope)], declaredTypeNames: DeclaredTypeNames, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		guard NodeRecordsObservation.sharesMockWorlds, worlds.count >= 2 else { return nil }
		let worlds = worlds.sorted { $0.mockedType < $1.mockedType }
		let table = MockWorldsTable(worlds: worlds)
		let shared = MockWorldsSharedGraph(table: table, recordFacts: &recordFacts)
		self.worlds = worlds
		self.table = table
		self.shared = shared
		enteredSlots = MockModuleEnteredSlots(table: table)
		let columns = MockWorldsSharedColumns(shared: shared.graph, declaredTypeNames: declaredTypeNames)
		self.columns = columns
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
		holdsErasedInstantiatorForwardingOtherProperties = shared.worlds.contains { MockWorldJoin(world: $0, columns: columns).holdsErasedInstantiatorForwardingOtherProperties }
	}

	/// The join of the world of `mockedType`'s root, from which a root its world does not decide clean reads its
	/// erased instantiators (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`).
	func join(ofMockedType mockedType: TypeDescription) -> MockWorldJoin? {
		indexByMockedType[mockedType].map { MockWorldJoin(world: shared.worlds[$0], columns: columns) }
	}

	/// The top graph of the world at `index` in `worlds`, the world's own declarations with a frontier for each call into
	/// the shared graph (`MockWorldsSharedGraph.World.topGraph`); `nil` where the module built none for it.
	func topGraph(ofWorld index: Int) -> TypeFactsGraph? {
		shared.worlds[index].topGraph
	}

	/// Whether any world holds an erased instantiator whose first generic argument is not the forwarded properties of the
	/// type it builds: each world's join read once, its own declarations scanned and each frontier's column read
	/// (`MockWorldJoin`), so the module's one pass is bounded by the worlds' own declarations and the columns' fold. Where
	/// none does, no root scans its world for one (`UnbuiltMockRoot.namedFromWorld`), and the pre-pass names the roots its
	/// worlds decide clean from their top graphs (`MockWorldsTopGraphNaming`).
	let holdsErasedInstantiatorForwardingOtherProperties: Bool
	/// Each world's mocked type and root, in type order, the table's order of worlds.
	let worlds: [(mockedType: TypeDescription, root: ConstructionScope)]
	let table: MockWorldsTable
	let shared: MockWorldsSharedGraph
	/// The entered slots of every world's cycles, numbered and named once for the module.
	let enteredSlots: MockModuleEnteredSlots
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
