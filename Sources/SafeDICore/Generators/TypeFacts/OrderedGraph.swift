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

/// A directed graph over `Node`s in a fixed order: the nodes in the order a depth-first walk from each root in turn,
/// taking each node's edges in the order given, first reaches them, and each node's edges in that order, duplicates
/// kept. A graph of one root is a world's; one of several roots is the mock worlds' shared graph. A node is
/// named by its position, a dense 32-bit ID. No `Set` or `Dictionary` order reaches a result: the one dictionary only
/// finds a node's position while the graph is built and when a caller asks for one.
///
/// Built once by the one walk, on an explicit stack, and never changed. Its facts are columns of 32-bit positions: the
/// targets of every node's edges in one array, with each node's offset into it, the node each was first reached from,
/// and each node's component. It holds them, the nodes and the dictionary for as long as its owner keeps it.
struct OrderedGraph<Node: Hashable & Sendable>: Sendable {
	/// Walks from `root`, asking `edges` once for each node, when the walk first reaches it.
	init(root: Node, edges: (Node) -> [Node]) {
		self.init(roots: [root], edges: edges)
	}

	/// Walks from each of `roots` in order, asking `edges` once for each node, when the walk first reaches it. A root an
	/// earlier root's walk reached is a node already, and starts no walk of its own.
	init(roots: [Node], edges: (Node) -> [Node]) {
		var walk = Walk()
		var rootNodes = [Int]()
		var rootsShareNodes = false
		for root in roots where walk.indexByNode[root] == nil {
			let start = walk.nodes.count
			let finishedTargetCount = walk.finishedNodeTargets.count
			rootNodes.append(start)
			walk.reach(root, from: nil, edges: edges)
			walk.run(edges: edges)
			rootsShareNodes = rootsShareNodes || walk.finishedNodeTargets[finishedTargetCount...].contains { $0 < start }
		}
		var edgeOffsets = [Int32]()
		edgeOffsets.reserveCapacity(walk.nodes.count + 1)
		var edgeTargets = [Int32]()
		edgeTargets.reserveCapacity(walk.targetsByNode.reduce(0) { $0 + $1.count })
		for targets in walk.targetsByNode {
			edgeOffsets.append(Int32(edgeTargets.count))
			edgeTargets.append(contentsOf: targets)
		}
		edgeOffsets.append(Int32(edgeTargets.count))
		storage = Storage(
			nodes: walk.nodes.trimmedToCount(),
			slotsByHash: Self.slotsByHash(of: walk.nodes),
			edgeOffsets: edgeOffsets,
			edgeTargets: edgeTargets,
			parentByNode: walk.parentByNode.trimmedToCount(),
			finishedNodeTargets: walk.finishedNodeTargets.trimmedToCount(),
			rootNodes: rootNodes,
			rootsShareNodes: rootsShareNodes,
		)
		components = Components(componentByNode: walk.componentByNode.trimmedToCount(), componentSizes: walk.componentSizes.trimmedToCount())
	}

	/// The state of the walk while the graph is built, which dies with the build.
	private struct Walk {
		var nodes = [Node]()
		var indexByNode = [Node: Int32]()
		// Each frame's targets are kept until it is finished, and then appended to the flat columns in node order.
		var targetsByNode = [[Int32]]()
		var parentByNode = [Int32]()
		// Tarjan's strongly connected components, in the same walk: a node's position is its discovery number.
		var lowestReachedByNode = [Int32]()
		var isOnComponentStack = [Bool]()
		var componentStack = [Int32]()
		var componentByNode = [Int32]()
		var componentSizes = [Int32]()
		// Whether each node is on the walk's own stack: an edge to a node the walk reached before is a back edge exactly
		// when its target is, and otherwise enters a node whose walk is finished (a forward or cross edge).
		var isOnWalkStack = [Bool]()
		var finishedNodeTargets = [Int32]()
		var frames = [Frame]()

		/// Numbers `node`, first reached from `parent` (`nil` for a root, whose parent is itself), and starts its frame.
		mutating func reach(_ node: Node, from parent: Int32?, edges: (Node) -> [Node]) {
			let index = Int32(nodes.count)
			nodes.append(node)
			indexByNode[node] = index
			targetsByNode.append([])
			parentByNode.append(parent ?? index)
			lowestReachedByNode.append(index)
			isOnComponentStack.append(true)
			componentStack.append(index)
			componentByNode.append(0)
			isOnWalkStack.append(true)
			frames.append(Frame(node: index, edges: edges(node)))
		}

		/// Walks depth first from the frames started, until every frame is finished.
		mutating func run(edges: (Node) -> [Node]) {
			while let frame = frames.last {
				let node = Int(frame.node)
				if frame.nextEdge < frame.edges.count {
					frames[frames.count - 1].nextEdge += 1
					let target = frame.edges[frame.nextEdge]
					if let targetIndex = indexByNode[target] {
						targetsByNode[node].append(targetIndex)
						if !isOnWalkStack[Int(targetIndex)] {
							finishedNodeTargets.append(targetIndex)
						}
						if isOnComponentStack[Int(targetIndex)] {
							lowestReachedByNode[node] = min(lowestReachedByNode[node], targetIndex)
						}
					} else {
						targetsByNode[node].append(Int32(nodes.count))
						reach(target, from: frame.node, edges: edges)
					}
				} else {
					frames.removeLast()
					isOnWalkStack[node] = false
					if lowestReachedByNode[node] == frame.node {
						// Every node above this one on the component stack reaches it and is reached from it.
						var size: Int32 = 0
						while let member = componentStack.popLast() {
							isOnComponentStack[Int(member)] = false
							componentByNode[Int(member)] = Int32(componentSizes.count)
							size += 1
							guard member != frame.node else { break }
						}
						componentSizes.append(size)
					}
					if let parentFrame = frames.last {
						lowestReachedByNode[Int(parentFrame.node)] = min(lowestReachedByNode[Int(parentFrame.node)], lowestReachedByNode[node])
					}
				}
			}
		}
	}

	/// Whether the walk meets again, by an edge that is neither the one it first reached a node by nor one back to a node
	/// on its own stack, a node it finished that is on a cycle or reaches one: a declaration that a cycle's member, or
	/// what builds one, is reached from twice. A graph whose every such edge enters what reaches no cycle answers `false`
	/// without folding anything.
	var reentersFinishedNodeReachingCycle: Bool {
		guard !finishedNodeTargets.isEmpty, nodes.indices.contains(where: isOnCycle) else { return false }
		// Components are numbered so that every component a node reaches comes before it, so one pass in that order
		// folds whether each reaches a cycle.
		var nodesByComponent = [[Int32]](repeating: [], count: componentSizes.count)
		for index in nodes.indices {
			nodesByComponent[Int(componentByNode[index])].append(Int32(index))
		}
		var componentReachesCycle = [Bool](repeating: false, count: componentSizes.count)
		for component in componentSizes.indices {
			var reachesCycle = componentSizes[component] > 1
			for node in nodesByComponent[component] where !reachesCycle {
				for target in edges(from: Int(node)) where Int(target) == Int(node) || componentByNode[Int(target)] != Int32(component) && componentReachesCycle[Int(componentByNode[Int(target)])] {
					reachesCycle = true
				}
			}
			componentReachesCycle[component] = reachesCycle
		}
		return finishedNodeTargets.contains { componentReachesCycle[Int(componentByNode[Int($0)])] }
	}

	/// The nodes in first-reach order: `nodes[0]` is the first root.
	var nodes: [Node] {
		storage.nodes
	}

	/// The strongly connected component of each node, along every edge but a re-entered fill (`isReenteredFill`).
	/// Components are numbered in the order the walk completes them, so a component's number is lower than that of every
	/// other component that reaches it.
	var componentByNode: [Int32] {
		components.componentByNode
	}

	/// Whether each edge is a fill a call above every route to the edge's source already takes beneath one of its fills: a
	/// call inside a fill that re-enters an enclosing call's levels passes that call's fill by name and never builds it
	/// again (`EnclosingFilledCalls`), so the edge closes no cycle of the tree and the components leave it out. Empty
	/// where no edge is one (`leaveReenteredFillsOutOfComponents(edgeFillKeys:)`).
	private(set) var isReenteredFill = [Bool]()
	/// The components: the walk's, or, where some edge is a re-entered fill, those numbered again without the re-entered
	/// fills. Held by one reference and replaced whole, so a read of a node's component reads two stored arrays of one
	/// object, never an optional that is resolved again on every read (which retained and released both arrays each
	/// time `isOnCycle` was asked, once per parent of a node on a long mock chain).
	private var components: Components

	/// How many components the graph has.
	var componentCount: Int {
		componentSizes.count
	}

	func index(of node: Node) -> Int? {
		let mask = slotsByHash.count - 1
		var slot = node.hashValue & mask
		while slotsByHash[slot] >= 0 {
			let index = Int(slotsByHash[slot])
			if nodes[index] == node {
				return index
			} else {
				slot = (slot + 1) & mask
			}
		}
		return nil
	}

	/// An open-addressed table of the index of each node of `nodes`, placed by its hash and probed linearly, at least twice
	/// as many slots as nodes so that a probe ends at an empty slot (-1). It answers `index(of:)` as a dictionary from node
	/// to index would, holding four bytes a slot where a dictionary would hold a copy of each node: a world's graph keeps
	/// it as long as the graph lives, and a module holds every mock world's graph through its roots' naming. The hash is
	/// seeded per process, so only where a node sits in the table follows it, never an answer.
	private static func slotsByHash(of nodes: [Node]) -> [Int32] {
		var slotCount = 2
		while slotCount < nodes.count * 2 {
			slotCount *= 2
		}
		let mask = slotCount - 1
		var slots = [Int32](repeating: -1, count: slotCount)
		for (index, node) in nodes.enumerated() {
			var slot = node.hashValue & mask
			while slots[slot] >= 0 {
				slot = (slot + 1) & mask
			}
			slots[slot] = Int32(index)
		}
		return slots
	}

	/// The targets of the node's edges, in the order its edges were given.
	/// The position of the node's first edge among every node's edges, in node order: an edge's position is this plus its
	/// index among the node's edges.
	func edgeOffset(of index: Int) -> Int {
		Int(edgeOffsets[index])
	}

	/// The node whose edges hold edge `edge`, by a binary search over the nodes' offsets.
	func source(ofEdge edge: Int) -> Int {
		// The last node whose first edge is at or before `edge`, of those with an edge: the first node past it starts after.
		var low = 0
		var high = edgeOffsets.count - 1
		while low < high {
			let middle = (low + high) / 2
			if Int(edgeOffsets[middle + 1]) <= edge {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return low
	}

	func edges(from index: Int) -> ArraySlice<Int32> {
		edgeTargets[Int(edgeOffsets[index])..<Int(edgeOffsets[index + 1])]
	}

	/// The targets of the node's edges as indices of `nodes`, in the order its edges were given.
	func targets(from index: Int) -> [Int] {
		edges(from: index).map(Int.init)
	}

	/// The strongly connected component of the node, numbered as `componentByNode` numbers it.
	func component(of index: Int) -> Int {
		Int(componentByNode[index])
	}

	/// The positions of the node's edges among every edge of the graph, in the order its edges were given: what a column
	/// parallel to the edges is indexed by.
	func edgeIndices(from index: Int) -> Range<Int> {
		Int(edgeOffsets[index])..<Int(edgeOffsets[index + 1])
	}

	/// How many edges the graph has, duplicates included.
	var edgeCount: Int {
		edgeTargets.count
	}

	/// The 32-bit elements of the graph's columns: a node's offset, parent and component, each edge's target, and each
	/// component's size.
	var columnElementCount: Int {
		edgeOffsets.count + edgeTargets.count + parentByNode.count + componentByNode.count + componentSizes.count
	}

	/// Whether the node is on a cycle: its component holds another node, or it has an edge to itself that is no re-entered
	/// fill.
	func isOnCycle(_ index: Int) -> Bool {
		let components = components
		guard components.componentSizes[Int(components.componentByNode[index])] <= 1 else { return true }
		let edgeTargets = storage.edgeTargets
		let target = Int32(index)
		for edge in edgeIndices(from: index) where edgeTargets[edge] == target && !isReentered(edge) {
			return true
		}
		return false
	}

	/// Whether the edge is a re-entered fill (`isReenteredFill`).
	func isReentered(_ edge: Int) -> Bool {
		!isReenteredFill.isEmpty && isReenteredFill[edge]
	}

	/// Whether some edge is a re-entered fill (`isReenteredFill`): the components leave out none where none is.
	var holdsReenteredFill: Bool {
		!isReenteredFill.isEmpty
	}

	/// Marks each fill edge that a call above every route to its source already takes, by its fill's key, beneath one of its
	/// fills, and numbers the components again without those edges: one fold over the edges, then one pass of Tarjan's
	/// algorithm over them, only where some edge is such a fill. The fold meets the fills taken above each node over every
	/// route that reaches it, which is what `TypeFactsGraph.carrierEdges` reads too.
	///
	/// Only a key that can be taken above its own edge's source is followed: one on two fill edges or more, or one whose
	/// edge leaves a node on a cycle, the only way a route from beneath a fill returns to the call that passes it. A key
	/// on one fill edge whose source is on no cycle reaches only nodes beneath that edge, never its source, so the fold
	/// leaves it out, and where every key is such a key, as in nearly every world, nothing is folded.
	/// - Parameters:
	///   - edgeFillKeys: A column parallel to the edges: the ID of the key of each fill edge's fill
	///     (`ScopeGenerator.fillKey(of:)`), which a call inside the fill passes by name, and -1 for an edge that is no fill.
	///   - keysTakenBeneathFillsByCall: For a call that declares again, in its own place, the levels of an enclosing call
	///     of another call's type that a call inside its fills re-enters (`NodeRecords.callsReenteredBeneath`), the keys of
	///     that enclosing call's fills, which its fills take beside their own.
	mutating func leaveReenteredFillsOutOfComponents(edgeFillKeys: [Int32], keysTakenBeneathFillsByCall: [Int: [Int32]] = [:]) {
		// Key IDs are dense (an interner's), so each key's facts are an array's elements, never a hashed table's.
		let keyCount = Int(edgeFillKeys.max() ?? -1) + 1
		var fillEdgeCountByKey = [Int32](repeating: 0, count: keyCount)
		var leavesCycleByKey = [Bool](repeating: false, count: keyCount)
		for source in nodes.indices {
			var sourceIsOnCycle: Bool?
			for edge in edgeIndices(from: source) where edgeFillKeys[edge] >= 0 {
				let key = Int(edgeFillKeys[edge])
				fillEdgeCountByKey[key] += 1
				let isOnCycle = sourceIsOnCycle ?? self.isOnCycle(source)
				sourceIsOnCycle = isOnCycle
				leavesCycleByKey[key] = leavesCycleByKey[key] || isOnCycle
			}
		}
		let edgeIsFill = edgeFillKeys.map { $0 >= 0 }
		// Each followed key's bit, in key order, and each edge's (-1 for an edge whose key is not followed): the keys taken
		// above a node are a row of words, so meeting two routes is a word-wise and, never a hashed set.
		var bitByKey = [Int](repeating: -1, count: keyCount)
		var followedKeyCount = 0
		for key in 0..<keyCount where fillEdgeCountByKey[key] > 1 || leavesCycleByKey[key] {
			bitByKey[key] = followedKeyCount
			followedKeyCount += 1
		}
		guard followedKeyCount > 0 else { return }
		let edgeBits = edgeFillKeys.map { $0 >= 0 ? bitByKey[Int($0)] : -1 }
		let wordCount = (followedKeyCount + 63) / 64
		// The keys of the fills a call above every route to each node takes beneath one of its fills, a row of `wordCount`
		// words per node, read only once a route has arrived (`isReached`).
		var fillsTakenAbove = [UInt64](repeating: 0, count: nodes.count * wordCount)
		var isReached = [Bool](repeating: false, count: nodes.count)
		func contains(_ bit: Int, takenAbove node: Int) -> Bool {
			fillsTakenAbove[node * wordCount + bit / 64] & (1 << UInt64(bit % 64)) != 0
		}
		var nodesToFold = [Int]()
		for root in nodes.indices where isRoot(root) {
			isReached[root] = true
			nodesToFold.append(root)
		}
		var above = [UInt64](repeating: 0, count: wordCount)
		var beneathFills = [UInt64](repeating: 0, count: wordCount)
		while let source = nodesToFold.popLast() {
			for word in 0..<wordCount {
				above[word] = fillsTakenAbove[source * wordCount + word]
			}
			beneathFills = above
			for edge in edgeIndices(from: source) where edgeBits[edge] >= 0 {
				beneathFills[edgeBits[edge] / 64] |= 1 << UInt64(edgeBits[edge] % 64)
			}
			for key in keysTakenBeneathFillsByCall[source] ?? [] where bitByKey[Int(key)] >= 0 {
				beneathFills[bitByKey[Int(key)] / 64] |= 1 << UInt64(bitByKey[Int(key)] % 64)
			}
			for edge in edgeIndices(from: source) where edgeBits[edge] < 0 || above[edgeBits[edge] / 64] & (1 << UInt64(edgeBits[edge] % 64)) == 0 {
				let target = Int(edgeTargets[edge])
				let arriving = edgeIsFill[edge] ? beneathFills : above
				var changed = !isReached[target]
				for word in 0..<wordCount {
					let met = isReached[target] ? fillsTakenAbove[target * wordCount + word] & arriving[word] : arriving[word]
					changed = changed || met != fillsTakenAbove[target * wordCount + word]
					fillsTakenAbove[target * wordCount + word] = met
				}
				guard changed else { continue }
				isReached[target] = true
				nodesToFold.append(target)
			}
		}
		var isReenteredFill = [Bool](repeating: false, count: edgeTargets.count)
		for source in nodes.indices where isReached[source] {
			for edge in edgeIndices(from: source) where edgeBits[edge] >= 0 {
				isReenteredFill[edge] = contains(edgeBits[edge], takenAbove: source)
			}
		}
		guard isReenteredFill.contains(true) else { return }
		self.isReenteredFill = isReenteredFill
		components = components(leavingOut: isReenteredFill)
	}

	/// The strongly connected components along every edge not in `leftOut`, numbered in the order a walk from each root in
	/// node order completes them, as the building walk numbers them.
	private func components(leavingOut leftOut: [Bool]) -> Components {
		let unvisited = Int32(-1)
		var discoveryByNode = [Int32](repeating: unvisited, count: nodes.count)
		var lowestReachedByNode = [Int32](repeating: 0, count: nodes.count)
		var isOnComponentStack = [Bool](repeating: false, count: nodes.count)
		var componentStack = [Int32]()
		var componentByNode = [Int32](repeating: 0, count: nodes.count)
		var componentSizes = [Int32]()
		var discovered: Int32 = 0
		// Each frame is a node and the position of its next edge.
		var frames = [(node: Int, nextEdge: Int)]()
		for start in nodes.indices where discoveryByNode[start] == unvisited {
			discoveryByNode[start] = discovered
			lowestReachedByNode[start] = discovered
			discovered += 1
			isOnComponentStack[start] = true
			componentStack.append(Int32(start))
			frames.append((start, edgeIndices(from: start).lowerBound))
			while let frame = frames.last {
				if frame.nextEdge < edgeIndices(from: frame.node).upperBound {
					frames[frames.count - 1].nextEdge += 1
					guard !leftOut[frame.nextEdge] else { continue }
					let target = Int(edgeTargets[frame.nextEdge])
					if discoveryByNode[target] == unvisited {
						discoveryByNode[target] = discovered
						lowestReachedByNode[target] = discovered
						discovered += 1
						isOnComponentStack[target] = true
						componentStack.append(Int32(target))
						frames.append((target, edgeIndices(from: target).lowerBound))
					} else if isOnComponentStack[target] {
						lowestReachedByNode[frame.node] = min(lowestReachedByNode[frame.node], discoveryByNode[target])
					}
				} else {
					frames.removeLast()
					if lowestReachedByNode[frame.node] == discoveryByNode[frame.node] {
						var size: Int32 = 0
						while let member = componentStack.popLast() {
							isOnComponentStack[Int(member)] = false
							componentByNode[Int(member)] = Int32(componentSizes.count)
							size += 1
							guard Int(member) != frame.node else { break }
						}
						componentSizes.append(size)
					}
					if let parentFrame = frames.last {
						lowestReachedByNode[parentFrame.node] = min(lowestReachedByNode[parentFrame.node], lowestReachedByNode[frame.node])
					}
				}
			}
		}
		return Components(componentByNode: componentByNode, componentSizes: componentSizes)
	}

	/// The roots the walk started from, in order, each but one an earlier root's walk reached.
	var rootNodes: [Int] {
		storage.rootNodes
	}

	/// Whether a root's walk met a node an earlier root's walk had reached: the nodes from a root on up to the next root
	/// are then not all that the later root reaches.
	var rootsShareNodes: Bool {
		storage.rootsShareNodes
	}

	/// The node the walk first reached the node at `index` from, `nil` for a root.
	func firstParent(of index: Int) -> Int? {
		isRoot(index) ? nil : Int(parentByNode[index])
	}

	/// Whether the node is a root the walk started from, which no earlier root's walk reached.
	func isRoot(_ index: Int) -> Bool {
		Int(parentByNode[index]) == index
	}

	/// The first chain from a root to the node, depth first in edge order, the root first and the node last: the chain
	/// along which the walk first reached it, from the root whose walk reached it.
	func firstRoute(to index: Int) -> [Int] {
		var route = [index]
		var node = index
		while Int(parentByNode[node]) != node {
			node = Int(parentByNode[node])
			route.append(node)
		}
		return route.reversed()
	}

	private struct Frame {
		let node: Int32
		let edges: [Node]
		var nextEdge = 0
	}

	/// The target of every edge, each node's in a run starting at its offset.
	var edgeTargets: [Int32] {
		storage.edgeTargets
	}

	private var slotsByHash: [Int32] {
		storage.slotsByHash
	}

	private var edgeOffsets: [Int32] {
		storage.edgeOffsets
	}

	private var parentByNode: [Int32] {
		storage.parentByNode
	}

	private var componentSizes: [Int32] {
		components.componentSizes
	}

	private var finishedNodeTargets: [Int32] {
		storage.finishedNodeTargets
	}

	/// The graph's columns, held by one reference: a world's build hands its graph to every phase, and the phases' folds
	/// and tables keep it, so a copy of the graph is one reference rather than one per column.
	private let storage: Storage

	private final class Storage: Sendable {
		init(nodes: [Node], slotsByHash: [Int32], edgeOffsets: [Int32], edgeTargets: [Int32], parentByNode: [Int32], finishedNodeTargets: [Int32], rootNodes: [Int], rootsShareNodes: Bool) {
			self.nodes = nodes
			self.slotsByHash = slotsByHash
			self.edgeOffsets = edgeOffsets
			self.edgeTargets = edgeTargets
			self.parentByNode = parentByNode
			self.finishedNodeTargets = finishedNodeTargets
			self.rootNodes = rootNodes
			self.rootsShareNodes = rootsShareNodes
		}

		let nodes: [Node]
		/// Each node's index, by the node's hash (`slotsByHash(of:)`).
		let slotsByHash: [Int32]
		/// Where each node's targets start in `edgeTargets`; the last entry is the number of edges.
		let edgeOffsets: [Int32]
		let edgeTargets: [Int32]
		/// The node the walk first reached each node from; a root's is itself.
		let parentByNode: [Int32]
		/// The target of each edge that enters a node whose walk is finished, in walk order, duplicates kept.
		let finishedNodeTargets: [Int32]
		/// The nodes the walk started from, in order.
		let rootNodes: [Int]
		/// Whether a root's walk met a node an earlier root's walk had reached.
		let rootsShareNodes: Bool
	}

	/// Each node's strongly connected component and each component's size, numbered alike. It lives as long as the graph
	/// that holds it, and a graph that numbers its components again holds the new one in its place.
	private final class Components: Sendable {
		init(componentByNode: [Int32], componentSizes: [Int32]) {
			self.componentByNode = componentByNode
			self.componentSizes = componentSizes
		}

		let componentByNode: [Int32]
		let componentSizes: [Int32]
	}
}

extension Array {
	/// This array in a buffer that holds its count and no more. An array grown by appending keeps up to twice the bytes its
	/// elements take, and a world's graph keeps its columns until its root is lowered: on a module of many mock roots, the
	/// unused halves of every world's columns stayed in the allocator's small blocks all at once. An array whose unused
	/// capacity takes less than 64 bytes keeps it: the allocator's block for it would shrink by a few bytes or not at all,
	/// and a module of many small worlds, a seam's each, paid a new buffer and a copy for every column of every world.
	func trimmedToCount() -> [Element] {
		guard (capacity - count) * MemoryLayout<Element>.stride >= 64 else { return self }
		return Array(unsafeUninitializedCapacity: count) { buffer, initializedCount in
			initializedCount = buffer.initialize(fromContentsOf: self)
		}
	}
}
