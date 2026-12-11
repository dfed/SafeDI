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
/// (`MockWorldsSharing.reasonOwnGraphIsBuiltWhole(of:)`), whether or not the table shares its calls into the shared graph,
/// which only the layout's rounds tell; every other root is named from its world built whole
/// (`UnbuiltMockRoot.namedFromWorld(_:flatParameterMockDefaults:declaredTypeNames:scansForErasedInstantiators:foreignPublicMockTypes:join:worldsBuiltWhole:recordFacts:)`).
/// Its refusals are decided before any facts are built for the root: a public mock and a check of its tree from its
/// promotion, an erased instantiator from one pass over the graphs, which, where it finds one, names every root from its
/// world built whole (`init(graphs:scansForErasedInstantiators:)` is `nil`), and its tree's names from its top graph,
/// each frontier answering for its shared subtree (`TypeFactsGraph.FrontierRows.TreeNames`). Where the mocks call their
/// types' homes, a root the facts say may be one call of its own type's home (`MockWorldsCandidacies`) and whose reach
/// in the rows graph refuses nothing (`MockTreeNamesFromWorld.RowsReach.reachesBeforeNames(of:from:)`) is not named here,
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
		nameListReader = MockWorldsTreeNameListReader(lists: graphs.shared.treeNameLists, fillTreeNamesByCall: graphs.fillTreeNamesByCall, callParts: graphs.callParts)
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
		if candidacy == .candidate, case let .declaration(declaration, in: rows, treeNames: _)? = candidacies?.rowsDeclaration(of: promoted), reachesBeforeNames(of: promoted.instantiable, rows: rows, from: declaration) {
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
			// What only the calls of other modules' public mocks pass, which the root's world built whole reads as well: a call
			// built inside a `@Sendable` function is passed `nil` and `mock()` takes no override of it.
			surfacedByPublicMockCalls: promoted.surfacedByPublicMockCalls,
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

	/// Whether the root of `instantiable`, from `declaration` in the rows graph, answers its reach before names
	/// (`MockTreeNamesFromWorld.RowsReach.reachesBeforeNames(of:from:)`), from the reach the module folds once over the
	/// rows graph for every root that asks.
	private mutating func reachesBeforeNames(of instantiable: Instantiable, rows: TypeFactsGraph, from declaration: DeclarationID) -> Bool {
		var reach = rowsReach ?? MockTreeNamesFromWorld.RowsReach(world: rows)
		rowsReach = nil
		defer { rowsReach = reach }
		return reach.reachesBeforeNames(of: instantiable, from: declaration)
	}

	private let candidacies: MockWorldsCandidacies?
	/// The rows graph's reach, folded as the candidates ask for it, the candidacies' one rows graph's.
	private var rowsReach: MockTreeNamesFromWorld.RowsReach?
	/// The rows graph's union facts, folded once, where the first candidate's world builds a type another module's public
	/// mock is of.
	private var rowsUnionFacts: TypeFactsGraph.UnionFacts?
	private let indexByMockedType: [TypeDescription: Int]
	private var nameListReader: MockWorldsTreeNameListReader?
}
