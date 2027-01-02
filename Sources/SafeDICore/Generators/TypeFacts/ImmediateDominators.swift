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

/// Finds, for each node of a graph, the last node every path from the entry to it leads through.
enum ImmediateDominators {
	/// The immediate dominator of each node, by node, the entry’s being itself, and `unreached` for a node no path from the
	/// entry leads to. `target` reads the node a successor leads to.
	///
	/// Lengauer and Tarjan’s "A Fast Algorithm for Finding Dominators in a Flowgraph", with path compression alone: it reads
	/// each edge a few times, with a logarithm for the compressed paths, however the graph is shaped. An iteration until no
	/// dominator changes climbs the whole chain again for each type of a chain that builds a type all of them share.
	static func find<Successor>(from entry: Int, successors: [[Successor]], target: (Successor) -> Int) -> [Int] {
		// The nodes in the order a depth-first walk enters them, with its own stack, since a graph can be as deep as the
		// module has types. From here on a node is its number in that order.
		var numbers = [Int](repeating: unreached, count: successors.count)
		numbers[entry] = 0
		var nodes = [entry]
		var parents = [0]
		var path = [(node: entry, nextSuccessor: 0)]
		while let (node, nextSuccessor) = path.last {
			if nextSuccessor < successors[node].count {
				path[path.count - 1].nextSuccessor += 1
				let next = target(successors[node][nextSuccessor])
				if numbers[next] == unreached {
					numbers[next] = nodes.count
					nodes.append(next)
					parents.append(numbers[node])
					path.append((next, 0))
				}
			} else {
				path.removeLast()
			}
		}
		var predecessors = [[Int]](repeating: [], count: nodes.count)
		var edgeCount = 0
		for (number, node) in nodes.enumerated() {
			edgeCount += successors[node].count
			for successor in successors[node] {
				predecessors[numbers[target(successor)]].append(number)
			}
		}
		var forest = Forest(count: nodes.count)
		var dominators = [Int](repeating: 0, count: nodes.count)
		var nodesBySemidominator = [[Int]](repeating: [], count: nodes.count)
		for node in nodes.indices.dropFirst().reversed() {
			for predecessor in predecessors[node] {
				forest.semidominators[node] = min(forest.semidominators[node], forest.semidominators[forest.lowest(above: predecessor)])
			}
			nodesBySemidominator[forest.semidominators[node]].append(node)
			let parent = parents[node]
			forest.parents[node] = parent
			for dominated in nodesBySemidominator[parent] {
				let lowest = forest.lowest(above: dominated)
				// Where the two differ, `lowest` has the same dominator, which the last pass reads from it.
				dominators[dominated] = forest.semidominators[lowest] < forest.semidominators[dominated] ? lowest : parent
			}
			nodesBySemidominator[parent] = []
		}
		var immediateDominators = [Int](repeating: unreached, count: successors.count)
		immediateDominators[entry] = entry
		for node in nodes.indices.dropFirst() {
			if dominators[node] != forest.semidominators[node] {
				dominators[node] = dominators[dominators[node]]
			}
			immediateDominators[nodes[node]] = nodes[dominators[node]]
		}
		GenerationWork.record(nodes.count + edgeCount + forest.climbedCount, by: .findingDominators)
		return immediateDominators
	}

	/// What `find(from:successors:target:)` holds for a node no path leads to.
	static let unreached = -1

	/// The trees of the nodes handled so far, whose paths shorten as they are read.
	private struct Forest {
		init(count: Int) {
			semidominators = Array(0..<count)
			lowest = semidominators
			parents = [Int](repeating: unreached, count: count)
		}

		var semidominators: [Int]
		/// The parent of each node, or an ancestor its path was shortened to.
		var parents: [Int]
		/// The nodes climbed so far, once for each path that led through them.
		private(set) var climbedCount = 0
		/// The node with the lowest semidominator on the path between each node and its parent, the node included.
		private var lowest: [Int]

		/// The node with the lowest semidominator on the path from `node` up to its tree’s root, the root left out unless it is
		/// `node`.
		mutating func lowest(above node: Int) -> Int {
			guard parents[node] != unreached else { return node }
			var path = [Int]()
			var current = node
			while parents[parents[current]] != unreached {
				path.append(current)
				current = parents[current]
			}
			climbedCount += path.count
			for node in path.reversed() {
				let parent = parents[node]
				if semidominators[lowest[parent]] < semidominators[lowest[node]] {
					lowest[node] = lowest[parent]
				}
				parents[node] = parents[parent]
			}
			return lowest[node]
		}
	}
}
