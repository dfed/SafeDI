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

	/// Whether some parent the world reaches the shared declaration `node` through is an actor the mock builds with its
	/// initializer. A declaration the world asks of is one it reaches, through some parent: a record asks only of the
	/// declarations of a variant the world reaches.
	func isSentToActor(ofShared node: Int32) -> Bool {
		switch fold.actorParents[Int(node)] {
		case .none: false
		case .all: true
		case .mixed: parents(ofShared: node).contains(where: isActorBuiltWithInitializer)
		}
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
