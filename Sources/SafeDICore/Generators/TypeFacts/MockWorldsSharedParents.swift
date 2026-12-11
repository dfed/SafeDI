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

/// What the parents of each declaration of the mock worlds' shared graph answer in every world that reaches it, folded
/// once per module over the build with no seed (`MockWorldsSharedGraph.init(table:)`'s rows graph) and the edges out of
/// every world's top declarations, which are every world's frontier entries: never over the worlds a round has added, so
/// no order or grouping of rounds changes an answer.
///
/// Two answers are constants of a declaration, the same in every world that reaches it, and so are asked of no world and
/// logged in no row (`MockWorldParents.fold`):
/// - A declaration no world keeps top, that one edge of the shared graph builds, from a declaration no world keeps top,
///   and that no world's top declaration builds, is reached in every world through that one parent alone: it has exactly one parent, which is
///   shared, so it captures no local of the world's.
/// - A declaration no world keeps top whose possible parents, the shared graph's and every world's top declarations that build it, are all
///   actors the mock builds with its initializer, or none is, is sent to an actor in every world that reaches it, or in
///   none.
///
/// Every other answer is the world's, found lazily and kept for the world (`MockWorldSharedParents`).
///
/// Held by the shared graph for as long as `generateMockCode` keeps it: one module's mock generation. It holds, per
/// declaration of the shared graph, its parents' positions in one column and two constants; a dictionary from the table's
/// IDs to those declarations.
struct MockWorldsSharedParentsFold: Sendable {
	/// - Parameters:
	///   - rows: The shared graph's build with no seed, whose declarations and edges every seeded round keeps.
	///   - table: The module's mock worlds' table.
	///   - topByWorld: The declarations each world keeps in its own graph, by the table's IDs, in the table's order.
	init(rows: TypeFactsGraph, table: MockWorldsTable, topByWorld: [Set<Int32>]) {
		let nodes = rows.graph.nodes
		var tableIDByNode = [Int32]()
		tableIDByNode.reserveCapacity(nodes.count)
		var nodeByTableID = [Int32: Int32]()
		for (node, declaration) in nodes.enumerated() {
			let id = table.declarationID(of: declaration) ?? -1
			tableIDByNode.append(id)
			if id >= 0 {
				nodeByTableID[id] = Int32(node)
			}
		}
		// Each declaration's parents in the shared graph, one per edge, sources in node order and each source's edges in
		// order: the edges the world built whole walks out of a shared declaration.
		var parentCounts = [Int32](repeating: 0, count: nodes.count + 1)
		var edgesRead = 0
		for source in nodes.indices {
			for target in rows.graph.edges(from: source) {
				parentCounts[Int(target)] += 1
				edgesRead += 1
			}
		}
		var parentOffsets = [Int32](repeating: 0, count: nodes.count + 1)
		for node in nodes.indices {
			parentOffsets[node + 1] = parentOffsets[node] + parentCounts[node]
		}
		var next = parentOffsets
		var parentSources = [Int32](repeating: 0, count: Int(parentOffsets[nodes.count]))
		for source in nodes.indices {
			for target in rows.graph.edges(from: source) {
				parentSources[Int(next[Int(target)])] = Int32(source)
				next[Int(target)] += 1
			}
		}
		// What every world's top declarations build of the shared graph: its frontier entries, and whether the top parent
		// of each is an actor the mock builds with its initializer. Bits: 1, some parent is such an actor; 2, some is not.
		var isTopOfSomeWorld = [Bool](repeating: false, count: nodes.count)
		var hasTopParent = [Bool](repeating: false, count: nodes.count)
		var actorBits = [UInt8](repeating: 0, count: nodes.count)
		// Each world's top declarations are a set: what is folded here is an or over them, which no order changes.
		for top in topByWorld {
			for declaration in top {
				if let node = nodeByTableID[declaration] {
					isTopOfSomeWorld[Int(node)] = true
				}
				let isActor = Self.isActorBuiltWithInitializer(table.declaration(ofID: declaration))
				for target in table.edges(of: declaration) where !top.contains(target) {
					edgesRead += 1
					guard let node = nodeByTableID[target] else { continue }
					hasTopParent[Int(node)] = true
					actorBits[Int(node)] |= isActor ? 1 : 2
				}
			}
		}
		var soleSharedParent = [Int32](repeating: -1, count: nodes.count)
		for node in nodes.indices {
			let sources = parentSources[Int(parentOffsets[node])..<Int(parentOffsets[node + 1])]
			for source in sources {
				actorBits[node] |= NodeRecords.isActorBuiltWithInitializer(DeclarationID(source), in: rows) ? 1 : 2
			}
			// A declaration some world keeps top takes its parents there from that world's top graph, which can hold the
			// world's own declarations beside the shared ones, so neither of its answers is a constant.
			if isTopOfSomeWorld[node] {
				actorBits[node] = 3
			} else if sources.count == 1, let source = sources.first, !hasTopParent[node], !isTopOfSomeWorld[Int(source)] {
				soleSharedParent[node] = source
			}
		}
		GenerationWork.record(edgesRead, by: .foldingSharedDeclarationParents)
		self.tableIDByNode = tableIDByNode
		self.nodeByTableID = nodeByTableID
		self.parentOffsets = parentOffsets
		self.parentSources = parentSources
		self.soleSharedParent = soleSharedParent
		actorParents = actorBits.map { bits in
			switch bits {
			case 1: .all
			case 3: .mixed
			default: .none
			}
		}
	}

	/// Whether the parents of a declaration that some world reaches through them are actors the mock builds with its
	/// initializer (`NodeRecords.isActorBuiltWithInitializer(_:in:)`): every possible one, none, or some.
	enum ActorParents: Sendable {
		case none
		case all
		case mixed
	}

	/// The parents of the shared declaration `node` in the shared graph, one per edge, in node order.
	func parents(of node: Int32) -> ArraySlice<Int32> {
		parentSources[Int(parentOffsets[Int(node)])..<Int(parentOffsets[Int(node) + 1])]
	}

	/// The one parent every world reaches `node` through, a shared declaration, or `nil` where worlds can differ.
	func soleSharedParent(of node: Int32) -> Int32? {
		let parent = soleSharedParent[Int(node)]
		return parent >= 0 ? parent : nil
	}

	/// Whether every world that reaches `node` reaches it through exactly one parent, `nil` where worlds can answer apart.
	func constantHasExactlyOneParent(of node: Int32) -> Bool? {
		soleSharedParent(of: node) != nil ? true : nil
	}

	/// Whether the first parent every world reaches `node` through captures a local of the world's overrides, `nil`
	/// where worlds can answer apart: its one parent is shared, which captures none.
	func constantFirstParentCapturesOverridesLocal(of node: Int32) -> Bool? {
		soleSharedParent(of: node) != nil ? false : nil
	}

	/// Whether every world that reaches `node` sends it to an actor, `nil` where worlds can answer apart.
	func constantIsSentToActor(of node: Int32) -> Bool? {
		switch actorParents[Int(node)] {
		case .none: false
		case .all: true
		case .mixed: nil
		}
	}

	/// The table's ID of the shared declaration `node`, `nil` for one no world holds.
	func tableID(of node: Int32) -> Int32? {
		let id = tableIDByNode[Int(node)]
		return id >= 0 ? id : nil
	}

	/// The shared declaration of the table's ID `id`, `nil` where the shared graph holds none.
	func node(ofTableID id: Int32) -> Int32? {
		nodeByTableID[id]
	}

	/// Whether `declaration`, a declaration of the table, is an actor the mock builds with its initializer, as
	/// `NodeRecords.isActorBuiltWithInitializer(_:in:)` answers of it in any graph built for mock generation, whose
	/// construction column is `TypeFactsGraph.construction(of:forMockGeneration:)`'s.
	static func isActorBuiltWithInitializer(_ declaration: TypeFactsDeclaration) -> Bool {
		let instantiable = declaration.scope.instantiable
		return instantiable.declarationType == .actorType && !(TypeFactsGraph.construction(of: declaration, forMockGeneration: true) == .handWrittenMock && instantiable.mockInitializer != nil)
	}

	let actorParents: [ActorParents]
	private let tableIDByNode: [Int32]
	private let nodeByTableID: [Int32: Int32]
	private let parentOffsets: [Int32]
	private let parentSources: [Int32]
	private let soleSharedParent: [Int32]
}

/// The parents one world reaches the declarations of the mock worlds' shared graph through, found as they are asked and
/// kept for the world: a declaration's parents are the top declarations of the world that build it, its frontier's
/// parents in the top graph, and each parent the shared graph builds it from that the world reaches. Whether the world
/// reaches a shared declaration is a walk up its parents to the world's frontier, kept per declaration, so it is asked
/// only where the fold's constants (`MockWorldsSharedParentsFold`) do not answer: a world whose shared declarations each
/// have one parent walks nothing beneath its own level.
///
/// The parents are listed as a set is: the top graph's first, then the shared graph's. Which comes first in the world's
/// walk is asked only where it decides an answer (`firstParentCapturesOverridesLocal(ofShared:)`), from that walk, made
/// once for the world (`MockWorldsSharedGraph.parentsInWalkOrder`).
///
/// Made for one world, by the shared graph as it answers the world's top graph and by the rows (`MockWorldParents`), on
/// the task that asks it, and dropped with its maker: what it keeps is per declaration the world was asked of.
final class MockWorldSharedParents {
	/// - Parameters:
	///   - topGraph: The world's top graph.
	///   - frontiers: Each frontier of the top graph with its node in the shared graph.
	///   - isFrontier: Whether each node of the top graph is a frontier.
	///   - top: The declarations the world keeps top, by the table's IDs.
	///   - topDeclarationByTableID: The declaration of `topGraph` each declaration the world keeps top is.
	///   - shared: The shared graph.
	///   - table: The module's mock worlds' table.
	///   - fold: What the shared graph's parents answer in every world.
	init(
		topGraph: TypeFactsGraph,
		frontiers: [(topNode: Int32, sharedNode: Int32)],
		isFrontier: [Bool],
		top: Set<Int32>,
		topDeclarationByTableID: [Int32: DeclarationID],
		shared: TypeFactsGraph,
		table: MockWorldsTable,
		fold: MockWorldsSharedParentsFold,
	) {
		self.topGraph = topGraph
		self.isFrontier = isFrontier
		self.top = top
		self.topDeclarationByTableID = topDeclarationByTableID
		self.shared = shared
		self.table = table
		self.fold = fold
		var frontierTopNodeBySharedNode = [Int32: Int32]()
		for (topNode, sharedNode) in frontiers {
			frontierTopNodeBySharedNode[sharedNode] = topNode
		}
		self.frontierTopNodeBySharedNode = frontierTopNodeBySharedNode
	}

	/// How many declarations, parents and frontier entries the answers so far read: the work counted by
	/// `GenerationWork.Step.answeringWorldParents`.
	private(set) var visits = 0

	/// The parents the world reaches the shared declaration `node` through, none for one it does not reach.
	func parents(ofShared node: Int32) -> [MockWorldsSharedGraph.Parent] {
		if let known = parentsByShared[node] {
			return known
		}
		var parents = [MockWorldsSharedGraph.Parent]()
		// A declaration the world keeps top is no shared declaration of the world's walk, which lists it apart
		// (`MockWorldsSharedGraph.ParentsInWalkOrder.topBeneathShared`), so a row that asks of it as a shared one reads no
		// parent, as the walk this replaced answered it. The world built whole holds its top graph's parents and the shared
		// ones; answering with those would change which rows are made, a change of its own, not made here.
		guard !isTop(node) else {
			parentsByShared[node] = parents
			return parents
		}
		if let topNode = frontierTopNodeBySharedNode[node] {
			parents += topParents(ofTopNode: topNode)
		}
		parents += sharedParentsReached(of: node)
		parentsByShared[node] = parents
		return parents
	}

	/// The parents the world reaches its top declaration `topNode` through, where one of them is the shared graph's (a
	/// declaration a shared one builds, which the world's root builds too); `nil` where the top graph's own parents are all.
	func parents(ofTopDeclaration topNode: Int32) -> [MockWorldsSharedGraph.Parent]? {
		if let known = parentsByTopDeclaration[topNode] {
			return known
		}
		visits += 1
		var parents: [MockWorldsSharedGraph.Parent]?
		if let id = table.declarationID(of: topGraph.graph.nodes[Int(topNode)]), top.contains(id), let node = fold.node(ofTableID: id) {
			let sharedParents = sharedParentsReached(of: node)
			if !sharedParents.isEmpty {
				parents = topParents(ofTopNode: topNode) + sharedParents
			}
		}
		parentsByTopDeclaration[topNode] = .some(parents)
		return parents
	}

	/// Whether the world reaches the shared declaration `node` through exactly one parent.
	func hasExactlyOneParent(ofShared node: Int32) -> Bool {
		fold.soleSharedParent(of: node) != nil || parents(ofShared: node).count == 1
	}

	/// Whether some parent the world reaches the shared declaration `node` through is an actor the mock builds with its
	/// initializer. A declaration the world asks of is one it reaches, through some parent: a record asks only of the
	/// declarations of a variant the world reaches. A declaration the world keeps top is asked of by a row only beneath a
	/// shared declaration that builds it too (`MockWorldsSharedGraph.ParentsInWalkOrder.topBeneathShared`), where the row
	/// builds it: it answers from the shared parents the world reaches it through, never the world's top parents, as the
	/// expansion of rows binds its override's local from the shared graph's parents (`MockWorldsExpandedRows`), so that a
	/// row that reads the local finds it bound.
	func isSentToActor(ofShared node: Int32) -> Bool {
		switch fold.actorParents[Int(node)] {
		case .none: false
		case .all: true
		case .mixed: (isTop(node) ? sharedParentsReached(of: node) : parents(ofShared: node)).contains(where: isActorBuiltWithInitializer)
		}
	}

	/// Whether some declaration above the shared declaration `node`, on a path by which the world reaches it, other than
	/// `node` itself, is built in a `@Sendable` function, as `NodeRecords.reachedInsideSendableFunctionAnswers(in:)` answers
	/// a world built whole: the shared graph alone lacks the world's own declarations above its frontiers. Only a world whose
	/// shared graph answers no is asked (`MockWorldsRowWorld.isReachedInsideSendableFunction(_:)`), and the shared graph's
	/// answer covers every shared declaration above `node`, so only a top parent of `node` or of a shared declaration above
	/// it can answer yes: one built in a `@Sendable` function, or reached inside one in the top graph. The first question
	/// about a declaration answers it for every declaration above it too (`findReachedThroughTop(above:)`), so the world
	/// reads each parent once however many declarations it asks about.
	func isReachedInsideSendableFunction(ofShared node: Int32) -> Bool {
		if reachedThroughTop[node] == nil {
			findReachedThroughTop(above: node)
		}
		return reachedThroughTop[node] ?? false
	}

	/// Answers `reachedThroughTop` for `node` and every shared declaration above it no earlier question answered: one with a
	/// top parent built in a `@Sendable` function or reached inside one is, and so is every declaration below it on the
	/// walk. A declaration an earlier question answered was answered with every declaration above it, so its answer passes
	/// down from it and the walk stops there.
	private func findReachedThroughTop(above node: Int32) {
		var found: Set<Int32> = [node]
		var stack = [node]
		var children = [Int32: [Int32]]()
		var reached = [Int32]()
		while let current = stack.popLast() {
			reachedThroughTop[current] = false
			for parent in parents(ofShared: current) {
				visits += 1
				switch parent {
				case let .top(tableID):
					guard let declaration = topDeclarationByTableID[tableID] else { continue }
					if NodeRecords.isBuiltInSendableFunction(declaration, in: topGraph) || topReachedInsideSendableFunction()[Int(declaration)] {
						reached.append(current)
					}
				case let .shared(sharedDeclaration):
					if let known = reachedThroughTop[sharedDeclaration], !found.contains(sharedDeclaration) {
						if known {
							reached.append(current)
						}
					} else {
						children[sharedDeclaration, default: []].append(current)
						if found.insert(sharedDeclaration).inserted {
							stack.append(sharedDeclaration)
						}
					}
				}
			}
		}
		while let declaration = reached.popLast() {
			visits += 1
			guard reachedThroughTop[declaration] == false else { continue }
			reachedThroughTop[declaration] = true
			reached += children[declaration, default: []]
		}
	}

	/// The top graph's own answers of `NodeRecords.reachedInsideSendableFunctionAnswers(in:)`, folded once for the world.
	private func topReachedInsideSendableFunction() -> [Bool] {
		if let topReachedInsideSendableFunctionAnswers {
			return topReachedInsideSendableFunctionAnswers
		}
		let answers = NodeRecords.reachedInsideSendableFunctionAnswers(in: topGraph)
		topReachedInsideSendableFunctionAnswers = answers
		return answers
	}

	/// Whether the first parent the world reaches the shared declaration `node` through is a top declaration built in a
	/// `@Sendable` function of its own that captures the local its override is read into, as
	/// `MockWorldParents.firstParentCapturesOverridesLocal(_:)` asks, in the world's top graph `answeredGraph`. Only where a
	/// parent does and there are several is the world's walk asked which comes first.
	func firstParentCapturesOverridesLocal(ofShared node: Int32, in answeredGraph: TypeFactsGraph) -> Bool {
		guard fold.soleSharedParent(of: node) == nil else { return false }
		let parents = parents(ofShared: node)
		guard parents.contains(where: { capturesOverridesLocal($0, in: answeredGraph, excludingRoot: false) }) else { return false }
		guard parents.count > 1 else { return true }
		let first = walkOrder().shared.first { $0.declaration == node }?.parents.first
		return first.map { capturesOverridesLocal($0, in: answeredGraph, excludingRoot: false) } ?? false
	}

	/// Whether the first of `parents`, the parents the world reaches the declaration `topNode` of its top graph through,
	/// one of them shared, is a top declaration other than the root that is built in a `@Sendable` function of its own and
	/// captures the local its override is read into, in `answeredGraph`, as the world's top graph answers it
	/// (`TypeFactsGraph.parentsAcrossSharedGraph`). Such a declaration has a shared parent beside a top one, so where some
	/// top parent captures, the world's walk is asked which comes first.
	func firstParentCapturesOverridesLocal(ofTopNode topNode: Int32, parents: [MockWorldsSharedGraph.Parent], in answeredGraph: TypeFactsGraph) -> Bool {
		guard parents.contains(where: { capturesOverridesLocal($0, in: answeredGraph, excludingRoot: true) }) else { return false }
		let walk = walkOrder()
		let first: MockWorldsSharedGraph.Parent? = if isFrontier[Int(topNode)] {
			shared.graph.index(of: topGraph.graph.nodes[Int(topNode)]).flatMap { sharedNode in walk.shared.first { $0.declaration == Int32(sharedNode) }?.parents.first }
		} else {
			shared.graph.index(of: topGraph.graph.nodes[Int(topNode)]).flatMap { walk.topBeneathShared[Int32($0)]?.first }
		}
		return first.map { capturesOverridesLocal($0, in: answeredGraph, excludingRoot: true) } ?? false
	}

	/// Whether `parent` is an actor the mock builds with its initializer, asked of the graph that holds it.
	func isActorBuiltWithInitializer(_ parent: MockWorldsSharedGraph.Parent) -> Bool {
		switch parent {
		case let .top(tableID):
			topDeclarationByTableID[tableID].map { NodeRecords.isActorBuiltWithInitializer($0, in: topGraph) } ?? false
		case let .shared(sharedDeclaration):
			NodeRecords.isActorBuiltWithInitializer(sharedDeclaration, in: shared)
		}
	}

	/// Whether `parent` is a top declaration, other than the root where `excludingRoot`, built in a `@Sendable` function of
	/// its own that captures the local its override is read into, in `graph`. A shared parent is built beneath a root's
	/// child at the nearest (`MockWorldsTable`), never by the root alone, so it captures no local.
	private func capturesOverridesLocal(_ parent: MockWorldsSharedGraph.Parent, in graph: TypeFactsGraph, excludingRoot: Bool) -> Bool {
		guard case let .top(tableID) = parent, let declaration = topDeclarationByTableID[tableID], !excludingRoot || declaration != graph.rootDeclaration else { return false }
		return NodeRecords.isBuiltInSendableFunction(declaration, in: graph) && NodeRecords.capturesOverridesLocal(declaration, in: graph)
	}

	/// The top graph's parents of its node `topNode`, each by its table ID.
	private func topParents(ofTopNode topNode: Int32) -> [MockWorldsSharedGraph.Parent] {
		visits += 1
		return topGraph.parents(of: Int(topNode)).map { parent in
			visits += 1
			return .top(table.declarationID(of: topGraph.graph.nodes[Int(parent.parent)]) ?? -1)
		}
	}

	/// The parents the shared graph builds `node` from that the world reaches as shared declarations: a parent the world
	/// keeps top builds it in the top graph, as a frontier there, so it is the top graph's parent.
	private func sharedParentsReached(of node: Int32) -> [MockWorldsSharedGraph.Parent] {
		fold.parents(of: node).compactMap { parent in
			visits += 1
			return !isTop(parent) && reaches(parent) ? .shared(parent) : nil
		}
	}

	/// Whether the world keeps the shared graph's declaration `node` in its own graph.
	private func isTop(_ node: Int32) -> Bool {
		fold.tableID(of: node).map(top.contains) ?? false
	}

	/// Whether the world reaches `node`, a shared declaration it does not keep top: it is a frontier, or the world
	/// reaches a parent of it the world does not keep top. An explicit stack, since the shared graph can be as deep as the
	/// module has types. The table shares nothing a cycle reaches, so the walk up meets no declaration it is inside; a
	/// parent on the stack is skipped, so a walk would end there too.
	private func reaches(_ node: Int32) -> Bool {
		if let known = isReached[node] {
			return known
		}
		var onStack: Set<Int32> = [node]
		var stack: [(node: Int32, next: Int)] = [(node, 0)]
		while let (current, next) = stack.last {
			if next == 0, frontierTopNodeBySharedNode[current] != nil {
				visits += 1
				isReached[current] = true
				onStack.remove(current)
				stack.removeLast()
				continue
			}
			let parents = fold.parents(of: current)
			var index = next
			var answer: Bool?
			var pushed: Int32?
			while index < parents.count {
				let parent = parents[parents.startIndex + index]
				visits += 1
				if isTop(parent) || onStack.contains(parent) || isReached[parent] == false {
					index += 1
				} else if isReached[parent] == true {
					answer = true
					break
				} else {
					pushed = parent
					break
				}
			}
			stack[stack.count - 1].next = index
			if let pushed {
				onStack.insert(pushed)
				stack.append((pushed, 0))
			} else {
				isReached[current] = answer ?? false
				onStack.remove(current)
				stack.removeLast()
			}
		}
		return isReached[node] ?? false
	}

	/// The world's walk across its top graph and the shared graph, made once where an answer needs the order of parents.
	private func walkOrder() -> MockWorldsSharedGraph.ParentsInWalkOrder {
		if let walk {
			return walk
		}
		let walk = MockWorldsSharedGraph.parentsInWalkOrder(topGraph: topGraph, isFrontier: isFrontier, shared: shared, table: table, top: top)
		visits += walk.shared.count + walk.topBeneathShared.count
		self.walk = walk
		return walk
	}

	private let topGraph: TypeFactsGraph
	private let isFrontier: [Bool]
	private let top: Set<Int32>
	private let topDeclarationByTableID: [Int32: DeclarationID]
	private let shared: TypeFactsGraph
	private let table: MockWorldsTable
	private let fold: MockWorldsSharedParentsFold
	private let frontierTopNodeBySharedNode: [Int32: Int32]
	private var isReached = [Int32: Bool]()
	private var topReachedInsideSendableFunctionAnswers: [Bool]?
	/// Whether a top parent of each shared declaration asked about, or of one above it, is built in a `@Sendable` function
	/// or reached inside one (`findReachedThroughTop(above:)`).
	private var reachedThroughTop = [Int32: Bool]()
	private var parentsByShared = [Int32: [MockWorldsSharedGraph.Parent]]()
	private var parentsByTopDeclaration = [Int32: [MockWorldsSharedGraph.Parent]?]()
	private var walk: MockWorldsSharedGraph.ParentsInWalkOrder?
}
