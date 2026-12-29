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
	/// The label of a value, apart for the values `mock()` takes as parameters and for those it takes only as overrides:
	/// twice the label's ID, and one more for an override.
	typealias Label = Int32

	/// The label whose ID is `labelID`, for a parameter or for an override.
	static func label(_ labelID: Int32, isOfOverride: Bool) -> Label {
		2 * labelID + (isOfOverride ? 1 : 0)
	}

	/// - Parameters:
	///   - instantiated: What each state's type instantiates that nothing fulfills, by the column of the value.
	///   - reached: The columns of what the tree of each state instantiates so, the state's own included.
	///   - labelByColumn: The label of each column's value.
	///   - declaredLabels: The labels the type of each state declares, but for those of what it leaves to `mock()`.
	init(states: MockParameterStates, instantiated: [[Int32]], reached: MockParameterStates.Rows, labelByColumn: [Label], declaredLabels: [Set<Label>]) {
		let graph = states.graph
		var positionByState = [Int32](repeating: 0, count: graph.nodes.count)
		for (position, state) in graph.nodes.enumerated() {
			positionByState[Int(state)] = Int32(position)
		}
		func component(of state: Int32) -> Int32 {
			graph.componentByNode[Int(positionByState[Int(state)])]
		}
		var columnsByLabel = [Label: [Int32]]()
		for (column, label) in labelByColumn.enumerated() {
			columnsByLabel[label, default: []].append(Int32(column))
		}
		var own = [[Int32]](repeating: [], count: graph.nodes.count)
		var loops = [Int32: [Int32]]()
		for state in graph.nodes.sorted() {
			if graph.isOnCycle(Int(positionByState[Int(state)])) {
				loops[component(of: state), default: []].append(state)
			} else if !declaredLabels[Int(state)].isEmpty {
				// A type asks only for the values of the labels it declares, never for all that its tree leaves to `mock()`.
				let asked = declaredLabels[Int(state)].flatMap { columnsByLabel[$0] ?? [] }.sorted()
				GenerationWork.record(asked.count, by: .workingOutMockParameters)
				own[Int(state)] = asked.filter { column in states.targets[Int(state)].contains { reached.contains(column, of: $0) } }
			}
		}

		// A loop's types stand in the graph once more for each way in, above them, with what the loop hides entered so.
		var targets = states.targets
		var entryByState = [Int32: Int32]()
		var unsettled = [Int: [Int32]]()
		for (_, members) in loops.sorted(by: { $0.key < $1.key }) {
			let judgement = Loop(members: members, targets: states.targets, instantiated: instantiated, reached: reached, labelByColumn: labelByColumn, columnsByLabel: columnsByLabel, declaredLabels: declaredLabels)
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
				for (member, hidden, unsettledColumns) in loop.hiddenByEntry(among: entered) {
					let entry = Int(entryByState[member] ?? member)
					own[entry] = hidden
					if !unsettledColumns.isEmpty {
						unsettled[entry] = unsettledColumns
					}
				}
			}
		}
		self.entryByState = entryByState
		let states = MockParameterStates(targets: targets)
		rows = states.folded(columnCount: labelByColumn.count, own)
		unsettledRows = unsettled.isEmpty ? nil : states.folded(columnCount: labelByColumn.count, targets.indices.map { unsettled[$0] ?? [] })
	}

	/// The columns of what the trees of `states`, a root's children, instantiate where a declaration hides it, and of what
	/// they may, in a loop with too many ways round to follow them all.
	func hidden(from states: [Int32]) -> (known: Set<Int32>, unsettled: Set<Int32>) {
		let entered = states.map { entryByState[$0] ?? $0 }
		let known = rows.union(of: entered)
		return (known, unsettledRows.map { $0.union(of: entered).subtracting(known) } ?? [])
	}

	private var loops = [Loop]()
	private let entryByState: [Int32: Int32]
	private let rows: MockParameterStates.Rows
	private let unsettledRows: MockParameterStates.Rows?

	/// One loop of the states, and the values whose label some type of it declares that it leads to.
	private struct Loop {
		init(members: [Int32], targets: [[Int32]], instantiated: [[Int32]], reached: MockParameterStates.Rows, labelByColumn: [Label], columnsByLabel: [Label: [Int32]], declaredLabels: [Set<Label>]) {
			self.members = members
			var indexByState = [Int32: Int32]()
			for (index, member) in members.enumerated() {
				indexByState[member] = Int32(index)
			}
			var labels = Set<Label>()
			for member in members {
				labels.formUnion(declaredLabels[Int(member)])
			}
			self.targets = members.map { member in targets[Int(member)].compactMap { indexByState[$0] } }
			var declarersByLabel = [Label: [Int32]]()
			for (index, member) in members.enumerated() {
				for label in declaredLabels[Int(member)] {
					declarersByLabel[label, default: []].append(Int32(index))
				}
			}
			let asked = labels.flatMap { columnsByLabel[$0] ?? [] }
			// Where the loop instantiates each value, and where a tree leaves the loop for a type that does.
			var contested = [Int32: Contested]()
			for (index, member) in members.enumerated() {
				for column in instantiated[Int(member)] where labels.contains(labelByColumn[Int(column)]) {
					contested[column, default: Contested(declarers: declarersByLabel[labelByColumn[Int(column)]] ?? [])].creators.insert(Int32(index))
				}
				for target in targets[Int(member)] where indexByState[target] == nil {
					let columns = reached.columnCount(of: target) <= asked.count
						? reached.columns(of: target).filter { labels.contains(labelByColumn[Int($0)]) }
						: asked.filter { reached.contains($0, of: target) }
					GenerationWork.record(min(reached.columnCount(of: target), asked.count), by: .workingOutMockParameters)
					for column in columns {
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

		/// By each of `entered`, the members a tree enters the loop by, the columns of the values such a tree instantiates
		/// beneath a declaration of their label, and of those it may (`LoopWays.searched(_:)`).
		func hiddenByEntry(among entered: Set<Int32>) -> [(member: Int32, hidden: [Int32], unsettled: [Int32])] {
			let entries = members.indices.filter { entered.contains(members[$0]) }
			guard !entries.isEmpty else { return [] }
			let ways = LoopWays(targets: targets)
			let columns = contested.keys.sorted()
			var hidden = [[Int32]](repeating: [], count: members.count)
			var questionsByEntry = [[LoopWays.Question]](repeating: [], count: members.count)
			for column in columns {
				guard let value = contested[column] else { continue }
				let question = LoopWays.Question(column: column, declarers: value.declarers, ends: value.creators.union(value.exits).sorted())
				// A declarer the tree leaves the loop from hides what it leads to: the way in reaches every type of the loop.
				let settled = value.declarers.contains(where: value.exits.contains)
					? (hasWay: [Bool](repeating: true, count: members.count), isOpen: [Bool](repeating: false, count: members.count))
					: ways.settled(question)
				for entry in entries {
					if settled.hasWay[entry] {
						hidden[entry].append(column)
					} else if settled.isOpen[entry] {
						questionsByEntry[entry].append(question)
					}
				}
			}
			var unsettled = [[Int32]](repeating: [], count: members.count)
			for (entry, found, leftOpen) in ways.searched(questionsByEntry) {
				hidden[entry] += found
				unsettled[entry] = leftOpen
			}
			return entries.map { (members[$0], hidden[$0].sorted(), unsettled[$0]) }
		}
	}

	/// The ways round one loop, asked of all its types at once.
	///
	/// Whether some way from one type through a second to a third repeats no type has no answer in fewer steps than a search
	/// of the ways in every loop, but most types are told apart by one way on from the second, and by the types that every way
	/// to the second and every way on from it pass. Each costs one walk of the loop, for all the types the ways start from,
	/// so the walks grow with the loop's size times the labels it contests; only what they leave open is searched.
	private struct LoopWays {
		/// Whether some way passes one of `declarers` and goes on to another type, one of `ends`, with no type twice, asked for
		/// the value of `column`.
		struct Question {
			let column: Int32
			let declarers: [Int32]
			let ends: [Int32]
		}

		/// - Parameter targets: The types of the loop each builds, by position.
		init(targets: [[Int32]]) {
			self.targets = targets
			var sources = [[Int32]](repeating: [], count: targets.count)
			for (source, sourceTargets) in targets.enumerated() {
				for target in sourceTargets {
					sources[Int(target)].append(Int32(source))
				}
			}
			self.sources = sources
		}

		/// By type, whether some way from it answers `question`, and whether the walks leave that open.
		///
		/// Beneath the declarer nearest to an end, all types have a way but those between the two, so it is asked first. What
		/// is left open is asked of every other declarer only where some way can answer it at all. So a loop with one way round
		/// takes a few walks for each value, however many of its types declare the label.
		func settled(_ question: Question) -> (hasWay: [Bool], isOpen: [Bool]) {
			var hasWay = [Bool](repeating: false, count: targets.count)
			var isSettled = hasWay
			// The types a way from which some declarer may still have.
			var mayHaveWay = hasWay
			for (position, declarer) in declarersNearestFirst(of: question).enumerated() {
				if position == 1 {
					let canHaveWay = canReachDeclarerAheadOfEnd(of: question)
					for type in targets.indices where !canHaveWay[type] {
						isSettled[type] = true
					}
				}
				guard isSettled.contains(false) else { break }
				var isEnd = [Bool](repeating: false, count: targets.count)
				for end in question.ends where end != declarer {
					isEnd[Int(end)] = true
				}
				let wayOn = nearestWay(from: declarer, toAnyOf: isEnd)
				guard !wayOn.isEmpty else { continue }
				var isTaken = [Bool](repeating: false, count: targets.count)
				for type in wayOn {
					isTaken[type] = true
				}
				for type in walk(from: [declarer], along: sources, avoiding: isTaken) {
					hasWay[type] = true
					isSettled[type] = true
				}
				guard isSettled.contains(false) else { break }
				for type in typesWithNoSharedPass(through: declarer, toAnyOf: isEnd) {
					mayHaveWay[type] = true
				}
			}
			return (hasWay, zip(isSettled, mayHaveWay).map { isSettled, mayHaveWay in !isSettled && mayHaveWay })
		}

		/// The declarers of `question`, those with the fewest types on their way to an end first.
		private func declarersNearestFirst(of question: Question) -> [Int] {
			var isDeclarer = positions(question.declarers)
			var nearestFirst = [Int]()
			for type in walk(from: question.ends.map(Int.init), along: sources, avoiding: [Bool](repeating: false, count: targets.count)) where isDeclarer[type] {
				isDeclarer[type] = false
				nearestFirst.append(type)
			}
			return nearestFirst
		}

		/// By type, whether some way from it comes to a declarer of `question` that is no end before it passes an end: from any
		/// other type, a way through a declarer to that end passes the end twice.
		///
		/// The way to the nearest declarers answers for every type but those whose way passes all the ends. Those cost a walk
		/// for each end, so where the question has more ends than declarers they count as able, and the declarers are asked.
		private func canReachDeclarerAheadOfEnd(of question: Question) -> [Bool] {
			let isEnd = positions(question.ends)
			var canReach = [Bool](repeating: false, count: targets.count)
			// By type a walk back from the declarers has entered, the ends on its way to one of them.
			var endsOnWay = [Int?](repeating: nil, count: targets.count)
			for type in walk(from: question.declarers.map(Int.init), along: sources, avoiding: canReach) {
				let endsPassed = (targets[type].compactMap { endsOnWay[Int($0)] }.min() ?? 0) + (isEnd[type] ? 1 : 0)
				endsOnWay[type] = endsPassed
				canReach[type] = endsPassed < question.ends.count
			}
			guard canReach.contains(false) else { return canReach }
			guard question.ends.count <= question.declarers.count else {
				return [Bool](repeating: true, count: targets.count)
			}
			for end in question.ends where canReach.contains(false) {
				var isAvoided = [Bool](repeating: false, count: targets.count)
				isAvoided[Int(end)] = true
				for type in walk(from: question.declarers.filter { $0 != end }.map(Int.init), along: sources, avoiding: isAvoided) {
					canReach[type] = true
				}
			}
			return canReach
		}

		/// By entry, the columns of the questions of `questionsByEntry` that some way from it answers, and those left open.
		///
		/// In most loops few ways go on differently, and following one of each kind settles every question. Telling them apart
		/// takes a walk of the loop for each way, so where these walks come to more steps than the limit, the searches start
		/// again and follow every way, up to the limit.
		func searched(_ questionsByEntry: [[Question]]) -> [(entry: Int, found: [Int32], leftOpen: [Int32])] {
			let columns = Set(questionsByEntry.joined().map(\.column)).sorted()
			var questionByColumn = [Int32: Int]()
			for (question, column) in columns.enumerated() {
				questionByColumn[column] = question
			}
			var askedColumns = Set<Int32>()
			var types = SearchedTypes(targets: targets, questionCount: columns.count)
			for question in questionsByEntry.joined() where askedColumns.insert(question.column).inserted {
				guard let position = questionByColumn[question.column] else { continue }
				for declarer in question.declarers {
					types.questionsByDeclarer[Int(declarer)].insert(position)
				}
				for end in question.ends {
					types.questionsByEnd[Int(end)].insert(position)
				}
			}
			var searches = [Search]()
			for (entry, questions) in questionsByEntry.enumerated() where !questions.isEmpty {
				var openQuestions = Positions(count: columns.count)
				for question in questions {
					guard let position = questionByColumn[question.column] else { continue }
					openQuestions.insert(position)
				}
				searches.append(Search(entry: entry, openQuestions: openQuestions, types: types))
			}
			let limit = MockParameterHidingLimit.waysOfAllSearches
			var result = Self.followed(searches, types, tellsApart: true, limit: limit)
			if !result.isWithinLimit {
				result = Self.followed(searches, types, tellsApart: false, limit: limit)
			}
			func columnsOf(_ questions: Positions) -> [Int32] {
				questions.positions.map { columns[$0] }
			}
			return result.searches.map { ($0.entry, columnsOf($0.foundQuestions), result.isWithinLimit ? [] : columnsOf($0.openQuestions)) }
		}

		/// `searches` once each has nothing left to follow, or as they stood when together they passed `limit`: the steps of the
		/// walks that tell ways apart, or the ways themselves.
		///
		/// All of them follow their ways one type further in turn, and look at what they found only then. So how far they come
		/// never depends on the order in which types are declared or a type declares its properties.
		private static func followed(_ searches: [Search], _ types: SearchedTypes, tellsApart: Bool, limit: Int) -> (searches: [Search], isWithinLimit: Bool) {
			var searches = searches
			var steps = searches.count
			defer { GenerationWork.record(steps, by: .workingOutMockParameters) }
			while searches.contains(where: { !$0.isDone }) {
				var foundByEachSearch = [Positions]()
				for index in searches.indices {
					foundByEachSearch.append(searches[index].follow(types, tellsApart: tellsApart, limit: limit, steps: &steps))
					guard steps <= limit else { return (searches, false) }
				}
				for (index, found) in foundByEachSearch.enumerated() {
					searches[index].close(found)
				}
			}
			return (searches, true)
		}

		/// A set of positions counted from zero, one bit each.
		private struct Positions: Hashable {
			init(count: Int) {
				words = [UInt64](repeating: 0, count: (count + 63) / 64)
			}

			var isEmpty: Bool {
				words.allSatisfy { $0 == 0 }
			}

			/// The positions in ascending order.
			var positions: [Int] {
				words.indices.flatMap { word in
					(0..<64).filter { words[word] & (1 << UInt64($0)) != 0 }.map { 64 * word + $0 }
				}
			}

			func contains(_ position: Int) -> Bool {
				words[position / 64] & (1 << UInt64(position % 64)) != 0
			}

			mutating func insert(_ position: Int) {
				words[position / 64] |= 1 << UInt64(position % 64)
			}

			mutating func formUnion(_ other: Self) {
				for word in words.indices {
					words[word] |= other.words[word]
				}
			}

			mutating func formIntersection(_ other: Self) {
				for word in words.indices {
					words[word] &= other.words[word]
				}
			}

			mutating func subtract(_ other: Self) {
				for word in words.indices {
					words[word] &= ~other.words[word]
				}
			}

			private var words: [UInt64]
		}

		/// What the searches read of the loop's types, each question by its position among those asked.
		private struct SearchedTypes {
			init(targets: [[Int32]], questionCount: Int) {
				self.targets = targets
				questionsByDeclarer = [Positions](repeating: Positions(count: questionCount), count: targets.count)
				questionsByEnd = questionsByDeclarer
			}

			let targets: [[Int32]]
			/// The questions that each type is a declarer of, and those it is an end of.
			var questionsByDeclarer: [Positions]
			var questionsByEnd: [Positions]
		}

		/// The ways from one entry that pass no type twice.
		private struct Search {
			init(entry: Int, openQuestions: Positions, types: SearchedTypes) {
				self.entry = entry
				self.openQuestions = openQuestions
				foundQuestions = openQuestions
				foundQuestions.subtract(openQuestions)
				newestWays = [Way(type: entry, passed: Positions(count: types.targets.count), declared: types.questionsByDeclarer[entry])]
			}

			let entry: Int
			private(set) var openQuestions: Positions
			private(set) var foundQuestions: Positions

			/// Whether nothing is left to ask or to follow.
			var isDone: Bool {
				newestWays.isEmpty || openQuestions.isEmpty
			}

			/// Follows each of the newest ways one type further, and gives the questions that a new way answers. Stops where
			/// `steps` pass `limit`.
			///
			/// Two ways to one type go on alike where they can still reach the same types and have passed declarers of the same
			/// open questions. Where the search `tellsApart` the ways, it follows only the first such way, and none that can’t
			/// answer an open question any more.
			mutating func follow(_ types: SearchedTypes, tellsApart: Bool, limit: Int, steps: inout Int) -> Positions {
				var found = openQuestions
				found.subtract(openQuestions)
				guard !isDone else { return found }
				let ways = newestWays
				newestWays = []
				for way in ways {
					var passed = way.passed
					passed.insert(way.type)
					for target in types.targets[way.type].map(Int.init) where !passed.contains(target) {
						var answered = types.questionsByEnd[target]
						answered.formIntersection(way.declared)
						answered.formIntersection(openQuestions)
						found.formUnion(answered)
						var declared = way.declared
						declared.formUnion(types.questionsByDeclarer[target])
						let next = Way(type: target, passed: passed, declared: declared)
						if tellsApart {
							let ahead = ahead(of: next, types, steps: &steps)
							guard steps <= limit else { return found }
							guard let ahead, waysAhead.insert(ahead).inserted else { continue }
						} else {
							steps += 1
							guard steps <= limit else { return found }
						}
						newestWays.append(next)
					}
				}
				return found
			}

			/// Settles `questions`.
			mutating func close(_ questions: Positions) {
				foundQuestions.formUnion(questions)
				openQuestions.subtract(questions)
			}

			/// A way that follows no type twice: the type it ends at, those before it, and the questions some declarer of which it
			/// passes.
			private struct Way {
				let type: Int
				let passed: Positions
				let declared: Positions
			}

			/// All that decides how a way goes on.
			private struct Ahead: Hashable {
				let type: Int
				var reachable: Positions
				var declared: Positions
			}

			/// How `way` goes on, or `nil` where it leads to no end of an open question with a declarer of it before or ahead.
			private func ahead(of way: Way, _ types: SearchedTypes, steps: inout Int) -> Ahead? {
				var ahead = Ahead(type: way.type, reachable: way.passed, declared: way.declared)
				ahead.reachable.insert(way.type)
				var answerable = way.declared
				var ends = types.questionsByEnd[way.type]
				ends.subtract(ends)
				var entered = [way.type]
				var position = 0
				while position < entered.count {
					for target in types.targets[entered[position]].map(Int.init) where !ahead.reachable.contains(target) {
						ahead.reachable.insert(target)
						entered.append(target)
						answerable.formUnion(types.questionsByDeclarer[target])
						ends.formUnion(types.questionsByEnd[target])
					}
					position += 1
				}
				steps += position
				answerable.formIntersection(ends)
				answerable.formIntersection(openQuestions)
				guard !answerable.isEmpty else { return nil }
				ahead.reachable.subtract(way.passed)
				ahead.declared.formIntersection(openQuestions)
				return ahead
			}

			private var waysAhead = Set<Ahead>()
			private var newestWays: [Way]
		}

		/// For each type of the loop, whether it is one of `types`.
		private func positions(_ types: [Int32]) -> [Bool] {
			var isOne = [Bool](repeating: false, count: targets.count)
			for type in types {
				isOne[Int(type)] = true
			}
			return isOne
		}

		/// The types after `start` on a shortest way from it to one of `ends`: none where there is none.
		private func nearestWay(from start: Int, toAnyOf isEnd: [Bool]) -> [Int] {
			var previous = [Int](repeating: -1, count: targets.count)
			var entered = [start]
			var position = 0
			var reachedEnd: Int?
			while reachedEnd == nil, position < entered.count {
				let type = entered[position]
				position += 1
				if isEnd[type] {
					reachedEnd = type
				} else {
					for target in targets[type].map(Int.init) where target != start && previous[target] < 0 {
						previous[target] = type
						entered.append(target)
					}
				}
			}
			GenerationWork.record(position, by: .workingOutMockParameters)
			var way = [Int]()
			while let passed = reachedEnd, passed != start {
				way.append(passed)
				reachedEnd = previous[passed]
			}
			return way
		}

		/// The types a walk from all of `starts` along `edges` enters, themselves included, the nearest first, that enters none
		/// of `isAvoided`.
		private func walk(from starts: [Int], along edges: [[Int32]], avoiding isAvoided: [Bool]) -> [Int] {
			var isEntered = isAvoided
			for start in starts {
				isEntered[start] = true
			}
			var entered = starts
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

		private let targets: [[Int32]]
		private let sources: [[Int32]]
	}
}

/// How far SafeDI looks for the names that a mock’s parameters had in SafeDI 2.4.6.
public enum MockParameterHidingLimit {
	/// The most ways the searches of one loop follow together, for all the mocks that enter it. They first try to settle the
	/// names by one of each kind of way, in at most as many steps.
	///
	/// A mock's own tree of such a loop has a node for each way, and SafeDI 2.4.6 wrote it out: 220,000 nodes took it 45
	/// seconds. The names beyond this many ways are no longer those of 2.4.6. A test binds fewer, to stand at the limit with
	/// a loop that a debug build finishes fast.
	@TaskLocal public static var waysOfAllSearches = 1 << 18
}
