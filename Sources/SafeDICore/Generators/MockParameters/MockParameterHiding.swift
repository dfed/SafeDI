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
/// a type that instantiates it is judged for each of its types a tree can enter it by, all of them together.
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
			for loop in self.loops where loop.members.contains(where: entered.contains) {
				for (member, hidden) in zip(loop.members, loop.hiddenByEntry()) {
					own[Int(entryByState[member] ?? member)] = hidden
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

		/// By member, the columns of the values a tree that enters the loop there instantiates beneath a declaration of their
		/// label.
		func hiddenByEntry() -> [[Int32]] {
			var hidden = [[Int32]](repeating: [], count: members.count)
			let ways = LoopWays(targets: targets, searchLimit: LoopWays.searchLimit(questionCount: contested.count * members.count))
			for (column, value) in contested.sorted(by: { $0.key < $1.key }) {
				// A declarer the tree leaves the loop from hides what it leads to: the way in reaches every type of the loop.
				let isHidden = value.declarers.contains(where: value.exits.contains)
					? [Bool](repeating: true, count: members.count)
					: ways.repeatingNothing(through: value.declarers, to: value.creators.union(value.exits).sorted())
				for entry in members.indices where isHidden[entry] {
					hidden[entry].append(column)
				}
			}
			return hidden
		}
	}

	/// The ways round one loop, asked of all its types at once.
	///
	/// Whether some way from one type through a second to a third repeats no type has no answer in fewer steps than a search
	/// of the ways in every loop, but most types are told apart by one way on from the second, and by the types that every way
	/// to the second and every way on from it pass. Each costs one walk of the loop, for all the types the ways start from,
	/// so the walks grow with the loop's size times the labels it contests; only what they leave open is searched.
	private struct LoopWays {
		/// - Parameters:
		///   - targets: The types of the loop each builds, by position.
		///   - searchLimit: The most steps one search takes.
		init(targets: [[Int32]], searchLimit: Int) {
			self.targets = targets
			self.searchLimit = searchLimit
			var sources = [[Int32]](repeating: [], count: targets.count)
			for (source, sourceTargets) in targets.enumerated() {
				for target in sourceTargets {
					sources[Int(target)].append(Int32(source))
				}
			}
			self.sources = sources
		}

		/// The most steps a search takes in a loop that asks at most `questionCount`: together, a constant for a loop of few
		/// questions and `leastSearchLimit` each for one of many. It counts what no search ends in time as a way.
		static func searchLimit(questionCount: Int) -> Int {
			max(leastSearchLimit, stepsOfAllSearches / max(questionCount, 1))
		}

		private static let leastSearchLimit = 64
		private static let stepsOfAllSearches = 1 << 18

		/// By type, whether some way from it passes one of `declarers` and goes on to another type, one of `ends`, with no type
		/// twice.
		func repeatingNothing(through declarers: [Int32], to ends: [Int32]) -> [Bool] {
			var hasWay = [Bool](repeating: false, count: targets.count)
			var openCount = targets.count
			// The types a way from which some declarer may still have.
			var mayHaveWay = [Bool](repeating: false, count: targets.count)
			for declarer in declarers.map(Int.init) where openCount > 0 {
				var isEnd = [Bool](repeating: false, count: targets.count)
				for end in ends where end != declarer {
					isEnd[Int(end)] = true
				}
				let wayOn = nearestWay(from: declarer, toAnyOf: isEnd)
				guard !wayOn.isEmpty else { continue }
				var isTaken = [Bool](repeating: false, count: targets.count)
				for type in wayOn {
					isTaken[type] = true
				}
				for type in walk(from: declarer, along: sources, avoiding: isTaken) where !hasWay[type] {
					hasWay[type] = true
					openCount -= 1
				}
				guard openCount > 0 else { break }
				for type in typesWithNoSharedPass(through: declarer, toAnyOf: isEnd) {
					mayHaveWay[type] = true
				}
			}
			guard openCount > 0 else { return hasWay }
			var isDeclarer = [Bool](repeating: false, count: targets.count)
			for declarer in declarers {
				isDeclarer[Int(declarer)] = true
			}
			var isEnd = [Bool](repeating: false, count: targets.count)
			for end in ends {
				isEnd[Int(end)] = true
			}
			for entry in targets.indices where !hasWay[entry] && mayHaveWay[entry] {
				hasWay[entry] = searchFindsWay(from: entry, throughAnyOf: isDeclarer, toAnyOf: isEnd)
			}
			return hasWay
		}

		/// The types after `start` on a shortest way from it to one of `ends`: none where there is none.
		private func nearestWay(from start: Int, toAnyOf isEnd: [Bool]) -> [Int] {
			var previous = [Int](repeating: -1, count: targets.count)
			var entered = [start]
			var position = 0
			defer { GenerationWork.record(position, by: .workingOutMockParameters) }
			while position < entered.count {
				let type = entered[position]
				position += 1
				if isEnd[type] {
					var way = [Int]()
					var passed = type
					while passed != start {
						way.append(passed)
						passed = previous[passed]
					}
					return way
				}
				for target in targets[type].map(Int.init) where target != start && previous[target] < 0 {
					previous[target] = type
					entered.append(target)
				}
			}
			return []
		}

		/// The types a walk from `start` along `edges` enters, itself included, that enters none of `isAvoided`.
		private func walk(from start: Int, along edges: [[Int32]], avoiding isAvoided: [Bool]) -> [Int] {
			var isEntered = isAvoided
			isEntered[start] = true
			var entered = [start]
			var position = 0
			while position < entered.count {
				for next in edges[entered[position]].map(Int.init) where !isEntered[next] {
					isEntered[next] = true
					entered.append(next)
				}
				position += 1
			}
			GenerationWork.record(position, by: .workingOutMockParameters)
			return entered
		}

		/// The types from which no type is on every way to `declarer` and on every way on from it to one of `ends` too: every
		/// other type's ways through `declarer` pass that type twice.
		private func typesWithNoSharedPass(through declarer: Int, toAnyOf isEnd: [Bool]) -> [Int] {
			// Every way on ends at one more node, after the ends, so what every way on passes is above it.
			let afterEnds = Int32(targets.count)
			let waysOn = OrderedGraph<Int32>(root: Int32(declarer)) { type in
				type == afterEnds ? [] : targets[Int(type)] + (isEnd[Int(type)] ? [afterEnds] : [])
			}
			var isOnEveryWayOn = [Bool](repeating: false, count: targets.count)
			let aboveOnWaysOn = TypeFactsGraph.immediateDominators(of: waysOn) { _ in true }
			var passed = waysOn.index(of: afterEnds).map { aboveOnWaysOn[$0] } ?? 0
			while passed != 0 {
				isOnEveryWayOn[Int(waysOn.nodes[passed])] = true
				passed = aboveOnWaysOn[passed]
			}
			let waysTo = OrderedGraph<Int32>(root: Int32(declarer)) { sources[Int($0)] }
			let aboveOnWaysTo = TypeFactsGraph.immediateDominators(of: waysTo) { _ in true }
			GenerationWork.record(waysOn.nodes.count + waysTo.nodes.count, by: .workingOutMockParameters)
			// Each type under what is above it in the ways to the declarer, from the declarer down.
			var beneath = [[Int]](repeating: [], count: waysTo.nodes.count)
			for (node, above) in aboveOnWaysTo.enumerated() where node != 0 {
				beneath[above].append(node)
			}
			var types = [Int]()
			var pending = [0]
			while let node = pending.popLast() {
				let type = Int(waysTo.nodes[node])
				guard !isOnEveryWayOn[type] else { continue }
				types.append(type)
				pending.append(contentsOf: beneath[node])
			}
			return types
		}

		/// Whether some way from `entry` passes one of `isDeclarer` and goes on to another type, one of `isEnd`, with no type
		/// twice, asked of every way in turn, deepest first.
		private func searchFindsWay(from entry: Int, throughAnyOf isDeclarer: [Bool], toAnyOf isEnd: [Bool]) -> Bool {
			var steps = 0
			defer { GenerationWork.record(steps, by: .workingOutMockParameters) }
			var taken: Set = [entry]
			var way = [(type: entry, nextTarget: 0, hasPassedDeclarer: isDeclarer[entry])]
			while let (type, nextTarget, hasPassedDeclarer) = way.last {
				steps += 1
				guard steps < searchLimit else { return true }
				guard nextTarget < targets[type].count else {
					taken.remove(type)
					way.removeLast()
					continue
				}
				way[way.count - 1].nextTarget += 1
				let target = Int(targets[type][nextTarget])
				guard taken.insert(target).inserted else { continue }
				if hasPassedDeclarer, isEnd[target] {
					return true
				}
				way.append((target, 0, hasPassedDeclarer || isDeclarer[target]))
			}
			return false
		}

		private let targets: [[Int32]]
		private let sources: [[Int32]]
		private let searchLimit: Int
	}
}
