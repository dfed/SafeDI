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

extension TypeFactsGraph {
	/// A call into the mock worlds' shared graph from a mock world's own graph, by value, since the two graphs number
	/// their reads, labels, properties and answers apart: the declaration called, the family and `@Sendable` mark of the
	/// caller's call, and the key the call hands each read of the declaration from above. The shared graph interns each
	/// key as its own (`init(roots:forMockGeneration:mockRootNames:seeds:)`).
	struct Seed: Hashable, Sendable {
		/// A read by value: its channel, and the label it asks about where it asks about one.
		struct Read: Hashable, Sendable {
			let channel: ReadChannel
			let label: String?
		}

		/// A key that names an answer, by value: its text and what the answers fold reads of it.
		struct Answer: Hashable, Sendable {
			let text: String
			let isBeingBuilt: Bool
			let isMadeAgain: Bool
			/// The declared kind's position among `Property.PropertyType.allCases`, which is not `Sendable`.
			let kindPosition: Int
			/// The declaration that answers, `nil` for an answer of none.
			let property: Property?
			let isInReadForm: Bool

			var kind: Property.PropertyType {
				Property.PropertyType.allCases.first { OnlyIfAvailableForm.position(of: $0) == kindPosition } ?? .constant
			}
		}

		/// A read's key: one of the keys that name no answer (none, and the optional parameters' keys), or an answer's.
		enum Key: Hashable, Sendable {
			case parameter(Int32)
			case answer(Answer)
		}

		struct Entry: Hashable, Sendable {
			let read: Read
			let key: Key
		}

		/// The outcome the caller's graph found for one read of the variant it calls (`TypeFactsOutcomes`), by its form
		/// alone: a statement of the caller's root body is the statement that binds the read's label in the answer its key
		/// names, whichever world's root it is, so two worlds whose roots each bind it offer one statement.
		struct Outcome: Hashable, Sendable {
			let form: TypeFactsOutcome

			/// The class the shared graph's variants are told apart by (`TypeFactsVariants.OfferedClass`).
			var offeredClass: TypeFactsVariants.OfferedClass {
				switch form {
				case .none:
					.nothing
				case .captured, .readBeforeSendableFunction:
					.rootStatement
				case .parameter:
					.parameter
				case .keysVariant:
					.unclassed
				}
			}
		}

		let declaration: TypeFactsDeclaration
		let family: VariantFamily
		let buildsInSendableFunction: Bool
		/// One entry per read of the declaration from above, in the caller's read order.
		let keys: [Entry]
		/// One outcome per entry of `keys`.
		let outcomes: [Outcome]
	}

}

extension TypeFactsGraph {
	/// A frontier's rows: what a declaration of the shared graph's subtree reads from above it and holds beneath it, by
	/// value, which a mock world's top graph, holding the declaration as a leaf, takes as its own (`init(topOf:…)`). Each
	/// row is the one the shared graph computed, after the declarations of the subtree hid what they hide.
	struct FrontierRows: Sendable {
		/// A form of a label the subtree reads only if available from above.
		struct FormRead: Hashable, Sendable {
			let label: String
			/// The kind's position among `Property.PropertyType.allCases`, which is not `Sendable`.
			let kindPosition: Int
		}

		let required: [Property]
		let onlyIfAvailable: [Property]
		let onlyIfAvailableUnwrappedIncludingRequired: [Property]
		let requiredAliasFulfilling: [Property]
		let typesBeneath: [TypeDescription]
		let typesDeclaredEscaping: [TypeDescription]
		let reads: [Seed.Read]
		let formsRead: [FormRead]
		/// Whether the declaration builds a child with an override of its own, which makes its override a configuration
		/// (`NodeRecords.buildsMockChildWithOverride(_:in:)`): a fact of the shared graph, which every world's top graph,
		/// holding the declaration as a leaf, reads rather than its own empty edges.
		let buildsMockChildWithOverride: Bool
		/// What a mock root's tree names (`MockTreeNamesFromWorld.treeNames(of:world:declarationVisits:nameListReader:answersPublicMockRoot:)`) read of the
		/// declaration's subtree, the declaration itself included, which the shared graph computes once for every world
		/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:declarationVisits:)`): empty in the shared graph's own
		/// rows, which are made before it, and set on the rows each top graph takes (`MockWorldsSharedGraph`).
		var treeNames = TreeNames()

		/// What a mock root's tree names read beneath a frontier: the uncovered dependencies and the properties bound to `nil`
		/// by value, as the frontier's other rows are held, each of a subtree's facts that a declaration above the frontier
		/// can change a flag the top graph's walk joins with what it finds above, so that no world walks the subtree again;
		/// and the builder function names and declared labels by reference, through the frontier's shared declaration
		/// (`MockWorldsTreeNameLists`), since a union over the subtree is all a root reads of them. The by-value rows are
		/// still a copy of the subtree's per shared declaration, which grows with the declarations times the uncovered
		/// dependencies beneath each.
		struct TreeNames: Sendable {
			/// One dependency the subtree instantiates that no child builds, by property, at the first declaration of the
			/// subtree that leaves it uncovered in the tree's walk (generation order, depth first).
			struct UncoveredDependency: Sendable {
				let dependency: Dependency
				/// Whether a declaration of the subtree on a path from the frontier to a declaration that leaves the dependency
				/// uncovered, the frontier included and that declaration left out, declares its label. A declaration above the
				/// frontier that declares it hides it too, which the top graph's walk adds.
				var isHiddenBeneath: Bool
				/// Whether some declaration that leaves the dependency uncovered is reached from the frontier through a child
				/// built in a `@Sendable` builder function. The top graph's walk adds the frontier's own state.
				var isInstantiatedInSendableFunctionBeneath: Bool
				/// The types of the declarations that leave the dependency uncovered, each once, in the order a walk from the
				/// frontier in declaration order first meets them.
				var creatingTypes: [TypeDescription]
			}

			/// Every dependency the subtree leaves uncovered, each property once, in the order the tree's walk from the
			/// frontier first meets it.
			var uncoveredDependencies = [UncoveredDependency]()
			/// The properties nothing fulfills that the declarations reached from the frontier outside every `@Sendable`
			/// builder function bind to `nil`, the frontier's own first, each once, in the tree's walk's order.
			var unavailablePropertiesOutsideSendableFunctions = [Property]()
			/// The declaration's position in the mock worlds' shared graph built for its rows, from which a root's tree names
			/// read the names of the builder functions beneath the frontier and the labels those functions declare, as a union
			/// over the shared graph's built edges (`MockWorldsTreeNameListReader`), never a copy of the subtree's names.
			/// `nil` in the shared graph's own rows, which are made before it.
			var sharedDeclaration: DeclarationID?
		}

		/// The labels and read sets of the required receives beneath the declaration, down to a declaration of each label,
		/// as the mock worlds' pin columns fold them (`MockWorldsPinColumns`): what a world's pins meet beneath its frontier.
		/// Empty in the shared graph's own rows; the top graphs are handed them with the rows.
		var requiredSetsBeneath = [MockWorldsPinColumns.RequiredSet]()
	}

}

/// The mock worlds' shared graph: one `TypeFactsGraph` over the shareable declarations (`MockWorldsTable`) the module's
/// mock worlds call into, rooted at each world's frontier in turn, whose variants start from the worlds' calls into it
/// (`TypeFactsGraph.Seed`), so a body two worlds call with one key is one variant. It pins nothing and holds no place,
/// which the table's exclusions make true of every declaration in it, so it conforms as any world's graph does
/// (`NodeRecordSources`), with one root per seed.
///
/// Each world is built as a top graph (`TypeFactsGraph.init(topOf:forMockGeneration:frontierRows:)`): its own
/// declarations, and its frontier as leaves whose rows the shared graph gives by value. The shared graph is built once,
/// with no seed, for its rows, which no seed changes and which the top graphs need; its variants and outcomes are then
/// found again from the calls the top graphs make into it, over the same columns, in rounds of worlds
/// (`addWorlds(_:)`, `TypeFactsGraph.SeededRounds`), the facts joined over every world made once, after the last round
/// (`finishJoinedFacts()`). The build grows with the shared declarations, and each round with the declarations its worlds
/// reach, but for the outcomes, which each round finds again for every variant so far (counted,
/// `GenerationWork.Step.findingSharedGraphOutcomes`). The mock worlds' pin columns
/// (`MockWorldsPinColumns`) are folded once, over the build, and handed to the top graphs with the rows.
///
/// Per world it keeps the top graph, the calls the world makes into the shared graph, each from a variant of a frontier
/// of the top graph to the shared variant it lands on, and, for each shared declaration the world reaches, the parents
/// the world reaches it through, in the world's order: a top declaration by its table ID, a shared one by its position
/// in the shared graph.
///
/// Built only where a module shares its mock worlds. It holds the shared graph, the top graph of each world a reader
/// before the rounds or a round asked for, and the added worlds' calls and parents for as long as `generateMockCode` keeps
/// it: one run's mock generation; and what a top graph is built from (each frontier's rows, made with the build,
/// `init(table:recordFacts:)`, so what they read of the build with no seed dies there, and the record facts of every
/// declaration of the table, frozen) only until the last round (`finishJoinedFacts()`), after which a stand-in makes it
/// again (`rebuiltTopGraphInputs()`). A world's top graph is made only where a round adds the world or a reader before the rounds
/// asks for it, each batch asked for at once on tasks of their own (`makeTopGraphs(ofWorlds:)`), and a round takes the one
/// made before rather than making it again. No top graph is made for a world left out of the rows, but where a test's
/// oracle or report stands in for one (`standInWorld(ofWorld:)`).
struct MockWorldsSharedGraph: Sendable {

	/// What a world's top graph is built from (`builtTopGraph(ofWorld:from:)`), made once with the build and held until the
	/// last round (`finishJoinedFacts()`), so that a top graph is made only for a world a round or a reader asks for: the table, each
	/// world's own declarations, the build with no seed, each frontier's rows by its node there (`nil` for a node no world's
	/// frontier is), the facts of every record of the table and its call's dispatchers, frozen, and the parents' fold.
	/// `Sendable`, so each world's top graph is built on a task of its own.
	private struct TopGraphInputs: Sendable {
		let table: MockWorldsTable
		let topByWorld: [Set<Int32>]
		let unseeded: TypeFactsGraph
		let frontierRowsByNode: [TypeFactsGraph.FrontierRows?]
		let recordFacts: TypeFactsRecordFacts.ByRecord.Frozen
		let parentsFold: MockWorldsSharedParentsFold
	}

	/// A node of a world walked whole across its top graph and the shared graph: a node of either, by its position there.
	private enum WorldNode: Hashable, Sendable {
		case top(Int)
		case shared(Int)
	}

	/// The shared declarations a world reaches, each with its parents in the world's order of edges, and each declaration
	/// the world keeps top that a shared one builds, with its parents (`parentsInWalkOrder(topGraph:isFrontier:shared:table:top:)`).
	typealias ParentsInWalkOrder = (shared: [(declaration: Int32, parents: [Parent])], topBeneathShared: [Int32: [Parent]])

	/// The shared declarations the world reaches, in the order the world built whole first reaches them, each with its
	/// parents in the world's order of edges: the world's walk, taking a top declaration's edges from its top graph and a
	/// shared one's from the shared graph, which the world built whole walks alike, since a declaration's edges are its
	/// scope's (`TypeFactsDeclaration.edges`). Beside them, each declaration the world keeps top that a shared one
	/// builds (a child of the root the shared graph builds too), by its position in the shared graph, with its parents in
	/// the world. The walk dies with the call.
	///
	/// A walk of the world's whole reach: generation asks it only where the order of a declaration's parents decides an
	/// answer (`MockWorldSharedParents`), which a shape whose top declaration built in a `@Sendable` function builds a
	/// declaration of several parents reaches; the oracles and the reports read it of every world they compare
	/// (`World.parentsInWalkOrder(in:)`).
	static func parentsInWalkOrder(topGraph: TypeFactsGraph, isFrontier: [Bool], shared: TypeFactsGraph, table: MockWorldsTable, top: Set<Int32>) -> ParentsInWalkOrder {
		let walk = OrderedGraph(root: WorldNode.top(0)) { node in
			switch node {
			case let .top(index):
				topGraph.graph.edges(from: index).compactMap { target in
					isFrontier[Int(target)] ? shared.graph.index(of: topGraph.graph.nodes[Int(target)]).map(WorldNode.shared) : .top(Int(target))
				}
			case let .shared(index):
				// A declaration the world keeps top is one node of the world, reached from wherever its parents are.
				shared.graph.edges(from: index).compactMap { target in
					let declaration = shared.graph.nodes[Int(target)]
					return table.declarationID(of: declaration).map(top.contains) ?? false ? topGraph.graph.index(of: declaration).map(WorldNode.top) : .shared(Int(target))
				}
			}
		}
		var parentsByNode = [[Parent]](repeating: [], count: walk.nodes.count)
		for (index, node) in walk.nodes.enumerated() {
			let parent: Parent = switch node {
			case let .top(topIndex):
				.top(table.declarationID(of: topGraph.graph.nodes[topIndex]) ?? -1)
			case let .shared(sharedIndex):
				.shared(Int32(sharedIndex))
			}
			for target in walk.edges(from: index) {
				parentsByNode[Int(target)].append(parent)
			}
		}
		var topBeneathShared = [Int32: [Parent]]()
		let sharedParents: [(declaration: Int32, parents: [Parent])] = walk.nodes.enumerated().compactMap { index, node in
			switch node {
			case let .top(topIndex):
				if parentsByNode[index].contains(where: \.isShared), let sharedIndex = shared.graph.index(of: topGraph.graph.nodes[topIndex]) {
					topBeneathShared[Int32(sharedIndex)] = parentsByNode[index]
				}
				return nil
			case let .shared(sharedIndex):
				return (Int32(sharedIndex), parentsByNode[index])
			}
		}
		return (sharedParents, topBeneathShared)
	}

	/// What a world's top graph answers of the parents of a declaration the world reaches through a parent of the shared
	/// graph too (`TypeFactsGraph.parentsAcrossSharedGraph`), which the top graph's own parents lack: the questions a
	/// record's making and a world's refusals ask of a declaration's parents (`NodeRecordSources`), answered over every
	/// parent the world reaches it through, as the world built whole answers them. A shared parent is built beneath a
	/// root's child at the nearest (`MockWorldsTable`), never by the root, so it captures no local of its own.
	struct ParentsAcrossSharedGraph: Sendable {
		let count: Int
		let isBuiltByRootAlone: Bool
		let isSentToActor: Bool
		var firstParentCapturesOverridesLocal = false
	}

	/// Sets the answers of `topGraph`'s declarations that the world reaches through a parent of the shared graph too: each
	/// frontier a shared declaration builds, and each declaration the world keeps top that a shared one builds, from the
	/// parents the world reaches it through (`MockWorldSharedParents`), asked of each frontier and top declaration of the
	/// world, which reads above a declaration only what the fold does not answer. Once per world, before any record is made
	/// of it; a declaration whose parents are all top keeps the top graph's answers.
	private static func answerParentsAcrossSharedGraph(
		in topGraph: inout TypeFactsGraph,
		frontiers: [(topNode: Int32, sharedNode: Int32)],
		isFrontier: [Bool],
		parents: MockWorldSharedParents,
		topDeclarationByTableID: [Int32: DeclarationID],
	) {
		var parentsByTopNode = [(topNode: Int32, parents: [Parent])]()
		for (topNode, sharedNode) in frontiers {
			let frontierParents = parents.parents(ofShared: sharedNode)
			guard frontierParents.contains(where: \.isShared) else { continue }
			parentsByTopNode.append((topNode, frontierParents))
		}
		for topNode in isFrontier.indices where !isFrontier[topNode] {
			guard let topParents = parents.parents(ofTopDeclaration: Int32(topNode)) else { continue }
			parentsByTopNode.append((Int32(topNode), topParents))
		}
		guard !parentsByTopNode.isEmpty else { return }
		let rootTableID = topDeclarationByTableID.first { $0.value == topGraph.rootDeclaration }?.key
		var answers = [ParentsAcrossSharedGraph?](repeating: nil, count: topGraph.declarationCount)
		for (topNode, nodeParents) in parentsByTopNode {
			answers[Int(topNode)] = ParentsAcrossSharedGraph(
				count: nodeParents.count,
				isBuiltByRootAlone: nodeParents.allSatisfy { $0 == rootTableID.map(Parent.top) },
				isSentToActor: nodeParents.contains(where: parents.isActorBuiltWithInitializer),
			)
		}
		topGraph.parentsAcrossSharedGraph = answers
		// Whether the first parent captures its local reads that parent's own answers, so it is asked once those are set.
		let answeredGraph = topGraph
		for (topNode, nodeParents) in parentsByTopNode {
			answers[Int(topNode)]?.firstParentCapturesOverridesLocal = parents.firstParentCapturesOverridesLocal(ofTopNode: topNode, parents: nodeParents, in: answeredGraph)
		}
		topGraph.parentsAcrossSharedGraph = answers
	}

	/// A parent a world reaches a shared declaration through: a declaration of its own graph, by its table ID, or one of
	/// the shared graph, by its position there.
	enum Parent: Hashable, Sendable {
		case top(Int32)
		case shared(Int32)

		/// Whether the parent is a declaration of the shared graph.
		var isShared: Bool {
			switch self {
			case .top: false
			case .shared: true
			}
		}
	}

	/// A call a world's top declaration makes into the shared graph: the world's calling variant and the index of its
	/// edge, the variant of the frontier the call is in the top graph, and the shared variant the call's seed is.
	struct FrontierCall: Hashable, Sendable {
		let caller: Int32
		let edgeIndex: Int
		let frontierVariant: Int32
		let sharedVariant: Int32
	}

	/// What one world takes from the shared graph.
	struct World: Sendable {
		/// The world's own graph, whose frontier's variants are its calls into the shared graph.
		let topGraph: TypeFactsGraph
		/// Each frontier of the top graph, a leaf there, with its node in the shared graph, in the top graph's node order,
		/// which is the order the world's walk first reaches its declarations: every reader of a world's frontiers reads them
		/// here or from `isFrontier`. A frontier's parents are its edges' sources in `topGraph`, and the world's calls through
		/// those edges are `frontierCalls`.
		let frontiers: [(topNode: Int32, sharedNode: Int32)]
		/// Whether each node of `topGraph` is a frontier, by node, computed once with the top graph.
		let isFrontier: [Bool]
		/// The world's calls into the shared graph, in its variants' order, each variant's in edge order.
		let frontierCalls: [FrontierCall]
		/// The declarations the world keeps in its own graph, by the table's IDs.
		let top: Set<Int32>
		/// The declaration of `topGraph` each parent `.top` names, by its table ID.
		let topDeclarationByTableID: [Int32: DeclarationID]
		/// Why the shared graph's facts cannot stand for the world's, so that it is built whole, or `nil` where they can.
		let builtWholeReason: MockWorldSharingReport.BuiltWholeReason?

	}

	/// The shared graph: with no seed before the first round, the worlds added so far after each, and with the facts
	/// joined over them once `finishJoinedFacts()` ran.
	private(set) var graph: TypeFactsGraph
	/// Every world of the table, by its index there, once `finishJoinedFacts()` ran after rounds that added every one;
	/// empty before, and empty for good where a world was never added, so no reader indexes a partial set by world. A
	/// caller that adds only some worlds reads `worldSlots`.
	private(set) var worlds = [World]()
	/// Each world's top graph, calls and parents, by its index in the table: `nil` for a world no round added.
	private(set) var worldSlots: [World?]
	/// Each world's top graph a reader before the rounds made (`makeTopGraphs(ofWorlds:)`), its parents answered, by its
	/// index in the table, which a round that adds the world takes into its slot, sharing its storage; `nil` for a world no
	/// one asked for and for a world a round took it from.
	private var topGraphsBeforeRounds: [TypeFactsGraph?]
	/// What each world's top graph is built from (`TopGraphInputs`), held until the last round: `nil` once
	/// `finishJoinedFacts()` ran.
	private var topGraphInputs: TopGraphInputs?
	/// The table the worlds are of.
	let table: MockWorldsTable
	/// The declarations each world keeps in its own graph, by the table's IDs, in the table's order of worlds.
	private let topByWorld: [Set<Int32>]
	/// The build with no seed, which each round starts from and whose rows the top graphs take.
	private let unseeded: TypeFactsGraph
	private let pinColumns: MockWorldsPinColumns
	/// What the parents of each shared declaration answer in every world (`MockWorldsSharedParentsFold`).
	let parentsFold: MockWorldsSharedParentsFold
	/// The rounds so far, `nil` once the joined facts are made.
	private var rounds: TypeFactsGraph.SeededRounds?
	/// How many seeds the rounds so far added.
	private var seedCount = 0
	/// How many declarations the one pass that computes what a root's tree names read beneath each shared declaration
	/// visited (`TypeFactsGraph.FrontierRows.TreeNames`): one per shared declaration, however many worlds reach it.
	let treeNamesDeclarationVisits: Int
	/// Each shared declaration's own builder function name and declared labels, and its built children, which a root's
	/// tree names read beneath each of its frontiers.
	let treeNameLists: MockWorldsTreeNameLists
	/// How many entries the shared declarations' rows of uncovered dependencies hold together, and how many their rows of
	/// properties bound to `nil` outside every `@Sendable` builder function hold, which a test reads to show how they grow.
	let uncoveredDependencyEntriesHeld: Int
	let unavailablePropertyEntriesHeld: Int
	/// What each shared declaration needs imported itself, by node of `graph`, held once per module: a clean root's imports
	/// read it beneath each of its frontiers.
	let ownImports: MockWorldsOwnImports
}

/// Each declaration of the mock worlds' shared graph built for its rows, by its position there: the names it declares
/// itself, the name of the builder function it is built in and the labels that function declares (its dependencies'),
/// each name by its ID among `names`, and the declarations it builds (`MockTreeNamesFromWorld`'s built children). A
/// frontier's builder function names and declared labels are the union of the own names of every declaration beneath it
/// along these edges (`MockWorldsTreeNameListReader`), so the module holds each declaration's names once, however many
/// declarations or worlds reach it.
///
/// Made once, in the pass that computes the shared declarations' tree names
/// (`MockTreeNamesFromWorld.treeNamesBeneath(eachDeclarationOf:declarationVisits:)`), and held by the shared graph for as
/// long as `generateMockCode` keeps it: one module's mock generation. Its names are the fields of a declared list; a list
/// of the names a root claims would go beside them, by the same IDs.
struct MockWorldsTreeNameLists: Sendable {
	/// Every distinct name, by ID, in the order the pass first met it.
	let names: [String]
	/// Each declaration's own builder function name's ID, or -1 for a declaration that is built in none (an alias).
	let ownBuilderFunctionNames: [Int32]
	/// Each declaration's own declared labels' IDs, each declaration's in a run starting at its offset; the last offset is
	/// the count.
	let ownNamesDeclaredOffsets: [Int32]
	let ownNamesDeclared: [Int32]
	/// Each declaration's built children, in a run starting at its offset; the last offset is the count.
	let builtChildOffsets: [Int32]
	let builtChildren: [Int32]

}

