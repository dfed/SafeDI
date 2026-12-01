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
/// logged in no row (`MockWorldParents.constantAnswer(of:)`):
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
		readsALabelOnlyIfAvailable = (0..<Int32(nodes.count)).contains { Self.readsALabelOnlyIfAvailable($0, in: rows) }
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
		// Which declarations some world can build as a child of a node built in a `@Sendable` function of its own, or
		// beneath such a child: over the table's edges, the union of every world's, so a declaration that is neither is so
		// in no world. Each declaration's edges are read at most twice: once as a child, once as a node beneath one.
		var isChildOfSendableNodeByID = [Bool](repeating: false, count: table.declarationCount)
		var isBeneathChildOfSendableNodeByID = [Bool](repeating: false, count: table.declarationCount)
		var childrenOfSendableNodes = [Int32]()
		for id in 0..<Int32(table.declarationCount) where Self.isBuiltInSendableFunction(table.declaration(ofID: id)) {
			for target in table.edges(of: id) {
				edgesRead += 1
				if !isChildOfSendableNodeByID[Int(target)] {
					isChildOfSendableNodeByID[Int(target)] = true
					childrenOfSendableNodes.append(target)
				}
			}
		}
		var pendingBeneath = childrenOfSendableNodes
		while let id = pendingBeneath.popLast() {
			for target in table.edges(of: id) {
				edgesRead += 1
				if !isBeneathChildOfSendableNodeByID[Int(target)] {
					isBeneathChildOfSendableNodeByID[Int(target)] = true
					pendingBeneath.append(target)
				}
			}
		}
		GenerationWork.record(edgesRead, by: .foldingSharedDeclarationParents)
		mayBeChildOfSendableNode = tableIDByNode.map { $0 >= 0 && isChildOfSendableNodeByID[Int($0)] }
		mayBeBeneathChildOfSendableNode = tableIDByNode.map { $0 >= 0 && isBeneathChildOfSendableNodeByID[Int($0)] }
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

	/// Whether some world can build the shared declaration `node` as a child of a node built in a `@Sendable` function
	/// of its own; where none can, every world answers that no parent of it is one.
	func mayBeChildOfSendableNode(_ node: Int32) -> Bool {
		mayBeChildOfSendableNode[Int(node)]
	}

	/// Whether some world can build the shared declaration `node` beneath a child of a node built in a `@Sendable`
	/// function of its own; where none can, every world answers that it is not, and that it reads no override of a local
	/// such a function captures through a parent.
	func mayBeBeneathChildOfSendableNode(_ node: Int32) -> Bool {
		mayBeBeneathChildOfSendableNode[Int(node)]
	}

	/// Whether `declaration`, a declaration of the table, is built in a `@Sendable` function of its own
	/// (`NodeRecords.isBuiltInSendableFunction(_:in:)`), as its kind says in every graph that holds it.
	static func isBuiltInSendableFunction(_ declaration: TypeFactsDeclaration) -> Bool {
		switch TypeFactsGraph.kind(of: declaration) {
		case .sendableInstantiator, .sendableErasedInstantiator, .sendableLazy:
			true
		case .constant, .instantiator, .erasedInstantiator, .lazy, .alias, .hole:
			false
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
	/// Whether `declaration` of `graph` reads a label only if available, as a receive or as a rename.
	static func readsALabelOnlyIfAvailable(_ declaration: DeclarationID, in graph: TypeFactsGraph) -> Bool {
		guard graph.kind(of: declaration) != .alias, graph.kind(of: declaration) != .hole else { return false }
		return graph.scope(of: declaration).instantiable.dependencies.contains { dependency in
			switch dependency.source {
			case .received(onlyIfAvailable: true), .aliased(_, _, onlyIfAvailable: true):
				true
			case .instantiated, .forwarded, .received(onlyIfAvailable: false), .aliased(_, _, onlyIfAvailable: false):
				false
			}
		}
	}

	/// Whether some declaration of the shared graph reads a label only if available: where none does, and none of a
	/// world's top graph does, no call of the world answers a label apart (`MockWorldParents.answersALabelApart()`).
	let readsALabelOnlyIfAvailable: Bool
	private let mayBeChildOfSendableNode: [Bool]
	private let mayBeBeneathChildOfSendableNode: [Bool]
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
	/// declarations of a variant the world reaches.
	func isSentToActor(ofShared node: Int32) -> Bool {
		switch fold.actorParents[Int(node)] {
		case .none: false
		case .all: true
		case .mixed: parents(ofShared: node).contains(where: isActorBuiltWithInitializer)
		}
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

	/// Whether some parent the world reaches the shared declaration `node` through, on no cycle, is built in a
	/// `@Sendable` function of its own: a top declaration as `graph`, the world's top graph, says, a shared one as its kind
	/// does.
	func hasParentBuiltInSendableFunction(ofShared node: Int32, in graph: TypeFactsGraph) -> Bool {
		guard fold.mayBeChildOfSendableNode(node) else { return false }
		return parents(ofShared: node).contains { isBuiltInSendableFunctionOnNoCycle($0, in: graph) }
	}

	/// Whether the world reaches the shared declaration `node` through one parent that is a child of a `@Sendable`
	/// function capturing its local, or a node beneath one so, at any depth, with one parent at each level
	/// (`NodeRecords.readsOverridesOfChildCapturingLocal(_:in:)`): up through shared parents, each asked as the world
	/// answers it, to a top parent, which `graph`, the world's top graph, answers. A walk up one parent at a time, which
	/// ends at the first level with another number of parents, a parent that captures, or a declaration already answered:
	/// each declaration it passes reads what the one above it reads, so each is answered alike and kept for the world.
	func readsOverridesOfChildCapturingLocal(ofShared node: Int32, in graph: TypeFactsGraph) -> Bool {
		guard fold.mayBeBeneathChildOfSendableNode(node) else { return false }
		var passed = [Int32]()
		var current = node
		var answer = false
		while true {
			visits += 1
			if let known = readsOverridesOfChildCapturingLocalByShared[current] {
				answer = known
				break
			}
			passed.append(current)
			guard let parent = soleParent(ofShared: current) else { break }
			switch parent {
			case let .top(tableID):
				if let declaration = topDeclarationByTableID[tableID], declaration != graph.rootDeclaration {
					answer = graph.hasExactlyOneParent(declaration) && (graph.firstParentCapturesOverridesLocal(declaration) || graph.readsOverridesOfChildCapturingLocal(declaration))
				}
			case let .shared(sharedParent):
				if hasExactlyOneParent(ofShared: sharedParent) {
					if firstParentCapturesOverridesLocal(ofShared: sharedParent, in: graph) {
						answer = true
					} else {
						current = sharedParent
						continue
					}
				}
			}
			break
		}
		for declaration in passed {
			readsOverridesOfChildCapturingLocalByShared[declaration] = answer
		}
		return answer
	}

	/// What the shared declaration `node`, which reads its override of a local a `@Sendable` function captures or is beneath
	/// one so (`readsOverridesOfChildCapturingLocal(ofShared:in:)`, or a child of such a function), hands its children:
	/// its field of what its one parent hands, up through the shared parents to a top one, whose children's overrides
	/// `graph`, the world's top graph, says (`NodeRecords.mockOverridesOfChildren(of:in:slots:)`). `nil` where a level
	/// has another number of parents or no label. A walk up to the nearest declaration already answered, each answer kept
	/// for the world.
	func overridesHandedToChildren(ofShared node: Int32, in graph: TypeFactsGraph) -> ValuePath? {
		var passed = [(node: Int32, label: String)]()
		var current = node
		var handed: ValuePath?
		while true {
			visits += 1
			if let known = overridesHandedToChildrenByShared[current] {
				handed = known
				break
			}
			guard let label = shared.property(of: current)?.label, let parent = soleParent(ofShared: current) else { break }
			passed.append((current, label))
			switch parent {
			case let .top(tableID):
				handed = topDeclarationByTableID[tableID].map { NodeRecords.mockOverridesOfChildren(of: $0, in: graph, slots: nil) }
			case let .shared(sharedParent):
				current = sharedParent
				continue
			}
			break
		}
		for (declaration, label) in passed.reversed() {
			handed = handed.map { .member(label, of: $0) }
			overridesHandedToChildrenByShared[declaration] = .some(handed)
		}
		return handed
	}

	/// Whether some parent the world reaches the shared declaration `node` through is a child of a node built in a
	/// `@Sendable` function of its own, or beneath one (`isChildOrBeneathChildOfSendableNode(_:in:)`).
	func isBeneathChildOfSendableNode(ofShared node: Int32, in graph: TypeFactsGraph) -> Bool {
		guard fold.mayBeBeneathChildOfSendableNode(node) else { return false }
		return isBeneathChildOfSendableNode(amongParents: parents(ofShared: node), in: graph)
	}

	/// Whether some of `parents`, the parents the world reaches a declaration through, is a child of a node built in a
	/// `@Sendable` function of its own, or beneath one, in the world: what a declaration of the world's top graph that a
	/// shared declaration builds too answers (`TypeFactsGraph.parentsAcrossSharedGraph`).
	func isBeneathChildOfSendableNode(amongParents parents: [MockWorldsSharedGraph.Parent], in graph: TypeFactsGraph) -> Bool {
		parents.contains { isChildOrBeneathChildOfSendableNode($0, in: graph) }
	}

	/// Whether `start`, a parent the world reaches a declaration through, is a child of a node built in a `@Sendable`
	/// function of its own on no cycle, or beneath one, through the parents the world reaches each through, kept for the
	/// world. An explicit stack, since the graphs can be as deep as the module has types. The shared graph holds no cycle;
	/// a top declaration on one answers that it is, which refuses more than the world built whole does, never less, so a
	/// walk up meets no declaration it is inside.
	private func isChildOrBeneathChildOfSendableNode(_ start: MockWorldsSharedGraph.Parent, in graph: TypeFactsGraph) -> Bool {
		if let known = isChildOrBeneathChildOfSendableNode[start] {
			return known
		}
		var stack: [(parent: MockWorldsSharedGraph.Parent, above: [MockWorldsSharedGraph.Parent], next: Int)] = [(start, parentsAbove(start, in: graph), 0)]
		while let (current, above, next) = stack.last {
			var answer: Bool?
			if next == 0, isOnCycle(current, in: graph) || above.contains(where: { isBuiltInSendableFunctionOnNoCycle($0, in: graph) }) {
				answer = true
			}
			var index = next
			var pushed: MockWorldsSharedGraph.Parent?
			while answer == nil, index < above.count {
				let parent = above[index]
				visits += 1
				if let known = isChildOrBeneathChildOfSendableNode[parent] {
					if known {
						answer = true
					} else {
						index += 1
					}
				} else {
					pushed = parent
				}
				if pushed != nil {
					break
				}
			}
			stack[stack.count - 1].next = index
			if let pushed {
				stack.append((pushed, parentsAbove(pushed, in: graph), 0))
			} else {
				isChildOrBeneathChildOfSendableNode[current] = answer ?? false
				stack.removeLast()
			}
		}
		return isChildOrBeneathChildOfSendableNode[start] ?? false
	}

	/// The parents the world reaches `parent` through: a shared declaration's as `parents(ofShared:)` lists them, none for
	/// one no world builds beneath a child of a node built in a `@Sendable` function; a top declaration's, the top graph's
	/// and the shared ones beside them.
	private func parentsAbove(_ parent: MockWorldsSharedGraph.Parent, in graph: TypeFactsGraph) -> [MockWorldsSharedGraph.Parent] {
		switch parent {
		case let .top(tableID):
			guard let declaration = topDeclarationByTableID[tableID], !isOnCycle(parent, in: graph) else { return [] }
			return parents(ofTopDeclaration: declaration) ?? topParents(ofTopNode: declaration)
		case let .shared(node):
			guard fold.mayBeChildOfSendableNode(node) || fold.mayBeBeneathChildOfSendableNode(node) else { return [] }
			return parents(ofShared: node)
		}
	}

	/// Whether `parent` is a top declaration on a cycle of `graph`, the world's top graph. The shared graph holds none.
	private func isOnCycle(_ parent: MockWorldsSharedGraph.Parent, in graph: TypeFactsGraph) -> Bool {
		guard case let .top(tableID) = parent, let declaration = topDeclarationByTableID[tableID] else { return false }
		return graph.isOnCycle(declaration)
	}

	/// Whether `parent`, on no cycle, is built in a `@Sendable` function of its own, asked of the graph that holds it.
	private func isBuiltInSendableFunctionOnNoCycle(_ parent: MockWorldsSharedGraph.Parent, in graph: TypeFactsGraph) -> Bool {
		switch parent {
		case let .top(tableID):
			guard let declaration = topDeclarationByTableID[tableID] else { return false }
			return !graph.isOnCycle(declaration) && NodeRecords.isBuiltInSendableFunction(declaration, in: graph)
		case let .shared(node):
			return NodeRecords.isBuiltInSendableFunction(node, in: shared)
		}
	}

	/// The one parent the world reaches the shared declaration `node` through, `nil` where it reaches it through another
	/// number.
	private func soleParent(ofShared node: Int32) -> MockWorldsSharedGraph.Parent? {
		if let sole = fold.soleSharedParent(of: node) {
			return .shared(sole)
		}
		let parents = parents(ofShared: node)
		return parents.count == 1 ? parents.first : nil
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

	/// Every shared declaration the world reaches, in the order of its walk: the whole reach, walked once for the world.
	func reachedSharedDeclarations() -> [DeclarationID] {
		walkOrder().shared.map(\.declaration)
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
	private var parentsByShared = [Int32: [MockWorldsSharedGraph.Parent]]()
	private var parentsByTopDeclaration = [Int32: [MockWorldsSharedGraph.Parent]?]()
	private var walk: MockWorldsSharedGraph.ParentsInWalkOrder?
	private var isChildOrBeneathChildOfSendableNode = [MockWorldsSharedGraph.Parent: Bool]()
	private var readsOverridesOfChildCapturingLocalByShared = [Int32: Bool]()
	private var overridesHandedToChildrenByShared = [Int32: ValuePath?]()
}
