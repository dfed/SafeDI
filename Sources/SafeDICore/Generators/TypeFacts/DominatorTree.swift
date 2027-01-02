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

/// Which nodes of a graph every way from its root to a node goes through.
///
/// Each node keeps the numbers a walk of the tree of dominators enters and leaves it with, so a look-up compares two pairs of
/// numbers, however deep the tree is.
struct DominatorTree {
	/// - Parameters:
	///   - dominators: The immediate dominator of each node, -1 for one no way leads to.
	///   - root: The node every way starts at.
	init(immediateDominators dominators: [Int], root: Int) {
		intervals = Self.treeIntervals(dominators: dominators, root: root)
	}

	/// Whether a way leads from the root to `node`, and every such way goes through `dominator`, which may be `node` itself.
	func dominates(_ dominator: Int, _ node: Int) -> Bool {
		let above = intervals[dominator]
		let beneath = intervals[node]
		return above.enter >= 0 && above.enter <= beneath.enter && beneath.leave <= above.leave
	}

	/// The numbers a walk of the tree enters and leaves `node` with, which hold those of the nodes it dominates. They are below twice
	/// the count of nodes.
	func interval(of node: Int) -> (enter: Int, leave: Int) {
		intervals[node]
	}

	/// The entry and leave numbers of each node, (-1, -1) for one no way leads to.
	private let intervals: [(enter: Int, leave: Int)]

	/// The entry and leave numbers of each node in the tree `dominators` gives, (-1, -1) for a node outside it.
	private static func treeIntervals(dominators: [Int], root: Int) -> [(enter: Int, leave: Int)] {
		var children = [[Int]](repeating: [], count: dominators.count)
		for node in dominators.indices where node != root && dominators[node] >= 0 {
			children[dominators[node]].append(node)
		}
		var intervals = [(enter: Int, leave: Int)](repeating: (-1, -1), count: dominators.count)
		var clock = 0
		var frames = [(node: root, isLeaving: false)]
		while let frame = frames.popLast() {
			guard !frame.isLeaving else {
				intervals[frame.node].leave = clock
				clock += 1
				continue
			}
			intervals[frame.node].enter = clock
			clock += 1
			frames.append((frame.node, true))
			for child in children[frame.node].reversed() {
				frames.append((child, false))
			}
		}
		return intervals
	}
}
