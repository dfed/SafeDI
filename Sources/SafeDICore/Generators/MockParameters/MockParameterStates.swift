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
		GenerationWork.record(targets.reduce(targets.count) { $0 + $1.count }, by: .workingOutMockParameters)
	}

	let targets: [[Int32]]
	let graph: OrderedGraph<Int32>
	/// Where the rows of a fold hold each state.
	fileprivate let nodeByState: [Int32]

	/// What each state's own row and the rows of every state beneath it hold.
	func folded(columnCount: Int, _ own: [[Int32]]) -> Rows {
		Rows(
			rows: ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: targets.count, columnCount: columnCount) { node, insert in own[Int(graph.nodes[node])].forEach(insert) },
				hidden: BitRows(rowCount: targets.count, columnCount: columnCount) { _, _ in },
			).rowsCountedForMockParameters,
			nodeByState: nodeByState,
		)
	}

	/// The rows of one fold, by state.
	struct Rows {
		fileprivate let rows: BitRows
		fileprivate let nodeByState: [Int32]

		func columns(of state: Int32) -> [Int32] {
			let columns = rows.columns(inRow: Int(nodeByState[Int(state)]))
			GenerationWork.record(columns.count, by: .listingRowsOfMockParameters)
			return columns
		}

		func columnCount(of state: Int32) -> Int {
			rows.columnCount(inRow: Int(nodeByState[Int(state)]))
		}

		/// The columns of `range` that the row of `state` holds, reading only the words of the row that the range spans.
		func columns(of state: Int32, in range: Range<Int32>, readWordCount: inout Int) -> [Int32] {
			rows.columns(inRow: Int(nodeByState[Int(state)]), in: range, readWordCount: &readWordCount)
		}

		func contains(_ column: Int32, of state: Int32) -> Bool {
			rows.contains(column, inRow: Int(nodeByState[Int(state)]))
		}

		func isEmpty(of state: Int32) -> Bool {
			rows.wordCount(ofRow: Int(nodeByState[Int(state)])) == 0
		}

		/// What the rows of `states` hold together, a bit per column, by word, with the words read counted as part of working
		/// out the parameters of `mock()`.
		func joinedCountedForMockParameters(of states: [Int32]) -> [Int32: UInt64] {
			var joined = [Int32: UInt64]()
			var readWordCount = 0
			for state in states {
				rows.forEachWord(inRow: Int(nodeByState[Int(state)])) { word, bits in
					joined[word, default: 0] |= bits
					readWordCount += 1
				}
			}
			GenerationWork.record(readWordCount, by: .workingOutMockParameters)
			return joined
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
struct MockParameterLists<Item: Sendable> {
	/// - Parameters:
	///   - ownItems: What each state lists itself, as positions in `items`.
	///   - children: The states each state's walk goes on to, in the walk's order.
	init(states: MockParameterStates, items: [Item], ownItems: [[Int32]], rows: MockParameterStates.Rows, children: [[Int32]]) {
		self.items = items
		self.ownItems = ownItems
		self.rows = rows
		self.children = children
		// Where a walk that enters a state that lists nothing itself goes straight on to.
		let graph = states.graph
		componentByState = states.nodeByState.map { graph.componentByNode[Int($0)] }
		var onward = [Int32?](repeating: nil, count: children.count)
		for (node, state) in graph.nodes.enumerated() where ownItems[Int(state)].isEmpty {
			let itemCount = rows.columnCount(of: state)
			let listing = children[Int(state)].filter { rows.columnCount(of: $0) > 0 }
			guard let first = listing.first else { continue }
			// Every row round a cycle holds what the cycle leads to, so only a lone way on says where that is listed first.
			if graph.isOnCycle(node) ? Set(listing).count == 1 : rows.columnCount(of: first) == itemCount {
				onward[Int(state)] = first
			}
		}
		// Each way on ends at a state that lists something itself or has ways to choose from, since its row lists something.
		var next = Array(0..<Int32(children.count))
		var isSettled = onward.map { $0 == nil }
		for state in children.indices where !isSettled[state] {
			var passed = [state]
			var end = state
			while !isSettled[end], let target = onward[end], passed.count <= children.count {
				end = Int(target)
				passed.append(end)
			}
			for passedState in passed {
				next[passedState] = next[end]
				isSettled[passedState] = true
			}
		}
		self.next = next
	}

	/// What the trees of `states` list, in the order a walk of them first meets it.
	func items(from states: [Int32]) -> [Item] {
		walk(from: states, needsStates: false).map(\.item)
	}

	/// The same, each with the state that first lists it.
	func itemsWithStates(from states: [Int32]) -> [(item: Item, state: Int32)] {
		walk(from: states, needsStates: true)
	}

	/// The same: where no caller needs the states, a lone item left beneath a state is listed with that state, unwalked.
	///
	/// A walk that lists several items of a loop goes round the loop, so all mocks that enter one take steps as their number
	/// times its size. Each such mock writes the loop's functions itself, so the steps grow no faster than the lines written.
	/// Once mocks share those functions, this walk has to shrink with them.
	private func walk(from states: [Int32], needsStates: Bool) -> [(item: Item, state: Int32)] {
		// Most mocks take nothing of their trees.
		guard states.contains(where: { !rows.isEmpty(of: $0) }) else { return [] }
		// A bit per listed item, by word, so that a mock sets aside nothing for the module's other items. And per loop how many
		// words of its row are listed already, since all its types share that row.
		var listed = [Int32: UInt64]()
		var listedWordCountByComponent = [Int32: Int]()
		var listedInOrder = [(item: Item, state: Int32)]()
		func list(_ item: Int32, state: Int32) {
			let (word, bit) = item.quotientAndRemainder(dividingBy: 64)
			guard listed[word, default: 0] & 1 << UInt64(bit) == 0 else { return }
			listed[word, default: 0] |= 1 << UInt64(bit)
			listedInOrder.append((items[Int(item)], state))
		}
		var visited = Set<Int32>()
		var pending = Array(states.reversed())
		var stepCount = 0
		defer { GenerationWork.record(stepCount, by: .workingOutMockParameters) }
		while let entered = pending.popLast() {
			stepCount += 1
			let state = next[Int(entered)]
			guard !visited.contains(state), let unlisted = rows.rows.firstColumn(
				inRow: Int(rows.nodeByState[Int(state)]),
				lackedBy: listed,
				passedWordCount: &listedWordCountByComponent[componentByState[Int(state)], default: 0],
				readWordCount: &stepCount,
			) else { continue }
			if unlisted.isOnlyOne, !needsStates {
				list(unlisted.column, state: state)
			} else {
				visited.insert(state)
				for item in ownItems[Int(state)] {
					list(item, state: state)
				}
				pending.append(contentsOf: children[Int(state)].reversed())
			}
		}
		return listedInOrder
	}

	private let items: [Item]
	private let ownItems: [[Int32]]
	private let rows: MockParameterStates.Rows
	private let children: [[Int32]]
	/// The loop, or the state on none, that each state stands on.
	private let componentByState: [Int32]
	/// The state a walk that enters each state starts at.
	private let next: [Int32]
}

extension ReadsFromAbove {
	/// The rows, with what the fold read counted as part of working out the parameters of `mock()`.
	var rowsCountedForMockParameters: BitRows {
		GenerationWork.record(work, by: .workingOutMockParameters)
		return rows
	}
}
