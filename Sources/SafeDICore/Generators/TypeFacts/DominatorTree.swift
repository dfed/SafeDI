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
		intervals = MockTreeNamesFromWorld.treeIntervals(dominators: dominators, root: root)
	}

	/// Whether a way leads from the root to `node`, and every such way goes through `dominator`, which may be `node` itself.
	func dominates(_ dominator: Int, _ node: Int) -> Bool {
		let above = intervals[dominator]
		let beneath = intervals[node]
		return above.enter >= 0 && above.enter <= beneath.enter && beneath.leave <= above.leave
	}

	/// Whether a way leads from the root to `node`.
	func reaches(_ node: Int) -> Bool {
		intervals[node].enter >= 0
	}

	/// The entry and leave numbers of each node, (-1, -1) for one no way leads to.
	private let intervals: [(enter: Int, leave: Int)]
}
