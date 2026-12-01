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

/// The naming of the mock roots left unbuilt whose worlds the mock worlds' pre-pass can decide clean before any root is
/// named, from each world's top graph, where the module shares its mock worlds (`MockWorldsGraph`). A root is
/// such a root where its world's own graph holds no hole and no cycle through its root
/// (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`) and the table shares its calls into the shared graph
/// (`MockWorldsSharedGraph.World.builtWholeReason` is `nil`); every other root is named from its world built whole
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`).
/// Its refusals are decided before any facts are built for the root: a public mock and a check of its tree from its
/// promotion, an erased instantiator from one pass over the graphs, which, where it finds one, names every root from its
/// world built whole (`init(graphs:scansForErasedInstantiators:)` is `nil`), and its tree's names from its top graph,
/// each frontier answering for its shared subtree (`TypeFactsGraph.FrontierRows.TreeNames`). Where the mocks call their
/// types' homes, a root the facts say may be one call of its own type's home (`MockWorldsCandidacies`) and whose reach
/// refuses nothing (`MockTreeNamesFromWorld.reachesBeforeNames(of:world:)`) is not named here: it is made before names
/// (`UnbuiltMockRoot.beforeNames(_:worldRoot:topGraph:flatParameterMockDefaults:foreignPublicMockTypesBuiltInline:)`),
/// and named only where its world is laid out (`MockWorldsSharing`).
/// It holds the graphs, the candidacies and the module's one reader of the names beneath the frontiers, for as long as
/// `generateMockCode` names its roots.
struct MockWorldsTopGraphNaming {
	/// `nil` where the module shares no mock worlds, or where `scansForErasedInstantiators` says some world holds an erased
	/// instantiator whose first generic argument is not the forwarded properties of the type it builds.
	init?(graphs: MockWorldsGraph?, scansForErasedInstantiators: Bool) {
		guard let graphs, !scansForErasedInstantiators else { return nil }
		self.graphs = graphs
		candidacies = MockWorldsCandidacies(graphs: graphs, scansForErasedInstantiators: scansForErasedInstantiators)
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
	mutating func named(_ promoted: DependencyTreeGenerator.PromotedMockRoot, flatParameterMockDefaults: [TypeDescription: ScopeGenerator.FlatParameterMockDefault], foreignPublicMockTypes: Set<TypeDescription>) -> UnbuiltMockRoot.Outcome? {
		guard let index = indexByMockedType[promoted.instantiable.concreteInstantiable] else { return nil }
		let sharedWorld = graphs.standInWorld(ofWorld: index)
		guard MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of: sharedWorld) == nil, sharedWorld.builtWholeReason == nil, let topGraph = graphs.topGraph(ofWorld: index) else { return nil }
		let foreignPublicMockTypesBuiltInline: Set<TypeDescription> = foreignPublicMockTypes.isEmpty ? [] : Set(topGraph.unionFacts().typesBeneath.columns(inRow: 0).compactMap { type in
			foreignPublicMockTypes.contains(topGraph.typeTable[Int(type)]) ? topGraph.typeTable[Int(type)] : nil
		})
		let worldRoot = MockWorldRoot(scope: promoted.worldRoot, receivesPassedNil: promoted.receivesPassedNil)
		// A candidate is named only once its world is laid out.
		if candidacies?.beforeNames(of: promoted)?.isCandidate == true, MockTreeNamesFromWorld.reachesBeforeNames(of: promoted.instantiable, world: topGraph) {
			return .leftUnbuilt(UnbuiltMockRoot.beforeNames(promoted.instantiable, worldRoot: worldRoot, topGraph: topGraph, flatParameterMockDefaults: flatParameterMockDefaults, foreignPublicMockTypesBuiltInline: foreignPublicMockTypesBuiltInline))
		}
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

	private let graphs: MockWorldsGraph
	private let candidacies: MockWorldsCandidacies?
	private let indexByMockedType: [TypeDescription: Int]
	private var nameListReader: MockWorldsTreeNameListReader?
}
