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
	/// Whether the edge to `child` from the last declaration of `path`, which a walk of a function's body meets, re-enters
	/// a fill. A seam's call inside one of the seam's own fills passes the fills it was handed: the fill is not built again,
	/// so its edge closes no cycle and reaches nothing. Every fold that walks a function's body to the calls that close a
	/// cycle on it asks this, so each skips the same edges.
	func reentersFill(_ child: DeclarationID, in path: [DeclarationID]) -> Bool {
		graph.nodes[Int(child)].key.isFill && path.contains { closesCycle(child, on: $0) }
	}

	/// The position on `path` of the declaration that an edge to `child` from its last declaration closes a cycle on, or
	/// `nil` where it closes none. A fill's body calls no function built above the fill, so a type being built there is built
	/// again inside, with functions of its own.
	func positionClosedOn(by child: DeclarationID, in path: [DeclarationID]) -> Int? {
		path.lastIndex { closesCycle(child, on: $0) || graph.nodes[Int($0)].key.isFill }.flatMap { position in
			closesCycle(child, on: path[position]) ? position : nil
		}
	}
}
