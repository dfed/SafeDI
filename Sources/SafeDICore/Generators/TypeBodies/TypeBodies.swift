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
	/// - Parameter boundByRoots: What each root of the declarations binds before its items, in their order; empty where none
	///   binds anything.
	/// - Parameter closuresOfTakenValues: The closure each mock holds of a value it takes as a `@Sendable` autoclosure, by
	///   the value's property.
	/// - Parameter buildersOfFillPlaces: What the function of a type inside a fill builds a place with, by the place's
	///   property.
	/// - Parameter takesValuesFromOutsideLoops: Whether the caller follows the values of the code made, and makes the bodies
	///   without this where that doesn’t show them right (`takesSomeValueFromOutsideLoop`).
	/// - Parameter mentionedDeclarations: Makes what tells which declaration a module means by a type’s name. The bodies
	///   call it at most once, for what an actor is handed (`SendableDeclarations`).
	/// - Throws: What an initializer's arguments throw, and an error for a library's place that is left unfilled though the
	///   module may hold a type for it (`PlaceWithoutFillError`), or a type of the module takes its own type where another
	///   module gives one of the same name (`LibraryValueReadAsOwnTypeError`).
	init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], closuresOfTakenValues: [Property: ClosuresOfTakenValue] = [:], buildersOfFillPlaces: [Property: BuildersOfFillPlace] = [:], placesOfInlineMocks: Set<SeamSignature.HoleType> = [], takesValuesFromOutsideLoops: Bool = false, declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable], mentionedDeclarations: @escaping @Sendable () -> TypeAccessProof.MentionedDeclarations) throws {
		try self.init(of: declarations, boundByRoots: boundByRoots, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, placesOfInlineMocks: placesOfInlineMocks, takesValuesFromOutsideLoops: takesValuesFromOutsideLoops, declaredTypeNames: declaredTypeNames, instantiables: instantiables, mentionedDeclarations: mentionedDeclarations, givenLevelsLacking: [], leavingEmpty: [])
		// A type of a loop hands on the levels it is handed itself, and only some ways into the loop hand it each of them. The
		// bodies are then made once more, with the types of the loop making the levels they are handed none of, or reading the
		// `Sendable` one where a place that fills another library's hands no plain one.
		let levelsLacking = levelsLackingAtRoots
		let levelsInManyOrders = levelsAskedForInManyOrders
		if !levelsLacking.isEmpty || !levelsInManyOrders.isEmpty {
			// Each order of the library types on a loop would be a parameter of the loop's functions. The types of the loop are handed
			// the innermost level alone then, and form the levels around it themselves.
			try self.init(of: declarations, boundByRoots: boundByRoots, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, placesOfInlineMocks: placesOfInlineMocks, takesValuesFromOutsideLoops: takesValuesFromOutsideLoops, declaredTypeNames: declaredTypeNames, instantiables: instantiables, mentionedDeclarations: mentionedDeclarations, givenLevelsLacking: levelsLacking, leavingEmpty: [], formingInLoops: levelsInManyOrders)
			// A level that no type made, as it would leave out a value, and that no way into the loop hands either would be an empty
			// one, with `nil` for every place beneath it. The bodies are then made a last time, with the types making those levels.
			let levelsLeftEmpty = levelsLacking.isEmpty ? [] : levelsNotMade.intersection(levelsLackingAtRoots.lazy.map { $0.keys[$0.keys.count - 1] })
			if !levelsLeftEmpty.isEmpty {
				try self.init(of: declarations, boundByRoots: boundByRoots, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, placesOfInlineMocks: placesOfInlineMocks, takesValuesFromOutsideLoops: takesValuesFromOutsideLoops, declaredTypeNames: declaredTypeNames, instantiables: instantiables, mentionedDeclarations: mentionedDeclarations, givenLevelsLacking: levelsLacking, leavingEmpty: levelsLeftEmpty, formingInLoops: levelsInManyOrders)
			}
			if !levelsInManyOrders.isEmpty {
				// A type of the loop can't form a level inside a `@Sendable` function that can't read what the level is made of. The first
				// bodies handed it that level, so a root that lacks one of an innermost level which none lacked before is an error, also
				// where the place is optional.
				let innermostLevelsLacking = Set(levelsLacking.lazy.map { $0.keys[$0.keys.count - 1] })
				levelsLackedAnew = levelsLackingAtRoots.filter { !innermostLevelsLacking.contains($0.keys[$0.keys.count - 1]) }
			}
			if !levelsLacking.isEmpty {
				findPlacesLostInSomeOrder()
				findLevelsBehindValuesOfOtherModules()
				handNothingForOptionalLevels()
			}
		}
		finish(forMockGeneration: declarations.forMockGeneration)
		try checkNoTypeReadsOwnTypeWhereLibraryGivesAnother()
	}

	/// The bodies with their reads settled, where each type of a loop makes a level it is handed none of if `levelsLacking`, which
	/// the bodies read before in vain, name one of its library's. It makes one that leaves out a value only of `levelsLeftEmpty`,
	/// which no way into the loop hands on. Each type of a loop is handed a level of `levelsFormedInLoops` alone, and forms the
	/// levels around it itself.
	private init(of declarations: TypeFactsModuleDeclarations, boundByRoots: [TypeBody.RootBindings], closuresOfTakenValues: [Property: ClosuresOfTakenValue], buildersOfFillPlaces: [Property: BuildersOfFillPlace], placesOfInlineMocks: Set<SeamSignature.HoleType>, takesValuesFromOutsideLoops: Bool, declaredTypeNames: DeclaredTypeNames, instantiables: [TypeDescription: Instantiable], mentionedDeclarations: @escaping @Sendable () -> TypeAccessProof.MentionedDeclarations, givenLevelsLacking levelsLacking: Set<TypeBody.Level>, leavingEmpty levelsLeftEmpty: Set<SeamSignature.ScopeEnum.Key>, formingInLoops levelsFormedInLoops: Set<SeamSignature.ScopeEnum.Key> = []) throws {
		self.levelsLeftEmpty = levelsLeftEmpty
		isMadeAgainWhereRootLacksLevel = levelsLacking.isEmpty && levelsLeftEmpty.isEmpty && levelsFormedInLoops.isEmpty
		self.instantiables = instantiables
		self.declaredTypeNames = declaredTypeNames
		self.takesValuesFromOutsideLoops = takesValuesFromOutsideLoops
		makeMentionedDeclarations = mentionedDeclarations
		(labelsRead, labelsReadAsLazyWrappers) = Self.labelsRead(in: declarations)
		notesValuesLost = !declarations.forMockGeneration
		librariesMakingLevels = Set(levelsLacking.lazy.map { $0.keys[$0.keys.count - 1].seamType })
		ownLevelsLacking = Set(levelsLacking.lazy.filter { $0.keys.count == 1 }.map(\.keys[0]))
		levelsNoPlaceHands = Set(levelsLacking.lazy.filter { level in
			level.keys.count > 1 || declarations.forMockGeneration && Self.takesSendableBuilderAlone(for: level.keys[0], in: boundByRoots)
		}.map { $0.keys[$0.keys.count - 1] })
		self.levelsFormedInLoops = levelsFormedInLoops
		for var library in boundByRoots.compactMap(\.library) {
			let moduleName = instantiables[library.type]?.moduleName
			library.librariesOfOtherModules = Set(library.enumsByKey.keys.lazy.map(\.seamType)).filter { instantiables[$0]?.moduleName != moduleName }
			libraries[library.type] = library
		}
		if !libraries.isEmpty {
			let waysToPlaces = WaysToPlaces(in: declarations)
			// A library's own bodies build in the order that its signature's values were listed in.
			for root in declarations.roots where declarations.forMockGeneration {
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
			try bind(next.body, as: next.declaration, in: declarations, closuresOfTakenValues: closuresOfTakenValues, buildersOfFillPlaces: buildersOfFillPlaces, placesOfInlineMocks: placesOfInlineMocks, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		readLevelsThroughWidestCalls(in: declarations)
		settleReads(forMockGeneration: declarations.forMockGeneration)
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

	/// Notes the places that a library's own root lacks a level for because each way to it from the library's `Sendable` level
	/// takes a value in some order of the properties (`notePlacesLostInSomeOrder(of:from:in:)`).
	private mutating func findPlacesLostInSomeOrder() {
		for root in roots {
			guard let library = bodies[root].library.flatMap({ libraries[$0] }) else { continue }
			for level in bodies[root].rows.compactMap({ values[Int($0.value)].level }) {
				notePlacesLostInSomeOrder(of: level, from: SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[level.keys.count - 1].holeType, isSendable: true, describedType: nil), in: library)
			}
		}
	}

	/// Whether a type on some way to the places of a level that `level` holds makes a value beside what fills those places, which
	/// the ways hand on. What the app fills is handed the values of its own case in the round that opens it, while what fills a
	/// place of a called library type hands them no further. A builder that is received from a loop is refused where the caller’s
	/// module is generated, so none counts. The levels of a library type are read once for each that calls it.
	private mutating func bindsValues(onWaysTo level: TypeBody.Level, in library: TypeBody.Library) -> Bool {
		level.keys.contains { key in
			let holeTypes = holeTypesWithValuesOnWays[library.type]?[key.seamType] ?? {
				var holeTypes = Set<SeamSignature.HoleType>()
				for scopeEnum in GenerationWork.taking(library.scopeEnums(for: key), by: .answeringReadsFromAbove) {
					for enumCase in scopeEnum.cases {
						let leadsOn = switch enumCase.kind {
						case .place: key.seamType != library.type
						case .nested, .inner, .fill: true
						}
						let bindsValue = leadsOn && (enumCase.values?.fields ?? []).contains { field in
							!field.isSeamParameter && !field.isDeferredParameter && !field.isBoundByPublicMockRoot
								&& !field.property.propertyType.isInstantiator && field.property.typeDescription != scopeEnum.key.holeType.builtType
						}
						if bindsValue {
							holeTypes.insert(scopeEnum.key.holeType)
						}
					}
				}
				return holeTypes
			}()
			holeTypesWithValuesOnWays[library.type, default: [:]][key.seamType] = holeTypes
			return holeTypes.contains(key.holeType)
		}
	}

	/// By a library type and one that it calls, or itself, the hole types of the places that `bindsValues(onWaysTo:in:)` holds for.
	private var holeTypesWithValuesOnWays = [TypeDescription: [TypeDescription: Set<SeamSignature.HoleType>]]()

	/// Notes the places of `level` as lost where `library`’s root makes the level for a `@Sendable` function from its own
	/// `Sendable` one, `ownKey`, which leads there only through members that take a value in some order of the properties
	/// along the way. The function has no value to give, so in that order nothing would hand it the level, and its places would
	/// be `nil` without a word, unless the function can make the level with no value left out. Whether a library compiles must not
	/// depend on the order, so every order is an error. SafeDI 2.4.6's code names a builder there that nothing declares, and
	/// doesn't compile.
	private mutating func notePlacesLostInSomeOrder(of level: TypeBody.Level, from ownKey: SeamSignature.ScopeEnum.Key, in library: TypeBody.Library) {
		guard notesValuesLost else { return }
		var types = typesReadingFromAbove ?? TypesReadingFromAbove(in: instantiables)
		var levels = levelsInEveryOrder[ownKey] ?? LevelsInEveryOrder(from: ownKey, of: library, typesReadingFromAbove: &types)
		let leadsInEveryOrder = levels.leadsInEveryOrder(to: level)
		levelsInEveryOrder[ownKey] = levels
		// Where the ways take values in another order, the function there makes the level around the one that a called library’s place
		// holds, unless that would leave a value out.
		let isMadeInOtherOrders = leadsInEveryOrder == false && level.keys.count > 1 && !bindsValues(onWaysTo: level, in: library)
			&& levels.leadToLevelMadeInEveryOrder(level.keys[level.keys.count - 1], in: library, typesReadingFromAbove: &types)
		typesReadingFromAbove = types
		guard leadsInEveryOrder == false, !isMadeInOtherOrders else { return }
		holeTypesReadWithoutValues[library.type, default: []].insert(ownKey.holeType)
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
		/// The row of the body `index` that `answer` takes such a level from. Every level that a row reads is answered here, from
		/// elsewhere where this is `nil`.
		func source(of answer: TypeBody.Answer, in index: Int) -> RowOfBody? {
			let handed = if case let .level(use) = answer {
				bodies[index].levelUses[Int(use)].answer
			} else {
				answer
			}
			return row(answering: handed, in: index).flatMap { isOptionalLevel($0) ? $0 : nil }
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
					if let row = source(of: answer, in: index) {
						readers[row, default: []].append(called)
						sources[called, default: []].append(row)
					} else if handedRows.insert(called).inserted {
						toVisit.append(called)
					}
				}
			}
			guard case .type = bodies[index].kind else { continue }
			for item in bodies[index].items {
				if case let .place(use) = item.kind, let row = source(of: .level(use), in: index), rowsReadByTypes.insert(row).inserted {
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
			source(of: answer, in: index).map { handedRows.contains($0) || !bodies[index].isRoot && rowsReadByTypes.contains($0) } ?? true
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
						if notesValuesLost, let library = bodies[index].library, let holeType = values[Int(level)].level?.keys.last?.holeType {
							holeTypesEmptyInLaterRounds[library, default: []].insert(holeType)
						}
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
					if notesValuesLost, let library = bodies[index].library {
						holeTypesEmptyInLaterRounds[library, default: []].insert(level.keys[level.keys.count - 1].holeType)
					}
					bodies[index].levelUses[Int(use)].answer = .nothing
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Whether the mock that `key`'s level belongs to takes the `Sendable` builder alone for the place, so that no plain
	/// level of it comes from a builder of the caller's.
	private static func takesSendableBuilderAlone(for key: SeamSignature.ScopeEnum.Key, in boundByRoots: [TypeBody.RootBindings]) -> Bool {
		func ownKey(isSendable: Bool) -> SeamSignature.ScopeEnum.Key {
			SeamSignature.ScopeEnum.Key(seamType: key.seamType, holeType: key.holeType, isSendable: isSendable, describedType: nil)
		}
		return boundByRoots.contains { root in
			root.library.map { $0.type == key.seamType && $0.enumsByKey[ownKey(isSendable: false)]?.cases.isEmpty != false && $0.enumsByKey[ownKey(isSendable: true)] != nil } ?? false
		}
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
		reasonsLevelsLack(atRoot: position).filter { !$0.key.builtType.isOptional }
	}

	/// The hole types of the places built only if available that `levelsLacking(atRoot:)` leaves out, by the library. As long as
	/// nothing fills such a place, `nil` is right in it, and the library can't know what a module above it fills. So the module
	/// that fills one is told (`SeamSignature.holeTypesRefusedWhereFilled`).
	var holeTypesRefusedWhereFilled: [TypeDescription: Set<SeamSignature.HoleType>] {
		roots.indices.reduce(into: [:]) { holeTypes, position in
			if let library = bodies[roots[position]].library {
				holeTypes[library, default: []].formUnion(reasonsLevelsLack(atRoot: position).keys.lazy.filter(\.builtType.isOptional))
			}
		}
	}

	/// The hole types of the levels that the tree of the library's own root at the position `position` reads where nothing can
	/// hand it any, each with the reason. `nil` is right in some places built only if available, whose levels are none of these.
	private func reasonsLevelsLack(atRoot position: Int) -> [SeamSignature.HoleType: DependencyTreeGenerator.DependencyTreeGeneratorError.UnreachableOpenPlace.Reason] {
		let root = bodies[roots[position]]
		var reasons = [SeamSignature.HoleType: DependencyTreeGenerator.DependencyTreeGeneratorError.UnreachableOpenPlace.Reason]()
		for row in root.rows {
			guard let level = values[Int(row.value)].level else { continue }
			let holeType = level.keys[level.keys.count - 1].holeType
			if levelsBehindValuesOfOtherModules.contains(level) {
				reasons[holeType] = .throughValuesOfOtherModule
			} else if !level.isOfPlacesBuiltOnlyIfAvailable || levelsHeldBySendableLevels.contains(level) || levelsLackedAnew.contains(level), reasons[holeType] == nil {
				reasons[holeType] = .insideSendableFunction
			}
		}
		for holeType in root.library.flatMap({ holeTypesReadWithoutValues[$0] }) ?? [] where reasons[holeType] == nil {
			reasons[holeType] = .insideSendableFunction
		}
		return reasons
	}

	/// Finds what the bodies' reads, once settled, decide for the functions written of them.
	private mutating func finish(forMockGeneration: Bool) {
		if forMockGeneration {
			for (body, place) in readersInFills.placesLost(in: bodies) {
				bodies[body].placesLostInFill.append(place)
			}
			markCallsRepeatedInSendableFunctions()
			leaveOutClosuresInPlaceOfCallsMissingValues()
			readParametersOfItemsBoundLater()
			for (root, call, row, item) in instancesThatTestsSet() {
				bodies[root].calls[call].answers[row] = .item(item)
				bodies[root].calls[call].forms[row] = [.exists, .mayBeNil, .isNotSendableWrapper, .isOnlyWhereSet]
			}
			let withoutValue = answersWithoutValue()
			let rowsNotHandedOn = withoutValue.answers.compactMap { answer -> RowOfBody? in
				guard case let .row(above) = bodies[answer.body].calls[answer.call].answers[answer.row] else { return nil }
				return RowOfBody(body: answer.body, row: Int(above))
			}
			let secondRows = splitRows(withoutValue.rowsReadBeneath, exceptFor: withoutValue.rowsHidden, placesReadSecondRow: true)
			for (body, call, row, isForAllBeneath) in withoutValue.answers {
				let called = RowOfBody(body: Int(bodies[body].calls[call].body), row: row)
				for row in [row] + (isForAllBeneath ? secondRows[called].map { [Int($0)] } ?? [] : []) {
					bodies[body].calls[call].answers[row] = .nothing
					bodies[body].calls[call].forms[row] = []
				}
			}
			leaveOutUnusedRows(rowsNotHandedOn)
			markRowsHiddenFromReaders()
			leaveOutOverridesOfDeclaredValues()
			handValuesMadeBehindOverrides()
			joinRowsAnsweredAlike()
			markLoopMembersMadeInSendableFunctions()
		} else {
			markLoopMembersMadeInSendableFunctions()
			handNothingToPlacesFilledInSendableFunctions()
			handNothingToNextRoundBeneathActors()
		}
		listUsesOfHandedValues()
		orderRowsOfPlaceBuilders()
		orderRows()
		for index in bodies.indices {
			listUsesOfRows(ofBody: index)
		}
		if !forMockGeneration {
			// A mock hands its levels no value that a fill needs at once, so there is no order to see.
			orderLevelsHandedLazyValues()
		}
		let actors = findFunctionsConstructingActors()
		markLevelsBeneathActors()
		spellRowsAsDeclared()
		markCaptures()
		findRowsReadAtOnce(byActors: actors)
		markLevelsSentToActors(forMockGeneration: forMockGeneration)
		if !forMockGeneration {
			// Each mock writes the functions of the levels it hands on itself, beside those it calls them from.
			findFunctionsDeclaredOncePerModule()
		}
		findCopiesForActors()
	}

	/// The closures of a value that mocks take and types evaluate: what a `@Sendable` function reads, and what any other does.
	struct ClosuresOfTakenValue {
		let sendable: Property
		let plain: Property
	}

	/// The builder of a place inside a fill: what a `@Sendable` function reads, and what any other does.
	struct BuildersOfFillPlace {
		let sendable: Property
		let plain: Property
	}

	/// Each declaration the module sees, by each type it fulfills.
	let instantiables: [TypeDescription: Instantiable]
	private let declaredTypeNames: DeclaredTypeNames
	private let makeMentionedDeclarations: @Sendable () -> TypeAccessProof.MentionedDeclarations
	/// The body of each root of the declarations, in their order.
	private(set) var roots = [Int]()
	var bodies = [TypeBody]()
	/// The types whose configurations hold `@Sendable` closures alone (`MockTypeBodies.sendableConfigurationTypeNames`). Empty but
	/// for the bodies of mocks.
	var sendableConfigurationTypeNames = Set<String>()
	/// The `@Sendable` body of the same type or level as each body that builds an `actor` or what an `actor`’s initializer takes, and
	/// each that such a one calls, by that body’s index (`findCopiesForActors()`).
	private(set) var copiesForActors = [Int: CopyForActor]()
	/// Each value some body reads, by its index.
	private(set) var values = [TypeBody.ReadValue]()
	/// The values that loops keep (`valuesKeptByLoops(_:)`), by the numbers that items and calls name them by.
	private(set) var numbersOfValuesKept = [(value: Int32, isHiddenByNeed: Bool)]()
	/// Each way some read spells the property of a value, its type unwrapped: `any Service` and `Service` are one value.
	private(set) var spellings = [Property]()

	/// The rows that hold a value of another module’s type whose name this module’s own type has (`rowsGivenHiddenNames()`).
	private var rowsGivenByOtherModules = Set<RowOfBody>()

	/// Whether a fill in a loop of a library takes a value from outside the loop where the library seems to hand the same one on in each
	/// round (`labelsHandedOnInEveryRound(among:inCallOf:)`).
	private let takesValuesFromOutsideLoops: Bool
	/// Whether some fill does, so that the code is right only where following the values of the roots shows it (`LoopValueWalk`).
	private(set) var takesSomeValueFromOutsideLoop = false

	/// What makes two bodies one: facts of what the body is made of, never the way to it. `library` is the library whose own
	/// tree the body is built in, where it leads to an open place of it: the levels it is handed are that library's types.
	private enum Key: Hashable {
		/// The body of a type, or of a library's call, by its record. A root another root builds has a body of its own as the
		/// root it is, which constructs nothing.
		case type(ObjectIdentifier, isSendable: Bool, isRoot: Bool, form: MockForm, library: TypeDescription?)
		/// A level of a library, by the facts of the levels that lead back to it (`LibraryLevelGroup`), for every call that
		/// gives it the same ones.
		case level(LibraryLevel, group: Int, isSendable: Bool, library: TypeDescription?)
	}

	/// How a mock builds a type, beside its record.
	private struct MockForm: Hashable {
		init(_ construction: TypeBody.MockConstruction, isBuiltInFill: Bool) {
			usesHandWrittenMock = construction.usesHandWrittenMock
			builtAs = construction.builtAs
			isErasedToBuiltAs = construction.isErasedToBuiltAs
			self.isBuiltInFill = isBuiltInFill
		}

		/// A mock builds a type with its hand-written mock method where the method's type fits the property.
		let usesHandWrittenMock: Bool
		/// A mock's function of a type without a configuration returns the type its property asks for.
		let builtAs: TypeDescription?
		let isErasedToBuiltAs: Bool
		/// Whether a mock builds the type in a fill of a call, where nothing overrides it.
		let isBuiltInFill: Bool
	}

	/// What a library call's levels read of the call, made once for each call the module's types make. It is held until the
	/// module's bodies are made (`placesByCall`), and grows with the levels, places and fills the call reaches: a call copies no
	/// other call's.
	private struct CallPlaces {
		/// The call's builders, in the order the library's tree first holds a place of each one's hole type
		/// (`buildersInPlaceOrder(of:)`).
		let builders: [SeamSignature.Builder]
		/// The places the call's builders lead to, whether or not the call fills them.
		let holes: [SeamSignature.Hole]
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
	/// What `handsEveryFillToClosureInPlaceOfCall(at:leadingToPlaceOf:in:)` answered, by call and library.
	private var handsEveryFillByCall = [Int: [TypeDescription?: Bool]]()

	/// The groups of levels the module's calls reach, each once, and the calls that reach each.
	private var groups = [(facts: LibraryLevelGroup, calls: CallsOfLibraryLevelGroup)]()
	private var indexByGroup = [LibraryLevelGroup: Int]()

	/// The labels of the wrappers that are not `Sendable` which a library beneath a called one receives only if available and hands
	/// its places.
	private(set) var labelsReceivedByInnerLibraries = Set<String>()

	/// The labels some type the module builds receives.
	private let labelsRead: Set<String>
	/// Whether the bodies are of libraries and roots, whose places can be refused for a value they lose
	/// (`noteValuesLost(reading:inPlaceOf:returning:in:)`). A public mock gives its places what SafeDI 2.4.6 gives them.
	private let notesValuesLost: Bool
	/// What the `Sendable` levels of the libraries lead to in every order of the properties, each worked out once.
	private var levelsInEveryOrder = [SeamSignature.ScopeEnum.Key: LevelsInEveryOrder]()
	/// The module's types that read each label from above, worked out where `levelsInEveryOrder` needs them.
	private var typesReadingFromAbove: TypesReadingFromAbove?
	/// The labels some type the module builds receives as a lazy wrapper.
	private let labelsReadAsLazyWrappers: Set<String>

	/// The paths to the places of the libraries that the module calls.
	private var placePaths = LibraryPlacePaths()

	/// The position of each of the module's declarations as a walk from its roots first reaches it
	/// (`positionsAsFirstReached(in:)`), by the declaration.
	private var positionsAsFirstReached = [Int]()

	private struct MockConstructionKey: Hashable {
		/// The type's record, which the module's declarations hold while the bodies are made.
		let record: ObjectIdentifier
		let construction: TypeFactsConstruction
		/// Whether its type's own mock builds it, which for what fills a place depends on the place's type.
		let usesHandWrittenMock: Bool
		let isBuiltInFill: Bool
	}

	/// How a mock builds each type, but for the type a property asks for: made at the first call of a type and asked by key
	/// alone, so a type's arguments and children are read once, however many properties build it.
	private var mockConstructions = [MockConstructionKey: TypeBody.MockConstruction]()

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
		/// Whether the type holds a name that the module’s own type hides, which is written like that type’s own.
		var holdsHiddenName = false
	}

	/// Whether the bodies are read for the first time. They are then thrown away and made again if a library's own root lacks a level.
	private let isMadeAgainWhereRootLacksLevel: Bool
	/// The levels that a root lacks only since the types of its loops form levels themselves: nothing read before said so.
	private var levelsLackedAnew = Set<TypeBody.Level>()
	/// The libraries that some way into a loop hands too few levels of, which the loop's types make where they need one.
	private let librariesMakingLevels: Set<TypeDescription>
	/// The levels of a library's own type that no root holds. Of any other the caller holds one that a type of the loop reads, so
	/// none is made there that leaves out a value its members take, unless `levelsLeftEmpty` names it.
	private let ownLevelsLacking: Set<SeamSignature.ScopeEnum.Key>
	/// The levels that a fill of another library's place reads and the library's caller hands no way to there: the fill's type
	/// reads its `Sendable` level in their place. So does a type of a mock that takes no plain builder for the place.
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
	/// `TypeBody.Library.plainLevels(readingFromAbove:among:)`, by what it is asked.
	private var levelsReadingFromAbove = [ReadFromAbove: Set<SeamSignature.ScopeEnum.Key>]()
	/// `TypeBody.Library.casesOfPlainLevels()`, by the library.
	private var casesOfPlainLevels = [TypeDescription: [SeamSignature.HoleType: [TypeBody.Library.PlainCase]]]()
	/// `TypeBody.Library.levels(readingFromAbove:among:)`, by the library and the label.
	private var levelsReadingThroughLibraries = [TypeDescription: [String: Set<SeamSignature.ScopeEnum.Key>]]()
	/// `TypeBody.Library.casesOnWaysToPlaces()`, by the library.
	private var casesOnWaysToPlaces = [TypeDescription: [TypeBody.Library.CaseOnWay]]()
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

	/// Which declarations lead to an open place of a library's own tree; `nil` where no root is a library's.
	private var waysToPlaces: WaysToPlaces?
	/// Each library whose own tree a root builds.
	private(set) var libraries = [TypeDescription: TypeBody.Library]()
	/// The places inside a public mock’s fills, until its bodies are all bound.
	private var readersInFills = ReadersInFills()
	/// The hole types of the places built only if available that a later round of a loop finds empty, whatever the library’s caller
	/// builds for them, by the library.
	private(set) var holeTypesEmptyInLaterRounds = [TypeDescription: Set<SeamSignature.HoleType>]()
	private var indexByValue = [TypeBody.ReadValue: Int32]()
	/// By library.
	private var typesOfHeldLevels = [TypeDescription: TypesOfHeldLevels]()
	private var indexBySpelling = [Spelling: Int32]()

	/// Where a body binds a label: its items, in build order, then what it is forwarded.
	enum Binding {
		case item(Int32)
		case forwarded(Int32)
	}

	/// What a body being added holds until its reads are settled.
	private struct Unsettled {
		var bindingsByLabel = [String: [Binding]]()
		/// The bindings of each label the body binds more than once, by each property that a read of them may ask for. A mock
		/// root binds a label once for each type its types ask for, so a read that tried them all would grow with those types.
		/// At most three elements for each binding.
		var bindingsByProperty = [Property: [Binding]]()
		/// The reads of what the type instantiates and nothing in the module builds, by label. A mock takes these values.
		var readsOfTakenValues = [String: Int]()
		var rowByValue = [Int32: Int32]()
		var callers = [(body: Int, call: Int)]()
		/// Whether a call of another library's initializer is handed the level the body builds.
		var isHandedToLibraryCall = false

		/// Names each item by its position after `count` more stand before the first.
		mutating func moveItems(by count: Int32) {
			func moved(_ bindings: [Binding]) -> [Binding] {
				bindings.map { binding in
					switch binding {
					case let .item(item): .item(item + count)
					case .forwarded: binding
					}
				}
			}
			bindingsByLabel = bindingsByLabel.mapValues(moved)
			bindingsByProperty = bindingsByProperty.mapValues(moved)
		}
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, isBuiltInFill: Bool = false, boundByRoot: TypeBody.RootBindings = TypeBody.RootBindings(), library: TypeDescription? = nil, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
		var mockConstruction = declarations.forMockGeneration && !isRoot ? mockConstruction(of: declaration, isBuiltInFill: isBuiltInFill, in: declarations) : TypeBody.MockConstruction()
		if mockConstruction.override == .closureInPlaceOfCall, !handsEveryFillToClosureInPlaceOfCall(at: declaration, leadingToPlaceOf: library, in: declarations) {
			mockConstruction.override = .none
		}
		let key = Key.type(ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot, form: MockForm(mockConstruction, isBuiltInFill: isBuiltInFill), library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot, isBuiltInFill: isBuiltInFill, kind: !isRoot && scope.calledBuilders != nil ? .libraryCall : .type, mockConstruction: mockConstruction, boundByRoot: boundByRoot, leadsToPlaceOf: library))
			pending.append((index, declaration))
			return index
		}
	}

	/// The index of the body of `level`, which the call made at `declaration` reaches: that of the first call that gives the
	/// level's group the same facts. In a mock, everything beneath a call's level is built in a fill.
	private mutating func index(ofLevel level: LibraryLevel, inCall declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, library: TypeDescription?, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let group = placesByCall[declaration]?.groupByLevel[library]?[level] ?? -1
		let key = Key.level(level, group: group, isSendable: isSendable, library: library)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let scope = declarations.graph.nodes[declaration].scope
			let index = bodies.count
			indexByKey[key] = Int32(index)
			var body = TypeBody(scope: scope, isSendable: isSendable, isRoot: false, isBuiltInFill: declarations.forMockGeneration, kind: .level(level.key), leadsToPlaceOf: library)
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

	/// Whether a mock builds `node`, no root, with its type’s own mock.
	private static func usesHandWrittenMock(_ node: TypeFactsDeclaration) -> Bool {
		switch TypeFactsGraph.construction(of: node, forMockGeneration: true) {
		case .handWrittenMock: true
		case .fill: TypeFactsGraph.isBuiltByHandWrittenMock(node)
		case .initializer, .seamCall, .publicMockCall, .constructionFunction: false
		}
	}

	/// How a mock builds `declaration`, no root. A type is configured where it builds another type or its construction takes
	/// a field of its configuration.
	/// - Parameter isBuiltInFill: Whether a fill of a call builds it, where no overrides reach: its defaults are its
	///   function's own.
	private mutating func mockConstruction(of declaration: Int, isBuiltInFill: Bool, in declarations: TypeFactsModuleDeclarations) -> TypeBody.MockConstruction {
		let node = declarations.graph.nodes[declaration]
		let construction = TypeFactsGraph.construction(of: node, forMockGeneration: true)
		let usesHandWrittenMock = Self.usesHandWrittenMock(node)
		let key = MockConstructionKey(record: ObjectIdentifier(node.scope.identity), construction: construction, usesHandWrittenMock: usesHandWrittenMock, isBuiltInFill: isBuiltInFill)
		var mockConstruction = TypeBody.MockConstruction()
		if let found = mockConstructions[key] {
			mockConstruction = found
		} else {
			mockConstruction.usesHandWrittenMock = usesHandWrittenMock
			if let call = node.scope.publicMockCall {
				// What a fill builds takes no overrides, as in SafeDI 2.4.6: where a loop runs through a public mock's fill, the
				// call of its second round hands that mock none (item 150 of the 2.4.8 list).
				if !isBuiltInFill {
					mockConstruction.override = call.takesOverrides ? .overridesOfCalledMock : .closureInPlaceOfCall
				}
			} else {
				// No configuration reaches what a fill builds: its function's own defaults are its defaults, as in SafeDI 2.4.6.
				if !isBuiltInFill {
					mockConstruction.fieldArguments = NodeRecords.mockConfigurationFieldArguments(of: node.scope.instantiable, builtBy: construction)
					let hasConfiguration = !mockConstruction.fieldArguments.isEmpty || declarations.graph.edges(from: declaration).contains { child in
						let child = declarations.graph.nodes[Int(child)]
						return child.key.leaf == .none && !child.scope.isUnavailableDependency
					}
					mockConstruction.override = hasConfiguration ? .configuration : .closure
				}
			}
			mockConstructions[key] = mockConstruction
		}
		switch mockConstruction.override {
		case .closure, .closureInPlaceOfCall:
			mockConstruction.returnPropertyType(of: node)
		case .none, .configuration, .overridesOfCalledMock:
			break
		}
		return mockConstruction
	}

	/// Whether a closure that takes the place of the call `declaration`, of a public mock that takes no overrides, can be
	/// handed a function over each fill of the call: where each builder the call fills has one place. A mock that publishes
	/// a place of the called mock's, `library`, has no function to hand for a builder it doesn't fill.
	private mutating func handsEveryFillToClosureInPlaceOfCall(at declaration: Int, leadingToPlaceOf library: TypeDescription?, in declarations: TypeFactsModuleDeclarations) -> Bool {
		guard let calledBuilders = declarations.graph.nodes[declaration].scope.calledBuilders else { return true }
		if let answer = handsEveryFillByCall[declaration]?[library] {
			return answer
		}
		let places = placesOfCall(of: calledBuilders, at: declaration, in: declarations)
		// A place whose type can't be built here has no function to hand either.
		let unbuildableHoleTypes = Set(declarations.children(of: declaration).filter { declarations.graph.nodes[$0.declaration].scope.isUnavailableDependency }.compactMap(\.filledHole?.holeType))
		let answer = places.builders.allSatisfy { builder in
			guard !unbuildableHoleTypes.contains(builder.enumKey.holeType) else { return false }
			guard places.filledHoleTypes.contains(builder.enumKey.holeType) else { return library == nil }
			guard let scopeEnum = places.enumsByKey[builder.enumKey], scopeEnum.cases.count == 1 else { return false }
			return places.fill(of: scopeEnum.cases[0]) != nil
		}
		handsEveryFillByCall[declaration, default: [:]][library] = answer
		return answer
	}

	/// Leaves the calls out whose fills take something of the called module's that the called mock doesn't take itself, or a
	/// level that the called module hands on: no closure in place of such a call can be handed a function over the fill.
	/// What a place offers and its fill takes nothing of doesn't matter. A place
	/// that the mock publishes itself doesn't either where the fill is `@Sendable`. A fill that leads back to the call takes
	/// what it reads of the call's caller as a parameter, which differs from round to round, so it is no function over the
	/// place alone. What only public mocks that the fill calls receive is no parameter of it.
	///
	/// The work grows with the calls of the bodies and what the fills of the calls take.
	private mutating func leaveOutClosuresInPlaceOfCallsMissingValues() {
		guard bodies.contains(where: { $0.mockConstruction.override == .closureInPlaceOfCall }) else { return }
		// The calls of one public mock count as one, a thread-safe one and one inside a fill too.
		var callByScope = [ObjectIdentifier: Int]()
		let nodes = bodies.indices.map { index in
			if case .libraryCall = bodies[index].kind {
				let scope = ObjectIdentifier(bodies[index].scope.identity)
				let call = callByScope[scope] ?? index
				callByScope[scope] = call
				return call
			} else {
				return index
			}
		}
		var arrows = [Set<Int>](repeating: [], count: bodies.count)
		for (index, body) in bodies.enumerated() {
			arrows[nodes[index]].formUnion(body.calls.map { nodes[Int($0.body)] })
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var steps = bodies.reduce(0) { $0 + 1 + $1.calls.count }
		for index in bodies.indices where bodies[index].mockConstruction.override == .closureInPlaceOfCall {
			let body = bodies[index]
			let labelsOfBuilders = Set(body.builderArguments.map(\.label))
			let parameters = Dictionary((body.scope.instantiable.mockInitializer?.arguments ?? []).filter { !labelsOfBuilders.contains($0.innerLabel) }.map { ($0.innerLabel, $0.typeDescription) }, uniquingKeysWith: { first, _ in first })
			let handsEveryValue = body.calls.allSatisfy { made in
				let level = bodies[Int(made.body)]
				steps += level.calls.reduce(1) { $0 + $1.answers.count }
				let handsPublishedPlace = if case let .level(key) = level.kind, key.isSendable {
					true
				} else {
					false
				}
				let leadsBackToCall = loops[Int(made.body)] == loops[nodes[index]]
				return level.calls.flatMap(\.answers).allSatisfy { answer in
					switch answer {
					case let .field(member, field):
						let field = level.members[Int(member)].fields[Int(field)]
						return parameters[field.label] == field.typeDescription
					case let .row(row):
						// A builder for a place that the mock publishes is the same in every round. A value that only an override can
						// give is none that the call's caller has.
						let value = values[Int(level.rows[Int(row)].value)]
						return !leadsBackToCall || !level.rows[Int(row)].readers.contains(.receivingButByCalledMock) || value.level != nil || value.isGivenOnlyByOverride || value.passesUnprovided
					case let .level(use):
						// A place that the mock publishes itself: a `@Sendable` fill reads the mock's own builder for it, as in
						// 2.4.6, which hands a plain fill that builder at the call.
						return handsPublishedPlace && level.levelUses[Int(use)].rowReadThroughMembersWithoutValues != nil
					case .nothing, .item, .made, .forwarded, .handed, .notBoundYet:
						// A level binds nothing of its own by a label, so what it finds nowhere is `nil`.
						return answer == .nothing
					}
				}
			}
			if !handsEveryValue {
				bodies[index].mockConstruction.override = .none
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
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
	private mutating func read(_ property: Property, onlyIfAvailable: Bool, isUnprovided: Bool = false, isInSendableFunction: Bool = false, at spot: Int, for dependency: Int32) -> TypeBody.Read {
		let unwrapped = property.asUnwrappedProperty
		let valueIndex = index(of: TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional, isUnprovidedInSendableFunction: isUnprovided && isInSendableFunction, isGivenOnlyByOverride: isUnprovided))
		return TypeBody.Read(spot: Int32(spot), value: valueIndex, spelling: index(ofSpelling: unwrapped, of: valueIndex), isRequired: !onlyIfAvailable, isUnprovided: isUnprovided, dependency: dependency)
	}

	/// The index of `property`, its type unwrapped, among the spellings of the value of the index `value`.
	private mutating func index(ofSpelling property: Property, of value: Int32) -> Int32 {
		let spelling = Spelling(value: value, type: property.typeDescription.asSource, holdsHiddenName: property.typeDescription.holdsHiddenName)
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
		let count = values.count
		let index = index(of: TypeBody.ReadValue(level: level, type: libraries[library]?.type(of: level, sharing: &typesOfHeldLevels[library, default: TypesOfHeldLevels()]) ?? level.keys[0].seamType))
		if values.count > count, level.keys.count > 1 {
			GenerationWork.record(1, by: .makingLevelsHoldingOthers)
		}
		return index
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
	/// anew is no loss, also where a type of a library that the way leads through declares it. Nor is one that no type of the
	/// module’s trees receives: the loop hands it on for the app alone, and most apps read none, so refusing the library would
	/// refuse apps that are right. Nor is one that the signature lists as lost at a place of the hole type: the app that reads
	/// it there is refused, and any other is right.
	private mutating func noteValuesLost(reading member: TypeBody.LevelStep, inPlaceOf plainMember: TypeBody.LevelStep?, returning returned: TypeBody.Level?, in library: TypeBody.Library) {
		let holeType = member.scopeEnum.key.holeType
		guard let plainMember, holeTypesReadWithoutValues[library.type]?.contains(holeType) != true else { return }
		let labelsTaken = Set((member.scopeEnum.cases[member.position].values?.fields ?? []).map(\.property.label))
		for field in plainMember.scopeEnum.cases[plainMember.position].values?.fields ?? [] where labelsRead.contains(field.property.label) && !labelsTaken.contains(field.property.label) {
			let labelsRefused = labelsRefusedByHoleType[library.type] ?? library.labelsRefusedByHoleType()
			labelsRefusedByHoleType[library.type] = labelsRefused
			guard labelsRefused[holeType]?.contains(field.property.label) != true else { continue }
			if let returned, let levelReturned = returned.keys.last {
				let read = ReadFromAbove(library: library.type, holeType: holeType, label: field.property.label)
				let cases = casesOfPlainLevels[library.type] ?? library.casesOfPlainLevels()
				casesOfPlainLevels[library.type] = cases
				let levels = levelsReadingFromAbove[read] ?? TypeBody.Library.plainLevels(readingFromAbove: read.label, among: cases[holeType] ?? [])
				levelsReadingFromAbove[read] = levels
				guard levels.contains(levelReturned) else { continue }
				// The libraries on the way are asked only about a value that the library’s own types would lose.
				let casesOnWays = casesOnWaysToPlaces[library.type] ?? library.casesOnWaysToPlaces()
				casesOnWaysToPlaces[library.type] = casesOnWays
				let levelsOnWays = levelsReadingThroughLibraries[library.type]?[read.label] ?? TypeBody.Library.levels(readingFromAbove: read.label, among: casesOnWays)
				levelsReadingThroughLibraries[library.type, default: [:]][read.label] = levelsOnWays
				guard library.isRead(through: returned, among: levelsOnWays) else { continue }
			}
			holeTypesReadWithoutValues[library.type, default: []].insert(holeType)
		}
	}

	/// A use, at the item `spot` of the type `body` builds, of the member of its library's enums for the property `label` that
	/// returns `returned`, or is the place where that is `nil`; `nil` where the type has no such member. The type's plain enum
	/// comes first, unless what the member returns goes on into a `@Sendable` function of the type's or no place hands the level.
	private mutating func levelUse(ofMemberFor label: String, returning returned: TypeBody.Level?, isInSendableFunction: Bool, holeType: SeamSignature.HoleType, at spot: Int32, for dependency: Int32, in body: inout TypeBody) -> TypeBody.LevelUse? {
		guard let type = body.library, let library = libraries[type] else { return nil }
		let describedType = library.describedType(ofBodyBuilding: body.scope.instantiable.concreteInstantiable, isRoot: body.isRoot)
		let readsSendableFirst = isInSendableFunction || levelsNoPlaceHands.contains(SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: false, describedType: describedType))
		for isSendable in [readsSendableFirst, !readsSendableFirst] {
			let key = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: isSendable, describedType: describedType)
			guard let member = library.member(returning: returned, for: label, of: key) else { continue }
			if notesValuesLost, isSendable, !body.scope.instantiable.dependencies[Int(dependency)].property.propertyType.isSendable {
				let plainKey = SeamSignature.ScopeEnum.Key(seamType: type, holeType: holeType, isSendable: false, describedType: describedType)
				noteValuesLost(reading: member, inPlaceOf: library.member(returning: returned, for: label, of: plainKey), returning: returned, in: library)
			}
			var use = TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [key]), of: type), member: member, spot: spot)
			// A member of the `Sendable` family takes what the library it leads to is forwarded, which the call of that library hands
			// it (`TypeBody.Level.forwarded`).
			for field in isSendable ? [] : member.scopeEnum.cases[member.position].values?.fields ?? [] {
				use.fields.append(Int32(body.reads.count))
				var read = read(field.memoType.map { Property(label: field.property.label, typeDescription: $0) } ?? field.property, onlyIfAvailable: field.property.typeDescription.isOptional, at: Int(spot), for: dependency)
				read.isHandedToPlace = true
				body.reads.append(read)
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
		// A member returns the type's own level alone, or in one level of the library whose place the type fills there.
		for start in max(1, returned.keys.count - 2)..<returned.keys.count where member == nil {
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
		let labelsHandedByLabel = library.labelsHandedByLabel[library.describedType(ofBodyBuilding: type, isRoot: isRoot)] ?? [:]
		var startingLast = library.propertiesStartingLast[type] ?? [:]
		/// The properties that start last though a child before them hands their label on.
		func propertiesHandedTooEarly(among children: [TypeFactsModuleDeclarations.Child]) -> Set<Property> {
			var labelsHandedBefore = Set<String>()
			var handedTooEarly = Set<Property>()
			for child in children {
				guard let property = declarations.graph.nodes[child.declaration].property, child.filledHole == nil else { continue }
				if labelsHandedBefore.contains(property.label), startingLast[property] != nil {
					handedTooEarly.insert(property)
				}
				labelsHandedBefore.formUnion(labelsHandedByLabel[property.label] ?? [])
			}
			return handedTooEarly
		}
		var children = declarations.children(of: declaration, startingAfterSiblings: startingLast)
		var handedTooEarly = propertiesHandedTooEarly(among: children)
		// Each further round starts at least one of the type's properties with its siblings again, so there are at most as
		// many as `startingLast` holds.
		while !handedTooEarly.isEmpty {
			for property in handedTooEarly {
				startingLast[property] = nil
			}
			GenerationWork.record(children.count, by: .bindingTypeBodies)
			children = declarations.children(of: declaration, startingAfterSiblings: startingLast)
			handedTooEarly = propertiesHandedTooEarly(among: children)
		}
		return children
	}

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, closuresOfTakenValues: [Property: ClosuresOfTakenValue], buildersOfFillPlaces: [Property: BuildersOfFillPlace], placesOfInlineMocks: Set<SeamSignature.HoleType>, declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
		bodies[index].declaration = Int32(declaration)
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
			Self.children(of: declaration, boundBy: body, in: declarations)
		}
		// A mock root may bind the label of its own dependency a second time, as another type, for the types beneath it.
		let bindsForTypesBeneath = declarations.forMockGeneration && body.isRoot
		let propertiesOfChildren = bindsForTypesBeneath
			? Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			: []
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		if !closuresOfTakenValues.isEmpty || !buildersOfFillPlaces.isEmpty, !body.isRoot {
			let built = Set(children.compactMap { declarations.graph.nodes[$0.declaration].property })
			for (position, dependency) in instantiable.dependencies.enumerated() where dependency.isInstantiated && !built.contains(dependency.property) {
				let builder = body.isBuiltInFill ? buildersOfFillPlaces[dependency.property].map { body.isSendable ? $0.sendable : $0.plain } : nil
				guard let closure = builder ?? closuresOfTakenValues[dependency.property].map({ body.isSendable ? $0.sendable : $0.plain }) else { continue }
				bound.insert(dependency.property)
				let spot = body.items.count
				body.items.append(TypeBody.Item(property: dependency.property, kind: .evaluated(of: closure, read: Int32(body.reads.count), isBuilder: builder != nil), dependency: Int32(position), loop: -1))
				body.reads.append(read(closure, onlyIfAvailable: false, at: spot, for: Int32(position)))
			}
		}
		for child in children where child.filledHole == nil {
			let node = declarations.graph.nodes[child.declaration]
			if node.key.leaf == .none {
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: node, buildingMock: declarations.forMockGeneration))
			}
			guard let property = node.property, bound.insert(property).inserted else { continue }
			// A mock root builds what types beneath it receive too, which is no dependency of its own type.
			var labeled = dependencyByLabel[property.label]
			if bindsForTypesBeneath, let position = labeled, instantiable.dependencies[Int(position)].property != property, propertiesOfChildren.contains(instantiable.dependencies[Int(position)].property) {
				labeled = nil
			}
			guard let dependency = labeled ?? (bindsForTypesBeneath ? Int32(instantiable.dependencies.count) : nil) else { continue }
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
				// A mock binds a place inside a fill to `nil` where no way into the fill hands the place’s level, as 2.4.6 does: what
				// `mock()` takes makes the first round’s value, and each later round of a loop has none. Handed on, the builder would
				// give a later round what the root’s tree holds and not what that round makes, and a `@Sendable` function couldn’t
				// capture it. The finished app fills the place in every round.
				let isLeftOut = declarations.forMockGeneration && body.isBuiltInFill && instantiable.dependencies[Int(dependency)].isInstantiatedOnlyIfAvailable && body.library.flatMap { libraries[$0] }?.handsLevelInFill(to: instantiable.concreteInstantiable, of: holeType) == false
				if !isLeftOut, let use = levelUse(ofMemberFor: property.label, returning: nil, isInSendableFunction: property.propertyType.isSendable, holeType: holeType, at: spot, for: dependency, in: &body) {
					if body.isBuiltInFill {
						readersInFills.append(index, readingPlaceOf: holeType)
					}
					body.items.append(TypeBody.Item(property: property, kind: .place(use: Int32(body.levelUses.count)), dependency: dependency, loop: loop))
					body.levelUses.append(use)
				} else {
					if isLeftOut {
						readersInFills.append(index, leavingOutPlaceOf: holeType)
					}
					body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
				}
			case .alias:
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential && !(node.isOnlyIfAvailableAlias && Self.isRename(property, toItself: fulfilling)), reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration && body.isRoot:
				// The root binds it from its overrides, with no item.
				body.declaresUnprovidedValue = true
			case .none where node.scope.isUnavailableDependency && declarations.forMockGeneration:
				// The root's overrides may hold what nothing builds.
				body.declaresUnprovidedValue = true
				var item = TypeBody.Item(property: property, kind: .alias(of: property, read: Int32(body.reads.count), isErased: false, reference: nil), dependency: dependency, loop: -1)
				item.mayBeBuiltByMock = body.isBuiltInFill && placesOfInlineMocks.contains(SeamSignature.HoleType(instantiatedType: instantiable.dependencies[Int(dependency)].asInstantiatedType.spelledCanonically, builtType: property.typeDescription.builtTypeOfWrapper.spelledCanonically))
				body.items.append(item)
				body.reads.append(read(property, onlyIfAvailable: true, isUnprovided: true, isInSendableFunction: body.isSendable, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, isBuiltInFill: body.isBuiltInFill, library: self.library(body.library, handing: child.declaration), pending: &pending)
				var item = TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential && bodies[called].mockConstruction.builtAs == nil), dependency: dependency, loop: loop)
				// A place is handed what the mock builds for the types beneath it as the value it always is, and what a type builds
				// again for itself, only if available, alike: a level's field names the value's type, not the type's own property.
				let isBuiltOnlyIfAvailable = declarations.forMockGeneration && property.propertyType.isConstant && labeled.map { instantiable.dependencies[Int($0)].isInstantiatedOnlyIfAvailable } ?? false
				// The mocked type may receive the label in another form, only if available, which declares no value.
				let isBuiltBesideOwnLabel = bindsForTypesBeneath && labeled.map { !instantiable.dependencies[Int($0)].declares(property) } ?? false
				item.isNeverNil = body.library != nil && (bindsForTypesBeneath && labeled == nil || isBuiltBesideOwnLabel || isBuiltOnlyIfAvailable)
				body.items.append(item)
				// A mock calls one function for a type of a loop from outside the loop and around it, and hands both alike. In a
				// library type's initializer a plain way reads the plain builder (`SeamDeclarationGraph`'s edges for the plain copy
				// of a loop's function). Item 132 of the 2.4.8 list gives mocks that rule too.
				let isInLoopWithSendableWay = declarations.forMockGeneration
					? waysToPlaces?.isInLoopWithSendableWay(child.declaration) == true
					: waysToPlaces?.isInLoopWithSendableWay(from: declaration, to: child.declaration) == true
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called), isInLoopWithSendableWay: isInLoopWithSendableWay, isInLoop: waysToPlaces?.isInLoop(typeBuiltBy: declaration, making: child.declaration) == true))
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
		if declarations.forMockGeneration, body.library != nil {
			let positions = body.placesOfChildren.isEmpty
				? Dictionary(declarations.children(of: declaration).enumerated().compactMap { position, child in declarations.graph.nodes[child.declaration].property.map { ($0, position) } }, uniquingKeysWith: { first, _ in first })
				: body.placesOfChildren.mapValues { Int($0.inlinePosition) }
			// A child without a position comes last, as it is built (`children(of:boundBy:in:)`).
			body.reorderedCalls = body.calls.indices.sorted { [body] in
				(positions[body.items[Int(body.calls[$0].spot)].property] ?? .max, $0) < (positions[body.items[Int(body.calls[$1].spot)].property] ?? .max, $1)
			}
		}
		if bindsForTypesBeneath {
			for (spot, item) in body.items.enumerated() {
				let dependency = Int(item.dependency)
				if !instantiable.dependencies.indices.contains(dependency) || !instantiable.dependencies[dependency].declares(item.property) {
					body.items[spot].origin = .madeForTypesBeneath
				}
			}
		}
		var lastMemberByLoop = [Int32: Int]()
		for (spot, item) in body.items.enumerated() where item.loop >= 0 {
			if let last = lastMemberByLoop.updateValue(spot, forKey: item.loop) {
				body.items[last].nextInLoop = Int32(spot)
			}
		}
		if !body.isRoot {
			try readInitializerArguments(of: &body, binding: bound, forMockGeneration: declarations.forMockGeneration)
		}
		GenerationWork.record(1 + body.items.count + body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// The children of `declaration` in the order `body` builds them: the declarations' own, or, for a mock root, that of its
	/// world.
	private static func children(of declaration: Int, boundBy body: TypeBody, in declarations: TypeFactsModuleDeclarations) -> [TypeFactsModuleDeclarations.Child] {
		let children = declarations.children(of: declaration)
		guard !body.placesOfChildren.isEmpty else { return children }
		return children.map { child in
			(child: child, place: declarations.graph.nodes[child.declaration].property.flatMap { body.placesOfChildren[$0] } ?? TypeBody.ChildPlace(position: children.count, loop: -1, inlinePosition: Int32(children.count)))
		}
		.enumerated()
		.sorted { ($0.element.place.position, $0.offset) < ($1.element.place.position, $1.offset) }
		.map { TypeFactsModuleDeclarations.Child(declaration: $0.element.child.declaration, loop: $0.element.place.loop, filledHole: $0.element.child.filledHole) }
	}

	/// Reads what the initializer of `body`'s type is handed from above, and spells the rest of its arguments.
	private mutating func readInitializerArguments(of body: inout TypeBody, binding bound: Set<Property> = [], forMockGeneration: Bool = false) throws {
		let instantiable = body.scope.instantiable
		guard let initializer = body.constructionFunction else { return }
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		let arguments: [(argument: CallArgument, dependency: Dependency?)] = if forMockGeneration {
			initializer.createMockArguments(given: instantiable.dependencies)
		} else {
			try initializer.createInitializerArguments(given: instantiable.dependencies).map { (argument: $0.argument, dependency: $0.dependency) }
		}
		for (argument, dependency) in arguments {
			guard let dependency else {
				body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
				continue
			}
			// What a mock's types instantiate and nothing in the module can build, the mock takes.
			let onlyIfAvailable: Bool? = switch dependency.source {
			case let .received(onlyIfAvailable):
				onlyIfAvailable
			case .instantiated:
				forMockGeneration && !bound.contains(dependency.property) ? false : nil
			case .aliased, .forwarded:
				nil
			}
			guard let onlyIfAvailable, let position = dependencyByLabel[dependency.property.label] else {
				body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.source.spelled))
				continue
			}
			body.arguments.append(.read(label: argument.label.spelledAsArgumentLabel, read: Int32(body.reads.count)))
			body.reads.append(read(dependency.property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: position))
		}
	}

	/// Binds a call of another module's library type, or of its public mock: one item for each builder the call passes, in
	/// place order, which calls the function of the builder's level, then the parameters of the tier the call reaches, read
	/// from above.
	private mutating func bindLibraryCall(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, pending: inout [(body: Int, declaration: Int)]) throws {
		var body = bodies[index]
		// Only a scope that makes a call is a call's body (`index(of:in:isSendable:isRoot:isBuiltInFill:boundByRoot:library:pending:)`).
		guard let calledBuilders = body.scope.calledBuilders else { return }
		var places = placesOfCall(of: calledBuilders, at: declaration, in: declarations)
		// The label of the `@Sendable` builder that the called mock reads instead of each plain builder it reads nothing from.
		let sendableLabelByUnreadPlainLabel = body.scope.publicMockCall?.sendableLabelByUnreadPlainLabel ?? [:]
		var labelsPassedOn = Set(body.scope.publicMockCall.map(\.passedUpBuilders)?.map(\.label) ?? calledBuilders.builders.filter { !places.filledHoleTypes.contains($0.enumKey.holeType) }.map(\.label))
		if body.library != nil {
			// A public mock's own levels hold the unread plain builder's level too, so its caller hands that one, as for a builder
			// that is read. No function of this module could build it: the place may not be optional.
			labelsPassedOn.formUnion(sendableLabelByUnreadPlainLabel.keys)
		}
		// A builder of places this module fills with nothing, which an internal mock takes, is read from above.
		let labelsPassedUp = body.library == nil && body.scope.publicMockCall != nil ? labelsPassedOn.intersection(body.scope.instantiable.dependencies.map(\.property.label)) : []
		// A plain builder that the called mock reads nothing from is handed the `@Sendable` one `mock()` takes.
		let labelReadInPlace = body.library == nil ? sendableLabelByUnreadPlainLabel.filter { labelsPassedUp.contains($0.value) } : [:]
		if places.groupByLevel[body.library] == nil {
			// The library's own caller is handed the levels of what this module fills with nothing, and `mock()` those it takes.
			let builders = places.builders.filter { !labelsPassedUp.contains($0.label) && labelReadInPlace[$0.label] == nil && (body.library == nil || !labelsPassedOn.contains($0.label)) }
			places.groupByLevel[body.library] = try groupLevels(of: builders, passedBy: calledBuilders, at: declaration, in: declarations, library: body.library, places: places)
			placesByCall[declaration] = places
		}
		var spotByLabel = [String: Int32]()
		for builder in places.builders where !labelsPassedUp.contains(builder.label) && labelReadInPlace[builder.label] == nil {
			spotByLabel[builder.label] = Int32(body.items.count)
			if let library = body.library, labelsPassedOn.contains(builder.label) {
				// What this module fills with nothing, the library's own caller is handed the level of.
				libraries[library]?.read(calledBuilders.scopeEnums, ofCalledLibrary: builder.enumKey.seamType)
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
		if let calledMock = body.scope.publicMockCall == nil ? nil : body.scope.instantiable.mockInitializer {
			readArguments(of: calledMock, enumKeyByLabel: Dictionary(calledBuilders.builders.map { ($0.label, $0.enumKey) }, uniquingKeysWith: { first, _ in first }), spotByLabel: spotByLabel, labelsPassedUp: labelsPassedUp, labelReadInPlace: labelReadInPlace, in: &body)
		} else {
			try readInitializerArguments(of: &body)
			// Each builder is an item, in place order, which is not the initializer's.
			for builder in calledBuilders.builders {
				guard let spot = spotByLabel[builder.label] else { continue }
				body.builderArguments.append(TypeBody.BuilderArgument(position: body.arguments.count + body.builderArguments.count, label: builder.generatedOnlyArgumentLabel, enumKey: builder.enumKey, spot: spot))
			}
		}
		let labelsTakenInSendableClosures = Set((body.scope.seamCall?.parameters ?? []).filter { $0.deferral == .deferred(isSendable: true) }.map(\.property.label))
		for read in body.reads.indices where labelsTakenInSendableClosures.contains(values[Int(body.reads[read].value)].property.label) {
			body.reads[read].isInSendableClosure = true
		}
		if body.constructsActor {
			let labelsTakenInPlainClosures = Set((body.scope.seamCall?.parameters ?? []).filter { $0.deferral == .deferred(isSendable: false) }.map(\.property.label))
			for read in body.reads.indices where labelsTakenInPlainClosures.contains(values[Int(body.reads[read].value)].property.label) {
				body.reads[read].isInClosureSentToActor = true
			}
		}
		GenerationWork.record(1 + body.items.count + 2 * body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	/// Reads what the called tier of another module's public mock takes (`DependencyTreeGenerator.publicMockLeafInstantiable`):
	/// each value by its parameter's name, and each builder where the tier takes it. `labelReadInPlace` holds the label each
	/// plain builder that the called mock reads nothing from is read by (`PublicMockCall.sendableLabelByUnreadPlainLabel`).
	private mutating func readArguments(of calledMock: Initializer, enumKeyByLabel: [String: SeamSignature.ScopeEnum.Key], spotByLabel: [String: Int32], labelsPassedUp: Set<String>, labelReadInPlace: [String: String], in body: inout TypeBody) {
		let dependencies = body.scope.instantiable.dependencies
		let positionByLabel = Dictionary(dependencies.enumerated().map { ($1.property.label, $0) }, uniquingKeysWith: { first, _ in first })
		for argument in calledMock.arguments {
			if let spot = spotByLabel[argument.innerLabel], let enumKey = enumKeyByLabel[argument.innerLabel] {
				body.builderArguments.append(TypeBody.BuilderArgument(position: body.arguments.count + body.builderArguments.count, label: argument.label.spelledAsArgumentLabel, enumKey: enumKey, spot: spot))
			} else if let position = positionByLabel[labelReadInPlace[argument.innerLabel] ?? argument.innerLabel] {
				let onlyIfAvailable = switch dependencies[position].source {
				case let .received(onlyIfAvailable): onlyIfAvailable
				case .instantiated, .aliased, .forwarded: false
				}
				if dependencies[position].source == .forwarded {
					body.arguments.append(.bound(label: argument.label.spelledAsArgumentLabel, value: argument.innerLabel.spelledAsIdentifier))
				} else {
					let label = argument.label.spelledAsArgumentLabel
					var read = read(dependencies[position].property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: Int32(position))
					read.isReceivedByCalledMock = !labelsPassedUp.contains(dependencies[position].property.label)
					let index = Int32(body.reads.count)
					body.arguments.append(read.isReceivedByCalledMock ? .read(label: label, read: index) : .levelWithoutScope(label: label, read: index))
					body.reads.append(read)
				}
			}
		}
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
				body.fulfillers.formUnion(TypeFactsImports.fulfillers(of: declarations.graph.nodes[fill.declaration], buildingMock: declarations.forMockGeneration))
				called = [self.index(of: fill.declaration, in: declarations, isSendable: body.isSendable || fill.hole.property.propertyType.isSendable, isRoot: false, isBuiltInFill: declarations.forMockGeneration, library: library(body.library, handing: fill.declaration), pending: &pending)]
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
				boundByPublicMockRoot: caseFacts.fields.map(\.isBoundByPublicMockRoot),
				carriesSharedLazyValue: caseFacts.fields.map { enumCase.labelsOfSharedLazyValues.contains($0.property.label) },
				labelsPassingWrappers: caseFacts.labelsPassingWrappers,
				labelBeingMade: caseFacts.labelBeingMade,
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

	/// The group of each level the functions of `builders` form, which the call made at `declaration` passes: by the facts of
	/// the levels that lead back to one another, and of the groups they hold (`LibraryLevelGroup`). The work grows with the
	/// levels, the cases and the values the called type's file lists, and with the parameters of loops that the call adds to its groups.
	private mutating func groupLevels(of builders: [SeamSignature.Builder], passedBy calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations, library: TypeDescription?, places: CallPlaces) throws -> [LibraryLevel: Int] {
		var levels = builders.map { LibraryLevel(key: $0.enumKey, takesPlaceBuilder: false) }.uniqued()
		var indexByLevel = [LibraryLevel: Int]()
		for (index, level) in levels.enumerated() {
			indexByLevel[level] = index
		}
		var arrows = [Set<Int>]()
		var labelsHandedInLibrarysWrappers = Set<String>()
		let calledType = places.reach.calledType
		// A public mock builds `nil` at a place that its caller has nothing for.
		let libraryCall = declarations.graph.nodes[declaration].scope.seamCall
		var steps = 0
		var handsLazyWrappers = false
		while arrows.count < levels.count {
			let level = levels[arrows.count]
			var held = Set<Int>()
			for enumCase in places.enumsByKey[level.key]?.cases ?? [] {
				// The first is enough, whichever a walk of the calls meets first: a place left unfilled because the module doesn't
				// list another keeps `nil`, so only a fault of SafeDI's leads here, which the message asks to be told of.
				if let libraryCall, !level.takesPlaceBuilder, level.levelsHeldAtPlaces.isEmpty, isLeftUnfilled(enumCase, by: libraryCall, places: places, steps: &steps) {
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
				handsLazyWrappers = handsLazyWrappers || fields.contains { $0.memoType != nil }
				steps += 1 + fields.count
			}
			arrows.append(held)
		}
		let components = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		// Only a value handed in a lazy wrapper is another one in a later round (`handedWrapper(of:inCallOf:isReachedAgain:)`).
		let areReachedAgain = handsLazyWrappers ? Self.levelsReachedAgain(of: arrows, in: components) : levels.map { _ in false }
		let labelsHandedOnInEveryRound = takesValuesFromOutsideLoops && areReachedAgain.contains(true)
			? Self.labelsHandedOnInEveryRound(among: levels.flatMap { places.enumsByKey[$0.key]?.cases ?? [] }, handedTo: libraryCall)
			: []
		takesSomeValueFromOutsideLoop = takesSomeValueFromOutsideLoop || !labelsHandedOnInEveryRound.isEmpty
		for (index, level) in levels.enumerated() {
			for enumCase in places.enumsByKey[level.key]?.cases ?? [] {
				for field in enumCase.values?.fields ?? [] where Self.handedWrapper(of: field, inCallOf: calledType, isReachedAgain: areReachedAgain[index], isHandedOnInEveryRound: labelsHandedOnInEveryRound.contains(field.property.label)) == .ofLibrarysValue {
					labelsHandedInLibrarysWrappers.insert(field.property.label)
				}
			}
		}
		var levelsByComponent = [[(level: LibraryLevel, isReachedAgain: Bool)]](repeating: [], count: components.count)
		for (index, component) in components.enumerated() {
			levelsByComponent[component].append((levels[index], areReachedAgain[index]))
		}
		var groupByLevel = [LibraryLevel: Int]()
		// A component comes after each one it leads to.
		for levels in levelsByComponent where !levels.isEmpty {
			var factsByLevel = [LibraryLevel: LibraryLevelFacts]()
			var loopParametersByLevel = [LibraryLevel: [Set<TypeBody.LoopParameter>]]()
			for (level, isReachedAgain) in levels {
				var loopParameters = [Set<TypeBody.LoopParameter>]()
				factsByLevel[level] = facts(of: level, isReachedAgain: isReachedAgain, in: calledBuilders, library: library, places: places, labelsHandedInLibrarysWrappers: labelsHandedInLibrarysWrappers, labelsHandedOnInEveryRound: labelsHandedOnInEveryRound, groupByLevel: groupByLevel, declarations: declarations, loopParameters: &loopParameters, steps: &steps)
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
			for (level, _) in levels {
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

	/// The facts of `level` as a call that passes `calledBuilders` reaches it, and what the call adds to the parameters of each of its cases
	/// (`TypeBody.Member.loopParameters`). A level it holds that has no group yet leads back to it.
	private func facts(of level: LibraryLevel, isReachedAgain: Bool, in calledBuilders: CalledBuilders, library: TypeDescription?, places: CallPlaces, labelsHandedInLibrarysWrappers: Set<String>, labelsHandedOnInEveryRound: Set<String>, groupByLevel: [LibraryLevel: Int], declarations: TypeFactsModuleDeclarations, loopParameters: inout [Set<TypeBody.LoopParameter>], steps: inout Int) -> LibraryLevelFacts? {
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
						usesHandWrittenMock: declarations.forMockGeneration && Self.usesHandWrittenMock(declarations.graph.nodes[filling.declaration]),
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
							if Self.passesWrappers(field, ofPlaceIn: level.key, inCallOf: calledType, isReachedAgain: isReachedAgain, isHandedOnInEveryRound: labelsHandedOnInEveryRound.contains(field.property.label)) {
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
					carrierUse: calledBuilders.carrierUse(ofEnum: scopeEnum, fields: fields),
					fields: fields.map { field in
						LibraryLevelFacts.Field(property: field.property, memoType: field.memoType, handedWrapper: Self.handedWrapper(of: field, inCallOf: calledType, isReachedAgain: isReachedAgain, isHandedOnInEveryRound: labelsHandedOnInEveryRound.contains(field.property.label)), isBoundByPublicMockRoot: field.isBoundByPublicMockRoot)
					},
					labelsPassingWrappers: labelsPassingWrappers.subtracting(labelsTakingWrappers),
					labelBeingMade: enumCase.labelBeingMade,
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
	///
	/// The called type hands on what its caller hands it, which in a later round of a loop in the library is the value of the
	/// library's type that opens it again. A value that every round hands on is the caller's in each of them, and in the calls of other
	/// libraries that it is handed to on the way.
	private static func handedWrapper(of field: SeamSignature.Hole.Field, inCallOf calledType: TypeDescription, isReachedAgain: Bool, isHandedOnInEveryRound: Bool) -> TypeBody.HandedWrapper? {
		guard let origin = field.seamParameterOrigin else { return nil }
		return if isHandedOnInEveryRound {
			.ofCallersValue
		} else if field.memoType == nil {
			nil
		} else {
			origin.seamType == calledType && !isReachedAgain ? .ofCallersValue : .ofLibrarysValue
		}
	}

	/// The labels of the parameters of `call` that each round of a loop in the library seems to hand on as the caller handed
	/// them, among `cases`, those of every level the call reaches: no level holds another declaration of the label. A level may
	/// tell of the value as a parameter of another library on the way, which the called library hands it to. The levels
	/// don’t tell of a type that declares one and opens the loop again, so whoever asks has to follow the values as well
	/// (`takesSomeValueFromOutsideLoop`).
	///
	/// Asked only for a value of the library’s type whose name a type of this module has too. There a type of this module may
	/// take the value as its own type, which the caller’s declaration has and the library’s doesn’t. A value of any other type
	/// is read from the library in a later round, whoever made it.
	private static func labelsHandedOnInEveryRound(among cases: [SeamSignature.ScopeEnum.Case], handedTo call: SeamCall?) -> Set<String> {
		var labels = Set<String>()
		var labelsDeclaredAgain = Set<String>()
		var steps = 0
		for enumCase in cases {
			let fields = enumCase.values?.fields ?? []
			let labelsBoundLater = enumCase.values?.labelsBoundLater ?? []
			steps += fields.count + labelsBoundLater.count
			labelsDeclaredAgain.formUnion(labelsBoundLater)
			for field in fields {
				if field.seamParameterOrigin == nil {
					labelsDeclaredAgain.insert(field.property.label)
				} else if field.memoType != nil, field.property.typeDescription.holdsHiddenName {
					labels.insert(field.property.label)
				}
			}
		}
		labels.subtract(labelsDeclaredAgain)
		if !labels.isEmpty {
			let parameters = call?.parameters ?? []
			steps += parameters.count
			labels.formIntersection(parameters.map(\.property.label))
		}
		GenerationWork.record(steps, by: .findingLibraryLevelsReachedAgain)
		return labels
	}

	/// Whether the library reaches each level more than once: the level is on a loop of the levels that `arrows` lead to, or
	/// beneath one. Each arrow is followed at most once.
	private static func levelsReachedAgain(of arrows: [Set<Int>], in components: [Int]) -> [Bool] {
		var steps = arrows.reduce(0) { $0 + $1.count }
		var areReachedAgain = arrows.map { _ in false }
		var toVisit = arrows.indices.flatMap { index in arrows[index].filter { components[$0] == components[index] } }
		while let index = toVisit.popLast() {
			guard !areReachedAgain[index] else { continue }
			areReachedAgain[index] = true
			steps += arrows[index].count
			toVisit += arrows[index]
		}
		GenerationWork.record(steps, by: .findingLibraryLevelsReachedAgain)
		return areReachedAgain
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

	/// The levels one of whose places gets a value, at the level itself or at one it holds: each other level hands the library
	/// `nil` at every place. One step for each call of a level.
	private func levelsGivingValues() -> Set<Int> {
		var levels = Set<Int>()
		var levelsHolding = [Int: [Int]]()
		var toVisit = [Int]()
		var steps = 0
		for index in bodies.indices where bodies[index].formsLevel {
			for call in bodies[index].calls {
				steps += 1
				if bodies[Int(call.body)].formsLevel {
					levelsHolding[Int(call.body), default: []].append(index)
				} else {
					toVisit.append(index)
				}
			}
		}
		while let level = toVisit.popLast() {
			guard levels.insert(level).inserted else { continue }
			toVisit += levelsHolding[level] ?? []
		}
		GenerationWork.record(steps, by: .comparingLibraryLevels)
		return levels
	}

	/// The hole types of the libraries’ places whose type a declaration may mean by a claim under the name of a module
	/// (`fulfillingAdditionalTypes: [(any Core.Window).self]`). Such a claim fills no place that a library writes as `Window`,
	/// since a claim and a place meet only where they are written alike. A level of such a place spells what it builds, so that
	/// Swift stops an app that has a `Window` itself, or sees another module’s, in place of leaving the place empty without a
	/// word.
	///
	/// A claim under another module’s name means another type where the module of the type that holds the place declares the
	/// place’s type itself, or neither depends on the module the claim names nor imports it. The name can also be that of a type
	/// around the claimed one, which means no place either. Read once for the module's bodies, and only where they call a
	/// library type.
	private func holeTypesClaimedUnderModuleNames() -> Set<SeamSignature.HoleType> {
		guard !placesByCall.isEmpty else { return [] }
		let namesByClaimedType: [TypeDescription: Set<String>] = instantiables.reduce(into: [:]) { names, entry in
			if entry.key != entry.value.concreteInstantiable, let type = entry.key.droppingOutermostType, let name = entry.key.outermostTypeName {
				names[type, default: []].insert(name.spelledWithoutBackticks)
			}
		}
		guard !namesByClaimedType.isEmpty else { return [] }
		var claimedHoleTypes = Set<SeamSignature.HoleType>()
		var moduleNamesByHoleType = [SeamSignature.HoleType: Set<String?>]()
		var modulesBeneath = DeclaredTypeNames.ModulesBeneath()
		for hole in placesByCall.values.lazy.flatMap(\.holes) {
			let type = hole.holeType.instantiatedType
			guard let names = namesByClaimedType[type] else { continue }
			let moduleName = hole.declaringModuleNames.first ?? instantiables[hole.ownerType]?.moduleName
			guard moduleNamesByHoleType[hole.holeType, default: []].insert(moduleName).inserted else { continue }
			if let moduleName, let typeName = type.outermostTypeName, !declaredTypeNames.moduleMayMean(typeName, declaredInOneOfModulesNamed: names, writtenInModuleNamed: moduleName, reading: &modulesBeneath) {
				continue
			} else {
				claimedHoleTypes.insert(hole.holeType)
			}
		}
		GenerationWork.record(modulesBeneath.stepCount, by: .comparingLibraryLevels)
		return claimedHoleTypes
	}

	/// Has each level read what its facts leave out through the call that reaches the most levels, whichever call its body was
	/// bound from: the order of the levels around it, the names spelled `@escaping`, how its result is spelled, and where what
	/// it hands is declared. What names its function is read through the call that reaches the fewest. One step for each value
	/// handed at each case of a level, and for each value in reach of each of the case's places.
	private mutating func readLevelsThroughWidestCalls(in declarations: TypeFactsModuleDeclarations) {
		let levelsGivingValues = levelsGivingValues()
		let holeTypesClaimedUnderModuleNames = holeTypesClaimedUnderModuleNames()
		var firstPositionByCall = [Int: Int32]()
		var positions = Int32(0)
		for reach in placesByCall.values.map(\.reach).sorted(by: { $0.isWider(than: $1) }) {
			firstPositionByCall[reach.declaration] = positions
			positions += Int32(reach.levelCount)
		}
		var steps = 0
		var typesOfHeldLevelsByCall = [Int: TypesOfHeldLevels]()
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
			let innermostHoleType = (levelsHeldAtPlaces.last.flatMap { places.enumsByKey[$0]?.key } ?? scopeEnum.key).holeType
			let spelledBuiltType = places.builtTypeByHoleType[innermostHoleType] ?? innermostHoleType.builtType
			let genericBuiltType = TypeDescription.simple(name: ReservedName.levelBuiltTypeName, generics: [])
			bodies[index].isGenericOverBuiltType = bodies[index].placeBuilder >= 0 || (!levelsGivingValues.contains(index) && !holeTypesClaimedUnderModuleNames.contains(innermostHoleType))
			let builtType: TypeDescription = if bodies[index].placeBuilder >= 0 {
				genericBuiltType
			} else if bodies[index].isGenericOverBuiltType {
				// Only a place that may stay empty gets no value.
				.optional(genericBuiltType)
			} else {
				spelledBuiltType
			}
			bodies[index].carrierType = typesOfHeldLevelsByCall[calls.widest.declaration, default: TypesOfHeldLevels()].type(of: ([key] + levelsHeldAtPlaces)[...], building: builtType) { places.enumsByKey[$0]?.type }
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
				if key.seamType != calls.widest.calledType {
					for (field, isParameter) in zip(fields, bodies[index].members[member].fieldsAreParameters) where isParameter && field.property.typeDescription.isOptional && field.property.propertyType.isNonSendableWrapper {
						labelsReceivedByInnerLibraries.insert(field.property.label)
					}
				}
			}
			for (member, loopParameters) in (calls.loopParametersByLevel[LibraryLevel(key: key, takesPlaceBuilder: bodies[index].placeBuilder >= 0, levelsHeldAtPlaces: levelsHeldAtPlaces)] ?? []).enumerated() where member < bodies[index].members.count {
				steps += loopParameters.count
				bodies[index].members[member].loopParameters = loopParameters
			}
		}
		GenerationWork.record(steps, by: .bindingTypeBodies)
		findLabelsDeclaredAboveInnerLibraries()
	}

	/// Notes, for each call of a library, which of `labelsReceivedByInnerLibraries` the called library's tree declares on some way
	/// to a place (`TypeBody.labelsDeclaredAboveInnerLibraries`). A library tells of each declaration there, whether the place is
	/// handed it or not and whether a loop makes it again, so a label that no way tells of is the caller's on every way.
	///
	/// Calls of one library tell the same, so its places are read once, and only in a module whose calls lead to a library that
	/// hands its places such a wrapper: one step for each label that the ways to each place tell of.
	private mutating func findLabelsDeclaredAboveInnerLibraries() {
		guard !labelsReceivedByInnerLibraries.isEmpty else { return }
		var steps = 0
		var labelsByLibrary = [TypeDescription: Set<String>]()
		for index in bodies.indices {
			guard case .libraryCall = bodies[index].kind, let calledBuilders = bodies[index].scope.calledBuilders else { continue }
			let library = bodies[index].scope.instantiable.concreteInstantiable
			if let labels = labelsByLibrary[library] {
				bodies[index].labelsDeclaredAboveInnerLibraries = labels
			} else {
				var labels = Set<String>()
				for hole in calledBuilders.holes {
					let labelsDeclared = hole.labelsDeclaredOnSomeWay
					steps += 1 + labelsDeclared.count
					labels.formUnion(labelsDeclared.intersection(labelsReceivedByInnerLibraries))
				}
				labelsByLibrary[library] = labels
				bodies[index].labelsDeclaredAboveInnerLibraries = labels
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

	/// The places of the library call `declaration`, found the first time they are asked for.
	private mutating func placesOfCall(of calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		if let places = placesByCall[declaration] {
			return places
		} else {
			let places = places(of: calledBuilders, at: declaration, in: declarations)
			placesByCall[declaration] = places
			return places
		}
	}

	/// What the levels of a call that passes `calledBuilders`, made at `declaration`, read of it: its enums, and the fill of
	/// each case it fills.
	private mutating func places(of calledBuilders: CalledBuilders, at declaration: Int, in declarations: TypeFactsModuleDeclarations) -> CallPlaces {
		var fillsBySite = [SeamSignature.Hole.Site: (declaration: Int, hole: SeamSignature.Hole)]()
		for child in declarations.children(of: declaration) {
			// What the module fills with nothing, the call holds, or hands on to the library's own caller.
			if let hole = child.filledHole, !declarations.graph.nodes[child.declaration].scope.isUnavailableDependency {
				fillsBySite[hole.site] = (child.declaration, hole)
			}
		}
		var builtTypeByHoleType = [SeamSignature.HoleType: TypeDescription]()
		for builder in calledBuilders.builders where builtTypeByHoleType[builder.enumKey.holeType] == nil {
			builtTypeByHoleType[builder.enumKey.holeType] = builder.parameterType.genericArgumentsOfThisAndEnclosingTypes.last ?? builder.enumKey.holeType.builtType
		}
		var positionByLevel = [SeamSignature.ScopeEnum.Key: Int32]()
		let builders = buildersInPlaceOrder(of: calledBuilders)
		let casesInPlaceOrder = casesInPlaceOrder(of: calledBuilders)
		var toVisit = Array(builders.map(\.enumKey).reversed())
		while let level = toVisit.popLast() {
			if positionByLevel[level] == nil {
				positionByLevel[level] = Int32(positionByLevel.count)
				let cases = calledBuilders.enumsByKey[level]?.cases ?? []
				toVisit += (casesInPlaceOrder[level] ?? Array(cases.indices)).flatMap { cases[$0].levelsHeld }.reversed()
			}
		}
		return CallPlaces(
			builders: builders,
			holes: calledBuilders.holes,
			enumsByKey: calledBuilders.enumsByKey,
			fillsBySite: fillsBySite,
			filledHoleTypes: Set(fillsBySite.values.map(\.hole.holeType)).union(declarations.graph.nodes[declaration].scope.seamCall?.holeTypesLeftNil ?? []),
			holeTypesLeadingToOpenPlaces: Set(fillsBySite.values.filter { waysToPlaces?.leadsToPlace[$0.declaration] == true }.map(\.hole.holeType)),
			builtTypeByHoleType: builtTypeByHoleType,
			casesInPlaceOrder: casesInPlaceOrder,
			positionByLevel: positionByLevel,
			levelsFilledInSendableFunctions: Self.levelsFilledInSendableFunctions(among: calledBuilders.scopeEnums),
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
			let path = placePaths.pathAsDeclared(to: hole, instantiables: instantiables)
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
	/// enum lists its cases as the type it describes declares their properties, and those of one property, one for each
	/// builder of the call that is filled, by the first place that the builder leads to beneath that call
	/// (`LevelsOfEveryHoleType.positionsOfRootEnumKeys(of:calledBy:instantiables:)`). A level that several ways lead to can
	/// have another first place here than there, and what follows the order a level calls its functions in (which place
	/// names a function that several reach, and which of two functions takes the plain name) follows this call’s places. So
	/// each run of such cases is ordered by the path to the first place each leads to, as the builders are
	/// (`buildersInPlaceOrder(of:)`). The library’s file lists each place on one route, which can lead through another call
	/// that fills the same builder with the same type, or reach that type with no call between: the case has that route’s
	/// path. The work grows with the routes the file lists, and only where some enum has such cases.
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
			let path = placePaths.pathAsDeclared(to: hole, instantiables: instantiables)
			steps += path.count
			let way = hole.wayOrderingPlaces
			var key: SeamSignature.ScopeEnum.Key? = way.rootKey
			for caseName in way.caseNames {
				steps += 1
				guard let level = key, let cases = calledBuilders.enumsByKey[level]?.cases else { break }
				if positionByName[level] == nil {
					steps += cases.count
					positionByName[level] = Dictionary(cases.enumerated().map { ($1.name, $0) }, uniquingKeysWith: { first, _ in first })
				}
				guard let position = positionByName[level]?[caseName] else { break }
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
				child.filledHole.map { (hole: $0, distance: $0.wayOrderingPlaces.declarationCount, offset: offset, declaration: child.declaration) }
			}
			let nearestDistances = places.reduce(into: [Int: Int]()) { $0[$1.declaration] = min($0[$1.declaration, default: $1.distance], $1.distance) }
			let fills = places.filter { nearestDistances[$0.declaration] == $0.distance }
				.map { (path: placePaths.pathAsDeclared(to: $0.hole, instantiables: instantiables), offset: $0.offset, declaration: $0.declaration) }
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

	/// Whether `property`, a rename of `fulfilling` only if available, has its label and its type, so that a type instantiated
	/// beneath the one that declares `property` reads `property` as `fulfilling`. Wrapped, the value would be one wrapper deeper
	/// in each round of a loop that leads back to the type, so such a rename takes the value as it is. Without
	/// `onlyIfAvailable`, SafeDI rejects it as one that renames nothing.
	private static func isRename(_ property: Property, toItself fulfilling: Property) -> Bool {
		property.label == fulfilling.label && property.typeDescription.unwrapped == fulfilling.typeDescription.unwrapped
	}

	/// The item a level's function, or a call's, binds for a member or a builder of `level`'s: a builder of what the member
	/// builds, `@Sendable` where the level is, which no read of a type's finds (`settleReads()`).
	private static func memberProperty(label: String, forming level: SeamSignature.ScopeEnum.Key) -> Property {
		let built = level.holeType.builtType
		return Property(label: label, typeDescription: .simple(name: level.isSendable ? "SendableInstantiator" : "Instantiator", generics: [built]))
	}

	// MARK: What a body reads from above

	/// Whether `read` is of a value that the body's type instantiates and nothing in the module builds, so `mock()` takes it.
	/// No other code than a mock's takes one.
	private func instantiatesUnbuilt(_ read: TypeBody.Read, in body: TypeBody, forMockGeneration: Bool) -> Bool {
		forMockGeneration && !body.isRoot && read.isRequired && body.scope.instantiable.dependencies[Int(read.dependency)].isInstantiated
	}

	/// Answers each read and each row, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required and gains each kind of reader once, and
	/// takes a more explicit spelling as often as its value has one, and each time asks every call of its body once.
	///
	/// - Parameter forMockGeneration: Whether the bodies are of mocks. There a type that needs a label from above in one form
	///   still hands what a mock's override gives in another to the type it calls to go on around a loop, so that the override
	///   reaches its reader in every round.
	private mutating func settleReads(forMockGeneration: Bool) {
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count)
		var changedRows = [(body: Int, row: Int32)]()
		// Rows of lazy wrappers, handed on once every row of a value is known (`besideInstance(_:ofBody:)`).
		var changedWrapperRows = [(body: Int, row: Int32)]()
		if forMockGeneration {
			takeValuesBesideLazyWrappers()
			readRenamesBesideReceives()
			readRenamesOfForwardedOptionals()
		}
		for index in bodies.indices {
			// A level's or a call's items are what its function hands a builder, which no read finds: a level's member hands
			// its fields instead (`lookUp(_:at:inLevel:)`).
			for (item, bound) in bodies[index].items.enumerated() where Self.bindsItems(bodies[index].kind) {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			for bindings in unsettled[index].bindingsByLabel.values where bindings.count > 1 {
				for binding in bindings {
					for property in properties(givenBy: binding, in: bodies[index]) {
						unsettled[index].bindingsByProperty[property, default: []].append(binding)
					}
				}
			}
			bodies[index].ownNames = Set(bodies[index].items.map(\.property).map(bodies[index].name(of:)) + bodies[index].forwarded.indices.map(bodies[index].boundName(ofForwarded:)))
			let dependencies = bodies[index].scope.instantiable.dependencies
			for (position, read) in bodies[index].reads.enumerated() where instantiatesUnbuilt(read, in: bodies[index], forMockGeneration: forMockGeneration) {
				unsettled[index].readsOfTakenValues[dependencies[Int(read.dependency)].property.label] = position
			}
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
		/// Whether the rows being handed are ones that only places of another module take, all others being answered.
		var answersPlacesAlone = false
		func noteChange(ofRow row: Int32, in index: Int) {
			if values[Int(bodies[index].rows[Int(row)].value)].property.propertyType.isLazilyInstantiated {
				changedWrapperRows.append((index, row))
			} else {
				changedRows.append((index, row))
			}
		}
		func addRow(of value: Int32, isRequired: Bool, readers: TypeBody.Readers, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index].rowByValue[value] = row
				bodies[index].rows.append(TypeBody.Row(value: value, spelling: spelling, isRequired: isRequired, readers: readers))
				noteChange(ofRow: row, in: index)
				return row
			}
			var changes = false
			if isRequired, !bodies[index].rows[Int(row)].isRequired {
				bodies[index].rows[Int(row)].isRequired = true
				changes = true
			}
			if !bodies[index].rows[Int(row)].readers.isSuperset(of: readers) {
				bodies[index].rows[Int(row)].readers.formUnion(readers)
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
		/// Whether the type of the body at `index` instantiates `value` only if available, where nothing in the module builds it.
		func isReadPastUnprovided(_ value: Int32, at spot: Int32, in index: Int, bindings: [Binding]) -> Bool {
			bindings.contains { binding in
				switch binding {
				case let .item(item):
					item != spot && Self.hidesNoDeclaration(bodies[index].items[Int(item)]) && Self.form(of: values[Int(value)], givenBy: bodies[index].items[Int(item)].property) != nil
				case .forwarded:
					false
				}
			}
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, readers: TypeBody.Readers, spelledAs spelling: Int32, in index: Int, fromHeldLevel: Bool = false) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			if let level = values[Int(value)].level {
				if let builder = bodies[index].positionByBuilder[level.keys[0]], level.keys.count == 1, !level.isReturnedByClosure {
					return (.forwarded(builder), [.exists, .isNotSendableWrapper])
				} else {
					return (.row(addRow(of: value, isRequired: isRequired, readers: readers, spelledAs: spelling, in: index)), [])
				}
			}
			let property = values[Int(value)].property
			var bindings = unsettled[index].bindingsByLabel[property.label] ?? []
			if bindings.count > 1 {
				bindings = unsettled[index].bindingsByProperty[property] ?? []
				lookUps += bindings.count
			}
			if forMockGeneration, !isRequired, case .level = bodies[index].kind, bodies[index].members.indices.contains(Int(spot)) {
				// `lookUp` goes through the member's fields.
				lookUps += bodies[index].members[Int(spot)].fields.count
			}
			let (answer, form) = switch bodies[index].kind {
			case .type, .libraryCall, .placeBuilder:
				// What a level's function takes for what its places hold (`placeBuilder`) makes no call and no read.
				lookUp(values[Int(value)], at: spot, isRequired: isRequired, in: bodies[index], bindings: bindings, readsPastUnbound: forMockGeneration && (isRequired || answersPlacesAlone))
			case .level:
				if !fromHeldLevel && Self.readsPlaceBeingBuilt(values[Int(value)], isRequired: isRequired, at: spot, inLevel: bodies[index])
					|| Self.readsValueBeingMade(values[Int(value)], isRequired: isRequired, at: spot, inLevel: bodies[index])
				{
					(TypeBody.Answer.nothing, ReadForm())
				} else {
					switch Self.lookUp(values[Int(value)], at: spot, inLevel: bodies[index]) {
					case (nil, _, isHidden: true) where forMockGeneration && !isRequired:
						(TypeBody.Answer.nothing, ReadForm())
					case let (answer, form, _):
						(answer, form)
					}
				}
			}
			if let answer {
				return (answer, form)
			} else if !isRequired, !values[Int(value)].isGivenOnlyByOverride, !values[Int(value)].passesUnprovided, isReadPastUnprovided(value, at: spot, in: index, bindings: bindings) {
				var past = values[Int(value)]
				past.passesUnprovided = true
				past.isUnprovidedInSendableFunction = bodies[index].isSendable
				return (.row(addRow(of: self.index(of: past), isRequired: false, readers: readers, spelledAs: spelling, in: index)), [])
			} else if !values[Int(value)].isGivenOnlyByOverride, !values[Int(value)].passesUnprovided, let taken = unsettled[index].readsOfTakenValues[values[Int(value)].property.label].map({ bodies[index].reads[$0] }), taken.value != value, let form = Self.form(of: values[Int(value)], givenBy: values[Int(taken.value)].property) {
				// The type declares the value, which hides every declaration further out, though a mock makes it above.
				return (.row(addRow(of: taken.value, isRequired: true, readers: .declaring, spelledAs: taken.spelling, in: index)), form)
			} else {
				return (.row(addRow(of: value, isRequired: isRequired, readers: readers, spelledAs: spelling, in: index)), [])
			}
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
			guard readsInstance else { return value }
			var read = wrapper
			read.isBesideInstance = true
			return index(of: read)
		}
		/// The value `value` where it leaves the levels of a library's call: what the caller declares gives it as any read's.
		func besideNoInstance(_ value: Int32) -> Int32 {
			var read = values[Int(value)]
			guard read.isBesideInstance || read.passesWrappers else { return value }
			read.isBesideInstance = false
			read.passesWrappers = false
			return index(of: read)
		}
		/// The value `value` where a fill's body hands it a level at a place whose field of its label passes wrappers.
		func pastWrappers(_ value: Int32) -> Int32 {
			var read = values[Int(value)]
			read.isBesideInstance = false
			read.passesWrappers = true
			return index(of: read)
		}
		func set(_ answer: TypeBody.Answer, _ form: ReadForm, atRow row: Int32, ofCall call: Int, of index: Int) {
			bodies[index].calls[call].set(answer, form, atRow: Int(row))
		}
		/// Answers the read `read` of the body `index`.
		func answer(read: Int, in index: Int) {
			let made = bodies[index].reads[read]
			let readers: TypeBody.Readers = if made.isUnprovided || instantiatesUnbuilt(made, in: bodies[index], forMockGeneration: forMockGeneration) {
				.declaring
			} else if forMockGeneration, !made.isReceivedByCalledMock {
				[.receiving, .receivingOutsideFills, .receivingButByCalledMock]
			} else {
				[.receiving, .receivingOutsideFills]
			}
			let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, readers: readers, spelledAs: made.spelling, in: index)
			bodies[index].reads[read].answer = answer
			bodies[index].reads[read].form = form
		}
		/// Answers the use `use` of a level by the body `index`.
		func answer(levelUse use: Int, in index: Int) {
			let (level, spot) = bodies[index].levelAndSpot(ofUse: use)
			bodies[index].levelUses[use].answer = answer(level, at: spot, isRequired: true, readers: [.receiving, .receivingOutsideFills], spelledAs: spelling(ofLevel: level), in: index).0
		}
		/// Whether some body hands on a function of a level that can't be `@Sendable`, for each level, by its index among the
		/// values, that a body hands on a function of.
		var functionOfLevelIsPlain = [Int32: Bool]()
		var waysByStart = [TypeBody.LevelWays.Start: TypeBody.LevelWays]()
		/// The plain levels made of a `Sendable` one, by where the ways to that one start: each is made once, however many uses it has.
		var plainLevelsByStart = [TypeBody.LevelWays.Start: [SeamSignature.ScopeEnum.Key: TypeBody.MadeLevel?]]()
		/// One entry for each level of a library's own root that a call hands on through fills, dropped when this function returns.
		var waysThroughFillsByLevel = [SeamSignature.ScopeEnum.Key: TypeBody.Library.WaysThroughFills]()
		func waysThroughFills(from key: SeamSignature.ScopeEnum.Key, in library: TypeBody.Library) -> TypeBody.Library.WaysThroughFills {
			if let ways = waysThroughFillsByLevel[key] {
				return ways
			} else {
				let ways = library.waysThroughFills(from: key)
				waysThroughFillsByLevel[key] = ways
				return ways
			}
		}
		struct LevelsOfBuiltTypesKey: Hashable {
			let body: Int
			let holeType: SeamSignature.HoleType
		}
		/// The `Sendable` levels of the types that a body builds, in the order of its calls, each with its ways once some level was
		/// asked for. Listing them for each level that the body asks for would take its calls times its levels.
		var levelsOfBuiltTypes = [LevelsOfBuiltTypesKey: [LevelOfBuiltType]]()
		struct LevelOfBuiltType {
			let key: SeamSignature.ScopeEnum.Key
			var ways: TypeBody.Library.WaysThroughFills?
		}
		/// The `Sendable` levels, of the library type `library`, for the types that the body `body` builds.
		func sendableLevels(ofTypesBuiltBy body: Int, holeType: SeamSignature.HoleType, in library: TypeBody.Library) -> [LevelOfBuiltType] {
			lookUps += bodies[body].calls.count
			var builtKeys = Set<SeamSignature.ScopeEnum.Key>()
			return bodies[body].calls.compactMap { call -> LevelOfBuiltType? in
				let builtBody = Int(call.body)
				guard case .type = bodies[builtBody].kind else { return nil }
				let builtKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: holeType, isSendable: true, describedType: bodies[builtBody].scope.instantiable.concreteInstantiable)
				guard library.enumsByKey[builtKey] != nil, builtKeys.insert(builtKey).inserted else { return nil }
				return LevelOfBuiltType(key: builtKey)
			}
		}
		/// The shortest way through fills from the level `key` to `level`, or to what its first `madeLevels` levels are made around.
		func wayThroughFills(from key: SeamSignature.ScopeEnum.Key, to level: TypeBody.Level, madeLevels: Int = 0, in library: TypeBody.Library) -> [TypeBody.LevelStep]? {
			waysThroughFills(from: key, in: library).way(to: madeLevels > 0 ? TypeBody.Level(keys: Array(level.keys[madeLevels...])) : level, in: library)
		}
		/// The way through fills from the level `key` to what the fewest outer levels of `level` are made around, and how many these are.
		func wayThroughFillsAroundFewestLevels(from key: SeamSignature.ScopeEnum.Key, to level: TypeBody.Level, in library: TypeBody.Library) -> (way: [TypeBody.LevelStep], madeLevels: Int)? {
			guard let madeLevels = waysThroughFills(from: key, in: library).fewestMadeLevels(of: level) else { return nil }
			return wayThroughFills(from: key, to: level, madeLevels: madeLevels, in: library).map { ($0, madeLevels) }
		}
		/// The ways to called libraries' own levels, by the level that each starts at, followed by the keys of the one it leads to. A
		/// question looks at every fill that goes on with the level, so asking it for each call would take the calls times the fills.
		var waysToLevelsOfCalledLibraries = [TypeBody.Level: [TypeBody.LevelStep]?]()
		func wayToLevelOfCalledLibrary(from key: SeamSignature.ScopeEnum.Key, to level: TypeBody.Level, in library: TypeBody.Library) -> [TypeBody.LevelStep]? {
			let question = TypeBody.Level(keys: [key] + level.keys)
			lookUps += 1
			if let way = waysToLevelsOfCalledLibraries[question] {
				return way
			} else {
				let way = wayThroughFills(from: key, to: TypeBody.Level(keys: level.keys), in: library)
				waysToLevelsOfCalledLibraries.updateValue(way, forKey: question)
				return way
			}
		}
		/// How the body `body` of a public mock's tree, the root's own or one that enters the loop of its item `item`, reads the
		/// plain level `level`, which the loop closes on, from what it is handed for its plain places alone: by members that take
		/// no values, or made around what the item's own member returns. A library's own root reads a level so, too, where no other
		/// way gives it one.
		func plainLevelUse(leadingTo level: TypeBody.Level, for item: TypeBody.Item, at spot: Int32, in body: inout TypeBody) -> TypeBody.LevelUse? {
			guard let type = body.library, let library = libraries[type], level.keys.count == 1, !level.keys[0].isSendable else { return nil }
			let ownKey = SeamSignature.ScopeEnum.Key(seamType: type, holeType: level.keys[0].holeType, isSendable: false, describedType: library.describedType(ofBodyBuilding: body.scope.instantiable.concreteInstantiable, isRoot: body.isRoot))
			if !body.isRoot {
				let start = TypeBody.LevelWays.Start(key: ownKey, leadsThroughFills: false)
				if let way = waysByStart[start, default: TypeBody.LevelWays(from: start)].way(to: level.keys[0], in: library), let last = way.last {
					return TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [ownKey]), of: type), member: last, way: way.dropLast(), spot: spot)
				}
			} else if let way = library.wayFromHandedLevel(ownKey, to: level.keys[0], for: item.property.label, sharing: &waysByStart), let last = way.last {
				return TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [ownKey]), of: type), member: last, way: way.dropLast(), spot: spot)
			}
			for returnedKey in library.levelsReturned(for: item.property.label, of: ownKey) {
				let start = TypeBody.LevelWays.Start(key: returnedKey, leadsThroughFills: false)
				if let madeLevel = library.level(level.keys[0], madeFrom: returnedKey, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)]),
				   var use = levelUse(ofMemberFor: item.property.label, returning: TypeBody.Level(keys: [returnedKey]), isInSendableFunction: false, holeType: ownKey.holeType, at: spot, for: item.dependency, in: &body)
				{
					use.made = madeLevel
					return use
				}
			}
			return nil
		}
		/// How the body `body` of a type in a public mock's loop reads the plain level `level`, for a call around the loop, from
		/// its own level of the `Sendable` family by members that take no values. Every level of one enum fills the same places,
		/// so a later round gets the `Sendable` builder whichever way leads there. `level` is the one whose member the call
		/// reads, never what that member returns: another property’s member can return a level of the same enum, which the
		/// caller of the mock fills with another builder.
		func sendableLevelUse(leadingTo level: TypeBody.Level, at spot: Int32, in body: TypeBody) -> TypeBody.LevelUse? {
			guard let type = body.library, let library = libraries[type], level.keys.count == 1 else { return nil }
			let ownKey = SeamSignature.ScopeEnum.Key(seamType: type, holeType: level.keys[0].holeType, isSendable: true, describedType: library.describedType(ofBodyBuilding: body.scope.instantiable.concreteInstantiable, isRoot: body.isRoot))
			let start = TypeBody.LevelWays.Start(key: ownKey, leadsThroughFills: false)
			return waysByStart[start, default: TypeBody.LevelWays(from: start)].way(to: level.keys[0], in: library).flatMap { way in
				way.last.map { TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [ownKey]), of: type), member: $0, way: way.dropLast(), spot: spot) }
			}
		}
		/// Whether what the body `body` of a public mock's tree is handed for the plain places of `level` has a member for its
		/// item `item`.
		func hasPlainMember(for item: TypeBody.Item, leadingTo level: TypeBody.Level, in body: TypeBody) -> Bool {
			guard let type = body.library, let library = libraries[type] else { return false }
			return !library.levelsReturned(for: item.property.label, of: SeamSignature.ScopeEnum.Key(seamType: type, holeType: level.keys[0].holeType, isSendable: false, describedType: library.describedType(ofBodyBuilding: body.scope.instantiable.concreteInstantiable, isRoot: body.isRoot))).isEmpty
		}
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
		/// not follow the order of the library's properties. A level made of the plain one can leave out what the types on the way to
		/// it build, though, so the `Sendable` family is read instead of such a level where a member there returns the level whole. A
		/// mock reads the made one even so, since a test may pass the plain builder alone. Only a mock whose plain builders have no
		/// member for the property reads the `Sendable` family first (`sendableFirst`), as all the property's places do.
		func useOfHandedLevel(_ level: TypeBody.Level, for label: String, at spot: Int32, onlyThroughSendable: Bool, sendableFirst: Bool, in library: TypeBody.Library) -> TypeBody.LevelUse? {
			/// A level made of the plain family's that leaves out what a type between the library and the level builds.
			var incompleteUse: TypeBody.LevelUse?
			for isSendable in onlyThroughSendable || level.keys[0].isSendable ? [true] : sendableFirst ? [true, false] : [false, true] {
				let handedKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[0].holeType, isSendable: isSendable, describedType: nil)
				if let way = library.wayFromHandedLevel(handedKey, to: level.keys[0], for: label, sharing: &waysByStart), let last = way.last {
					return TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [handedKey]), of: library.type), member: last, way: way.dropLast(), spot: spot)
				}
				if !isSendable {
					let start = TypeBody.LevelWays.Start(key: handedKey, leadsThroughFills: false)
					if let madeLevel = library.level(level.keys[0], madeFrom: handedKey, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)]) {
						let use = TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [handedKey]), of: library.type), made: madeLevel, spot: spot)
						guard madeLevel.leavesOutValues, !forMockGeneration else { return use }
						incompleteUse = use
					}
				}
			}
			if let incompleteUse {
				return incompleteUse
			}
			guard sendableFirst, !onlyThroughSendable, !level.keys[0].isSendable else { return nil }
			// The mock takes no plain builder that leads here, so its plain level is made of what the `Sendable` one leads to.
			return plainLevelUse(ofSendableLevelFor: level.keys[0], at: spot, in: library)
		}
		/// A use of the plain level `key` as the library's own root makes it of the `Sendable` family's level for the same places,
		/// which the library's `Sendable` builder leads to, or `nil` where that can't be (`Library.plainLevel(_:leadingOn:)`).
		func plainLevelUse(ofSendableLevelFor key: SeamSignature.ScopeEnum.Key, at spot: Int32, in library: TypeBody.Library) -> TypeBody.LevelUse? {
			let sendableKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: key.holeType, isSendable: true, describedType: nil)
			let start = TypeBody.LevelWays.Start(key: sendableKey, leadsThroughFills: false)
			let madeLevel = plainLevelsByStart[start]?[key] ?? library.plainLevel(key, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)])
			plainLevelsByStart[start, default: [:]].updateValue(madeLevel, forKey: key)
			return madeLevel.map { madeLevel in
				TypeBody.LevelUse(level: index(ofLevel: TypeBody.Level(keys: [sendableKey]), of: library.type), made: madeLevel, isMadeForEveryUse: true, spot: spot)
			}
		}
		/// Whether an `actor` of the module, or a type it builds, constructs the type of the body, by the body's index.
		let isBuiltByActor = forMockGeneration ? [Bool](repeating: false, count: bodies.count) : bodiesBuiltByActors(countingLookUpsIn: &lookUps)
		/// Hands the row `row` of the body `body`, the level `level`, at the call `call` of the body `index`.
		///
		/// A type hands what the member of its own level for the call returns. A loop's closing call has no such member: the
		/// type hands on the level it is handed itself, the one the loop is entered with. A library's call hands on what its
		/// caller hands it, and a level of it holds, at a member, what the row is handed there.
		func answerLevel(_ level: TypeBody.Level, atRow row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			var use: TypeBody.LevelUse?
			let spot: Int32
			do {
				// What the call is asked for doesn't change what is read of the caller here, and `bodies[index]` copies the body each time.
				// The copy ends before the use is added to the body, which would else copy its list.
				var caller = bodies[index]
				let (made, item, kind) = caller.call(at: call)
				spot = made.spot
				let firstRead = caller.reads.count
				caller.reads = []
				switch kind {
				case .type:
					var readCount = firstRead
					/// What `make` makes with the caller, which alone holds the body's reads while it makes more, and hands them
					/// back: shared with the body, each call copied the reads of every call before it.
					func making(_ make: (inout TypeBody) -> TypeBody.LevelUse?) -> TypeBody.LevelUse? {
						swap(&bodies[index].reads, &caller.reads)
						defer {
							readCount = caller.reads.count
							swap(&bodies[index].reads, &caller.reads)
						}
						return make(&caller)
					}
					// Around a loop with a `Sendable` way, the `Sendable` family hands the plain levels too, but of the `Sendable` builder. So a
					// function of a library's type that isn't `@Sendable` itself reads the plain family, and builds with the plain builder. A
					// mock's loop reads the `Sendable` builder from its second round on.
					let isInSendableFunction = item.property.propertyType.isSendable || made.isInLoopWithSendableWay && (forMockGeneration || caller.isSendable || level.isReturnedByClosure)
					let isMockRoot = forMockGeneration && caller.isRoot
					// Where the mock's plain builders have no member for the item, all its places read the `Sendable` ones.
					let hasPlainMember = (isMockRoot || forMockGeneration && !made.isInLoop) && hasPlainMember(for: item, leadingTo: level, in: caller)
					// The place's hole type is the innermost level's.
					use = making { levelUse(ofMemberFor: item.property.label, returning: TypeBody.Level(keys: level.keys), isInSendableFunction: isInSendableFunction, holeType: level.keys[level.keys.count - 1].holeType, at: made.spot, for: item.dependency, in: &$0) }
					if use == nil {
						use = making { levelUse(ofSendableMemberFor: item.property.label, returning: level, holeType: level.keys[level.keys.count - 1].holeType, at: made.spot, in: $0) }
						if let member = use, member.levelMadeAroundMember != nil, let library = caller.library.flatMap({ libraries[$0] }), let ownKey = values[Int(member.level)].level?.keys.first,
						   let way = wayToLevelOfCalledLibrary(from: ownKey, to: level, in: library)
						{
							// The levels made around that member’s hold none of the values that the called library’s types bind. Where the type is
							// handed the called library’s own level, on whichever way to it, that one is read instead, and hands them on.
							use = TypeBody.LevelUse(level: member.level, way: way, spot: made.spot)
						}
					}
					// Only a function that isn't `@Sendable` can be handed a plain level of the plain builder, in the first round. A
					// `@Sendable` one gets its plain level from the `Sendable` builder, at its own place, so it reads that.
					let isHandedPlainBuildersLevel = forMockGeneration && made.isInLoopWithSendableWay && !caller.isSendable
					if isHandedPlainBuildersLevel, let ownUse = use, let member = ownUse.member, !member.scopeEnum.key.isSendable,
					   let wayToMember = making({ sendableLevelUse(leadingTo: TypeBody.Level(keys: [member.scopeEnum.key]), at: made.spot, in: $0) })
					{
						// Whether the call's member takes values follows the order of the type's properties, which decides nothing here.
						use = TypeBody.LevelUse(level: wayToMember.level, member: member, way: wayToMember.way + [wayToMember.member].compactMap(\.self), fields: ownUse.fields, spot: made.spot, isMadeInClosure: level.isReturnedByClosure)
						for read in firstRead..<readCount {
							answer(read: read, in: index)
						}
					} else if level.isReturnedByClosure, use?.member?.scopeEnum.key.isSendable == false {
						// A `@Sendable` closure can't capture the type's plain level, so the type hands on the closure it is handed.
						use = nil
						bodies[index].reads.removeSubrange(firstRead...)
					} else if use != nil {
						// A level that is made around the member's is made in the closure already.
						let isMadeAroundMember = use?.levelMadeAroundMember != nil
						use?.isMadeInClosure = level.isReturnedByClosure && !isMadeAroundMember
						for read in firstRead..<readCount {
							answer(read: read, in: index)
						}
					} else if hasPlainMember, !isInSendableFunction, !level.isReturnedByClosure, let plainUse = making({ plainLevelUse(leadingTo: level, for: item, at: made.spot, in: &$0) }) {
						// A test may set only one of the two builders that `mock()` takes for a place, so what stands outside every
						// `@Sendable` function reads the plain one in each round of its loop, as in the first.
						use = plainUse
						for read in firstRead..<readCount {
							answer(read: read, in: index)
						}
					} else if isBuiltByActor[index], !item.property.propertyType.isConstant, !item.property.propertyType.isSendable, !level.isReturnedByClosure, level.keys.count == 1, !level.keys[0].isSendable,
					          let library = caller.library.flatMap({ libraries[$0] }),
					          useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: false, sendableFirst: false, in: library).map({ values[Int($0.level)].level?.keys.first?.isSendable == true }) == true,
					          let read = useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: true, sendableFirst: true, in: library), read.way.isEmpty
					{
						// What an actor keeps can't hold the level that the caller goes on using: Swift 6.2 refuses the actor (“sending
						// 'store' risks causing data races”). Where the library is handed the level by nothing but its `Sendable` builder, the
						// closure reads the level from there each time it is called, as a `@Sendable` one does and as SafeDI 2.4.6 did. A way
						// over several levels is left alone: each may hand on what its type made before, so whether the closure could read it
						// would depend on the order of the type's properties, and 2.4.6 built none of those libraries.
						use = read
					} else if caller.isRoot || item.property.propertyType.isSendable && !level.keys[0].isSendable, level.keys.count == 1,
					          let library = caller.library.flatMap({ libraries[$0] }),
					          let read = useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: !caller.isRoot || item.property.propertyType.isSendable || level.isReturnedByClosure, sendableFirst: isMockRoot && !hasPlainMember, in: library)
					{
						use = read
						use?.isMadeInClosure = level.isReturnedByClosure
					} else if level.keys.count == 1, librariesMakingLevels.contains(level.keys[0].seamType), let library = caller.library.flatMap({ libraries[$0] }) {
						let describedType = caller.isRoot ? nil : caller.scope.instantiable.concreteInstantiable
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
					} else if caller.isRoot || levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]) || levelsFormedInLoops.contains(level.keys[level.keys.count - 1]),
					          // A loop comes back to the type through a library that another type of the module fills, so that its own level goes
					          // to the library's places. Its members took the values of the round before: the signature lists those that the
					          // way round makes anew, and no fill that reads one is built (`SeamLoopsThroughFills`).
					          //
					          // Another type of the loop asks its callers for that level alone and forms the levels around it itself. It
					          // would else ask for one level more on each lap that doesn't pass the level's own type, and each order of the
					          // libraries on those laps would be a parameter of its own.
					          let library = caller.library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: caller.isRoot), !level.isReturnedByClosure, heldLevel.keys[0].isSendable || !item.property.propertyType.isSendable
					{
						use = TypeBody.LevelUse(level: self.index(ofLevel: heldLevel, of: library), levelMadeAround: level, spot: made.spot)
					} else if !caller.isRoot, levelsFormedInLoops.contains(level.keys[level.keys.count - 1]), level.forwarded.isEmpty,
					          let library = caller.library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: false), !heldLevel.keys[0].isSendable
					{
						// The same where a `@Sendable` function makes the level, which can't capture the plain level that its places hold: the
						// function calls a closure that returns that one.
						use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: heldLevel.keys, isReturnedByClosure: true), of: library), levelMadeAround: TypeBody.Level(keys: level.keys), spot: made.spot, isMadeInClosure: level.isReturnedByClosure, callsClosure: true)
					} else if caller.isRoot, levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]), let typeOfLibrary = caller.library, let library = libraries[typeOfLibrary] {
						// The first round of a loop reads a place of a library that the loop begins with, and the later ones the level that
						// this library's own hold.
						for isSendable in item.property.propertyType.isSendable || level.isReturnedByClosure ? [true] : [false, true] where use == nil {
							let ownKey = SeamSignature.ScopeEnum.Key(seamType: typeOfLibrary, holeType: level.keys[level.keys.count - 1].holeType, isSendable: isSendable, describedType: nil)
							if let way = wayThroughFills(from: ownKey, to: level, in: library) {
								use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), way: way, spot: made.spot)
								use?.isMadeInClosure = level.isReturnedByClosure
								if ownKey.isSendable {
									notePlacesLostInSomeOrder(of: level, from: ownKey, in: library)
								}
							} else if level.keys.count > 1, let way = wayThroughFills(from: ownKey, to: level, madeLevels: level.keys.count - 1, in: library) {
								// No way leads through the called library's place itself, so its level is made around the one that a way leads to.
								use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), way: way, levelMadeAround: level, spot: made.spot)
							} else if level.keys.count > 1 {
								// Every way to the level inside takes values that no type has built yet where the loop is entered, so that level is
								// made too, of the ones beneath it that a way without values leads to. Such a level leaves out what a type on the
								// way to its places makes, so none is made where one makes anything.
								let start = TypeBody.LevelWays.Start(key: ownKey, leadsThroughFills: false)
								if !bindsValues(onWaysTo: level, in: library), let madeLevel = library.level(level.keys[level.keys.count - 1], madeFrom: ownKey, leadingOn: &waysByStart[start, default: TypeBody.LevelWays(from: start)]), !madeLevel.leavesOutValues {
									use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), made: madeLevel, levelMadeAround: level, spot: made.spot)
								}
								// A place of a called library on the way may take a value that the type holding it builds before. The level of that
								// place takes it then, so the level is made around that one, with no value left out.
								if use == nil, let (way, madeLevels) = wayThroughFillsAroundFewestLevels(from: ownKey, to: level, in: library) {
									use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), way: way, levelMadeAround: level, levelsHeldInMade: level.keys.count - madeLevels, spot: made.spot)
								}
								if use == nil {
									// Where the library whose place takes that value is called by another one, that one's level holds its level. A way
									// to more than the innermost level would have been found above, so only the one around it can be made of others.
									use = library.level(level.keys[level.keys.count - 2], holding: level.keys[level.keys.count - 1], madeOfLevelsOn: waysThroughFills(from: ownKey, in: library)).map { madeLevel in
										TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: typeOfLibrary), made: madeLevel, levelMadeAround: level, levelsHeldInMade: 2, spot: made.spot)
									}
								}
							}
						}
					}
					if use == nil, caller.isRoot, !forMockGeneration, !isInSendableFunction, !level.isReturnedByClosure,
					   let plainUse = making({ plainLevelUse(leadingTo: level, for: item, at: made.spot, in: &$0) })
					{
						// Every way to the level takes values, but the level that the property's own member returns, with values built
						// already, leads to the same places.
						use = plainUse
						for read in firstRead..<readCount {
							answer(read: read, in: index)
						}
					}
					if use == nil, caller.isRoot, level.isReturnedByClosure, level.keys.count == 1, let library = caller.library.flatMap({ libraries[$0] }) {
						// The library's own plain member returns the level too, which the closure can't capture.
						use = useOfHandedLevel(level, for: item.property.label, at: made.spot, onlyThroughSendable: true, sendableFirst: true, in: library)
						if use == nil {
							// The way can lead through what fills a place of a library that the type calls. Without it, the level is made anew,
							// and lacks the values that the loop makes on that way.
							let ownKey = SeamSignature.ScopeEnum.Key(seamType: library.type, holeType: level.keys[0].holeType, isSendable: true, describedType: nil)
							use = wayThroughFills(from: ownKey, to: level, in: library).map { way in
								TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library.type), way: way, spot: made.spot)
							}
							if use == nil {
								// The library's `Sendable` builder may lead only to the `Sendable` level for the same places: where a type is
								// built in plain code first and in a `@Sendable` function further round the loop. The closure makes the plain
								// level of that one.
								use = plainLevelUse(ofSendableLevelFor: level.keys[0], at: made.spot, in: library)
							}
						}
						use?.isMadeInClosure = true
					}
					if use == nil, !caller.isRoot, item.property.propertyType.isSendable || level.isReturnedByClosure, levelsNoPlaceHands.contains(level.keys[level.keys.count - 1]), let typeOfLibrary = caller.library, let library = libraries[typeOfLibrary] {
						// The type is handed the `Sendable` level of a type that it builds itself, which a `@Sendable` function captures and
						// whose members lead around the loop to the level.
						let builtFor = LevelsOfBuiltTypesKey(body: index, holeType: level.keys[level.keys.count - 1].holeType)
						// Taken out while it's read, so that finding a level's ways doesn't copy the list.
						var builtLevels = levelsOfBuiltTypes.removeValue(forKey: builtFor) ?? sendableLevels(ofTypesBuiltBy: index, holeType: builtFor.holeType, in: library)
						defer { levelsOfBuiltTypes[builtFor] = builtLevels }
						let innermostLevel = level.keys.count > 1 ? TypeBody.Level(keys: [level.keys[level.keys.count - 1]]) : nil
						for position in builtLevels.indices where use == nil {
							lookUps += 1
							let builtKey = builtLevels[position].key
							let ways = builtLevels[position].ways ?? waysThroughFills(from: builtKey, in: library)
							builtLevels[position].ways = ways
							// Most levels that the type builds lead to neither, which their ways tell without another look for them.
							guard ways.reaches(level) || innermostLevel.map({ ways.reaches($0) }) == true else { continue }
							if let way = wayThroughFills(from: builtKey, to: level, in: library) {
								use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builtKey]), of: typeOfLibrary), way: way, spot: made.spot)
								use?.isMadeInClosure = level.isReturnedByClosure
							} else if level.keys.count > 1, let way = wayThroughFills(from: builtKey, to: level, madeLevels: level.keys.count - 1, in: library) {
								use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [builtKey]), of: typeOfLibrary), way: way, levelMadeAround: level, spot: made.spot)
							}
						}
					}
					if use == nil, !caller.isRoot, let library = caller.library, item.property.propertyType.isSendable, !level.isReturnedByClosure, level.forwarded.isEmpty, !level.keys[level.keys.count - 1].isSendable {
						// The type hands on the plain level it is handed, which its `@Sendable` function can't capture, so the function
						// calls a closure that returns the level.
						use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys, isReturnedByClosure: true), of: library), spot: made.spot, callsClosure: true)
					}
				case .libraryCall, .placeBuilder:
					break
				case let .level(key):
					let called = bodies[body]
					guard let library = caller.library, let scopeEnum = caller.scope.calledBuilders?.enumsByKey[key] else { break }
					// What fills the place may be a library that is filled itself: the place then holds that library's own level.
					let memberOfFillersLevel: TypeBody.LevelStep? = if case .libraryCall = called.kind, let place = caller.members[Int(made.spot)].place {
						libraries[library]?.member(ofLevelOf: called.scope.instantiable.concreteInstantiable, returning: TypeBody.Level(keys: level.keys), at: place.property)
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
						if let memberOfFillersLevel {
							use?.memberOfFillersLevel = memberOfFillersLevel
						}
						use?.isMadeInClosure = memberOfFillersLevel != nil && isReturnedByClosure
					}
					// The library type's own `Sendable` level for what fills the place can lack a member for the called library's level,
					// and have one for a level that this one holds: the closure then makes the called library's level around that.
					if memberOfFillersLevel == nil, isReturnedByClosure, level.forwarded.isEmpty, level.keys.count > 1, case .libraryCall = called.kind, let place = caller.members[Int(made.spot)].place, let ownLibrary = libraries[library] {
						let filler = called.scope.instantiable.concreteInstantiable
						let ownKey = SeamSignature.ScopeEnum.Key(seamType: library, holeType: level.keys[level.keys.count - 1].holeType, isSendable: true, describedType: filler)
						// A member returns a level alone, or in one level of a library that it is called in.
						for start in max(1, level.keys.count - 2)..<level.keys.count where use == nil {
							GenerationWork.record(1, by: .findingMembersOfFillersLevels)
							if let member = ownLibrary.member(returning: TypeBody.Level(keys: Array(level.keys[start...])), for: place.property.label, atPlace: place.property, of: ownKey), member.scopeEnum.cases[member.position].values?.fields.isEmpty != false {
								use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [ownKey]), of: library), levelMadeAroundMember: level, spot: made.spot, memberOfFillersLevel: member)
							}
						}
					}
					guard !isReturnedByClosure else { break }
					libraries[library]?.read(caller.scope.calledBuilders?.scopeEnums ?? [], ofCalledLibrary: key.seamType)
					let position = Int(made.spot)
					let handsSendableLevel = level.keys[level.keys.count - 1].isSendable
					// The called function asks for a level that isn't its own where it hands that one on unchanged (below), so no member of
					// this function's level returns it.
					let isHandedOnUnchanged = if case let .level(calledKey) = called.kind, !handsSendableLevel {
						!level.keys.starts(with: [calledKey] + called.levelsHeldAtPlaces)
					} else {
						false
					}
					// The called function's own fills read this level, so it was formed with every level that its places hold
					// (`levelsHeld(by:of:places:isInLibrarysOwnTree:)`). A function that a closure of this one calls, or that takes one for
					// what its places hold, builds nothing that leads to an open place, and none such is handed a level.
					var held: [SeamSignature.ScopeEnum.Key] = if handsSendableLevel {
						// Beneath a `@Sendable` function no place reads what the levels around it hand, so the case holds the level alone.
						[]
					} else if called.formsLevel {
						if isHandedOnUnchanged {
							[]
						} else {
							caller.levelsHeldAtPlaces + level.keys.dropFirst(1 + called.levelsHeldAtPlaces.count)
						}
					} else {
						caller.members[position].place?.property.propertyType.isSendable == true ? [] : level.keys
					}
					// A level that holds others is made here alone, and only where the library's own levels lead to it, or around an own level
					// of the library that these show nothing around. So a library has only so many of them, however its types open one
					// another. Made around the loop once more, any other would hold what the level handed to the function returns anyway.
					let isHeldLevelOfLibrary = held.count == 1 && held[0].seamType == library && libraries[library]?.levelsHeldByOthers.contains(held[0]) == false
					let isLevelOfLibrary = held.isEmpty || !key.isSendable && held[0] != key && isHeldLevelOfLibrary || libraries[library]?.levelsHolding.contains([key] + held) == true
					if isHandedOnUnchanged || !isLevelOfLibrary, !key.isSendable {
						// The place's closure captures the level that the function is handed, which holds what the next round needs of it.
						use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: level.keys), of: library), spot: made.spot)
						break
					}
					// A level of the `Sendable` family holds a plain one only where the library hands on such a level. Elsewhere the function
					// reads what it needs of a plain level from a closure.
					if key.isSendable, !isLevelOfLibrary || unsettled[index].isHandedToLibraryCall && libraries[library]?.levelsReturned.contains([key] + held) != true {
						held = []
					}
					if !held.isEmpty {
						use = TypeBody.LevelUse(level: self.index(ofLevel: TypeBody.Level(keys: [key] + held), of: library), member: (scopeEnum, position), spot: made.spot)
					} else if !level.keys[level.keys.count - 1].isSendable {
						let returned = TypeBody.Level(keys: level.keys, isReturnedByClosure: true)
						use = TypeBody.LevelUse(level: self.index(ofLevel: returned, of: library), spot: made.spot, callsClosure: true)
						if called.formsLevel, level.keys[level.keys.count - 1].describedType != nil {
							levelsHeldBySendableLevels.insert(returned)
						}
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
				let position = bodies[index].append(use)
				answer(levelUse: position, in: index)
				set(.level(Int32(position)), [.exists, .isNotSendableWrapper], atRow: row, ofCall: call, of: index)
			} else {
				let value = bodies[body].rows[Int(row)].value
				let (answer, form) = answer(value, at: spot, isRequired: true, readers: [.receiving, .receivingOutsideFills], spelledAs: spelling(ofLevel: value), in: index)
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
				// A level builds what fills its places, and so does everything that fills them read.
				let readers = bodies[index].formsLevel && !isHeldLevel ? called.readers.subtracting(.receivingOutsideFills) : called.readers
				// The nearest level around the call that hands the value on some of its ways to its places: on its other ways the
				// level's function reads the value from above itself.
				let handing = bodies[index].calls[call].within.last { providers(of: value).contains(Int(bodies[index].calls[Int($0)].body)) }
				let (answer, form) = if let handing {
					(TypeBody.Answer.handed(call: handing, row: addRow(of: value, isRequired: called.isRequired, readers: readers, spelledAs: called.spelling, in: Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder))), ReadForm())
				} else {
					answer(value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, readers: readers, spelledAs: called.spelling, in: index, fromHeldLevel: isHeldLevel)
				}
				set(answer, form, atRow: row, ofCall: call, of: index)
			}
		}
		let labelsGiven = forMockGeneration ? labelsGivenBesideUnprovidedReads() : nil
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				if let labelsGiven, bodies[index].reads[read].isUnprovided, !labelsGiven.contains(values[Int(bodies[index].reads[read].value)].property.label) {
					// No caller has a value to hand, so none is asked for one.
					bodies[index].reads[read].answer = .nothing
					bodies[index].reads[read].form = []
				} else {
					answer(read: read, in: index)
				}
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
		// the library types around it. The bodies are then made again with the loop's types forming those levels. Only if no type
		// can form them are the waiting levels handed on, since the bodies stay as they are then. Which innermost levels wait doesn't depend on
		// the order of the rows: a level hands on only levels around the same innermost one, and until a first one waits, all are
		// handed on.
		//
		// A lack of a level isn’t known to go unnoticed. It could where three library types stand in each other’s trees and a place
		// of the innermost one leads back to the middle one: a level that would become none of the library’s goes on unchanged
		// there (`isLevelOfLibrary`), while one that looks alike gets longer.
		//
		// What tells two levels apart is only worked out for a body that asks for two around one innermost level. Reading the levels
		// that each library publishes costs their keys, which in a chain of libraries are as many as the square of its length.
		var firstLevelsAskedFor = [InnermostLevelAskedFor: (row: Int32, level: TypeBody.Level)]()
		var rowsByLevelAskedFor = [LevelAskedForInVain: Int32]()
		var rowsWaiting = [(body: Int, row: Int32)]()
		var isMadeInVain = false
		var levelsPublished: LevelsPublished?
		/// The first row of the body to ask for a level that no look-up tells apart from `level`, which is `row` if there was none.
		func firstRow(askingFor level: TypeBody.Level, by row: Int32, ofBody body: Int) -> Int32 {
			let levelsPublishedByLibraries = levelsPublished ?? levelsPublishedByLibraries()
			levelsPublished = levelsPublishedByLibraries
			let levelAskedFor = LevelAskedForInVain(level, by: bodies[body], at: body, levelsPublished: levelsPublishedByLibraries)
			let firstRow = rowsByLevelAskedFor[levelAskedFor] ?? row
			rowsByLevelAskedFor[levelAskedFor] = firstRow
			return firstRow
		}
		func isFirst(row: Int32, toAskFor level: TypeBody.Level, ofBody body: Int) -> Bool {
			let innermostLevel = InnermostLevelAskedFor(level, at: body)
			guard let first = firstLevelsAskedFor[innermostLevel] else {
				firstLevelsAskedFor[innermostLevel] = (row, level)
				return true
			}
			guard first.row != row else { return true }
			_ = firstRow(askingFor: first.level, by: first.row, ofBody: body)
			return firstRow(askingFor: level, by: row, ofBody: body) == row
		}
		func handOn(row: Int32, ofBody body: Int) {
			for (caller, call) in unsettled[body].callers {
				hand(row: row, ofBody: body, atCall: call, of: caller)
			}
		}
		func handChangedRows() {
			while true {
				if let (body, row) = changedRows.popLast() ?? changedWrapperRows.popLast() {
					if isMadeAgainWhereRootLacksLevel, let level = values[Int(bodies[body].rows[Int(row)].value)].level {
						isMadeInVain = isMadeInVain || bodies[body].isRoot
						guard isFirst(row: row, toAskFor: level, ofBody: body) else {
							rowsWaiting.append((body, row))
							if let library = bodies[body].library, let heldLevel = libraries[library]?.levelOfTree(heldAtPlacesOf: level, isReadByRoot: false) {
								levelsAskedForInManyOrders.insert(heldLevel.keys[0])
							}
							continue
						}
					}
					handOn(row: row, ofBody: body)
				} else if !isMadeInVain, levelsAskedForInManyOrders.isEmpty, let (body, row) = rowsWaiting.popLast() {
					handOn(row: row, ofBody: body)
				} else {
					break
				}
			}
		}
		handChangedRows()
		if forMockGeneration, readsOnlyIfAvailable {
			// A type that reads a value only if available gets `nil` while the nearest declaration is still to be bound, as in an
			// app. What a mock hands a place for the next round is the value further out, as for a value the place requires.
			let answeredByNothing = answersOfPlacesByNothing()
			lookUps += answeredByNothing.steps
			answersPlacesAlone = true
			for (index, call, row) in answeredByNothing.rows {
				hand(row: Int32(row), ofBody: Int(bodies[index].calls[call].body), atCall: call, of: index)
			}
			handChangedRows()
			answersPlacesAlone = false
		}
		if forMockGeneration, readsOnlyIfAvailable || roots.contains(where: { bodies[$0].offersOverridesOfOnlyIfAvailable }) {
			// Every row knows its readers now. What this adds is read only if available, so no type needs anything more.
			let loops = loopsOfTypes()
			noteLoopsOfMockedTypes(loops)
			let valuesKeptByLoops = valuesKeptByLoops(loops)
			numbersOfValuesKept = valuesKeptByLoops.map { (value: $0.value, isHiddenByNeed: $0.isHiddenByNeed) }
			for value in valuesKeptByLoops {
				for body in value.bodies where unsettled[body].rowByValue[value.value] == nil {
					_ = addRow(of: value.value, isRequired: false, readers: [.receiving, .receivingOutsideFills], spelledAs: value.spelling, in: body)
				}
			}
			handChangedRows()
			let (rowsNotHandedOn, insertedItemCounts) = handOnValuesKept(valuesKeptByLoops, byLoops: loops)
			for (body, count) in insertedItemCounts {
				unsettled[body].moveItems(by: count)
			}
			leaveOutUnusedRows(rowsNotHandedOn)
			var rowsCapturedByBuilders = rowsCapturedByBuilders()
			func noteSecondRows(_ secondRows: [RowOfBody: Int32]) {
				for (row, secondRow) in secondRows where rowsCapturedByBuilders.contains(row) {
					rowsCapturedByBuilders.insert(RowOfBody(body: row.body, row: Int(secondRow)))
				}
			}
			noteSecondRows(splitRowsLeftToOverrides())
			noteSecondRows(splitRowsPassedOnInLoops(loops))
			let optionalRowsByBody = bodies.map(optionalRows(of:))
			let entries = entries(intoLoops: loops)
			let (rowsHandedThroughEntries, rowsRead, rowsPassedOnInLoops, rowsPassedToEntries, rowsPassedToOwnEntries) = rowsHandedThroughEntries(entries, intoLoops: loops, optionalRowsByBody: optionalRowsByBody)
			var rowsHandedOtherwise = [RowOfBody]()
			for index in bodies.indices where !bodies[index].isRoot {
				for (call, row, above, isHanded, isHiddenInPublicMocks, isHiddenInOtherMocks, loopEnteredFromOutside, loopEnteredThroughOwnProperty) in rowsLeftToOverrides(ofBody: index, handedInLoopsAmong: loops, through: entries, rowsHandedThroughEntries: rowsHandedThroughEntries, rowsRead: rowsRead, rowsPassedOnInLoops: rowsPassedOnInLoops, rowsPassedToEntries: rowsPassedToEntries, rowsPassedToOwnEntries: rowsPassedToOwnEntries, rowsCapturedByBuilders: rowsCapturedByBuilders, optionalRowsByBody: optionalRowsByBody) {
					rowsHandedOtherwise.append(RowOfBody(body: index, row: Int(above)))
					guard isHanded else {
						bodies[index].calls[call].answers[row] = .nothing
						bodies[index].calls[call].forms[row] = []
						continue
					}
					var value = values[Int(bodies[index].rows[Int(above)].value)]
					value.isGivenOnlyByOverride = true
					value.isHandedOnInLoop = true
					value.isHiddenFromReaderInPublicMocks = isHiddenInPublicMocks
					value.isHiddenFromReaderInOtherMocks = isHiddenInOtherMocks
					value.loopEnteredFromOutside = loopEnteredFromOutside
					value.loopEnteredThroughOwnProperty = loopEnteredThroughOwnProperty
					bodies[index].calls[call].answers[row] = .row(addRow(of: self.index(of: value), isRequired: false, readers: [.receiving, .receivingOutsideFills], spelledAs: bodies[index].rows[Int(above)].spelling, in: index))
				}
			}
			for (root, overrides) in overridesReadUnderRename() {
				bodies[root].overridesReadUnderRename = overrides
			}
			handChangedRows()
			leaveOutUnusedRows(rowsHandedOtherwise)
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
		// Spelled once every function handed on is known. An actor's initializer takes only a level that is `Sendable`, or that
		// nothing else holds, and a level that captures a function is `Sendable` only if the function is.
		for (value, isPlain) in functionOfLevelIsPlain where !isPlain {
			spellFunctionOfLevelSendable(value)
		}
	}

	/// Whether a type of the module reads a value from above only if available. Where none does, no caller may leave a row
	/// without a value, so no answer changes once every row has one. The work grows with the bodies' rows.
	var readsOnlyIfAvailable: Bool {
		GenerationWork.record(bodies.reduce(0) { $0 + $1.rows.count }, by: .answeringReadsFromAbove)
		return bodies.contains { $0.rows.contains { !$0.isRequired } }
	}

	/// The levels of a library's tree that a member of an enum returns, or that a level is formed of
	/// (`TypeBody.Library.levelsHolding`), each with every level that ends the same way further in.
	private func levelsPublishedByLibraries() -> LevelsPublished {
		var levelsPublished = LevelsPublished()
		for library in libraries.values {
			for level in library.levelsHolding {
				levelsPublished.insert(level)
			}
		}
		return levelsPublished
	}

	/// Levels, each with every level that ends the same way further in. A level is held key by key from its innermost one, so that
	/// adding or finding one reads each of its keys once.
	private struct LevelsPublished {
		mutating func insert(_ keys: [SeamSignature.ScopeEnum.Key]) {
			var level: Int?
			for key in keys.reversed() {
				let next = KeyAroundLevel(level: level, key: key)
				let number = numbers[next] ?? numbers.count
				numbers[next] = number
				level = number
			}
			GenerationWork.record(keys.count, by: .comparingLevelsAskedFor)
		}

		/// Where the longest of these levels starts that `keys` ends with, or the innermost key if none has it.
		func start(in keys: [SeamSignature.ScopeEnum.Key]) -> Int {
			var level: Int?
			var steps = 0
			var start = keys.count
			while start > 0 {
				steps += 1
				guard let number = numbers[KeyAroundLevel(level: level, key: keys[start - 1])] else { break }
				level = number
				start -= 1
			}
			GenerationWork.record(steps, by: .comparingLevelsAskedFor)
			return min(start, keys.count - 1)
		}

		/// A level by the number of the one inside it, or `nil` where `key` is the innermost, and the key around that.
		private struct KeyAroundLevel: Hashable {
			let level: Int?
			let key: SeamSignature.ScopeEnum.Key
		}

		private var numbers = [KeyAroundLevel: Int]()
	}

	/// What the look-ups of a level (`settleReads()`) tell of one that a body asks its callers for: two levels that are equal here
	/// are answered alike on every way to a root, or reach it with the same innermost level. No app is known where they aren’t;
	/// `settleReads()` names the nesting that could tell them apart.
	///
	/// A look-up finds a level by its last keys, as far as a library publishes them, and by whether more stand around those. A
	/// level's function takes off the keys that it put around a level itself, so as many of those as it has count too.
	private struct LevelAskedForInVain: Hashable {
		init(_ level: TypeBody.Level, by body: TypeBody, at index: Int, levelsPublished: LevelsPublished) {
			self.index = index
			let start = levelsPublished.start(in: level.keys)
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

	/// What every two levels that a `LevelAskedForInVain` takes for one have in common, read without comparing their keys.
	private struct InnermostLevelAskedFor: Hashable {
		init(_ level: TypeBody.Level, at index: Int) {
			self.index = index
			innermostKey = level.keys[level.keys.count - 1]
			isReturnedByClosure = level.isReturnedByClosure
			forwarded = level.forwarded
			valuesInForwardedStruct = level.valuesInForwardedStruct
		}

		let index: Int
		let innermostKey: SeamSignature.ScopeEnum.Key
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

	/// Hands what a mock root builds before an item it also takes a parameter for that parameter, where a type beneath reads
	/// the item's value only if available: the caller passes in what production builds above the mocked type, which such a
	/// type reads. So does what the mocked type instantiates.
	///
	/// Two kinds of what the root builds for types beneath still get `nil`: what itself reads the value, and what the item
	/// needs. Production builds the two side by side, and binds the item later.
	///
	/// The work grows with what each such root's own calls hand, with the reads of the types it calls, and, for each item whose
	/// value a type beneath reads so, with the items it can't be built without.
	private mutating func readParametersOfItemsBoundLater() {
		var steps = 0
		for root in roots where !bodies[root].parametersOfItems.isEmpty {
			// By a property a row may ask for: the parameters that give it, in the order the mock takes them.
			var positionsByProperty = [Property: [Int]]()
			for (position, parameter) in bodies[root].forwarded.enumerated() where bodies[root].parametersOfItems.contains(parameter) {
				for property in properties(givenBy: .forwarded(Int32(position)), in: bodies[root]) {
					positionsByProperty[property, default: []].append(position)
				}
			}
			let dependencies = bodies[root].scope.instantiable.dependencies
			lazy var itemsNeededByItem = itemsNeededByItem(ofRoot: root)
			lazy var itemsByParameter = itemsByParameter(ofRoot: root)
			var itemsNeededByParameter = [Int: Set<Int32>]()
			for (position, call) in bodies[root].calls.enumerated() {
				let called = bodies[Int(call.body)]
				let ownParameter = ScopeGenerator.publicMockParameterProperty(of: bodies[root].items[Int(call.spot)].property)
				let dependency = Int(bodies[root].items[Int(call.spot)].dependency)
				let isInstantiatedByType = dependencies.indices.contains(dependency) && dependencies[dependency].isInstantiated
				var isReadByType = [Bool](repeating: false, count: called.rows.count)
				if !isInstantiatedByType {
					for case let .row(row) in called.reads.map(\.answer) {
						isReadByType[Int(row)] = true
					}
				}
				steps += called.reads.count + call.answers.count
				for (row, answer) in call.answers.enumerated() where answer == .nothing && !isReadByType[row] {
					let value = values[Int(called.rows[row].value)]
					// What only an override gives finds none here: a type beneath needs the label in another form.
					guard !value.isGivenOnlyByOverride else { continue }
					for parameter in positionsByProperty[value.property, default: []] {
						steps += 1
						// An item is built only where its own parameter is `nil`.
						guard bodies[root].forwarded[parameter] != ownParameter,
						      let form = Self.form(of: value, givenBy: bodies[root].forwarded[parameter])
						else { continue }
						if !isInstantiatedByType {
							let itemsNeeded = itemsNeededByParameter[parameter] ?? itemsNeeded(by: itemsByParameter[bodies[root].forwarded[parameter], default: []], needing: itemsNeededByItem)
							itemsNeededByParameter[parameter] = itemsNeeded
							guard !itemsNeeded.contains(call.spot) else { continue }
						}
						bodies[root].calls[position].answers[row] = .forwarded(Int32(parameter))
						bodies[root].calls[position].forms[row] = form
						break
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// By parameter of the body `root`: the items that it takes the parameter for.
	private func itemsByParameter(ofRoot root: Int) -> [Property: [Int32]] {
		GenerationWork.record(bodies[root].items.count, by: .answeringReadsFromAbove)
		return Dictionary(grouping: bodies[root].items.indices.lazy.map(Int32.init)) { ScopeGenerator.publicMockParameterProperty(of: bodies[root].items[Int($0)].property) }
	}

	/// `items`, and every item that these can't be built without.
	private func itemsNeeded(by items: [Int32], needing itemsNeededByItem: [[Int32]]) -> Set<Int32> {
		var pending = items
		var steps = 0
		var needed = Set(items)
		while let item = pending.popLast() {
			steps += itemsNeededByItem[Int(item)].count
			pending.append(contentsOf: itemsNeededByItem[Int(item)].filter { needed.insert($0).inserted })
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return needed
	}

	/// By item of the body `root`: the items that it can't be built without. The last entry holds what the root's own
	/// initializer takes.
	private func itemsNeededByItem(ofRoot root: Int) -> [[Int32]] {
		var itemsNeeded = [[Int32]](repeating: [], count: bodies[root].items.count + 1)
		var steps = bodies[root].reads.count
		for read in bodies[root].reads where read.isRequired {
			if case let .item(item) = read.answer {
				itemsNeeded[Int(read.spot)].append(item)
			}
		}
		for call in bodies[root].calls {
			steps += call.answers.count
			for (row, answer) in zip(bodies[Int(call.body)].rows, call.answers) where row.isRequired {
				if case let .item(item) = answer {
					itemsNeeded[Int(call.spot)].append(item)
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return itemsNeeded
	}

	/// Marks each value that a type instantiates and nothing in the module builds, where some type declares a lazy wrapper of
	/// the label that would give it as an instance, or a mock has another value of the same label and type
	/// (`TypeBody.ReadValue.isTakenForItself`). The work grows with what the bodies declare and read.
	private mutating func takeValuesBesideLazyWrappers() {
		let instances = Set(bodies.lazy.flatMap { body in
			(body.items.map(\.property) + body.forwarded).compactMap { property in
				property.typeDescription.lazilyInstantiatedInstanceType.map { Property(label: property.label, typeDescription: $0).asUnwrappedProperty }
			}
		})
		var valuesHeldTwice = Set<Property>()
		for body in bodies where body.isRoot {
			var held = Set<Property>()
			for value in body.forwarded where !held.insert(value.asUnwrappedProperty).inserted {
				valuesHeldTwice.insert(value.asUnwrappedProperty)
			}
		}
		GenerationWork.record(bodies.reduce(0) { $0 + $1.items.count + 2 * $1.forwarded.count + $1.reads.count }, by: .answeringReadsFromAbove)
		guard !instances.isEmpty || !valuesHeldTwice.isEmpty else { return }
		for index in bodies.indices {
			// What a library's call or a level reads is no dependency of a type.
			guard case .type = bodies[index].kind else { continue }
			for read in bodies[index].reads.indices where instantiatesUnbuilt(bodies[index].reads[read], in: bodies[index], forMockGeneration: true) {
				var value = values[Int(bodies[index].reads[read].value)]
				// At a place that a public mock leaves open, the type also reads for its caller what the place may read.
				let taken = bodies[index].scope.instantiable.dependencies[Int(bodies[index].reads[read].dependency)].property
				guard value.property.label == taken.label, instances.contains(value.property) || valuesHeldTwice.contains(value.property) else { continue }
				value.isTakenForItself = true
				bodies[index].reads[read].value = self.index(of: value)
			}
		}
	}

	/// Marks each value that a type renames only if available and also receives under its own label, where a type reads that
	/// label in another form (`TypeBody.ReadValue.isRenamedBesideReceive`), so that a mock may answer the two apart. The work
	/// grows with the bodies' reads and the values.
	private mutating func readRenamesBesideReceives() {
		var types = [String: Set<Property>]()
		for value in values {
			types[value.property.label, default: []].insert(value.property)
		}
		GenerationWork.record(values.count + bodies.reduce(0) { $0 + $1.reads.count }, by: .answeringReadsFromAbove)
		for index in bodies.indices {
			// What a library's call or a level reads is no dependency of a type, and none of it a rename.
			guard case .type = bodies[index].kind else { continue }
			let dependencies = bodies[index].scope.instantiable.dependencies
			var received = Set<Int32>()
			var renamed = [Int]()
			for (position, read) in bodies[index].reads.enumerated() where !read.isRequired && !read.isUnprovided && types[values[Int(read.value)].property.label, default: []].count > 1 {
				switch dependencies[Int(read.dependency)].source {
				case .received: received.insert(read.value)
				case .aliased: renamed.append(position)
				case .instantiated, .forwarded: continue
				}
			}
			for position in renamed where received.contains(bodies[index].reads[position].value) {
				var value = values[Int(bodies[index].reads[position].value)]
				value.isRenamedBesideReceive = true
				bodies[index].reads[position].value = self.index(of: value)
			}
		}
	}

	/// Marks each value that a type renames as an optional (`ofType: Lamp?.self`), where a mocked type forwards it so and
	/// `mock()` takes an override in front of it: such a rename names the forwarded value, as in an app. 2.4.6 hands the rename
	/// the override in a loop of which one type instantiates the value itself, and in an ordinary mock without a loop. In a
	/// loop of an ordinary mock its answer follows from how it writes the loop's functions.
	///
	/// The work grows with the values of mocks that offer overrides and, in a module that has such a mock, with the bodies'
	/// items.
	private mutating func readRenamesOfForwardedOptionals() {
		var forwarded = Set<Property>()
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			let body = bodies[root]
			GenerationWork.record(body.forwarded.count, by: .answeringReadsFromAbove)
			forwarded.formUnion(body.forwarded.indices.lazy.filter { body.origin(ofForwarded: Int32($0)) == .declaredByTypeBesideOverride }.map { body.forwarded[$0].asUnwrappedProperty })
		}
		guard !forwarded.isEmpty else { return }
		GenerationWork.record(bodies.reduce(0) { $0 + $1.items.count }, by: .answeringReadsFromAbove)
		for index in bodies.indices {
			for item in bodies[index].items {
				guard case let .alias(fulfilling, read, _, _) = item.kind, fulfilling.typeDescription.isOptional, !bodies[index].reads[Int(read)].isUnprovided, forwarded.contains(fulfilling.asUnwrappedProperty) else { continue }
				var value = values[Int(bodies[index].reads[Int(read)].value)]
				value.isRenamedAsOptional = true
				bodies[index].reads[Int(read)].value = self.index(of: value)
			}
		}
	}

	/// The number of the loop of types each body is in. A type's plain body and its `@Sendable` one are in one loop: a loop
	/// that a `Sendable` builder closes leads from the plain body to the `@Sendable` one. A type that a fill builds is apart
	/// from the same type outside every fill, as only the call leads from the one to the other. The work grows with the calls.
	private func loopsOfTypes() -> [Int] {
		var bodiesByType = [ObjectIdentifier: (outsideFills: Int?, inFill: Int?)]()
		let bodyOfType = bodies.indices.map { index in
			guard case .type = bodies[index].kind, !bodies[index].isRoot else { return index }
			let type = ObjectIdentifier(bodies[index].scope.identity)
			if bodies[index].isBuiltInFill {
				let body = bodiesByType[type]?.inFill ?? index
				bodiesByType[type, default: (nil, nil)].inFill = body
				return body
			} else {
				let body = bodiesByType[type]?.outsideFills ?? index
				bodiesByType[type, default: (nil, nil)].outsideFills = body
				return body
			}
		}
		var called = [Set<Int>](repeating: [], count: bodies.count)
		for index in bodies.indices {
			GenerationWork.record(1 + bodies[index].calls.count, by: .answeringReadsFromAbove)
			called[bodyOfType[index]].formUnion(bodies[index].calls.lazy.map { bodyOfType[Int($0.body)] })
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: called)
		return bodyOfType.map { loops[$0] }
	}

	/// Answers with nothing each of `rows`, and each row of a caller that hands only those on, where no read and no call uses
	/// the row any more: a function would take the value, and a `@Sendable` one capture it, for nobody.
	///
	/// The work grows with the bodies' reads and what their calls hand, in a module that has such a row.
	private mutating func leaveOutUnusedRows(_ rows: [RowOfBody]) {
		guard !rows.isEmpty else { return }
		var steps = 0
		var useCounts = [RowOfBody: Int]()
		var uses = [RowOfBody: [(body: Int, call: Int)]]()
		for index in bodies.indices {
			steps += bodies[index].reads.count
			for case let .row(row) in bodies[index].reads.lazy.map(\.answer) {
				useCounts[RowOfBody(body: index, row: Int(row)), default: 0] += 1
			}
			for (call, called) in bodies[index].calls.enumerated() {
				steps += called.answers.count
				for (row, answer) in called.answers.enumerated() {
					uses[RowOfBody(body: Int(called.body), row: row), default: []].append((index, call))
					if case let .row(above) = answer {
						useCounts[RowOfBody(body: index, row: Int(above)), default: 0] += 1
					}
				}
			}
		}
		var pending = rows
		var isLeftOut = Set<RowOfBody>()
		while let row = pending.popLast() {
			steps += 1
			guard useCounts[row, default: 0] == 0, isLeftOut.insert(row).inserted else { continue }
			for (index, call) in uses[row, default: []] {
				if case let .row(above) = bodies[index].calls[call].answers[row.row] {
					useCounts[RowOfBody(body: index, row: Int(above)), default: 0] -= 1
					pending.append(RowOfBody(body: index, row: Int(above)))
				}
				bodies[index].calls[call].answers[row.row] = .nothing
				bodies[index].calls[call].forms[row.row] = []
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// Marks the rows that no type reads, since each type around the reader needs the label in another form
	/// (`TypeBody.Row.isHiddenFromReaders`), where some mock offers an override of what is received only if available. The work
	/// grows with the bodies’ rows and reads and what their calls hand.
	private mutating func markRowsHiddenFromReaders() {
		guard roots.contains(where: { bodies[$0].offersOverridesOfOnlyIfAvailable }) else { return }
		let rowsRead = rowsLeadingToReader()
		for index in bodies.indices {
			for row in bodies[index].rows.indices {
				bodies[index].rows[row].isHiddenFromReaders = !rowsRead.contains(RowOfBody(body: index, row: row))
			}
		}
	}

	/// Answers with `nil`, in each mock's root, what a type instantiates only if available and nothing in the module builds,
	/// where another type receives the override of that value: the type declares a value of its own, which an app leaves
	/// `nil`, and hides from what it builds what the mock hands on under the label. Only an override that some type beneath the
	/// mock reads under a rename (`overridesReadUnderRename()`) reaches those, as the mock binds it under a name of its own.
	/// The override stands in for the type’s own value only where no other type receives it, where the mocked type
	/// instantiates the value only if available too, or where the mock also makes the value for a type that requires it, so
	/// that the override again has a name of its own. A type that needs the label in another form, itself or beneath it,
	/// doesn’t count as one that receives it. All of this is as in 2.4.6.
	///
	/// The work grows with the roots' items and reads, what their calls hand and their types’ dependencies.
	private mutating func leaveOutOverridesOfDeclaredValues() {
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			let body = bodies[root]
			GenerationWork.record(body.items.count, by: .answeringReadsFromAbove)
			let made = Set(body.items.lazy.filter { $0.origin == .madeForTypesBeneath }.map(\.property.instanceOrValue))
			let received = overridesReceived(fromRoot: body).subtracting(made)
			guard !received.isEmpty else { continue }
			for (call, called) in body.calls.enumerated() {
				for (row, answer) in called.answers.enumerated() where body.origin(of: answer) == .overrideOfOnlyIfAvailable {
					let held = bodies[Int(called.body)].rows[row]
					let value = values[Int(held.value)]
					let property = value.property.instanceOrValue
					guard isUnprovided(held), received.contains(property), !value.passesUnprovided || !body.overridesReadUnderRename.contains(property) else { continue }
					bodies[root].calls[call].answers[row] = .nothing
					bodies[root].calls[call].forms[row] = []
				}
			}
		}
	}

	/// The values that a type receives only if available and an override of the mock whose root is `root` gives, but for the
	/// reads of `isUnprovided(_:)`, the rows hidden from their readers (`TypeBody.Row.isHiddenFromReaders`) and what the mocked
	/// type instantiates itself. The work grows with the root's reads, what its own calls hand and the mocked type's
	/// dependencies.
	func overridesReceived(fromRoot root: TypeBody) -> Set<Property> {
		GenerationWork.record(root.scope.instantiable.dependencies.count + root.reads.count + root.calls.reduce(0) { $0 + $1.answers.count }, by: .answeringReadsFromAbove)
		let readByRoot = root.reads.lazy.filter { !$0.isUnprovided && root.origin(of: $0.answer)?.isOverride == true }.map { values[Int($0.value)].property.instanceOrValue }
		let readBeneath = root.calls.lazy.flatMap { call in
			zip(bodies[Int(call.body)].rows, call.answers).lazy.filter { row, answer in
				!isUnprovided(row) && !row.isHiddenFromReaders && root.origin(of: answer)?.isOverride == true
			}.map { row, _ in values[Int(row.value)].property.instanceOrValue }
		}
		return root.overridesReceivedByRoot.union(readByRoot).union(readBeneath)
			.subtracting(root.scope.instantiable.dependencies.lazy.filter(\.isInstantiatedOnlyIfAvailable).map(\.property.instanceOrValue))
	}

	/// Whether each type that reads `row` instantiates its value only if available, where nothing in the module builds it, or
	/// stands beneath a type that does.
	func isUnprovided(_ row: TypeBody.Row) -> Bool {
		values[Int(row.value)].passesUnprovided || row.isDeclaredOnlyIfAvailable
	}

	/// A property as the calls on one loop of types tell it apart from the others that build its type: a constant and both lazy
	/// wrappers of a label and type are one, and each of the four instantiators is one of its own.
	private struct CallOnLoop: Hashable {
		init(of call: TypeBody.Call, from body: TypeBody, building type: Int) {
			self.type = type
			property = body.items[Int(call.spot)].property.instanceOrValue
		}

		let type: Int
		let property: Property
	}

	/// Marks each call of a plain function that a loop of types goes on around through a `Sendable` wrapper and makes again, for
	/// the same property, in a `@Sendable` function (`TypeBody.Call.isRepeatedInSendableFunction`).
	///
	/// A loop that another module's library type closes, since the module's types fill its place, is none here: what the mock
	/// builds before that library type stands outside each round, so it gets what a test passes for the value.
	///
	/// The work grows with the bodies and their calls, in a module where a type declares a value that nothing provides.
	private mutating func markCallsRepeatedInSendableFunctions() {
		guard bodies.contains(where: \.declaresUnprovidedValue), bodies.contains(where: \.isSendable) else { return }
		GenerationWork.record(bodies.reduce(bodies.count) { $0 + 3 * $1.calls.count }, by: .answeringReadsFromAbove)
		var typesByIdentity = [ObjectIdentifier: Int]()
		let typeByBody = bodies.map { body in
			let type = typesByIdentity[ObjectIdentifier(body.scope.identity)] ?? typesByIdentity.count
			typesByIdentity[ObjectIdentifier(body.scope.identity)] = type
			return type
		}
		var arrows = [Set<Int>](repeating: [], count: typesByIdentity.count)
		for (index, body) in bodies.enumerated() where Self.bindsItems(body.kind) {
			arrows[typeByBody[index]].formUnion(body.calls.lazy.map { typeByBody[Int($0.body)] })
		}
		let loopByType = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var loopsEnteringSendableFunctions = Set<Int>()
		var callsInSendableFunctions = Set<CallOnLoop>()
		for (index, body) in bodies.enumerated() {
			for call in body.calls where bodies[Int(call.body)].isSendable && loopByType[typeByBody[Int(call.body)]] == loopByType[typeByBody[index]] {
				callsInSendableFunctions.insert(CallOnLoop(of: call, from: body, building: typeByBody[Int(call.body)]))
				if !body.isSendable {
					loopsEnteringSendableFunctions.insert(loopByType[typeByBody[index]])
				}
			}
		}
		for (index, body) in bodies.enumerated() where !body.isSendable {
			for (call, called) in body.calls.enumerated() where !bodies[Int(called.body)].isSendable {
				let type = typeByBody[Int(called.body)]
				bodies[index].calls[call].isRepeatedInSendableFunction = loopsEnteringSendableFunctions.contains(loopByType[type])
					&& callsInSendableFunctions.contains(CallOnLoop(of: called, from: body, building: type))
			}
		}
	}

	/// Hands the types beneath a mock's root what the mock makes, behind the override that a test may set
	/// (`valuesMadeBehindOverrides()`).
	private mutating func handValuesMadeBehindOverrides() {
		for (root, call, row, item, override) in valuesMadeBehindOverrides() {
			bodies[root].overridesBeforeMadeValues[item] = override
			bodies[root].calls[call].answers[row] = .item(item)
			bodies[root].calls[call].forms[row].insert(.isBehindOverride)
		}
	}

	/// Joins the row of what is read past a type that instantiates a value only if available, where nothing builds it
	/// (`TypeBody.ReadValue.passesUnprovided`), with the row of what such a type itself gets, or else the row of the value
	/// itself, so that a function takes the value once: every call of a body answers the two alike, with what the caller holds
	/// or was handed for the label. A `@Sendable` function keeps both, since a mock decides for each whether the function may
	/// capture it. So does a body that some mock’s root hands `nil` for the one and an override for the other
	/// (`leaveOutOverridesOfDeclaredValues()`), or an override for the one and what the mock makes behind it for the other
	/// (`handValuesMadeBehindOverrides()`), or the forwarded value for the one and `nil` for the other, past a type that leaves
	/// the optional `nil` itself (`valuesInOrder(_:for:at:in:)`), and each body that hands the two on.
	///
	/// The work grows with the bodies' rows and reads and what their calls hand, in a module that has such a row.
	private mutating func joinRowsAnsweredAlike() {
		var steps = 0
		var ownRows = [RowOfBody: Int]()
		for (index, body) in bodies.enumerated() where !body.isRoot {
			let rowsPast = body.rows.indices.filter { values[Int(body.rows[$0].value)].passesUnprovided && !values[Int(body.rows[$0].value)].isUnprovidedInSendableFunction }
			guard !rowsPast.isEmpty else { continue }
			steps += body.rows.count
			let rowByValue = Dictionary(body.rows.indices.filter { !body.rows[$0].isReadOnlyBeneath && !body.rows[$0].isEnteredWithLoop }.map { (values[Int(body.rows[$0].value)], $0) }, uniquingKeysWith: { first, _ in first })
			for row in rowsPast {
				var own = values[Int(body.rows[row].value)]
				own.passesUnprovided = false
				let value = own
				own.isGivenOnlyByOverride = true
				ownRows[RowOfBody(body: index, row: row)] = rowByValue[own] ?? rowByValue[value]
			}
		}
		guard !ownRows.isEmpty else { return }
		var rowsKeptApart = [RowOfBody]()
		for root in roots where bodies[root].offersOverridesOfOnlyIfAvailable {
			for call in bodies[root].calls {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					let called = RowOfBody(body: Int(call.body), row: row)
					guard let own = ownRows[called] else { continue }
					let isRenamedPastOwnOptional = answer == .nothing && call.answers[own] != .nothing && values[Int(bodies[called.body].rows[row].value)].isRenamedAsOptional
					if isRenamedPastOwnOptional || answer != .nothing && call.answers[own] == .nothing || call.forms[own].contains(.isBehindOverride) {
						rowsKeptApart.append(called)
					}
				}
			}
		}
		if !rowsKeptApart.isEmpty {
			var rowsHandedOn = [RowOfBody: [RowOfBody]]()
			for index in bodies.indices {
				for call in bodies[index].calls {
					steps += call.answers.count
					for case let (row, .row(above)) in call.answers.enumerated() where ownRows[RowOfBody(body: Int(call.body), row: row)] != nil {
						rowsHandedOn[RowOfBody(body: index, row: Int(above)), default: []].append(RowOfBody(body: Int(call.body), row: row))
					}
				}
			}
			while let row = rowsKeptApart.popLast() {
				guard ownRows.removeValue(forKey: row) != nil else { continue }
				rowsKeptApart += rowsHandedOn[row, default: []]
			}
		}
		func joined(_ answer: TypeBody.Answer, in index: Int) -> TypeBody.Answer {
			if case let .row(row) = answer, let own = ownRows[RowOfBody(body: index, row: Int(row))] {
				.row(Int32(own))
			} else {
				answer
			}
		}
		for index in bodies.indices {
			steps += bodies[index].reads.count
			for read in bodies[index].reads.indices {
				bodies[index].reads[read].answer = joined(bodies[index].reads[read].answer, in: index)
			}
			for call in bodies[index].calls.indices {
				steps += bodies[index].calls[call].answers.count
				for row in bodies[index].calls[call].answers.indices {
					bodies[index].calls[call].answers[row] = joined(bodies[index].calls[call].answers[row], in: index)
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		leaveOutUnusedRows(Array(ownRows.keys))
	}

	/// The labels that anything in the module gives a value for: what a type builds, renames or is forwarded, and what a mock
	/// takes or offers an override for. What a library hands on at a place answers no such read
	/// (`lookUp(_:at:inLevel:)`). `nil` where no type instantiates only if available what nothing in the module builds, as
	/// only such a read asks.
	///
	/// Without this, such a read of a label nothing gives would go up through every type around it, as far as the mock, and
	/// through every type of a loop. The work grows with the bodies' items, in a module that has such a read.
	private func labelsGivenBesideUnprovidedReads() -> Set<String>? {
		guard bodies.contains(where: { $0.reads.contains(where: \.isUnprovided) }) else { return nil }
		var steps = 0
		var labels = Set<String>()
		for body in bodies {
			for item in body.items where !Self.isUnprovided(item) {
				labels.insert(item.property.label)
			}
			labels.formUnion(body.forwarded.lazy.map(\.label))
			steps += body.items.count + body.forwarded.count
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return labels
	}

	/// Splits each row that a body other than a mock's root hands a type only from an override, because what the type's body
	/// needs hides the label, though not from every type beneath. The work grows as `optionalRows(of:)`'s and what the
	/// bodies' calls hand.
	/// - Returns: The second row of each row split.
	private mutating func splitRowsLeftToOverrides() -> [RowOfBody: Int32] {
		let optionalRowsByBody = bodies.map(optionalRows(of:))
		var rowsLeftOut = [RowOfBody]()
		for body in bodies where !body.isRoot {
			for called in body.calls {
				GenerationWork.record(1 + optionalRowsByBody[Int(called.body)].count, by: .answeringReadsFromAbove)
				for optionalRow in optionalRowsByBody[Int(called.body)] where isLeftToOverride(called, row: optionalRow.row, isHiddenByCalledBody: optionalRow.isHidden, by: body) {
					rowsLeftOut.append(RowOfBody(body: Int(called.body), row: optionalRow.row))
				}
			}
		}
		guard !rowsLeftOut.isEmpty else { return [:] }
		let rowsHidden = rowsHidden(optionalRowsByBody: optionalRowsByBody)
		return splitRows(rowsReadBeneath(rowsLeftOut, rowsHidden: rowsHidden), exceptFor: rowsHidden, placesReadSecondRow: true)
	}

	/// Notes at each mocked type which of `loops` its type stands in where another type builds it, and at each public mock's
	/// which it enters through a property of the loop. The work grows with the bodies and their calls.
	private mutating func noteLoopsOfMockedTypes(_ loops: [Int]) {
		GenerationWork.record(2 * bodies.count, by: .answeringReadsFromAbove)
		var loopsByType = [TypeDescription: Set<Int>]()
		for index in bodies.indices where !bodies[index].isRoot {
			loopsByType[bodies[index].scope.instantiable.concreteInstantiable, default: []].insert(loops[index])
		}
		for index in bodies.indices where bodies[index].isRoot {
			bodies[index].loopsOfMockedType = loopsByType[bodies[index].scope.instantiable.concreteInstantiable, default: []]
		}
		guard bodies.contains(where: \.isPublicMock) else { return }
		GenerationWork.record(bodies.reduce(0) { $0 + $1.calls.count }, by: .answeringReadsFromAbove)
		var propertiesOfLoops = Set<LoopEntry>()
		for index in bodies.indices {
			for call in bodies[index].calls where loops[Int(call.body)] == loops[index] {
				propertiesOfLoops.insert(entry(by: call, of: bodies[index]))
			}
		}
		for index in bodies.indices where bodies[index].isPublicMock {
			var loopsEntered = Set<Int>()
			for call in bodies[index].calls where propertiesOfLoops.contains(entry(by: call, of: bodies[index])) {
				loopsEntered.insert(loops[Int(call.body)])
			}
			bodies[index].loopsEnteredThroughOwnProperty = loopsEntered.subtracting(bodies[index].loopsOfMockedType)
		}
	}

	/// Splits each row of a type in a loop of `loops` that both a reader outside the loop, or the type itself, reads and the
	/// type passes on in the loop, where a type of the loop needs the label in another form: a mock may hand the one a
	/// value and the other `nil` (`rowsLeftToOverrides(ofBody:…)`). The work grows with the bodies' reads, what their calls hand
	/// and the types' dependencies.
	/// - Returns: The second row of each row split, which the loop passes on.
	private mutating func splitRowsPassedOnInLoops(_ loops: [Int]) -> [RowOfBody: Int32] {
		var labelsHiddenByLoop = [Int: Set<String>]()
		for index in bodies.indices where !bodies[index].isRoot {
			let callsInLoop = bodies[index].calls.filter { loops[Int($0.body)] == loops[index] }
			guard !callsInLoop.isEmpty else { continue }
			labelsHiddenByLoop[loops[index], default: []].formUnion(labelsHidden(by: bodies[index], from: callsInLoop))
		}
		var rowsByBody = [Int: [Int]]()
		var rowsReadBeside = Set<RowOfBody>()
		var steps = 0
		for index in bodies.indices where !bodies[index].isRoot {
			guard let labels = labelsHiddenByLoop[loops[index]], !labels.isEmpty else { continue }
			let body = bodies[index]
			var readRows = Set<Int>()
			var passedRows = Set<Int>()
			var calledRows = [(row: Int, called: RowOfBody)]()
			steps += body.reads.count
			for case let .row(row) in body.reads.lazy.map(\.answer) {
				readRows.insert(Int(row))
			}
			for call in body.calls {
				steps += call.answers.count
				for case let (calledRow, .row(row)) in call.answers.enumerated() {
					if loops[Int(call.body)] == loops[index] {
						passedRows.insert(Int(row))
					} else {
						readRows.insert(Int(row))
						calledRows.append((Int(row), RowOfBody(body: Int(call.body), row: calledRow)))
					}
				}
			}
			let rows = readRows.intersection(passedRows).filter { !body.rows[$0].isRequired && labels.contains(values[Int(body.rows[$0].value)].property.label) }
			guard !rows.isEmpty else { continue }
			rowsByBody[index] = rows.sorted()
			rowsReadBeside.formUnion(calledRows.lazy.filter { rows.contains($0.row) }.map(\.called))
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return splitRows(rowsByBody, exceptFor: rowsReadBeside, placesReadSecondRow: false)
	}

	/// Splits each of `rowsByBody`, which a caller answers with `nil` though not every type beneath the body gets `nil`, in
	/// two: the row itself, which the body’s type reads and hands to each of `rowsHidden`, which get the `nil` too, and a
	/// second one of the same value, which every other type beneath reads, and what fills the type’s open places where
	/// `placesReadSecondRow` is true. Each caller answers both alike.
	///
	/// The work grows with the bodies' rows and what their calls hand, in a module that has such a row.
	/// - Returns: The second row of each row split.
	private mutating func splitRows(_ rowsByBody: [Int: [Int]], exceptFor rowsHidden: Set<RowOfBody>, placesReadSecondRow: Bool) -> [RowOfBody: Int32] {
		guard !rowsByBody.isEmpty else { return [:] }
		var secondRows = [RowOfBody: Int32]()
		for (body, rows) in rowsByBody {
			for row in rows {
				secondRows[RowOfBody(body: body, row: row)] = Int32(bodies[body].rows.count)
				bodies[body].rows.append(bodies[body].rows[row])
				bodies[body].rows[bodies[body].rows.count - 1].isReadOnlyBeneath = true
			}
		}
		for body in rowsByBody.keys where placesReadSecondRow {
			for read in readsForPlaces(of: bodies[body]) {
				guard case let .row(row) = bodies[body].reads[Int(read)].answer, let second = secondRows[RowOfBody(body: body, row: Int(row))] else { continue }
				bodies[body].reads[Int(read)].answer = .row(second)
			}
		}
		var steps = 0
		for index in bodies.indices {
			for call in bodies[index].calls.indices {
				let called = Int(bodies[index].calls[call].body)
				let handed = bodies[index].calls[call]
				steps += handed.answers.count
				/// What the second row of the caller’s gives where it has one.
				func fromSecondRow(_ answer: TypeBody.Answer) -> TypeBody.Answer {
					if case let .row(above) = answer, let second = secondRows[RowOfBody(body: index, row: Int(above))] {
						.row(second)
					} else {
						answer
					}
				}
				for (row, answer) in handed.answers.enumerated() {
					bodies[index].calls[call].answers[row] = rowsHidden.contains(RowOfBody(body: called, row: row)) ? answer : fromSecondRow(answer)
				}
				for row in rowsByBody[called] ?? [] {
					bodies[index].calls[call].answers.append(fromSecondRow(handed.answers[row]))
					bodies[index].calls[call].forms.append(handed.forms[row])
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return secondRows
	}

	/// The properties a read may ask for that `binding` of `body` gives, as `form(of:givenBy:)` finds them: its own, the one it
	/// wraps in an optional, and the instance of a lazy wrapper.
	private func properties(givenBy binding: Binding, in body: TypeBody) -> Set<Property> {
		let property = switch binding {
		case let .item(item): body.items[Int(item)].property
		case let .forwarded(position): body.forwarded[Int(position)]
		}
		return Set([property, property.asUnwrappedProperty] + (property.typeDescription.lazilyInstantiatedInstanceType.map { [Property(label: property.label, typeDescription: $0)] } ?? []))
	}

	/// The rows of calls, in the bodies of types a mock builds, that nothing answers and that only what fills a place of another
	/// module takes, and how many answers finding them looked at. A row that a type reads too, at any depth beneath the call,
	/// isn't one of them. A place that the type declares itself reads nothing that the type builds only after it, since the
	/// place’s signature lists no such value.
	private func answersOfPlacesByNothing() -> (rows: [(body: Int, call: Int, row: Int)], steps: Int) {
		func isNothing(_ answer: TypeBody.Answer) -> Bool {
			if case .nothing = answer {
				true
			} else {
				false
			}
		}
		var steps = 0
		var rowsOfTypes = Set<RowOfBody>()
		var toVisit = [RowOfBody]()
		func note(_ answer: TypeBody.Answer, in body: Int) {
			steps += 1
			if case let .row(row) = answer {
				let read = RowOfBody(body: body, row: Int(row))
				if rowsOfTypes.insert(read).inserted {
					toVisit.append(read)
				}
			}
		}
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		for (index, body) in bodies.enumerated() {
			let fields = Set(body.levelUses.lazy.flatMap(\.fields))
			for (position, read) in body.reads.enumerated() where !fields.contains(Int32(position)) {
				note(read.answer, in: index)
			}
			for (call, called) in body.calls.enumerated() {
				callers[Int(called.body)].append((index, call))
			}
		}
		while let row = toVisit.popLast() {
			for (caller, call) in callers[row.body] {
				note(bodies[caller].calls[call].answers[row.row], in: caller)
			}
		}
		var rows = [(body: Int, call: Int, row: Int)]()
		for (index, body) in bodies.enumerated() where !body.isRoot {
			guard case .type = body.kind else { continue }
			for (call, called) in body.calls.enumerated() {
				for (row, answer) in called.answers.enumerated() where isNothing(answer) {
					let read = RowOfBody(body: Int(called.body), row: row)
					if !bodies[read.body].rows[row].isRequired, !rowsOfTypes.contains(read) {
						rows.append((index, call, row))
					}
				}
			}
		}
		return (rows, steps)
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	/// - Parameters:
	///   - bindings: The bindings of the value's label that may give it, in the order `body` declares them.
	///   - readsPastUnbound: Whether a declaration that is still to be bound leaves the read to a value further out, as in a
	///     mock. What a test builds may need the builder through which a mock builds its mocked type again, and the next round
	///     needs what holds it, which only a value further out can stand for.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, isRequired: Bool, in body: TypeBody, bindings: [Binding], readsPastUnbound: Bool) -> (TypeBody.Answer?, ReadForm) {
		// Only the root decides whether it is `nil`, so no plain function between answers it.
		guard !value.isUnprovidedInSendableFunction || body.isSendable || body.isRoot else { return (nil, []) }
		for binding in valuesInOrder(bindings, for: value, at: spot, in: body) {
			switch binding {
			case let .item(index):
				let item = body.items[Int(index)]
				// A rename that keeps its label reads the declaration above it, never itself.
				if index == spot, case .alias = item.kind {
					continue
				}
				// What nothing in the module builds hides nothing from a read made only if available. A type that needs the label
				// from above gets the `nil` of the type that builds it, bound before it.
				if index != spot, Self.hidesNoDeclaration(item), !isRequired || index > spot {
					continue
				}
				guard let form = Self.form(of: value, givenBy: item.boundProperty) else { continue }
				if spot < body.items.count, item.loop >= 0, body.items[Int(spot)].loop == item.loop {
					return (.made(index), form)
				} else if index < spot {
					return (.item(index), form)
				} else if readsPastUnbound, !body.isRoot {
					continue
				} else {
					// The nearest declaration hides every one further out, also while it is still to be bound.
					return (isRequired ? .notBoundYet : .nothing, [])
				}
			case let .forwarded(position):
				guard let form = Self.form(of: value, givenByForwarded: position, in: body) else { continue }
				return (.forwarded(position), form)
			}
		}
		if value.passesUnprovided, !body.isRoot, bindings.contains(where: { gives($0, value, in: body) }) {
			// What a type is forwarded or builds is nearer than an override of the mock’s, and no such value.
			return (.nothing, [])
		}
		// A mock root offers every override there is.
		return ((value.isGivenOnlyByOverride || value.passesUnprovided) && body.isRoot ? .nothing : nil, [])
	}

	/// Whether `binding` of `body` gives `value`, and is no declaration that nothing in the module builds.
	private func gives(_ binding: Binding, _ value: TypeBody.ReadValue, in body: TypeBody) -> Bool {
		switch binding {
		case let .item(item):
			!Self.isUnprovided(body.items[Int(item)]) && Self.form(of: value, givenBy: body.items[Int(item)].boundProperty) != nil
		case let .forwarded(position):
			Self.form(of: value, givenByForwarded: position, in: body) != nil
		}
	}

	/// Whether `item` is what a type instantiates only if available and nothing in the module builds. The type reads it from
	/// a mock's overrides and declares no value by it, so it hides nothing from a read made only if available, while a read that
	/// requires the optional value gets this type's.
	static func isUnprovided(_ item: TypeBody.Item) -> Bool {
		if case .alias(_, _, _, reference: nil) = item.kind {
			true
		} else {
			false
		}
	}

	/// Whether a read made only if available goes past `item`, which nothing in the module builds. The builder that a mock
	/// takes for the place of a public mock built inline makes a value, which the types beneath it read as they would the one
	/// that a finished app builds there.
	private static func hidesNoDeclaration(_ item: TypeBody.Item) -> Bool {
		isUnprovided(item) && !item.mayBeBuiltByMock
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
	///
	/// A library holds what its own types declare, never an override of a mock that calls it. So a value that only an override
	/// gives isn't one of the fields, as it is no value a type forwards or builds (`valuesInOrder(_:for:at:in:)`), and nor is
	/// one read past a type that instantiates it only if available.
	///
	/// `isHidden` says whether a type of the library between the call and the place the member fills forwards or builds the
	/// label in another form, where no field gives the value. That declaration is nearer to the fill than every one of the
	/// library's caller, so a mock hands a read made only if available `nil`, as an app does, also where the caller's module
	/// can't see the library's type. A wrapper the library makes around a value it is handed is no declaration, and nor is what
	/// a public mock binds before its tree because some type of it receives the label, perhaps only one beside the place.
	private static func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, inLevel body: TypeBody) -> (TypeBody.Answer?, ReadForm, isHidden: Bool) {
		guard body.members.indices.contains(Int(spot)) else { return (nil, [], isHidden: false) }
		let member = body.members[Int(spot)]
		let isGivenByFields = !value.isGivenOnlyByOverride && !value.passesUnprovided
		var isHidden = false
		for field in (member.positionsByLabel[value.property.label] ?? []).reversed() {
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
				if isGivenByFields {
					return (.field(member: spot, field: Int32(field)), member.carriesSharedLazyValue[field] && form.contains(.isDeclaredLazy) ? [.exists, .isLazy, .isGeneratedWrapper] : form, isHidden: false)
				}
			} else {
				isHidden = isHidden || member.handedWrappers[field] == nil && !member.boundByPublicMockRoot[field]
			}
		}
		return (nil, [], isHidden: isHidden)
	}

	/// Whether a fill that reads the label of `field`, which a place in `level` holds, reads the declaration itself, not the
	/// wrapper another library makes around its value further out: where the place is the called library's own and holds
	/// what that library's caller hands it, and where a library declares the value as a `LazilyInstantiated`, so that a
	/// `@Sendable` function which would capture that declaration is refused.
	private static func passesWrappers(_ field: SeamSignature.Hole.Field, ofPlaceIn level: SeamSignature.ScopeEnum.Key, inCallOf calledType: TypeDescription, isReachedAgain: Bool, isHandedOnInEveryRound: Bool) -> Bool {
		if let origin = field.seamParameterOrigin {
			isHandedOnInEveryRound || !isReachedAgain && level.seamType == calledType && origin.seamType == calledType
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

	/// Whether `value`, read at the member `spot` of a level's body, is a read only if available of the value in whose own tree
	/// the member leads on, which finds nothing: the library declares the value nearer to the fill than whatever the call finds
	/// under its label, and has not made it yet.
	private static func readsValueBeingMade(_ value: TypeBody.ReadValue, isRequired: Bool, at spot: Int32, inLevel body: TypeBody) -> Bool {
		!isRequired && body.members.indices.contains(Int(spot)) && body.members[Int(spot)].labelBeingMade == value.property.label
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
			guard !value.isTakenForItself, type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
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

	/// The form that `body` gives `value` in by what it is forwarded at `position`, or `nil` where that does not give it.
	static func form(of value: TypeBody.ReadValue, givenByForwarded position: Int32, in body: TypeBody) -> ReadForm? {
		let property = body.forwarded[Int(position)]
		return (body.labelsOfMemos.contains(property.label) ? form(of: value, givenByInstanceOf: property) : nil) ?? form(of: value, givenBy: property)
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

	/// Whether each body constructs an `actor` or is called beneath one that does.
	///
	/// It visits each call of the module at most once.
	private func bodiesBuiltByActors(countingLookUpsIn lookUps: inout Int) -> [Bool] {
		var isBuiltByActor = bodies.map { !$0.formsLevel && $0.scope.instantiable.declarationType == .actorType }
		var toVisit = bodies.indices.filter { isBuiltByActor[$0] }
		while let index = toVisit.popLast() {
			lookUps += 1 + bodies[index].calls.count
			for call in bodies[index].calls where !isBuiltByActor[Int(call.body)] {
				isBuiltByActor[Int(call.body)] = true
				toVisit.append(Int(call.body))
			}
		}
		return isBuiltByActor
	}

	/// Finds the bodies whose functions call the initializer of an `actor`, and returns the indexes of the `actor`s’ own bodies.
	private mutating func findFunctionsConstructingActors() -> [Int] {
		var actors = [Int]()
		for (index, body) in bodies.enumerated() where !body.formsLevel {
			let isActor = body.scope.instantiable.declarationType == .actorType
			if isActor {
				actors.append(index)
			}
			bodies[index].handsValuesToActor = isActor
				|| body.calls.contains { $0.isInPlace && bodies[Int($0.body)].scope.instantiable.declarationType == .actorType }
		}
		return actors
	}

	/// Finds the rows whose value the initializer of an `actor` in a loop of calls takes itself (`TypeBody.rowsReadAtOnceByActor`).
	///
	/// It looks at each of `actors`, the indexes of the bodies of all `actor`s, once, and at each read of those in a loop.
	private mutating func findRowsReadAtOnce(byActors actors: [Int]) {
		var steps = actors.count
		var sendableDeclarations = SendableDeclarations(makeMentionedDeclarations: makeMentionedDeclarations)
		for index in actors {
			let body = bodies[index]
			guard isInLoop(typeOf: body) else { continue }
			steps += body.reads.count
			bodies[index].rowsReadAtOnceByActor = body.reads.compactMap { read in
				guard case let .row(row) = read.answer, read.spot == Int32(body.items.count), !read.isInSendableClosure, !read.isInClosureSentToActor, !read.isHandedToPlace else { return nil }
				let property = values[Int(read.value)].property
				return property.propertyType.isConstant && isSurelySendable(property, mentionedBy: body.scope.instantiable, readingFrom: &sendableDeclarations) ? row : nil
			}
		}
		GenerationWork.record(steps + sendableDeclarations.steps, by: .answeringReadsFromAbove)
	}

	/// Which levels of a library hold another library type’s level, and which stand beside a `Sendable` form of themselves.
	///
	/// It is made once for each library whose levels a member gives an `actor`, and reads each case of them once.
	private struct ShapesOfLevels {
		init(of scopeEnums: [SeamSignature.ScopeEnum], steps: inout Int) {
			for scopeEnum in scopeEnums {
				steps += 1 + scopeEnum.cases.count
				if scopeEnum.key.isSendable {
					typesWithSendableLevels.insert(scopeEnum.key.describedType)
				} else if scopeEnum.cases.contains(where: \.holdsLevelOfAnotherLibraryType) {
					typesHoldingLibraryTypes.insert(scopeEnum.key.describedType)
				}
			}
		}

		/// Whether Swift refused the code of SafeDI 2.4.6 for the member `enumCase` of `level`, which gives an `actor` a level
		/// that says `sending`, wherever the app’s object in it shares a value that isn’t `Sendable`.
		///
		/// It didn’t where the level is a struct of closures: Swift takes for new what such a closure returns. It did there too
		/// where the actor’s own level holds another library type’s, which a builder or a lazy value of the actor captures,
		/// where the actor is itself a library type that also fills a place of another library which holds it itself or lazily,
		/// and where a `Sendable` builder makes the level’s type again, since a `@Sendable` function then captured the value.
		/// Where that place is a builder, 2.4.6 built the unsafe app, but the level doesn’t tell the two apart, so each app whose
		/// level holds that of another library’s actor is checked.
		func isRefusedAlready(_ enumCase: SeamSignature.ScopeEnum.Case, of level: SeamSignature.ScopeEnum) -> Bool {
			if ReservedName.seamCarrier(ofEnum: level.type) != nil || typesWithSendableLevels.contains(level.key.describedType) {
				true
			} else {
				switch enumCase.kind {
				case .inner, .fill: true
				case let .nested(actorsLevel, _, _): typesHoldingLibraryTypes.contains(actorsLevel.describedType)
				case .place: false
				}
			}
		}

		/// The types whose levels that aren’t `Sendable` hold another library type’s level; `nil` is the library type itself.
		private var typesHoldingLibraryTypes = Set<TypeDescription?>()
		/// The types that have a `Sendable` level; `nil` is the library type itself.
		private var typesWithSendableLevels = Set<TypeDescription?>()
	}

	/// Marks each level whose places an `actor` keeps the objects of (`TypeBody.isBeneathActor`), so that Swift checks what those
	/// objects share (`RootCode.shared(_:erasedTo:withActor:at:in:)`): the level that a member gives an `actor` as `sending`
	/// (`SeamSignature.ScopeEnum.Case.isLevelSentToActor`), and each one that the function of such a level forms, for the places of
	/// what the `actor` builds in turn. Where a library between fills a place of the `actor`, or of what it builds, what that
	/// library asks its own caller for is beneath the `actor` too: the levels that the caller makes in the closure it hands
	/// the level's function (`TypeBody.placeBuilder`).
	///
	/// So is the level that a library puts in the place of another one, where an `actor` of the first fills that place
	/// (`SeamSignature.ScopeEnum.Case.isLevelInPlaceTakenByActor`): nothing in the library’s own code checks it.
	///
	/// Of the first kind only an app that SafeDI 2.4.6 refused is checked here (`ShapesOfLevels.isRefusedAlready(_:of:)`): of the
	/// others Swift checks what the member returns as `sending`. Of the second kind each app is checked: 2.4.6 gave its places a
	/// silent `nil`, so no object there shared anything.
	///
	/// A level that the `actor` reaches only through an instance of a type that declares itself `Sendable` isn’t marked: Swift
	/// takes the author’s word for such a type, in one module too.
	///
	/// It visits each level at most once for each `WayFromActor`, with its calls and those of its callers for the same member.
	/// Then it finds the places built with the `actor` (`findPlacesBuiltWithActors(from:)`).
	private mutating func markLevelsBeneathActors() {
		var levelsOfActors = [Int]()
		var steps = 0
		var shapesByLibrary = [TypeDescription: ShapesOfLevels]()
		for index in bodies.indices {
			guard case let .level(key) = bodies[index].kind, let builders = bodies[index].scope.seamCall?.calledBuilders, let level = builders.enumsByKey[key] else { continue }
			steps += bodies[index].calls.count
			for call in bodies[index].calls where call.within.isEmpty && Int(call.spot) < level.cases.count && level.cases[Int(call.spot)].isLevelSentToActor {
				if shapesByLibrary[key.seamType] == nil {
					shapesByLibrary[key.seamType] = ShapesOfLevels(of: builders.scopeEnums, steps: &steps)
				}
				guard shapesByLibrary[key.seamType]?.isRefusedAlready(level.cases[Int(call.spot)], of: level) == true else { continue }
				levelsOfActors.append(Int(call.body))
			}
			for call in bodies[index].calls where !call.within.isEmpty && Int(call.spot) < level.cases.count && level.cases[Int(call.spot)].isLevelInPlaceTakenByActor {
				if case let .fill(_, _, heldKey, _, _) = level.cases[Int(call.spot)].kind, case .level(heldKey) = bodies[Int(call.body)].kind {
					levelsOfActors.append(Int(call.body))
				}
			}
		}
		guard !levelsOfActors.isEmpty else { return }
		for index in levelsOfActors {
			bodies[index].isLevelOfActor = true
		}
		steps += levelsOfActors.count
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var levelTakingBuilder = [Int: Int]()
		for index in bodies.indices where bodies[index].formsLevel {
			steps += 1 + bodies[index].calls.count
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
			}
			if bodies[index].placeBuilder >= 0 {
				levelTakingBuilder[Int(bodies[index].placeBuilder)] = index
			}
		}
		var visits = levelsOfActors.map { (index: $0, way: WayFromActor.heldByActor) }
		var visited = [Set<WayFromActor>](repeating: [], count: bodies.count)
		var sendableDeclarations = SendableDeclarations(makeMentionedDeclarations: makeMentionedDeclarations)
		while let (index, wayFromAbove) = visits.popLast() {
			guard bodies[index].formsLevel else { continue }
			// What an `actor` keeps is checked again beneath a type that vouches for what it holds itself.
			let isLevelOfActor = levelType(of: index)?.declarationType == .actorType
			let way = wayFromAbove == .heldBySendableType && isLevelOfActor ? .heldByActor : wayFromAbove
			guard visited[index].insert(way).inserted else { continue }
			if way != .heldBySendableType {
				bodies[index].isBeneathActor = true
				if case let .level(key) = bodies[index].kind {
					bodies[index].isLevelOfActorsPlaces = bodies[index].scope.seamCall?.calledBuilders.enumsByKey[key]?.describesActor == true
				}
			}
			let ways = waysAlongCalls(of: index, from: way, readingFrom: &sendableDeclarations, countingStepsIn: &steps)
			steps += 1 + bodies[index].calls.count
			// What stands in the closure that a level's function takes is visited from the closure, which is reached the way that
			// leads to the place.
			for (call, wayAlongCall) in zip(bodies[index].calls, ways) where call.within.last.map({ bodies[Int(bodies[index].calls[Int($0)].body)].placeBuilder < 0 }) ?? true {
				visits.append((Int(call.body), wayAlongCall))
			}
			guard bodies[index].placeBuilder < 0 else { continue }
			for (caller, call) in callers[levelTakingBuilder[index] ?? index] {
				let calls = bodies[caller].calls
				for later in calls[(call + 1)...].prefix(while: { $0.spot == calls[call].spot }) {
					steps += 1
					if later.within.contains(Int32(call)) {
						visits.append((Int(later.body), wayIntoPlace(filledBy: Int(later.body), from: way, readingFrom: &sendableDeclarations)))
					}
				}
			}
		}
		GenerationWork.record(steps + sendableDeclarations.steps, by: .answeringReadsFromAbove)
		findPlacesBuiltWithActors(from: levelsOfActors)
	}

	/// How a level beneath an `actor` hangs on it, for `markLevelsBeneathActors()`.
	private enum WayFromActor {
		/// Each type on the way holds the next one as a plain instance.
		case heldByActor
		/// A builder or a lazy wrapper between the `actor` and the type that holds the place captures the level, so the `actor`
		/// keeps what the level reads.
		case openedByActor
		/// A type that the `actor` holds declares itself `Sendable`, `@unchecked` included. Swift takes its author’s word for
		/// what an instance holds, so an object in a place beneath it may share a value with the app.
		case heldBySendableType
	}

	/// How the level that each call of the level at `index` forms hangs on the `actor` that `way` leads down from.
	///
	/// A level read from another module’s file names its members but not their properties, so those are the type’s own. A
	/// member without one, such as a call of another library type, counts as opened: what it reads is still checked.
	private func waysAlongCalls(of index: Int, from way: WayFromActor, readingFrom sendableDeclarations: inout SendableDeclarations, countingStepsIn steps: inout Int) -> [WayFromActor] {
		let calls = bodies[index].calls
		guard way == .heldByActor, let holder = levelType(of: index), case let .level(key) = bodies[index].kind, let level = bodies[index].scope.seamCall?.calledBuilders.enumsByKey[key] else {
			return calls.map { _ in way == .heldBySendableType ? .heldBySendableType : .openedByActor }
		}
		steps += holder.dependencies.count
		let held = Dictionary(holder.dependencies.map { ($0.property.label, $0.property) }, uniquingKeysWith: { first, _ in first })
		return calls.map { call in
			// The level of a type with a tree of its own holds the root level of that tree, which is of the same instance.
			if call.within.isEmpty, Int(call.spot) < level.cases.count, case let .fill(ownLevel, _, _, _, _) = level.cases[Int(call.spot)].kind, ownLevel.seamType == key.describedType {
				return way
			}
			guard Int(call.spot) < level.cases.count, let property = held[level.cases[Int(call.spot)].name], property.propertyType.isConstant else { return .openedByActor }
			guard let type = instantiables[property.typeDescription.unwrapped], type.declarationType != .actorType, type.isDeclaredSendable else { return .heldByActor }
			// A property declared by a protocol holds the type that fulfills it, here one of the holder’s own module, since another
			// module’s may not be the one the library builds.
			let isBuiltType = type.concreteInstantiable == property.typeDescription.unwrapped ? isSurelySendable(property, mentionedBy: holder, readingFrom: &sendableDeclarations) : type.moduleName == holder.moduleName
			guard isBuiltType else { return .heldByActor }
			return .heldBySendableType
		}
	}

	/// How the level at `index`, whose type a library between builds in a place, hangs on the `actor` that `way` leads down from
	/// to that place.
	///
	/// The type’s author vouches for what it holds as the author of a type of the `actor`’s own library does. Which declaration
	/// the library between means by the type’s name decides, since another module can declare one of the same name.
	private func wayIntoPlace(filledBy index: Int, from way: WayFromActor, readingFrom sendableDeclarations: inout SendableDeclarations) -> WayFromActor {
		guard way == .heldByActor, case let .level(key) = bodies[index].kind, let describedType = key.describedType, let type = instantiables[describedType], let library = instantiables[key.seamType] else {
			return way == .heldBySendableType ? .heldBySendableType : .openedByActor
		}
		return if type.declarationType != .actorType, type.isDeclaredSendable, sendableDeclarations.contains(type, as: describedType, mentionedBy: library) {
			.heldBySendableType
		} else {
			.heldByActor
		}
	}

	/// The type whose places the level at `index` holds.
	private func levelType(of index: Int) -> Instantiable? {
		guard case let .level(key) = bodies[index].kind else { return nil }
		return instantiables[key.describedType ?? key.seamType]
	}

	/// Finds the places that the library builds while it makes the `actor` whose level leads to them (`TypeBody.placesBuiltWithActor`),
	/// from the properties on the way: the site of a place names them all, from the library type down.
	///
	/// A level hands each level it holds the number of properties between the two that no site was asked about yet, which a level
	/// without a place of its own passes on, so each property is looked at once for each site of the first places beneath it.
	/// A level reached with two numbers, as one in a loop is, or through another library counts as made later: so each is
	/// visited twice at most, in any order.
	private mutating func findPlacesBuiltWithActors(from levelsOfActors: [Int]) {
		var steps = 0
		/// The number of properties, or `nil` where the level is made later.
		var propertiesToAsk = [Int: Int?]()
		var toVisit = levelsOfActors.map { (body: $0, properties: Int?.some(0)) }
		while let (index, handed) = toVisit.popLast() {
			guard case let .level(key) = bodies[index].kind, let level = bodies[index].scope.seamCall?.calledBuilders.enumsByKey[key] else { continue }
			var properties = handed
			if let known = propertiesToAsk[index] {
				guard known != handed, known != nil else { continue }
				properties = nil
			}
			propertiesToAsk[index] = .some(properties)
			steps += 1 + level.cases.count
			bodies[index].placesBuiltWithActor = []
			var isMadeWithActor = level.describesActor || properties != 0
			var hasPlace = false
			for (spot, enumCase) in level.cases.enumerated() {
				guard let properties, !enumCase.placeSites.isEmpty else { continue }
				steps += enumCase.placeSites.count * (properties + 1)
				hasPlace = true
				if !enumCase.placeSites.allSatisfy({ $0.path.dropLast().suffix(properties).allSatisfy(\.propertyType.isConstant) }) {
					isMadeWithActor = false
				} else if enumCase.placeSites.allSatisfy({ $0.path.last?.propertyType.isConstant == true }) {
					bodies[index].placesBuiltWithActor.insert(Int32(spot))
				}
			}
			if !isMadeWithActor {
				bodies[index].placesBuiltWithActor = []
			}
			for call in bodies[index].calls where call.within.isEmpty && Int(call.spot) < level.cases.count {
				if case .nested = level.cases[Int(call.spot)].kind {
					toVisit.append((Int(call.body), isMadeWithActor ? properties.map { hasPlace ? 1 : $0 + 1 } : nil))
				}
			}
		}
		GenerationWork.record(steps, by: .findingPlacesBuiltWithActors)
	}

	/// Spells each row as explicitly as the declarations that answer it, in every call of its body and of the bodies that
	/// hand it the value: a rename that erases its value reads the value as `ofType:` names it, and `Service.self` has no
	/// `any` where the declaration, `any Service`, has one. The most explicit spelling is one of those the types write, so no
	/// order of the bodies decides it.
	///
	/// A name of another module that this module’s own type hides (`TypeDescription.hidden`) is spelled as this module’s own
	/// declarations spell the value where they alone give it: a type of this module that reads the value too takes no other,
	/// and Swift hands it on to the library’s. Where another module’s declaration gives the value as well, the row keeps the
	/// spelling of the library’s type.
	///
	/// The work grows with what the calls hand, and with the uses of a row for each more explicit spelling the row takes.
	private mutating func spellRowsAsDeclared() {
		var respelled = [(body: Int, row: Int32)]()
		if spellings.contains(where: \.typeDescription.holdsHiddenName) {
			rowsGivenByOtherModules = rowsGivenHiddenNames()
			for index in bodies.indices {
				for (row, held) in bodies[index].rows.enumerated() where !spellings[Int(held.spelling)].typeDescription.holdsHiddenName {
					respelled.append((index, Int32(row)))
				}
			}
		}
		func spell(_ row: Int32, ofBody body: Int, as declared: Property) {
			let held = bodies[body].rows[Int(row)]
			let heldType = spellings[Int(held.spelling)].typeDescription
			let property = values[Int(held.value)].property
			// Nearly every declaration spells the type as its readers do, which costs less to see than an order of the two.
			guard let type = Self.type(property.typeDescription, asSpelledBy: declared), type.asSource != heldType.asSource, type.isMoreExplicitSpelling(than: heldType), rowsGivenByOtherModules.isEmpty || !rowsGivenByOtherModules.contains(RowOfBody(body: body, row: Int(row))) || type.holdsHiddenName else { return }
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
			let handedTo = rowsHanded(Int(row), ofBody: body)
			steps += handedTo.count
			for called in handedTo {
				spell(Int32(called.row), ofBody: called.body, as: spelled)
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
	}

	/// The rows that the calls of the body at `body`, and those of the bodies beneath it, answer with its row `row`.
	private func rowsHanded(_ row: Int, ofBody body: Int) -> [RowOfBody] {
		bodies[body].uses(ofRow: row).map { RowOfBody(body: Int(bodies[body].calls[Int($0.call)].body), row: Int($0.row)) }
			+ (bodies[body].handedUses.isEmpty ? [] : bodies[body].handedUses[row].map { RowOfBody(body: Int(bodies[Int($0.body)].calls[Int($0.call)].body), row: Int($0.row)) })
	}

	/// The rows that a declaration of another module gives a value to, itself or through the rows of the bodies above, whose
	/// type is spelled with a name that this module hides. Each row is visited once, so the work grows with the calls and
	/// with the uses of the rows.
	private func rowsGivenHiddenNames() -> Set<RowOfBody> {
		var rows = Set<RowOfBody>()
		var rowsToVisit = [RowOfBody]()
		var steps = 0
		for index in bodies.indices {
			for call in bodies[index].calls {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() where declaration(answering: answer, in: bodies[index])?.typeDescription.holdsHiddenName == true {
					rowsToVisit.append(RowOfBody(body: Int(call.body), row: row))
				}
			}
		}
		while let visited = rowsToVisit.popLast() {
			guard rows.insert(visited).inserted else { continue }
			let handedTo = rowsHanded(visited.row, ofBody: visited.body)
			steps += handedTo.count
			rowsToVisit.append(contentsOf: handedTo)
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return rows
	}

	/// Throws where a type’s initializer takes a type that this module declares, and what another module’s declaration gives it
	/// is a value of that module’s type of the same name: SafeDI matches types by name, and no call could hand the one over as
	/// the other. The module’s type is a class, a struct, an actor or an enum, since what a typealias or a protocol takes may be
	/// the other module’s type too. Each read is visited once, in a module that hides a name.
	private func checkNoTypeReadsOwnTypeWhereLibraryGivesAnother() throws {
		guard !rowsGivenByOtherModules.isEmpty else { return }
		var reads = [LibraryValueReadAsOwnTypeError.Read]()
		var steps = 0
		for (index, body) in bodies.enumerated() {
			steps += body.reads.count
			for read in body.reads where read.dependency >= 0 && Int(read.spot) == body.items.count && !read.isReceivedByCalledMock && !read.isHandedToPlace {
				guard case let .row(row) = read.answer, rowsGivenByOtherModules.contains(RowOfBody(body: index, row: Int(row))), case let .simple(name, _) = spellings[Int(read.spelling)].typeDescription.unwrapped.asInstantiatedType, declaredTypeNames.isConcreteByNameOfEmittingModule[name] == true else { continue }
				let reader = body.scope.instantiable
				reads.append(LibraryValueReadAsOwnTypeError.Read(
					readerName: reader.concreteInstantiable.asSource,
					dependency: reader.dependencies[Int(read.dependency)],
					name: name,
					moduleName: declaredTypeNames.onlyModuleName(declaring: name, otherThanModuleNamed: reader.moduleName),
				))
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		guard reads.isEmpty else { throw LibraryValueReadAsOwnTypeError(reads: reads) }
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
		body.isInLoopOfCalls || sendableCopy(of: body).map { bodies[$0].isInLoopOfCalls } ?? false
	}

	/// The index of the body whose function `@Sendable` functions call for what `body` builds, if the module has one: that of
	/// `body` itself where it is `@Sendable`.
	func sendableCopy(of body: TypeBody) -> Int? {
		let sendableKey: Key = switch body.kind {
		case .type, .libraryCall, .placeBuilder:
			.type(ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false, form: MockForm(body.mockConstruction, isBuiltInFill: body.isBuiltInFill), library: body.library)
		case let .level(key):
			.level(LibraryLevel(key: key, takesPlaceBuilder: body.placeBuilder >= 0, levelsHeldAtPlaces: body.levelsHeldAtPlaces), group: body.levelGroup, isSendable: true, library: body.library)
		}
		return indexByKey[sendableKey].map(Int.init)
	}

	/// A `@Sendable` body beside one of the same type or level that isn’t `@Sendable`.
	struct CopyForActor {
		/// The index of the `@Sendable` body.
		let body: Int
		/// Whether both bodies read the same properties from above, in one order, so that each function can take what the other does.
		let readsAlike: Bool
	}

	/// Finds `copiesForActors`, which every root and every mock that writes both functions asks for
	/// (`RootReads.findFunctionsForActors(in:)`).
	///
	/// Each call of those bodies is looked at once, and each of their rows is compared once, for the whole module.
	private mutating func findCopiesForActors() {
		var toVisit = [Int]()
		for (index, body) in bodies.enumerated() where body.buildsForActor {
			toVisit.append(index)
			toVisit += body.calls.lazy.filter { !$0.isInPlace }.map { Int($0.body) }
		}
		guard !toVisit.isEmpty else { return }
		var steps = 0
		var visited = Set<Int>()
		while let index = toVisit.popLast() {
			steps += 1
			let body = bodies[index]
			guard visited.insert(index).inserted, !body.isRoot, !body.isSendable, let copy = sendableCopy(of: body), bodies[copy].isDeclaredOncePerModule == body.isDeclaredOncePerModule else { continue }
			steps += body.rows.count
			copiesForActors[index] = CopyForActor(
				body: copy,
				readsAlike: body.rows.map { values[Int($0.value)].property } == bodies[copy].rows.map { values[Int($0.value)].property },
			)
			toVisit += body.calls.lazy.filter { !$0.isInPlace }.map { Int($0.body) }
		}
		GenerationWork.record(steps, by: .findingCopiesForActors)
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
			var taken = [RowOfBody]()
			bodies.forEachRow(takenBy: answer, in: index) { taken.append($0) }
			for captured in taken {
				let row = bodies[captured.body].rows[captured.row]
				guard isByActor ? !row.isCapturedByActor : !row.isCaptured else { continue }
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
			var captured = [TypeBody.Answer]()
			bodies.forEachAnswerCapturedOutsideCalls(in: index) { captured.append($0) }
			for answer in captured {
				mark(answer, in: index)
			}
			for read in bodies[index].reads where read.isInClosureSentToActor {
				mark(read.answer, in: index, isByActor: true)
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
	///
	/// A value that a loop keeps (`TypeBody.Item.Kind.keptByLoop`) is an item of its own. The function binds the instance or the builder
	/// outside its closures, so a `@Sendable` one captures that constant and never the wrapper that the row may hold.
	private func row(answering answer: TypeBody.Answer, in index: Int) -> RowOfBody? {
		bodies.row(answering: answer, in: index)
	}

	/// Hands `nil` where only a place’s level takes a builder that isn’t `Sendable`, which it may be handed as `nil`, from outside
	/// the `@Sendable` function that reads the level.
	///
	/// A type that fills places on several ways hands them one level, whose member takes what any of the ways gives. Where one
	/// way leads through a `@Sendable` function past the declaration of such a builder, the function can’t capture it. The way
	/// gives `nil`, as it does where the builder is declared after what leads to the place. The member’s value is optional, so an
	/// app whose type at the place requires the builder is refused. What a type of the module reads there itself keeps its
	/// answer, and with it the error (`RootCaptures`).
	///
	/// It visits each answer of the module’s calls at most twice, each row at most once for what types read and once for what
	/// levels take, and nothing in a module without a level that may be handed such a builder as `nil`.
	private mutating func handNothingToPlacesFilledInSendableFunctions() {
		func isPlainBuilder(_ value: Int32) -> Bool {
			values[Int(value)].property.propertyType.isNonSendableWrapper
		}
		func isOptionalBuilder(_ read: TypeBody.Read) -> Bool {
			!read.isRequired && isPlainBuilder(read.value)
		}
		guard bodies.contains(where: { body in
			body.levelUses.contains { $0.fields.contains { isOptionalBuilder(body.reads[Int($0)]) } }
		}) else { return }
		var steps = 0
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		for index in bodies.indices {
			steps += 1 + bodies[index].calls.count
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
			}
		}
		/// Whether a `@Sendable` function captures what `call` of the body `index` hands on as `answer`. The function that fills a
		/// place takes what the library hands it as parameters.
		func captures(_ answer: TypeBody.Answer, for call: TypeBody.Call, in index: Int) -> Bool {
			if case .field = answer {
				call.within.contains { bodies[index].calls[Int($0)].handsSendableClosure }
			} else {
				bodies[index].captures(answer, for: call)
			}
		}
		var rowsRead = Set<RowOfBody>()
		var rowsTakenByLevels = Set<RowOfBody>()
		for index in bodies.indices {
			let fields = Set(bodies[index].levelUses.flatMap(\.fields))
			steps += bodies[index].reads.count
			for (position, read) in bodies[index].reads.enumerated() {
				guard isPlainBuilder(read.value), let row = row(answering: read.answer, in: index) else { continue }
				if fields.contains(Int32(position)), isOptionalBuilder(read) {
					rowsTakenByLevels.insert(row)
				} else {
					rowsRead.insert(row)
				}
			}
		}
		/// Adds to `rows` each row above that a call hands on to one of them.
		func addRowsAbove(_ rows: inout Set<RowOfBody>, pastSendableFunctions: Bool) {
			var toVisit = Array(rows)
			while let taken = toVisit.popLast() {
				steps += 1 + callers[taken.body].count
				for (caller, call) in callers[taken.body] {
					let made = bodies[caller].calls[call]
					let answer = made.answers[taken.row]
					guard let row = row(answering: answer, in: caller), pastSendableFunctions || !captures(answer, for: made, in: caller), rows.insert(row).inserted else { continue }
					toVisit.append(row)
				}
			}
		}
		addRowsAbove(&rowsRead, pastSendableFunctions: true)
		addRowsAbove(&rowsTakenByLevels, pastSendableFunctions: false)
		for index in bodies.indices {
			for (call, made) in bodies[index].calls.enumerated() {
				steps += made.answers.count
				for (row, answer) in made.answers.enumerated() {
					let taken = RowOfBody(body: Int(made.body), row: row)
					guard isPlainBuilder(bodies[taken.body].rows[row].value), !rowsRead.contains(taken) else { continue }
					if !rowsTakenByLevels.contains(taken) || captures(answer, for: made, in: index) {
						bodies[index].calls[call].answers[row] = .nothing
						bodies[index].calls[call].forms[row] = []
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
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

	/// Whether SafeDI knows that everything `member` is handed is `Sendable`. A struct that a library declares for a level's
	/// values never says so itself. The struct of what a library type is forwarded does, but only an instantiator takes one, and
	/// no caller asks about a place that an instantiator holds.
	private func takesOnlySendableValues(_ member: TypeBody.LevelStep, readingFrom sendableDeclarations: inout SendableDeclarations) -> Bool {
		let fields = member.scopeEnum.cases[member.position].values?.fields ?? []
		let takesStruct = SeamCarrierValues.level(ofEnum: member.scopeEnum.type) == nil ? ReservedName.seamCarrier(ofEnum: member.scopeEnum.type) == nil : !member.scopeEnum.takesValuesPositionally
		return fields.isEmpty || !takesStruct && fields.allSatisfy { isKnownToBeSendable($0, takenBy: member, readingFrom: &sendableDeclarations) }
	}

	/// Whether SafeDI knows that what `member` is handed for `field`, whose type the library of the member’s level spells, is
	/// `Sendable`: a `Sendable` wrapper, or a type whose own declaration says so.
	private func isKnownToBeSendable(_ field: SeamSignature.Hole.Field, takenBy member: TypeBody.LevelStep, readingFrom sendableDeclarations: inout SendableDeclarations) -> Bool {
		let type = field.memoType ?? field.property.typeDescription
		let propertyType = Property(label: field.property.label, typeDescription: type).propertyType
		return if let instantiable = instantiables[type.unwrapped], propertyType.isConstant {
			instantiables[member.scopeEnum.key.seamType].map { sendableDeclarations.contains(instantiable, as: type.unwrapped, mentionedBy: $0) } ?? false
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
	/// one that may hold a value which isn’t `Sendable`, nor one that a loop’s member is handed any value for: the row that
	/// takes it stays as it is, and so does each row beneath it that takes it on. So does the row of an actor that hands its
	/// level only to instances whose declarations say that they are `Sendable`, since the actor’s initializer doesn’t take the
	/// level then.
	///
	/// Where a caller can’t give its level away because the member that returns it is handed such a value, as in a loop whose
	/// level takes the values of each round, and the actor’s initializer takes the level itself, the function that builds the
	/// actor takes a closure that reads the level, and calls it where the initializer takes the level
	/// (`TypeBody.Row.isReadByClosureForActor`): Swift 6.2 lets the initializer take what a closure returns, and no plain
	/// parameter. SafeDI 2.4.6 read the level there too. The closure’s result is `sending`, and the caller reads the level
	/// inside the closure, so Swift checks what the level is handed there: it refuses a value that isn’t `Sendable` and that the
	/// caller keeps. In a loop that leads from the actor back through another library type
	/// (`SeamSignature.ScopeEnum.Case.isLevelOfLoopTakenByActor`) the function takes the closure for any value the member is
	/// handed, a `Sendable` one too, so that the caller reads the level before the actor’s builder and the builder keeps no
	/// value of its round. Each actor the builder makes gets the level read then, so where SafeDI knows of each value that it is
	/// `Sendable` the closure doesn’t say `sending` (`TypeBody.Row.isReadUncheckedForActor`). With any other
	/// value it does, also with one that is `Sendable` where SafeDI can’t see it. The app that makes the level is checked all
	/// the same: the member says `sending`.
	///
	/// An `actor` in a loop that leads back through another library type (`actorsOpenedAgainThroughLibraries(among:countingStepsIn:)`)
	/// takes every level so that can’t go to it as `sending`, whatever it holds: the level comes back through that library’s
	/// carrier, whose members don’t all say that they give the level away. The closure’s result is plain there too. A mock’s doesn’t, for the
	/// reason below. Where every builder of the loop is a plain `Instantiator`, and the one that opens it too, Swift 6.2 then
	/// reports no race: an app that fills a place only if available, with an object that shares a value that isn’t `Sendable` with
	/// the actor, compiles, as with SafeDI 2.4.6. A level that says `sending` would stop the safe apps with the same error. Such a
	/// loop with a place that the app must fill keeps that level (`actorsWithPlacesAppsMustFill(among:callers:countingStepsIn:)`).
	/// Where a builder is `Sendable`, the app’s function captures the object, and Swift refuses it.
	///
	/// Nor may a level that the caller of a library’s initializer hands over, nor one that it stores: the initializer takes it as
	/// a plain parameter. The functions beneath take such a level as a plain parameter too, where the actor holds only an
	/// instance made from it, and Swift finds out whether that instance is `Sendable`.
	///
	/// Nor may a mock’s level that isn’t read from a `Sendable` one, as it holds a builder that a test passes, which may
	/// capture what the test goes on using. Swift 6.2 takes what a level’s member returns for a value nothing else holds, so it
	/// would report nothing, and nor would it where a closure reads the level. What a `Sendable` level holds is `Sendable`.
	///
	/// A level may also be what fills a place of another library, where an actor of this one fills that place. That library’s
	/// carrier returns whatever its caller put there, so its member can’t say that the level is `sending`, and Swift can’t check
	/// here what the level shares. The function takes a closure that reads the level then too, whose result isn’t `sending`,
	/// and the library’s signature says so (`SeamSignature.ScopeEnum.Case.isLevelInPlaceTakenByActor`): the app that makes the
	/// level checks what its objects share (`markLevelsBeneathActors()`). A level that comes from a `Sendable` one is given away
	/// as it is: what the app’s `@Sendable` functions capture is `Sendable`
	/// (`rowsOfLevelsMadeInPlainCode(callers:readingFrom:countingStepsIn:)`). A place held in an instantiator is read where the instantiator
	/// is called, as SafeDI 2.4.6 read it.
	///
	/// It visits each call of the module once, and each row at most three times for each call that hands it on, and nothing in a
	/// module that builds no actor.
	private mutating func markLevelsSentToActors(forMockGeneration: Bool) {
		let actors = bodies.indices.filter { bodies[$0].constructsActor }
		guard !actors.isEmpty else { return }
		var sendableDeclarations = SendableDeclarations(makeMentionedDeclarations: makeMentionedDeclarations)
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
		/// Whether the level that `use` reads may hold a builder that a test passes a mock.
		func mayHoldBuilderOfTest(_ use: Int32, in index: Int) -> Bool {
			forMockGeneration && bodies[index].levelUses[Int(use)].member?.scopeEnum.key.isSendable != true
		}
		/// Whether `answer` reads a member, of a loop that leads from an actor back through another library type, that is handed
		/// any value.
		func isLevelOfLoopHandedValues(_ answer: TypeBody.Answer, in index: Int) -> Bool {
			if case let .level(use) = answer, let member = bodies[index].levelUses[Int(use)].member {
				member.scopeEnum.cases[member.position].isLevelOfLoopTakenByActor && !bodies[index].levelUses[Int(use)].fields.isEmpty
			} else {
				false
			}
		}
		/// The rows of a plain level that code which isn’t `@Sendable` may have made, or that is handed a value which may not be
		/// `Sendable`. Any other plain level comes from a `Sendable` one, whose closures capture and are handed nothing but
		/// what is `Sendable`.
		let rowsOfPlainOrigin = rowsOfLevelsMadeInPlainCode(callers: callers, readingFrom: &sendableDeclarations, countingStepsIn: &steps)
		/// Whether nothing but the call for the item `spot` holds the level it is handed as `answer`, or whether the row that the
		/// level is taken from decides that. The answer is no for a level that a closure captures, for one read from a member
		/// that doesn’t say `sending`, and for one read from a member that takes a builder or a lazy value from above which isn’t
		/// `Sendable`, or an instance that isn’t surely `Sendable`, as the level may then hold it. It is no too for one that
		/// another library’s place holds.
		func isMadeForCall(_ answer: TypeBody.Answer, for spot: Int32, in index: Int) -> Bool {
			if isHeldByPlace(answer, in: index, rowsOfPlainOrigin: rowsOfPlainOrigin, readingFrom: &sendableDeclarations, countingStepsIn: &steps) {
				return false
			} else if case let .level(use) = answer, !bodies[index].levelUses[Int(use)].isOfLevelItself {
				guard !mayHoldBuilderOfTest(use, in: index) else { return false }
				// A member that doesn’t say `sending` promises nothing of what it returns, so the app that writes it isn’t checked. Yet
				// Swift 6.2 takes the result for new where everything the member is handed is `Sendable`. Such a level goes on as a
				// plain parameter, so that Swift checks here what the actor gets from it. A member of a `Sendable` level holds
				// nothing that isn’t `Sendable`, and what it is handed is looked at below.
				guard bodies[index].levelUses[Int(use)].member.map({ HolderOfValue(ofLevelReturnedBy: $0.scopeEnum.cases[$0.position], isStored: false) == .generatedCode }) != false
					|| Self.isReadFromSendableLevel(bodies[index].levelUses[Int(use)])
				else { return false }
				let fields = bodies[index].levelUses[Int(use)].fields
				steps += fields.count
				return !fields.contains { field in
					let read = bodies[index].reads[Int(field)]
					let property = values[Int(read.value)].property
					switch read.answer {
					case .row, .forwarded, .field, .handed:
						return property.propertyType.isNonSendableWrapper || property.propertyType.isConstant && !isSurelySendable(property, mentionedBy: bodies[index].scope.instantiable, readingFrom: &sendableDeclarations)
					case .item, .made, .level, .nothing, .notBoundYet:
						// A member takes only what its type binds before the place (`SeamPlacesLevelDraft.bindingsBefore`), which the
						// body binds first too (`children(of:inTreeOf:isRoot:in:)`), so no read of it finds nothing or a value not
						// bound yet. Nor is a level read: a member takes properties.
						return property.propertyType.isConstant && !isSurelySendable(property, mentionedBy: bodies[index].scope.instantiable, readingFrom: &sendableDeclarations)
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
		// The rows that actors take which open themselves again through another library type.
		var heldByActorsInLoops = Set<RowOfBody>()
		let actorsInLoops = forMockGeneration ? [] : actorsOpenedAgainThroughLibraries(among: actors, countingStepsIn: &steps)
		let actorsStoppedInLoops = actorsInLoops.isEmpty ? [] : actorsWithPlacesAppsMustFill(among: actorsInLoops, callers: callers, countingStepsIn: &steps)
		for index in actors {
			let sendableItems = itemsSurelySendable(ofBody: index, readingFrom: &sendableDeclarations)
			let firstHeld = toVisit.count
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
			if actorsInLoops.contains(index), !actorsStoppedInLoops.contains(index) {
				heldByActorsInLoops.formUnion(toVisit[firstHeld...])
			}
		}
		// The rows that take their level from each row, and those that some caller hands a level it can’t give away.
		var takers = [RowOfBody: [RowOfBody]]()
		var notGivenAway = [RowOfBody]()
		var readWithValues = [RowOfBody]()
		var readUnchecked = [RowOfBody]()
		// The rows whose level only an instance of another type takes, which the actor then holds.
		let heldByInstances = Set(toVisit).subtracting(takenByActorsThemselves)
		var handedValuesInLoop = [RowOfBody]()
		// The rows whose level some caller reads from a member of a plain level.
		var readFromPlainLevels = [RowOfBody]()
		// The rows handed the level that the library’s caller hands over, or one that it stores, both of which the caller may keep.
		var handedToLibrary = [RowOfBody]()
		while let taken = toVisit.popLast() {
			guard sent.insert(taken).inserted else { continue }
			steps += 1 + callers[taken.body].count
			for (caller, call) in callers[taken.body] {
				let made = bodies[caller].calls[call]
				let answer = made.answers[taken.row]
				if case let .level(use) = answer, let (scopeEnum, position) = bodies[caller].levelUses[Int(use)].member, !scopeEnum.key.isSendable, !scopeEnum.cases[position].isHeldInInstantiator {
					readFromPlainLevels.append(taken)
				}
				if case let .level(use) = answer, bodies[caller].levelUses[Int(use)].isOfLevelItself, case .forwarded = bodies[caller].levelUses[Int(use)].answer {
					handedToLibrary.append(taken)
				}
				if !isMadeForCall(answer, for: made.spot, in: caller) {
					notGivenAway.append(taken)
					if isHeldByPlace(answer, in: caller, rowsOfPlainOrigin: rowsOfPlainOrigin, readingFrom: &sendableDeclarations, countingStepsIn: &steps) {
						readWithValues.append(taken)
						readUnchecked.append(taken)
					} else if case let .level(use) = answer, !mayHoldBuilderOfTest(use, in: caller), !bodies[caller].levelUses[Int(use)].isOfLevelItself {
						readWithValues.append(taken)
					}
				} else if isLevelOfLoopHandedValues(answer, in: caller) {
					handedValuesInLoop.append(taken)
				}
				if let held = rowHeld(by: answer, for: made.spot, closuresReadMembers: bodies[caller].constructsActor, in: caller) {
					takers[held, default: []].append(taken)
					toVisit.append(held)
				}
			}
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
		// What a loop’s member returns that is handed any value isn’t given away either, though SafeDI knows that each value is
		// `Sendable`. A builder’s closure that made such a level at each call would keep the values of its round alive for as long
		// as someone keeps the builder; the function around reads the level once, before the builder.
		//
		// The function takes a closure then also where only an instance of another type takes the level: Swift 6.2 doesn’t let the
		// actor hold an instance made from a plain parameter (“sending 'tray' risks causing data races”). A row that some caller
		// hands a value which may not be `Sendable` has no such closure, so that Swift goes on checking what the actor shares.
		var readByClosures = Set<RowOfBody>()
		if !handedValuesInLoop.isEmpty {
			readByClosures = heldByInstances.intersection(takingLevels(from: handedValuesInLoop)).subtracting(takingLevels(from: notGivenAway))
			notGivenAway += handedValuesInLoop
			readWithValues += handedValuesInLoop
			readUnchecked += handedValuesInLoop
		}
		// With `sending` on a function that takes such a level, Swift 6.2 refuses the library (“sending '__safeDI_badgeBuilder.sheet'
		// risks causing data races”), also where an actor holds only a `Sendable` instance made from it. A protocol or an extension
		// can say that the instance is `Sendable`, which SafeDI can’t find out.
		notGivenAway += handedToLibrary
		while let taken = notGivenAway.popLast() {
			guard sent.remove(taken) != nil else { continue }
			steps += 1 + takers[taken, default: []].count
			notGivenAway += takers[taken, default: []]
		}
		for taken in sent {
			bodies[taken.body].rows[taken.row].isSentToActor = true
		}
		let mayHoldValues = takingLevels(from: readWithValues)
		let mayBeReadUnchecked = takingLevels(from: readUnchecked)
		let readUncheckedInLoops = heldByActorsInLoops.subtracting(sent)
		readByClosures.formUnion(takenByActorsThemselves.intersection(mayHoldValues).union(readUncheckedInLoops))
		let mayComeFromPlainLevels = readByClosures.isEmpty ? [] : takingLevels(from: readFromPlainLevels + handedToLibrary)
		for taken in readByClosures {
			bodies[taken.body].rows[taken.row].isReadByClosureForActor = true
			bodies[taken.body].rows[taken.row].isReadUncheckedForActor = mayBeReadUnchecked.contains(taken) || readUncheckedInLoops.contains(taken)
			bodies[taken.body].rows[taken.row].isReadByWrappersOfActor = actorsStoppedInLoops.contains(taken.body)
			bodies[taken.body].rows[taken.row].isReadByLazyPlacesOfActor = mayComeFromPlainLevels.contains(taken)
		}
		if !sent.isEmpty || !readByClosures.isEmpty {
			for index in bodies.indices {
				for call in bodies[index].calls {
					steps += 1 + call.answers.count
					for (row, answer) in call.answers.enumerated() {
						// A closure whose result isn’t `sending` may return a level read before: Swift doesn’t check it either way, and
						// a wrapper that reads the level itself keeps what the member is handed as long as the wrapper lives. A level
						// whose own member gives it away is given as new all the same (`RootCode.isGivenAsNew(_:)`).
						let taken = bodies[Int(call.body)].rows[row]
						guard case let .level(use) = answer, taken.isSentToActor || taken.isReadByClosureForActor else { continue }
						let member = bodies[index].levelUses[Int(use)].member
						if !taken.isReadUncheckedForActor || member.map({ $0.scopeEnum.cases[$0.position].isLevelSentToActor }) == true {
							bodies[index].levelUses[Int(use)].isSentToActor = true
						}
					}
				}
			}
		}
		GenerationWork.record(steps + sendableDeclarations.steps, by: .answeringReadsFromAbove)
	}

	/// Whether `answer` reads a place of another library that an actor fills, whose value that library holds itself, and not in
	/// an instantiator, from a level that may hold what the app goes on using, or with a struct that isn’t surely `Sendable`,
	/// which Swift takes for something that the level goes on holding.
	/// - Parameter rowsOfPlainOrigin: `rowsOfLevelsMadeInPlainCode(callers:readingFrom:countingStepsIn:)`.
	private func isHeldByPlace(_ answer: TypeBody.Answer, in index: Int, rowsOfPlainOrigin: Set<RowOfBody>, readingFrom sendableDeclarations: inout SendableDeclarations, countingStepsIn steps: inout Int) -> Bool {
		if case let .level(use) = answer, let member = bodies[index].levelUses[Int(use)].member, case .place = member.scopeEnum.cases[member.position].kind, !member.scopeEnum.cases[member.position].isHeldInInstantiator {
			steps += member.scopeEnum.cases[member.position].values?.fields.count ?? 0
			// Without a row, nothing says where the level comes from.
			return row(answering: bodies[index].levelUses[Int(use)].answer, in: index).map(rowsOfPlainOrigin.contains) != false
				|| !takesOnlySendableValues(member, readingFrom: &sendableDeclarations)
		} else {
			return false
		}
	}

	/// Whether a member that `use` reads is handed anything that SafeDI doesn’t know to be `Sendable`, which what the member
	/// returns may then hold: a value of the body, a builder or lazy wrapper it makes, or what a library type is forwarded.
	private func readsMemberHandedMoreThanSendableValues(_ use: TypeBody.LevelUse, readingFrom sendableDeclarations: inout SendableDeclarations, countingStepsIn steps: inout Int) -> Bool {
		!(use.way + [use.member, use.memberOfFillersLevel].compactMap(\.self)).allSatisfy { member in
			let fields = member.scopeEnum.cases[member.position].values?.fields ?? []
			steps += 1 + fields.count
			return fields.allSatisfy { isKnownToBeSendable($0, takenBy: member, readingFrom: &sendableDeclarations) }
		}
	}

	/// Whether `use` reads a member of a `Sendable` level.
	private static func isReadFromSendableLevel(_ use: TypeBody.LevelUse) -> Bool {
		use.member?.scopeEnum.key.isSendable == true
	}

	/// The rows that take a plain level which the library’s caller handed over as a plain one, or which was read with a value
	/// that may not be `Sendable`, and each row that takes a level read from one of them.
	///
	/// It visits each row of a level once for each call that hands it on.
	private func rowsOfLevelsMadeInPlainCode(callers: [[(body: Int, call: Int)]], readingFrom sendableDeclarations: inout SendableDeclarations, countingStepsIn steps: inout Int) -> Set<RowOfBody> {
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
						readsMemberHandedMoreThanSendableValues(bodies[caller].levelUses[Int(use)], readingFrom: &sendableDeclarations, countingStepsIn: &steps)
							|| origin == nil && !Self.isReadFromSendableLevel(bodies[caller].levelUses[Int(use)])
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

	/// Those of `actorsInLoops` (`actorsOpenedAgainThroughLibraries(among:countingStepsIn:)`) whose loop has only plain builders
	/// and a place that the app must fill. There Swift 6.2 says nothing where the app’s object shares a value that isn’t
	/// `Sendable` with the actor, and SafeDI 2.4.6’s code never compiled (“closure captures 'blind' before it is declared”), so
	/// Swift goes on refusing the level that the actor takes. A place filled only if available compiled with SafeDI 2.4.6, as
	/// silently as here.
	private func actorsWithPlacesAppsMustFill(among actorsInLoops: Set<Int>, callers: [[(body: Int, call: Int)]], countingStepsIn steps: inout Int) -> Set<Int> {
		var toVisit = [Int]()
		for (index, body) in bodies.enumerated() where !body.isSendable {
			steps += 1 + body.items.count
			let holdsRequiredPlace = body.items.contains { item in
				if case .place = item.kind {
					// A library type that is built here has its place filled through a builder, which builds an optional where the place
					// may stay open.
					!item.property.typeDescription.isOptional && !item.property.typeDescription.asInstantiatedType.isOptional
				} else {
					false
				}
			}
			if holdsRequiredPlace {
				toVisit.append(index)
			}
		}
		var found = Set<Int>()
		var loops = Set<Int32>()
		while let index = toVisit.popLast() {
			guard found.insert(index).inserted else { continue }
			if bodies[index].isInLoopOfCalls {
				loops.insert(bodies[index].loopOfCalls)
			}
			// What a library type reads from its caller’s level goes to it through its own carrier, where the app checks it.
			guard !bodies[index].isLibraryCall else { continue }
			steps += 1 + callers[index].count
			toVisit += callers[index].lazy.map(\.body).filter { !bodies[$0].isSendable }
		}
		return actorsInLoops.filter { !bodies[$0].isSendable && loops.contains(bodies[$0].loopOfCalls) }
	}

	/// The bodies of `actors` that a library’s own tree builds in a loop of calls which leads through another library type.
	///
	/// It reads the kind of each body once.
	private func actorsOpenedAgainThroughLibraries(among actors: [Int], countingStepsIn steps: inout Int) -> Set<Int> {
		var libraryTypesByLoop = [Int32: Set<TypeDescription>]()
		steps += bodies.count
		for body in bodies where body.isLibraryCall && body.isInLoopOfCalls {
			libraryTypesByLoop[body.loopOfCalls, default: []].insert(body.scope.instantiable.concreteInstantiable)
		}
		return Set(actors.lazy.filter { index in
			let body = bodies[index]
			let own = body.scope.instantiable.concreteInstantiable
			return body.library != nil && libraryTypesByLoop[body.loopOfCalls].map { $0.count > 1 || !$0.contains(own) } == true
		})
	}

	/// The items of the body of index `index` that surely are `Sendable` instances, whose declaration says so and which are
	/// declared as the type that is built. Such an instance doesn’t take with it what it holds.
	private func itemsSurelySendable(ofBody index: Int, readingFrom sendableDeclarations: inout SendableDeclarations) -> Set<Int32> {
		Set(bodies[index].calls.filter { call in
			let property = bodies[index].items[Int(call.spot)].property
			return !bodies[Int(call.body)].formsLevel && property.propertyType.isConstant && isSurelySendable(property, mentionedBy: bodies[index].scope.instantiable, readingFrom: &sendableDeclarations)
		}.map(\.spot))
	}

	/// Whether the instance `property` declares in `mentioningDeclaration` surely is `Sendable`: a `@Sendable` function, or an
	/// instance declared as a type whose own declaration, which SafeDI sees, says that it is.
	private func isSurelySendable(_ property: Property, mentionedBy mentioningDeclaration: Instantiable, readingFrom sendableDeclarations: inout SendableDeclarations) -> Bool {
		let type = property.typeDescription.unwrapped
		return if let instantiable = instantiables[type] {
			sendableDeclarations.contains(instantiable, as: type, mentionedBy: mentioningDeclaration)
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
