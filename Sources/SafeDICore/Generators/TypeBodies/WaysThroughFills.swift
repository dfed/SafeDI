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
	/// two ways are equally short, it goes back along both to where they part.
	struct WaysThroughFills {
		typealias Key = SeamSignature.ScopeEnum.Key

		/// - Parameters:
		///   - key: The level that the ways start at.
		///   - membersOfLevel: The members of a level that can be called, in the order of its enum's cases: the position of each
		///     one's case, and the levels that it returns, the one in hand first. A place returns none.
		init(from key: Key, membersOf membersOfLevel: (Key) -> [(position: Int, levelsHeld: [Key])]) {
			start = key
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
			findWays(fromEach: entries)
		}

		/// How many levels, members and ways the search looked at.
		private(set) var steps = 0

		/// Whether some way leads to `level`. For each of its keys but the first, it looks at the fills that go on with it.
		func reaches(_ level: TypeBody.Level) -> Bool {
			routes(to: level.keys, inOrderOfCases: false) != nil
		}

		/// The members read one after another to `level`, of `library`'s enums, or `nil` where every way takes some value.
		func way(to level: TypeBody.Level, in library: TypeBody.Library) -> [TypeBody.LevelStep]? {
			guard let routes = routes(to: level.keys, inOrderOfCases: true) else { return nil }
			var way = [TypeBody.LevelStep]()
			var levels = [start]
			for position in positions(from: 0, by: routes.first, along: routes.further) {
				guard let current = levels.popLast(), let scopeEnum = library.enumsByKey[current] else { return nil }
				way.append((scopeEnum, position))
				levels += scopeEnum.cases[position].levelsHeld.reversed()
			}
			return way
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

		/// The last member of a way.
		private struct Arrival {
			let from: Stand
			let position: Int
			/// The entry of the called library that the member led into, and that the way has left again.
			let passedThrough: Int?
			/// How many members the way has.
			let length: Int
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
		private var indexByLevel = [Key: Int]()
		private var members = [[Member]]()
		private var fillsByLevelHeld = [Int: [Fill]]()
		/// The last member of the way to each stand, but for the entries themselves, where the ways start.
		private var arrivals = [Stand: Arrival]()

		private static func sum(_ first: Int, _ second: Int) -> Int {
			let (sum, isTooLarge) = first.addingReportingOverflow(second)
			return isTooLarge ? .max : sum
		}

		/// Finds the ways from all entries together, the shorter ones first: how long a way through a fill is, is known once the
		/// way through its entry is found.
		private mutating func findWays(fromEach entries: [Int]) {
			var arrivalsByLength = [Int: [(stand: Stand, arrival: Arrival)]]()
			// The members that lead into an entry that no way out of is found yet, each with where it is read.
			var membersByEntry = [Int: [(from: Stand, member: Member)]]()
			var stands = entries.map { Stand(entry: $0, level: $0) }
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
						if let wayOut, arrivals[wayOut] == nil {
							membersByEntry[wayOut.entry, default: []].append((from, member))
						} else {
							let length = Self.sum(Self.sum(length(ofWayTo: from), 1), wayOut.map(length(ofWayTo:)) ?? 0)
							let arrival = Arrival(from: from, position: member.position, passedThrough: member.entry, length: length)
							arrivalsByLength[length, default: []].append((Stand(entry: from.entry, level: member.held), arrival))
						}
					}
				}
				steps += arrivalsByLength.count
				guard let length = arrivalsByLength.keys.min(), let arrivalsOfLength = arrivalsByLength.removeValue(forKey: length) else { return }
				var firstByStand = [Stand: Arrival]()
				stands = []
				for (stand, arrival) in arrivalsOfLength where arrivals[stand] == nil && stand.level != stand.entry {
					if let first = firstByStand[stand] {
						if comesFirst(arrival, before: first) {
							firstByStand[stand] = arrival
						}
					} else {
						firstByStand[stand] = arrival
						stands.append(stand)
					}
				}
				arrivals.merge(firstByStand) { settled, _ in settled }
			}
		}

		private func length(ofWayTo stand: Stand) -> Int {
			arrivals[stand]?.length ?? 0
		}

		/// Whether the way that ends with `arrival` comes before an equally long one from the same entry, which ends with `other`,
		/// in the order of the enums' cases. Two ways read the same members up to where they part, and there two different ones.
		private mutating func comesFirst(_ arrival: Arrival, before other: Arrival) -> Bool {
			var arrival = arrival
			var other = other
			while arrival.from != other.from {
				steps += 1
				// The longer of the two can't be on the way to the other.
				if length(ofWayTo: arrival.from) >= length(ofWayTo: other.from) {
					guard let previous = arrivals[arrival.from] else { break }
					arrival = previous
				} else {
					guard let previous = arrivals[other.from] else { break }
					other = previous
				}
			}
			return arrival.position < other.position
		}

		/// How the shortest way goes to `keys`: the first route, and those that go on from the entries of the fills, the one from
		/// the last fill's entry first. `nil` where no way leads there, or where a level would stand around itself, which none does.
		///
		/// Which of two equally short routes comes first is only told with `inOrderOfCases`, for which both are written out.
		private func routes(to keys: [Key], inOrderOfCases: Bool) -> (first: Route, further: [[Int: Route]])? {
			let levels = keys.compactMap { indexByLevel[$0] }
			guard levels.count == keys.count, Set(levels).count == levels.count else { return nil }
			// The fills that go on with each key but the first, from the outermost one in, where a way leads to them.
			var fillsByDepth = [[(from: Int, fill: Fill)]]()
			var entries = [0]
			for level in levels.dropFirst().reversed() {
				let fills = fillsByLevelHeld[level, default: []]
				let fillsReached = entries.flatMap { entry in fills.filter { reaches($0.level, from: entry) }.map { (from: entry, fill: $0) } }
				var isAdded = Set<Int>()
				entries = fillsReached.map(\.fill.entry).filter { isAdded.insert($0).inserted }
				fillsByDepth.append(fillsReached)
			}
			var routes = [[Int: Route]]()
			var routeByEntry = [Int: Route]()
			for entry in entries where reaches(levels[0], from: entry) {
				routeByEntry[entry] = Route(level: levels[0], fill: nil, length: length(ofWayTo: Stand(entry: entry, level: levels[0])))
			}
			for fills in fillsByDepth.reversed() {
				routes.append(routeByEntry)
				var outerRouteByEntry = [Int: Route]()
				for (entry, fill) in fills {
					guard let rest = routeByEntry[fill.entry] else { continue }
					let route = Route(level: fill.level, fill: fill, length: Self.sum(Self.sum(length(ofWayTo: Stand(entry: entry, level: fill.level)), 1), rest.length))
					let comesFirst = if let first = outerRouteByEntry[entry] {
						route.length < first.length || inOrderOfCases && route.length == first.length && positions(from: entry, by: route, along: routes).lexicographicallyPrecedes(positions(from: entry, by: first, along: routes))
					} else {
						true
					}
					if comesFirst {
						outerRouteByEntry[entry] = route
					}
				}
				routeByEntry = outerRouteByEntry
			}
			return routeByEntry[0].map { ($0, routes) }
		}

		private func reaches(_ level: Int, from entry: Int) -> Bool {
			level == entry || arrivals[Stand(entry: entry, level: level)] != nil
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
				case way(to: Stand)
				case member(position: Int)
			}
			var positions = [Int]()
			var pieces = [Piece.way(to: stand)]
			while let piece = pieces.popLast() {
				switch piece {
				case let .way(stand):
					guard let arrival = arrivals[stand] else { continue }
					if let entry = arrival.passedThrough {
						pieces.append(.way(to: Stand(entry: entry, level: nil)))
					}
					pieces.append(.member(position: arrival.position))
					pieces.append(.way(to: arrival.from))
				case let .member(position):
					positions.append(position)
				}
			}
			return positions
		}
	}
}
