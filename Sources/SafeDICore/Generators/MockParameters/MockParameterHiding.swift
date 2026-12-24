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

/// Which of the values a tree leaves to `mock()` a declaration in the tree hides where a type instantiates them: a type
/// between the root and there declares the value's label, so the type that instantiates it reads `mock()`'s value under a
/// name apart from the label.
///
/// A tree builds no declaration again beneath itself. So beneath a type on no loop, every type its tree holds is beneath
/// it, and a row folded once for the module answers for every root. A loop is different: which of its types stands above
/// which depends on the one the root's tree enters it by, so each loop that both declares the label of a value and leads to
/// a type that instantiates it is judged once for each of its types a type outside the loop builds.
struct MockParameterHiding {
	/// - Parameters:
	///   - instantiated: What each state's type instantiates that nothing fulfills, by the column of the value.
	///   - reached: The columns of what the tree of each state instantiates so, the state's own included.
	///   - labelByColumn: The label of each column's value.
	///   - declaredLabels: The labels the type of each state declares, but for those of what it leaves to `mock()`.
	init(states: MockParameterStates, instantiated: [[Int32]], reached: MockParameterStates.Rows, labelByColumn: [String], declaredLabels: [Set<String>]) {
		let graph = states.graph
		var positionByState = [Int32](repeating: 0, count: graph.nodes.count)
		for (position, state) in graph.nodes.enumerated() {
			positionByState[Int(state)] = Int32(position)
		}
		func component(of state: Int32) -> Int32 {
			graph.componentByNode[Int(positionByState[Int(state)])]
		}
		var own = [[Int32]](repeating: [], count: graph.nodes.count)
		var loops = [Int32: [Int32]]()
		for state in graph.nodes.sorted() {
			if graph.isOnCycle(Int(positionByState[Int(state)])) {
				loops[component(of: state), default: []].append(state)
			} else if !declaredLabels[Int(state)].isEmpty {
				let beneath = Set(states.targets[Int(state)].flatMap(reached.columns(of:)))
				own[Int(state)] = beneath.filter { declaredLabels[Int(state)].contains(labelByColumn[Int($0)]) }.sorted()
			}
		}

		// A loop's types stand in the graph once more for each way in, above them, with what the loop hides entered so.
		var targets = states.targets
		var entryByState = [Int32: Int32]()
		for (_, members) in loops.sorted(by: { $0.key < $1.key }) {
			let judgement = Loop(members: members, targets: states.targets, instantiated: instantiated, reached: reached, labelByColumn: labelByColumn, declaredLabels: declaredLabels)
			guard !judgement.contested.isEmpty else { continue }
			for member in members {
				entryByState[member] = Int32(targets.count)
				targets.append([member])
				own.append([])
			}
			self.loops.append(judgement)
		}
		if !entryByState.isEmpty {
			var entered = Set<Int32>()
			for state in 0..<Int32(states.targets.count) {
				targets[Int(state)] = states.targets[Int(state)].map { target in
					guard let entry = entryByState[target], component(of: target) != component(of: state) else { return target }
					entered.insert(target)
					return entry
				}
			}
			for loop in self.loops {
				for member in loop.members where entered.contains(member) {
					own[Int(entryByState[member] ?? member)] = loop.hidden(enteredBy: member)
				}
			}
		}
		self.entryByState = entryByState
		rows = MockParameterStates(targets: targets).folded(columnCount: labelByColumn.count, own)
	}

	/// The columns of what the trees of `states`, a root's children, instantiate where a declaration hides it.
	func hidden(from states: [Int32]) -> Set<Int32> {
		rows.union(of: states.map { entryByState[$0] ?? $0 })
	}

	private var loops = [Loop]()
	private let entryByState: [Int32: Int32]
	private let rows: MockParameterStates.Rows

	/// One loop of the states, and the values whose label some type of it declares that it leads to.
	private struct Loop {
		init(members: [Int32], targets: [[Int32]], instantiated: [[Int32]], reached: MockParameterStates.Rows, labelByColumn: [String], declaredLabels: [Set<String>]) {
			self.members = members
			var indexByState = [Int32: Int32]()
			for (index, member) in members.enumerated() {
				indexByState[member] = Int32(index)
			}
			var labels = Set<String>()
			for member in members {
				labels.formUnion(declaredLabels[Int(member)])
			}
			self.targets = members.map { member in targets[Int(member)].compactMap { indexByState[$0] } }
			var declarersByLabel = [String: [Int32]]()
			for (index, member) in members.enumerated() {
				for label in declaredLabels[Int(member)] {
					declarersByLabel[label, default: []].append(Int32(index))
				}
			}
			// Where the loop instantiates each value, and where a tree leaves the loop for a type that does.
			var contested = [Int32: Contested]()
			for (index, member) in members.enumerated() {
				for column in instantiated[Int(member)] where labels.contains(labelByColumn[Int(column)]) {
					contested[column, default: Contested(declarers: declarersByLabel[labelByColumn[Int(column)]] ?? [])].creators.insert(Int32(index))
				}
				for target in targets[Int(member)] where indexByState[target] == nil {
					for column in reached.columns(of: target) where labels.contains(labelByColumn[Int(column)]) {
						contested[column, default: Contested(declarers: declarersByLabel[labelByColumn[Int(column)]] ?? [])].exits.insert(Int32(index))
					}
				}
			}
			self.contested = contested
			indexOfMember = indexByState
		}

		/// Where one value whose label the loop declares is instantiated in it or beneath it.
		struct Contested {
			let declarers: [Int32]
			var creators = Set<Int32>()
			var exits = Set<Int32>()
		}

		let members: [Int32]
		let contested: [Int32: Contested]
		private let targets: [[Int32]]
		private let indexOfMember: [Int32: Int32]

		/// The columns of the values a tree that enters the loop by `entry` instantiates beneath a declaration of their label.
		func hidden(enteredBy entry: Int32) -> [Int32] {
			guard let start = indexOfMember[entry] else { return [] }
			GenerationWork.record(members.count, by: .workingOutMockParameters)
			let graph = OrderedGraph<Int32>(roots: [start]) { targets[Int($0)] }
			let routes = Routes(graph: graph, dominators: TypeFactsGraph.immediateDominators(of: graph, followsEdge: { _ in true }))
			var hidden = [Int32]()
			for (column, value) in contested.sorted(by: { $0.key < $1.key }) {
				// A declarer the tree leaves the loop from hides what it leads to: the way in reaches every type of the loop.
				let isHidden = value.declarers.contains(where: value.exits.contains)
					|| value.declarers.contains { declarer in
						value.creators.union(value.exits).contains { $0 != declarer && routes.repeatNothing(through: declarer, to: $0) }
					}
				if isHidden {
					hidden.append(column)
				}
			}
			return hidden
		}
	}

	/// The ways round one loop from the type a tree enters it by.
	private struct Routes {
		init(graph: OrderedGraph<Int32>, dominators: [Int]) {
			self.graph = graph
			self.dominators = dominators
			var nodeByMember = [Int32: Int]()
			for (node, member) in graph.nodes.enumerated() {
				nodeByMember[member] = node
			}
			self.nodeByMember = nodeByMember
		}

		/// The most steps a search for one way round takes, a constant, before it counts what no bound rules out as a way.
		private static let searchLimit = 4_096

		/// Whether some way from the entry passes `declarer` and goes on to `end` with no type twice.
		func repeatNothing(through declarer: Int32, to end: Int32) -> Bool {
			guard let declarer = nodeByMember[declarer], let end = nodeByMember[end] else { return false }
			// Every way to the declarer passes what dominates it, so none goes on through one of those.
			var above = Set<Int>()
			var node = declarer
			while node != 0 {
				node = dominators[node]
				above.insert(node)
			}
			guard !above.contains(end), let wayOn = way(from: declarer, to: end, avoiding: above) else { return false }
			let firstWay = Set(graph.firstRoute(to: declarer).dropLast())
			guard way(from: declarer, to: end, avoiding: firstWay) == nil, way(from: 0, to: declarer, avoiding: wayOn) == nil else { return true }
			return searchFindsWay(through: declarer, to: end)
		}

		/// The types after `start` on some way from it to `end` that takes none of `avoided`.
		private func way(from start: Int, to end: Int, avoiding avoided: Set<Int>) -> Set<Int>? {
			guard !avoided.contains(end) else { return nil }
			var previous = [Int: Int]()
			var pending = [start]
			while previous[end] == nil, let node = pending.popLast() {
				for target in graph.edges(from: node) where Int(target) != start && !avoided.contains(Int(target)) && previous[Int(target)] == nil {
					previous[Int(target)] = node
					pending.append(Int(target))
				}
			}
			var way = Set<Int>()
			var node = end
			while node != start {
				guard let before = previous[node] else { return nil }
				way.insert(node)
				node = before
			}
			return way
		}

		/// The same, asked of every way in turn, deepest first.
		private func searchFindsWay(through declarer: Int, to end: Int) -> Bool {
			var steps = 0
			var taken: Set = [0]
			var way = [(node: 0, nextTarget: 0)]
			while let (node, nextTarget) = way.last {
				if node == end, taken.contains(declarer) {
					return true
				}
				steps += 1
				guard steps < Self.searchLimit else { return true }
				let onward = graph.edges(from: node)
				let position = onward.index(onward.startIndex, offsetBy: nextTarget, limitedBy: onward.endIndex) ?? onward.endIndex
				if position < onward.endIndex {
					way[way.count - 1].nextTarget += 1
					let target = Int(onward[position])
					if taken.insert(target).inserted {
						way.append((target, 0))
					}
				} else {
					taken.remove(node)
					way.removeLast()
				}
			}
			return false
		}

		private let graph: OrderedGraph<Int32>
		private let dominators: [Int]
		private let nodeByMember: [Int32: Int]
	}
}
