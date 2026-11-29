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
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:join:)`), though its lowering still reads the names its walk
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
	}

	/// - Parameters:
	///   - graph: The worlds' table, shared graph and columns, built once before any root decided whether it keeps its tree.
	///   - names: Each world's names, by mocked type, `nil` for a root that keeps its generator tree and its world does
	///     not name.
	init(graph: MockWorldsGraph, names: [TypeDescription: UnbuiltMockRootNames]) {
		let table = graph.table
		let shared = graph.shared
		let worlds = graph.worlds.map { World(mockedType: $0.mockedType, root: $0.root, names: names[$0.mockedType]) }
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		self.worlds = worlds
		self.shared = shared
		columns = graph.columns
		let rows = MockWorldsRows(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: worlds.map { $0.names?.rootBindings ?? [] })
		self.rows = rows
		configurations = MockWorldsConfigurationRecords(rows: rows)
		// What each world pins, from its top graph, each frontier standing for its shared subtree with what the pin columns
		// fold beneath it once for the module.
		let pinColumns = MockWorldsPinColumns(shared: shared.graph)
		pinsByWorld = shared.worlds.map { world in
			var sharedNodeByTopNode = [Int32?](repeating: nil, count: world.topGraph.graph.nodes.count)
			for (topNode, sharedNode) in world.frontierNodes {
				sharedNodeByTopNode[Int(topNode)] = sharedNode
			}
			return TypeFactsMockRootPins(
				graph: world.topGraph.graph,
				root: 0,
				edgeIsFill: world.topGraph.edgeFacts.map(\.isFill),
				requiredSetsBeneath: { node in sharedNodeByTopNode[node].map { pinColumns.requiredSetsBeneath(sharedNode: Int($0)) } ?? [] },
				countingWorkAs: .findingMockRootPins,
			)
		}
		var namesByMockedType = [TypeDescription: UnbuiltMockRootNames]()
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			namesByMockedType[world.mockedType] = world.names
			indexByMockedType[world.mockedType] = index
		}
		self.namesByMockedType = namesByMockedType
		self.indexByMockedType = indexByMockedType
	}

	/// What a clean world's lowering reads of the pre-pass (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`):
	/// the world's top graph, its calls into the shared graph, the module's rows, the row the world takes of each shared
	/// variant, and the module's configuration records as the pre-pass made them, which the lowering reads without
	/// filling (`MockWorldsConfigurationRecords.frontier(rowByVariant:)`). It holds the top graph and refers to the
	/// module's rows and records, for as long as the root's lowering keeps it.
	struct CleanWorld: Sendable {
		/// The world's top graph (`MockWorldsSharedGraph.World.topGraph`), its names those of no root yet: the lowering
		/// gives it the root's.
		let topGraph: TypeFactsGraph
		let frontierCalls: [MockWorldsSharedGraph.FrontierCall]
		let rows: MockWorldsRows
		/// The row the world takes of each shared variant (`MockWorldsRows.rowOfVariantByWorld`).
		let rowOfVariant: [Int32?]
		let configurations: MockWorldsConfigurationRecords

		/// The row each variant of the top graph takes, `nil` for a variant of the world's own.
		var rowByVariant: [Int32?] {
			var rowByVariant = [Int32?](repeating: nil, count: topGraph.variantCount)
			for call in frontierCalls {
				rowByVariant[Int(call.frontierVariant)] = rowOfVariant[Int(call.sharedVariant)]
			}
			return rowByVariant
		}
	}

	/// The world of `mockedType`'s root where the pre-pass decides it clean (`reasonWorldIsBuiltWhole(ofWorld:)` is `nil`),
	/// else `nil`: its lowering lays it out from its top graph and its rows, and builds no world whole.
	func cleanWorld(ofMockedType mockedType: TypeDescription) -> CleanWorld? {
		guard let index = indexByMockedType[mockedType], reasonWorldIsBuiltWhole(ofWorld: index) == nil else { return nil }
		return CleanWorld(topGraph: shared.worlds[index].topGraph, frontierCalls: shared.worlds[index].frontierCalls, rows: rows, rowOfVariant: rows.rowOfVariantByWorld[index], configurations: configurations)
	}

	/// Why the world at `index` is built whole, read from the pre-pass alone, or `nil` where it is clean: what its own graph
	/// holds first, a hole and then a cycle through its root, since either keeps the table from sharing anything of the
	/// world whatever names it has (`MockWorldsTable`), a hole before a root that keeps its tree by ruling; then a root that
	/// keeps its tree and its world does not name, which holds no names to take rows with; then the table's reason
	/// (`MockWorldsSharedGraph.World.builtWholeReason`), a fact of the world's calls into the shared graph; and last a shared
	/// variant the world reaches that has no row, the world's own rows and those they call. A refusal of node records at a
	/// declaration beneath the world's frontier is a row's (`MockWorldsRows.NoRowReason.refused`), so it is the last reason;
	/// one at a declaration of the world's own is the clean records' (`NodeRecords.init(cleanWorld:frontierCalls:rows:rowOfVariant:outerDeclarations:)`),
	/// whose lowering then builds the world whole.
	func reasonWorldIsBuiltWhole(ofWorld index: Int) -> MockWorldSharingReport.BuiltWholeReason? {
		let sharedWorld = shared.worlds[index]
		let topGraph = sharedWorld.topGraph
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.kind(of: $0) == .hole }) else { return .rootReachesHole }
		// The root's own declaration is on no cycle of its graph: a cycle through the root runs through a declaration that
		// builds the root's type again.
		let rootType = topGraph.scope(of: topGraph.rootDeclaration).instantiable.concreteInstantiable
		guard !(0..<Int32(topGraph.declarationCount)).contains(where: { topGraph.isOnCycle($0) && topGraph.scope(of: $0).instantiable.concreteInstantiable == rootType }) else { return .rootOnCycle }
		guard worlds[index].names != nil else { return .rootKeepsTree }
		if let reason = sharedWorld.builtWholeReason {
			return reason
		}
		// Every row the world takes, its frontier's and those they call, holds a record.
		let rowOfVariant = rows.rowOfVariantByWorld[index]
		var isVisited = [Bool](repeating: false, count: rows.rows.count)
		var pending = sharedWorld.frontierCalls.map { rowOfVariant[Int($0.sharedVariant)] }
		while let row = pending.popLast() {
			guard let row, case .success = rows.rows[Int(row)].content else { return .reachesSharedVariantThatIsNoRow }
			guard !isVisited[Int(row)] else { continue }
			isVisited[Int(row)] = true
			pending += rows.rows[Int(row)].callees.map(Optional.some)
		}
		return nil
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The columns of the shared graph, which each world's answers join (`MockWorldColumnsJoin`).
	let columns: MockWorldsColumns
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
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

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
	private let indexByMockedType: [TypeDescription: Int]
}

extension DependencyTreeGenerator {
	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`) over `graph`, the worlds of every promoted mock root, or
	/// `nil` where there is no such graph (`MockWorldsGraph`: sharing is off or the module has fewer than two mock roots).
	/// Each root left unbuilt is named here, and each root that keeps its tree where `treeMockRootsNamedFromWorld` holds the
	/// root its world names (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:join:)`).
	/// The pre-pass runs only where no root reported an error, so that every promoted root's world is one of the two.
	/// `treeRootRefusals` holds why each root that keeps its tree does, only where a test observes the roots' names from
	/// facts (`MockRootNamesFromFactsObservation`), whose report is made here.
	static func mockWorldsSharing(
		graph: MockWorldsGraph?,
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
		treeRootRefusals: [TypeDescription: UnbuiltMockRoot.Refusal],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
	) -> MockWorldsSharing? {
		guard let graph else { return nil }
		var names = [TypeDescription: UnbuiltMockRootNames]()
		for (instantiable, unbuilt) in unbuiltMockRoots {
			names[instantiable.concreteInstantiable] = unbuilt.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		}
		for (mockedType, named) in treeMockRootsNamedFromWorld {
			names[mockedType] = named.named.completeNames(of: named.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames)
		}
		let sharing = MockWorldsSharing(graph: graph, names: names)
		// Where a test compares the roots' names with those read from per-type facts, every root left unbuilt is named here.
		if let observer = MockRootNamesFromFactsObservation.observer {
			observer(MockRootNamesFromFactsReport(sharing: sharing, unbuiltMockRoots: unbuiltMockRoots, treeRootRefusals: treeRootRefusals))
		}
		return sharing
	}
}

/// The mock worlds' table, shared graph and columns (`MockWorldsTable`, `MockWorldsSharedGraph`, `MockWorldsColumns`) of a
/// module, built once from the world of every promoted mock root, in type order, before any root decides whether it
/// keeps its tree, where `NodeRecordsObservation.sharesMockWorlds` is on and the module has two mock roots or more. The
/// mock worlds' pre-pass (`MockWorldsSharing`) takes them rather than building them again, and each root's decision reads
/// its capture check from them (`sendableCaptureFound(inWorldOf:mockRoot:)`). Immutable and `Sendable`; it holds the
/// shared graph, every world's top graph and the columns for as long as `generateMockCode` keeps it.
struct MockWorldsGraph: Sendable {
	/// - Parameters:
	///   - worlds: The mocked type and world root of each promoted mock root, in any order.
	///   - declaredTypeNames: The names of the types the module sees, which the columns' erased instantiators are checked
	///     through (`MockWorldsColumns`).
	init?(worlds: [(mockedType: TypeDescription, root: ConstructionScope)], declaredTypeNames: DeclaredTypeNames) {
		guard NodeRecordsObservation.sharesMockWorlds, worlds.count >= 2 else { return nil }
		let worlds = worlds.sorted { $0.mockedType < $1.mockedType }
		let table = MockWorldsTable(worlds: worlds)
		let shared = MockWorldsSharedGraph(table: table)
		self.worlds = worlds
		self.table = table
		self.shared = shared
		columns = MockWorldsColumns(shared: shared, declaredTypeNames: declaredTypeNames)
		var indexByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			indexByMockedType[world.mockedType] = index
		}
		self.indexByMockedType = indexByMockedType
	}

	/// Whether the world of the mock root of `mockedType` finds a `Sendable` capture, its root binding what `mockRoot` says,
	/// read from its top graph and the capture column's summary at each frontier (`DeclarationsAnsweringReads`); `nil`
	/// where the graph holds no such world, builds it whole (`MockWorldsSharedGraph.World.builtWholeReason`), whose shared
	/// variants are not the world's, or a summary cannot tell (`MockWorldsCaptureColumn.Summary.capturesInside`).
	func sendableCaptureFound(inWorldOf mockedType: TypeDescription, mockRoot: DeclarationsAnsweringReads.MockRoot) -> Bool? {
		guard let index = indexByMockedType[mockedType], shared.worlds[index].builtWholeReason == nil else { return nil }
		return DeclarationsAnsweringReads(world: shared.worlds[index], shared: shared.graph, column: columns.capture, mockRoot: mockRoot, countingWorkAs: .findingMockSendableCapture)?.sendableFunctionCapturesWrapper
	}

	/// The join of the world of `mockedType`'s root, from which its decision reads its root's level, its inputs and its
	/// erased instantiators (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:join:)`).
	func join(ofMockedType mockedType: TypeDescription) -> MockWorldColumnsJoin? {
		indexByMockedType[mockedType].map { MockWorldColumnsJoin(world: shared.worlds[$0], columns: columns) }
	}

	/// Each world's mocked type and root, in type order, the table's order of worlds.
	let worlds: [(mockedType: TypeDescription, root: ConstructionScope)]
	let table: MockWorldsTable
	let shared: MockWorldsSharedGraph
	let columns: MockWorldsColumns
	private let indexByMockedType: [TypeDescription: Int]
}
