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

/// The states a walk of the module's declarations enters, a declaration built outside or inside a `@Sendable` function each,
/// joined by what each builds, and the folds over them: `2 * declaration`, and one more inside.
struct MockParameterStates {
	/// - Parameter targets: The states each state's declaration builds, in the order a walk visits them.
	init(targets: [[Int32]]) {
		self.targets = targets
		let graph = OrderedGraph<Int32>(roots: (0..<Int32(targets.count)).map(\.self)) { targets[Int($0)] }
		var nodeByState = [Int32](repeating: 0, count: targets.count)
		for (node, state) in graph.nodes.enumerated() {
			nodeByState[Int(state)] = Int32(node)
		}
		self.graph = graph
		self.nodeByState = nodeByState
	}

	let targets: [[Int32]]
	let graph: OrderedGraph<Int32>
	/// Where the rows of a fold hold each state.
	private let nodeByState: [Int32]

	/// What each state's own row and the rows of every state beneath it hold.
	func folded(columnCount: Int, _ own: [[Int32]]) -> Rows {
		Rows(
			rows: ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: targets.count, columnCount: columnCount) { node, insert in own[Int(graph.nodes[node])].forEach(insert) },
				hidden: BitRows(rowCount: targets.count, columnCount: columnCount) { _, _ in },
			).rows,
			nodeByState: nodeByState,
		)
	}

	/// The rows of one fold, by state.
	struct Rows {
		fileprivate let rows: BitRows
		fileprivate let nodeByState: [Int32]

		func columns(of state: Int32) -> [Int32] {
			rows.columns(inRow: Int(nodeByState[Int(state)]))
		}

		/// What the rows of `states` hold together.
		func union(of states: [Int32]) -> Set<Int32> {
			var union = Set<Int32>()
			for state in states {
				union.formUnion(columns(of: state))
			}
			return union
		}
	}
}

/// What a walk of the states lists, in the order it first meets each item, without walking what lists nothing.
///
/// A walk enters a state only where its row holds an item the walk has not listed, and goes straight past every state that
/// lists nothing itself and whose first child that lists anything lists all of it (`next`), so its work is bounded by what
/// it lists.
struct MockParameterLists<Item: Hashable & Sendable> {
	/// - Parameters:
	///   - ownItems: What each state lists itself, as positions in `items`.
	///   - children: The states each state's walk goes on to, in the walk's order.
	init(states: MockParameterStates, items: [Item], ownItems: [[Int32]], rows: MockParameterStates.Rows, children: [[Int32]]) {
		self.items = items
		self.ownItems = ownItems
		self.rows = rows
		self.children = children
		var next = Array(0..<Int32(children.count))
		let graph = states.graph
		// A component's number is lower than that of every component that reaches it.
		for node in graph.nodes.indices.sorted(by: { graph.componentByNode[$0] < graph.componentByNode[$1] }) {
			let state = Int(graph.nodes[node])
			guard ownItems[state].isEmpty, !graph.isOnCycle(node) else { continue }
			let itemCount = rows.columns(of: Int32(state)).count
			guard itemCount > 0, let first = children[state].first(where: { !rows.columns(of: $0).isEmpty }), rows.columns(of: first).count == itemCount else { continue }
			next[state] = next[Int(first)]
		}
		self.next = next
	}

	/// What the trees of `states` list, in the order a walk of them first meets it.
	func items(from states: [Int32]) -> [Item] {
		var listed = Set<Int32>()
		var listedInOrder = [Item]()
		var visited = Set<Int32>()
		var pending = Array(states.reversed())
		while let entered = pending.popLast() {
			let state = next[Int(entered)]
			guard !visited.contains(state), rows.columns(of: state).contains(where: { !listed.contains($0) }) else { continue }
			visited.insert(state)
			for item in ownItems[Int(state)] where listed.insert(item).inserted {
				listedInOrder.append(items[Int(item)])
			}
			pending.append(contentsOf: children[Int(state)].reversed())
		}
		return listedInOrder
	}

	private let items: [Item]
	private let ownItems: [[Int32]]
	private let rows: MockParameterStates.Rows
	private let children: [[Int32]]
	/// The state a walk that enters each state starts at.
	private let next: [Int32]
}
