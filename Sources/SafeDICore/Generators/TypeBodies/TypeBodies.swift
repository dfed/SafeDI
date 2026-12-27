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

/// The bodies of a module's types, each made once for the module and read by every root that reaches its type (`TypeBody`):
/// what each binds, what it reads from above, and what answers each read, settled for all of them together.
///
/// Made in the driver's serial phase from the module's declarations (`TypeFactsModuleDeclarations`), and dropped once the
/// roots' code is laid out from it.
struct TypeBodies: Sendable {
	/// - Throws: What an initializer's arguments throw, and an error for a library's place that is left unfilled though the
	///   module may hold a type for it (`PlaceWithoutFillError`).
	init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable]) throws {
		try self.init(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: [], leavingEmpty: [])
		// A type of a loop hands on the levels it is handed itself, and only some ways into the loop hand it each of them. The
		// bodies are then made once more, with the types of the loop making the levels they are handed none of, or reading the
		// `Sendable` one where a place that fills another library's hands no plain one.
		var levelsLacking = levelsLackingAtRoots
		let levelsInManyOrders = levelsAskedForInManyOrders
		var formsLevelsInLoops = false
		if !levelsInManyOrders.isEmpty {
			// Each order of the library types on a loop would be a parameter of the loop's functions. The types of the loop are handed
			// the innermost level alone then, and form the levels around it themselves.
			try self.init(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: levelsLacking, leavingEmpty: [], formingInLoops: levelsInManyOrders)
			formsLevelsInLoops = levelsLackingAtRoots.isEmpty
			if !formsLevelsInLoops, levelsLacking.isEmpty {
				// A root has the levels in the orders asked for and not the innermost one, as where only a member of a called library's
				// level returns it.
				try self.init(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: [], leavingEmpty: [], handsOnEveryOrder: true)
				// The first reading lets levels wait that look alike to it, and here all are handed on. A root could then lack one that it
				// didn't there, where three library types stand in each other's trees and a place of the innermost one leads back to the
				// middle one (`held.contains(key)` in `settleReads()`). No app is known to do so.
				levelsLacking = levelsLackingAtRoots
			}
		}
		if !levelsLacking.isEmpty {
			if !formsLevelsInLoops {
				try self.init(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: levelsLacking, leavingEmpty: [])
				// A level that no type made, as it would leave out a value, and that no way into the loop hands either would be an empty
				// one, with `nil` for every place beneath it. The bodies are then made a last time, with the types making those levels.
				let levelsLeftEmpty = levelsNotMade.intersection(levelsLackingAtRoots.lazy.map { $0.keys[$0.keys.count - 1] })
				if !levelsLeftEmpty.isEmpty {
					try self.init(of: declarations, boundByRoots: boundByRoots, declaredTypeNames: declaredTypeNames, instantiables: instantiables, givenLevelsLacking: levelsLacking, leavingEmpty: levelsLeftEmpty)
				}
			}
			findLevelsBehindValuesOfOtherModules()
			handNothingForOptionalLevels()
		}
		finish()
	}

	/// The bodies with their reads settled, where each type of a loop makes a level it is handed none of if `levelsLacking`, which
	/// the bodies read before in vain, name one of its library's. It makes one that leaves out a value only of `levelsLeftEmpty`,
	/// which no way into the loop hands on. Each type of a loop is handed a level of `levelsFormedInLoops` alone, and forms the
	/// levels around it itself. If `handsOnEveryOrder`, the bodies hand on every level though none of the other lists names one.
	private init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable], givenLevelsLacking levelsLacking: Set<TypeBody.Level>, leavingEmpty levelsLeftEmpty: Set<SeamSignature.ScopeEnum.Key>, formingInLoops levelsFormedInLoops: Set<SeamSignature.ScopeEnum.Key> = [], handsOnEveryOrder: Bool = false) throws {
		self.levelsLeftEmpty = levelsLeftEmpty
		isMadeAgainWhereRootLacksLevel = levelsLacking.isEmpty && levelsLeftEmpty.isEmpty && levelsFormedInLoops.isEmpty && !handsOnEveryOrder
		self.instantiables = instantiables
		(labelsRead, labelsReadAsLazyWrappers) = Self.labelsRead(in: declarations)
		librariesMakingLevels = Set(levelsLacking.lazy.map { $0.keys[$0.keys.count - 1].seamType })
		ownLevelsLacking = Set(levelsLacking.lazy.filter { $0.keys.count == 1 }.map(\.keys[0]))
		levelsNoPlaceHands = Set(levelsLacking.lazy.filter { $0.keys.count > 1 }.map { $0.keys[$0.keys.count - 1] })
		self.levelsFormedInLoops = levelsFormedInLoops
		for var library in boundByRoots.compactMap(\.library) {
			let moduleName = instantiables[library.type]?.moduleName
			library.librariesOfOtherModules = Set(library.enumsByKey.keys.lazy.map(\.seamType)).filter { instantiables[$0]?.moduleName != moduleName }
			libraries[library.type] = library
		}
		if !libraries.isEmpty {
			let waysToPlaces = WaysToPlaces(in: declarations)
			for root in declarations.roots {
				libraries[declarations.graph.nodes[root].scope.instantiable.concreteInstantiable]?.propertiesStartingLast = waysToPlaces.propertiesStartingLast(beneath: root)
			}
			self.waysToPlaces = waysToPlaces
		}
		positionsAsFirstReached = positionsAsFirstReached(in: declarations)
		var pending = [(body: Int, declaration: Int)]()
		for (position, root) in declarations.roots.enumerated() {
			let boundByRoot = boundByRoots.indices.contains(position) ? boundByRoots[position] : TypeBody.RootBindings()
			roots.append(index(of: root, in: declarations, isSendable: false, isRoot: true, boundByRoot: boundByRoot, library: library(boundByRoot.library?.type, handing: root), pending: &pending))
		}
		// The first root's bodies come first.
		pending.reverse()
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: declarations, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		readLevelsThroughWidestCalls(in: declarations)
		settleReads()
	}

	/// Finds the levels that a library's own root lacks only because each way to one leads through a member that another module
	/// alone can call (`TypeBody.Library.takesNothingToRead(_:of:)`). SafeDI 2.4.6's code calls it, and doesn't compile, so a
	/// place that would be `nil` for that reason is an error, whether something has to build it or not.
	///
	/// A library's ways are walked twice for each family of a place's levels, whichever levels are looked for.
	private mutating func findLevelsBehindValuesOfOtherModules() {
		for root in roots {
			guard let library = bodies[root].library.flatMap({ libraries[$0] }), !library.librariesOfOtherModules.isEmpty else { continue }
			var waysByOwnKey = [SeamSignature.ScopeEnum.Key: (all: TypeBody.Library.WaysThroughFills, callable: TypeBody.Library.WaysThroughFills)]()
			for row in bodies[root].rows {
				guard let level = values[Int(row.value)].level else { continue }
				var isReachedByAny = false
				var isReachedByCallable = false
				for isSendable in [false, true] {
					let ownKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[level.keys.count - 1].holeType, isSendable: isSendable, describedType: nil)
					let ways = waysByOwnKey[ownKey] ?? (all: library.waysThroughFills(from: ownKey, includingValuesOfOtherModules: true), callable: library.waysThroughFills(from: ownKey))
					waysByOwnKey[ownKey] = ways
					isReachedByAny = isReachedByAny || ways.all.reaches(level)
					isReachedByCallable = isReachedByCallable || ways.callable.reaches(level)
				}
				if isReachedByAny, !isReachedByCallable {
					levelsBehindValuesOfOtherModules.insert(level)
				}
			}
		}
	}

	/// Fills the places of a level with `nil` where nothing hands a library's own tree the level of places built only if
	/// available, as the library's initializer, which its caller's code relies on, asks for none.
	///
	/// The call whose places they are makes the level, as nothing else reads it. So a function that no caller hands such a level
	/// takes none, and one that only some callers do is handed one by the others that they make for the call: the initializer
	/// of an `actor` takes no level that a closure captured. Where a type of the tree reads a place from the level itself, its
	/// root makes the level, and the functions between hand it on.
	///
	/// It visits each answer of the module's calls once, and what each hands on once more for each of the two walks.
	private mutating func handNothingForOptionalLevels() {
		func isOptionalLevel(_ row: RowOfBody) -> Bool {
			values[Int(bodies[row.body].rows[row.row].value)].level?.isOfPlacesBuiltOnlyIfAvailable == true
		}
		/// The row of the body `index` that `answer` takes a level from, and whether it takes one at all.
		func source(of answer: TypeBody.Answer, in index: Int) -> (row: RowOfBody?, exists: Bool) {
			let handed = if case let .level(use) = answer {
				bodies[index].levelUses[Int(use)].answer
			} else {
				answer
			}
			switch handed {
			case let .row(row):
				let row = RowOfBody(body: index, row: Int(row))
				return (isOptionalLevel(row) ? row : nil, true)
			case .nothing:
				return (nil, false)
			case .item, .made, .forwarded, .field, .handed, .level, .notBoundYet:
				return (nil, true)
			}
		}
		var steps = 0
		var readers = [RowOfBody: [RowOfBody]]()
		var sources = [RowOfBody: [RowOfBody]]()
		var handedRows = Set<RowOfBody>()
		var rowsReadByTypes = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		var typesToVisit = [RowOfBody]()
		for index in bodies.indices where bodies[index].library != nil {
			for call in bodies[index].calls {
				steps += 1 + call.answers.count
				for (position, answer) in call.answers.enumerated() {
					let called = RowOfBody(body: Int(call.body), row: position)
					guard isOptionalLevel(called) else { continue }
					let source = source(of: answer, in: index)
					if let row = source.row {
						readers[row, default: []].append(called)
						sources[called, default: []].append(row)
					} else if source.exists, handedRows.insert(called).inserted {
						toVisit.append(called)
					}
				}
			}
			guard case .type = bodies[index].kind else { continue }
			for item in bodies[index].items {
				if case let .place(use) = item.kind, let row = source(of: .level(use), in: index).row, rowsReadByTypes.insert(row).inserted {
					typesToVisit.append(row)
				}
			}
		}
		while let row = toVisit.popLast() {
			for reader in readers[row, default: []] {
				steps += 1
				if handedRows.insert(reader).inserted {
					toVisit.append(reader)
				}
			}
		}
		while let row = typesToVisit.popLast() {
			for source in sources[row, default: []] {
				steps += 1
				if rowsReadByTypes.insert(source).inserted {
					typesToVisit.append(source)
				}
			}
		}
		/// Whether what `answer` takes a level from is handed one.
		func isHanded(_ answer: TypeBody.Answer, in index: Int) -> Bool {
			let source = source(of: answer, in: index)
			return source.row.map { handedRows.contains($0) || !bodies[index].isRoot && rowsReadByTypes.contains($0) } ?? source.exists
		}
		for index in bodies.indices where bodies[index].library != nil {
			for call in bodies[index].calls.indices {
				let made = bodies[index].calls[call]
				for (position, answer) in made.answers.enumerated() {
					let called = RowOfBody(body: Int(made.body), row: position)
					guard isOptionalLevel(called), !isHanded(answer, in: index) else { continue }
					if case let .level(use) = answer {
						// Nothing reads the level any more.
						bodies[index].levelUses[Int(use)] = TypeBody.LevelUse(level: bodies[index].levelUses[Int(use)].level, spot: made.spot)
					}
					if handedRows.contains(called) || rowsReadByTypes.contains(called) {
						let level = bodies[called.body].rows[position].value
						bodies[index].calls[call].answers[position] = .level(Int32(bodies[index].levelUses.count))
						bodies[index].calls[call].forms[position] = [.exists, .isNotSendableWrapper]
						bodies[index].levelUses.append(TypeBody.LevelUse(level: level, levelMadeAround: values[Int(level)].level, spot: made.spot))
					} else {
						bodies[index].calls[call].answers[position] = .nothing
						bodies[index].calls[call].forms[position] = []
					}
				}
			}
			guard case .libraryCall = bodies[index].kind else { continue }
			for item in bodies[index].items {
				if case let .place(use) = item.kind, !isHanded(.level(use), in: index), let level = values[Int(bodies[index].levelUses[Int(use)].level)].level, level.isOfPlacesBuiltOnlyIfAvailable {
					bodies[index].levelUses[Int(use)].levelMadeAround = level
					bodies[index].levelUses[Int(use)].answer = .nothing
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// The levels that a library's own root reads from above, where nothing hands it any.
	private var levelsLackingAtRoots: Set<TypeBody.Level> {
		Set(roots.flatMap { root in
			bodies[root].rows.compactMap { values[Int($0.value)].level }
		})
	}

	/// The hole types of the levels that the tree of the library's own root at the position `position` reads where nothing
	/// can hand it any, for places that something has to build, each with the reason.
	func levelsLacking(atRoot position: Int) -> [SeamSignature.HoleType: DependencyTreeGenerator.DependencyTreeGeneratorError.UnreachableOpenPlace.Reason] {
		let root = bodies[roots[position]]
		var reasons = [SeamSignature.HoleType: DependencyTreeGenerator.DependencyTreeGeneratorError.UnreachableOpenPlace.Reason]()
		for row in root.rows {
			guard let level = values[Int(row.value)].level else { continue }
			let holeType = level.keys[level.keys.count - 1].holeType
			if levelsBehindValuesOfOtherModules.contains(level) {
				reasons[holeType] = .throughValuesOfOtherModule
			} else if !level.isOfPlacesBuiltOnlyIfAvailable || levelsHeldBySendableLevels.contains(level), reasons[holeType] == nil {
				reasons[holeType] = holdsSendableFunction(beneath: roots[position]) ? .insideSendableFunction : .notHandedOnTheWay
			}
		}
		for holeType in root.library.flatMap({ holeTypesReadWithoutValues[$0] }) ?? [] where reasons[holeType] == nil {
			reasons[holeType] = .insideSendableFunction
		}
		return reasons
	}

	/// Whether a `@Sendable` function builds anything beneath the body at the index `root`. It is asked only for an error's
	/// sentence, and visits each body beneath the root once.
	private func holdsSendableFunction(beneath root: Int) -> Bool {
		var visited = Set([root])
		var toVisit = [root]
		while let index = toVisit.popLast() {
			for call in bodies[index].calls {
				if call.isInSendableFunction || call.handsSendableClosure || bodies[Int(call.body)].isSendable {
					return true
				}
				if visited.insert(Int(call.body)).inserted {
					toVisit.append(Int(call.body))
				}
			}
		}
		return false
	}

	/// Finds what the bodies' reads, once settled, decide for the functions written of them.
	private mutating func finish() {
		handNothingToNextRoundBeneathActors()
		handNothingToActorsFilledInsideFills()
		listUsesOfHandedValues()
		orderRowsOfPlaceBuilders()
		orderRows()
		findLevelMembersLeftUnread()
		for index in bodies.indices {
			listUsesOfRows(ofBody: index)
		}
		findFunctionsConstructingActors()
		spellRowsAsDeclared()
		markLoopMembersMadeInSendableFunctions()
		markCaptures()
		markLevelsSentToActors()
		findFunctionsDeclaredOncePerModule()
	}

	/// Each declaration the module sees, by each type it fulfills.
	let instantiables: [TypeDescription: Instantiable]
	/// The body of each root of the declarations, in their order.
	private(set) var roots = [Int]()
	private(set) var bodies = [TypeBody]()
	/// Each value some body reads, by its index.
	private(set) var values = [TypeBody.ReadValue]()
	/// Each way some read spells the property of a value, its type unwrapped: `any Service` and `Service` are one value.
	private(set) var spellings = [Property]()

	/// What makes two bodies one: facts of what the body is made of, never the way to it. `library` is the library whose own
	/// tree the body is built in, where it leads to an open place of it: the levels it is handed are that library's types.
	private enum Key: Hashable {
		/// The body of a type, or of a library's call, by its record. A root another root builds has a body of its own as the
		/// root it is, which constructs nothing.
		case type(ObjectIdentifier, isSendable: Bool, isRoot: Bool, library: TypeDescription?)
		/// A level of a library, by the facts of the levels that lead back to it (`LibraryLevelGroup`), for every call that
		/// gives it the same ones.
		case level(LibraryLevel, group: Int, isSendable: Bool, library: TypeDescription?)
	}

	/// What a library call's levels read of the call, made once for each call the module's types make. It is held until the
	/// module's bodies are made (`placesByCall`), and grows with the levels, places and fills the call reaches: a call copies no
	/// other call's.
	private struct CallPlaces {
		/// The call's builders, in the order the library's tree first holds a place of each one's hole type
		/// (`buildersInPlaceOrder(of:)`).
		let builders: [SeamSignature.Builder]
		/// Each enum the call's builders reach, by its key.
		let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
		/// The place the call fills at each site, and what fills it. A case finds its fill by its site, never by how its enum
		/// is spelled: a library's file can name one level a carrier where it lists the place, and not where it lists the enum.
		let fillsBySite: [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]
		/// The hole types whose places the call's module fills, or gives `nil` (`SeamCall.reasonsLeftNil`).
		let filledHoleTypes: Set<SeamSignature.HoleType>
		/// The hole types some fill of which leads to an open place of the library whose own tree makes the call.
		let holeTypesLeadingToOpenPlaces: Set<SeamSignature.HoleType>
		/// The type each hole type's places build as the call's builder of that hole type spells it, which a level's carrier
		/// is generic over (`SeamSignature.Builder.parameterType`'s innermost generic argument).
		let builtTypeByHoleType: [SeamSignature.HoleType: TypeDescription]
		/// The order in which each level with several cases of filled calls calls what its cases hold, by their positions among
		/// the enum's (`TypeBodies.casesInPlaceOrder(of:)`); a level it doesn’t list calls them in the enum's order.
		let casesInPlaceOrder: [SeamSignature.ScopeEnum.Key: [Int]]
		/// Each level's place among those of the call, as a walk from the library's builders through each level's cases, both
		/// in place order, first meets it.
		let positionByLevel: [SeamSignature.ScopeEnum.Key: Int32]
		/// The levels whose places a `@Sendable` function fills, of the level's enum or of one its cases lead to.
		let levelsFilledInSendableFunctions: Set<SeamSignature.ScopeEnum.Key>
		let reach: LibraryCallReach
		/// The group each level the call's functions form is in (`groups`), by its index: for each library in whose own tree the
		/// call leads to an open place, and for every other tree under `nil`.
		var groupByLevel = [TypeDescription?: [LibraryLevel: Int]]()

		/// What fills the place `enumCase` is, where it is one: a call holds one place of a case
		/// (`SeamSignature.placesHandedToCallers(onePlacePerCase:)`), or the first of two its library spells differently.
		func fill(of enumCase: SeamSignature.ScopeEnum.Case) -> (declaration: Int, hole: SeamSignature.Hole)? {
			enumCase.placeSites.lazy.compactMap { fillsBySite[$0] }.first
		}

		/// The places of `enumCase` the call fills.
		func filledPlaces(of enumCase: SeamSignature.ScopeEnum.Case) -> [SeamSignature.Hole] {
			enumCase.placeSites.compactMap { fillsBySite[$0]?.hole }
		}
	}

	/// The places of each library call, by the call's declaration: asked by declaration alone.
	private var placesByCall = [Int: CallPlaces]()

	/// The groups of levels the module's calls reach, each once, and the calls that reach each.
	private var groups = [(facts: LibraryLevelGroup, calls: CallsOfLibraryLevelGroup)]()
	private var indexByGroup = [LibraryLevelGroup: Int]()

	/// The labels some type the module builds receives.
	private let labelsRead: Set<String>
	/// The labels some type the module builds receives as a lazy wrapper.
	private let labelsReadAsLazyWrappers: Set<String>

	/// The position of each dependency of a library's type among the type's own, by label, of the types on the way to a place.
	private var positionsByLabelAndType = [SeamSignature.Hole.PathType: [String: Int]]()

	/// The position of each of the module's declarations as a walk from its roots first reaches it
	/// (`positionsAsFirstReached(in:)`), by the declaration.
	private var positionsAsFirstReached = [Int]()

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
	}

	/// Whether the bodies are read for the first time. They are then thrown away and made again if a library's own root lacks a level.
	private let isMadeAgainWhereRootLacksLevel: Bool
	/// The libraries that some way into a loop hands too few levels of, which the loop's types make where they need one.
	private let librariesMakingLevels: Set<TypeDescription>
	/// The levels of a library's own type that no root holds. Of any other the caller holds one that a type of the loop reads, so
	/// none is made there that leaves out a value its members take, unless `levelsLeftEmpty` names it.
	private let ownLevelsLacking: Set<SeamSignature.ScopeEnum.Key>
	/// The levels that a fill of another library's place reads and the library's caller hands no way to there: the fill's type
	/// reads its `Sendable` level in their place.
	private let levelsNoPlaceHands: Set<SeamSignature.ScopeEnum.Key>
	/// The levels that each type of a loop is handed alone, also in a closure that returns it, and forms the levels around itself:
	/// those that the bodies read before asked for in more than one order of the library types around them.
	private let levelsFormedInLoops: Set<SeamSignature.ScopeEnum.Key>
	/// The innermost levels that the bodies ask for in more than one order of the library types around them, as far as the
	/// types of the loop can form those around it (`TypeBody.Library.levelOfTree(heldAtPlacesOf:isReadByRoot:)`).
	private var levelsAskedForInManyOrders = Set<SeamSignature.ScopeEnum.Key>()
	/// The levels that nothing hands to some place that reads them, even where the loop’s types make those that leave out no
	/// value, and that a type can make from its own if it leaves out one.
	private let levelsLeftEmpty: Set<SeamSignature.ScopeEnum.Key>
	/// The levels that a type could have made from its own, but for a value that they would leave out.
	private var levelsNotMade = Set<SeamSignature.ScopeEnum.Key>()
	/// By the library, the hole types of the places that a type leads to through its `Sendable` level though the property isn’t
	/// `Sendable`, as in a loop that some `Sendable` builder is on, where the plain level’s member takes values that the
	/// `Sendable` one’s can’t. What fills such a place would get `nil` for them. Where the library’s signature lists the
	/// values as handed on at each such place, no module that fills it could tell, so the library itself is refused.
	private var holeTypesReadWithoutValues = [TypeDescription: Set<SeamSignature.HoleType>]()
	/// `TypeBody.Library.plainLevels(readingFromAbove:forPlacesOf:)`, by what it is asked.
	private var levelsReadingFromAbove = [ReadFromAbove: Set<SeamSignature.ScopeEnum.Key>]()
	/// `TypeBody.Library.labelsRefusedByHoleType()`, by the library.
	private var labelsRefusedByHoleType = [TypeDescription: [SeamSignature.HoleType: Set<String>]]()

	private struct ReadFromAbove: Hashable {
		let library: TypeDescription
		let holeType: SeamSignature.HoleType
		let label: String
	}

	/// The closures through which a level of a called library's `Sendable` family makes the plain level of a fill that it holds.
	/// Where nothing can hand a library's own root such a closure, SafeDI 2.4.6 generated code that doesn't compile, so a place
	/// that the fill declares is reported even if it is built only if available: no app loses its `nil`. A place that a library's
	/// own initializer takes gets `nil` there, as in every other later round.
	private var levelsHeldBySendableLevels = Set<TypeBody.Level>()
	/// The levels that a library's own root lacks for `findLevelsBehindValuesOfOtherModules()`'s reason.
	private var levelsBehindValuesOfOtherModules = Set<TypeBody.Level>()

	/// A member of a library’s level, by the level’s enum and the position of the member’s case.
	struct LevelMember: Hashable {
		let key: SeamSignature.ScopeEnum.Key
		let position: Int

		init(_ step: TypeBody.LevelStep) {
			key = step.scopeEnum.key
			position = step.position
		}
	}

	/// The members that nothing in the module reads from a level the library’s caller made, since an actor is handed one that
	/// holds `nil` in its place (`findLevelMembersLeftUnread()`).
	private(set) var levelMembersLeftUnread = Set<LevelMember>()

	/// Which declarations lead to an open place of a library's own tree; `nil` where no root is a library's.
	private var waysToPlaces: WaysToPlaces?
	/// Each library whose own tree a root builds.
	private(set) var libraries = [TypeDescription: TypeBody.Library]()
	private var indexByValue = [TypeBody.ReadValue: Int32]()
	private var indexBySpelling = [Spelling: Int32]()

	/// Where a body binds a label: its items, in build order, then what it is forwarded.
	private enum Binding {
		case item(Int32)
		case forwarded(Int32)
	}

	/// What a body being added holds until its reads are settled.
	private struct Unsettled {
		var bindingsByLabel = [String: [Binding]]()
		var rowByValue = [Int32: Int32]()
		var callers = [(body: Int, call: Int)]()
		/// Whether a call of another library's initializer is handed the level the body builds.
		var isHandedToLibraryCall = false
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, boundByRoot: TypeBody.RootBindings = TypeBody.RootBindings(), library: TypeDescription? = nil, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
		let key = Key.type(ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot, library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot, kind: !isRoot && scope.seamCall != nil ? .libraryCall : .type, boundByRoot: boundByRoot, leadsToPlaceOf: library))
			pending.append((index, declaration))
			return index
		}
	}

	/// The index of the body of `level`, which the call made at `declaration` reaches: that of the first call that gives the
	/// level's group the same facts.
	private mutating func index(ofLevel level: LibraryLevel, inCall declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, library: TypeDescription?, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let group = placesByCall[declaration]?.groupByLevel[library]?[level] ?? -1
		let key = Key.level(level, group: group, isSendable: isSendable, library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let scope = declarations.graph.nodes[declaration].scope
			let index = bodies.count
			indexByKey[key] = Int32(index)
			var body = TypeBody(scope: scope, isSendable: isSendable, isRoot: false, kind: .level(level.key), leadsToPlaceOf: library)
			body.levelsHeldAtPlaces = level.levelsHeldAtPlaces
			body.levelGroup = group
			if level.takesPlaceBuilder {
				body.placeBuilder = Int32(index + 1)
				bodies.append(body)
				// The closure is `@Sendable` where some function of the level's captures it, whoever calls the level.
				let isClosureSendable = placesByCall[declaration]?.levelsFilledInSendableFunctions.contains(level.key) == true
				bodies.append(TypeBody(scope: scope, isSendable: isClosureSendable, isRoot: false, kind: .placeBuilder))
			} else {
				bodies.append(body)
			}
			pending.append((index, declaration))
			return index
		}
	}

	/// The index of `value` among the values the bodies read, which holds it from now on.
	private mutating func index(of value: TypeBody.ReadValue) -> Int32 {
		if let index = indexByValue[value] {
			return index
		} else {
			indexByValue[value] = Int32(values.count)
			values.append(value)
			return Int32(values.count - 1)
		}
	}

	/// A read of `property`, made at `spot` for the type's dependency at the position `dependency`.
	private mutating func read(_ property: Property, onlyIfAvailable: Bool, at spot: Int, for dependency: Int32) -> TypeBody.Read {
		let unwrapped = property.asUnwrappedProperty
		let valueIndex = index(of: TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional))
		return TypeBody.Read(spot: Int32(spot), value: valueIndex, spelling: index(ofSpelling: unwrapped, of: valueIndex), isRequired: !onlyIfAvailable, dependency: dependency)
	}

	/// The index of `property`, its type unwrapped, among the spellings of the value of the index `value`.
	private mutating func index(ofSpelling property: Property, of value: Int32) -> Int32 {
		let spelling = Spelling(value: value, type: property.typeDescription.asSource)
		let index = indexBySpelling[spelling] ?? Int32(spellings.count)
		if Int(index) == spellings.count {
			indexBySpelling[spelling] = index
			spellings.append(property)
		}
		return index
	}

	/// The library whose levels the body of `declaration` is handed where a body that is handed those of `library` builds it:
	/// none where it leads to no open place.
	private func library(_ library: TypeDescription?, handing declaration: Int) -> TypeDescription? {
		library.flatMap { waysToPlaces?.leadsToPlace[declaration] == true ? $0 : nil }
	}

	/// The index among the values of the level `keys` ends in, of the library `library`.
	private mutating func index(ofLevel level: TypeBody.Level, of library: TypeDescription) -> Int32 {
		index(of: TypeBody.ReadValue(level: level, type: libraries[library]?.type(of: level) ?? level.keys[0].seamType))
	}

	/// How a level among the values is spelled.
	private mutating func spelling(ofLevel value: Int32) -> Int32 {
		let spelling = Spelling(value: value, type: "")
		if let index = indexBySpelling[spelling] {
			return index
		} else {
			indexBySpelling[spelling] = Int32(spellings.count)
			spellings.append(values[Int(value)].property)
			return Int32(spellings.count - 1)
		}
	}

	/// Notes the places of the hole type of `member`, a member of the `Sendable` family that returns `returned`, whose types
	/// would read a value that only `plainMember`, the plain family’s, takes. A value that every way on to a place declares
	/// anew is no loss. Nor is one that no type of the module’s trees receives: the loop hands it on for the app alone, and most
	/// apps read none, so refusing the library would refuse apps that are right. Nor is one that the
	/// signature lists as lost at a place of the hole type: the app that reads it there is refused, and any other is right.
	private mutating func noteValuesLost(reading member: TypeBody.LevelStep, inPlaceOf plainMember: TypeBody.LevelStep?, returning returned: TypeBody.Level?, in library: TypeBody.Library) {
		let holeType = member.scopeEnum.key.holeType
		guard let plainMember, holeTypesReadWithoutValues[library.type]?.contains(holeType) != true else { return }
		let labelsTaken = Set((member.scopeEnum.cases[member.position].values?.fields ?? []).map(\.property.label))
		for field in plainMember.scopeEnum.cases[plainMember.position].values?.fields ?? [] where labelsRead.contains(field.property.label) && !labelsTaken.contains(field.property.label) {
			let labelsRefused = labelsRefusedByHoleType[library.type] ?? library.labelsRefusedByHoleType()
			labelsRefusedByHoleType[library.type] = labelsRefused
			guard labelsRefused[holeType]?.contains(field.property.label) != true else { continue }
			if let levelReturned = returned?.keys.last {
				let read = ReadFromAbove(library: library.type, holeType: holeType, label: field.property.label)
				let levels = levelsReadingFromAbove[read] ?? library.plainLevels(readingFromAbove: read.label, forPlacesOf: holeType)
				levelsReadingFromAbove[read] = levels
				guard levels.contains(levelReturned) else { continue }
			}
			holeTypesReadWithoutValues[library.type, default: []].insert(holeType)
		}
	}

	/// A use, at the item `spot` of the type `body` builds, of the member of its library's enums for the property `label` that
	/// returns `returned`, or is the place where that is `nil`; `nil` where the type has no such member. The type's plain enum
	/// comes first, unless what the member returns goes on into a `@Sendable` function of the type's or no place hands the level.
	private mutating func levelUse(ofMemberFor label: String, returning returned: TypeBody.Level?, isInSendableFunction: Bool, holeType: SeamSignature.HoleType, at spot: Int32, for dependency: Int32, in body: inout TypeBody) -> TypeBody.LevelUse? {
		guard let type = body.library, let library = libraries[type] else { return nil }
		let describedType = body.isRoot ? nil : body.scope.instantiable.concreteInstantiable
		let readsSendableFirst = isInSendableFunction || levelsNoPlaceHands.contains(SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: false, describedType: describedType))
		for isSendable in [readsSendableFirst, !readsSendableFirst] {
			let key = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: isSendable, describedType: describedType)
			guard let member = library.member(returning: returned, for: label, of: key) else { continue }
			if isSendable, !body.scope.instantiable.dependencies[Int(dependency)].property.propertyType.isSendable {
				let plainKey = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: false, describedType: describedType)
				noteValuesLost(reading: member, inPlaceOf: library.member(returning: returned, for: label, of: plainKey), returning: returned, in: library)
			}
			var use = TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [key]), of: type), member: member, spot: spot)
			// A member of the `Sendable` family takes what the library it leads to is forwarded, which the call of that library hands
			// it (`TypeBody.Level.forwarded`).
			for field in isSendable ? [] : member.scopeEnum.cases[member.position].values?.fields ?? [] {
				use.fields.append(Int32(body.reads.count))
				body.reads.append(read(field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property, onlyIfAvailable: field.property.typeDescription.isOptional, at: Int(spot), for: dependency))
			}
			return use
		}
		return nil
	}

	/// A use of the member of the type's `Sendable` enum for the property `label`, a call whose place a type fills that a loop
	/// builds again in a `@Sendable` function. The later rounds read the level of that type there, so the enum's member returns
	/// it without the levels of the call around it, and no enum has a member for the first round, which makes those levels
	/// itself. `nil` where the type has no such member, or where the call hands the level what it forwards; without that, a
	/// member of a `Sendable` enum takes no values.
	private mutating func levelUse(ofSendableMemberFor label: String, returning returned: TypeBody.Level, holeType: SeamSignature.HoleType, at spot: Int32, in body: TypeBody) -> TypeBody.LevelUse? {
		guard returned.keys.count > 1, returned.forwarded.isEmpty, let type = body.library, let library = libraries[type] else { return nil }
		let key = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: true, describedType: body.isRoot ? nil : body.scope.instantiable.concreteInstantiable)
		var member: (scopeEnum: SeamSignature.ScopeEnum, position: Int)?
		for start in 1..<returned.keys.count where member == nil {
			GenerationWork.record(1, by: .findingMembersOfFillersLevels)
			member = library.member(returning: TypeBody.Level(keys: Array(returned.keys[start...])), for: label, of: key)
		}
		return member.map { TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [key]), of: type), member: $0, levelMadeAroundMember: returned, spot: spot) }
	}

	// MARK: What a body binds, reads and calls

	/// The children of `declaration` in the tree of `library`, in the order it builds them. What a property hands the places
	/// it leads to is bound before it: where a way back into a loop makes a property seem to lead to a place, and another
	/// property hands it on, it starts with its siblings.
	private static func children(of declaration: Int, inTreeOf library: TypeBody.Library, isRoot: Bool, in declarations: TypeFactsModuleDeclarations) -> [TypeFactsModuleDeclarations.Child] {
		let type = declarations.graph.nodes[declaration].scope.instantiable.concreteInstantiable
		let labelsHandedByLabel = library.labelsHandedByLabel[isRoot ? nil : type] ?? [:]
		var startingLast = library.propertiesStartingLast[type] ?? [:]
		while true {
			let children = declarations.children(of: declaration, startingAfterSiblings: startingLast)
			var labelsHandedBefore = Set<String>()
			var handedTooEarly = Set<Property>()
			for child in children {
				guard let property = declarations.graph.nodes[child.declaration].property, child.filledHole == nil else { continue }
				if labelsHandedBefore.contains(property.label), startingLast[property] != nil {
					handedTooEarly.insert(property)
				}
				labelsHandedBefore.formUnion(labelsHandedByLabel[property.label] ?? [])
			}
			guard !handedTooEarly.isEmpty else { return children }
			// Each further round starts at least one of the type's properties with its siblings again, so there are at most as
			// many as `startingLast` holds.
			for property in handedTooEarly {
				startingLast[property] = nil
			}
			GenerationWork.record(children.count, by: .bindingTypeBodies)
		}
	}

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
		switch bodies[index].kind {
		case .type, .placeBuilder:
			// What a level's function takes for what its places hold (`placeBuilder`) builds nothing itself, so none is bound.
			break
		case .libraryCall:
			return try bindLibraryCall(index, as: declaration, in: declarations, pending: &pending)
		case let .level(level):
			return bindLevel(index, LibraryLevel(key: level, takesPlaceBuilder: bodies[index].placeBuilder >= 0, levelsHeldAtPlaces: bodies[index].levelsHeldAtPlaces), ofCall: declaration, in: declarations, pending: &pending)
		}
		var body = bodies[index]
		let instantiable = body.scope.instantiable
		var references = [Property: String]()
		for case let .aliased(property, _, _, _, reference) in body.scope.propertiesToGenerate {
			references[property] = reference
		}
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		let children = if let library = body.library.flatMap({ libraries[$0] }) {
			Self.children(of: declaration, inTreeOf: library, isRoot: body.isRoot, in: declarations)
		} else {
			declarations.children(of: declaration)
		}
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		for child in children where child.filledHole == nil {
			let node = declarations.graph.nodes[child.declaration]
			if node.key.leaf == .none {
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: node, buildingMock: false))
			}
			guard let property = node.property, bound.insert(property).inserted, let dependency = dependencyByLabel[property.label] else { continue }
			let spot = Int32(body.items.count)
			var loop = child.loop
			if loop >= 0 {
				loop = firstMemberByLoop[loop] ?? spot
				firstMemberByLoop[child.loop] = loop
			}
			switch node.key.leaf {
			case .hole:
				// Beneath a root of an app, a hole is a property instantiated only if available that no type fulfills, which
				// the root's tree binds to `nil` (`DependencyTreeGenerator.unavailableDependency(_:)`). In a library's own tree
				// it is an open place, held by a level of the library.
				let holeType = SeamSignature.HoleType(instantiatedType: instantiable.dependencies[Int(dependency)].asInstantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically)
				if let use = levelUse(ofMemberFor: property.label, returning: nil, isInSendableFunction: property.propertyType.isSendable, holeType: holeType, at: spot, for: dependency, in: &body) {
					body.items.append(TypeBody.Item(property: property, kind: .place(use: Int32(body.levelUses.count)), dependency: dependency, loop: loop))
					body.levelUses.append(use)
				} else {
					body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
				}
			case .alias:
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential, reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, library: self.library(body.library, handing: child.declaration), pending: &pending)
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential), dependency: dependency, loop: loop))
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called), isInLoopWithSendableWay: waysToPlaces?.isInLoopWithSendableWay(from: declaration, to: child.declaration) == true))
				body.erasedInstantiatorMismatch = body.erasedInstantiatorMismatch ?? ErasedInstantiatorForwardedPropertiesMismatchError(
					property: property,
					declarationLocation: instantiable.dependencies.first(where: { $0.property == property })?.declarationLocation,
					parent: instantiable.concreteInstantiable,
					builtInstantiable: node.scope.instantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				)
			}
		}
		var lastMemberByLoop = [Int32: Int]()
		for (spot, item) in body.items.enumerated() where item.loop >= 0 {
			if let last = lastMemberByLoop.updateValue(spot, forKey: item.loop) {
				body.items[last].nextInLoop = Int32(spot)
			}
		}
		if !body.isRoot {
			try readInitializerArguments(of: &body)
		}
		GenerationWork.record(1 + body.items.count + body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// Reads what the initializer of `body`'s type is handed from above, and spells the rest of its arguments.
	private mutating func readInitializerArguments(of body: inout TypeBody) throws {
		let instantiable = body.scope.instantiable
		guard let initializer = instantiable.initializer else { return }
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		for (argument, dependency) in try initializer.createInitializerArguments(given: instantiable.dependencies) {
			guard case let .received(onlyIfAvailable) = dependency.source, let position = dependencyByLabel[dependency.property.label] else {
				body.arguments.append(.spelled(argument.spelled))
				continue
			}
			body.arguments.append(.read(label: argument.label.spelledAsArgumentLabel, read: Int32(body.reads.count)))
			body.reads.append(read(dependency.property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: position))
		}
	}

	/// Binds a call of another module's library type: one item for each builder of the library, in place order, which calls
	/// the function of the builder's level, then the parameters of the tier the call reaches, read from above.
	private mutating func bindLibraryCall(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) throws {
		var body = bodies[index]
		// Only a scope with a library call is a call's body (`index(of:in:isSendable:isRoot:level:pending:)`).
		guard let call = body.scope.seamCall else { return }
		var places = placesByCall[declaration] ?? places(of: call, at: declaration, in: declarations)
		if places.groupByLevel[body.library] == nil {
			places.groupByLevel[body.library] = try groupLevels(of: call, at: declaration, in: declarations, library: body.library, places: places)
		}
		placesByCall[declaration] = places
		for builder in places.builders {
			if let library = body.library, !places.filledHoleTypes.contains(builder.enumKey.holeType) {
				// What this module fills with nothing, the library's own caller is handed the level of.
				libraries[library]?.read(call.calledBuilders.scopeEnums, ofCalledLibrary: builder.enumKey.seamType)
				libraries[library]?.read(builtTypeOf: builder)
				let spot = Int32(body.items.count)
				body.items.append(TypeBody.Item(property: Self.memberProperty(label: builder.label, forming: builder.enumKey), kind: .place(use: Int32(body.levelUses.count)), dependency: spot, loop: -1))
				let structOfForwarded = builder.enumKey.isSendable ? libraries[library]?.carrierValues.run(ofValuesForwardedTo: body.scope.instantiable.concreteInstantiable) : nil
				let forwarded: [TypeDescription] = if let structOfForwarded {
					[structOfForwarded.structType(qualifiedBy: nil)]
				} else if builder.enumKey.isSendable {
					body.forwarded.map { $0.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping) }
				} else {
					[]
				}
				body.levelUses.append(TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builder.enumKey], forwarded: forwarded, valuesInForwardedStruct: structOfForwarded?.end ?? 0, isFunctionOfForwardedSendable: !forwarded.isEmpty && body.isSendable), of: library), callsWithForwarded: !forwarded.isEmpty, structOfForwarded: structOfForwarded, spot: spot))
				continue
			}
			let level = self.index(ofLevel: LibraryLevel(key: builder.enumKey, takesPlaceBuilder: false), inCall: declaration, in: declarations, isSendable: body.isSendable || builder.enumKey.isSendable, library: body.library, pending: &pending)
			let spot = Int32(body.items.count)
			body.items.append(TypeBody.Item(property: Self.memberProperty(label: builder.label, forming: builder.enumKey), kind: .built(body: Int32(level), call: Int32(body.calls.count), isErased: false), dependency: spot, loop: -1))
			body.calls.append(TypeBody.Call(spot: spot, body: Int32(level)))
		}
		try readInitializerArguments(of: &body)
		let labelsTakenInSendableClosures = Set(call.parameters.filter { $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		for read in body.reads.indices where labelsTakenInSendableClosures.contains(values[Int(body.reads[read].value)].property.label) {
			body.reads[read].isInSendableClosure = true
		}
		if body.constructsActor {
			let labelsTakenInPlainClosures = Set(call.parameters.filter { $0.deferral == .deferred(isSendable: false) }.map(\.property.label))
			for read in body.reads.indices where labelsTakenInPlainClosures.contains(values[Int(body.reads[read].value)].property.label) {
				body.reads[read].isInClosureSentToActor = true
			}
		}
		GenerationWork.record(1 + body.items.count + 2 * body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// Binds a level of a library a call reaches: for each case of its enum, in order, the fill of the case's place, the
	/// level the case holds, or nothing, beside what the library hands at the case. The functions are called in place order
	/// (`casesInPlaceOrder(of:)`). What it reads of the call beside the
	/// level's facts (`LibraryLevelFacts`) is the declaration of each fill and the place it fills, which the facts name.
	private mutating func bindLevel(_ index: Int, _ level: LibraryLevel, ofCall declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) {
		var body = bodies[index]
		guard let places = placesByCall[declaration], let scopeEnum = places.enumsByKey[level.key], groups.indices.contains(body.levelGroup), let facts = groups[body.levelGroup].facts.factsByLevel[level] else { return }
		var steps = 1 + level.levelsHeldAtPlaces.count
		var items = [TypeBody.Item?](repeating: nil, count: scopeEnum.cases.count)
		var members = [TypeBody.Member?](repeating: nil, count: scopeEnum.cases.count)
		for (rank, position) in (places.casesInPlaceOrder[level.key] ?? Array(scopeEnum.cases.indices)).enumerated() {
			let (enumCase, caseFacts) = (scopeEnum.cases[position], facts.cases[position])
			let spot = Int32(position)
			var place: SeamSignature.Hole?
			// What the member calls, each in the closure the one before it takes (`TypeBody.Call`).
			var called = [Int]()
			if caseFacts.fill != nil, let fill = places.fill(of: enumCase) {
				place = fill.hole
				// The level builds the fill's type, so the file imports what names it.
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: declarations.graph.nodes[fill.declaration], buildingMock: false))
				called = [self.index(of: fill.declaration, in: declarations, isSendable: body.isSendable || fill.hole.property.propertyType.isSendable, isRoot: false, library: library(body.library, handing: fill.declaration), pending: &pending)]
			}
			var isInSendableFunction = body.isSendable
			for held in Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: body.library != nil) {
				called.append(self.index(ofLevel: held, inCall: declaration, in: declarations, isSendable: isInSendableFunction || held.key.isSendable, library: body.library, pending: &pending))
				isInSendableFunction = isInSendableFunction || places.levelsFilledInSendableFunctions.contains(held.key)
			}
			if level.takesPlaceBuilder {
				// What the places hold is the caller's.
				called.append(Int(body.placeBuilder))
			}
			steps += 1 + called.count + caseFacts.fields.count + caseFacts.labelsPassingWrappers.count
			members[position] = TypeBody.Member(
				fields: caseFacts.fields.map { field in
					field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property
				},
				handedWrappers: caseFacts.fields.map(\.handedWrapper),
				labelsPassingWrappers: caseFacts.labelsPassingWrappers,
				place: place,
			)
			let property = place?.property ?? Self.memberProperty(label: enumCase.name, forming: level.key)
			if let first = called.first {
				let firstCall = Int32(body.calls.count)
				// A fill of an erased place is wrapped in the place's type.
				items[position] = TypeBody.Item(property: property, kind: .built(body: Int32(first), call: firstCall, isErased: place?.erasedToConcreteExistential ?? false), dependency: Int32(rank), loop: -1)
				for (depth, index) in called.enumerated() {
					let placeBuilder = Int(bodies[index].placeBuilder)
					body.calls.append(TypeBody.Call(
						spot: spot,
						body: Int32(index),
						within: (0..<Int32(depth)).map { firstCall + $0 },
						handsSendableClosure: depth < called.count - 1 && placeBuilder >= 0 && bodies[placeBuilder].isSendable,
					))
				}
			} else {
				items[position] = TypeBody.Item(property: property, kind: .unavailable, dependency: Int32(rank), loop: -1)
			}
		}
		body.items = items.compactMap(\.self)
		body.members = members.compactMap(\.self)
		GenerationWork.record(steps, by: .bindingTypeBodies)
		bodies[index] = body
	}

	// MARK: Which calls share a level's function

	/// The group of each level the functions of `call`, made at `declaration`, form: by the facts of the levels that lead
	/// back to one another, and of the groups they hold (`LibraryLevelGroup`). The work grows with the levels, the cases and the
	/// values the called library's file lists, and with the parameters of loops that the call adds to its groups.
	private mutating func groupLevels(of call: SeamCall, at declaration: Int, in declarations: TypeFactsModuleDeclarations, library: TypeDescription?, places: CallPlaces) throws -> [LibraryLevel: Int] {
		// What a library's own tree fills with nothing, the library's caller builds.
		let builders = library == nil ? places.builders : places.builders.filter { places.filledHoleTypes.contains($0.enumKey.holeType) }
		var levels = builders.map { LibraryLevel(key: $0.enumKey, takesPlaceBuilder: false) }.uniqued()
		var indexByLevel = [LibraryLevel: Int]()
		for (index, level) in levels.enumerated() {
			indexByLevel[level] = index
		}
		var arrows = [Set<Int>]()
		var labelsHandedInLibrarysWrappers = Set<String>()
		let calledType = places.reach.calledType
		var steps = 0
		while arrows.count < levels.count {
			let level = levels[arrows.count]
			var held = Set<Int>()
			for enumCase in places.enumsByKey[level.key]?.cases ?? [] {
				// The first is enough, whichever a walk of the calls meets first: a place left unfilled because the module doesn't
				// list another keeps `nil`, so only a fault of SafeDI's leads here, which the message asks to be told of.
				guard level.takesPlaceBuilder || !level.levelsHeldAtPlaces.isEmpty || !isLeftUnfilled(enumCase, by: call, places: places, steps: &steps) else {
					throw PlaceWithoutFillError(label: enumCase.name, library: declarations.graph.nodes[declaration].scope.instantiable)
				}
				for heldLevel in Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: library != nil) {
					let index = indexByLevel[heldLevel] ?? levels.count
					if index == levels.count {
						indexByLevel[heldLevel] = index
						levels.append(heldLevel)
					}
					held.insert(index)
				}
				let fields = enumCase.values?.fields ?? []
				steps += 1 + fields.count
				labelsHandedInLibrarysWrappers.formUnion(fields.filter { Self.handedWrapper(of: $0, inCallOf: calledType) == .ofLibrarysValue }.map(\.property.label))
			}
			arrows.append(held)
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var levelsByComponent = [[LibraryLevel]](repeating: [], count: components.count)
		for (index, component) in components.enumerated() {
			levelsByComponent[component].append(levels[index])
		}
		var groupByLevel = [LibraryLevel: Int]()
		// A component comes after each one it leads to.
		for levels in levelsByComponent where !levels.isEmpty {
			var factsByLevel = [LibraryLevel: LibraryLevelFacts]()
			var loopParametersByLevel = [LibraryLevel: [Set<TypeBody.LoopParameter>]]()
			for level in levels {
				var loopParameters = [Set<TypeBody.LoopParameter>]()
				factsByLevel[level] = facts(of: level, in: call, library: library, places: places, labelsHandedInLibrarysWrappers: labelsHandedInLibrarysWrappers, groupByLevel: groupByLevel, declarations: declarations, loopParameters: &loopParameters, steps: &steps)
				if loopParameters.contains(where: { !$0.isEmpty }) {
					loopParametersByLevel[level] = loopParameters
				}
			}
			let group = LibraryLevelGroup(factsByLevel: factsByLevel)
			let index = indexByGroup[group] ?? groups.count
			if index == groups.count {
				indexByGroup[group] = index
				groups.append((group, CallsOfLibraryLevelGroup(widest: places.reach, narrowest: places.reach, loopParametersByLevel: loopParametersByLevel)))
			} else {
				if places.reach.isWider(than: groups[index].calls.widest) {
					groups[index].calls.widest = places.reach
				}
				if places.reach.isNarrower(than: groups[index].calls.narrowest) {
					groups[index].calls.narrowest = places.reach
				}
				for (level, found) in loopParametersByLevel {
					// Into the sets the group keeps, so that a call costs what it adds and not what the calls before it added. A step is
					// an element written to a set: making new sets here would write those of the calls before again, and count them.
					for (enumCase, parameters) in found.enumerated() {
						for parameter in parameters {
							steps += 1
							groups[index].calls.loopParametersByLevel[level, default: Array(repeating: [], count: found.count)][enumCase].insert(parameter)
						}
					}
				}
			}
			for level in levels {
				groupByLevel[level] = index
			}
		}
		GenerationWork.record(steps, by: .comparingLibraryLevels)
		return groupByLevel
	}

	/// Whether `enumCase` is a place that nothing fills though the module holds a type for it: the member would hand the
	/// library `nil`, which is right only at a place the call holds and that no declaration the module reaches fulfills. Where
	/// a type on the way to an only-if-available place is in a module this one doesn't list, SafeDI can't follow the way, so the
	/// place stays empty and the app builds. A required place there is reported with the module to list
	/// (`validateRootsFillEveryHole`). The work grows with the length of the way to each place nothing fills.
	private func isLeftUnfilled(_ enumCase: SeamSignature.ScopeEnum.Case, by call: SeamCall, places: CallPlaces, steps: inout Int) -> Bool {
		guard !enumCase.placeSites.isEmpty, places.fill(of: enumCase) == nil else { return false }
		let holes = enumCase.placeSites.compactMap { call.calledBuilders.holeBySite[$0] }
		steps += holes.reduce(0) { $0 + 1 + $1.typesToOwner.count }
		return holes.isEmpty || holes.contains { hole in
			call.reasonsLeftNil[hole.fillCaseKey] == nil && DependencyTreeGenerator.fulfillingInstantiable(of: hole, in: instantiables) != nil && hole.typesToOwner.allSatisfy { instantiables.declaration(of: $0) != nil }
		}
	}

	/// The facts of `level` as `call` reaches it, and what `call` adds to the parameters of each of its cases
	/// (`TypeBody.Member.loopParameters`). A level it holds that has no group yet leads back to it.
	private func facts(of level: LibraryLevel, in call: SeamCall, library: TypeDescription?, places: CallPlaces, labelsHandedInLibrarysWrappers: Set<String>, groupByLevel: [LibraryLevel: Int], declarations: TypeFactsModuleDeclarations, loopParameters: inout [Set<TypeBody.LoopParameter>], steps: inout Int) -> LibraryLevelFacts? {
		guard let scopeEnum = places.enumsByKey[level.key] else { return nil }
		let calledType = places.reach.calledType
		let innermostHoleType = (level.levelsHeldAtPlaces.last ?? level.key).holeType
		return LibraryLevelFacts(
			enumType: scopeEnum.type,
			builtType: level.takesPlaceBuilder ? nil : places.builtTypeByHoleType[innermostHoleType] ?? innermostHoleType.builtType,
			isPlaceBuilderSendable: level.takesPlaceBuilder && places.levelsFilledInSendableFunctions.contains(level.key),
			cases: scopeEnum.cases.map { enumCase in
				let fields = enumCase.values?.fields ?? []
				var fill: LibraryLevelFacts.Fill?
				if !level.takesPlaceBuilder, level.levelsHeldAtPlaces.isEmpty, let filling = places.fill(of: enumCase) {
					fill = LibraryLevelFacts.Fill(
						record: ObjectIdentifier(declarations.graph.nodes[filling.declaration].scope.identity),
						property: filling.hole.property,
						isErased: filling.hole.erasedToConcreteExistential,
						ownerType: filling.hole.ownerType,
						isBuiltBySendableBuilder: filling.hole.enumPlace?.isBuiltBySendableBuilder == true,
						isHandedItsOwnLabel: filling.hole.fields.contains { $0.property.label == filling.hole.property.label },
						library: self.library(library, handing: filling.declaration),
					)
				}
				// Each place of the case is read once, whatever the number of its fields. What only the way to a place adds, and no
				// read of the module's asks for, is no fact of the level.
				var labelsPassingWrappers = Set<String>()
				var labelsTakingWrappers = Set<String>()
				var loopParametersOfCase = Set<TypeBody.LoopParameter>()
				var valuesLoopsTake = Set<Property>()
				let filledPlaces = labelsHandedInLibrarysWrappers.isEmpty && labelsReadAsLazyWrappers.isEmpty ? [] : places.filledPlaces(of: enumCase)
				for place in filledPlaces {
					let fields = place.fieldsOfEveryWay
					let typesOnTheWay = place.typesOfEveryWay
					steps += fields.count
					for field in fields {
						if labelsHandedInLibrarysWrappers.contains(field.property.label) {
							if Self.passesWrappers(field, ofPlaceIn: level.key, inCallOf: calledType) {
								labelsPassingWrappers.insert(field.property.label)
							} else {
								labelsTakingWrappers.insert(field.property.label)
							}
						}
						if let takingType = field.parameterTakingType, labelsReadAsLazyWrappers.contains(field.property.label) {
							steps += typesOnTheWay.count
							valuesLoopsTake.insert(field.property)
							for takingType in typesNamed(takingType, among: typesOnTheWay, inCallOf: calledType) {
								loopParametersOfCase.insert(TypeBody.LoopParameter(property: field.property, takingType: takingType))
							}
						}
					}
				}
				loopParameters.append(loopParametersOfCase)
				return LibraryLevelFacts.Case(
					name: enumCase.name,
					memberValuesTypeName: scopeEnum.takesValuesPositionally ? nil : enumCase.memberValuesTypeName,
					isLetChildOfCarrier: enumCase.isLetChildOfCarrier(inSendableEnum: level.key.isSendable),
					isHeldInInstantiator: enumCase.isHeldInInstantiator,
					carrierUse: call.calledBuilders.carrierUse(ofEnum: scopeEnum, fields: fields),
					fields: fields.map { field in
						LibraryLevelFacts.Field(property: field.property, memoType: field.memoType, handedWrapper: Self.handedWrapper(of: field, inCallOf: calledType))
					},
					labelsPassingWrappers: labelsPassingWrappers.subtracting(labelsTakingWrappers),
					loopParameters: valuesLoopsTake,
					fill: fill,
					held: Self.levelsHeld(by: enumCase, of: level, places: places, isInLibrarysOwnTree: library != nil).map { held in
						groupByLevel[held].map { .inOtherGroup($0, held) } ?? .inGroup(held)
					},
				)
			},
		)
	}

	/// Whose value the lazy wrapper is made around that a library hands as `field`, or `nil` where it hands the value itself.
	private static func handedWrapper(of field: SeamSignature.Hole.Field, inCallOf calledType: TypeDescription) -> TypeBody.HandedWrapper? {
		field.memoType == nil ? nil : field.seamParameterOrigin.map { $0.seamType == calledType ? .ofCallersValue : .ofLibrarysValue }
	}

	/// The labels some type of `declarations` receives, and those one receives as a lazy wrapper: a look at each dependency, once
	/// for the module.
	private static func labelsRead(in declarations: TypeFactsModuleDeclarations) -> (all: Set<String>, asLazyWrappers: Set<String>) {
		var labels = Set<String>()
		var labelsOfLazyWrappers = Set<String>()
		for node in declarations.graph.nodes {
			for dependency in node.scope.instantiable.dependencies {
				let read: Property
				switch dependency.source {
				case .received:
					read = dependency.property
				case let .aliased(fulfillingProperty, _, _):
					read = fulfillingProperty
				case .instantiated, .forwarded:
					continue
				}
				labels.insert(read.label)
				if read.propertyType.isLazilyInstantiated {
					labelsOfLazyWrappers.insert(read.label)
				}
			}
		}
		return (labels, labelsOfLazyWrappers)
	}

	/// Has each level read what its facts leave out through the call that reaches the most levels, whichever call its body was
	/// bound from: the order of the levels around it, the names spelled `@escaping`, how its result is spelled, and where what
	/// it hands is declared. What names its function is read through the call that reaches the fewest. One step for each value
	/// handed at each case of a level, and for each value in reach of each of the case's places.
	private mutating func readLevelsThroughWidestCalls(in declarations: TypeFactsModuleDeclarations) {
		var firstPositionByCall = [Int: Int32]()
		var positions = Int32(0)
		for reach in placesByCall.values.map(\.reach).sorted(by: { $0.isWider(than: $1) }) {
			firstPositionByCall[reach.declaration] = positions
			positions += Int32(reach.levelCount)
		}
		var steps = 0
		for index in bodies.indices {
			guard case let .level(key) = bodies[index].kind, groups.indices.contains(bodies[index].levelGroup) else { continue }
			let calls = groups[bodies[index].levelGroup].calls
			guard let places = placesByCall[calls.widest.declaration], let scopeEnum = places.enumsByKey[key] else { continue }
			bodies[index].scope = declarations.graph.nodes[calls.widest.declaration].scope
			if bodies[index].placeBuilder >= 0 {
				bodies[Int(bodies[index].placeBuilder)].scope = bodies[index].scope
			}
			bodies[index].namingType = calls.narrowest.calledType
			// Two calls can spell one type with and without `any`, which the facts read as equal. So the function's name and its
			// result follow these calls' spellings, not that of the call the body was bound from, which the roots' names decide.
			bodies[index].kind = .level(placesByCall[calls.narrowest.declaration]?.enumsByKey[key]?.key ?? key)
			let levelsHeldAtPlaces = bodies[index].levelsHeldAtPlaces
			let innermostHoleType = (levelsHeldAtPlaces.last ?? scopeEnum.key).holeType
			let builtByPlaces = bodies[index].placeBuilder >= 0
				? .simple(name: ReservedName.levelBuiltTypeName, generics: [])
				: places.builtTypeByHoleType[innermostHoleType] ?? innermostHoleType.builtType
			bodies[index].carrierType = ReservedName.levelType(ofEnum: scopeEnum.type, built: levelsHeldAtPlaces.reversed().reduce(builtByPlaces) { built, key in
				places.enumsByKey[key].map { ReservedName.levelType(ofEnum: $0.type, built: built) } ?? built
			})
			bodies[index].levelPosition = (firstPositionByCall[calls.widest.declaration] ?? 0) + (places.positionByLevel[key] ?? -1)
			for (member, enumCase) in scopeEnum.cases.enumerated() where member < bodies[index].members.count {
				let fields = enumCase.values?.fields ?? []
				(bodies[index].members[member].declarationsOfFields, bodies[index].members[member].fieldsAreParameters) = Self.declarationsAndParameters(
					of: fields,
					handedBy: key.seamType,
					above: places.filledPlaces(of: enumCase),
					labelsHandedByLoops: bodies[index].members[member].loopParameters.map(\.property.label),
					steps: &steps,
				)
			}
			for (member, loopParameters) in (calls.loopParametersByLevel[LibraryLevel(key: key, takesPlaceBuilder: bodies[index].placeBuilder >= 0, levelsHeldAtPlaces: levelsHeldAtPlaces)] ?? []).enumerated() where member < bodies[index].members.count {
				steps += loopParameters.count
				bodies[index].members[member].loopParameters = loopParameters
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
	}

	/// Where each of `handed`, the fields of a case with `places`, is declared (`TypeBody.Member.declarationsOfFields`), and
	/// whether it is a parameter of `library` at every place (`TypeBody.Member.fieldsAreParameters`). A function of a loop in the
	/// library's tree takes a label of `labelsHandedByLoops` from more than one declaration.
	///
	/// Each place makes its fields once (`SeamSignature.Hole.fieldsOfEveryWay`), for both answers. A lazy chain over them made
	/// them again at each step of its index: Swift 6.4 takes `Collection.map` where Swift 6.2 took the lazy one, as an operand
	/// of `+`.
	private static func declarationsAndParameters(
		of handed: [SeamSignature.Hole.Field],
		handedBy library: TypeDescription,
		above places: [SeamSignature.Hole],
		labelsHandedByLoops: [String],
		steps: inout Int,
	) -> (declarations: [[TypeBody.FieldDeclaration]], areParameters: [Bool]) {
		func isParameter(_ field: SeamSignature.Hole.Field) -> Bool {
			field.seamParameterOrigin?.seamType == library
		}
		var declarationsByLabel = [String: [TypeBody.FieldDeclaration]]()
		var seen = Set<TypeBody.FieldDeclaration>()
		var labelsDeclaredInTree = Set(labelsHandedByLoops)
		steps += handed.count
		for place in places {
			let fields = place.fieldsOfEveryWay
			steps += fields.count
			for field in fields {
				let declaration = TypeBody.FieldDeclaration(declaringType: field.declaringType, declarationLocation: field.declarationLocation)
				if seen.insert(declaration).inserted {
					declarationsByLabel[field.property.label, default: []].append(declaration)
				}
				if !isParameter(field) {
					labelsDeclaredInTree.insert(field.property.label)
				}
			}
		}
		return (
			handed.map { field in
				let first = TypeBody.FieldDeclaration(declaringType: field.declaringType, declarationLocation: field.declarationLocation)
				return [first] + (declarationsByLabel[field.property.label] ?? []).filter { $0 != first }
			},
			handed.map { isParameter($0) && !labelsDeclaredInTree.contains($0.property.label) },
		)
	}

	/// What the levels of `call`, made at `declaration`, read of it: its enums, and the fill of each case it fills.
	private mutating func places(of call: SeamCall, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		var fillsBySite = [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]()
		for child in declarations.children(of: declaration) {
			// What the module fills with nothing, the call holds, or hands on to the library's own caller.
			if let hole = child.filledHole, !declarations.graph.nodes[child.declaration].scope.isUnavailableDependency {
				fillsBySite[hole.site] = (child.declaration, hole)
			}
		}
		var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()
		for builder in call.calledBuilders.builders where builtTypeByHoleType[builder.enumKey.holeType] == nil {
			builtTypeByHoleType[builder.enumKey.holeType] = builder.parameterType.genericArgumentsOfThisAndEnclosingTypes.last ?? builder.enumKey.holeType.builtType
		}
		var positionByLevel = [SeamSignature.ScopeEnum.Key: Int32]()
		let builders = buildersInPlaceOrder(of: call.calledBuilders)
		let casesInPlaceOrder = casesInPlaceOrder(of: call.calledBuilders)
		var toVisit = Array(builders.map(\.enumKey).reversed())
		while let level = toVisit.popLast() {
			if positionByLevel[level] == nil {
				positionByLevel[level] = Int32(positionByLevel.count)
				let cases = call.calledBuilders.enumsByKey[level]?.cases ?? []
				toVisit += (casesInPlaceOrder[level] ?? Array(cases.indices)).flatMap { cases[$0].levelsHeld }.reversed()
			}
		}
		return CallPlaces(
			builders: builders,
			enumsByKey: call.calledBuilders.enumsByKey,
			fillsBySite: fillsBySite,
			filledHoleTypes: Set(fillsBySite.values.map(\.hole.holeType)).union(call.holeTypesLeftNil),
			holeTypesLeadingToOpenPlaces: Set(fillsBySite.values.filter { waysToPlaces?.leadsToPlace[$0.declaration] == true }.map(\.hole.holeType)),
			builtTypeByHoleType: builtTypeByHoleType,
			casesInPlaceOrder: casesInPlaceOrder,
			positionByLevel: positionByLevel,
			levelsFilledInSendableFunctions: Self.levelsFilledInSendableFunctions(among: call.calledBuilders.scopeEnums),
			reach: LibraryCallReach(levelCount: positionByLevel.count, calledType: declarations.graph.nodes[declaration].scope.instantiable.concreteInstantiable, declaration: declaration, position: positionsAsFirstReached[declaration]),
		)
	}

	/// The builders of a call, each hole type's where the library's tree first holds a place of it: by the path to that
	/// place, whose steps part at two properties of one type, in the order the type declares them. The signature lists the
	/// builders by label, which spells the hole type, so what follows the order of a call's items (which function takes the
	/// plain name, the order of the functions and of what each takes) would change with how the library's types are named.
	/// Builders of one hole type keep the signature's order: their labels differ by a suffix that names no type. One step for
	/// each hole type and each property on the way to its first place.
	private mutating func buildersInPlaceOrder(of calledBuilders: CalledBuilders) -> [SeamSignature.Builder] {
		guard calledBuilders.builders.count > 1 else { return calledBuilders.builders }
		var firstPathByHoleType = [SeamSignature.HoleType: [Int]]()
		var steps = 0
		for hole in calledBuilders.holes where firstPathByHoleType[hole.holeType] == nil {
			let path = pathAsDeclared(to: hole)
			steps += path.count
			firstPathByHoleType[hole.holeType] = path
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		// One chain of calls over the enumerated builders takes Swift 6.2 four seconds to check, near “the compiler is unable
		// to type-check this expression in reasonable time”.
		let builders = calledBuilders.builders
		let paths = builders.map { firstPathByHoleType[$0.enumKey.holeType] ?? [] }
		let positions = builders.indices.sorted { first, second in
			paths[first] == paths[second] ? first < second : paths[first].lexicographicallyPrecedes(paths[second])
		}
		return positions.map { builders[$0] }
	}

	/// The order of the cases of each enum with several cases of filled calls (`SeamSignature.ScopeEnum.Case.Kind.fill`). An
	/// enum lists its cases as the type it describes declares their properties, but those of one property, one for each
	/// builder of the call that is filled, by the builder's label, which spells the hole type. What follows the order a level
	/// calls its functions in (which place names a function that several reach, and which of two functions takes the plain
	/// name) would change with how the library's types are named. So each run of such cases is ordered by the path to the
	/// first place each leads to, as the builders are (`buildersInPlaceOrder(of:)`). The library's file lists each place on
	/// one route, which can lead through another call that fills the same builder with the same type, or reach that type with
	/// no call between: the case has that route's path. The work grows with the routes the file lists, and only where some
	/// enum has such cases.
	private mutating func casesInPlaceOrder(of calledBuilders: CalledBuilders) -> [SeamSignature.ScopeEnum.Key: [Int]] {
		var fillCases = [SeamSignature.ScopeEnum.Key: [Int]]()
		for scopeEnum in calledBuilders.scopeEnums {
			let positions = scopeEnum.cases.indices.filter { scopeEnum.cases[$0].isFillOfCall }
			if positions.count > 1 {
				fillCases[scopeEnum.key] = positions
			}
		}
		guard !fillCases.isEmpty else { return [:] }
		var steps = 0
		var positionByName = [SeamSignature.ScopeEnum.Key: [String: Int]]()
		// The first path through each level, and through a fill of each builder that leads to each level.
		var firstPathByLevel = [SeamSignature.ScopeEnum.Key: [Int]]()
		var firstPathByLevelByFilledBuilder = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key: [Int]]]()
		func first(_ path: [Int], _ known: [Int]?) -> [Int] {
			known.map { path.lexicographicallyPrecedes($0) ? path : $0 } ?? path
		}
		for hole in calledBuilders.holes {
			let path = pathAsDeclared(to: hole)
			steps += path.count
			var key: SeamSignature.ScopeEnum.Key? = SeamSignature.ScopeEnum.rootKey(of: hole)
			for step in hole.enumPlace?.route ?? [] {
				steps += 1
				guard let level = key, let cases = calledBuilders.enumsByKey[level]?.cases else { break }
				if positionByName[level] == nil {
					steps += cases.count
					positionByName[level] = Dictionary(cases.enumerated().map { ($1.name, $0) }, uniquingKeysWith: { first, _ in first })
				}
				guard let position = positionByName[level]?[step.caseName] else { break }
				key = SeamSignature.ScopeEnum.heldKey(of: cases[position])
				if let key {
					firstPathByLevel[key] = first(path, firstPathByLevel[key])
				}
				if case let .fill(filledBuilder, _, filledLevel, _, _) = cases[position].kind {
					firstPathByLevelByFilledBuilder[filledBuilder, default: [:]][filledLevel] = first(path, firstPathByLevelByFilledBuilder[filledBuilder]?[filledLevel])
				}
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		return fillCases.reduce(into: [:]) { order, entry in
			let cases = calledBuilders.enumsByKey[entry.key]?.cases ?? []
			var paths = [Int: [Int]]()
			for position in entry.value {
				if case let .fill(filledBuilder, _, filledLevel, _, _) = cases[position].kind {
					paths[position] = firstPathByLevelByFilledBuilder[filledBuilder]?[filledLevel] ?? firstPathByLevel[filledLevel]
				}
			}
			let sorted = entry.value.sorted { first, second in
				let (firstPath, secondPath) = (paths[first] ?? [], paths[second] ?? [])
				return firstPath == secondPath ? first < second : firstPath.lexicographicallyPrecedes(secondPath)
			}
			var positions = Array(cases.indices)
			for (position, sorted) in zip(entry.value, sorted) {
				positions[position] = sorted
			}
			order[entry.key] = positions
		}
	}

	/// The position of each of the module's declarations as a walk from its roots first reaches it, the roots in the order
	/// their files declare them, each declaration's children in the order it builds them, and the fills of a library's call by
	/// the nearest place each fills, equally near ones in the order the library's types declare them. The declarations
	/// themselves are numbered from the roots in the order of their names, and a signature lists its places by label. One
	/// step for each declaration, each edge and each property on the way to the nearest places, so the places a library passes
	/// up through many others cost one step each. A look at each place a called library's file lists is counted with the
	/// comparing of the levels it lists.
	private mutating func positionsAsFirstReached(in declarations: TypeFactsModuleDeclarations) -> [Int] {
		var positions = [Int](repeating: declarations.graph.nodes.count, count: declarations.graph.nodes.count)
		var reachedCount = 0
		var steps = 0
		var placesListed = 0
		var pending = declarations.roots.enumerated().sorted { first, second in
			let (location, otherLocation) = (declarations.graph.nodes[first.element].scope.instantiable.declarationLocation, declarations.graph.nodes[second.element].scope.instantiable.declarationLocation)
			return location == otherLocation ? first.offset < second.offset : Dependency.DeclarationLocation.precedesInSourceOrder(location, otherLocation)
		}.reversed().map(\.element)
		while let declaration = pending.popLast() {
			steps += 1
			guard positions[declaration] == declarations.graph.nodes.count else { continue }
			positions[declaration] = reachedCount
			reachedCount += 1
			let children = declarations.children(of: declaration)
			let places = children.enumerated().compactMap { offset, child in
				child.filledHole.map { (hole: $0, distance: $0.passedUpRoute.count + $0.declaredSitePath.count, offset: offset, declaration: child.declaration) }
			}
			let nearestDistances = places.reduce(into: [Int: Int]()) { $0[$1.declaration] = min($0[$1.declaration, default: $1.distance], $1.distance) }
			let fills = places.filter { nearestDistances[$0.declaration] == $0.distance }
				.map { (path: pathAsDeclared(to: $0.hole), offset: $0.offset, declaration: $0.declaration) }
				.sorted { first, second in
					if first.path.count != second.path.count {
						first.path.count < second.path.count
					} else if first.path != second.path {
						first.path.lexicographicallyPrecedes(second.path)
					} else {
						first.offset < second.offset
					}
				}
			steps += fills.reduce(children.count - places.count) { $0 + $1.path.count }
			placesListed += places.count
			pending += (children.filter { $0.filledHole == nil }.map(\.declaration) + fills.map(\.declaration)).reversed()
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		GenerationWork.record(placesListed, by: .comparingLibraryLevels)
		return positions
	}

	/// Where each type on the way to `hole` declares the next among its dependencies, from the library's type to the place.
	private mutating func pathAsDeclared(to hole: SeamSignature.Hole) -> [Int] {
		// Two libraries may each keep a type of one name on the way, and one deeper down a type of the called type's name, so
		// the types are matched in their order, the called type, which declares the first step and has one name in every
		// module, before them.
		var typesAhead = hole.typesToOwner[...]
		return (hole.passedUpRoute + hole.declaredSitePath).enumerated().map { offset, declared -> Int in
			guard let declaringType = declared.declaringType else { return 0 }
			guard offset > 0, let index = typesAhead.firstIndex(where: { $0.type == declaringType }) else {
				return positionAsDeclared(declared.property, by: SeamSignature.Hole.PathType(type: declaringType, moduleName: nil))
			}
			typesAhead = typesAhead[index...]
			return positionAsDeclared(declared.property, by: typesAhead[index])
		}
	}

	/// Where `type` declares `property` among its dependencies: a location says so only in the type's own module.
	private mutating func positionAsDeclared(_ property: Property, by type: SeamSignature.Hole.PathType) -> Int {
		if let positions = positionsByLabelAndType[type] {
			return positions[property.label] ?? positions.count
		} else {
			let positions = Dictionary((instantiables.declaration(of: type)?.dependencies ?? []).enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			positionsByLabelAndType[type] = positions
			return positions[property.label] ?? positions.count
		}
	}

	/// The types that `type`, which a library's file names without its module as one whose function encloses a place, may be: the
	/// called type and each type of that name among `typesOnTheWay`, those on a way to the place. Two libraries may each keep one, and the file doesn't say which it
	/// means, so a label it takes counts as one that each takes: a type in no loop takes none.
	private func typesNamed(_ type: TypeDescription, among typesOnTheWay: [SeamSignature.Hole.PathType], inCallOf calledType: TypeDescription) -> [TypeDescription] {
		(calledType == type ? [calledType] : []) + typesOnTheWay.filter { $0.type == type }.compactMap { instantiables.declaration(of: $0)?.concreteInstantiable }
	}

	/// The levels `enumCase` of `level` leads to, the outermost first, each as its function is called: the places of a level of
	/// a library the called library calls hold the level after it, or what the caller of `level` builds.
	///
	/// In a library's own tree (`isInLibrarysOwnTree`), where some fill beneath leads to an open place, the first level's
	/// function builds the levels after it itself (`LibraryLevel.levelsHeldAtPlaces`), unless one of them holds itself.
	private static func levelsHeld(by enumCase: SeamSignature.ScopeEnum.Case, of level: LibraryLevel, places: CallPlaces, isInLibrarysOwnTree: Bool) -> [LibraryLevel] {
		let held = enumCase.levelsHeld
		guard let first = held.first else {
			// The places of the level hold the first of the levels it is formed with.
			return level.levelsHeldAtPlaces.first.map { [LibraryLevel(key: $0, takesPlaceBuilder: false, levelsHeldAtPlaces: Array(level.levelsHeldAtPlaces.dropFirst()))] } ?? []
		}
		let levelsHeldAtPlaces = held.dropFirst() + level.levelsHeldAtPlaces
		if isInLibrarysOwnTree, !level.takesPlaceBuilder, let innermost = levelsHeldAtPlaces.last, Set([first] + levelsHeldAtPlaces).count == 1 + levelsHeldAtPlaces.count, places.holeTypesLeadingToOpenPlaces.contains(innermost.holeType) {
			return [LibraryLevel(key: first, takesPlaceBuilder: false, levelsHeldAtPlaces: Array(levelsHeldAtPlaces))]
		} else {
			return held.enumerated().map { LibraryLevel(key: $1, takesPlaceBuilder: level.takesPlaceBuilder || $0 < held.count - 1) }
		}
	}

	/// The levels among `scopeEnums` that are `Sendable`, and each whose cases hold one of those, directly or through others.
	private static func levelsFilledInSendableFunctions(among scopeEnums: [SeamSignature.ScopeEnum]) -> Set<SeamSignature.ScopeEnum.Key> {
		var holdersByLevel = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		for scopeEnum in scopeEnums {
			for enumCase in scopeEnum.cases {
				for level in enumCase.levelsHeld {
					holdersByLevel[level, default: []].append(scopeEnum.key)
				}
			}
		}
		var toVisit = scopeEnums.map(\.key).filter(\.isSendable)
		var levels = Set<SeamSignature.ScopeEnum.Key>()
		while let level = toVisit.popLast() {
			if levels.insert(level).inserted {
				toVisit += holdersByLevel[level] ?? []
			}
		}
		return levels
	}

	/// The item a level's function, or a call's, binds for a member or a builder of `level`'s: a builder of what the member
	/// builds, `@Sendable` where the level is, which no read of a type's finds (`settleReads()`).
	private static func memberProperty(label: String, forming level: SeamSignature.ScopeEnum.Key) -> Property {
		let built = level.holeType.builtType
		return Property(label: label, typeDescription: .simple(name: level.isSendable ? "SendableInstantiator" : "Instantiator", generics: [built]))
	}

	// MARK: What a body reads from above

	/// Answers each read and each row, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required once and takes a more explicit
	/// spelling as often as its value has one, and each time asks every call of its body once.
	private mutating func settleReads() {
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count)
		var changedRows = [(body: Int, row: Int32)]()
		// Rows of lazy wrappers, handed on once every row of a value is known (`besideInstance(_:ofBody:)`).
		var changedWrapperRows = [(body: Int, row: Int32)]()
		for index in bodies.indices {
			// A level's or a call's items are what its function hands a builder, which no read finds: a level's member hands
			// its fields instead (`lookUp(_:at:inLevel:)`).
			for (item, bound) in bodies[index].items.enumerated() where Self.bindsItems(bodies[index].kind) {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			bodies[index].ownNames = Set((bodies[index].items.map(\.property) + bodies[index].forwarded).map(\.label))
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				unsettled[Int(called.body)].callers.append((index, call))
				if case .libraryCall = bodies[index].kind {
					unsettled[Int(called.body)].isHandedToLibraryCall = true
				}
			}
		}
		var lookUps = 0
		func noteChange(ofRow row: Int32, in index: Int) {
			if values[Int(bodies[index].rows[Int(row)].value)].property.propertyType.isLazilyInstantiated {
				changedWrapperRows.append((index, row))
			} else {
				changedRows.append((index, row))
			}
		}
		func addRow(of value: Int32, isRequired: Bool, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index].rowByValue[value] = row
				bodies[index].rows.append(TypeBody.Row(value: value, spelling: spelling, isRequired: isRequired))
				noteChange(ofRow: row, in: index)
				return row
			}
			var changes = false
			if isRequired, !bodies[index].rows[Int(row)].isRequired {
				bodies[index].rows[Int(row)].isRequired = true
				changes = true
			}
			let held = bodies[index].rows[Int(row)].spelling
			if held != spelling, spellings[Int(spelling)].typeDescription.isMoreExplicitSpelling(than: spellings[Int(held)].typeDescription) {
				bodies[index].rows[Int(row)].spelling = spelling
				changes = true
			}
			if changes {
				noteChange(ofRow: row, in: index)
			}
			return row
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, spelledAs spelling: Int32, in index: Int, fromHeldLevel: Bool = false) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			if let level = values[Int(value)].level {
				if let builder = bodies[index].positionByBuilder[level.keys[0]], level.keys.count == 1, !level.isReturnedByClosure {
					return (.forwarded(builder), [.exists, .isNotSendableWrapper])
				} else {
					return (.row(addRow(of: value, isRequired: isRequired, spelledAs: spelling, in: index)), [])
				}
			}
			let (answer, form) = switch bodies[index].kind {
			case .type, .libraryCall, .placeBuilder:
				// What a level's function takes for what its places hold (`placeBuilder`) makes no call and no read.
				lookUp(values[Int(value)], at: spot, isRequired: isRequired, in: bodies[index], bindings: unsettled[index].bindingsByLabel)
			case .level:
				if !fromHeldLevel, Self.readsPlaceBeingBuilt(values[Int(value)], isRequired: isRequired, at: spot, inLevel: bodies[index]) {
					(TypeBody.Answer.nothing, ReadForm())
				} else {
					Self.lookUp(values[Int(value)], at: spot, inLevel: bodies[index])
				}
			}
			guard let answer else {
				return (.row(addRow(of: value, isRequired: isRequired, spelledAs: spelling, in: index)), [])
			}
			return (answer, form)
		}
		// The levels whose functions take a closure for what their places hold: the members that hand each label, and the levels
		// whose members call each.
		var handingMembersByLabel = [String: [(level: Int, member: Int)]]()
		var callersOfLevel = [Int: [Int]]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			for (member, handed) in bodies[index].members.enumerated() {
				for field in handed.fields {
					handingMembersByLabel[field.label, default: []].append((index, member))
				}
			}
			for call in bodies[index].calls where bodies[Int(call.body)].placeBuilder >= 0 {
				callersOfLevel[Int(call.body), default: []].append(index)
			}
		}
		var providersByValue = [Int32: Set<Int>]()
		/// The levels that hand their closure `value` on some way to their places: a member of the level's holds it, or a level
		/// one of its members calls hands it.
		func providers(of value: Int32) -> Set<Int> {
			if let providers = providersByValue[value] {
				return providers
			} else {
				let read = values[Int(value)]
				var toVisit = [Int]()
				for (level, member) in handingMembersByLabel[read.property.label] ?? [] {
					lookUps += 1
					if Self.lookUp(read, at: Int32(member), inLevel: bodies[level]).0 != nil {
						toVisit.append(level)
					}
				}
				var providers = Set<Int>()
				while let level = toVisit.popLast() {
					lookUps += 1
					if providers.insert(level).inserted {
						toVisit += callersOfLevel[level] ?? []
					}
				}
				providersByValue[value] = providers
				return providers
			}
		}
		/// The value `value`, which a fill's body hands a level, as the levels look it up: a lazy wrapper whose instance the
		/// body reads from above too is read beside it.
		func besideInstance(_ value: Int32, ofBody body: Int) -> Int32 {
			let wrapper = values[Int(value)]
			guard let instanceType = wrapper.property.typeDescription.lazilyInstantiatedInstanceType else { return value }
			let instance = Property(label: wrapper.property.label, typeDescription: instanceType).asUnwrappedProperty
			let readsInstance = [false, true].contains { acceptsOptional in
				indexByValue[TypeBody.ReadValue(property: instance, acceptsOptional: acceptsOptional)].map { unsettled[body].rowByValue[$0] != nil } ?? false
			}
			return readsInstance ? index(of: TypeBody.ReadValue(property: wrapper.property, acceptsOptional: wrapper.acceptsOptional, isBesideInstance: true)) : value
		}
		/// The value `value` where it leaves the levels of a library's call: what the caller declares gives it as any read's.
		func besideNoInstance(_ value: Int32) -> Int32 {
			let read = values[Int(value)]
			return read.isBesideInstance || read.passesWrappers ? index(of: TypeBody.ReadValue(property: read.property, acceptsOptional: read.acceptsOptional)) : value
		}
		/// The value `value` where a fill's body hands it a level at a place whose field of its label passes wrappers.
		func pastWrappers(_ value: Int32) -> Int32 {
			let read = values[Int(value)]
			return index(of: TypeBody.ReadValue(property: read.property, acceptsOptional: read.acceptsOptional, passesWrappers: true))
		}
		func set(_ answer: TypeBody.Answer, _ form: ReadForm, atRow row: Int32, ofCall call: Int, of index: Int) {
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		/// Answers the read `read` of the body `index`.
		func answer(read: Int, in index: Int) {
			let made = bodies[index].reads[read]
			let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, spelledAs: made.spelling, in: index)
			bodies[index].reads[read].answer = answer
			bodies[index].reads[read].form = form
		}
		/// Answers the use `use` of a level by the body `index`.
		func answer(levelUse use: Int, in index: Int) {
			let level = bodies[index].levelUses[use].level
			bodies[index].levelUses[use].answer = answer(level, at: bodies[index].levelUses[use].spot, isRequired: true, spelledAs: spelling(ofLevel: level), in: index).0
		}
		/// Whether some body hands on a function of a level that can't be `@Sendable`, for each level, by its index among the
		/// values, that a body hands on a function of.
		var functionOfLevelIsPlain = [Int32: Bool]()
		var waysByStart = [TypeBody.LevelWays.Start: TypeBody.LevelWays]()
		/// One entry for each level of a library's own root that a call hands on through fills, dropped when this function returns.
		var waysThroughFillsByLevel = [SeamSignature.ScopeEnum.Key: TypeBody.Library.WaysThroughFills]()
		/// How what the library is handed itself gives the level `level` to the property `label` at `spot`, or `nil` where every
		/// way there takes values.
		///
		/// Beneath a loop's first type, a way around the loop needs a level that only members further around it return. A
		/// `@Sendable` function can't capture the plain level that a loop's closing call hands on, so it captures what the
		/// library is handed itself, whose members of the `Sendable` family return the level (`onlyThroughSendable`). So does the
		/// closure of a `Sendable` builder that the library holds itself.
		///
		/// Everything else reads the plain family wherever that leads to what the level is read for, if by a level made of it:
		/// a caller can pass a plain builder and another `Sendable` one, and which of them code that isn't `@Sendable` gets may
		/// not follow the order of the library's properties.
		func useOfHandedLevel(_ level: TypeBody.Level, for label: String, at spot: Int32, onlyThroughSendable: Bool, in library: TypeBody.Library) -> TypeBody.LevelUse? {
			for isSendable in onlyThroughSendable || level.keys[0].isSendable ? [true] : [false, true] {
				let handedKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[0].holeType, isSendable: isSendable, describedType: nil)
				if let way = library.wayFromHandedLevel(handedKey, to: level.keys[0], for: label, sharing: &waysByStart), let last = way.last {
					return TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [handedKey]), of: library.type), member: last, way: way.dropLast(), spot: spot)
				}
				if !isSendable {
					let start = TypeBody.LevelWays.Start(key: handedKey, leadsThroughFills: false)
					if let madeLevel = library.level(level.keys[0], madeFrom: handedKey, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)]) {
						return TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [handedKey]), of: library.type), made: madeLevel, spot: spot)
					}
				}
			}
			return nil
		}
		/// Hands the row `row` of the body `body`, the level `level`, at the call `call` of the body `index`.
		///
		/// A type hands what the member of its own level for the call returns. A loop's closing call has no such member: the
		/// type hands on the level it is handed itself, the one the loop is entered with. A library's call hands on what its
		/// caller hands it, and a level of it holds, at a member, what the row is handed there.
		func answerLevel(_ level: TypeBody.Level, atRow row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let made = bodies[index].calls[call]
			let item = bodies[index].items[Int(made.spot)]
			var use: TypeBody.LevelUse?
			switch bodies[index].kind {
			case .type:
				var caller = bodies[index]
				// The caller alone holds its reads while it makes more, and hands them back: shared with the body, each call
				// copied the reads of every call before it.
				let firstRead = bodies[index].reads.count
				bodies[index].reads = []
				let isInSendableFunction = item.property.propertyType.isSendable || made.isInLoopWithSendableWay
				// The place's hole type is the innermost level's.
				use = levelUse(ofMemberFor: item.property.label, returning: TypeBody.Level(keys: level.keys), isInSendableFunction: isInSendableFunction, holeType: level.keys[level.keys.count - 1].holeType, at: made.spot, for: item.dependency, in: &caller)
				if use == nil {
					use = levelUse(ofSendableMemberFor: item.property.label, returning: level, holeType: level.keys[level.keys.count - 1].holeType, at: made.spot, in: caller)
				}
				swap(&bodies[index].reads, &caller.reads)
				if level.isReturnedByClosure, use?.member?.scopeEnum.key.isSendable == false {
					// A `@Sendable` closure can't capture the type's plain level, so the type hands on the closure it is handed.
					use = nil
					bodies[index].reads.removeSubrange(firstRead...)
				} else if use != nil {
					// A level that is made around the member's is made in the closure already.
					let isMadeAroundMember = use?.levelMadeAroundMember != nil
					use?.isMadeInClosure = level.isReturnedByClosure && !isMadeAroundMember
					for read in firstRead..<bodies[index].reads.count {
						answer(read: read, in: index)
					}
				} else if bodies[index].isRoot || item.property.propertyType.isSendable && !level.keys[0].isSendable, level.keys.count == 1,
				          let library = bodies[index].library.flatMap({ libraries[$0] }),
				          let read = useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: !bodies[index].isRoot || item.property.propertyType.isSendable || level.isReturnedByClosure, in: library)
				{
					use = read
					use?.isMadeInClosure = level.isReturnedByClosure
				} else if level.keys.count == 1, librariesMakingLevels.contains(level.keys[0].seamType), let library = bodies[index].library.flatMap({ libraries[$0] }) {
					let describedType = bodies[index].isRoot ? nil : bodies[index].scope.instantiable.concreteInstantiable
					// A `@Sendable` function, as a closure that returns a level is, captures the type's level only in its `Sendable` family.
					for isSendable in item.property.propertyType.isSendable || level.isReturnedByClosure ? [true] : [false, true] where use == nil {
						let ownKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[0].holeType, isSendable: isSendable, describedType: describedType)
						let start = TypeBody.LevelWays.Start(key: ownKey, leadsThroughFills: false)
						if let way = waysByStart[start, default: TypeBody.LevelWays(from: start)].way(to: level.keys[0], in: library) {
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library.type), member: way.last, way: way.dropLast(), spot: made.spot)
						} else {
							use = library.level(level.keys[0], madeFrom: ownKey, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)]).flatMap { madeLevel in
								// Where a way into the loop hands on a level that holds the value, that one is read, since a level made here
								// would give what fills its places the value of a round before.
								guard ownLevelsLacking.contains(level.keys[0]) || levelsLeftEmpty.contains(level.keys[0]) || !madeLevel.leavesOutValues else {
									levelsNotMade.insert(level.keys[0])
									return nil
								}
								return TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library.type), made: madeLevel, spot: made.spot)
							}
						}
					}
					use?.isMadeInClosure = level.isReturnedByClosure
				} else if bodies[index].isRoot || levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]) || levelsFormedInLoops.contains(level.keys[level.keys.count - 1]),
				          // A loop comes back to the type through a library that another type of the module fills, so that its own level goes
				          // to the library's places. Its members took the values of the round before: the signature lists those that the
				          // way round makes anew, and no fill that reads one is built (`SeamLoopsThroughFills`).
				          //
				          // Another type of the loop asks its callers for that level alone and forms the levels around it itself. It
				          // would else ask for one level more on each lap that doesn't pass the level's own type, and each order of the
				          // libraries on those laps would be a parameter of its own.
				          let library = bodies[index].library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: bodies[index].isRoot), !level.isReturnedByClosure, heldLevel.keys[0].isSendable || !item.property.propertyType.isSendable
				{
					use = TypeBody.LevelUse(level: self.index(ofLevel: heldLevel, of: library), levelMadeAround: level, spot: made.spot)
				} else if !bodies[index].isRoot, levelsFormedInLoops.contains(level.keys[level.keys.count - 1]), level.forwarded.isEmpty,
				          let library = bodies[index].library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: false), !heldLevel.keys[0].isSendable
				{
					// The same where a `@Sendable` function makes the level, which can't capture the plain level that its places hold: the
					// function calls a closure that returns that one.
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: heldLevel.keys, isReturnedByClosure: true), of: library), levelMadeAround: TypeBody.Level(keys: level.keys), spot: made.spot, isMadeInClosure: level.isReturnedByClosure, callsClosure: true)
				} else if bodies[index].isRoot, levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]), let typeOfLibrary = bodies[index].library, let library = libraries[typeOfLibrary] {
					// The first round of a loop reads a place of a library that the loop begins with, and the later ones the level that
					// this library's own hold.
					for isSendable in item.property.propertyType.isSendable || level.isReturnedByClosure ? [true] : [false, true] where use == nil {
						let ownKey = SeamSignature.ScopeEnum.Key(seamType: typeOfLibrary, holeType: level.keys[level.keys.count - 1].holeType, isSendable: isSendable, describedType: nil)
						let ways = waysThroughFillsByLevel[ownKey] ?? library.waysThroughFills(from: ownKey)
						waysThroughFillsByLevel[ownKey] = ways
						if let way = ways.way(to: level, in: library) {
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), way: way, spot: made.spot)
							use?.isMadeInClosure = level.isReturnedByClosure
						} else if level.keys.count > 1, let way = ways.way(to: TypeBody.Level(keys: [level.keys[level.keys.count - 1]]), in: library) {
							// No way leads through the called library's place itself, so its level is made around the one that a way leads to.
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), way: way, levelMadeAround: level, spot: made.spot)
						}
					}
				}
				if use == nil, bodies[index].isRoot, level.isReturnedByClosure, level.keys.count == 1, let library = bodies[index].library.flatMap({ libraries[$0] }) {
					// The library's own plain member returns the level too, which the closure can't capture.
					use = useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: true, in: library)
					if use == nil {
						// The way can lead through a place of a library that the type calls.
						let ownKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[0].holeType, isSendable: true, describedType: nil)
						let ways = waysThroughFillsByLevel[ownKey] ?? library.waysThroughFills(from: ownKey)
						waysThroughFillsByLevel[ownKey] = ways
						use = ways.way(to: level, in: library).map { way in
							TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library.type), way: way, spot: made.spot)
						}
					}
					use?.isMadeInClosure = true
				}
				if use == nil, !bodies[index].isRoot, item.property.propertyType.isSendable || level.isReturnedByClosure, levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]), let typeOfLibrary = bodies[index].library, let library = libraries[typeOfLibrary] {
					// The type is handed the `Sendable` level of a type that it builds itself, which a `@Sendable` function captures and
					// whose members lead around the loop to the level.
					for call in bodies[index].calls where use == nil {
						lookUps += 1
						guard case .type = bodies[Int(call.body)].kind else { continue }
						let builtKey = SeamSignature.ScopeEnum.Key(seamType: typeOfLibrary, holeType: level.keys[level.keys.count - 1].holeType, isSendable: true, describedType: bodies[Int(call.body)].scope.instantiable.concreteInstantiable)
						guard library.enumsByKey[builtKey] != nil else { continue }
						let ways = waysThroughFillsByLevel[builtKey] ?? library.waysThroughFills(from: builtKey)
						waysThroughFillsByLevel[builtKey] = ways
						if let way = ways.way(to: level, in: library) {
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builtKey]), of: typeOfLibrary), way: way, spot: made.spot)
							use?.isMadeInClosure = level.isReturnedByClosure
						} else if level.keys.count > 1, let way = ways.way(to: TypeBody.Level(keys: [level.keys[level.keys.count - 1]]), in: library) {
							use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builtKey]), of: typeOfLibrary), way: way, levelMadeAround: level, spot: made.spot)
						}
					}
				}
				if use == nil, !bodies[index].isRoot, let library = bodies[index].library, item.property.propertyType.isSendable, !level.isReturnedByClosure, level.forwarded.isEmpty, !level.keys[level.keys.count - 1].isSendable {
					// The type hands on the plain level it is handed, which its `@Sendable` function can't capture, so the function
					// calls a closure that returns the level.
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys, isReturnedByClosure: true), of: library), spot: made.spot, callsClosure: true)
				}
			case .libraryCall, .placeBuilder:
				break
			case let .level(key):
				guard let library = bodies[index].library, let scopeEnum = bodies[index].scope.seamCall?.calledBuilders.enumsByKey[key] else { break }
				// What fills the place may be a library that is filled itself: the place then holds that library's own level.
				let memberOfFillersLevel: TypeBody.LevelStep? = if case .libraryCall = bodies[body].kind, let place = bodies[index].members[Int(made.spot)].place {
					libraries[library]?.member(ofLevelOf: bodies[body].scope.instantiable.concreteInstantiable, returning: TypeBody.Level(keys: level.keys), at: place.property)
				} else {
					nil
				}
				let isReturnedByClosure = level.isReturnedByClosure
				var level = level
				if let memberOfFillersLevel {
					level = TypeBody.Level(keys: [memberOfFillersLevel.scopeEnum.key], forwarded: level.forwarded, valuesInForwardedStruct: level.valuesInForwardedStruct)
					// A `@Sendable` closure can't capture a plain level, so it calls one that returns the level.
					let callsClosure = isReturnedByClosure && !memberOfFillersLevel.scopeEnum.key.isSendable
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys, isReturnedByClosure: callsClosure), of: library), spot: made.spot, callsClosure: callsClosure)
				}
				defer {
					use?.memberOfFillersLevel = memberOfFillersLevel
					use?.isMadeInClosure = memberOfFillersLevel != nil && isReturnedByClosure
				}
				guard !isReturnedByClosure else { break }
				libraries[library]?.read(bodies[index].scope.seamCall?.calledBuilders.scopeEnums ?? [], ofCalledLibrary: key.seamType)
				let position = Int(made.spot)
				let kept: [SeamSignature.ScopeEnum.Key]? = if level.keys[level.keys.count - 1].isSendable {
					// Beneath a `@Sendable` function no place reads what the levels around it hand, so the case holds the level alone.
					[]
				} else if bodies[body].formsLevel {
					made.within.isEmpty && bodies[body].placeBuilder < 0 ? bodies[index].levelsHeldAtPlaces + level.keys.dropFirst(1 + bodies[body].levelsHeldAtPlaces.count) : nil
				} else {
					bodies[index].members[position].place?.property.propertyType.isSendable == true ? [] : level.keys
				}
				guard var held = kept else { break }
				if held.contains(key), !key.isSendable {
					// A fill that calls its library again would ask for one level more in each round, so no level holds itself. The
					// place's closure captures the level that the function is handed, which holds what the next round needs of it.
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys), of: library), spot: made.spot)
					break
				}
				// A level of the `Sendable` family holds a plain one only where the library hands on such a level, and none holds
				// itself. Elsewhere the function reads what it needs of a plain level from a closure.
				let levelsHeldInSendable = unsettled[index].isHandedToLibraryCall ? libraries[library]?.levelsReturned : libraries[library]?.levelsHolding
				if held.contains(key) || key.isSendable && !held.isEmpty && levelsHeldInSendable?.contains([key] + held) != true {
					held = []
				}
				if !held.isEmpty {
					use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [key] + held), of: library), member: (scopeEnum, position), spot: made.spot)
				} else if !level.keys[level.keys.count - 1].isSendable {
					let returned = TypeBody.Level(keys: level.keys, isReturnedByClosure: true)
					use = TypeBody.LevelUse(level: self.index(ofLevel: returned, of: library), spot: made.spot, callsClosure: true)
					if bodies[body].formsLevel, level.keys[level.keys.count - 1].describedType != nil {
						levelsHeldBySendableLevels.insert(returned)
					}
				}
			}
			if var use {
				use.isFunctionOfStruct = level.valuesInForwardedStruct > 0
				use.valuesOfFunction = use.isFunctionOfStruct ? level.valuesInForwardedStruct : level.forwarded.count
				if use.valuesOfFunction > 0 {
					let value = bodies[body].rows[Int(row)].value
					functionOfLevelIsPlain[value] = functionOfLevelIsPlain[value] == true || capturesMoreThanSendableLevel(use)
				}
				bodies[index].levelUses.append(use)
				answer(levelUse: bodies[index].levelUses.count - 1, in: index)
				set(.level(Int32(bodies[index].levelUses.count - 1)), [.exists, .isNotSendableWrapper], atRow: row, ofCall: call, of: index)
			} else {
				let value = bodies[body].rows[Int(row)].value
				let (answer, form) = answer(value, at: made.spot, isRequired: true, spelledAs: spelling(ofLevel: value), in: index)
				set(answer, form, atRow: row, ofCall: call, of: index)
			}
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let isHeldLevel = bodies[body].formsLevel
			if let level = values[Int(called.value)].level {
				answerLevel(level, atRow: row, ofBody: body, atCall: call, of: index)
			} else {
				let value = if !bodies[index].formsLevel {
					besideNoInstance(called.value)
				} else if isHeldLevel {
					called.value
				} else if Self.readPassesWrappers(of: values[Int(called.value)].property.label, at: bodies[index].calls[call].spot, inLevel: bodies[index]) {
					pastWrappers(called.value)
				} else {
					besideInstance(called.value, ofBody: body)
				}
				// The nearest level around the call that hands the value on some of its ways to its places: on its other ways the
				// level's function reads the value from above itself.
				let handing = bodies[index].calls[call].within.last { providers(of: value).contains(Int(bodies[index].calls[Int($0)].body)) }
				let (answer, form) = if let handing {
					(TypeBody.Answer.handed(call: handing, row: addRow(of: value, isRequired: called.isRequired, spelledAs: called.spelling, in: Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder))), ReadForm())
				} else {
					answer(value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, spelledAs: called.spelling, in: index, fromHeldLevel: isHeldLevel)
				}
				set(answer, form, atRow: row, ofCall: call, of: index)
			}
		}
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				answer(read: read, in: index)
			}
			for use in bodies[index].levelUses.indices {
				answer(levelUse: use, in: index)
			}
		}
		// Where the types of a loop call library types that lead back to it, each order of those library types makes a level of
		// its own, asked for one around the other. Once a library's own root lacks a level, the bodies are made again, and all
		// that is kept of these is the innermost level of each that a root lacks. So of the levels that no look-up on the way to a
		// root tells apart (`LevelAskedForInVain`), a body then hands on only the first: a root can lack the others only
		// where it lacks that one, which names the same innermost level. Until a root lacks one the others wait.
		//
		// Where no root lacks one, a level that waits still shows that its innermost level is asked for in more than one order of
		// the library types around it. The bodies are then made again with the loop's types forming those levels, which counts only
		// if no root lacks a level then. Only if no type can form them are the waiting levels handed on, since the bodies stay
		// as they are then. So no lack of a level goes unnoticed. Which innermost levels wait doesn't depend on the order of the
		// rows: a level hands on only levels around the same innermost one, and until a first one waits, all are handed on.
		var rowsByLevelAskedFor = [LevelAskedForInVain: Int32]()
		var rowsWaiting = [(body: Int, row: Int32)]()
		var isMadeInVain = false
		let levelsPublished = isMadeAgainWhereRootLacksLevel ? levelsPublishedByLibraries() : []
		func handOn(row: Int32, ofBody body: Int) {
			for (caller, call) in unsettled[body].callers {
				hand(row: row, ofBody: body, atCall: call, of: caller)
			}
		}
		while true {
			if let (body, row) = changedRows.popLast() ?? changedWrapperRows.popLast() {
				if isMadeAgainWhereRootLacksLevel, let level = values[Int(bodies[body].rows[Int(row)].value)].level {
					isMadeInVain = isMadeInVain || bodies[body].isRoot
					let levelAskedFor = LevelAskedForInVain(level, by: bodies[body], at: body, levelsPublished: levelsPublished)
					guard rowsByLevelAskedFor[levelAskedFor, default: row] == row else {
						rowsWaiting.append((body, row))
						if let library = bodies[body].library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: false) {
							levelsAskedForInManyOrders.insert(heldLevel.keys[0])
						}
						continue
					}
					rowsByLevelAskedFor[levelAskedFor] = row
				}
				handOn(row: row, ofBody: body)
			} else if !isMadeInVain, levelsAskedForInManyOrders.isEmpty, let (body, row) = rowsWaiting.popLast() {
				handOn(row: row, ofBody: body)
			} else {
				break
			}
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
		// Spelled once every function handed on is known. An actor's initializer takes only a level that is `Sendable`, or that
		// nothing else holds, and a level that captures a function is `Sendable` only if the function is.
		for (value, isPlain) in functionOfLevelIsPlain where !isPlain {
			spellFunctionOfLevelSendable(value)
		}
	}

	/// The levels of a library's tree that a member of an enum returns, or that a level is formed of
	/// (`TypeBody.Library.levelsHolding`), each with every level that ends the same way further in.
	private func levelsPublishedByLibraries() -> Set<[SeamSignature.ScopeEnum.Key]> {
		var levelsPublished = Set<[SeamSignature.ScopeEnum.Key]>()
		for library in libraries.values {
			for level in library.levelsHolding {
				for start in level.indices {
					levelsPublished.insert(Array(level[start...]))
				}
			}
		}
		return levelsPublished
	}

	/// What the look-ups of a level (`settleReads()`) tell of one that a body asks its callers for: two levels that are equal here
	/// are answered alike on every way to a root, or reach it with the same innermost level.
	///
	/// A look-up finds a level by its last keys, as far as a library publishes them, and by whether more stand around those. A
	/// level's function takes off the keys that it put around a level itself, so as many of those as it has count too.
	private struct LevelAskedForInVain: Hashable {
		init(_ level: TypeBody.Level, by body: TypeBody, at index: Int, levelsPublished: Set<[SeamSignature.ScopeEnum.Key]>) {
			self.index = index
			var start = level.keys.count - 1
			while start > 0, levelsPublished.contains(Array(level.keys[(start - 1)...])) {
				start -= 1
			}
			innermostKeys = level.keys[start...]
			keysAround = min(start, 2 + body.levelsHeldAtPlaces.count)
			isReturnedByClosure = level.isReturnedByClosure
			forwarded = level.forwarded
			valuesInForwardedStruct = level.valuesInForwardedStruct
		}

		let index: Int
		let innermostKeys: ArraySlice<SeamSignature.ScopeEnum.Key>
		let keysAround: Int
		let isReturnedByClosure: Bool
		let forwarded: [TypeDescription]
		let valuesInForwardedStruct: Int
	}

	/// Whether the function of a level that a body hands on by `use` captures more than a level that is `Sendable`: a level that
	/// isn't, or what the library that fills the use's place is forwarded, which doesn't have to be.
	private func capturesMoreThanSendableLevel(_ use: TypeBody.LevelUse) -> Bool {
		if let filler = use.memberOfFillersLevel, let fields = filler.scopeEnum.cases[filler.position].values?.fields, fields.count > use.valuesOfFunction {
			true
		} else {
			values[Int(use.level)].holdsPlainLevel
		}
	}

	/// Spells the function of the level of the index `index` among the values `@Sendable`, where nothing did.
	private mutating func spellFunctionOfLevelSendable(_ index: Int32) {
		guard let level = values[Int(index)].level, !level.isReturnedByClosure, !level.isFunctionOfForwardedSendable else { return }
		let value = TypeBody.ReadValue(level: level, type: .attributed(values[Int(index)].property.typeDescription, specifiers: [], attributes: ["Sendable"]))
		values[Int(index)] = value
		if let spelling = indexBySpelling[Spelling(value: index, type: "")] {
			spellings[Int(spelling)] = value.property
		}
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, isRequired: Bool, in body: TypeBody, bindings: [String: [Binding]]) -> (TypeBody.Answer?, ReadForm) {
		for binding in bindings[value.property.label] ?? [] {
			switch binding {
			case let .item(index):
				let item = body.items[Int(index)]
				// A rename that keeps its label reads the declaration above it, never itself.
				if index == spot, case .alias = item.kind {
					continue
				}
				guard let form = Self.form(of: value, givenBy: item.property) else { continue }
				if spot < body.items.count, item.loop >= 0, body.items[Int(spot)].loop == item.loop {
					return (.made(index), form)
				} else if index < spot {
					return (.item(index), form)
				} else {
					// The nearest declaration hides every one further out, also while it is still to be bound.
					return (isRequired ? .notBoundYet : .nothing, [])
				}
			case let .forwarded(position):
				let property = body.forwarded[Int(position)]
				guard let form = (body.labelsOfMemos.contains(property.label) ? Self.form(of: value, givenByInstanceOf: property) : nil) ?? Self.form(of: value, givenBy: property) else { continue }
				return (.forwarded(position), form)
			}
		}
		return (nil, [])
	}

	/// Whether a read of a body of `kind` finds the body's items.
	private static func bindsItems(_ kind: TypeBody.Kind) -> Bool {
		switch kind {
		case .type: true
		case .libraryCall, .level, .placeBuilder: false
		}
	}

	/// What `value`, read at the member `spot` of a level's body, finds there: the last of the member's fields that gives it,
	/// as the nearest declaration of a label hides those before it, or `nil`, where the read goes on to the level's caller.
	private static func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, inLevel body: TypeBody) -> (TypeBody.Answer?, ReadForm) {
		guard body.members.indices.contains(Int(spot)) else { return (nil, []) }
		let member = body.members[Int(spot)]
		for field in member.fields.indices.reversed() where member.fields[field].label == value.property.label {
			let form = switch member.handedWrappers[field] {
			case .ofCallersValue:
				// The read finds the declaration the call took the value from.
				nil as ReadForm?
			case .ofLibrarysValue where value.passesWrappers:
				nil as ReadForm?
			case .ofLibrarysValue:
				Self.form(of: value, givenByInstanceOf: member.fields[field]) ?? (value.isBesideInstance ? Self.form(of: value, givenBy: member.fields[field]) : nil)
			case nil:
				Self.form(of: value, givenBy: member.fields[field])
			}
			if let form {
				return (.field(member: spot, field: Int32(field)), form)
			}
		}
		return (nil, [])
	}

	/// Whether a fill that reads the label of `field`, which a place in `level` holds, reads the declaration itself, not the
	/// wrapper another library makes around its value further out: where the place is the called library's own and holds
	/// what that library's caller hands it, and where a library declares the value as a `LazilyInstantiated`, so that a
	/// `@Sendable` function which would capture that declaration is refused.
	private static func passesWrappers(_ field: SeamSignature.Hole.Field, ofPlaceIn level: SeamSignature.ScopeEnum.Key, inCallOf calledType: TypeDescription) -> Bool {
		if let origin = field.seamParameterOrigin {
			level.seamType == calledType && origin.seamType == calledType
		} else {
			field.property.propertyType.isLazilyInstantiated && field.property.propertyType.isNonSendableWrapper
		}
	}

	/// Whether a fill's read of `label` passes the wrappers of the levels around `spot`, a member of a level's body
	/// (`TypeBody.ReadValue.passesWrappers`).
	private static func readPassesWrappers(of label: String, at spot: Int32, inLevel body: TypeBody) -> Bool {
		body.members.indices.contains(Int(spot)) && body.members[Int(spot)].labelsPassingWrappers.contains(label)
	}

	/// Whether `value`, read at the member `spot` of a level's body, is a read only if available of the place the member fills,
	/// which finds nothing. The place's type declares the place nearer to the fill than any other declaration of its label,
	/// and builds it for as long as anything beneath the fill reads it, also what a builder there opens later. So it is asked
	/// whether it gives the value as every other declaration is (`form(of:givenBy:)`), whatever its type declares first. A
	/// place that is a builder is there for what it builds.
	private static func readsPlaceBeingBuilt(_ value: TypeBody.ReadValue, isRequired: Bool, at spot: Int32, inLevel body: TypeBody) -> Bool {
		guard !isRequired, body.members.indices.contains(Int(spot)), let place = body.members[Int(spot)].place,
		      place.property.label == value.property.label, !ScopeGenerator.isBuilder(place.property), !place.fields.contains(where: { $0.property.label == value.property.label })
		else { return false }
		return form(of: value, givenBy: place.property) != nil
	}

	/// The form `declared` gives `value` in, or `nil` where it does not give it.
	static func form(of value: TypeBody.ReadValue, givenBy declared: Property) -> ReadForm? {
		let type = declared.typeDescription
		if type == value.property.typeDescription {
			return declared.propertyType.isSendable ? [.exists] : [.exists, .isNotSendableWrapper]
		} else if value.acceptsOptional, type.isOptional, declared.asUnwrappedProperty.typeDescription == value.property.typeDescription {
			return [.exists, .mayBeNil, .isNotSendableWrapper]
		} else {
			// A wrapper that may be `nil`, or whose instance may be, is received only as the wrapper.
			guard type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
			return declared.propertyType.isSendable ? [.exists, .isLazy] : [.exists, .isLazy, .isDeclaredLazy, .isNotSendableWrapper]
		}
	}

	/// The form the instance of `wrapper`, a lazy wrapper a library makes around a value it is handed, gives `value` in, or
	/// `nil` where it does not give it. No type declares the wrapper, so a read of the wrapper itself finds one declared
	/// further out, and no declaration can be made `Sendable` to fix a capture of it.
	private static func form(of value: TypeBody.ReadValue, givenByInstanceOf wrapper: Property) -> ReadForm? {
		guard let instanceType = wrapper.typeDescription.lazilyInstantiatedInstanceType,
		      let form = form(of: value, givenBy: Property(label: wrapper.label, typeDescription: instanceType))
		else { return nil }
		return form.subtracting(.isNotSendableWrapper).union(wrapper.propertyType.isSendable ? [.isLazy] : [.isLazy, .isNotSendableWrapper])
	}

	/// Lists, for each row of the body, the calls that hand it on, in build order, and the reads it answers.
	private mutating func listUsesOfRows(ofBody index: Int) {
		let body = bodies[index]
		var usesByRow = [[TypeBody.RowUse]](repeating: [], count: body.rows.count)
		for (call, called) in body.calls.enumerated() {
			for row in bodies[Int(called.body)].rowsInParameterOrder {
				if case let .row(above) = called.answers[Int(row)] {
					usesByRow[Int(above)].append(TypeBody.RowUse(call: Int32(call), row: row))
				}
			}
		}
		var uses = [TypeBody.RowUse]()
		var starts = [Int32(0)]
		for rowUses in usesByRow {
			uses += rowUses
			starts.append(Int32(uses.count))
		}
		bodies[index].rowUses = uses
		bodies[index].rowUseStarts = starts
		var readsByRow = [[Int32]](repeating: [], count: body.rows.count)
		for (read, made) in body.reads.enumerated() {
			if case let .row(row) = made.answer {
				readsByRow[Int(row)].append(Int32(read))
			} else if case let .forwarded(position) = made.answer {
				bodies[index].forwardedPositionsRead.insert(Int(position))
			}
		}
		bodies[index].rowReads = readsByRow.flatMap(\.self)
		bodies[index].rowReadStarts = readsByRow.reduce(into: [Int32(0)]) { starts, reads in
			starts.append(starts[starts.count - 1] + Int32(reads.count))
		}
	}

	/// Finds the bodies whose functions call the initializer of an `actor`.
	private mutating func findFunctionsConstructingActors() {
		for (index, body) in bodies.enumerated() where !body.formsLevel {
			bodies[index].handsValuesToActor = body.scope.instantiable.declarationType == .actorType
				|| body.calls.contains { $0.isInPlace && bodies[Int($0.body)].scope.instantiable.declarationType == .actorType }
		}
	}

	/// Spells each row as explicitly as the declarations that answer it, in every call of its body and of the bodies that
	/// hand it the value: a rename that erases its value reads the value as `ofType:` names it, and `Service.self` has no
	/// `any` where the declaration, `any Service`, has one. The most explicit spelling is one of those the types write, so no
	/// order of the bodies decides it.
	///
	/// The work grows with what the calls hand, and with the uses of a row for each more explicit spelling the row takes.
	private mutating func spellRowsAsDeclared() {
		var respelled = [(body: Int, row: Int32)]()
		func spell(_ row: Int32, ofBody body: Int, as declared: Property) {
			let held = bodies[body].rows[Int(row)]
			let heldType = spellings[Int(held.spelling)].typeDescription
			let property = values[Int(held.value)].property
			// Nearly every declaration spells the type as its readers do, which costs less to see than an order of the two.
			guard let type = Self.type(property.typeDescription, asSpelledBy: declared), type.asSource != heldType.asSource, type.isMoreExplicitSpelling(than: heldType) else { return }
			bodies[body].rows[Int(row)].spelling = index(ofSpelling: Property(label: property.label, typeDescription: type), of: held.value)
			respelled.append((body, row))
		}
		for index in bodies.indices {
			for call in bodies[index].calls {
				for (row, answer) in call.answers.enumerated() {
					guard let declared = declaration(answering: answer, in: bodies[index]) else { continue }
					spell(Int32(row), ofBody: Int(call.body), as: declared)
				}
			}
		}
		var steps = 0
		while let (body, row) = respelled.popLast() {
			let spelled = spellings[Int(bodies[body].rows[Int(row)].spelling)]
			let handedTo = bodies[body].uses(ofRow: Int(row)).map { (body: Int(bodies[body].calls[Int($0.call)].body), row: $0.row) }
				+ (bodies[body].handedUses.isEmpty ? [] : bodies[body].handedUses[Int(row)].map { (body: Int(bodies[Int($0.body)].calls[Int($0.call)].body), row: $0.row) })
			steps += handedTo.count
			for (called, calledRow) in handedTo {
				spell(calledRow, ofBody: called, as: spelled)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// The property `body` binds, is forwarded or is handed that `answer` finds, or `nil` where `body` binds none.
	private func declaration(answering answer: TypeBody.Answer, in body: TypeBody) -> Property? {
		switch answer {
		case let .item(item), let .made(item): body.items[Int(item)].property
		case let .forwarded(position): body.forwarded[Int(position)]
		case let .field(member, field): body.members[Int(member)].fields[Int(field)]
		case .row, .handed, .level, .nothing, .notBoundYet: nil
		}
	}

	/// `type`, which a read of `body` names, as what `answer` finds spells it, where that is more explicit: `Service?` where
	/// `ofType:` names `Service?.self`, and `(any Service)?` where the value it finds is an `any Service`.
	func type(_ type: TypeDescription, asSpelledByWhatAnswers answer: TypeBody.Answer, in body: TypeBody) -> TypeDescription {
		let found = if case let .row(row) = answer {
			spellings[Int(body.rows[Int(row)].spelling)]
		} else {
			declaration(answering: answer, in: body)
		}
		guard let found, let spelled = Self.type(type.unwrapped, asSpelledBy: found), spelled.isMoreExplicitSpelling(than: type.unwrapped) else { return type }
		return type.isOptional ? .optional(spelled) : spelled
	}

	/// `type`, which is not optional, as `declared`, which gives a value of it, spells it: its own type or its instance's,
	/// unwrapped.
	private static func type(_ type: TypeDescription, asSpelledBy declared: Property) -> TypeDescription? {
		[declared.typeDescription.unwrapped, declared.typeDescription.lazilyInstantiatedInstanceType?.unwrapped]
			.compactMap(\.self)
			.first { $0 == type }
	}

	/// Lists, for each closure a level's function takes, the calls that read what it is handed.
	private mutating func listUsesOfHandedValues() {
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			let placeBuilder = Int(bodies[index].placeBuilder)
			bodies[placeBuilder].handedUses = [[TypeBody.HandedUse]](repeating: [], count: bodies[placeBuilder].rows.count)
		}
		for index in bodies.indices {
			for (position, call) in bodies[index].calls.enumerated() where !call.within.isEmpty {
				for (calledRow, answer) in call.answers.enumerated() {
					if case let .handed(handing, row) = answer {
						let placeBuilder = Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder)
						bodies[placeBuilder].handedUses[Int(row)].append(TypeBody.HandedUse(body: Int32(index), call: Int32(position), row: Int32(calledRow)))
					}
				}
			}
		}
	}

	/// Orders what each level's function hands its closure as the library declares it: by the first of the library's levels,
	/// as a walk from its builders in their order meets them (`CallPlaces.positionByLevel`), then of the level's cases, then
	/// of the case's values, that binds what is handed. An instance comes before its wrapper, and a value some read requires
	/// before one read only if available. No label decides it, and neither does what calls the level.
	private mutating func orderRowsOfPlaceBuilders() {
		var bindings = [(level: Int32, member: Int32, field: Int32, form: Int, body: Int, row: Int32)]()
		var usesOfRows = [Int: [[(body: Int, row: Int32)]]]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			var uses = [[(body: Int, row: Int32)]](repeating: [], count: bodies[index].rows.count)
			// A level hands a value to its closure itself, or to a level that reads it from above and hands it to its own.
			for call in bodies[index].calls where handsPlaces(call.body) {
				for (row, answer) in call.answers.enumerated() {
					if case let .field(member, field) = answer {
						let value = values[Int(bodies[Int(call.body)].rows[row].value)]
						let form = (value.property.propertyType.isLazilyInstantiated ? 4 : 0) + (value.acceptsOptional ? 2 : 0) + (value.isBesideInstance ? 1 : 0) + (value.passesWrappers ? 8 : 0)
						bindings.append((bodies[index].levelPosition, member, field, form, Int(call.body), Int32(row)))
					} else if case let .row(above) = answer {
						uses[Int(above)].append((Int(call.body), Int32(row)))
					}
				}
			}
			usesOfRows[index] = uses
		}
		bindings.sort { ($0.level, $0.member, $0.field, $0.form) < ($1.level, $1.member, $1.field, $1.form) }
		var ordered = Set<[Int]>()
		var steps = 0
		for binding in bindings {
			// The closures of the levels around the one that binds the value are handed it by theirs.
			var toOrder = [(body: binding.body, row: binding.row)]
			while let (body, row) = toOrder.popLast() {
				steps += 1
				guard ordered.insert([body, Int(row)]).inserted else { continue }
				if let uses = usesOfRows[body] {
					// The level's own rows are ordered with every other function's (`orderRows()`).
					toOrder += uses[Int(row)]
				} else {
					bodies[body].rowsInParameterOrder.append(row)
					for use in bodies[body].handedUses[Int(row)] {
						let called = bodies[Int(use.body)].calls[Int(use.call)].body
						if handsPlaces(called) {
							toOrder.append((Int(called), use.row))
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Whether the body `index` is the closure a level's function takes for what its places hold, or a level that takes one.
	private func handsPlaces(_ index: Int32) -> Bool {
		switch bodies[Int(index)].kind {
		case .placeBuilder: true
		case .type, .libraryCall, .level: bodies[Int(index)].placeBuilder >= 0
		}
	}

	/// Whether the type of `body` builds itself again, directly or through others. A loop with a `Sendable` builder calls back
	/// only `@Sendable` functions, so the type’s `@Sendable` body is in it and its plain one is not.
	func isInLoop(typeOf body: TypeBody) -> Bool {
		let sendableKey: Key = switch body.kind {
		case .type, .libraryCall, .placeBuilder:
			.type(ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false, library: body.library)
		case let .level(key):
			.level(LibraryLevel(key: key, takesPlaceBuilder: body.placeBuilder >= 0, levelsHeldAtPlaces: body.levelsHeldAtPlaces), group: body.levelGroup, isSendable: true, library: body.library)
		}
		return body.isInLoopOfCalls || indexByKey[sendableKey].map { bodies[Int($0)].isInLoopOfCalls } ?? false
	}

	/// Orders the rows of each body as its function takes them, by one rule for every function: what the type itself
	/// receives, in the order it declares it, then what each type it builds takes, in that type's order, then what only a
	/// call that stays in the body's own loop of calls reads (`orderRows(ofLoop:)`). Only declarations decide it: the order
	/// a type declares its properties in. No label does, and neither does where a type stands in the source, the root that
	/// reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies and what each call hands, and sorts them.
	private mutating func orderRows() {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { Set($0.calls.map { Int($0.body) }) })
		var membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (index, loop) in loops.enumerated() {
			membersByLoop[loop].append(index)
			bodies[index].loopOfCalls = Int32(membersByLoop[loop][0])
		}
		// A loop's number is lower than that of every other that calls into it.
		var steps = 0
		for members in membersByLoop where !members.isEmpty {
			let isLoop = members.count > 1 || bodies[members[0]].calls.contains { Int($0.body) == members[0] }
			for index in members {
				bodies[index].isInLoopOfCalls = isLoop
			}
			steps += orderRows(ofLoop: members)
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Orders the rows of bodies that call one another, or of the one body that is in no loop, and returns the work done.
	///
	/// A member takes what the members it calls read after what it reads outside the loop itself, by how many calls away the
	/// nearest reader is: first what a member it calls directly reads outside the loop, then what is one call further, and so
	/// on. Of rows equally far, the one an earlier declared call hands on comes first, and what one call hands on keeps the
	/// order the called function takes it in. No type has two bodies in a loop: what a `@Sendable` body calls is `@Sendable`
	/// too, so no call leads back to the plain one.
	///
	/// Each step goes one call up from the rows the last one ordered, so each row a call of the loop hands on is met once.
	private mutating func orderRows(ofLoop members: [Int]) -> Int {
		var steps = 0
		// What a level's function hands its closure is ordered already (`orderRowsOfPlaceBuilders()`). Its body makes no call, so
		// it is always the only member of its loop.
		let isOrderedAlready = members.contains { member in
			if case .placeBuilder = bodies[member].kind {
				true
			} else {
				false
			}
		}
		guard !isOrderedAlready else { return steps }
		var memberByBody = [Int: Int]()
		for (member, index) in members.enumerated() {
			memberByBody[index] = member
			bodies[index].rowsInParameterOrder = rowsReadOutsideItsLoop(by: index, steps: &steps)
		}
		guard members.contains(where: { bodies[$0].rowsInParameterOrder.count < bodies[$0].rows.count }) else { return steps }
		// The calls of the loop that call each member: the calling member, the call, and its place as its type declares it.
		var callersByMember = [[(member: Int, call: Int, place: Int)]](repeating: [], count: members.count)
		for (member, index) in members.enumerated() {
			for (place, call) in callsAsDeclared(of: index).enumerated() {
				if let called = memberByBody[Int(bodies[index].calls[call].body)] {
					callersByMember[called].append((member, call, place))
				}
			}
		}
		// How many rows of each member are ordered, and which of its rows are.
		var orderedCounts = [Int](repeating: 0, count: members.count)
		var isOrdered = members.map { index in
			var isOrdered = [Bool](repeating: false, count: bodies[index].rows.count)
			for row in bodies[index].rowsInParameterOrder {
				isOrdered[Int(row)] = true
			}
			return isOrdered
		}
		var changed = Array(members.indices)
		while !changed.isEmpty {
			var handedOn = [Int: [(row: Int32, place: Int, position: Int)]]()
			for called in changed {
				let rows = bodies[members[called]].rowsInParameterOrder
				for caller in callersByMember[called] {
					let answers = bodies[members[caller.member]].calls[caller.call].answers
					for position in orderedCounts[called]..<rows.count {
						steps += 1
						if case let .row(row) = bodies[members[caller.member]].handedOn(answers[Int(rows[position])]), !isOrdered[caller.member][Int(row)] {
							handedOn[caller.member, default: []].append((row, caller.place, position))
						}
					}
				}
				orderedCounts[called] = rows.count
			}
			changed = handedOn.keys.sorted()
			for member in changed {
				for handed in handedOn[member, default: []].sorted(by: { ($0.place, $0.position) < ($1.place, $1.position) }) where !isOrdered[member][Int(handed.row)] {
					isOrdered[member][Int(handed.row)] = true
					bodies[members[member]].rowsInParameterOrder.append(handed.row)
				}
			}
		}
		return steps
	}

	/// The calls of the body `index`, in the order its type declares what they build, those of one member outermost first.
	private func callsAsDeclared(of index: Int) -> [Int] {
		// The closure captures two arrays, not the body, which it would copy.
		let (items, calls) = (bodies[index].items, bodies[index].calls)
		return calls.indices.sorted { (items[Int(calls[$0].spot)].dependency, $0) < (items[Int(calls[$1].spot)].dependency, $1) }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		func list(_ answer: TypeBody.Answer) {
			steps += 1
			if case let .row(row) = body.handedOn(answer), !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			list(read.answer)
		}
		for item in body.items {
			if case let .place(use) = item.kind {
				list(.level(use))
			}
		}
		for call in callsAsDeclared(of: index) {
			let called = bodies[Int(body.calls[call].body)]
			steps += 1
			guard called.loopOfCalls != body.loopOfCalls else { continue }
			for row in called.rowsInParameterOrder {
				list(body.calls[call].answers[Int(row)])
			}
		}
		return rows
	}

	// MARK: What `@Sendable` functions capture

	/// Finds the members of each loop of builders that a `@Sendable` function makes: each `Sendable` builder, and each mate
	/// one of them makes again.
	private mutating func markLoopMembersMadeInSendableFunctions() {
		for index in bodies.indices {
			let body = bodies[index]
			var toVisit = body.items.indices.filter { body.items[$0].loop >= 0 && body.items[$0].property.propertyType.isSendable }
			if !toVisit.isEmpty {
				var matesByItem = [[Int]](repeating: [], count: body.items.count)
				for read in body.reads where read.spot < body.items.count {
					if case let .made(mate) = read.answer {
						matesByItem[Int(read.spot)].append(Int(mate))
					}
				}
				for call in body.calls {
					for case let .made(mate) in call.answers {
						matesByItem[Int(call.spot)].append(Int(mate))
					}
				}
				bodies[index].isMadeInSendableFunction = [Bool](repeating: false, count: body.items.count)
				while let member = toVisit.popLast() {
					guard !bodies[index].isMadeInSendableFunction[member] else { continue }
					bodies[index].isMadeInSendableFunction[member] = true
					toVisit += matesByItem[member]
				}
			}
			for (call, called) in body.calls.enumerated() {
				bodies[index].calls[call].isInSendableFunction = switch body.kind {
				case .type:
					body.items[Int(called.spot)].property.propertyType.isSendable || bodies[index].isMadeInSendableFunction(Int(called.spot))
				case .libraryCall, .placeBuilder:
					// The call hands each builder its level's function, formed where the call is. A `placeBuilder` makes no call.
					false
				case let .level(key):
					// The function a member forms is `@Sendable` where the library builds the level in a `@Sendable` function, or
					// the member's place is a `Sendable` builder. A function around the library's call takes nothing from the level.
					key.isSendable || body.members[Int(called.spot)].place?.property.propertyType.isSendable == true
				}
			}
		}
	}

	/// Marks each row a `@Sendable` function captures the value of: one a call inside such a function hands on, and one
	/// whose value a body beneath captures. The same for the closures that an `actor`’s initializer takes.
	private mutating func markCaptures() {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var toVisit = [(body: Int, row: Int, isByActor: Bool)]()
		func mark(_ answer: TypeBody.Answer, in index: Int, isByActor: Bool = false) {
			if case let .level(use) = answer {
				let use = bodies[index].levelUses[Int(use)]
				mark(use.answer, in: index, isByActor: isByActor)
				for field in use.fields {
					mark(bodies[index].reads[Int(field)].answer, in: index, isByActor: isByActor)
				}
			} else if let captured = row(answering: answer, in: index) {
				let row = bodies[captured.body].rows[captured.row]
				guard isByActor ? !row.isCapturedByActor : !row.isCaptured else { return }
				if isByActor {
					bodies[captured.body].rows[captured.row].isCapturedByActor = true
				} else {
					bodies[captured.body].rows[captured.row].isCaptured = true
				}
				toVisit.append((captured.body, captured.row, isByActor))
			}
		}
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
				for answer in called.answers where bodies[index].captures(answer, for: called) {
					mark(answer, in: index)
				}
			}
			for read in bodies[index].reads where read.isInSendableClosure || bodies[index].isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: index)
			}
			for read in bodies[index].reads where read.isInClosureSentToActor {
				mark(read.answer, in: index, isByActor: true)
			}
			for item in bodies[index].items where item.property.propertyType.isSendable {
				if case let .place(use) = item.kind {
					mark(.level(use), in: index)
				}
			}
		}
		while let (body, row, isByActor) = toVisit.popLast() {
			for (caller, call) in callers[body] {
				mark(bodies[caller].calls[call].answers[row], in: caller, isByActor: isByActor)
			}
		}
	}

	/// The body and its row that `answer`, in the body of index `index`, takes its value from, or `nil` where it takes it from
	/// no row.
	private func row(answering answer: TypeBody.Answer, in index: Int) -> RowOfBody? {
		switch answer {
		case let .row(row):
			RowOfBody(body: index, row: Int(row))
		case let .handed(call, row):
			RowOfBody(body: Int(bodies[Int(bodies[index].calls[Int(call)].body)].placeBuilder), row: Int(row))
		case .item, .made, .forwarded, .field, .level, .nothing, .notBoundYet:
			nil
		}
	}

	/// Hands `nil` where a library type is built again beneath an `actor` of its own tree, for what the library’s caller hands
	/// it only if available and a type on the way declares in another form under the same label.
	///
	/// What the caller hands is a parameter of the library’s initializer, which is not `sending`. Swift 6.2 refuses to hand
	/// an actor’s initializer anything that captures one (“sending 'c' risks causing data races”), so the value of the first
	/// round can’t reach the next. 2.4.6 finds the nearer declaration there, which has the wrong form, and hands `nil`.
	/// Where no type declares the label, 2.4.6 hands the value too, and the compiler refuses it.
	///
	/// It visits each answer of the module’s calls once, and each row at most once for each fact found of it, and nothing in a
	/// module that builds no actor.
	private mutating func handNothingToNextRoundBeneathActors() {
		guard bodies.contains(where: \.constructsActor) else { return }
		var steps = 0
		// The rows that take their value from each row, by body and row.
		var takers = bodies.map { [[(body: Int, call: Int, row: Int)]](repeating: [], count: $0.rows.count) }
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				steps += 1 + called.answers.count
				for (row, answer) in called.answers.enumerated() {
					if case let .row(above) = answer {
						takers[index][Int(above)].append((Int(called.body), call, row))
					}
				}
			}
		}
		// What is known of each row that takes its value from the caller of a library’s initializer.
		var ways = bodies.map { [WaysFromInitializer](repeating: WaysFromInitializer(), count: $0.rows.count) }
		var toVisit = [(body: Int, row: Int)]()
		for root in roots {
			for called in bodies[root].calls {
				for (row, answer) in called.answers.enumerated() {
					if case .forwarded = answer {
						ways[Int(called.body)][row] = WaysFromInitializer(isReachedPastNoDeclaration: true)
						toVisit.append((Int(called.body), row))
					}
				}
			}
		}
		while let (index, row) = toVisit.popLast() {
			let body = bodies[index]
			let label = values[Int(body.rows[row].value)].property.label
			var handed = ways[index][row]
			handed.isBeneathActor = handed.isBeneathActor || body.constructsActor
			handed.isReachedPastNoDeclaration = handed.isReachedPastNoDeclaration && !body.ownNames.contains(label)
			steps += 1 + takers[index][row].count
			for taker in takers[index][row] {
				let known = ways[taker.body][taker.row]
				let joined = known.joined(with: handed)
				if joined != known {
					ways[taker.body][taker.row] = joined
					toVisit.append((taker.body, taker.row))
				}
			}
		}
		let typesOfRoots = Set(roots.map { bodies[$0].scope.instantiable.concreteInstantiable })
		for index in bodies.indices {
			for row in takers[index].indices {
				for taker in takers[index][row] where !bodies[taker.body].rows[taker.row].isRequired {
					let way = ways[taker.body][taker.row]
					if case .libraryCall = bodies[taker.body].kind, way.isBeneathActor, !way.isReachedPastNoDeclaration, typesOfRoots.contains(bodies[taker.body].scope.instantiable.concreteInstantiable) {
						bodies[index].calls[taker.call].answers[taker.row] = .nothing
						bodies[index].calls[taker.call].forms[taker.row] = []
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Makes a level of places built only if available, which hold `nil`, where the initializer of an `actor` can’t take the one
	/// that the library’s caller hands for a fill inside a fill.
	///
	/// A level read from a member may refer to every value the member is handed. Swift 6.2 lets an actor’s initializer take it
	/// only if each of those values is `Sendable` (“sending value of non-Sendable type … risks causing data races”), and SafeDI
	/// knows that only of a type that says so itself. 2.4.6 never lists such a place among those that the caller fills: it hands
	/// `nil`. A place that a call outside every fill leads to is listed there too, and the app’s type fills it here as there, also
	/// where a type that fills the actor’s own place leaves it open.
	///
	/// A place that a type filling the actor’s own place leaves open stays empty too where the actor itself fills a place of
	/// another library. That library’s carrier returns whatever its caller put there, so Swift refuses to give the actor a
	/// level read from it, whatever the app builds, unless the carrier returns it from a builder. With a builder it would refuse
	/// the app whose type reads a value the app keeps. SafeDI 2.4.6 handed `nil` in each case. A place that the actor’s own
	/// initializer asks its caller for keeps its value, as on 2.4.6.
	///
	/// It visits each answer of the module’s calls at most twice, each row at most once for each call of its body, and what
	/// `rowsOfLevelsMadeInPlainCode(callers:countingStepsIn:)` visits, and nothing in a module that builds no actor.
	private mutating func handNothingToActorsFilledInsideFills() {
		let actors = bodies.indices.filter { bodies[$0].constructsActor && bodies[$0].isLibraryCall }
		guard !actors.isEmpty else { return }
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var steps = 0
		for index in bodies.indices {
			steps += 1 + bodies[index].calls.count
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
			}
		}
		// The rows that take a level of a place the actor’s own initializer asks for.
		var rowsOfActorsOwnPlaces = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		for index in actors {
			let builders = bodies[index].scope.seamCall?.calledBuilders.builders ?? []
			let holeTypesAskedFor = Set(builders.map(\.enumKey.holeType))
			steps += builders.count + bodies[index].rows.count
			for (row, read) in bodies[index].rows.enumerated() {
				let value = values[Int(read.value)]
				guard value.holdsPlainLevel, let holeType = value.level?.keys.last?.holeType, holeType.builtType.isOptional else { continue }
				toVisit.append(RowOfBody(body: index, row: row))
				if holeTypesAskedFor.contains(holeType) {
					rowsOfActorsOwnPlaces.insert(RowOfBody(body: index, row: row))
				}
			}
		}
		guard !toVisit.isEmpty else { return }
		// Those rows, and each row that hands them their level, are visited before any other row that takes the same level.
		toVisit = toVisit.filter { !rowsOfActorsOwnPlaces.contains($0) } + toVisit.filter(rowsOfActorsOwnPlaces.contains)
		let isOnlyInsideFills = levelsOnlyInsideFills(calledBy: callers, countingStepsIn: &steps)
		let rowsOfPlainOrigin = rowsOfLevelsMadeInPlainCode(callers: callers, countingStepsIn: &steps)
		var visited = Set(toVisit)
		var levelsMadeAgain = [Int: Set<Int32>]()
		while let taken = toVisit.popLast() {
			steps += 1 + callers[taken.body].count
			for (caller, call) in callers[taken.body] {
				let made = bodies[caller].calls[call]
				if case let .level(use) = made.answers[taken.row], let member = bodies[caller].levelUses[Int(use)].member {
					let value = bodies[taken.body].rows[taken.row].value
					let wouldBeSharedInsideFill = isOnlyInsideFills[caller] && !takesOnlySendableValues(member)
					// Empty on purpose where the actor itself fills another library’s place: else Swift 6 refuses what 2.4.6 built.
					let isBeneathActorInPlace = !rowsOfActorsOwnPlaces.contains(taken) && readsPlace(made.answers[taken.row], in: caller, rowsOfPlainOrigin: rowsOfPlainOrigin)
					guard wouldBeSharedInsideFill || isBeneathActorInPlace, let level = values[Int(value)].level, !levelsFormedInLoops.contains(level.keys[level.keys.count - 1]) else { continue }
					bodies[caller].calls[call].answers[taken.row] = .level(Int32(bodies[caller].levelUses.count))
					bodies[caller].levelUses.append(TypeBody.LevelUse(level: value, levelMadeAround: level, spot: made.spot))
					levelsMadeAgain[caller, default: []].insert(use)
				} else if let row = row(answering: bodies[caller].handedOn(made.answers[taken.row]), in: caller), visited.insert(row).inserted {
					toVisit.append(row)
					if rowsOfActorsOwnPlaces.contains(taken) {
						rowsOfActorsOwnPlaces.insert(row)
					}
				}
			}
		}
		// A level that no call takes any more isn’t read, or the generated code would hold a constant that nothing uses. Only the
		// functions that form a library’s level are among these callers, and `bindLevel` gives those no open place that takes one.
		for (caller, uses) in levelsMadeAgain {
			var usesNotRead = uses
			for made in bodies[caller].calls {
				steps += made.answers.count
				for case let .level(use) in made.answers {
					usesNotRead.remove(use)
				}
			}
			for use in usesNotRead {
				let replaced = bodies[caller].levelUses[Int(use)]
				levelMembersLeftUnread.formUnion(replaced.membersRead.map(LevelMember.init))
				bodies[caller].levelUses[Int(use)] = TypeBody.LevelUse(level: replaced.level, spot: replaced.spot)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Finds the members that no function reads from a level the library’s caller made, since
	/// `handNothingToActorsFilledInsideFills()` replaced levels (`levelMembersLeftUnread`): those of the levels it replaced,
	/// those that return a level no function takes any more, and those read, as in a loop back to the actor, only from a level
	/// that holds `nil`.
	///
	/// It visits each answer of the module’s calls at most three times, each row at most once for each call that hands it on,
	/// and nothing in a module where no level was replaced.
	private mutating func findLevelMembersLeftUnread() {
		guard !levelMembersLeftUnread.isEmpty else { return }
		var steps = 0
		// The rows whose level the library’s caller may have made, from those that take it from no other row.
		var rowsOfCallersLevels = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		var takers = [RowOfBody: [RowOfBody]]()
		var usesTaken = [Set<Int32>]()
		for body in bodies.indices {
			var usesTakenByBody = Set<Int32>()
			for call in bodies[body].calls {
				steps += 1 + call.answers.count
				for row in bodies[Int(call.body)].rowsInParameterOrder {
					let answer = call.answers[Int(row)]
					let taken = RowOfBody(body: Int(call.body), row: Int(row))
					if case let .level(use) = answer {
						usesTakenByBody.insert(use)
					}
					if let origin = self.row(answering: bodies[body].handedOn(answer), in: body) {
						takers[origin, default: []].append(taken)
					} else if !isLevelHoldingNothing(answer, in: body) {
						toVisit.append(taken)
					}
				}
			}
			usesTaken.append(usesTakenByBody)
		}
		while let taken = toVisit.popLast() {
			guard rowsOfCallersLevels.insert(taken).inserted else { continue }
			steps += 1 + takers[taken, default: []].count
			toVisit += takers[taken, default: []]
		}
		var membersRead = Set<LevelMember>()
		for body in bodies.indices {
			var usesNotTaken = Set<Int32>()
			for call in bodies[body].calls {
				steps += call.answers.count
				for case let .level(use) in call.answers where !usesTaken[body].contains(use) {
					usesNotTaken.insert(use)
				}
			}
			for use in bodies[body].levelUses.indices {
				let members = bodies[body].levelUses[use].membersRead.map(LevelMember.init)
				steps += 1 + members.count
				let isOfCallersLevel = row(answering: bodies[body].handedOn(.level(Int32(use))), in: body).map(rowsOfCallersLevels.contains)
				if usesNotTaken.contains(Int32(use)) || isOfCallersLevel == false {
					levelMembersLeftUnread.formUnion(members)
				} else {
					membersRead.formUnion(members)
				}
			}
		}
		levelMembersLeftUnread.subtract(membersRead)
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Whether `answer` is `nil`, or a level that the body makes around nothing, so that all its places hold `nil`.
	private func isLevelHoldingNothing(_ answer: TypeBody.Answer, in index: Int) -> Bool {
		if case let .level(use) = answer {
			bodies[index].levelUses[Int(use)].levelMadeAround != nil && bodies[index].levelUses[Int(use)].answer == .nothing
		} else {
			answer == .nothing
		}
	}

	/// Whether each body is a function of the levels of a library that fills a place wherever it is called: a library lists the
	/// places of such levels only for a fill inside a fill.
	///
	/// Found once for the module, from the levels of libraries called outside every fill down through what their functions
	/// call: it visits each call at most twice.
	private func levelsOnlyInsideFills(calledBy callers: [[(body: Int, call: Int)]], countingStepsIn steps: inout Int) -> [Bool] {
		// Only a library's call, which a level's function builds where it fills a place, calls the function of a level.
		let isCalledOutsideFills = callers.map { callers in callers.contains { !bodies[$0.body].formsLevel } }
		var isOnlyInsideFills = bodies.map(\.formsLevel)
		var toVisit = bodies.indices.filter { index in
			bodies[index].formsLevel && callers[index].contains { !bodies[$0.body].formsLevel && isCalledOutsideFills[$0.body] }
		}
		for index in toVisit {
			isOnlyInsideFills[index] = false
		}
		steps += bodies.count
		while let index = toVisit.popLast() {
			steps += 1 + bodies[index].calls.count
			for call in bodies[index].calls where isOnlyInsideFills[Int(call.body)] {
				isOnlyInsideFills[Int(call.body)] = false
				toVisit.append(Int(call.body))
			}
		}
		return isOnlyInsideFills
	}

	/// Whether SafeDI knows that everything `member` is handed is `Sendable`. A struct that a library declares for a level's
	/// values never says so itself; the struct of what a library type is forwarded does, where all of its fields are `public`.
	private func takesOnlySendableValues(_ member: TypeBody.LevelStep) -> Bool {
		let fields = member.scopeEnum.cases[member.position].values?.fields ?? []
		let takesStruct = SeamCarrierValues.level(ofEnum: member.scopeEnum.type) == nil ? ReservedName.seamCarrier(ofEnum: member.scopeEnum.type) == nil : !member.scopeEnum.takesValuesPositionally
		let mayTakeStructNotSendable = member.scopeEnum.key.isSendable && SeamCarrierValues.takesForwardedValuesInStruct(fields)
			? !fields.allSatisfy { AccessLevel.normalized($0.access) == .public }
			: takesStruct
		return fields.isEmpty || !mayTakeStructNotSendable && fields.allSatisfy(isKnownToBeSendable)
	}

	/// Whether SafeDI knows that what a member is handed for `field` is `Sendable`: a `Sendable` wrapper, or a type whose own
	/// declaration says so.
	private func isKnownToBeSendable(_ field: SeamSignature.Hole.Field) -> Bool {
		let type = field.memoType ?? field.property.typeDescription
		let propertyType = Property(label: field.property.label, typeDescription: type).propertyType
		return if let instantiable = instantiables[type.unwrapped], propertyType.isConstant {
			instantiable.concreteInstantiable == type.unwrapped && (instantiable.isDeclaredSendable || instantiable.attributesNameMainActor)
		} else {
			propertyType.isSendable
		}
	}

	/// How the caller of a library’s initializer reaches a row: what is so on some way to it.
	private struct WaysFromInitializer: Equatable {
		var isBeneathActor = false
		/// Whether no type on some way to the row declares the row’s label itself.
		var isReachedPastNoDeclaration = false

		func joined(with other: WaysFromInitializer) -> WaysFromInitializer {
			WaysFromInitializer(isBeneathActor: isBeneathActor || other.isBeneathActor, isReachedPastNoDeclaration: isReachedPastNoDeclaration || other.isReachedPastNoDeclaration)
		}
	}

	/// Marks each row whose level goes to the initializer of an `actor` (`TypeBody.Row.isSentToActor`), and then the reads that
	/// such rows take (`TypeBody.LevelUse.isSentToActor`).
	///
	/// What fills an open place in or beneath the actor holds on to the level the place is read from. Swift 6.2 lets a function
	/// hand its parameter on to an actor’s initializer only where the parameter is `sending` (“sending 'up' risks causing data
	/// races”), and a caller hand such a parameter only what nothing else holds. A level read from a member is made for the
	/// read, so it may go to an actor however often its row is read. A level that a closure of the caller captures may not, nor
	/// one that may hold a value which isn’t `Sendable`: the row that takes it stays as it is, and so does each row beneath it
	/// that takes it on. So does the row of an actor that hands its level only to instances whose
	/// declarations say that they are `Sendable`, since the actor’s initializer doesn’t take the level then.
	///
	/// Where a caller can’t give its level away because the member that returns it is handed such a value, as in a loop whose
	/// level takes the values of each round, and the actor’s initializer takes the level itself, the function that builds the
	/// actor takes a closure that reads the level, and calls it where the initializer takes the level
	/// (`TypeBody.Row.isReadByClosureForActor`): Swift 6.2 lets the initializer take what a closure returns, and no plain
	/// parameter. SafeDI 2.4.6 read the level there too. The closure’s result is `sending`, and the caller reads the level
	/// inside the closure, so Swift checks what the level is handed there: it refuses a value that isn’t `Sendable` and that the
	/// caller keeps. Where a caller reads it from a member that doesn’t say `sending`, in a loop that leads from the actor back
	/// through another library type (`SeamSignature.ScopeEnum.Case.isLevelOfLoopTakenByActor`), the closure doesn’t either
	/// (`TypeBody.Row.isReadFromLoopOfActor`), and Swift takes the level for new, as with SafeDI 2.4.6.
	///
	/// A level may also be what fills a place of another library, where an actor of this one fills that place. That library’s
	/// carrier returns whatever its caller put there, so its member can’t say that the level is `sending`, and a level read
	/// from it can’t be given away: Swift would take it for new and let the actor share what the app goes on using. A level that
	/// comes from a `Sendable` one can: what the app’s `@Sendable` functions capture is `Sendable`
	/// (`rowsOfLevelsMadeInPlainCode(callers:countingStepsIn:)`). A place held in an instantiator is read where the instantiator
	/// is called, as SafeDI 2.4.6 read it.
	///
	/// It visits each call of the module once, and each row at most three times for each call that hands it on, and nothing in a
	/// module that builds no actor.
	private mutating func markLevelsSentToActors() {
		let actors = bodies.indices.filter { bodies[$0].constructsActor }
		guard !actors.isEmpty else { return }
		var steps = 0
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				steps += 1
				callers[Int(called.body)].append((index, call))
			}
		}
		/// The row that `answer` takes a level from, where what the answer is handed to holds on to that level.
		/// - Parameter closuresReadMembers: Whether the closure of a builder or a lazy wrapper calls the level's member itself.
		func rowHeld(by answer: TypeBody.Answer, for spot: Int32, closuresReadMembers: Bool, in index: Int) -> RowOfBody? {
			if case let .level(use) = answer {
				let use = bodies[index].levelUses[Int(use)]
				let isConstant = bodies[index].items[Int(spot)].property.propertyType.isConstant
				guard !use.callsClosure, use.isOfLevelItself || !isConstant && closuresReadMembers else { return nil }
			}
			guard let held = row(answering: bodies[index].handedOn(answer), in: index), values[Int(bodies[held.body].rows[held.row].value)].holdsPlainLevel else { return nil }
			return held
		}
		/// The rows of a plain level that code which isn’t `@Sendable` may have made, or that is handed a value which may not be
		/// `Sendable`. Any other plain level comes from a `Sendable` one, whose closures capture and are handed nothing but
		/// what is `Sendable`.
		let rowsOfPlainOrigin = rowsOfLevelsMadeInPlainCode(callers: callers, countingStepsIn: &steps)
		/// Whether nothing but the call for the item `spot` holds the level it is handed as `answer`, or whether the row that the
		/// level is taken from decides that. The answer is no for a level that a closure captures, and for one read from a
		/// member that takes a builder or a lazy value from above which isn’t `Sendable`, or an instance that isn’t surely
		/// `Sendable`, as the level may then hold it, and for one that another library’s place holds.
		func isMadeForCall(_ answer: TypeBody.Answer, for spot: Int32, in index: Int) -> Bool {
			if isHeldByPlace(answer, in: index, rowsOfPlainOrigin: rowsOfPlainOrigin) {
				return false
			} else if case let .level(use) = answer, !bodies[index].levelUses[Int(use)].isOfLevelItself {
				let fields = bodies[index].levelUses[Int(use)].fields
				steps += fields.count
				return !fields.contains { field in
					let read = bodies[index].reads[Int(field)]
					let property = values[Int(read.value)].property
					switch read.answer {
					case .row, .forwarded, .field, .handed:
						return property.propertyType.isNonSendableWrapper || property.propertyType.isConstant && !isSurelySendable(property)
					case .item, .made, .level, .nothing, .notBoundYet:
						// A member takes only what its type binds before the place (`SeamPlacesLevelDraft.bindingsBefore`), which the
						// body binds first too (`children(of:inTreeOf:isRoot:in:)`), so no read of it finds nothing or a value not
						// bound yet. Nor is a level read: a member takes properties.
						return property.propertyType.isConstant && !isSurelySendable(property)
					}
				}
			} else {
				return bodies[index].items[Int(spot)].property.propertyType.isConstant || rowHeld(by: answer, for: spot, closuresReadMembers: false, in: index) == nil
			}
		}
		var sent = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		// The rows whose level an actor’s initializer takes itself, or in a builder or lazy wrapper that isn’t `Sendable`. What an
		// instance of another type holds goes with it only where the instance isn’t `Sendable`, which Swift finds out and SafeDI
		// can’t: an extension may say it is.
		var takenByActorsThemselves = Set<RowOfBody>()
		for index in actors {
			let sendableItems = itemsSurelySendable(ofBody: index)
			for call in bodies[index].calls {
				steps += 1 + 2 * call.answers.count
				guard !sendableItems.contains(call.spot) || call.answers.contains(where: { isTakenWithoutBeingSendable($0, sendableItems: sendableItems, in: index) }) else { continue }
				let held = call.answers.compactMap { rowHeld(by: $0, for: call.spot, closuresReadMembers: false, in: index) }
				toVisit += held
				if bodies[index].isLibraryCall || bodies[index].items[Int(call.spot)].property.propertyType.isNonSendableWrapper {
					takenByActorsThemselves.formUnion(held)
				}
			}
			steps += bodies[index].items.count
			for item in bodies[index].items {
				if case let .place(use) = item.kind, let held = rowHeld(
					by: .level(use),
					for: bodies[index].levelUses[Int(use)].spot,
					// The member of a place held in a builder returns the builder.
					closuresReadMembers: !item.property.propertyType.isAnyInstantiator,
					in: index,
				) {
					toVisit.append(held)
					takenByActorsThemselves.insert(held)
				}
			}
		}
		// The rows that take their level from each row, and those that some caller hands a level it can’t give away.
		var takers = [RowOfBody: [RowOfBody]]()
		var notGivenAway = [RowOfBody]()
		var readWithValues = [RowOfBody]()
		var readFromLoops = [RowOfBody]()
		var readFromPlaces = [RowOfBody]()
		while let taken = toVisit.popLast() {
			guard sent.insert(taken).inserted else { continue }
			steps += 1 + callers[taken.body].count
			for (caller, call) in callers[taken.body] {
				let made = bodies[caller].calls[call]
				let answer = made.answers[taken.row]
				if !isMadeForCall(answer, for: made.spot, in: caller) {
					notGivenAway.append(taken)
					if isHeldByPlace(answer, in: caller, rowsOfPlainOrigin: rowsOfPlainOrigin) {
						readFromPlaces.append(taken)
					} else if case let .level(use) = answer, !bodies[caller].levelUses[Int(use)].isOfLevelItself {
						readWithValues.append(taken)
						if let (scopeEnum, position) = bodies[caller].levelUses[Int(use)].member, scopeEnum.cases[position].isLevelOfLoopTakenByActor {
							readFromLoops.append(taken)
						}
					}
				}
				if let held = rowHeld(by: answer, for: made.spot, closuresReadMembers: bodies[caller].constructsActor, in: caller) {
					takers[held, default: []].append(taken)
					toVisit.append(held)
				}
			}
		}
		while let taken = notGivenAway.popLast() {
			guard sent.remove(taken) != nil else { continue }
			steps += 1 + takers[taken, default: []].count
			notGivenAway += takers[taken, default: []]
		}
		for taken in sent {
			bodies[taken.body].rows[taken.row].isSentToActor = true
		}
		/// `rows` and each row that takes its level from one of them.
		func takingLevels(from rows: [RowOfBody]) -> Set<RowOfBody> {
			var toVisit = rows
			var found = Set<RowOfBody>()
			while let taken = toVisit.popLast() {
				guard found.insert(taken).inserted else { continue }
				steps += 1 + takers[taken, default: []].count
				toVisit += takers[taken, default: []]
			}
			return found
		}
		let mayHoldValues = takingLevels(from: readWithValues)
		let mayComeFromLoops = takingLevels(from: readFromLoops)
		// A place of another library may hold what the app goes on using, so there the closure keeps `sending`, although Swift
		// then refuses the caller in the loop too: one function serves both callers.
		let mayComeFromPlaces = takingLevels(from: readFromPlaces)
		let readByClosures = takenByActorsThemselves.intersection(mayHoldValues)
		for taken in readByClosures {
			bodies[taken.body].rows[taken.row].isReadByClosureForActor = true
			bodies[taken.body].rows[taken.row].isReadFromLoopOfActor = mayComeFromLoops.contains(taken) && !mayComeFromPlaces.contains(taken)
		}
		if !sent.isEmpty || !readByClosures.isEmpty {
			for index in bodies.indices {
				for call in bodies[index].calls {
					steps += 1 + call.answers.count
					for (row, answer) in call.answers.enumerated() {
						// A closure whose result isn’t `sending` may return a level read before: Swift doesn’t check it either way, and
						// a wrapper that reads the level itself keeps what the member is handed as long as the wrapper lives.
						let taken = bodies[Int(call.body)].rows[row]
						if case let .level(use) = answer, taken.isSentToActor || taken.isReadByClosureForActor && !taken.isReadFromLoopOfActor {
							bodies[index].levelUses[Int(use)].isSentToActor = true
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Whether `answer` reads a place of another library that an actor fills, from a level that may hold what the app goes on
	/// using.
	/// - Parameter rowsOfPlainOrigin: `rowsOfLevelsMadeInPlainCode(callers:countingStepsIn:)`.
	private func readsPlace(_ answer: TypeBody.Answer, in index: Int, rowsOfPlainOrigin: Set<RowOfBody>) -> Bool {
		if case let .level(use) = answer, let (scopeEnum, position) = bodies[index].levelUses[Int(use)].member, case .place = scopeEnum.cases[position].kind {
			// Without a row, nothing says where the level comes from.
			row(answering: bodies[index].levelUses[Int(use)].answer, in: index).map(rowsOfPlainOrigin.contains) != false
		} else {
			false
		}
	}

	/// Whether `answer` reads such a place whose value that library holds itself, and not in an instantiator.
	private func isHeldByPlace(_ answer: TypeBody.Answer, in index: Int, rowsOfPlainOrigin: Set<RowOfBody>) -> Bool {
		if case let .level(use) = answer, let (scopeEnum, position) = bodies[index].levelUses[Int(use)].member {
			!scopeEnum.cases[position].isHeldInInstantiator && readsPlace(answer, in: index, rowsOfPlainOrigin: rowsOfPlainOrigin)
		} else {
			false
		}
	}

	/// Whether a member that `use` reads is handed anything that SafeDI doesn’t know to be `Sendable`, which what the member
	/// returns may then hold: a value of the body, a builder or lazy wrapper it makes, or what a library type is forwarded.
	private func readsMemberHandedMoreThanSendableValues(_ use: TypeBody.LevelUse, countingStepsIn steps: inout Int) -> Bool {
		let fields = (use.way + [use.member, use.memberOfFillersLevel].compactMap(\.self)).flatMap { member in
			member.scopeEnum.cases[member.position].values?.fields ?? []
		}
		steps += use.way.count + fields.count
		return !fields.allSatisfy(isKnownToBeSendable)
	}

	/// Whether `answer` reads a member of a `Sendable` level.
	private func isReadFromSendableLevel(_ answer: TypeBody.Answer, in index: Int) -> Bool {
		if case let .level(use) = answer, let (scopeEnum, _) = bodies[index].levelUses[Int(use)].member {
			scopeEnum.key.isSendable
		} else {
			false
		}
	}

	/// The rows that take a plain level which the library’s caller handed over as a plain one, or which was read with a value
	/// that may not be `Sendable`, and each row that takes a level read from one of them.
	///
	/// It visits each row of a level once for each call that hands it on.
	private func rowsOfLevelsMadeInPlainCode(callers: [[(body: Int, call: Int)]], countingStepsIn steps: inout Int) -> Set<RowOfBody> {
		var found = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		var takers = [RowOfBody: [RowOfBody]]()
		for index in bodies.indices {
			for row in bodies[index].rows.indices where values[Int(bodies[index].rows[row].value)].holdsPlainLevel {
				let taken = RowOfBody(body: index, row: row)
				steps += 1 + callers[index].count
				// Only a library type’s own root has a body with a plain row and no caller. A required place it can’t fill is
				// already an error there, and an optional one’s level is replaced where it is taken, so no caller means no origin.
				for (caller, call) in callers[index] {
					let answer = bodies[caller].calls[call].answers[row]
					let origin = self.row(answering: bodies[caller].handedOn(answer), in: caller)
					if let origin {
						takers[origin, default: []].append(taken)
					}
					let isMadeInPlainCode = if case let .level(use) = answer {
						readsMemberHandedMoreThanSendableValues(bodies[caller].levelUses[Int(use)], countingStepsIn: &steps)
							|| origin == nil && !isReadFromSendableLevel(answer, in: caller)
					} else {
						origin == nil
					}
					if isMadeInPlainCode {
						toVisit.append(taken)
					}
				}
			}
		}
		while let taken = toVisit.popLast() {
			guard found.insert(taken).inserted else { continue }
			steps += 1 + takers[taken, default: []].count
			toVisit += takers[taken, default: []]
		}
		return found
	}

	/// The items of the body of index `index` that surely are `Sendable` instances, whose declaration says so and which are
	/// declared as the type that is built. Such an instance doesn’t take with it what it holds.
	private func itemsSurelySendable(ofBody index: Int) -> Set<Int32> {
		Set(bodies[index].calls.lazy.filter { call in
			let property = bodies[index].items[Int(call.spot)].property
			return !bodies[Int(call.body)].formsLevel && property.propertyType.isConstant && isSurelySendable(property)
		}.map(\.spot))
	}

	/// Whether the instance `property` declares surely is `Sendable`: a `@Sendable` function, or an instance declared as a type
	/// whose own declaration, which SafeDI sees, says that it is.
	private func isSurelySendable(_ property: Property) -> Bool {
		let type = property.typeDescription.unwrapped
		return if let instantiable = instantiables[type] {
			instantiable.concreteInstantiable == type && (instantiable.isDeclaredSendable || instantiable.attributesNameMainActor)
		} else {
			type.isSendableFunction
		}
	}

	/// Whether the initializer of the `actor` that the body of index `index` builds may take `answer`’s value away, because it
	/// is a builder or a lazy wrapper that isn’t `Sendable`, or an item that may not be. A call that is handed such a value
	/// beside a level ties the two together, whatever it builds.
	private func isTakenWithoutBeingSendable(_ answer: TypeBody.Answer, sendableItems: Set<Int32>, in index: Int) -> Bool {
		switch answer {
		case let .item(item), let .made(item):
			!sendableItems.contains(item) && !bodies[index].items[Int(item)].property.propertyType.isSendable
		case let .row(row):
			values[Int(bodies[index].rows[Int(row)].value)].property.propertyType.isNonSendableWrapper
		case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
			false
		}
	}

	/// A row of a body, by the indexes of both.
	private struct RowOfBody: Hashable {
		let body: Int
		let row: Int
	}

	/// Finds the levels whose functions read nothing from the code around them (`TypeBody.isDeclaredOncePerModule`): those
	/// that read nothing themselves and call none that does.
	private mutating func findFunctionsDeclaredOncePerModule() {
		var callersByLevel = [Int: [Int]]()
		var reading = [Int]()
		for index in bodies.indices where bodies[index].placeBuilder >= 0 {
			bodies[index].isDeclaredOncePerModule = true
			if !bodies[index].rows.isEmpty {
				reading.append(index)
			}
			for call in bodies[index].calls where call.body != bodies[index].placeBuilder {
				callersByLevel[Int(call.body), default: []].append(index)
			}
		}
		while let index = reading.popLast() {
			if bodies[index].isDeclaredOncePerModule {
				bodies[index].isDeclaredOncePerModule = false
				reading += callersByLevel[index] ?? []
			}
		}
	}
}

extension TypeBody {
	/// `answer`, or, for a use of a level, what answers the level that is used.
	func handedOn(_ answer: Answer) -> Answer {
		if case let .level(use) = answer {
			levelUses[Int(use)].answer
		} else {
			answer
		}
	}

	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
