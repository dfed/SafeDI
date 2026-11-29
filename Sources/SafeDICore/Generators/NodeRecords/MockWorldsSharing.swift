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
/// that lowers the roots. It holds the shared graph, every row's record, every world's top graph and pins, and a bit per
/// shared declaration for the capture check (`MockWorldsCaptureColumn`), for as long as `generateMockCode` keeps it: one
/// module's mock generation.
struct MockWorldsSharing: Sendable {
	/// One mock root's world, as the pre-pass is handed it.
	struct World: Sendable {
		let mockedType: TypeDescription
		/// The root of the world (`MockWorldRoot.scope`).
		let root: ConstructionScope
		/// The root's complete names, or `nil` for a root that keeps its generator tree and its world does not name.
		let names: UnbuiltMockRootNames?
	}

	/// The worlds' table and shared graph, built before any world is named: the module's `Sendable` configurations, which
	/// a root's names read, are folded over its shared graph (`TypeFactsSendableConfigurations(worlds:)`). Held by the
	/// pre-pass once it is made (`shared`), so for as long as the pre-pass.
	struct Graph: Sendable {
		/// Every mock root's mocked type and world root (`MockWorldRoot.scope`), in the order the module lowers its mock
		/// roots.
		let worlds: [(mockedType: TypeDescription, root: ConstructionScope)]
		let table: MockWorldsTable
		let shared: MockWorldsSharedGraph

		init(worlds: [(mockedType: TypeDescription, root: ConstructionScope)]) {
			self.worlds = worlds
			table = MockWorldsTable(worlds: worlds)
			shared = MockWorldsSharedGraph(table: table)
		}
	}

	/// - Parameters:
	///   - graph: The worlds' table and shared graph.
	///   - names: Each world's complete names, in the order of `graph`'s worlds; `nil` for a root that keeps its generator
	///     tree and its world does not name.
	init(graph: Graph, names: [UnbuiltMockRootNames?]) {
		let table = graph.table
		let shared = graph.shared
		rootTableDeclarations = (0..<table.worldCount).map(table.rootDeclaration(ofWorld:))
		let worlds = zip(graph.worlds, names).map { world, names in
			World(mockedType: world.mockedType, root: world.root, names: names)
		}
		self.worlds = worlds
		self.shared = shared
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
		var worldIndexByMockedType = [TypeDescription: Int]()
		for (index, world) in worlds.enumerated() {
			namesByMockedType[world.mockedType] = world.names
			worldIndexByMockedType[world.mockedType] = index
		}
		self.namesByMockedType = namesByMockedType
		self.worldIndexByMockedType = worldIndexByMockedType
		captureColumn = MockWorldsCaptureColumn(shared: shared.graph)
	}

	/// Every world, in the order the module lowers its mock roots.
	let worlds: [World]
	/// The worlds' shared graph.
	let shared: MockWorldsSharedGraph
	/// The rows of the shared graph, made with each world's names.
	let rows: MockWorldsRows
	/// Each world's root by its table ID, which a shared declaration's parent names (`MockWorldsSharedGraph.Parent.top`).
	let rootTableDeclarations: [Int32]
	/// What each world pins (`TypeFactsMockRootPins`), from its top graph and the mock worlds' pin columns
	/// (`MockWorldsPinColumns`), in the order of `worlds`. Read today only where a test observes the sharing, which
	/// compares it with the world built whole.
	let pinsByWorld: [TypeFactsMockRootPins]

	/// Whether each shared declaration opens a `@Sendable` function, itself or beneath it, which each world's capture check
	/// reads at its frontier.
	let captureColumn: MockWorldsCaptureColumn

	/// The complete names of the root of `mockedType`'s world, `nil` for a root that keeps its generator tree and its world
	/// does not name.
	func names(ofMockedType mockedType: TypeDescription) -> UnbuiltMockRootNames? {
		namesByMockedType[mockedType]
	}

	/// Whether the world of the mock root of `mockedType` finds a `Sendable` capture, its root binding what `mockRoot` says,
	/// read from its top graph and the shared variants its calls reach (`DeclarationsAnsweringReads`); `nil` where the
	/// pre-pass holds no such world or builds it whole (`MockWorldsSharedGraph.World.builtWholeReason`), whose shared
	/// variants are not the world's.
	func sendableCaptureFound(inWorldOf mockedType: TypeDescription, mockRoot: DeclarationsAnsweringReads.MockRoot) -> Bool? {
		guard let index = worldIndexByMockedType[mockedType], shared.worlds[index].builtWholeReason == nil else { return nil }
		return DeclarationsAnsweringReads(world: shared.worlds[index], shared: shared.graph, column: captureColumn, mockRoot: mockRoot, countingWorkAs: .findingMockSendableCapture).sendableFunctionCapturesWrapper
	}

	private let namesByMockedType: [TypeDescription: UnbuiltMockRootNames]
	private let worldIndexByMockedType: [TypeDescription: Int]
}

extension DependencyTreeGenerator {
	/// The table and shared graph of the mock worlds' pre-pass of a module (`MockWorldsSharing.Graph`), or `nil` where
	/// `NodeRecordsObservation.sharesMockWorlds` is off or the module has fewer than two mock roots. The worlds are the roots
	/// left unbuilt and the roots that keep their trees, each with its tree's world root, in type order, the order the
	/// module lowers its mock roots.
	static func mockWorldsSharedGraph(
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeWorldRootsByType: [TypeDescription: ConstructionScope],
	) -> MockWorldsSharing.Graph? {
		guard NodeRecordsObservation.sharesMockWorlds, unbuiltMockRoots.count + treeWorldRootsByType.count >= 2 else { return nil }
		var worlds = unbuiltMockRoots.map { instantiable, unbuilt in
			(mockedType: instantiable.concreteInstantiable, root: unbuilt.worldRoot.scope)
		}
		for (mockedType, root) in treeWorldRootsByType {
			worlds.append((mockedType: mockedType, root: root))
		}
		return MockWorldsSharing.Graph(worlds: worlds.sorted { $0.mockedType < $1.mockedType })
	}

	/// The mock worlds' pre-pass of a module (`MockWorldsSharing`) over the worlds' `graph`: each root left unbuilt is named
	/// here, and each root that keeps its tree is named here where `treeMockRootsNamedFromWorld` holds the root its world
	/// names (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:foreignPublicMockTypes:)`), with
	/// the module's `sendableConfigurationTypeNames`, folded over `graph`'s shared graph.
	static func mockWorldsSharing(
		over graph: MockWorldsSharing.Graph,
		unbuiltMockRoots: [(instantiable: Instantiable, unbuilt: UnbuiltMockRoot)],
		treeMockRootsNamedFromWorld: [TypeDescription: (instantiable: Instantiable, named: UnbuiltMockRoot)],
		cycleEdges: Set<ScopeGenerator.CycleEdge>,
		sendableConfigurationTypeNames: Set<String>,
	) -> MockWorldsSharing {
		var namedByType = treeMockRootsNamedFromWorld
		for (instantiable, unbuilt) in unbuiltMockRoots {
			namedByType[instantiable.concreteInstantiable] = (instantiable: instantiable, named: unbuilt)
		}
		return MockWorldsSharing(graph: graph, names: graph.worlds.map { world in
			namedByType[world.mockedType].map { $0.named.completeNames(of: $0.instantiable, cycleEdges: cycleEdges, sendableConfigurationTypeNames: sendableConfigurationTypeNames) }
		})
	}
}
