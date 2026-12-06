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

/// The heads of a world's cycles: where a path enters each strongly connected group of cycle identities, which a fold
/// that goes path by path needs to carry, since a call closes a cycle only on such a head.
enum CycleHeads {
	/// The cycle identities of `world` a path enters a cycle at, each with its place in a fixed order: in each strongly
	/// connected group of the identities' graph, every identity a path from outside the group, or the root, enters it at,
	/// or every identity of a group entered at more than one; then the same in what is left of each group once its heads
	/// are removed, until no group is left (a loop-nesting forest). A call closes a cycle only on such a head.
	static func order(in world: some NodeRecordWholeWorld) -> [CycleID: Int] {
		var nodeByIdentity = [CycleID: Int]()
		var identities = [CycleID]()
		var nodeByDeclaration = [Int]()
		for declaration in 0..<Int32(world.declarationCount) {
			let identity = world.cycle(of: declaration)
			let node = nodeByIdentity[identity] ?? identities.count
			if node == identities.count {
				nodeByIdentity[identity] = node
				identities.append(identity)
			}
			nodeByDeclaration.append(node)
		}
		var successorSets = [Set<Int>](repeating: [], count: identities.count)
		for declaration in 0..<Int32(world.declarationCount) {
			for child in world.edges(from: declaration) {
				successorSets[nodeByDeclaration[Int(declaration)]].insert(nodeByDeclaration[Int(child)])
			}
		}
		let successors = successorSets.map { $0.sorted() }
		var predecessors = [[Int]](repeating: [], count: identities.count)
		for (node, nodeSuccessors) in successors.enumerated() {
			for successor in nodeSuccessors {
				predecessors[successor].append(node)
			}
		}
		let root = nodeByDeclaration[Int(world.declaration(of: world.rootVariant))]
		var headOrder = [CycleID: Int]()
		var groups = [Array(0..<identities.count)]
		while let group = groups.popLast() {
			let isInGroup = Set(group)
			for component in stronglyConnectedComponents(of: group, isIn: isInGroup, successors: successors) {
				let isInComponent = Set(component)
				guard component.count > 1 || successors[component[0]].contains(component[0]) else { continue }
				let entries = component.filter { node in node == root || predecessors[node].contains { !isInComponent.contains($0) } }
				// A group a path may enter at more than one identity is closed on wherever a path entering at one meets another
				// member again before the head it entered at: entering at `b`, a path may reach `a` for the first time and then a
				// member it met between them, so every member of such a group is a head.
				let heads = entries.count > 1 ? component : entries
				for head in heads where headOrder[identities[head]] == nil {
					headOrder[identities[head]] = headOrder.count
				}
				let rest = component.filter { !heads.contains($0) }
				if !rest.isEmpty, !heads.isEmpty {
					groups.append(rest)
				}
			}
		}
		return headOrder
	}

	/// The strongly connected components of the subgraph of `nodes`, in an iterative walk (Tarjan's).
	private static func stronglyConnectedComponents(of nodes: [Int], isIn: Set<Int>, successors: [[Int]]) -> [[Int]] {
		var index = [Int: Int]()
		var lowLink = [Int: Int]()
		var onStack = Set<Int>()
		var stack = [Int]()
		var components = [[Int]]()
		var nextIndex = 0
		for start in nodes where index[start] == nil {
			var work: [(node: Int, next: Int)] = [(start, 0)]
			index[start] = nextIndex
			lowLink[start] = nextIndex
			nextIndex += 1
			stack.append(start)
			onStack.insert(start)
			while let top = work.last {
				let nodeSuccessors = successors[top.node]
				if top.next < nodeSuccessors.count {
					work[work.count - 1].next += 1
					let successor = nodeSuccessors[top.next]
					guard isIn.contains(successor) else { continue }
					if let successorIndex = index[successor] {
						if onStack.contains(successor) {
							lowLink[top.node] = min(lowLink[top.node] ?? 0, successorIndex)
						}
					} else {
						index[successor] = nextIndex
						lowLink[successor] = nextIndex
						nextIndex += 1
						stack.append(successor)
						onStack.insert(successor)
						work.append((successor, 0))
					}
					continue
				}
				work.removeLast()
				if let parent = work.last {
					lowLink[parent.node] = min(lowLink[parent.node] ?? 0, lowLink[top.node] ?? 0)
				}
				guard lowLink[top.node] == index[top.node] else { continue }
				let start = stack.lastIndex(of: top.node) ?? stack.startIndex
				let component = Array(stack[start...])
				stack.removeSubrange(start...)
				onStack.subtract(component)
				components.append(component.sorted())
			}
		}
		return components
	}
}
