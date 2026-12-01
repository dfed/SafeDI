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
/// named by its position, a dense 32-bit ID. No `Set` or `Dictionary` order reaches a result: the one hash table only
/// finds a node's position while the graph is built and when a caller asks for one.
///
/// Built once by the one walk, on an explicit stack, and never changed. Its facts are columns of 32-bit positions: the
/// targets of every node's edges in one array, with each node's offset into it, the node each was first reached from,
/// and each node's component. It holds them, the nodes and the table of their positions for as long as its owner
/// keeps it.
struct OrderedGraph<Node: Hashable & Sendable>: Sendable {
	/// Walks from `root`, asking `edges` once for each node, when the walk first reaches it.
	init(root: Node, edges: (Node) -> [Node]) {
		self.init(roots: [root], edges: edges)
	}

	/// Walks from each of `roots` in order, asking `edges` once for each node, when the walk first reaches it. A root an
	/// earlier root's walk reached is a node already, and starts no walk of its own.
	init(roots: [Node], edges: (Node) -> [Node]) {
		var walk = Walk()
		for root in roots where walk.indexByNode.index(of: root, among: walk.nodes) == nil {
			walk.reach(root, from: nil, edges: edges)
			walk.run(edges: edges)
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
		nodes = walk.nodes
		indexByNode = walk.indexByNode
		self.edgeOffsets = edgeOffsets
		self.edgeTargets = edgeTargets
		parentByNode = walk.parentByNode
		componentByNode = walk.componentByNode
		componentSizes = walk.componentSizes
		finishedNodeTargets = walk.finishedNodeTargets
	}

	/// The state of the walk while the graph is built, which dies with the build.
	private struct Walk {
		var nodes = [Node]()
		var indexByNode = NodeIndexTable()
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
			indexByNode.insert(index, among: nodes)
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
					if let targetIndex = indexByNode.index(of: target, among: nodes) {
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
	let nodes: [Node]

	/// The strongly connected component of each node. Components are numbered in the order the walk completes them, so a
	/// component's number is lower than that of every other component that reaches it.
	let componentByNode: [Int32]

	/// How many components the graph has.
	var componentCount: Int {
		componentSizes.count
	}

	func index(of node: Node) -> Int? {
		indexByNode.index(of: node, among: nodes).map(Int.init)
	}

	/// The targets of the node's edges, in the order its edges were given.
	/// The position of the node's first edge among every node's edges, in node order: an edge's position is this plus its
	/// index among the node's edges.
	func edgeOffset(of index: Int) -> Int {
		Int(edgeOffsets[index])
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

	/// Whether the node is on a cycle: its component holds another node, or it has an edge to itself.
	func isOnCycle(_ index: Int) -> Bool {
		componentSizes[Int(componentByNode[index])] > 1 || edges(from: index).contains(Int32(index))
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

	private let indexByNode: NodeIndexTable

	/// Each node's position in `nodes`, found by the node's hash: an open-addressed table of positions alone, which a
	/// lookup compares against `nodes`, so the graph holds each node once rather than again as a dictionary's key. A mock
	/// world's top graph is kept for the module's mock generation, and a dictionary of its declarations was most of what
	/// each world held (`TypeFactsDeclaration`, 11 MB over 152 worlds of 150 mocks). It holds four bytes per slot, with
	/// at most half its slots filled, for as long as its graph lives. Only lookups read it: nothing iterates it, so the
	/// order a process's hash seed gives its slots reaches no output.
	private struct NodeIndexTable: Sendable {
		/// Each slot's node position, or `-1` for an empty slot; the count is a power of two, or zero before any insert.
		private var slots = [Int32]()
		private var count = 0

		/// The position of `node` among `nodes`, the array the positions were inserted from.
		func index(of node: Node, among nodes: [Node]) -> Int32? {
			guard !slots.isEmpty else { return nil }
			let mask = slots.count - 1
			var slot = node.hashValue & mask
			// At most half the slots are filled, so the probe meets an empty slot when the node is absent.
			while slots[slot] >= 0, nodes[Int(slots[slot])] != node {
				slot = (slot + 1) & mask
			}
			let index = slots[slot]
			guard index >= 0 else { return nil }
			return index
		}

		/// Records the position of `nodes[index]`, a node not yet in the table.
		mutating func insert(_ index: Int32, among nodes: [Node]) {
			if (count + 1) * 2 > slots.count {
				var grown = Self()
				grown.slots = [Int32](repeating: -1, count: max(16, slots.count * 2))
				for filledIndex in slots where filledIndex >= 0 {
					grown.place(filledIndex, hashValue: nodes[Int(filledIndex)].hashValue)
				}
				grown.count = count
				self = grown
			}
			place(index, hashValue: nodes[Int(index)].hashValue)
			count += 1
		}

		private mutating func place(_ index: Int32, hashValue: Int) {
			let mask = slots.count - 1
			var slot = hashValue & mask
			while slots[slot] >= 0 {
				slot = (slot + 1) & mask
			}
			slots[slot] = index
		}
	}

	/// Where each node's targets start in `edgeTargets`; the last entry is the number of edges.
	private let edgeOffsets: [Int32]
	/// The target of every edge, each node's in a run starting at its offset.
	let edgeTargets: [Int32]
	/// The node the walk first reached each node from; a root's is itself.
	private let parentByNode: [Int32]
	private let componentSizes: [Int32]
	/// The target of each edge that enters a node whose walk is finished, in walk order, duplicates kept.
	private let finishedNodeTargets: [Int32]
}
