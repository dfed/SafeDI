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
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`), though its lowering still reads the names its walk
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

	/// - Parameter worlds: Every mock root's world, in the order the module lowers its mock roots.
	init(worlds: [World]) {
		let table = MockWorldsTable(worlds: worlds.map { (mockedType: $0.mockedType, root: $0.root) })
		let shared = MockWorldsSharedGraph(table: table)
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		self.worlds = worlds
		self.shared = shared
		rows = MockWorldsRows(shared: shared, namesByWorld: worlds.map { $0.names?.names }, rootBindingsByWorld: worlds.map { $0.names?.rootBindings ?? [] })
		columns = MockWorldsColumns(shared: shared)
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
		var worldByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			namesByMockedType[world.mockedType] = world.names
			worldByMockedType[world.mockedType] = index
		}
		self.namesByMockedType = namesByMockedType
		self.worldByMockedType = worldByMockedType
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
	/// The columns of the shared graph (`MockWorldsColumns`), folded once for the module, which each world joins with its
	/// top graph.
	let columns: MockWorldsColumns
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

	/// The fulfillers the declarations of `mockedType`'s world need imported, joined from its top graph and its frontiers'
	/// columns (`MockWorldColumnsJoin.fulfillers`), `nil` for a type with no world here.
	func fulfillers(ofMockedType mockedType: TypeDescription) -> Set<FulfillerImports.Fulfiller>? {
		worldByMockedType[mockedType].map { MockWorldColumnsJoin(world: shared.worlds[$0], columns: columns).fulfillers }
	}

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
	/// Each world's position in `worlds` and in the shared graph's worlds, by mocked type.
	private let worldByMockedType: [TypeDescription: Int]
}

extension DependencyTreeGenerator {
	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`), or `nil` where `NodeRecordsObservation.sharesMockWorlds`
	/// is off or the module has fewer than two mock roots. The worlds are the roots left unbuilt, each named here, and the
	/// roots that keep their trees, each with its tree's world root, named here where `treeMockRootsNamedFromWorld` holds
	/// the root its world names (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`), in type order, the order
	/// the module lowers its mock roots.
	static func mockWorldsSharing(
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeWorldRootsByType: [TypeDescription: ConstructionScope],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
	) -> MockWorldsSharing? {
		guard NodeRecordsObservation.sharesMockWorlds, unbuiltMockRoots.count + treeWorldRootsByType.count >= 2 else { return nil }
		var worlds = unbuiltMockRoots.map { instantiable, unbuilt in
			MockWorldsSharing.World(mockedType: instantiable.concreteInstantiable, root: unbuilt.worldRoot.scope, names: unbuilt.completeNames(of: instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames))
		}
		for (mockedType, root) in treeWorldRootsByType {
			let names = treeMockRootsNamedFromWorld[mockedType].map { $0.named.completeNames(of: $0.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
			worlds.append(MockWorldsSharing.World(mockedType: mockedType, root: root, names: names))
		}
		return MockWorldsSharing(worlds: worlds.sorted { $0.mockedType < $1.mockedType })
	}
}
