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

extension TypeBody.Library {
	/// The levels that a library's level leads to through members that take no values, each with the shortest way to it: of
	/// equally short ones, the first in the order of the enums' cases.
	///
	/// A fill leads into a level of a called library, which holds, at its places, the level that the fill goes on with. So a
	/// way ends at a list of levels, the one in hand first, and a chain of libraries that each fill two places has twice as
	/// many of these lists with every library. None of them is listed here. What a way does inside a called library, from the
	/// level that a fill leads into (an *entry*) until a place takes it out again, is the same whatever the fill goes on
	/// with. So the ways are found once for each entry, and a fill that a way leads into and out of again counts as one step
	/// more than the shortest way through its entry.
	///
	/// The search takes the entries times the levels that each leads to without leaving its library, and their cases. Where
	/// two ways are equally short, it goes back along both to where they part, in steps that double (`Arrival.earlier`).
	struct WaysThroughFills {
		typealias Key = SeamSignature.ScopeEnum.Key

		/// - Parameters:
		///   - key: The level that the ways start at.
		///   - membersOfLevel: The members of a level that can be called, in the order of its enum's cases: the position of each
		///     one's case, and the levels that it returns, the one in hand first. A place returns none.
		///   - step: What the search counts its steps as, and each later question to the ways found.
		init(from key: Key, countedAs step: GenerationWork.Step, membersOf membersOfLevel: (Key) -> [(position: Int, levelsHeld: [Key])]) {
			start = key
			self.step = step
			var steps = 0
			var levels = [key]
			var indexByLevel = [key: 0]
			func index(of level: Key) -> Int {
				let index = indexByLevel[level, default: levels.count]
				if index == levels.count {
					indexByLevel[level] = index
					levels.append(level)
				}
				return index
			}
			var entries = [0]
			var isEntry: Set = [0]
			while members.count < levels.count {
				let level = members.count
				let membersOfThisLevel = membersOfLevel(levels[level]).map { position, levelsHeld in
					Member(position: position, entry: levelsHeld.count > 1 ? index(of: levelsHeld[0]) : nil, held: levelsHeld.last.map(index(of:)))
				}
				for member in membersOfThisLevel {
					if let entry = member.entry, let held = member.held {
						fillsByLevelHeld[held, default: []].append(Fill(level: level, position: member.position, entry: entry))
						if isEntry.insert(entry).inserted {
							entries.append(entry)
						}
					}
				}
				steps += 1 + membersOfThisLevel.count
				members.append(membersOfThisLevel)
			}
			self.indexByLevel = indexByLevel
			findWays(fromEach: entries, countingIn: &steps)
			GenerationWork.record(steps, by: step)
		}

		/// Whether some way leads to `level`. For each of its keys but the first, it looks at the fills that go on with it.
		func reaches(_ level: TypeBody.Level) -> Bool {
			routes(to: level.keys) != nil
		}

		/// The members read one after another to `level`, of `library`'s enums, or `nil` where every way takes some value.
		func way(to level: TypeBody.Level, in library: TypeBody.Library) -> [TypeBody.LevelStep]? {
			guard let routes = routes(to: level.keys) else { return nil }
			var way = [TypeBody.LevelStep]()
			var levels = [start]
			for position in positions(from: 0, by: routes.first, along: routes.further) {
				guard let current = levels.popLast(), let scopeEnum = library.enumsByKey[current] else { return nil }
				way.append((scopeEnum, position))
				levels += scopeEnum.cases[position].levelsHeld.reversed()
			}
			return way
		}

		/// How many of the outer levels of `level`, one at least, have to be made around a level that a way leads to: the fewest,
		/// or `nil` where a way leads to none of those inside. It goes through the keys once, from the innermost level out.
		func fewestMadeLevels(of level: TypeBody.Level) -> Int? {
			var steps = 0
			defer { GenerationWork.record(steps, by: step) }
			var fewest: Int?
			var levelsPassed = Set<Int>()
			// The entries that the ways to the fills of the levels passed lead into.
			var entries = [0]
			for depth in level.keys.indices.dropFirst().reversed() {
				guard let held = indexByLevel[level.keys[depth]], levelsPassed.insert(held).inserted else { break }
				let fills = fillsByLevelHeld[held, default: []]
				steps += entries.count * (1 + fills.count)
				if entries.contains(where: { arrivalByStand[Stand(entry: $0, level: held)] != nil }) {
					fewest = depth
				}
				var isAdded = Set<Int>()
				entries = entries.flatMap { entry in
					fills.lazy.filter { arrivalByStand[Stand(entry: entry, level: $0.level)] != nil }.map(\.entry)
				}.filter { isAdded.insert($0).inserted }
			}
			return fewest
		}

		// MARK: Private

		private struct Member {
			let position: Int
			/// The level of a called library that the member leads into, if it does.
			let entry: Int?
			/// The level that the way goes on with, once it has left the called library, if the member leads into one. A place has
			/// none.
			let held: Int?
		}

		/// The member at `position` of `level` that leads into the level `entry` of a called library.
		private struct Fill {
			let level: Int
			let position: Int
			let entry: Int
		}

		/// Where a way that started at the level `entry` stands: at `level` of the same library, or, without one, past the place
		/// that took it out.
		private struct Stand: Hashable {
			let entry: Int
			let level: Int?
		}

		/// The last member of a way, or, of `depth` 0, the start of the ways from an entry.
		private struct Arrival {
			/// The arrival that the way goes on from, by its index.
			let previous: Int
			let position: Int
			/// The entry of the called library that the member led into, and that the way has left again.
			var passedThrough: Int?
			/// How many members the way has.
			let length: Int
			/// How many arrivals the way has behind it, where a fill that it leads into and out of again is one.
			let depth: Int
			/// An arrival further back on the way, by its index. How far back it is depends on `depth` alone, and from one to the
			/// next the distance doubles, so any arrival on the way is found in as many steps as the way’s length has binary digits.
			let earlier: Int
		}

		/// How a way from an entry goes on to a list of levels: to `level`, without leaving the entry's library, and there into the
		/// entry of `fill`, or no further.
		private struct Route {
			let level: Int
			let fill: Fill?
			/// How many members the way has up to the end of the list.
			let length: Int
		}

		private let start: Key
		private let step: GenerationWork.Step
		private var indexByLevel = [Key: Int]()
		private var members = [[Member]]()
		private var fillsByLevelHeld = [Int: [Fill]]()
		private var arrivals = [Arrival]()
		/// The arrival at each stand that a way leads to, by its index.
		private var arrivalByStand = [Stand: Int]()

		private static func sum(_ first: Int, _ second: Int) -> Int {
			let (sum, isTooLarge) = first.addingReportingOverflow(second)
			return isTooLarge ? .max : sum
		}

		/// Finds the ways from all entries together, the shorter ones first: how long a way through a fill is, is known once the
		/// way through its entry is found.
		private mutating func findWays(fromEach entries: [Int], countingIn steps: inout Int) {
			var arrivalsByLength = [Int: [(stand: Stand, arrival: Arrival)]]()
			var lengths = LengthsAhead()
			// The members that lead into an entry that no way out of is found yet, each with where it is read.
			var membersByEntry = [Int: [(from: Stand, member: Member)]]()
			var stands = entries.map { Stand(entry: $0, level: $0) }
			for stand in stands {
				arrivalByStand[stand] = arrivals.count
				arrivals.append(Arrival(previous: arrivals.count, position: 0, length: 0, depth: 0, earlier: arrivals.count))
			}
			while true {
				for stand in stands {
					let read: [(from: Stand, member: Member)] = if let level = stand.level {
						members[level].map { (stand, $0) }
					} else {
						membersByEntry.removeValue(forKey: stand.entry) ?? []
					}
					steps += 1 + read.count
					for (from, member) in read {
						let wayOut = member.entry.map { Stand(entry: $0, level: nil) }
						if let wayOut, arrivalByStand[wayOut] == nil {
							membersByEntry[wayOut.entry, default: []].append((from, member))
						} else if let previous = arrivalByStand[from] {
							let length = Self.sum(Self.sum(arrivals[previous].length, 1), wayOut.map(length(ofWayTo:)) ?? 0)
							if arrivalsByLength[length] == nil {
								steps += lengths.insert(length)
							}
							arrivalsByLength[length, default: []].append((Stand(entry: from.entry, level: member.held), arrival(after: previous, at: member.position, through: member.entry, length: length)))
						}
					}
				}
				guard let (length, stepsToShortest) = lengths.removeShortest() else { break }
				steps += stepsToShortest
				var firstByStand = [Stand: Arrival]()
				stands = []
				for (stand, arrival) in arrivalsByLength.removeValue(forKey: length) ?? [] where arrivalByStand[stand] == nil {
					if let first = firstByStand[stand] {
						if comesFirst(arrival, before: first, countingIn: &steps) {
							firstByStand[stand] = arrival
						}
					} else {
						firstByStand[stand] = arrival
						stands.append(stand)
					}
				}
				for stand in stands {
					arrivalByStand[stand] = arrivals.count
					firstByStand[stand].map { arrivals.append($0) }
				}
			}
		}

		private func length(ofWayTo stand: Stand) -> Int {
			arrivalByStand[stand].map { arrivals[$0].length } ?? 0
		}

		/// The arrival that the member at `position` leads to from `previous`.
		private func arrival(after previous: Int, at position: Int, through entry: Int?, length: Int) -> Arrival {
			let last = arrivals[previous]
			let earlier = arrivals[last.earlier]
			// Two distances of one length become one of twice that length and one more.
			let goesBackAsFarAgain = last.depth - earlier.depth == earlier.depth - arrivals[earlier.earlier].depth
			return Arrival(previous: previous, position: position, passedThrough: entry, length: length, depth: last.depth + 1, earlier: goesBackAsFarAgain ? earlier.earlier : previous)
		}

		/// Whether the way that ends with `arrival` comes before another from the same entry, which ends with `other`, in the
		/// order of the enums’ cases. Two ways read the same members up to where they part, and there two different ones, unless
		/// one stays in the called library that the other leaves again: neither comes first then.
		private func comesFirst(_ arrival: Arrival, before other: Arrival, countingIn steps: inout Int) -> Bool {
			var arrival = arrivalOnWay(to: arrival, ofDepth: other.depth, countingIn: &steps)
			var other = arrivalOnWay(to: other, ofDepth: arrival.depth, countingIn: &steps)
			while arrival.previous != other.previous {
				steps += 1
				// Where both ways have the same arrival further back, they part after it.
				let isPartedEarlier = arrival.earlier != other.earlier
				arrival = arrivals[isPartedEarlier ? arrival.earlier : arrival.previous]
				other = arrivals[isPartedEarlier ? other.earlier : other.previous]
			}
			return arrival.position < other.position
		}

		/// The arrival of `depth` on the way that ends with `arrival`, or `arrival` where it is no deeper.
		private func arrivalOnWay(to arrival: Arrival, ofDepth depth: Int, countingIn steps: inout Int) -> Arrival {
			var arrival = arrival
			while arrival.depth > depth {
				steps += 1
				arrival = arrivals[arrivals[arrival.earlier].depth < depth ? arrival.previous : arrival.earlier]
			}
			return arrival
		}

		/// How the shortest way goes to `keys`: the first route, and those that go on from the entries of the fills, the one from
		/// the last fill's entry first. `nil` where no way leads there, and for a list on which one level stands twice.
		///
		/// Of two equally short routes, the first is told by where they lead into their fills, so none is written out.
		private func routes(to keys: [Key]) -> (first: Route, further: [[Int: Route]])? {
			let levels = keys.compactMap { indexByLevel[$0] }
			guard levels.count == keys.count, Set(levels).count == levels.count else { return nil }
			var steps = levels.count
			defer { GenerationWork.record(steps, by: step) }
			// The fills that go on with each key but the first, from the outermost one in, where a way leads to them.
			var fillsByDepth = [[(from: Int, fill: Fill, arrival: Int)]]()
			var entries = [0]
			for level in levels.dropFirst().reversed() {
				let fills = fillsByLevelHeld[level, default: []]
				steps += entries.count * fills.count
				let fillsReached = entries.flatMap { entry in
					fills.compactMap { fill in arrivalByStand[Stand(entry: entry, level: fill.level)].map { (from: entry, fill: fill, arrival: $0) } }
				}
				var isAdded = Set<Int>()
				entries = fillsReached.map(\.fill.entry).filter { isAdded.insert($0).inserted }
				fillsByDepth.append(fillsReached)
			}
			var routes = [[Int: Route]]()
			var routeByEntry = [Int: Route]()
			steps += entries.count
			for entry in entries {
				if let arrival = arrivalByStand[Stand(entry: entry, level: levels[0])] {
					routeByEntry[entry] = Route(level: levels[0], fill: nil, length: arrivals[arrival].length)
				}
			}
			for fills in fillsByDepth.reversed() {
				routes.append(routeByEntry)
				var firstByEntry = [Int: (route: Route, arrival: Arrival)]()
				for (entry, fill, arrival) in fills {
					guard let rest = routeByEntry[fill.entry] else { continue }
					let route = Route(level: fill.level, fill: fill, length: Self.sum(Self.sum(arrivals[arrival].length, 1), rest.length))
					let arrivalAtFill = self.arrival(after: arrival, at: fill.position, through: nil, length: route.length)
					let isFirst = if let first = firstByEntry[entry] {
						route.length < first.route.length || route.length == first.route.length && comesFirst(arrivalAtFill, before: first.arrival, countingIn: &steps)
					} else {
						true
					}
					if isFirst {
						firstByEntry[entry] = (route, arrivalAtFill)
					}
				}
				routeByEntry = firstByEntry.mapValues(\.route)
			}
			return routeByEntry[0].map { ($0, routes) }
		}

		/// The positions of the members read one after another from `entry` by `route` and those of `further` that it leads to, the
		/// last of which go on from the entry of `route`'s fill.
		private func positions(from entry: Int, by route: Route, along further: [[Int: Route]]) -> [Int] {
			var positions = positions(ofWayTo: Stand(entry: entry, level: route.level))
			var fill = route.fill
			for routeByEntry in further.reversed() {
				guard let filled = fill, let route = routeByEntry[filled.entry] else { break }
				positions.append(filled.position)
				positions += self.positions(ofWayTo: Stand(entry: filled.entry, level: route.level))
				fill = route.fill
			}
			return positions
		}

		private func positions(ofWayTo stand: Stand) -> [Int] {
			enum Piece {
				case way(to: Int)
				case member(position: Int)
			}
			var positions = [Int]()
			var pieces = arrivalByStand[stand].map { [Piece.way(to: $0)] } ?? []
			while let piece = pieces.popLast() {
				switch piece {
				case let .way(index):
					let arrival = arrivals[index]
					guard arrival.depth > 0 else { continue }
					if let wayOut = arrival.passedThrough.flatMap({ arrivalByStand[Stand(entry: $0, level: nil)] }) {
						pieces.append(.way(to: wayOut))
					}
					pieces.append(.member(position: arrival.position))
					pieces.append(.way(to: arrival.previous))
				case let .member(position):
					positions.append(position)
				}
			}
			return positions
		}

		/// The lengths of the ways that are still to be settled, each once, as a heap: each stands before the two at twice its
		/// position, so that one is put in and the shortest taken out in as many steps as their number has binary digits.
		private struct LengthsAhead {
			private var lengths = [Int]()

			/// - Returns: The steps taken.
			mutating func insert(_ length: Int) -> Int {
				var position = lengths.count
				var steps = 1
				lengths.append(length)
				while position > 0, length < lengths[(position - 1) / 2] {
					lengths.swapAt(position, (position - 1) / 2)
					position = (position - 1) / 2
					steps += 1
				}
				return steps
			}

			/// The shortest length, and the steps taken to remove it.
			mutating func removeShortest() -> (length: Int, steps: Int)? {
				guard let shortest = lengths.first else { return nil }
				lengths.swapAt(0, lengths.count - 1)
				lengths.removeLast()
				var position = 0
				var steps = 1
				while let next = [2 * position + 1, 2 * position + 2].filter(lengths.indices.contains).min(by: { lengths[$0] < lengths[$1] }), lengths[next] < lengths[position] {
					lengths.swapAt(position, next)
					position = next
					steps += 1
				}
				return (shortest, steps)
			}
		}
	}
}
