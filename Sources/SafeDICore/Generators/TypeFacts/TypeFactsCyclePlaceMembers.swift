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

/// Which types of a loop that stand above a function are part of its place (`TypeFactsCycleFunctionParameters.Place`), worked out
/// once for each place of a world, however many routes lead to it.
///
/// A function's body ends at each call that closes a cycle on a type above it. So of the types above, its place keeps those that
/// its body meets, each with those that its own place keeps, since a call that closes on it names that place, and a fill, which
/// such a call reenters (`TypeFactsGraph.reentersFill(_:in:closesOn:)`). A type that lies only behind others changes nothing: two
/// routes that keep the same types lead to one body. Keeping the others would make a place for every route through a loop.
///
/// Whatever a function's body meets, the body of the function that calls it meets too, unless it is that caller. So a place is
/// found from the list that its caller keeps, and the types farther up are never read.
///
/// What the bodies beneath one list meet is read once for the list: without the types on it, the loop falls into components, and
/// all types of one meet the same. Reading a list takes each type and each call of the loop once.
struct TypeFactsCyclePlaceMembers {
	typealias DeclarationsBeneath = TypeFactsCycleFunctionParameters.DeclarationsBeneath
	typealias ClosableCycles = TypeFactsCycleFunctionParameters.ClosableCycles

	/// The lists of the groups (`TypeFactsCycleFunctionParameters.cycleGroups`) of `declarations`. In a group that twins join from
	/// several components, which a way can leave and enter again, a place keeps each type that `closableCycles` holds instead.
	init(of declarations: DeclarationsBeneath, cycleGroups: [Int32], closableCycles: ClosableCycles, in world: TypeFactsGraph) {
		self.declarations = declarations
		self.cycleGroups = cycleGroups
		self.closableCycles = closableCycles
		var loopByGroup = [Int32: Int]()
		for declaration in declarations.declarations {
			let group = cycleGroups[Int(declaration)]
			guard group >= 0 else {
				positions.append(Position(loop: -1, index: -1))
				continue
			}
			let loop = loopByGroup[group] ?? loops.count
			if loop == loops.count {
				loopByGroup[group] = loop
				loops.append(Loop(isJoinedByTwins: closableCycles.groupsJoinedByTwins.contains(group)))
			}
			let identity = loops[loop].identityByCycle[world.cycle(of: declaration)] ?? loops[loop].typeCountByIdentity.count
			if identity == loops[loop].typeCountByIdentity.count {
				loops[loop].identityByCycle[world.cycle(of: declaration)] = identity
				loops[loop].typeCountByIdentity.append(0)
			}
			loops[loop].typeCountByIdentity[identity] += 1
			positions.append(Position(loop: loop, index: loops[loop].types.count))
			loops[loop].types.append(Loop.LoopType(declaration: declaration, identity: identity, isFill: world.graph.nodes[Int(declaration)].key.isFill))
		}
		for loop in loops.indices {
			loops[loop].calls = loops[loop].types.map { type in
				world.edges(from: type.declaration).map { position(of: $0) }.filter { $0.loop == loop }.map(\.index)
			}
			// The empty list of the loop, whose number is the loop's.
			addList(of: [], parent: loop, loop: loop)
		}
	}

	/// No lists, of no declaration.
	init() {
		declarations = DeclarationsBeneath(count: 0)
		cycleGroups = []
		closableCycles = ClosableCycles()
	}

	/// The types above a function that its place keeps, by number, or `listOfNoLoop` for a function of no loop.
	typealias ListID = Int

	/// The types on `list`, outermost first.
	func members(of list: ListID) -> [DeclarationID] {
		list == Self.listOfNoLoop ? [] : lists[list].members
	}

	/// The list of `declaration`'s place where the function of `caller`, whose place keeps `callerList`, calls it beneath `path`.
	/// `path` ends with `caller` and holds what the caller's own path holds.
	mutating func list(of declaration: DeclarationID, calledBy caller: DeclarationID, keeping callerList: ListID, on path: [DeclarationID], in world: TypeFactsGraph) -> ListID {
		let type = position(of: declaration)
		guard type.loop >= 0 else { return Self.listOfNoLoop }
		guard !loops[type.loop].isJoinedByTwins else { return list(of: declaration, on: path, in: world) }
		let callerType = position(of: caller)
		// A way that leaves a component never comes back into it, so a function of another loop has no type of this one above it.
		guard callerType.loop == type.loop else { return type.loop }
		return list(of: type, beneath: mayMeet(callerType, beneath: callerList, from: type) ? extending(callerList, with: callerType) : callerList)
	}

	/// The list of `declaration`'s place beneath `path`, or one that no place keeps where there is none. `path` may leave out types
	/// between two of its own: only where one type of it calls the next can the types farther up stay unread. Read from the top, so that a route of a walk that asked at each call
	/// (`list(of:calledBy:keeping:on:in:)`) asks nothing new.
	mutating func list(of declaration: DeclarationID, on path: some BidirectionalCollection<DeclarationID>, in world: TypeFactsGraph) -> ListID {
		let type = position(of: declaration)
		guard type.loop >= 0 else { return Self.listOfNoLoop }
		guard !loops[type.loop].isJoinedByTwins else {
			return list(holding: world.componentMembers(of: declaration, in: path, cycleGroups: cycleGroups, closableCycles: closableCycles).map { position(of: $0) }[...], ofLoop: type.loop)
		}
		let members = path.map { position(of: $0) }.filter { $0.loop == type.loop } + [type]
		guard Set(members.map { loops[type.loop].types[$0.index].identity }).count == members.count else {
			// A call of a type whose twin stands above it closes the cycle on the twin. So nothing beneath is a place, and the list
			// holds all that stands above, which no place keeps where a twin is among them.
			return list(holding: members.dropLast(), ofLoop: type.loop)
		}
		var caller: (type: Position, list: ListID)?
		for (number, member) in members.enumerated() {
			let list = if let caller, loops[type.loop].calls[caller.type.index].contains(member.index) {
				list(of: member, beneath: mayMeet(caller.type, beneath: caller.list, from: member) ? extending(caller.list, with: caller.type) : caller.list)
			} else {
				list(of: member, beneath: list(holding: members[..<number], ofLoop: type.loop))
			}
			caller = (member, list)
		}
		return caller?.list ?? type.loop
	}

	/// The types on `path`, outermost first, that the place of `declaration` beneath it keeps (`list(of:on:in:)`).
	mutating func members(above declaration: DeclarationID, on path: some BidirectionalCollection<DeclarationID>, in world: TypeFactsGraph) -> [DeclarationID] {
		let list = list(of: declaration, on: path, in: world)
		return members(of: list)
	}

	private static let listOfNoLoop = -1

	/// Where a type stands: its loop, and its index in the loop. Both are -1 for a declaration of no group.
	private struct Position {
		let loop: Int
		let index: Int
	}

	/// The types of a group and the calls among them.
	private struct Loop {
		init(isJoinedByTwins: Bool) {
			self.isJoinedByTwins = isJoinedByTwins
		}

		struct LoopType {
			let declaration: DeclarationID
			/// The type's cycle identity (`TypeFactsWorld.cycle(of:)`), by number in the group, which twins share.
			let identity: Int
			let isFill: Bool
		}

		let isJoinedByTwins: Bool
		var types = [LoopType]()
		/// The types that each type calls, by index.
		var calls = [[Int]]()
		var identityByCycle = [CycleID: Int]()
		var typeCountByIdentity = [Int]()
	}

	/// Some types of one loop, as they stand above one another.
	private struct List {
		let members: [DeclarationID]
		/// The list without its last type.
		let parent: ListID
		let loop: Int
		/// Where the rows of the loop's types begin in the tables that hold one for each type beneath each list.
		let firstRow: Int
	}

	private let declarations: DeclarationsBeneath
	private let cycleGroups: [Int32]
	private let closableCycles: ClosableCycles
	/// Where each of `declarations` stands.
	private var positions = [Position]()
	private var loops = [Loop]()
	/// Each list once, the empty list of each loop first.
	private var lists = [List]()
	/// For each type beneath each list (`row(of:beneath:)`), the list with the type beneath its own, or -1 where it isn't made yet.
	private var listsWithType = [Int32]()
	/// The list that the type's place keeps, or -1 where it isn't found yet.
	private var listsOfPlaces = [Int32]()
	/// The type's component, where a walk ends at the types on the list, or -1 where the list isn't read yet. Without meaning for
	/// the types on it.
	private var components = [Int32]()
	/// For each list that is read, the identities on it that the types of each component meet, as bits: as many words for each
	/// component as the loop's identities take.
	private var metWordsByList = [[UInt64]]()

	private func position(of declaration: DeclarationID) -> Position {
		positions[declarations.index(of: declaration)]
	}

	/// Whether the body of `type`, which the function of `caller` calls, may meet `caller`, whose place keeps `list`, or its place
	/// keeps it all the same, as a fill. Where the body never leads back to its caller, only a twin of it can be met.
	private mutating func mayMeet(_ caller: Position, beneath list: ListID, from type: Position) -> Bool {
		let callerType = loops[caller.loop].types[caller.index]
		guard !callerType.isFill, loops[caller.loop].typeCountByIdentity[callerType.identity] == 1 else { return true }
		readLoop(beneath: list)
		return components[row(of: type.index, beneath: list)] == components[row(of: caller.index, beneath: list)]
	}

	/// The list of `types`, all of `loop`, in their order.
	private mutating func list(holding types: ArraySlice<Position>, ofLoop loop: Int) -> ListID {
		types.reduce(loop) { extending($0, with: $1) }
	}

	private func row(of index: Int, beneath list: ListID) -> Int {
		lists[list].firstRow + index
	}

	@discardableResult
	private mutating func addList(of members: [DeclarationID], parent: ListID, loop: Int) -> ListID {
		lists.append(List(members: members, parent: parent, loop: loop, firstRow: components.count))
		let unknown = repeatElement(Int32(-1), count: loops[loop].types.count)
		listsWithType.append(contentsOf: unknown)
		listsOfPlaces.append(contentsOf: unknown)
		components.append(contentsOf: unknown)
		metWordsByList.append([])
		return lists.count - 1
	}

	/// `list` with `type` beneath its types.
	private mutating func extending(_ list: ListID, with type: Position) -> ListID {
		let row = row(of: type.index, beneath: list)
		if listsWithType[row] >= 0 {
			return Int(listsWithType[row])
		} else {
			let extended = addList(of: lists[list].members + [loops[type.loop].types[type.index].declaration], parent: list, loop: type.loop)
			listsWithType[row] = Int32(extended)
			return extended
		}
	}

	/// The list of the place of `type` where the types on `list`, all of its loop, stand above it. They are read innermost first, so
	/// each that is kept adds what its own body meets farther out.
	private mutating func list(of type: Position, beneath list: ListID) -> ListID {
		guard !lists[list].members.isEmpty else { return list }
		let row = row(of: type.index, beneath: list)
		if listsOfPlaces[row] >= 0 {
			return Int(listsOfPlaces[row])
		} else {
			let wordCount = wordCount(ofLoop: type.loop)
			var met = [UInt64](repeating: 0, count: wordCount)
			/// Adds what the body of the type at `index` of the loop meets beneath `list`.
			func addWhatBodyMeets(of index: Int, beneath list: ListID) {
				readLoop(beneath: list)
				let firstWord = Int(components[self.row(of: index, beneath: list)]) * wordCount
				for word in 0..<wordCount {
					met[word] |= metWordsByList[list][firstWord + word]
				}
			}
			addWhatBodyMeets(of: type.index, beneath: list)
			var kept = [Position]()
			var above = list
			for member in lists[list].members.reversed() {
				above = lists[above].parent
				let position = position(of: member)
				let loopType = loops[position.loop].types[position.index]
				if met[loopType.identity / 64] & (1 << UInt64(loopType.identity % 64)) != 0 {
					kept.append(position)
					addWhatBodyMeets(of: position.index, beneath: above)
				} else if loopType.isFill {
					kept.append(position)
				}
			}
			GenerationWork.record(1 + lists[list].members.count, by: .findingTypesOfLoopThatFunctionMeets)
			let listOfPlace = kept.count == lists[list].members.count ? list : self.list(holding: kept.reversed()[...], ofLoop: type.loop)
			listsOfPlaces[row] = Int32(listOfPlace)
			return listOfPlace
		}
	}

	/// How many words hold one bit for each cycle identity of the types of `loop`.
	private func wordCount(ofLoop loop: Int) -> Int {
		(loops[loop].typeCountByIdentity.count + 63) / 64
	}

	/// Finds what the bodies of the loop's types meet beneath `list`, unless that is found already.
	private mutating func readLoop(beneath list: ListID) {
		guard metWordsByList[list].isEmpty else { return }
		let loop = loops[lists[list].loop]
		var isOnList = [Bool](repeating: false, count: loop.typeCountByIdentity.count)
		for member in lists[list].members {
			isOnList[loop.types[position(of: member).index].identity] = true
		}
		let componentByIndex = ScopeGenerator.stronglyConnectedComponents(of: loop.calls) { isOnList[loop.types[$0].identity] }
		let wordCount = wordCount(ofLoop: lists[list].loop)
		var metWords = [UInt64](repeating: 0, count: ((componentByIndex.max() ?? 0) + 1) * wordCount)
		var readCount = 0
		// A component is numbered after each that it leads to, so those are complete before it reads them.
		for index in componentByIndex.indices.sorted(by: { (componentByIndex[$0], $0) < (componentByIndex[$1], $1) }) where !isOnList[loop.types[index].identity] {
			let firstWord = componentByIndex[index] * wordCount
			readCount += 1 + loop.calls[index].count
			for call in loop.calls[index] {
				let identity = loop.types[call].identity
				if isOnList[identity] {
					metWords[firstWord + identity / 64] |= 1 << UInt64(identity % 64)
				} else if componentByIndex[call] != componentByIndex[index] {
					for word in 0..<wordCount {
						metWords[firstWord + word] |= metWords[componentByIndex[call] * wordCount + word]
					}
				}
			}
		}
		GenerationWork.record(readCount, by: .findingTypesOfLoopThatFunctionMeets)
		for (index, component) in componentByIndex.enumerated() {
			components[row(of: index, beneath: list)] = Int32(component)
		}
		metWordsByList[list] = metWords
	}
}
