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
/// that lowers the roots. It holds the shared graph, every row's record, every world's top graph and pins for as long as
/// `generateMockCode` keeps it: one module's mock generation.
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
		rows = MockWorldsRows(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: worlds.map { $0.names?.rootBindings ?? [] })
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
		for world in worlds {
			namesByMockedType[world.mockedType] = world.names
		}
		self.namesByMockedType = namesByMockedType
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The columns of the shared graph, which each world's answers join (`MockWorldColumnsJoin`).
	let columns: MockWorldsColumns
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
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
}

extension DependencyTreeGenerator {
	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`) over `graph`, the worlds of every promoted mock root, or
	/// `nil` where there is no such graph (`MockWorldsGraph`: sharing is off or the module has fewer than two mock roots).
	/// Each root left unbuilt is named here, and each root that keeps its tree where `treeMockRootsNamedFromWorld` holds the
	/// root its world names (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:join:)`).
	/// The pre-pass runs only where no root reported an error, so that every promoted root's world is one of the two.
	static func mockWorldsSharing(
		graph: MockWorldsGraph?,
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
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
		return MockWorldsSharing(graph: graph, names: names)
	}
}

/// The mock worlds' table, shared graph and columns (`MockWorldsTable`, `MockWorldsSharedGraph`, `MockWorldsColumns`) of a
/// module, built once from the world of every promoted mock root, in type order, before any root decides whether it
/// keeps its tree, where `NodeRecordsObservation.sharesMockWorlds` is on and the module has two mock roots or more. The
/// mock worlds' pre-pass (`MockWorldsSharing`) takes them rather than building them again, and each root's decision reads
/// its capture check from them (`sendableCaptureFound(inWorldOf:mockRoot:)`). Immutable and `Sendable`; it holds the
/// shared graph, every world's top graph and a bit per shared declaration for the capture check
/// (`MockWorldsCaptureColumn`) for as long as `generateMockCode` keeps it.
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
		captureColumn = MockWorldsCaptureColumn(shared: shared.graph)
	}

	/// Whether the world of the mock root of `mockedType` finds a `Sendable` capture, its root binding what `mockRoot` says,
	/// read from its top graph and the shared variants its calls reach (`DeclarationsAnsweringReads`); `nil` where the graph
	/// holds no such world or builds it whole (`MockWorldsSharedGraph.World.builtWholeReason`), whose shared variants are
	/// not the world's.
	func sendableCaptureFound(inWorldOf mockedType: TypeDescription, mockRoot: DeclarationsAnsweringReads.MockRoot) -> Bool? {
		guard let index = indexByMockedType[mockedType], shared.worlds[index].builtWholeReason == nil else { return nil }
		return DeclarationsAnsweringReads(world: shared.worlds[index], shared: shared.graph, column: captureColumn, mockRoot: mockRoot, countingWorkAs: .findingMockSendableCapture).sendableFunctionCapturesWrapper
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
	/// Whether each shared declaration opens a `@Sendable` function, itself or beneath it, which each world's capture check
	/// reads at its frontier.
	let captureColumn: MockWorldsCaptureColumn
	private let indexByMockedType: [TypeDescription: Int]
}
