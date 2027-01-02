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

/// The code one root's initializer runs before it calls the root's own initializer: a function for each body the root
/// reaches by name (`RootReads.functions`), declared before the first of the root's items that reaches it, and the root's
/// items. A type constructed in place writes its construction where it is bound.
///
/// Every decision is made before it: `TypeBodies` says what a body binds and what answers each read, `RootReads` what this
/// root's calls hand over. The work grows with the text written.
struct RootCode {
	init(of reads: RootReads, in module: TypeBodies, writtenAs form: any TypeCodeForm) {
		self.form = form
		self.reads = reads
		self.module = module
		let root = reads.functions.first.map { module.bodies[$0.body] }
		knownTypes = ScopeGenerator.LevelsWithoutScope.KnownTypes(instantiables: module.instantiables, moduleName: root.flatMap(\.scope.instantiable.moduleName))
		let library = root.flatMap { module.libraries[$0.scope.instantiable.concreteInstantiable] }
		// A mock may hold a closure of a value it takes, under a name like that of a function (`TypeBody.RootBindings`).
		var allocator = GeneratedNameAllocator(reserving: NamesConsultedInTurn(form.namesAroundFunctions + [form.namesRead]))
		allocator.reserve(library?.parameterNames ?? [])
		allocator.reserve(root.map { root in root.forwarded.indices.map(root.boundName(ofForwarded:)) } ?? [])
		allocator.reserve(reads.namesOfLevelsCaptured)
		functionNames = reads.functions.enumerated().map { index, function in
			let body = module.bodies[function.body]
			return if index == 0, !body.isDeclaredOncePerModule {
				""
			} else if let sharedName = function.sharedName {
				sharedName
			} else if body.isDeclaredOncePerModule {
				Self.nameDeclaredOncePerModule(of: body)
			} else if case .placeBuilder = body.kind {
				ReservedName.levelPlaceBuilderParameterName
			} else {
				allocator.claim(InventedName(.function, of: function.label), apartFrom: form)
			}
		}
		let namesOfFunctions = Set(functionNames)
		namesOfForwardedStructs = reads.functions.map { function in
			module.bodies[function.body].levelUses.lazy.compactMap(\.structOfForwarded).first.map {
				InventedName(.run, of: $0.bindingName).free { namesOfFunctions.contains($0) }
			}
		}
		makerNames = reads.functions.map { function in
			module.bodies[function.body].items.map { item in
				item.loop < 0 ? "" : allocator.claim(InventedName(.maker, of: item.property.label), apartFrom: form)
			}
		}
		spotsHandingValuesOn = reads.functions.map { Set(module.bodies[$0.body].levelUses.lazy.filter { $0.member != nil }.map(\.spot)) }
		let rowNames = Self.rowNames(of: reads, in: module)
		self.rowNames = rowNames
		makerParameterNames = reads.rows.indices.reduce(into: [:]) { names, row in
			if reads.rows[row].takesMaker, names[rowNames[row]] == nil {
				names[rowNames[row]] = allocator.claim(InventedName(.maker, of: rowNames[row]))
			}
		}
		namesOfSharedLazyValues = reads.itemsSharingCreation.isEmpty ? [:] : reads.functions.indices.reduce(into: [:]) { names, function in
			for (item, bound) in module.bodies[reads.functions[function].body].items.enumerated() {
				let member = RootReads.LoopMember(function: function, item: item)
				if reads.itemsSharingCreation.contains(member) {
					names[member] = allocator.claim(InventedName(.sharedLazyValue, of: bound.property.label), apartFrom: form)
				}
			}
		}
		giverName = reads.typesHandingValuesToActors.isEmpty ? "" : allocator.claim(InventedName(.giver))
		sharesObjectsWithActors = reads.functions.indices.contains { function in
			let body = module.bodies[reads.functions[function].body]
			return body.isBeneathActor && body.items.indices.contains { !Self.rowsShared(at: $0, of: function, in: module, reads).isEmpty }
		} || reads.buildersSharedWithActors.contains { builder in
			!Self.rowsShared(at: builder.item, of: builder.function, in: module, reads).isEmpty
		}
		givesLevelsToActors = reads.functions.contains { function in
			let body = module.bodies[function.body]
			return !body.isDeclaredOncePerModule && body.items.indices.contains { Self.givesLevelToActor(at: $0, of: body, in: module) }
		}
		readsInstancesThroughClosures = reads.returnsWrappersByClosure && reads.functions.indices.contains { function in
			let body = module.bodies[reads.functions[function].body]
			guard body.isBeneathActor else { return false }
			GenerationWork.record(body.items.count, by: .settlingReadsOfRoot)
			return body.items.indices.contains { Self.readsInstanceThroughClosure(at: $0, of: function, in: module, reads) }
		}
		sharerName = allocator.claim(InventedName(.sharer))
		let takersNames: [Property: [String]] = reads.typesHandingValuesToActors.filter { $1.count > 1 || $1.contains { $0.eraser != nil } }.keys.sorted().reduce(into: [:]) { names, value in
			let erasedCount = (reads.typesHandingValuesToActors[value] ?? []).lazy.filter { $0.eraser != nil }.count
			names[value] = (0..<max(erasedCount, 1)).map { _ in allocator.claim(InventedName(.takers, of: value.label)) }
		}
		self.takersNames = takersNames
		let asksAboutErasers = reads.typesHandingValuesToActors.values.contains { $0.contains { $0.eraser != nil } }
		self.asksAboutErasers = asksAboutErasers
		spelledTakers = Dictionary(reads.typesHandingValuesToActors.map { value, takers in
			let name = takersNames[value]?.last ?? takers.first?.type.asSource ?? ""
			let spelled = if takers.contains(where: { $0.eraser != nil }) {
				name
			} else if asksAboutErasers {
				Self.functionNaming(name)
			} else {
				"\(name).self"
			}
			return (value, spelled)
		}, uniquingKeysWith: { first, _ in first })
		valuesNames = Self.valuesNames(of: reads, in: module, amongRowsNamed: rowNames)
		areRootItemsReadByName = reads.functions.first.map { Self.areItemsReadByName(in: module.bodies[$0.body]) } ?? []
		for (function, place) in reads.places.enumerated() {
			if let place {
				functionsByPlace[place.function, default: [:]][place.item, default: []].append(function)
			}
		}
		for (holder, functions) in reads.valuesReadWhereBound?.functionsByPlace ?? [:] {
			functionsByPlace[holder, default: [:]].merge(functions, uniquingKeysWith: +)
		}
		for function in reads.functions {
			let body = module.bodies[function.body]
			for level in body.levelUses.flatMap({ [$0.levelMadeAround, $0.levelMadeAroundMember].compactMap(\.self) }) {
				for key in level.keys {
					// Each library's levels are read once, however many levels hold them: read for each list of libraries that a level is
					// made of, those of a library that many others stand around would be read again for each.
					let source = LevelsWithoutScopeSource(library: body.library, seamType: key.seamType)
					if levelsWithoutScope[source] == nil {
						let scopeEnums = body.library.flatMap { module.libraries[$0]?.scopeEnums(for: key) } ?? []
						GenerationWork.record(scopeEnums.count, by: .declaringLevelsOfHoleTypes)
						levelsWithoutScope[source] = ScopeGenerator.LevelsWithoutScope(scopeEnums: scopeEnums, knownTypes: nil)
					}
					levelsWithoutScope[source]?.readForms(ofLevel: key)
				}
			}
		}
		handedNames = nameHandedValues()
		// What the initializer takes and the functions it declares, whose names a function's own constants would hide.
		let namesAround = (library?.parameterNames ?? []).union(namesOfFunctions).union(makerNames.joined()).union(reads.namesOfLevelsCaptured)
		levelNames = reads.functions.indices.map { namesOfLevelsReadFirst(in: $0, apartFrom: namesAround) }
		for (function, names) in levelNames.enumerated() {
			let body = module.bodies[reads.functions[function].body]
			// The uses that share a level name it alike, and the first in the items' order binds it.
			var firstUseByName = [String: Int]()
			for (use, name) in names.enumerated() where !name.isEmpty {
				if firstUseByName[name].map({ body.levelUses[use].spot < body.levelUses[$0].spot }) ?? true {
					firstUseByName[name] = use
				}
			}
			for (use, name) in names.enumerated() where !name.isEmpty && firstUseByName[name] == use && (function > 0 || reads.levelCaptured(readBy: Int32(use)) == nil) {
				levelsReadFirst[NumberPair(function, body.levelUses[use].spot), default: []].append(Int32(use))
				givesLevelsToActors = givesLevelsToActors || Self.isGivenAsNew(body.levelUses[use])
			}
		}
		memberNames = reads.functions.indices.map { namesOfMembersReadFirst(in: $0, apartFrom: namesAround) }
		for (function, names) in memberNames.enumerated() {
			let body = module.bodies[reads.functions[function].body]
			for (use, name) in names.enumerated() where !name.isEmpty {
				levelsReadFirst[NumberPair(function, body.levelUses[use].spot), default: []].append(Int32(use))
			}
		}
		orderReadsFirst()
		namesOfRowsReadFirst = reads.functions.indices.reduce(into: [:]) { names, function in
			names.merge(namesOfRowsReadFirst(in: function, apartFrom: namesAround)) { first, _ in first }
		}
		capturedBuilderNames = reads.functions.indices.map { namesOfCapturedBuilders(in: $0) }
		runsHandedToMembers = reads.functions.indices.map { bindRuns(in: $0, apartFrom: namesAround) }
	}

	private let form: any TypeCodeForm
	private let reads: RootReads
	private let module: TypeBodies
	private let knownTypes: ScopeGenerator.LevelsWithoutScope.KnownTypes
	/// The name of each of the root's functions; the root's own is empty.
	private var functionNames: [String]
	/// The functions declared `@Sendable` though their body isn’t: `@Sendable` functions call them too (`declareFunctionsForActorsOnce()`).
	private var functionsDeclaredSendable = Set<Int>()
	/// The functions that another declares under its name, with the same text.
	private var functionsDeclaredByAnother = Set<Int>()
	/// The lines of the functions written to be compared (`declareFunctionsForActorsOnce()`), by function, so that none is written
	/// again to be declared.
	private var linesWritten = [Int: [String]]()
	/// The name under which each function of a library's call binds the struct of what it is forwarded, which it hands to each
	/// level it asks for: apart from what the function takes and calls. `nil` where it hands over the values themselves.
	private let namesOfForwardedStructs: [String?]
	/// The name of the function that makes each member of a loop of builders, by function and item.
	private var makerNames: [[String]]
	/// The items of each function that hand values on to a member of a level the function reads, by function. Each place of a
	/// level's function asks it, so it is made once.
	private let spotsHandingValuesOn: [Set<Int32>]
	/// The name each row stands under in its function, by the row's index among the root's.
	private let rowNames: [String]
	/// The name of the parameter that takes what makes a row's value (`RootReads.Row.takesMaker`), by the row's name.
	private let makerParameterNames: [String: String]
	/// The name of what creates each lazy value that a `Sendable` builder reads too, by the item that declares the value.
	private let namesOfSharedLazyValues: [RootReads.LoopMember: String]
	/// The name of the functions that give a builder to a child of an actor (`linesGivingValuesToChildrenOfActors()`), or empty
	/// where the root has none.
	private let giverName: String
	/// The name of the functions through which an object goes into a place that an actor keeps
	/// (`linesSharingObjectsWithActors()`), whether or not the root has one.
	private let sharerName: String
	/// Whether an actor keeps an object that reads a value of the root's code.
	private let sharesObjectsWithActors: Bool
	/// Whether some such object reads the instance of a lazy value whose wrapper a closure returns
	/// (`readsInstanceThroughClosure(at:of:in:_:)`).
	private let readsInstancesThroughClosures: Bool
	/// Whether a member of one of the root's own levels returns the level of an actor, or a function gives an actor a level that
	/// it read before a builder (`isGivenAsNew(_:)`).
	private var givesLevelsToActors: Bool
	/// The names of the types of the children that take a value beside an actor, by the value, where there are several or one is
	/// erased: an alias, or a constant for each erased one, of which the last names them all.
	private let takersNames: [Property: [String]]
	/// Whether an actor takes a child inside a type that erases it, so that the generated code asks Swift about both types.
	private let asksAboutErasers: Bool
	/// What tells the function that gives a value away the types that the actors beneath take with it, by the value. Each closure
	/// that gives one away reads it, so it is spelled once.
	private let spelledTakers: [Property: String]
	/// The name the closures of each level's function take their cases' values under, by function
	/// (`valuesNames(of:in:amongRowsNamed:)`).
	private let valuesNames: [String]
	/// Whether anything reads the constant that binds each of the root's items.
	private let areRootItemsReadByName: [Bool]

	/// Whether the type of `body`, one of its calls or an alias reads the constant of each item. A mock root binds members of
	/// a loop that only their mates read, which make each again. The work grows with what the body's calls hand over, which
	/// the root writes.
	///
	/// The type reads the item of exactly the property a dependency declares, or, where there is none, the item of the
	/// property's other form. A label alone doesn't tell: a mock may
	/// take `x: X` and build a loop member `x: Instantiator<X>`.
	private static func areItemsReadByName(in body: TypeBody) -> [Bool] {
		let dependencies = body.scope.instantiable.dependencies
		let properties = Set(body.items.map(\.property))
		var areRead = body.items.map { item in
			guard dependencies.indices.contains(Int(item.dependency)) else { return false }
			let declared = dependencies[Int(item.dependency)].property
			return properties.contains(declared) ? item.property == declared : item.property.asUnwrappedProperty == declared.asUnwrappedProperty
		}
		for answer in body.calls.flatMap(\.answers) + body.reads.map(\.answer) {
			if case let .item(item) = answer {
				areRead[Int(item)] = true
			}
		}
		return areRead
	}

	/// The names the closure each call hands a level's function takes what it is handed under, by the closure's row.
	private var handedNames = [HandingCall: [String]]()

	/// The name each function binds each of its uses of a level under before the closure that reads the level, by the use's
	/// index; empty where the use is read in place.
	private var levelNames = [[String]]()
	/// The name each function binds the member of each of its uses of a level under before the closure that calls it or
	/// hands it on, by the use's index; empty where the closure captures the level.
	private var memberNames = [[String]]()
	/// The uses bound so before each item, by the function and the item, in the order they are read in (`orderReadsFirst()`).
	private var levelsReadFirst = [NumberPair: [Int32]]()

	/// Orders what is bound before each item by name, and among it the levels whose making can create an object as the types
	/// declare their places (`TypeBody.levelUsesInPlaceOrder`). A member that takes values is a closure of the library's caller,
	/// which so sees the order they are read in.
	private mutating func orderReadsFirst() {
		let (levelNames, memberNames) = (levelNames, memberNames)
		for (spot, uses) in levelsReadFirst {
			let byName = uses
				.map { use in (name: max(levelNames[spot.first][Int(use)], memberNames[spot.first][Int(use)]), use: use) }
				.sorted { $0 < $1 }
				.map(\.use)
			let readFirst = Set(uses)
			var inPlaceOrder = (module.bodies[reads.functions[spot.first].body].levelUsesInPlaceOrder[Int32(spot.second)] ?? []).filter { readFirst.contains($0) }[...]
			let ordered = Set(inPlaceOrder)
			levelsReadFirst[spot] = byName.map { use in
				ordered.contains(use) ? inPlaceOrder.popFirst() ?? use : use
			}
		}
	}

	/// The name the function of an `actor` binds each level under that it takes a closure for and that its wrappers read, by the
	/// row's index among the root's (`namesOfRowsReadFirst(in:apartFrom:)`).
	private var namesOfRowsReadFirst = [Int: String]()

	/// The name the closure of each member of a level's function that is held in an instantiator captures the builder under
	/// that the caller's own level returns there, by function and the index of the use that reads it; empty where none is.
	private var capturedBuilderNames = [[String]]()

	/// The struct of a run of a level's values that a function binds.
	private struct BoundRun {
		let run: SeamCarrierValues.Run
		let name: String
	}

	/// The longest run each function binds of what the member of each of its uses of a level is handed, by the use's index.
	private var runsHandedToMembers = [[BoundRun?]]()
	/// What binds the runs before each item, by the function and the item.
	private var linesOfRuns = [NumberPair: [String]]()

	/// Names the levels that the closures of `function`'s wrappers read of members that take values, which each closure would
	/// otherwise capture, read or not by what the member returns, and keep alive as long as the wrapper lives.
	///
	/// A member that takes no value stays in the closure, which then captures that member (`namesOfMembersReadFirst(in:apartFrom:)`),
	/// unless it can be read first at no cost (`holdsMoreThanItReads(_:in:)`). The member is a closure the library's caller wrote, so it runs once
	/// for each object the wrapper makes, and not at all for a wrapper nobody calls.
	/// An actor's wrappers read it first all the same: Swift 6.2 lets the actor's initializer take no closure that captures a
	/// parameter of the function ("sending 'boardBuilder' risks causing data races"). So does the public mock of a type that is
	/// itself an `actor`: the mock makes its root in place of the type's initializer (`constructsTypeOfRoot`).
	/// What an actor takes of a `Sendable` level stays in the closure in turn (`isNewFromEachCall(_:)`).
	///
	/// Names also the levels that a call would make as its arguments in another order than the types declare their places, where
	/// making them can create an object (`TypeBody.levelUsesInPlaceOrder`).
	///
	/// A level whose member takes a value out of a lazy wrapper stays in the closure, so that the value is made no earlier than
	/// the closure is called, unless what the function binds before has made it already. So does a level whose member takes a
	/// member of the closure's own loop of builders.
	private func namesOfLevelsReadFirst(in function: Int, apartFrom namesAround: Set<String>) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		switch body.kind {
		case .type:
			break
		case .libraryCall, .level, .placeBuilder:
			return []
		}
		guard !body.levelUses.isEmpty else { return [] }
		let constructsActor = body.constructsActor || body.isRoot && form.constructsTypeOfRoot && body.scope.instantiable.declarationType == .actorType
		let firstItemsReading = firstItemsReadingInstances(in: function)
		var taken = body.ownNames.union(body.rows.indices.map { rowNames[reads.functions[function].firstRow + $0] })
		// How many uses make each level that the function binds once, and the name it binds it under.
		var usesByLevelMade = [SeamSignature.ScopeEnum.Key: Int]()
		var nameByLevelMade = [SeamSignature.ScopeEnum.Key: String]()
		for use in body.levelUses {
			if let key = Self.levelMadeForEveryUse(by: use, in: body) {
				usesByLevelMade[key, default: 0] += 1
			}
		}
		let usesInPlaceOrder = Set(body.levelUsesInPlaceOrder.values.joined())
		return body.levelUses.enumerated().map { index, use in
			if function == 0, let level = reads.levelCaptured(readBy: Int32(index)) {
				return level.name
			}
			if let key = Self.levelMadeForEveryUse(by: use, in: body), let count = usesByLevelMade[key], count > 1 {
				let name = nameByLevelMade[key] ?? InventedName(.level, of: "\(source(of: use.answer, given: [.exists], in: function).expression)_plain").free { taken.contains($0) || namesAround.contains($0) }
				nameByLevelMade[key] = name
				taken.insert(name)
				return name
			}
			let wrapperType = body.items[Int(use.spot)].property.propertyType
			guard let (scopeEnum, position) = use.member, !Self.isNewFromEachCall(use), !use.fields.isEmpty || constructsActor && HolderOfValue.isReadBeforeActor(use, inClosureOf: wrapperType) || Self.holdsMoreThanItReads(use, in: wrapperType),
			      case let .built(_, call, _) = body.items[Int(use.spot)].kind, !body.calls[Int(call)].isInPlace, usesInPlaceOrder.contains(Int32(index)) || !wrapperType.isConstant
			else { return "" }
			guard !constructsActor || scopeEnum.key.isSendable || form.readsPlainLevelsBeforeWrappersOfActorsInLoops || !body.isInLoopOfCalls else { return "" }
			for read in use.fields {
				guard isBoundOrMade(body.reads[Int(read)].answer, given: body.reads[Int(read)].form, before: Self.itemWritten(with: use.spot, in: body), firstItemsReading: firstItemsReading, in: function) else { return "" }
			}
			// A level that comes in as a closure is read by a call, `up()`, whose parentheses are no part of a name.
			let handed = source(of: use.answer, given: [.exists], in: function).expression.prefix { $0 != "(" }
			let name = InventedName(.level, of: "\(handed)_\(scopeEnum.cases[position].name)").free { taken.contains($0) || namesAround.contains($0) }
			taken.insert(name)
			return name
		}
	}

	/// The level that `use` makes as each use of `body` for that level does, where the function can bind it before the first of
	/// them: not where a loop of builders holds the use, whose functions stand before what the root binds.
	private static func levelMadeForEveryUse(by use: TypeBody.LevelUse, in body: TypeBody) -> SeamSignature.ScopeEnum.Key? {
		guard use.isMadeForEveryUse, !use.isMadeInClosure, body.items[Int(use.spot)].loop < 0 else { return nil }
		return use.made?.parts.first?.scopeEnum.key
	}

	/// Names the members that the closures of `function`'s wrappers call for the next level, or hand on in a function that calls
	/// them with what it is forwarded, where the level they are of has others: each is a closure, which holds only what its own
	/// call needs. A closure that captured the level itself would keep alive what the others hold as long as the wrapper lives,
	/// such as a value that the caller handed on to a place beside it.
	///
	/// The member is still called once for each object the wrapper makes, unlike a level read first (`levelNames`).
	private func namesOfMembersReadFirst(in function: Int, apartFrom namesAround: Set<String>) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		switch body.kind {
		case .type:
			break
		case .libraryCall, .level, .placeBuilder:
			return []
		}
		guard !body.levelUses.isEmpty else { return [] }
		var taken = body.ownNames.union(body.rows.indices.map { rowNames[reads.functions[function].firstRow + $0] }).union(levelNames[function])
		return body.levelUses.enumerated().map { index, use in
			guard levelNames[function][index].isEmpty, let step = Self.memberReadByClosure(of: use),
			      case let .built(_, call, _) = body.items[Int(use.spot)].kind, !body.calls[Int(call)].isInPlace, !body.items[Int(use.spot)].property.propertyType.isConstant
			else { return "" }
			let handed = source(of: use.answer, given: [.exists], in: function).expression.prefix { $0 != "(" }
			let name = InventedName(.level, of: "\(handed)_\(step.scopeEnum.cases[step.position].name)").free { taken.contains($0) || namesAround.contains($0) }
			taken.insert(name)
			return name
		}
	}

	/// Names the levels that the function of an `actor` takes a closure for (`TypeBody.Row.isReadByClosureForActor`) and that a
	/// closure of one of its wrappers reads, by the row's index among the root's. The function reads each once, before the wrappers.
	///
	/// A wrapper’s closure that called the closure the function takes would capture a parameter, and Swift 6.2 lets the actor’s
	/// initializer take no wrapper that does (“sending 'room' risks causing data races”). What the parameter returns, it takes. All
	/// that the wrappers make then holds one level, as where a function that builds no actor takes the level itself. What the
	/// function builds at once still calls the closure: Swift would take a level that is handed on beside a parameter for the
	/// parameter’s own.
	///
	/// A lazy value that fills a place of the actor goes on calling the closure where the level may come from a plain one
	/// (`TypeBody.Row.isReadByLazyPlacesOfActor`). Swift then refuses the library, as it refuses SafeDI 2.4.6’s code: an app in the
	/// Swift 5 language mode could otherwise share an object with the actor without a word from Swift.
	///
	/// A level that Swift has to refuse stays in the closure (`TypeBody.Row.isReadByWrappersOfActor`), and so does a mock’s, as it
	/// may hold a builder that a test goes on using
	/// (`TypeCodeForm.readsPlainLevelsBeforeWrappersOfActorsInLoops`).
	///
	/// It reads each answer of the function’s calls, and each of its items, once.
	private func namesOfRowsReadFirst(in index: Int, apartFrom namesAround: Set<String>) -> [Int: String] {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		guard case .type = body.kind, form.readsPlainLevelsBeforeWrappersOfActorsInLoops, body.constructsActor, body.rows.indices.contains(where: { reads.rows[function.firstRow + $0].isReadByClosureForActor }) else { return [:] }
		var readByWrappers = Set<Int32>()
		func read(_ answer: TypeBody.Answer) {
			switch answer {
			case let .row(row):
				readByWrappers.insert(row)
			case let .level(use):
				guard levelNames[index].isEmpty || levelNames[index][Int(use)].isEmpty, memberNames[index].isEmpty || memberNames[index][Int(use)].isEmpty,
				      case let .row(row) = body.levelUses[Int(use)].answer
				else { return }
				readByWrappers.insert(row)
			case .item, .made, .forwarded, .handed, .field, .nothing, .notBoundYet:
				break
			}
		}
		for call in body.calls where !body.items[Int(call.spot)].property.propertyType.isConstant {
			GenerationWork.record(1 + call.answers.count, by: .writingFunctionLines)
			for answer in call.answers {
				read(answer)
			}
		}
		// A lazy value of a place that the app fills is made around the level’s member, not around a call. An instantiator there keeps
		// the member itself.
		for item in body.items where !item.property.propertyType.isConstant && !item.property.propertyType.isAnyInstantiator {
			if case let .place(use) = item.kind {
				GenerationWork.record(1, by: .writingFunctionLines)
				if case let .row(row) = body.levelUses[Int(use)].answer, !body.rows[Int(row)].isReadByLazyPlacesOfActor {
					read(.level(use))
				}
			}
		}
		var taken = body.ownNames.union(body.rows.indices.map { rowNames[function.firstRow + $0] }).union(levelNames[index]).union(memberNames[index])
		return body.rowsInParameterOrder.reduce(into: [:]) { names, row in
			let rowOfRoot = function.firstRow + Int(row)
			guard reads.rows[rowOfRoot].isParameter, reads.rows[rowOfRoot].isReadByClosureForActor, !body.rows[Int(row)].isReadByWrappersOfActor, readByWrappers.contains(row) else { return }
			let name = InventedName(.level, of: rowNames[rowOfRoot]).free { taken.contains($0) || namesAround.contains($0) }
			taken.insert(name)
			names[rowOfRoot] = name
		}
	}

	/// What the function of the index `index` binds each level under that it reads before its wrappers.
	private func linesReadingRowsFirst(in index: Int) -> [String] {
		guard !namesOfRowsReadFirst.isEmpty else { return [] }
		let function = reads.functions[index]
		return module.bodies[function.body].rowsInParameterOrder.compactMap { row in
			namesOfRowsReadFirst[function.firstRow + Int(row)].map { "let \($0) = \(rowNames[function.firstRow + Int(row)])()" }
		}
	}

	/// Whether a level that is read before the closure goes to an actor as new. The actor's initializer takes it as `sending`,
	/// which Swift 6.2 refuses for what a closure captures ("sending 'up' risks causing data races"). The member says `sending`
	/// too, so Swift has checked what the level holds where the caller fills its places, and the actors of one builder share only
	/// the level itself, whose parts nothing changes: a `LazilyInstantiated` that the caller makes for it is made anew for each
	/// reader (`RootReads.findWrappersMadeForEachReader()`), which Swift wouldn't ask for. Of a member that doesn't say so, as a
	/// carrier's `let`, nothing is checked, so Swift decides here.
	private static func isGivenAsNew(_ use: TypeBody.LevelUse) -> Bool {
		guard use.isSentToActor, let (scopeEnum, position) = use.member else { return false }
		return scopeEnum.cases[position].isLevelSentToActor && (ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil || !scopeEnum.cases[position].isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable))
	}

	/// Whether an actor takes what a member of a `Sendable` level returns, and Swift 6.2 takes that for new only where the closure
	/// calls the member itself: what the member captures is `Sendable`, and so is what it is handed, but the level that it returns
	/// needn’t be, so one that is read before the closure is the closure’s own (“sending 'sheet' risks causing data races”).
	private static func isNewFromEachCall(_ use: TypeBody.LevelUse) -> Bool {
		guard use.isSentToActor, let (scopeEnum, position) = use.member else { return false }
		return scopeEnum.key.isSendable && (ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil || !scopeEnum.cases[position].isLetChildOfCarrier(inSendableEnum: true))
	}

	/// The member that the closure of `use`'s wrapper calls for the level it hands on, or hands on itself
	/// (`TypeBody.LevelUse.valuesOfFunction`), where that is a closure of a level that has other members and that nothing else
	/// has to be called for.
	private static func memberReadByClosure(of use: TypeBody.LevelUse) -> TypeBody.LevelStep? {
		func isLet(_ step: TypeBody.LevelStep) -> Bool {
			ReservedName.seamCarrier(ofEnum: step.scopeEnum.type) != nil && step.scopeEnum.cases[step.position].isLetChildOfCarrier(inSendableEnum: step.scopeEnum.key.isSendable)
		}
		guard let member = use.member, use.made == nil, use.levelMadeAround == nil, !use.isMadeInClosure, !use.callsClosure, !use.callsWithForwarded, use.way.allSatisfy(isLet) else { return nil }
		let step = TypeBody.LevelStep(scopeEnum: member.scopeEnum, position: member.position)
		guard !isLet(step), (use.way + [step]).contains(where: { $0.scopeEnum.cases.count > 1 }) else { return nil }
		return step
	}

	/// Names the builders that the closures in the level's function `function` capture, each apart from what the function takes,
	/// which the closure reads beside it.
	private func namesOfCapturedBuilders(in function: Int) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard case .level = body.kind, body.levelUses.contains(where: { Self.isHeldInInstantiator($0) }) else { return [] }
		var taken = Set(body.rows.indices.map { rowNames[reads.functions[function].firstRow + $0] })
		return body.levelUses.enumerated().map { index, use in
			guard Self.isHeldInInstantiator(use) else { return "" }
			let name = InventedName(.level, of: "\(ReservedName.levelParameterName)_builder\(index == 0 ? "" : "\(index)")").free { taken.contains($0) }
			taken.insert(name)
			return name
		}
	}

	/// Whether the member of the caller's own level that `use` reads is at a place held in an instantiator, so that it returns a
	/// builder.
	private static func isHeldInInstantiator(_ use: TypeBody.LevelUse) -> Bool {
		use.member.map { $0.scopeEnum.cases[$0.position].isHeldInInstantiator } ?? false
	}

	/// Whether a closure that makes the read `use`, which hands its members no value, would keep alive more than the read
	/// returns: a level on the way has another member, whose fill may hold a value the caller forwarded, and that value would
	/// then live as long as a builder that never reads it.
	///
	/// A carrier's member that leads back into a loop of levels stays in the closure, since read outside it, it would make the
	/// next round's level for every object, as 2.4.6 has it. A builder struct's member is read first in a loop too: the struct
	/// holds functions, and the next round's level is made only when one of them is called. A read that the body hands on as a
	/// closure itself stays in the closure.
	///
	/// So does a builder struct's member behind a `Sendable` wrapper: what it returns can be a level that isn't `Sendable`,
	/// which the wrapper's closure may make but not capture. A carrier's constant is `Sendable` there, as its carrier is.
	private static func holdsMoreThanItReads(_ use: TypeBody.LevelUse, in wrapperType: Property.PropertyType) -> Bool {
		guard let member = use.member, use.made == nil, use.levelMadeAround == nil, use.levelMadeAroundMember == nil, !use.isMadeInClosure, !use.callsClosure, !use.callsWithForwarded, use.valuesOfFunction == 0 else { return false }
		let steps = use.way + [TypeBody.LevelStep(scopeEnum: member.scopeEnum, position: member.position)]
		return steps.contains { $0.scopeEnum.cases.count > 1 } && steps.allSatisfy { step in
			if ReservedName.seamCarrier(ofEnum: step.scopeEnum.type) == nil {
				!wrapperType.isSendable
			} else {
				step.scopeEnum.cases[step.position].isLetChildOfCarrier(inSendableEnum: step.scopeEnum.key.isSendable)
			}
		}
	}

	/// The item whose lines hold those of the item `spot`: the first member of its loop, where it is in one.
	private static func itemWritten(with spot: Int32, in body: TypeBody) -> Int32 {
		body.items[Int(spot)].loop < 0 ? spot : body.items[Int(spot)].loop
	}

	/// Whether what `answer` finds can be read just before `item` with nothing made for it: a value the function has bound, or
	/// one of a lazy wrapper that what the function binds before has made already (`firstItemsReading`).
	private func isBoundOrMade(_ answer: TypeBody.Answer, given form: ReadForm, before item: Int32, firstItemsReading: [String: Int32], in function: Int) -> Bool {
		if case .made = answer {
			return false
		} else {
			let source = source(of: answer, given: form, in: function)
			return source.value == source.expression || (firstItemsReading[source.expression] ?? item) < item
		}
	}

	/// Binds the struct of each run of the values that the members of `function`'s levels are handed, once, just before the
	/// first item that needs it, so that a run's values are written once however many members take them.
	///
	/// A run that holds a value the function hasn't bound, which a closure makes when it is called (`isBoundOrMade`), is formed
	/// where the member is called, and so is one in a closure that returns a level (`TypeBody.LevelUse.isMadeInClosure`).
	///
	/// The work grows with what the function's members are handed, and each run's values are spelled once: a later member that is
	/// handed what an earlier one is only compares which reads they are.
	/// - Returns: The longest run bound of what each use's member is handed.
	private mutating func bindRuns(in function: Int, apartFrom namesAround: Set<String>) -> [BoundRun?] {
		let body = module.bodies[reads.functions[function].body]
		var runs = [BoundRun?](repeating: nil, count: body.levelUses.count)
		guard case .type = body.kind, let carrierValues = body.library.flatMap({ module.libraries[$0]?.carrierValues }) else { return runs }
		struct ValueSource: Equatable {
			let answer: TypeBody.Answer
			let form: ReadForm
		}
		struct Binding {
			let spot: NumberPair
			let run: BoundRun
			let previous: String?
			/// What the values are read from, in the run's order, which decides how each is spelled.
			let sources: [ValueSource]
			let values: [String]
			/// Whether the values were found bound or made before the item that the run was first bound for, and so before any later.
			let areBoundOrMade: Bool
			/// The binding's place among the reads of runs.
			let position: Int
		}
		var bindings = [Binding]()
		var bindingByRun = [String: Int]()
		var boundRuns = [SeamCarrierValues.Run: BoundRun]()
		var lastReadByName = [String: Int]()
		var position = 0
		func read(_ name: String?) {
			if let name {
				lastReadByName[name] = position
			}
			position += 1
		}
		let firstItemsReading = firstItemsReadingInstances(in: function)
		let usesAsWritten = body.levelUses.enumerated()
			.map { index, use in (item: Self.itemWritten(with: use.spot, in: body), spot: use.spot, index: index) }
			.sorted { $0 < $1 }
			.map(\.index)
		for index in usesAsWritten {
			let use = body.levelUses[index]
			guard !use.isMadeInClosure, let member = use.member, SeamCarrierValues.level(ofEnum: member.scopeEnum.type) != nil else { continue }
			let fields = member.scopeEnum.cases[member.position].values?.fields ?? []
			guard let taken = carrierValues.use(ofEnum: member.scopeEnum.type, fields: fields), let takenRun = taken.run else { continue }
			let item = Self.itemWritten(with: use.spot, in: body)
			let isReadInPlace = body.items[Int(use.spot)].property.propertyType.isConstant
			var previous: BoundRun?
			for run in taken.runs where run.end <= takenRun.end {
				let positions = (previous?.run.end ?? 0)..<run.end
				let bound = boundRuns[run] ?? BoundRun(run: run, name: InventedName(.run, of: run.bindingName).free { namesAround.contains($0) })
				boundRuns[run] = bound
				let binding = bindingByRun[bound.name].map { bindings[$0] }
				let sources = use.fields[positions].map { ValueSource(answer: body.reads[Int($0)].answer, form: body.reads[Int($0)].form) }
				if let binding, binding.run.run == run, binding.previous == previous?.name, binding.sources == sources, isReadInPlace || binding.areBoundOrMade {
					previous = bound
					continue
				}
				let areBoundOrMade = sources.allSatisfy { isBoundOrMade($0.answer, given: $0.form, before: item, firstItemsReading: firstItemsReading, in: function) }
				guard isReadInPlace || areBoundOrMade else { break }
				let values = zip(fields[positions], use.fields[positions]).map { field, read in
					"\(field.property.label.spelledAsArgumentLabel): \(value(of: field, readAs: body.reads[Int(read)], in: function))"
				}
				if let binding {
					guard binding.previous == previous?.name, binding.values == values else { break }
				} else {
					bindingByRun[bound.name] = bindings.count
					bindings.append(Binding(
						spot: NumberPair(function, use.spot),
						run: bound,
						previous: previous?.name,
						sources: sources,
						values: values,
						areBoundOrMade: areBoundOrMade,
						position: position,
					))
					read(previous?.name)
				}
				previous = bound
			}
			if let previous {
				runs[index] = previous
				read(previous.name)
			}
		}
		for binding in bindings {
			// The run before is handed on with `consume` where this is its last read. Without it, Swift 6.2's -O copies the whole
			// chain of runs at each one, which made a build of a wide library's tree five times slower. No function that makes a
			// loop's member, which is called again, captures a run: what such a member is handed is bound where its first run is,
			// so the level it returns is read before the loop (`namesOfLevelsReadFirst`).
			let previous = binding.previous.map { name in
				["\(SeamCarrierValues.previousName): \(lastReadByName[name] == binding.position ? "consume " : "")\(name)"]
			} ?? []
			linesOfRuns[binding.spot, default: []].append("let \(binding.run.name) = \(binding.run.run.typeName)(\((previous + binding.values).joined(separator: ", ")))")
		}
		return runs
	}

	/// The first item of `function`'s body that takes the instance out of each lazy wrapper where the item is bound, and not in
	/// a closure, by the wrapper's expression: from there on the wrapper's value is made. For one that only the type's own
	/// initializer takes it is the last item that makes a value: after it, reading the instance changes no order.
	private func firstItemsReadingInstances(in function: Int) -> [String: Int32] {
		let body = module.bodies[reads.functions[function].body]
		var firstItems = [String: Int32]()
		func record(_ answer: TypeBody.Answer, given form: ReadForm, at item: Int) {
			// A level is in no wrapper.
			guard !answer.isLevel else { return }
			let source = source(of: answer, given: form, in: function)
			if source.exists, source.value != source.expression {
				firstItems[source.expression] = min(firstItems[source.expression] ?? .max, Int32(item))
			}
		}
		for (index, item) in body.items.enumerated() where item.property.propertyType.isConstant {
			switch item.kind {
			case .unavailable, .place:
				break
			case let .alias(_, read, _, _),
			     let .evaluated(_, read, _),
			     let .keptByLoop(read, _):
				record(body.reads[Int(read)].answer, given: body.reads[Int(read)].form, at: index)
			case let .built(built, call, _):
				let call = body.calls[Int(call)]
				let called = call.isInPlace ? nil : reads.function(ofBody: built)
				for row in module.bodies[Int(built)].rows.indices {
					if let called {
						let taken = reads.rows[reads.index(ofRow: Int32(row), in: called)]
						guard taken.isParameter, !taken.form.contains(.isLazy) else { continue }
					}
					record(call.answers[row], given: call.forms[row], at: index)
				}
			}
		}
		// What the member of a level is handed is read where the function asks for the level, for an item that it makes.
		for use in body.levelUses where body.items[Int(use.spot)].property.propertyType.isConstant && !use.isMadeInClosure && !use.isSentToActor && use.valuesOfFunction == 0 {
			for read in use.fields where !body.reads[Int(read)].isHandedLazily {
				record(body.reads[Int(read)].answer, given: body.reads[Int(read)].form, at: Int(use.spot))
			}
		}
		// The type’s own initializer reads each instance it takes in any case. Once the function has made all that it makes, an
		// item before that call can read it too, and nothing is made in another order.
		let lastItemMakingValue = body.items.lastIndex { $0.property.propertyType.isConstant } ?? -1
		for case let .read(_, read) in body.arguments {
			record(body.reads[Int(read)].answer, given: body.reads[Int(read)].form, at: lastItemMakingValue)
		}
		return firstItems
	}

	/// What binds, before the item at `spot`, the runs of values its members take (`bindRuns(in:apartFrom:)`), then the levels its closure
	/// reads (`namesOfLevelsReadFirst(in:apartFrom:)`).
	private func linesOfLevels(before spot: Int, in function: Int) -> [String] {
		(linesOfRuns[NumberPair(function, spot)] ?? []) + (levelsReadFirst[NumberPair(function, spot)] ?? []).map { use in
			if memberNames[function][Int(use)].isEmpty {
				"let \(levelNames[function][Int(use)]) = \(levelRead(use, in: function))"
			} else {
				"let \(memberNames[function][Int(use)]) = \(levelReadBeforeFillersMember(use, in: function, callingMember: false))"
			}
		}
	}

	/// What builds the levels of `libraries(ofLevel:in:)` around a builder with no scope. A function builds one for each place that
	/// it leaves `nil`, so the libraries' enums and the forms of their builders are read once here, not once for each of those
	/// places. It holds a reference to each of those enums and a form for each, while the root's code is written. Only the root of
	/// a library type has such levels, so the lookups that the runtime makes for a new type of key cost no other root.
	private var levelsWithoutScope = [LevelsWithoutScopeSource: ScopeGenerator.LevelsWithoutScope]()

	/// Where the enums of some levels come from: the library whose tree a body is of, and the library that the levels are of, as the
	/// first one reads it.
	private struct LevelsWithoutScopeSource: Hashable {
		let library: TypeDescription?
		let seamType: TypeDescription
	}

	/// What the functions being written read as `nil`: the names under which they capture a value that nothing hands them where
	/// they are declared (`ValuesReadWhereBound.namesOfNothing`).
	private var namesOfNothing = Set<String>()

	/// The names under which the functions declared in `holder` read nothing, where those of `namesOfNothing` do in it.
	private func namesOfNothing(in holder: Int) -> Set<String> {
		guard let found = reads.valuesReadWhereBound else { return [] }
		return (reads.readsWhereBound(holder) ? namesOfNothing.subtracting(found.namesBound[holder] ?? []) : []).union(found.namesOfNothing[holder] ?? [])
	}

	/// The functions declared in another function, by that function and the item they stand before.
	private var functionsByPlace = [Int: [Int: [Int]]]()

	/// A call of a level's function that takes a closure for what the level's places hold.
	private struct HandingCall: Hashable {
		let function: Int
		let call: Int32
	}

	/// The name of the function of a level that the module's file scope declares, from the level and the library call that
	/// reaches it: the same on every run, whatever roots there are and whichever comes first.
	private static func nameDeclaredOncePerModule(of body: TypeBody) -> String {
		guard case let .level(key) = body.kind else { return "" }
		var hash = SeamSignatureHash()
		for type in [body.namingType, key.seamType, key.holeType.instantiatedType, key.holeType.builtType] + (key.describedType.map { [$0] } ?? []) {
			hash.combine(type.asSource)
		}
		hash.combine("\(key.isSendable) \(body.isSendable)")
		return ReservedName.levelFunctionName(ofLevelOf: key.seamType, hash: hash.hexadecimal)
	}

	/// Names what the closures of each member's calls are handed: by the label it is read by, or apart from it where code in
	/// the closure can read the same name of the member's closure, of its function, or of a closure around it.
	///
	/// The work is one look at each row and at each answer of the functions whose calls hand such a closure.
	private func nameHandedValues() -> [HandingCall: [String]] {
		var names = [HandingCall: [String]]()
		for (index, function) in reads.functions.enumerated() {
			let body = module.bodies[function.body]
			guard body.calls.contains(where: { module.bodies[Int($0.body)].placeBuilder >= 0 }) else { continue }
			let namesOfRows = Set(body.rows.indices.map { rowNames[function.firstRow + $0] })
			let rowsRead = handedRowsRead(by: body)
			var namesInUse = [Int32: Set<String>]()
			for (position, call) in body.calls.enumerated() {
				let placeBuilder = module.bodies[Int(call.body)].placeBuilder
				guard placeBuilder >= 0 else { continue }
				var taken = namesInUse[call.spot] ?? Set(memberParameterNames(at: Int(call.spot), in: index))
				let handed = reads.function(ofBody: placeBuilder)
				let closure = module.bodies[Int(placeBuilder)]
				var named = [String](repeating: "_", count: closure.rows.count)
				for row in closure.rowsInParameterOrder where reads.rows[reads.index(ofRow: row, in: handed)].exists && rowsRead.contains(HandedRow(call: Int32(position), row: row)) {
					let label = rowNames[reads.index(ofRow: row, in: handed)]
					let isTaken = { namesOfRows.contains($0) || taken.contains($0) }
					let name = isTaken(label) ? InventedName(.handed, of: label).free(where: isTaken) : label
					taken.insert(name)
					named[Int(row)] = name
				}
				names[HandingCall(function: index, call: Int32(position))] = named
				namesInUse[call.spot] = taken
			}
		}
		return names
	}

	/// A row of the closure that the call `call` of a function hands a level's function.
	private struct HandedRow: Hashable {
		let call: Int32
		let row: Int32
	}

	/// What the calls `body` makes in the closures its other calls hand take of what those closures are handed.
	private func handedRowsRead(by body: TypeBody) -> Set<HandedRow> {
		var rowsRead = Set<HandedRow>()
		for call in body.calls where !call.within.isEmpty {
			let called = reads.function(ofBody: call.body)
			for (row, answer) in call.answers.enumerated() {
				if case let .handed(handing, handed) = answer {
					let taken = reads.rows[reads.index(ofRow: Int32(row), in: called)]
					if taken.isParameter {
						rowsRead.insert(HandedRow(call: handing, row: handed))
					}
				}
			}
		}
		return rowsRead
	}

	/// Names each row for the label it is read by, or apart from it where the function's body binds that label itself, or
	/// reads it in two forms. The names are a function's parameters, so each function has names of its own, and a parameter
	/// takes the plain label wherever it can, in the parameters' order: `GeneratedNameAllocator` claims names for one scope
	/// before any is written and would hold a table of the body's own names, which the module has (`TypeBody.ownNames`), for
	/// every function of every root.
	private static func rowNames(of reads: RootReads, in module: TypeBodies) -> [String] {
		var names = [String](repeating: "", count: reads.rows.count)
		let namesOfRootValues = reads.functions.first.map { root in
			module.bodies[root.body].items.map(\.property).map(module.bodies[root.body].name(of:))
				+ module.bodies[root.body].forwarded.indices.map { module.bodies[root.body].name(ofForwarded: $0, isHandedOn: true) }
				+ reads.levelsOfRoot.map(\.name)
		} ?? []
		for function in reads.functions {
			let body = module.bodies[function.body]
			var taken = Set<String>()
			var attemptsByLabel = [String: Int]()
			for row in body.rows.indices {
				if let value = reads.rows[function.firstRow + row].capturedValue {
					names[function.firstRow + row] = namesOfRootValues[value]
					taken.insert(namesOfRootValues[value])
				} else if reads.rows[function.firstRow + row].isReadWhereBound {
					let name = module.spellings[Int(body.rows[row].spelling)].label
					names[function.firstRow + row] = name
					taken.insert(name)
				}
			}
			for row in body.rowsInParameterOrder {
				let index = function.firstRow + Int(row)
				guard reads.rows[index].isParameter || reads.rows[index].isMade else { continue }
				let label = module.spellings[Int(body.rows[Int(row)].spelling)].label
				let isTaken = { body.ownNames.contains($0) || taken.contains($0) }
				let name: String
				if isTaken(label) {
					// The names taken only grow, so those that the last value of the label found taken still are.
					var attempts = attemptsByLabel[label, default: 0]
					let attemptsBefore = attempts
					name = InventedName(.fromAbove, of: label).free(after: &attempts, where: isTaken)
					GenerationWork.record(attempts - attemptsBefore, by: .settlingReadsOfRoot)
					attemptsByLabel[label] = attempts
				} else {
					name = label
				}
				taken.insert(name)
				names[index] = name
			}
		}
		return names
	}

	/// The name each level's function takes its cases' values under in its members' closures: `values`, with an underscore
	/// more for as long as a name the closures read from outside could be one of theirs. Every name such a closure invents
	/// begins with it: the struct of values is named for it alone, a value taken by itself and a value captured out of the
	/// struct for it and their label (`fieldRead(_:ofMember:readsWrapper:in:)`). So a closure's own name never hides a value
	/// from above whose label is spelled like one, such as `values` or `values_token` (`InventedName`).
	///
	/// The work is a look at each row of the levels' functions and of the closures handed to them, once and once more for
	/// each underscore that follows `values` in one of their labels. The growth row of stacked library features
	/// (`MT-stacked-feature-seams` in Scripts/generate-time-check.py) times it.
	private static func valuesNames(of reads: RootReads, in module: TypeBodies, amongRowsNamed rowNames: [String]) -> [String] {
		reads.functions.map { function in
			let body = module.bodies[function.body]
			guard case .level = body.kind else { return InventedName(.values).spelling(0) }
			// What a closure is handed stands under its row's name, or under one that begins with it (`nameHandedValues()`).
			let handed = body.calls.map { module.bodies[Int($0.body)].placeBuilder }.filter { $0 >= 0 }.map { reads.functions[reads.function(ofBody: $0)] }
			let names = ([function] + handed).flatMap { rowNames[$0.firstRow..<($0.firstRow + module.bodies[$0.body].rows.count)] }
			return InventedName(.values).free { values in
				names.contains { InventedName.isName($0, amongThoseOf: values) }
			}
		}
	}

	// MARK: Statements

	/// The labels of the values a library's initializer takes that its code reads: in the root's own body, as an argument of a
	/// function it calls, or captured by one of its functions. A deferred value of no other label needs a wrapper, and Swift
	/// 6.2 warns of one that nothing reads: "initialization of immutable value 'leaf' was never used".
	func labelsReadOfForwarded() -> Set<String> {
		guard let root = reads.functions.first else { return [] }
		let body = module.bodies[root.body]
		var positions = reads.forwardedPositionsCaptured.union(body.forwardedPositionsRead)
		var steps = positions.count
		for call in body.calls {
			steps += call.answers.count
			let called = call.isInPlace ? nil : reads.function(ofBody: call.body)
			for (row, answer) in call.answers.enumerated() where called.map({ reads.rows[reads.index(ofRow: Int32(row), in: $0)].isParameter }) ?? true {
				if case let .forwarded(position) = answer {
					positions.insert(Int(position))
				}
			}
		}
		GenerationWork.record(steps, by: .findingLabelsReadOfForwarded)
		return Set(positions.map { body.forwarded[$0].label })
	}

	/// The indentation of a root's statements.
	static let rootStatementIndentation = "        "

	/// The root's statements, each indented as a root's are.
	func body() throws -> String {
		guard let root = reads.functions.first else { return "" }
		let body = module.bodies[root.body]
		let functionsByRootItem = functionsInOrderDeclared()
		// What the functions capture of the levels the root is handed stands before the first function.
		var lines = reads.levelsOfRootCaptured.sorted().map { level in
			"let \(reads.levelsOfRoot[level].name) = \(levelRead(reads.levelsOfRoot[level].use, in: 0))"
		}
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			for function in functionsByRootItem[spot] where !functionsDeclaredByAnother.contains(function) {
				lines += try linesWritten[function] ?? functionLines(function, in: 0)
			}
			lines += try itemLines(at: spot, in: 0)
		}
		lines = linesGivingValuesToChildrenOfActors() + linesSharingObjectsWithActors() + lines
		return GeneratedCodeText.indentingNonEmptyLines(of: lines.joined(separator: "\n"), by: Self.rootStatementIndentation)
	}

	/// The declaration of the function the module calls the root's body by outside every root, each of its lines unindented:
	/// it holds the functions that only it calls by name, as a root does.
	func sharedFunctionLines(named name: String, attributes: String) throws -> [String] {
		guard let function = reads.functions.first else { return [] }
		let body = module.bodies[function.body]
		let functionsByItem = functionsInOrderDeclared()
		var lines = [String]()
		for (spot, item) in body.items.enumerated() where item.loop < 0 || Int(item.loop) == spot {
			for function in functionsByItem[spot] where !functionsDeclaredByAnother.contains(function) {
				lines += try linesWritten[function] ?? functionLines(function, in: 0)
			}
			lines += try itemLines(at: spot, in: 0)
		}
		lines = linesGivingValuesToChildrenOfActors() + lines + lastStatementsOfTypeFunction(0)
		let header = "static func \(name)(\(parametersOfTypeFunction(0))) -> \(body.returnedType.asSource) {"
		return [attributes.isEmpty ? header : "\(attributes) \(header)"] + lines.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: ScopeGenerator.standardIndent) } + ["}"]
	}

	/// The functions that hand what makes a builder on where a child of an actor takes the builder and the actor takes the child:
	/// Swift picks the first where the child is `Sendable`, for then the actor takes nothing of the builder, and else the second,
	/// which takes only a builder the caller gives away. Swift 6.2.3 reports a builder that holds a value the caller keeps
	/// where it is handed over: “sending value of non-Sendable type 'Instantiator<Service>' risks causing data races”.
	///
	/// An actor that takes a child inside a type that erases it takes nothing of the builder where either type is `Sendable`. Two
	/// more functions of the same name, of which Swift picks one as well, tell which of the two types decides.
	///
	/// Their answer is a constant, which names a type by a `@Sendable` function that returns an optional of it and is never called.
	/// A metatype would do where it is written at the call, but Swift 6.2.3 counts a constant that holds one a function returned as
	/// shared, and then refuses to give away a builder that shares nothing: “sending value of non-Sendable type
	/// 'Instantiator<Service>' risks causing data races”.
	private func linesGivingValuesToChildrenOfActors() -> [String] {
		guard !giverName.isEmpty else { return [] }
		let prefix = ScopeGenerator.localFunctionPrefix(isSendable: true)
		let taker = asksAboutErasers ? "@Sendable () -> Taker?" : "Taker.Type"
		var lines = [
			"\(prefix)func \(giverName)<Taker: Sendable, Value>(_ value: Value, to _: \(taker)) -> Value { value }",
			"\(prefix)func \(giverName)<Taker, Value>(_ value: \(HolderOfValue.generatedCode.spelling("Value")), to _: \(taker)) -> Value { value }",
		]
		if asksAboutErasers {
			lines.append("\(prefix)func \(giverName)<Others, Child, Eraser: Sendable>(to _: @Sendable () -> Others?, and _: Child.Type, in _: Eraser.Type) -> @Sendable () -> (Others, Eraser)? { { nil } }")
			lines.append("\(prefix)func \(giverName)<Others, Child, Eraser>(to _: @Sendable () -> Others?, and _: Child.Type, in _: Eraser.Type) -> @Sendable () -> (Others, Child)? { { nil } }")
		}
		for (value, names) in takersNames.sorted(by: { $0.key < $1.key }) {
			lines += linesNamingTakers(reads.typesHandingValuesToActors[value] ?? [], names: names)
		}
		return lines
	}

	/// A function that names the type `type` for those that take one (`linesGivingValuesToChildrenOfActors()`).
	private static func functionNaming(_ type: String) -> String {
		"{ nil as (\(type))? }"
	}

	/// What names the types `takers` as one type: an alias, or where some are erased a constant for each of those, which adds the
	/// type Swift picks to the constant before it. The last of `names` names them all.
	///
	/// Each pick is a statement of its own. As one expression, the calls would stand inside one another, and Swift 6.2.3 gives up on
	/// about 14 of them: “the compiler is unable to type-check this expression in reasonable time”.
	private func linesNamingTakers(_ takers: [RootReads.TypeHandingValues], names: [String]) -> [String] {
		let plainTakers = takers.lazy.filter { $0.eraser == nil }.map(\.type.asSource).joined(separator: ", ")
		let erasedTakers = takers.compactMap { taker in taker.eraser.map { (type: taker.type, eraser: $0) } }
		guard !erasedTakers.isEmpty else { return names.map { "typealias \($0) = (\(plainTakers))" } }
		GenerationWork.record(erasedTakers.count, by: .writingFunctionLines)
		var others = Self.functionNaming(plainTakers)
		return zip(names, erasedTakers).map { name, taker in
			let line = "let \(name) = \(giverName)(to: \(others), and: \(taker.type.asSource).self, in: \(taker.eraser.asSource).self)"
			others = name
			return line
		}
	}

	/// The functions through which an object goes into a place that an actor keeps (`shared(_:erasedTo:withActor:at:in:)`).
	///
	/// A level's member returns what its closure makes, which Swift takes for new whatever the closure captures: an actor would
	/// share a value that isn't `Sendable` with the code that bound it, and Swift would report nothing. What a closure gives as
	/// `sending` it checks (“returning task-isolated 'user' as a 'sending' result risks causing data races”). That closure is
	/// never called. An object that is itself `Sendable` may read what it likes, and Swift picks the first function for it.
	///
	/// A member that returns the level of an actor may have to give it away, though a closure in the level holds such a value.
	/// The last function gives the level as new: Swift has checked what the level's places hold where they are filled.
	///
	/// Where a function takes a closure that returns a lazy value’s wrapper, one more reads the instance for the check. Swift 6.2.3
	/// takes what a call of the closure returns for new too, and so reports nothing of a value that isn’t `Sendable`. What a
	/// function returns that the closure is handed to it ties to the closure.
	private func linesSharingObjectsWithActors() -> [String] {
		let prefix = "\(ScopeGenerator.localFunctionPrefix(isSendable: true))func \(sharerName)"
		return (sharesObjectsWithActors ? [
			"\(prefix)<Read, Object: Sendable>(reading _: () -> Read, _ make: () -> Object) -> Object { make() }",
			"\(prefix)<Read, Object>(reading _: () -> \(HolderOfValue.generatedCode.spelling("Read")), _ make: () -> Object) -> Object { make() }",
		] : []) + (readsInstancesThroughClosures ? [
			"\(prefix)<Instance>(readingInstanceOf wrapper: () -> \(Dependency.lazilyInstantiatedType)<Instance>) -> Instance { wrapper().\(Dependency.lazilyInstantiatedInstancePropertyName) }",
		] : []) + (givesLevelsToActors ? [lineGivingLevelsToActors] : [])
	}

	/// The function that gives the level of an actor as new.
	private var lineGivingLevelsToActors: String {
		"\(ScopeGenerator.localFunctionPrefix(isSendable: true))func \(sharerName)<Level>(_ make: () -> Level) -> \(HolderOfValue.generatedCode.spelling("Level")) { make() }"
	}

	/// The functions declared before each of the root's items: in the order a walk first reaches the loop of calls each is
	/// in, then its own, and last the one only that item calls.
	private func functionsInOrderDeclared() -> [[Int]] {
		var callCount = [Int](repeating: 0, count: reads.functions.count)
		var isCalledByItemItIsDeclaredBefore = [Bool](repeating: false, count: reads.functions.count)
		var firstOfLoop = [Int32: Int]()
		for (caller, function) in reads.functions.enumerated() where function.sharedName == nil {
			let loop = module.bodies[function.body].loopOfCalls
			firstOfLoop[loop] = firstOfLoop[loop] ?? caller
			for call in module.bodies[function.body].calls where !call.isInPlace {
				let called = reads.function(ofBody: call.body)
				callCount[called] += 1
				isCalledByItemItIsDeclaredBefore[called] = caller == 0 && Int(call.spot) == reads.functions[called].firstRootItem
			}
		}
		let positions = reads.functions.enumerated().map { index, function in
			(loop: firstOfLoop[module.bodies[function.body].loopOfCalls] ?? index, own: index)
		}
		var functionsByRootItem = [[Int]](repeating: [], count: reads.functions.first.map { module.bodies[$0.body].items.count } ?? 0)
		for function in reads.functions.indices.dropFirst().filter({ isLocal($0) && reads.places[$0] == nil && !reads.readsWhereBound($0) }).sorted(by: { positions[$0] < positions[$1] }) {
			functionsByRootItem[reads.functions[function].firstRootItem].append(function)
		}
		for item in functionsByRootItem.indices {
			if let last = functionsByRootItem[item].firstIndex(where: { callCount[$0] == 1 && isCalledByItemItIsDeclaredBefore[$0] }) {
				functionsByRootItem[item].append(functionsByRootItem[item].remove(at: last))
			}
			functionsByRootItem[item] += functionsByPlace[0]?[item] ?? []
		}
		return functionsByRootItem
	}

	/// What binds each builder of a loop that the function `index` makes itself (`RootReads.Row.isMade`).
	private func linesMakingMembers(in index: Int) -> [String] {
		let function = reads.functions[index]
		return module.bodies[function.body].rowsInParameterOrder.compactMap { row in
			guard reads.rows[function.firstRow + Int(row)].isMade else { return nil }
			return "let \(rowNames[function.firstRow + Int(row)]) = \(maker(ofRow: function.firstRow + Int(row)))()"
		}
	}

	/// The function that makes the value of the row `row`, as the row's function calls it or hands it on: the function that
	/// makes a member of a loop around it, or its parameter.
	private func maker(ofRow row: Int) -> String {
		reads.rows[row].madeMember.map { makerNames[$0.function][$0.item] } ?? makerParameterNames[rowNames[row]] ?? ""
	}

	/// What makes the value of `answer`, which the function `function` hands to one that takes what makes it: the function
	/// declared beside it, or its own such parameter. Where an actor takes the value, Swift checks what a closure gives away as
	/// the closure is written, and converts no function that isn’t declared to give its result away. Where a child of the actor
	/// takes it, the closure hands it through the function Swift picks (`linesGivingValuesToChildrenOfActors()`).
	private func maker(of answer: TypeBody.Answer, givenTo taken: RootReads.Row, of value: Property, in function: Int) -> String {
		func calling(_ maker: String) -> String {
			if taken.isGivenToActor {
				"{ \(maker)() }"
			} else if taken.isGivenToChildOfActor {
				"{ \(giverName)(\(maker)(), to: \(spelledTakers[value] ?? "")) }"
			} else {
				maker
			}
		}
		switch answer {
		case let .item(item), let .made(item):
			return calling(makerNames[function][Int(item)])
		case let .row(row):
			let index = reads.index(ofRow: row, in: function)
			guard reads.rows[index].exists else { return "{ nil }" }
			return reads.rows[index].madeMember == nil ? maker(ofRow: index) : calling(maker(ofRow: index))
		case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
			return "{ nil }"
		}
	}

	/// Whether the root declares the function: neither the module's file scope nor another type of the module does, nor is it
	/// the closure a level's function takes.
	private func isLocal(_ function: Int) -> Bool {
		let body = module.bodies[reads.functions[function].body]
		return switch body.kind {
		case .type, .libraryCall, .level: !body.isDeclaredOncePerModule && reads.functions[function].sharedName == nil
		case .placeBuilder: false
		}
	}

	/// What stands before `func` of the function of index `index`.
	private func localPrefix(ofFunction index: Int) -> String {
		ScopeGenerator.localFunctionPrefix(isSendable: isSendable(function: index) || reads.functionsMakingSharedValues.contains(index))
	}

	/// Whether the function of index `index` is declared `@Sendable`.
	private func isSendable(function index: Int) -> Bool {
		reads.isSendable(function: index) || functionsDeclaredSendable.contains(index)
	}

	/// Declares once, `@Sendable nonisolated`, each function that builds an `actor` or what an `actor`’s initializer takes (a value
	/// or a library’s level), and each function such a one calls, where a `@Sendable` function calls the same body and both
	/// functions have the same text (`RootReads.findFunctionsForActors(in:)`).
	///
	/// A plain function that a root’s or a mock’s `@MainActor` declaration holds is on the main actor, and so is what it returns
	/// and each closure it makes. Swift 6.2 to 6.4 refuses to give that to an actor in the Swift 6 language mode: “sending 'pole'
	/// risks causing data races”. The text compiles in a `@Sendable nonisolated` function wherever the copy does, so nothing is
	/// asked about what is `Sendable` or how the root is isolated.
	///
	/// The work is the text of both copies, which the root wrote anyway while it declared both.
	mutating func declareFunctionsForActorsOnce() throws {
		var copies = reads.functionsForActors
		guard !copies.isEmpty else { return }
		var linesWritten = [Int: [String]]()
		// Written as if every one of them were declared once, so that two that differ only in which copy they call are equal.
		var once = self
		for (plain, copy) in copies {
			// The one a walk reaches first is declared first.
			let (declared, other) = (min(plain, copy.sendable), max(plain, copy.sendable))
			once.functionNames[other] = functionNames[declared]
			once.makerNames[other] = makerNames[declared]
			once.functionsDeclaredSendable.insert(plain)
			once.functionsDeclaredByAnother.insert(other)
		}
		var toDeclareTwice = [Int]()
		for (plain, copy) in copies {
			let (lines, linesOfCopy) = try (once.functionLines(plain), once.functionLines(copy.sendable))
			linesWritten[plain] = lines
			linesWritten[copy.sendable] = linesOfCopy
			if lines != linesOfCopy {
				toDeclareTwice.append(plain)
			}
		}
		var functionsRenamed = Set<Int>()
		// Neither does a function whose text calls one of those have a copy of the same text.
		while let plain = toDeclareTwice.popLast() {
			guard let copy = copies.removeValue(forKey: plain) else { continue }
			let other = max(plain, copy.sendable)
			once.functionNames[other] = functionNames[other]
			once.makerNames[other] = makerNames[other]
			once.functionsDeclaredSendable.remove(plain)
			once.functionsDeclaredByAnother.remove(other)
			functionsRenamed.formUnion([plain, copy.sendable])
			toDeclareTwice += copy.callers
		}
		// The lines of a function that calls one of those spell the name it had. A type’s function calls only what its body does,
		// unless others stand in it; a library’s spells the calls of what fills its places too, so each of those is written again.
		once.linesWritten = functionsRenamed.isEmpty ? linesWritten : linesWritten.filter { index, _ in
			let body = module.bodies[reads.functions[index].body]
			return switch body.kind {
			case .type: functionsByPlace[index] == nil && !functionsRenamed.contains(index) && !body.calls.contains { !$0.isInPlace && functionsRenamed.contains(reads.function(ofBody: $0.body)) }
			case .libraryCall, .level, .placeBuilder: false
			}
		}
		self = once
	}

	/// The functions among those reached that the module's file scope declares once for every root, sorted by name.
	func functionsDeclaredOncePerModule() throws -> [FunctionDeclaredOncePerModule] {
		try reads.functions.indices.filter { module.bodies[reads.functions[$0].body].isDeclaredOncePerModule }.map { index in
			try FunctionDeclaredOncePerModule(name: functionNames[index], code: functionLines(index).joined(separator: "\n"))
		}.sorted { $0.name < $1.name }
	}

	/// The types that the file of the root’s code imports by themselves: those that a parameter of a function names which
	/// calls a library or builds what a library’s places hold. SafeDI 2.4.6 captured the value in such a function and named no
	/// type, so its code compiled where another module that the file imports has a type of that name too, as `Notification` in
	/// Foundation. Every other function that takes a value named its type there too, and imports nothing.
	///
	/// It looks once at each row of the functions the root writes, as their first lines do, which spell it.
	func typesToImport(reading types: inout TypesOfValues) -> Set<FulfillerImports.Fulfiller> {
		var typesToImport = Set<FulfillerImports.Fulfiller>()
		for function in reads.functions where function.sharedName == nil {
			let body = module.bodies[function.body]
			switch body.kind {
			case .type: continue
			case .libraryCall, .level, .placeBuilder: break
			}
			for (row, held) in body.rows.enumerated() where reads.rows[function.firstRow + row].isParameter {
				if case let .importedByItself(type) = types.naming(ofValue: held.value) {
					typesToImport.insert(type)
				}
			}
		}
		return typesToImport
	}

	/// How the file of a root names the types of the values its functions take, each value asked about once.
	struct TypesOfValues {
		init(namedInFileOf root: Instantiable, declaredTypeNames: DeclaredTypeNames, module: TypeBodies) {
			writingModule = root.moduleName.map { ModuleIdentity(moduleName: $0, packageName: root.packageName) }
			self.declaredTypeNames = declaredTypeNames
			self.module = module
		}

		/// How a file names a value’s type.
		enum Naming {
			/// The file imports the type by itself, or the outermost type that encloses it, which a third module declares where an
			/// extension of its type holds the declaration.
			case importedByItself(FulfillerImports.Fulfiller)
			/// The type is nested in one that SafeDITool doesn’t know the declaration of, as where only a third module’s file holds
			/// it, which a run given module info files doesn’t read. No import by itself can be written, so another module’s type of
			/// the outer name makes the name ambiguous: a function captures the value where it can (`ValuesReadWhereBound`).
			case nestedInUnknownType
			/// The type is the module’s own, or no `@Instantiable` declaration makes it, or SafeDITool doesn’t know the word that
			/// declares it, as where an `@Instantiable` extension of it does, or the file’s module can’t name it, whose name then
			/// means another type.
			case unchanged
		}

		private let writingModule: ModuleIdentity?
		private let declaredTypeNames: DeclaredTypeNames
		private let module: TypeBodies
		private var modulesBeneath = DeclaredTypeNames.ModulesBeneath()
		private var namingsByValue = [Int32: Naming]()

		/// How the file names the type of the value of index `value` among the module’s.
		mutating func naming(ofValue value: Int32) -> Naming {
			if let naming = namingsByValue[value] {
				return naming
			} else {
				let naming = findNaming(of: module.values[Int(value)])
				namingsByValue[value] = naming
				return naming
			}
		}

		private mutating func findNaming(of value: TypeBody.ReadValue) -> Naming {
			guard value.level == nil,
			      let writingModule,
			      let instantiable = module.instantiables[value.property.typeDescription.unwrapped],
			      instantiable.concreteInstantiable == value.property.typeDescription.unwrapped,
			      let moduleName = instantiable.moduleName, moduleName != writingModule.moduleName,
			      AccessLevel.effective(ofTypeDeclaredBy: instantiable).satisfies(AccessLevel.required(toConstructFrom: writingModule, declaredIn: ModuleIdentity(moduleName: moduleName, packageName: instantiable.packageName), isOwnFile: false)),
			      let typeName = instantiable.concreteInstantiable.outermostTypeName
			else { return .unchanged }
			return if let declaration = declaration(ofOutermostTypeOf: instantiable, named: typeName, namedInModuleNamed: moduleName) {
				.importedByItself(FulfillerImports.Fulfiller(importingByItself: typeName, ofModuleNamed: declaration.moduleName, kind: declaration.importKind))
			} else {
				instantiable.concreteInstantiable.popNested == nil ? .unchanged : .nestedInUnknownType
			}
		}

		/// The module that declares the outermost type enclosing the type of `instantiable`, or that type where nothing encloses
		/// it, and the word that an import of it by itself is written with.
		private mutating func declaration(ofOutermostTypeOf instantiable: Instantiable, named typeName: String, namedInModuleNamed moduleName: String) -> (moduleName: String, importKind: String)? {
			if instantiable.concreteInstantiable.popNested == nil {
				instantiable.declarationType.importKind.map { (moduleName, $0) }
			} else if let enclosing = module.instantiables[.simple(name: typeName, generics: [])], enclosing.moduleName == moduleName, enclosing.concreteInstantiable == .simple(name: typeName, generics: []) {
				enclosing.declarationType.importKind.map { (moduleName, $0) }
			} else {
				declaredTypeNames.importableDeclaration(ofTypeNamed: typeName, namedInModuleNamed: moduleName, reading: &modulesBeneath)
			}
		}
	}

	/// The names of those functions, in no order.
	var namesOfFunctionsDeclaredOncePerModule: [String] {
		reads.functions.indices.filter { module.bodies[reads.functions[$0].body].isDeclaredOncePerModule }.map { functionNames[$0] }
	}

	/// One part of a function that builds a type, in the order they are written.
	private enum FunctionPart {
		/// The whole function: its first line and what it makes first, then the parts below.
		case function(Int)
		/// What binds the item at `spot` of the function `function`, or the loop it is the first member of.
		case item(function: Int, spot: Int)
		/// The construction the function returns, and its end.
		case end(function: Int)
		/// What the functions written next read as `nil`, by the name of what they capture, since nothing hands it to them there.
		case nothing(named: Set<String>)
	}

	/// The function of the body `reads.functions[index]`, unindented: what builds a type, what calls a library, or what forms a
	/// level of a library's carriers. Inside it, before the item each stands before, are the functions declared in it
	/// (`RootReads.places`), in the order a walk first reaches them.
	///
	/// Functions can stand inside one another as deep as the loops of builders of a graph do, so the walk keeps a stack of its
	/// own, and writes each line once, at its depth.
	private func functionLines(_ index: Int, in holder: Int? = nil) throws -> [String] {
		var code = self
		code.namesOfNothing = holder.flatMap { reads.valuesReadWhereBound?.namesOfNothing[$0] } ?? []
		var lines = [String]()
		var depth = 0
		func write(_ written: [String]) {
			GenerationWork.record(written.count, by: .writingFunctionLines)
			let indentation = String(repeating: ScopeGenerator.standardIndent, count: depth)
			lines += depth == 0 ? written : written.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: indentation) }
		}
		// The function in hand that an actor may run, and where its lines begin; those declared in it are written with it.
		var runByActor: (function: Int, firstLine: Int)?
		func finish(_ function: Int) {
			guard let begun = runByActor, begun.function == function else { return }
			let written = Array(lines[begun.firstLine...])
			let twice = Self.linesCheckedOffTheMainActor(written)
			GenerationWork.record(twice.count - written.count, by: .writingFunctionLines)
			lines.replaceSubrange(begun.firstLine..., with: twice)
			runByActor = nil
		}
		var toWrite = [FunctionPart.function(index)]
		while let part = toWrite.popLast() {
			switch part {
			case let .function(index):
				if runByActor == nil, reads.functionsRunByActors.contains(index), isLocal(index), !reads.isSendable(function: index) {
					runByActor = (index, lines.count)
				}
				let body = module.bodies[reads.functions[index].body]
				switch body.kind {
				case .type:
					write([code.firstLineOfTypeFunction(index)])
					depth += 1
					write(code.linesMakingMembers(in: index) + linesReadingRowsFirst(in: index))
					toWrite.append(.end(function: index))
					for (spot, item) in body.items.enumerated().reversed() where item.loop < 0 || Int(item.loop) == spot {
						toWrite.append(.item(function: index, spot: spot))
						let functions = functionsByPlace[index]?[spot] ?? []
						if !functions.isEmpty {
							toWrite.append(.nothing(named: code.namesOfNothing))
							toWrite += functions.reversed().map { .function($0) }
							toWrite.append(.nothing(named: code.namesOfNothing(in: index)))
						}
					}
				case let .level(key):
					try write(code.levelFunctionLines(index, of: key))
					finish(index)
				case .libraryCall, .placeBuilder:
					// What a level's function takes for what its places hold (`placeBuilder`) is a closure each caller writes, so no
					// function is asked for.
					try write(code.libraryCallFunctionLines(index))
					finish(index)
				}
			case let .item(function, spot):
				try write(code.itemLines(at: spot, in: function))
			case let .nothing(names):
				code.namesOfNothing = names
			case let .end(function):
				write(code.lastStatementsOfTypeFunction(function))
				depth -= 1
				write(["}"])
				finish(function)
			}
		}
		return lines
	}

	/// The function of `lines` once `nonisolated`, for the Swift 6 language mode, and once as it stands.
	///
	/// The function of a root on the main actor is on the main actor itself, and an `actor` that opens the next page runs it all the
	/// same: Swift sees no more of it than the library’s closure. A type on the main actor would be made off it, and its first
	/// check would stop the app. In a `nonisolated` function Swift reports it: “call to main actor-isolated initializer
	/// 'init(ledger:)' in a synchronous nonisolated context”. Swift 6.2 reports that in the Swift 5 mode too, in which SafeDI 2.4.6’s
	/// code compiles, so that copy leaves the word out. Both do the same when they run, and the second copy can go once SafeDI’s code
	/// no longer has to compile in the Swift 5 mode, or once Swift reports there only what it reports of code written by hand.
	private static func linesCheckedOffTheMainActor(_ lines: [String]) -> [String] {
		guard let first = lines.first else { return lines }
		let indentation = first.prefix(while: \.isWhitespace)
		// Swift takes no attribute after the word.
		let attribute = LocalFunctionInlining.attribute
		return ["#if swift(>=6)", "\(indentation)\(attribute)nonisolated \(first.dropFirst(indentation.count + attribute.count))"] + lines.dropFirst() + ["#else"] + lines + ["#endif"]
	}

	/// What the function that builds a type takes.
	private func parametersOfTypeFunction(_ index: Int) -> String {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let rows = body.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: index) }
		// A name can be a typealias of a closure in one type's module and a struct in another's, so what a type's function
		// spells is what that type takes and hands on.
		return (body.forwarded + rows + form.parameters(ofBody: function.body)).initializerFunctionParametersSource(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping)
	}

	/// The first line of the function that builds a type.
	private func firstLineOfTypeFunction(_ index: Int) -> String {
		let body = module.bodies[reads.functions[index].body]
		return Self.firstLineOfFunction(named: functionNames[index], prefix: localPrefix(ofFunction: index), taking: parametersOfTypeFunction(index), returning: body.returnedType)
	}

	/// What the function that builds a type returns, after what the form writes before it: alone in a function that makes and
	/// binds nothing.
	private func lastStatementsOfTypeFunction(_ index: Int) -> [String] {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let (linesBefore, value) = form.returning(construction(of: function.body, erasedTo: body.mockConstruction.isErasedToBuiltAs ? body.mockConstruction.builtAs : nil) { read in
			source(ofRead: body.reads[Int(read)], in: index)
		}, fromFunctionOfBody: function.body)
		let isOnlyStatement = linesBefore.isEmpty && body.items.indices.allSatisfy { isStoodInFor($0, of: body, in: index) } && !body.rows.indices.contains { reads.rows[function.firstRow + $0].isMade }
		return linesBefore + [(isOnlyStatement ? value : "return \(value)") + Self.comment(onConstructionOf: body)]
	}

	/// The function that calls a library: the call's guard line, then the library's generated initializer, handed what the
	/// call reads from above and, for each builder of the library, the carrier its level's function forms.
	private func libraryCallFunctionLines(_ index: Int) throws -> [String] {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let rows = body.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: index) }
		let parameters = (body.forwarded + rows + form.parameters(ofBody: function.body)).initializerFunctionParametersSource(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping)
		let instantiable = body.scope.instantiable
		let lazyTypeByLabel = Dictionary((body.scope.seamCall?.parameters ?? []).compactMap { parameter in parameter.memoType.map { (parameter.property.label, $0) } }, uniquingKeysWith: { first, _ in first })
		var arguments = body.arguments.map { argument in
			if case let .read(label, read) = argument, let lazyType = lazyTypeByLabel[module.values[Int(body.reads[Int(read)].value)].property.label] {
				TypeConstruction.Argument(label: label, value: lazyValue(ofRead: body.reads[Int(read)], of: lazyType, in: index))
			} else {
				Self.constructionArgument(argument, of: body) { read in
					source(ofRead: body.reads[Int(read)], in: index)
				}
			}
		}
		let argumentsBesideBuilders = arguments
		// Read only where a closure takes the call's place.
		lazy var argumentsByLabel = Dictionary(argumentsBesideBuilders.map { ($0.label, $0) }, uniquingKeysWith: { first, _ in first })
		for builder in body.builderArguments {
			// A library this one calls and leaves places of open is handed the level its own caller hands this one.
			let held = if case let .place(use) = body.items[Int(builder.spot)].kind {
				levelRead(use, in: index)
			} else {
				try memberValue(at: Int(builder.spot), in: index)
			}
			let level = form.handed(held, for: builder, ofBody: function.body)
			let valueInItsPlace = form.handedToClosureInPlaceOfCall(for: builder, ofBody: function.body) {
				fillOfOnePlace(of: builder, passing: argumentsByLabel, in: index)
			}
			arguments.insert(TypeConstruction.Argument(label: builder.label, value: level, valueInItsPlace: valueInItsPlace), at: builder.position)
		}
		let publicMockGuard = body.scope.publicMockCall.map { CallGuard(calledType: instantiable.concreteInstantiable, guardTypeName: $0.guardTypeName, comment: $0.comment) }
		let target: ConstructionTarget = if let publicMockGuard {
			.publicMockCall(instantiable.concreteInstantiable, guard: publicMockGuard)
		} else {
			.initializer(instantiable.concreteInstantiable)
		}
		let (linesBefore, value) = form.returning(TypeConstruction(target: target, arguments: arguments, erasedType: body.mockConstruction.isErasedToBuiltAs ? body.mockConstruction.builtAs : nil), fromFunctionOfBody: function.body)
		let guardLines = [body.scope.seamCall?.callGuard(for: instantiable.concreteInstantiable) ?? publicMockGuard].compactMap { $0?.spelled }
		return Self.function(named: functionNames[index], prefix: localPrefix(ofFunction: index), taking: parameters, returning: body.returnedType, writing: guardLines + linesMakingMembers(in: index) + (lineOfForwardedStruct(in: index).map { [$0] } ?? []) + linesBefore + ["return \(value)"])
	}

	/// What a call hands a library’s initializer that takes the value `read` finds as the lazy wrapper `lazyType`: the wrapper that
	/// holds the value where it is of that type, or a new one. A loop of library types so hands one wrapper on for as long as
	/// nobody reads it, where a new one in each round would hold that of the round before.
	/// Types are equal by what they are called, with or without `any`. But an app’s class `Theme` may conform to the library’s
	/// `any Theme`, and a wrapper of the one is none of the other, so both have to be spelled alike. Where this module has a type of
	/// the name that the library writes (`NamesHiddenByModule`), what this function’s own code spells is the module’s, so no wrapper
	/// that it holds is the library’s.
	private func lazyValue(ofRead read: TypeBody.Read, of lazyType: TypeDescription, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let held = source(of: read.answer, given: read.form, in: function)
		let isSendable = lazyType.propertyType == .sendableLazilyInstantiated
		// A library’s call binds nothing that its own arguments read, so each of them reads what the call’s function reads from above.
		if case let .row(row) = read.answer, held.form.isSuperset(of: [.exists, .isLazy]), !held.form.contains(.isGeneratedWrapper), held.form.contains(.isNotSendableWrapper) != isSendable,
		   !lazyType.holdsHiddenName, lazyType.lazilyInstantiatedInstanceType?.asSource == Self.instanceType(ofLazyValueSpelled: module.spellings[Int(body.rows[Int(row)].spelling)].typeDescription, mayBeNil: held.form.contains(.mayBeNil)).asSource,
		   isSendable || !body.constructsActor
		{
			return held.expression
		} else {
			return ".init \(Self.closureReading(source(ofRead: read, in: function).value))"
		}
	}

	/// The type of the value in what `type` spells, a lazy wrapper or the value itself, as the optional where it may be `nil`.
	private static func instanceType(ofLazyValueSpelled type: TypeDescription, mayBeNil: Bool) -> TypeDescription {
		let value = (type.lazilyInstantiatedInstanceType ?? type).unwrapped
		return mayBeNil ? .optional(value) : value
	}

	/// How a call spells `argument` of `body`, each read of the body handed what `source` finds. A closure that `mock()` takes for a
	/// public mock's places is wrapped where the mock is called, and handed as it is to a closure in place of the call.
	private static func constructionArgument(_ argument: TypeBody.ConstructionArgument, of body: TypeBody, reading source: (_ read: Int32) -> Source) -> TypeConstruction.Argument {
		switch argument {
		case let .read(label, read):
			let source = source(read)
			return TypeConstruction.Argument(label: label, value: body.reads[Int(read)].keepsNil && source.form.contains(.mayBeNil) && !source.isCapturedValue ? keepingNil(source.value) : source.value)
		case let .levelWithoutScope(label, read):
			return TypeConstruction.Argument(label: label, value: ".init(\(ReservedName.noScopeArgumentLabel): \(source(read).value))", valueInItsPlace: source(read).value)
		case let .bound(label, value):
			return TypeConstruction.Argument(label: label, value: value)
		}
	}

	/// What hands `value`, a `Db?`, to a `Db??` so that its `nil` stays `nil`: Swift makes `.some(nil)` of it on its own.
	static func keepingNil(_ value: String) -> String {
		"\(value).map { $0 }"
	}

	/// The call that builds what the one place of `builder` holds, a builder of the library call `function` makes, from the
	/// `arguments` the call passes the library: what a closure that takes the call's place is handed calls it.
	private func fillOfOnePlace(of builder: TypeBody.BuilderArgument, passing arguments: [String: TypeConstruction.Argument], in function: Int) -> (value: String, forwardsValue: Bool)? {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(level, levelCall, _) = body.items[Int(builder.spot)].kind,
		      let item = module.bodies[Int(level)].items.first, case let .built(built, call, isErased) = item.kind
		else { return nil }
		let levelBody = module.bodies[Int(level)]
		let callOfLevel = body.calls[Int(levelCall)]
		let callOfFill = levelBody.calls[Int(call)]
		let filling = module.bodies[Int(built)]
		func source(ofRow row: Int32) -> Source {
			switch callOfFill.answers[Int(row)] {
			case let .field(member, field):
				let label = levelBody.members[Int(member)].fields[Int(field)].label.spelledAsArgumentLabel
				return arguments[label].map { Source(expression: $0.value, form: callOfFill.forms[Int(row)]) } ?? Source()
			case let .row(row):
				return self.source(of: callOfLevel.answers[Int(row)], given: callOfLevel.forms[Int(row)], in: function)
			case let .level(use):
				// The closure reads the mock's own builder from the level that the call of this level hands on.
				let use = levelBody.levelUses[Int(use)]
				return use.rowReadThroughMembersWithoutValues.map { row in
					let handed = self.source(of: callOfLevel.answers[Int(row)], given: callOfLevel.forms[Int(row)], in: function).expression + (use.callsClosure ? "()" : "")
					let level = Self.source(readingAlong: use.way, from: handed, writtenIn: body.library)
					// The place itself takes the builder that an instantiator holds, so the last member isn't called.
					return Source(expression: use.member.map { Self.source(reading: $0, of: level, writtenIn: body.library) } ?? level, form: callOfFill.forms[Int(row)])
				} ?? Source()
			case .item, .made, .forwarded, .handed, .nothing, .notBoundYet:
				return Source()
			}
		}
		let isForwarded = !filling.forwarded.isEmpty
		let erasedType = item.property.typeDescription.unwrapped.asInstantiatedType
		let place = TypeCodeCall(caller: Int(level), call: call)
		let value: String
		if callOfFill.isInPlace {
			value = form.spelled(construction(of: Int(built), erasedTo: isErased ? erasedType : nil) { read in
				guard case let .row(row) = filling.reads[Int(read)].answer else { return Source() }
				return source(ofRow: row)
			}, ofBody: Int(built), inPlaceAt: place)
		} else {
			let called = reads.function(ofBody: built)
			let handed = filling.rowsInParameterOrder.compactMap { row in argument(ofRow: Int(row), calling: called, from: source(ofRow: row))?.spelled }
			value = Expression.call(function: functionNames[called], arguments: (CallArgument.spreadForwardedArguments(of: filling.forwarded) + handed + form.arguments(of: place).map(\.spelled)).joined(separator: ", ")).erased(to: erasedType, where: isErased).spelled
		}
		return (value, isForwarded)
	}

	/// The function that forms a level of a library's carriers, of the level `key`: the carrier of the level's enum,
	/// handed a member for each case, in the enum's order.
	private func levelFunctionLines(_ index: Int, of key: SeamSignature.ScopeEnum.Key) throws -> [String] {
		let function = reads.functions[index]
		let body = module.bodies[function.body]
		let rows = body.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: index) }
		let rowParameters = (rows + form.parameters(ofBody: function.body)).initializerFunctionParametersSource(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping)
		let parameters = [rowParameters, placeBuilderParameter(of: body)].filter { !$0.isEmpty }.joined(separator: ", ")
		let calledBuilders = body.scope.calledBuilders
		let carrier = calledBuilders?.enumsByKey[key]
		let carrierType = body.carrierType ?? ReservedName.levelType(ofEnum: carrier?.type ?? key.seamType, built: key.holeType.builtType)
		var members = [String]()
		for (spot, enumCase) in (carrier?.cases ?? []).enumerated() where spot < body.items.count {
			let value: String
			// A place held in an instantiator takes the builder the instantiator keeps: where the fill is a level of a library the
			// called one calls, that builder hands the level, whatever the library forwards. A carrier's member forms the level
			// from the values it is handed before it hands the builder; a builder struct's forms it when the builder is called.
			// Where the level is made of one that this function is handed, its member returns a builder of that one too, which
			// the closure calls with what the library forwards.
			if enumCase.isHeldInInstantiator, case let .built(built, call, _) = body.items[spot].kind, module.bodies[Int(built)].formsLevel {
				let opensHandedLevel = spotsHandingValuesOn[index].contains(Int32(spot))
				// Swift infers no type for a capture, so the level formed first has to have one: it comes from the closure that this
				// function takes, or, in a library's own tree, from a function that says what it builds, since a fill beneath leads to
				// an open place there (`TypeBodies.levelsHeld(by:of:places:isInLibrarysOwnTree:)`).
				let formsLevelFirst = !opensHandedLevel && ReservedName.seamCarrier(ofEnum: carrier?.type ?? key.seamType) != nil && !memberParameterNames(at: spot, in: index).isEmpty
				value = formsLevelFirst
					? "{ [level = \(levelCall(call, at: spot, in: index))] _ in level }"
					: "{ \(Self.closureParameters(opensHandedLevel && enumCase.isHandedValueByInstantiator ? [] : ["_"], capturing: capturedFields(at: spot, in: index)))\(levelCall(call, at: spot, isInsideClosure: true, in: index)) }"
			} else {
				value = try memberValue(at: spot, in: index)
			}
			// Only a carrier holds a child level as a `let`; a builder struct's member is a closure handed the case's values.
			let isLet = ReservedName.seamCarrier(ofEnum: carrier?.type ?? key.seamType) != nil && enumCase.isLetChildOfCarrier(inSendableEnum: key.isSendable)
			let givesLevel = Self.givesLevelToActor(at: spot, of: body, in: module)
			let member: String = if isLet, case let .built(built, _, _) = body.items[spot].kind, module.bodies[Int(built)].formsLevel {
				value
			} else {
				"{ \(Self.closureParameters(memberParameterNames(at: spot, in: index)))\(givesLevel ? "\(sharerName) { \(value) }" : value) }"
			}
			members.append("\(enumCase.name.spelledAsArgumentLabel): \(member)")
		}
		let givesLevelItself = body.isDeclaredOncePerModule && body.items.indices.contains { Self.givesLevelToActor(at: $0, of: body, in: module) }
		let level = ".init(\(members.joined(separator: ", ")))"
		return Self.function(
			named: body.isGenericOverBuiltType ? "\(functionNames[index])<\(ReservedName.levelBuiltTypeName)>" : functionNames[index],
			prefix: body.isDeclaredOncePerModule ? "nonisolated " : ScopeGenerator.localFunctionPrefix(isSendable: isSendable(function: index)),
			taking: parameters,
			returning: carrierType,
			writing: (body.scope.seamCall.map { Self.commentsOnPlacesLeftNil(by: $0, in: carrier) } ?? []) + commentsOnObjectsShared(by: index) + (givesLevelItself ? [lineGivingLevelsToActors, "return \(level)"] : [level]),
		)
	}

	/// Whether the member at `spot` of a level's function returns the level of an `actor` from a closure.
	private static func givesLevelToActor(at spot: Int, of body: TypeBody, in module: TypeBodies) -> Bool {
		guard case let .level(key) = body.kind, case let .built(built, _, _) = body.items[spot].kind, module.bodies[Int(built)].formsLevel, let carrier = body.scope.seamCall?.calledBuilders.enumsByKey[key], spot < carrier.cases.count, carrier.cases[spot].isLevelSentToActor else { return false }
		return ReservedName.seamCarrier(ofEnum: carrier.type) == nil || !carrier.cases[spot].isLetChildOfCarrier(inSendableEnum: key.isSendable)
	}

	/// Names each object that `function`, a level's, gives to an actor and that reads a value of the code around it, and
	/// says what Swift asks of that value: its error on the line after names the value and not the actor.
	/// A value of its own comes first, since that asks nothing of the value’s type, but Swift may then name a value that the type
	/// itself receives, and a type that the app only forwards can’t be instantiated. A plain lazy wrapper isn’t `Sendable`,
	/// whatever it holds.
	private func commentsOnObjectsShared(by function: Int) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard body.isBeneathActor, case let .level(key) = body.kind else { return [] }
		let actor = body.isLevelOfActor ? "The actor `\((key.describedType ?? key.seamType).asSource)`" : "An actor"
		var seen = Set<String>()
		return body.items.indices.compactMap { spot in
			guard case let .built(built, index, _) = body.items[spot].kind else { return nil }
			let rowsShared = Self.rowsShared(at: spot, of: function, in: module, reads)
			let object = module.bodies[Int(built)].scope.instantiable.concreteInstantiable.asSource
			guard !rowsShared.isEmpty, seen.insert(object).inserted else { return nil }
			let call = body.calls[Int(index)]
			// A plain wrapper that a type declares: no declaration can change one that a library's initializer makes, and none has
			// to where the wrapper carries what creates the value for every thread.
			let keepsDeclaredWrapper = rowsShared.contains { row in
				let source = source(of: call.answers[row], given: call.forms[row], in: function)
				return source.sharedLazyValue == nil && (reads.isPlainWrapper(module.bodies[Int(built)].rows[row])
					|| source.form.isSuperset(of: [.isLazy, .isDeclaredLazy, .isNotSendableWrapper])
					&& reads.mayActorKeepWrapper(handedBy: call, atRow: row, forItemAt: spot, of: function))
			}
			return "// \(actor) keeps this `\(object)`. If Swift reports that a value read here risks causing data races, have `\(object)` instantiate its own, or make the value’s type `Sendable`\(keepsDeclaredWrapper ? " and declare a lazy value as a `SendableLazilyInstantiated`" : "")."
		}
	}

	/// Names each place of `scopeEnum` that `call` hands `nil` though a type of the module fulfills it, and says why
	/// (`SeamCall.reasonsLeftNil`).
	private static func commentsOnPlacesLeftNil(by call: SeamCall, in scopeEnum: SeamSignature.ScopeEnum?) -> [String] {
		guard !call.reasonsLeftNil.isEmpty else { return [] }
		return (scopeEnum?.cases ?? []).compactMap { enumCase in
			enumCase.placeSites.lazy.compactMap { site in
				call.calledBuilders.holeBySite[site].flatMap { hole in
					call.reasonsLeftNil[hole.fillCaseKey].map { "// `\(hole.property.label)` of `\(hole.ownerType.asSource)` is `nil`: \($0)" }
				}
			}.first
		}
	}

	/// The parameter through which the function of a level takes what its places hold, where its caller builds that: empty for
	/// any other level.
	private func placeBuilderParameter(of body: TypeBody) -> String {
		guard body.placeBuilder >= 0 else { return "" }
		let placeBuilder = module.bodies[Int(body.placeBuilder)]
		let function = reads.function(ofBody: body.placeBuilder)
		let handed = placeBuilder.rowsInParameterOrder.compactMap { parameter(ofRow: Int($0), in: function) }
			.map { $0.typeDescription.asFunctionParameter(amongTypesDeclaredEscaping: body.scope.typesDeclaredEscaping).asSource }
		return "\(ReservedName.levelPlaceBuilderParameterName): @escaping \(placeBuilder.isSendable ? "@Sendable " : "")(\(handed.joined(separator: ", "))) -> \(ReservedName.levelBuiltTypeName)"
	}

	/// What the member at `spot` of a level's function holds: the carrier of the level the case holds, the fill of its place,
	/// or `nil` for a place nothing fills.
	private func memberValue(at spot: Int, in function: Int) throws -> String {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(built, call, isErased) = body.items[spot].kind else { return "nil" }
		switch module.bodies[Int(built)].kind {
		case .level, .placeBuilder:
			return levelCall(call, at: spot, in: function)
		case .type, .libraryCall:
			let property = body.items[spot].property
			let isShared = body.isBeneathActor
			guard !property.propertyType.isConstant, !body.calls[Int(call)].isInPlace else {
				let made = shared(constructed(built, by: call, in: function), erasedTo: isErased ? property.typeDescription.unwrapped : nil, withActor: isShared, at: spot, in: function)
				return form.built(made, atPlace: spot, ofBody: reads.functions[function].body, wrappedIn: nil) ?? made
			}
			let called = reads.function(ofBody: built)
			let place = TypeCodeCall(caller: reads.functions[function].body, call: call)
			if property.propertyType.isAnyInstantiator {
				// A place held in an instantiator takes the builder the instantiator calls, handed what the place forwards.
				let forwarded = CallArgument.spreadForwardedArguments(of: module.bodies[Int(built)].forwarded)
				let arguments = forwarded + arguments(of: body.calls[Int(call)], at: place, calling: called, isInsideClosure: true, in: function).map(\.spelled)
				let call = Expression.call(function: functionNames[called], arguments: arguments.joined(separator: ", "))
				// An erased place's instantiator builds the place's own type around the fill.
				let built = shared(call, erasedTo: isErased ? property.typeDescription.unwrapped.asInstantiatedType : nil, withActor: isShared, at: spot, in: function)
				return "{ \(Self.closureParameters(forwarded.isEmpty ? ["_"] : [], capturing: capturedFields(at: spot, in: function)))\(built) }"
			} else {
				// A lazy place takes the instance: the library wraps it itself.
				let instanceType = property.asLazilyInstantiatedInstanceProperty?.typeDescription ?? property.typeDescription
				return shared(constructed(built, by: call, in: function), erasedTo: isErased ? instanceType.unwrapped : nil, withActor: isShared, at: spot, in: function)
			}
		}
	}

	/// The rows of what the item at `spot` of `function` is built by that hold a value of the code around it, which may keep the
	/// value too: one that the code binds, or takes itself, unless only the actor has it
	/// (`RootReads.mayBeKeptOutsideActor(row:of:)`). A builder that isn’t `Sendable` is asked where it is made
	/// (`RootReads.buildersSharedWithActors`).
	private static func rowsShared(at spot: Int, of function: Int, in module: TypeBodies, _ reads: RootReads) -> [Int] {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(built, call, _) = body.items[spot].kind else { return [] }
		switch module.bodies[Int(built)].kind {
		case .level, .placeBuilder:
			// The level's own function checks what goes into its places.
			return []
		case .type, .libraryCall:
			break
		}
		return zip(body.calls[Int(call)].answers, module.bodies[Int(built)].rows).enumerated().compactMap { index, row -> Int? in
			switch row.0 {
			case .item, .made, .forwarded, .handed: reads.isPlainBuilder(row.1) ? nil : index
			case let .row(taken): reads.isPlainBuilder(row.1) || !reads.mayBeKeptOutsideActor(row: taken, of: function) ? nil : index
			case .field, .level, .nothing, .notBoundYet: nil
			}
		}
	}

	/// Whether what the item at `spot` of `function` is built by reads the instance of a lazy value whose wrapper the function
	/// takes a closure for (`RootReads.Row.isWrapperReturnedByClosure`), and an actor can’t keep the wrapper.
	private static func readsInstanceThroughClosure(at spot: Int, of function: Int, in module: TypeBodies, _ reads: RootReads) -> Bool {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(_, index, _) = body.items[spot].kind else { return false }
		let call = body.calls[Int(index)]
		return rowsShared(at: spot, of: function, in: module, reads).contains { row in
			guard case let .row(taken) = call.answers[row] else { return false }
			return reads.rows[reads.index(ofRow: taken, in: function)].isWrapperReturnedByClosure && !reads.mayActorKeepWrapper(handedBy: call, atRow: row, forItemAt: spot, of: function)
		}
	}

	/// What a closure returns to give away the object that `object` makes for the item at `spot`, in the eraser `eraser` where
	/// there is one: that alone where `withActor` is `false` or the object reads nothing of the code around it, and else
	/// after a statement in which Swift checks that what it reads may be shared (`linesSharingObjectsWithActors()`). The
	/// constant keeps the object’s own type, which says whether it is `Sendable`.
	private func shared(_ object: Expression, erasedTo eraser: TypeDescription?, withActor: Bool, at spot: Int, in function: Int) -> String {
		func erased(_ object: Expression) -> String {
			eraser.map { object.erased(to: $0, where: true).spelled } ?? object.spelled
		}
		let body = module.bodies[reads.functions[function].body]
		guard withActor, case let .built(_, index, _) = body.items[spot].kind else { return erased(object) }
		let call = body.calls[Int(index)]
		var seen = Set<String>()
		// Swift checks what the object takes: the wrapper of a lazy value where the actor may keep that, and else the instance.
		let read = Self.rowsShared(at: spot, of: function, in: module, reads).compactMap { row in
			let source = source(of: call.answers[row], given: call.forms[row], in: function).readingSharedLazyValue
			let keepsWrapper = reads.mayActorKeepWrapper(handedBy: call, atRow: row, forItemAt: spot, of: function)
			let read = if let closure = source.closureReturningWrapper {
				keepsWrapper ? closure : "\(sharerName)(readingInstanceOf: \(closure))"
			} else {
				keepsWrapper ? source.expression : source.value
			}
			return source.exists && seen.insert(read).inserted ? read : nil
		}
		guard !read.isEmpty else { return erased(object) }
		let pieces = object.spelled.namesAndWhatIsBetween
		let names = Set(pieces.lazy.filter(\.isName).map(\.text) + read)
		let constant = InventedName(.level, of: "object").free { names.contains($0) }
		// The closure inside would take what the one around it is called with for its own.
		let readsParameter = names.contains(Self.closureParameter)
		let parameter = InventedName(.level, of: "forwarded").free { names.contains($0) }
		return [
			readsParameter ? "let \(parameter) = \(Self.closureParameter); " : "",
			"let \(constant) = \(sharerName)(reading: { \(read.count == 1 ? read[0] : "(\(read.joined(separator: ", ")))") }) { \(Self.replacingClosureParameter(in: pieces, with: parameter)) }; ",
			"return \(erased(.spelledConstruction(constant)))",
		].joined()
	}

	/// The call `first` of the level function the item at `spot` is built by, and in the closure it takes for what the level's places
	/// hold, where it takes one, the member's next call.
	/// - Parameter isInsideClosure: Whether the call stands in a closure of the member's, which captures the fields the
	///   call reads (`capturedFields(at:in:)`).
	private func levelCall(_ first: Int32, at spot: Int, isInsideClosure: Bool = false, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		var spelled = ""
		// A member's calls stand together, the last the innermost.
		for index in body.calls[Int(first)...].prefix(while: { $0.spot == Int32(spot) }).indices.reversed() {
			let call = body.calls[index]
			let called = reads.function(ofBody: call.body)
			let arguments = arguments(of: call, at: TypeCodeCall(caller: reads.functions[function].body, call: Int32(index)), calling: called, isInsideClosure: isInsideClosure || !call.within.isEmpty, in: function)
			switch module.bodies[Int(call.body)].kind {
			case .placeBuilder:
				// A closure's arguments have no labels.
				spelled = Expression.call(function: functionNames[called], arguments: arguments.map(\.value).joined(separator: ", ")).spelled
			case .type, .libraryCall, .level:
				var closure = [String]()
				if module.bodies[Int(call.body)].placeBuilder >= 0 {
					let taken = closureParameterNames(ofCallAt: Int32(index), in: function)
					// A closure that would only call the one this function takes itself, with the same values in the same order, isn't written:
					// a loop of types that comes back here would keep one more with each turn, for as long as the app goes round it.
					let handed = if spelled == Expression.call(function: ReservedName.levelPlaceBuilderParameterName, arguments: taken.joined(separator: ", ")).spelled {
						ReservedName.levelPlaceBuilderParameterName
					} else {
						"{ \(Self.closureParameters(taken, capturing: isInsideClosure || !call.within.isEmpty ? [] : capturedFields(at: spot, onlyWithinCalls: true, in: function)))\(spelled) }"
					}
					closure = ["\(ReservedName.levelPlaceBuilderParameterName): \(handed)"]
				}
				spelled = Expression.call(function: functionNames[called], arguments: (arguments.map(\.spelled) + closure).joined(separator: ", ")).spelled
			}
		}
		return spelled
	}

	/// What a closure inside the member at `spot` of a level's function captures of the struct the member takes its values in:
	/// each field that the member's calls read there, under a name of its own, never the struct, which would keep every other
	/// value of the level alive as long as what the closure builds.
	/// - Parameter onlyWithinCalls: Whether the closure is one that the member's first call hands on, so that call's own
	///   arguments stand outside it.
	private func capturedFields(at spot: Int, onlyWithinCalls: Bool = false, in function: Int) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(_, first, _) = body.items[spot].kind else { return [] }
		var seen = Set<String>()
		var captures = [String]()
		for call in body.calls[Int(first)...].prefix(while: { $0.spot == Int32(spot) }) where !onlyWithinCalls || !call.within.isEmpty {
			let called = reads.function(ofBody: call.body)
			for row in module.bodies[Int(call.body)].rowsInParameterOrder {
				let taken = reads.rows[reads.index(ofRow: row, in: called)]
				guard taken.isParameter else { continue }
				let source = source(of: reads.answer(toRow: Int(row), handedBy: call, of: function), given: call.forms[Int(row)], in: function).handed(to: taken)
				if let name = source.nameInsideClosure, seen.insert(name).inserted {
					captures.append("\(name) = \(source.expression)")
				}
			}
		}
		return captures
	}

	/// The names the closure handed at the call of index `call` takes its values under, in the order the level's function
	/// hands them.
	private func closureParameterNames(ofCallAt call: Int32, in function: Int) -> [String] {
		let level = module.bodies[Int(module.bodies[reads.functions[function].body].calls[Int(call)].body)]
		let placeBuilder = reads.function(ofBody: level.placeBuilder)
		let names = handedNames[HandingCall(function: function, call: call)] ?? []
		return module.bodies[Int(level.placeBuilder)].rowsInParameterOrder.filter { reads.rows[reads.index(ofRow: $0, in: placeBuilder)].exists }.map { names[Int($0)] }
	}

	/// The names the closure of the member at `spot` of a level's function takes the values its case is handed under: a
	/// carrier's struct and the values after it, or each value positionally (`SeamCarrierValues.Use`).
	private func memberParameterNames(at spot: Int, in function: Int) -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard case let .level(key) = body.kind, let calledBuilders = body.scope.calledBuilders, let carrier = calledBuilders.enumsByKey[key], spot < carrier.cases.count else { return [] }
		let fields = carrier.cases[spot].values?.fields ?? []
		let handsValuesOn = spotsHandingValuesOn[function].contains(Int32(spot))
		// A member of a builder struct whose case names a struct of values takes it, also with no field; a carrier's member
		// takes its values one by one.
		if Self.takesPayloadStruct(carrier.cases[spot], of: carrier) {
			return [fields.isEmpty && !handsValuesOn ? "_" : valuesNames[function]]
		} else if fields.isEmpty {
			return []
		} else if let use = calledBuilders.carrierUse(ofEnum: carrier, fields: fields) {
			return use.parameterNames(of: fields, inPayloadNamed: valuesNames[function])
		} else {
			return fields.map { SeamHoles.argumentName(of: $0, inPayloadNamed: valuesNames[function]) }
		}
	}

	/// What reads the field `field` of the member `member` of a level's function from the values its closure takes: the
	/// wrapper a library hands for a value it defers where `readsWrapper`, else its instance. Where that reads a struct of
	/// values, also the name a closure captures what is read under: each read of the struct has a name of its own, which
	/// tells apart a field of a run before the struct's own and a deferred value's instance, whatever the labels.
	private func fieldRead(_ field: Int32, ofMember member: Int32, readsWrapper: Bool, in function: Int) -> (expression: String, nameInsideClosure: String?) {
		let body = module.bodies[reads.functions[function].body]
		guard case let .level(key) = body.kind, let calledBuilders = body.scope.calledBuilders, let carrier = calledBuilders.enumsByKey[key], Int(member) < carrier.cases.count, let fields = carrier.cases[Int(member)].values?.fields, Int(field) < fields.count else { return ("\(valuesNames[function])_\(body.members[Int(member)].fields[Int(field)].label)", nil) }
		if Self.takesPayloadStruct(carrier.cases[Int(member)], of: carrier) {
			// A struct of values holds each field as the case spells it, and a deferred value's wrapper beside it.
			let member = readsWrapper && fields[Int(field)].wrapperTypeHanded != nil ? fields[Int(field)].memoName : fields[Int(field)].property.label.spelledAsMemberReference
			return ("\(valuesNames[function]).\(member)", "\(valuesNames[function])_\(member)".spelledAsJoinedIdentifier)
		} else if let use = calledBuilders.carrierUse(ofEnum: carrier, fields: fields) {
			let nameInsideClosure = use.hops(toFieldAt: Int(field)).map { hops in
				"\(valuesNames[function])\(hops > 0 ? String(hops) : "")\(fields[Int(field)].wrapperTypeHanded != nil && !readsWrapper ? "Instance" : "")_\(fields[Int(field)].property.label.spelledAsMemberReference)".spelledAsJoinedIdentifier
			}
			return (use.read(ofFieldAt: Int(field), of: fields, inPayloadNamed: valuesNames[function], bindingMemo: readsWrapper), nameInsideClosure)
		} else {
			return (SeamHoles.argumentRead(of: fields[Int(field)], inPayloadNamed: valuesNames[function], bindingMemo: readsWrapper), nil)
		}
	}

	/// Whether the field `field` of the member `member` of a level's function is a value the library defers, which its
	/// closure is handed in a wrapper: `true` for a `SendableLazilyInstantiated`, `false` for a plain one, `nil` for a value
	/// handed as it is.
	private func handedWrapper(ofField field: Int32, ofMember member: Int32, in function: Int) -> Bool? {
		let body = module.bodies[reads.functions[function].body]
		guard case let .level(key) = body.kind, let carrier = body.scope.calledBuilders?.enumsByKey[key], Int(member) < carrier.cases.count, let fields = carrier.cases[Int(member)].values?.fields, Int(field) < fields.count else {
			return nil
		}
		return switch fields[Int(field)].deferral {
		case .none: nil
		case let .deferred(isSendable): isSendable
		case .handedLazily: true
		}
	}

	/// Whether the member of `enumCase` takes the case's values as one struct: a builder struct's member whose case names a
	/// struct of values, in an enum that takes no values positionally. A carrier's member takes its values one by one.
	private static func takesPayloadStruct(_ enumCase: SeamSignature.ScopeEnum.Case, of scopeEnum: SeamSignature.ScopeEnum) -> Bool {
		enumCase.memberValuesTypeName != nil && !scopeEnum.takesValuesPositionally && ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil
	}

	/// What opens a closure that takes `names` and captures `captures`: nothing where it does neither.
	private static func closureParameters(_ names: [String], capturing captures: [String] = []) -> String {
		let opening = (captures.isEmpty ? [] : ["[\(captures.joined(separator: ", "))]"]) + (names.isEmpty ? [] : [names.joined(separator: ", ")])
		return opening.isEmpty ? "" : "\(opening.joined(separator: " ")) in "
	}

	/// What ends the line that constructs the type of `body`: why a type whose own initializer SafeDI generates is built
	/// inline, where it is.
	private static func comment(onConstructionOf body: TypeBody) -> String {
		body.scope.builtInlineSeamComment.map { " \($0)" } ?? ""
	}

	private static func function(named name: String, taking parameters: String, isSendable: Bool, returning type: TypeDescription, writing lines: [String]) -> [String] {
		function(named: name, prefix: ScopeGenerator.localFunctionPrefix(isSendable: isSendable), taking: parameters, returning: type, writing: lines)
	}

	private static func function(named name: String, prefix: String, taking parameters: String, returning type: TypeDescription, writing lines: [String]) -> [String] {
		[firstLineOfFunction(named: name, prefix: prefix, taking: parameters, returning: type)]
			+ lines.map { GeneratedCodeText.indentingNonEmptyLines(of: $0, by: ScopeGenerator.standardIndent) }
			+ ["}"]
	}

	private static func firstLineOfFunction(named name: String, prefix: String, taking parameters: String, returning type: TypeDescription) -> String {
		"\(prefix)func \(name)(\(parameters)) -> \(type.asSource) {"
	}

	/// Whether the function reads the root's value in place of the item at `spot` (`RootReads.Row.itemStoodInFor`), which would
	/// bind the same value again under the same name.
	private func isStoodInFor(_ spot: Int, of body: TypeBody, in function: Int) -> Bool {
		guard case let .alias(_, read, _, _) = body.items[spot].kind, case let .row(row) = body.reads[Int(read)].answer else { return false }
		return reads.rows[reads.index(ofRow: row, in: function)].itemStoodInFor == Int32(spot)
	}

	/// What binds the item at `spot`, or the loop of builders it is the first member of: a function that makes each member,
	/// which any of them calls to have a mate made again, then the bindings.
	private func itemLines(at spot: Int, in function: Int) throws -> [String] {
		let body = module.bodies[reads.functions[function].body]
		guard !isStoodInFor(spot, of: body, in: function), sourceOfKeptValue(at: spot, in: function) == nil else { return [] }
		guard body.items[spot].loop >= 0 else { return linesOfForm(before: spot, in: function) + linesOfLevels(before: spot, in: function) + [binding(at: spot, in: function)] }
		var members = [Int]()
		var member = spot
		while member >= 0 {
			GenerationWork.record(1, by: .writingLoopsOfRoot)
			members.append(member)
			member = Int(body.items[member].nextInLoop)
		}
		var lines = members.flatMap { linesOfForm(before: $0, in: function) }
		lines += members.flatMap { linesOfLevels(before: $0, in: function) }
		return lines + members.flatMap { member in
			Self.function(named: makerNames[function][member], taking: "", isSendable: body.isMadeInSendableFunction(member), returning: body.items[member].boundProperty.typeDescription, writing: [value(at: member, in: function)])
		} + members.filter { function > 0 || areRootItemsReadByName[$0] }.map { member in
			"let \(body.name(of: body.items[member].property)) = \(makerNames[function][member])()"
		}
	}

	/// What the form writes before the item at `spot`.
	private func linesOfForm(before spot: Int, in function: Int) -> [String] {
		let caller = reads.functions[function].body
		return switch module.bodies[caller].items[spot].kind {
		case let .built(_, call, _): form.lines(before: TypeCodeCall(caller: caller, call: call))
		case .alias, .evaluated, .keptByLoop, .place, .unavailable: []
		}
	}

	/// What binds the item at `spot`. A lazy value that a `Sendable` builder reads too is created by a constant of its own,
	/// which what reads the value there captures, and the item's own wrapper takes the value from it.
	private func binding(at spot: Int, in function: Int) -> String {
		guard let name = namesOfSharedLazyValues[RootReads.LoopMember(function: function, item: spot)] else {
			return isCarriedByLevel(at: spot, in: function) ? bindingOfCarried(at: spot, in: function) : bindingOfOwn(at: spot, in: function)
		}
		let body = module.bodies[reads.functions[function].body]
		let item = body.items[spot]
		let type = Self.sharedLazyValueType(of: item.property.typeDescription)
		let property = Property(label: body.name(of: item.property), typeDescription: item.boundProperty.typeDescription)
		let wrapper = property.typeDescription.unwrapped.spelledForConstruction
		return """
		let \(name) = \(value(at: spot, in: function, wrappedIn: type))
		\(BindingDeclaration(property: property, rule: .lazilyInstantiated).spelled) = \(isCarriedByLevel(at: spot, in: function) ? "\(wrapper)(\(Dependency.sharedLazyValueLabel): \(name))" : "\(wrapper) { \(name).\(Dependency.lazilyInstantiatedInstancePropertyName) }")
		"""
	}

	/// Whether the function hands the lazy value at `spot` to a level whose values say that the wrapper carries what creates it
	/// for every thread (`SeamSignature.ScopeEnum.Case.labelsOfSharedLazyValues`).
	private func isCarriedByLevel(at spot: Int, in function: Int) -> Bool {
		let body = module.bodies[reads.functions[function].body]
		guard body.items[spot].property.propertyType == .lazilyInstantiated else { return false }
		return body.levelUses.contains { use in
			guard let (scopeEnum, position) = use.member, !scopeEnum.cases[position].labelsOfSharedLazyValues.isEmpty else { return false }
			return zip(scopeEnum.cases[position].values?.fields ?? [], use.fields).contains { field, read in
				scopeEnum.cases[position].labelsOfSharedLazyValues.contains(field.property.label) && body.reads[Int(read)].answer == .item(Int32(spot))
			}
		}
	}

	/// What binds the lazy value at `spot` in a wrapper that carries what creates it for every thread.
	private func bindingOfCarried(at spot: Int, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let item = body.items[spot]
		guard case let .built(built, _, _) = item.kind else { return bindingOfOwn(at: spot, in: function) }
		let valueType = module.bodies[Int(built)].scope.instantiable.concreteInstantiable.asSource
		let property = Property(label: body.name(of: item.property), typeDescription: item.boundProperty.typeDescription)
		let declaration = BindingDeclaration(property: property, rule: .lazilyInstantiated).spelled
		let wrapper = property.typeDescription.unwrapped.spelledForConstruction
		return "\(declaration) = \(wrapper)(\(Dependency.sharedLazyValueLabel): \(Dependency.sharedLazyValueType) { \(valueType)() })"
	}

	/// The type that creates the value of the lazy wrapper `wrapper` for its readers in `Sendable` builders too.
	private static func sharedLazyValueType(of wrapper: TypeDescription) -> TypeDescription {
		.simple(name: Dependency.sharedLazyValueType, generics: [wrapper.unwrapped.lazilyInstantiatedInstanceType ?? wrapper])
	}

	private func bindingOfOwn(at spot: Int, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let item = body.items[spot]
		let property = Property(label: body.name(of: item.property), typeDescription: item.boundProperty.typeDescription)
		if let built = form.built(valueBuiltHere(at: spot, in: function), atPlace: spot, ofBody: reads.functions[function].body, wrappedIn: nil) {
			return "let \(property.asSource) = \(built)"
		} else {
			switch item.kind {
			case .unavailable:
				return "let \(property.asSource) = nil"
			case .place:
				let isSpelledByConstruction = !property.propertyType.isConstant && property.typeDescription.asSource == property.typeDescription.unwrapped.spelledForConstruction
				return "let \(isSpelledByConstruction ? property.label : property.asSource) = \(value(at: spot, in: function))"
			case let .alias(fulfilling, read, isErased, reference):
				let answer = body.reads[Int(read)].answer
				let source = source(ofRead: body.reads[Int(read)], in: function)
				let code = source.exists
					? ScopeGenerator.aliasDeclaration(of: property, fulfilledBy: source.value, ofType: module.type(fulfilling.typeDescription, asSpelledByWhatAnswers: answer, in: body), erasedToConcreteExistential: isErased, fulfillingValueMayBeOptional: source.form.contains(.mayBeNil))
					: "let \(property.asSource) = nil"
				return ScopeGenerator.referencingDeclaration(of: code, by: reference)
			case .keptByLoop:
				return "let \(property.asSource) = \(value(at: spot, in: function))"
			case .evaluated:
				return "let \(property.label) = \(value(at: spot, in: function))"
			case let .built(built, call, isErased):
				let instantiable = module.bodies[Int(built)].scope.instantiable
				let isExtension = instantiable.declarationType == .extensionType
				let rule: BindingDeclaration.AnnotationRule = if property.propertyType.isConstant {
					.constant(isErased: isErased, constructedTypeIsPropertyType: property.typeDescription == instantiable.concreteInstantiable, hasBuilderFunction: !body.calls[Int(call)].isInPlace, isExtension: isExtension)
				} else if property.propertyType.isAnyInstantiator {
					.instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == property.typeDescription.unwrapped.spelledForConstruction)
				} else {
					.lazilyInstantiated
				}
				let comment = body.calls[Int(call)].isInPlace ? Self.comment(onConstructionOf: module.bodies[Int(built)]) : ""
				return "\(BindingDeclaration(property: property, rule: rule).spelled) = \(value(at: spot, in: function))\(comment)"
			}
		}
	}

	// MARK: Values

	/// The value of the item at `spot`, in `wrapper` where it isn’t in the wrapper that the item’s property declares.
	private func value(at spot: Int, in function: Int, wrappedIn wrapper: TypeDescription? = nil) -> String {
		let value = valueBuiltHere(at: spot, in: function, wrappedIn: wrapper)
		return form.built(value, atPlace: spot, ofBody: reads.functions[function].body, wrappedIn: wrapper) ?? value
	}

	/// The value of the item at `spot`, where no builder of the root's builds it.
	private func valueBuiltHere(at spot: Int, in function: Int, wrappedIn wrapper: TypeDescription? = nil) -> String {
		let caller = reads.functions[function].body
		guard case let .built(_, call, _) = module.bodies[caller].items[spot].kind else { return builtValue(at: spot, in: function, wrappedIn: wrapper) }
		return form.bound(builtValue(at: spot, in: function, wrappedIn: wrapper), at: TypeCodeCall(caller: caller, call: call), wrappedIn: wrapper)
	}

	/// The value of the item at `spot`, before the form spells it where it is bound.
	private func builtValue(at spot: Int, in function: Int, wrappedIn otherWrapper: TypeDescription?) -> String {
		let body = module.bodies[reads.functions[function].body]
		let property = body.items[spot].property
		switch body.items[spot].kind {
		case .unavailable:
			return "nil"
		case let .place(use):
			let built = levelRead(use, in: function)
			guard !property.propertyType.isConstant else { return built }
			let wrapper = (otherWrapper ?? property.typeDescription.unwrapped).spelledForConstruction
			// An instantiator keeps the builder the place's member returns; any other wrapper is made around a call of it.
			return property.propertyType.isAnyInstantiator ? "\(wrapper)(\(built))" : "\(wrapper) { \(built) }"
		case let .alias(_, read, _, _):
			return source(ofRead: body.reads[Int(read)], in: function).value
		case let .keptByLoop(read, number):
			let source = source(of: body.reads[Int(read)].answer, given: body.reads[Int(read)].form, in: function)
			guard source.exists else { return "nil" }
			// Only a mock has a value that a loop keeps, so production, which has no `mockForm`, never gets here.
			return switch form.mockForm?.valueHandedOn(number, fromBody: reads.functions[function].body) ?? .asEntered {
			case .asEntered: source.value
			case .nothing: "nil"
			case let .unless(condition): "\(condition) ? nil : \(source.value)"
			}
		case let .evaluated(_, read, isBuilder):
			let closure = source(ofRead: body.reads[Int(read)], in: function).value
			guard isBuilder, !property.propertyType.isConstant else { return "\(closure)()" }
			let wrapper = (otherWrapper ?? property.typeDescription.unwrapped).spelledForConstruction
			return property.propertyType.isAnyInstantiator ? "\(wrapper)(\(closure))" : "\(wrapper) { \(closure)() }"
		case let .built(built, call, isErased):
			let place = TypeCodeCall(caller: reads.functions[function].body, call: call)
			let call = body.calls[Int(call)]
			guard !call.isInPlace, !property.propertyType.isConstant else {
				return constructed(built, by: place.call, in: function, erasedTo: isErased ? property.typeDescription.unwrapped : nil).spelled
			}
			let called = reads.function(ofBody: built)
			let arguments = arguments(of: call, at: place, calling: called, in: function).map(\.spelled)
			guard property.propertyType.isAnyInstantiator else {
				return ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionNames[called], cycleArguments: arguments.joined(separator: ", "), erasedToConcreteExistential: isErased, in: otherWrapper)
			}
			let forwardedArguments = (CallArgument.spreadForwardedArguments(of: module.bodies[Int(built)].forwarded) + arguments).joined(separator: ", ")
			let wrapper = (otherWrapper ?? property.typeDescription.unwrapped).spelledForConstruction
			if reads.buildersSharedWithActors.contains(RootReads.LoopMember(function: function, item: spot)), !Self.rowsShared(at: spot, of: function, in: module, reads).isEmpty {
				let made = shared(.call(function: functionNames[called], arguments: forwardedArguments), erasedTo: isErased ? property.typeDescription.unwrapped.asInstantiatedType : nil, withActor: true, at: spot, in: function)
				return ScopeGenerator.wrapperClosure(of: wrapper, calling: made, onOneLine: false)
			} else {
				return ScopeGenerator.instantiatorExpression(of: property, spelledForConstruction: wrapper, isErased: isErased, handing: functionNames[called], forwardedArguments: forwardedArguments, onOneLine: false)
			}
		}
	}

	/// What makes the object of the body `built` that the call `index` builds, which isn’t held in an instantiator: the
	/// construction of its type, or a call of the function that builds it, erased to `eraser` where there is one.
	private func constructed(_ built: Int32, by index: Int32, in function: Int, erasedTo eraser: TypeDescription? = nil) -> Expression {
		let body = module.bodies[reads.functions[function].body]
		let place = TypeCodeCall(caller: reads.functions[function].body, call: index)
		let call = body.calls[Int(index)]
		guard call.isInPlace else {
			let called = reads.function(ofBody: built)
			let made = Expression.call(function: functionNames[called], arguments: arguments(of: call, at: place, calling: called, in: function).map(\.spelled).joined(separator: ", "))
			return eraser.map { made.erased(to: $0, where: true) } ?? made
		}
		let constructed = module.bodies[Int(built)]
		return .spelledConstruction(form.spelled(construction(of: Int(built), erasedTo: eraser ?? (constructed.mockConstruction.isErasedToBuiltAs ? body.items[Int(call.spot)].property.typeDescription.unwrapped : nil)) { read in
			guard case let .row(row) = constructed.reads[Int(read)].answer else { return Source() }
			return source(of: call.answers[Int(row)], given: call.forms[Int(row)], isHandedOn: true, in: function)
		}, ofBody: Int(built), inPlaceAt: place))
	}

	/// The construction of the type of the body `built`, each read of its construction function handed what `source` finds.
	private func construction(of built: Int, erasedTo erasedType: TypeDescription?, reading source: (_ read: Int32) -> Source) -> TypeConstruction {
		let body = module.bodies[built]
		let instantiable = body.scope.instantiable
		let target: ConstructionTarget = if body.usesHandWrittenMock {
			.mock(instantiable.concreteInstantiable, name: instantiable.customMockName ?? InstantiableVisitor.mockMethodName)
		} else if instantiable.declarationType == .extensionType {
			.instantiate(instantiable.concreteInstantiable)
		} else {
			.initializer(instantiable.concreteInstantiable)
		}
		let arguments = body.arguments.map { argument in
			Self.constructionArgument(argument, of: body, reading: source)
		}
		return TypeConstruction(target: body.constructionFunction == nil ? .incorrectlyConfigured(target) : target, arguments: arguments, erasedType: erasedType)
	}

	/// What `call`, made at `place`, of the function `called` hands each parameter that is a row of its body, then what the
	/// form adds, unless the call is of the closure a level's function takes, which builds no type itself.
	/// - Parameter isInsideClosure: Whether the call stands in a closure of a level's member, which captures the fields the
	///   call reads (`capturedFields(at:in:)`).
	private func arguments(of call: TypeBody.Call, at place: TypeCodeCall, calling called: Int, isInsideClosure: Bool = false, in function: Int) -> [TypeConstruction.Argument] {
		let body = module.bodies[Int(call.body)]
		let added: [TypeConstruction.Argument] = switch body.kind {
		case .type, .libraryCall, .level: form.arguments(of: place)
		case .placeBuilder: []
		}
		return body.rowsInParameterOrder.compactMap { row in
			let index = reads.index(ofRow: row, in: called)
			guard !reads.rows[index].isParameter || !reads.rows[index].takesMaker else {
				return TypeConstruction.Argument(label: makerParameterNames[rowNames[index]] ?? "", value: maker(of: reads.answer(toRow: Int(row), handedBy: call, of: function), givenTo: reads.rows[index], of: module.values[Int(body.rows[Int(row)].value)].property, in: function))
			}
			let answer = reads.answer(toRow: Int(row), handedBy: call, of: function)
			var found = source(of: answer, given: call.forms[Int(row)], isHandedOn: true, forItemAt: call.spot, in: function)
			if module.bodies[reads.functions[function].body].captures(answer, for: call) {
				found = capturedBySendableClosure(found, answering: answer, in: function)
			}
			found = found.handed(to: reads.rows[index])
			return argument(ofRow: Int(row), calling: called, from: isInsideClosure ? found.insideClosure : found)
		} + added
	}

	/// What a call of the function `called` hands the parameter that is the row `row` of its body, which `source` finds; `nil`
	/// where the function takes none for it.
	private func argument(ofRow row: Int, calling called: Int, from source: @autoclosure () -> Source) -> TypeConstruction.Argument? {
		let index = reads.functions[called].firstRow + row
		let taken = reads.rows[index]
		guard taken.isParameter else { return nil }
		let source = source()
		let type = module.spellings[Int(module.bodies[reads.functions[called].body].rows[row].spelling)].typeDescription
		guard !taken.isWrapperReturnedByClosure else {
			return TypeConstruction.Argument(label: rowNames[index].spelledAsArgumentLabel, value: closureReturningWrapper(of: source, of: type, as: taken))
		}
		let value = taken.form.contains(.isLazy) ? wrapped(source, of: type, as: taken) : source.value
		return TypeConstruction.Argument(label: rowNames[index].spelledAsArgumentLabel, value: taken.isReadByClosureForActor ? Self.closureReading(value) : value)
	}

	/// `source`, which `answer` finds, as a `@Sendable` function or closure that captures it reads it. Where the function takes a
	/// closure for a lazy wrapper, Swift has to say that this closure isn’t `Sendable`, as it says of a captured
	/// `LazilyInstantiated`. In the Swift 5 language mode Swift 6.2.3 says nothing of a captured closure. So the closure is read as
	/// a `@Sendable` one, and Swift warns (“using non-Sendable parameter 'x' in a context expecting a '@Sendable' closure”). In
	/// the Swift 6 mode either way is an error.
	private func capturedBySendableClosure(_ source: Source, answering answer: TypeBody.Answer, in function: Int) -> Source {
		guard let closure = source.closureReturningWrapper, case let .row(row) = answer, let parameter = parameter(ofRow: Int(row), in: function) else { return source }
		let sendable = "\(closure) as \(TypeDescription.attributed(parameter.typeDescription, specifiers: [], attributes: ["Sendable"]).asSource)"
		return Source(expression: "(\(sendable))()", form: source.form, closureReturningWrapper: sendable)
	}

	/// The closure that returns `source` as the lazy wrapper `taken` takes (`RootReads.Row.isWrapperReturnedByClosure`): the one
	/// that the function is handed itself, where that returns the same wrapper. Of a struct of a level’s values it captures the
	/// value alone.
	private func closureReturningWrapper(of source: Source, of type: TypeDescription, as taken: RootReads.Row) -> String {
		if let closure = source.closureReturningWrapper, taken.takesWrapperAsItIs(of: source.form) {
			closure
		} else if let name = source.nameInsideClosure {
			"{ \(Self.closureParameters([], capturing: ["\(name) = \(source.expression)"]))\(wrapped(source.insideClosure, of: type, as: taken)) }"
		} else {
			Self.closureReading(wrapped(source, of: type, as: taken))
		}
	}

	/// The closure that reads `value` when an actor’s initializer takes it (`TypeBody.Row.isReadByClosureForActor`). What the
	/// closure around it is called with is captured under a name that `value` doesn’t hold, since a `$0` inside would be the
	/// closure’s own. A label can hold `$0` too (`sheet$0`), so only a whole name counts as that parameter.
	/// It reads one argument’s text, once for each level that a call hands an actor.
	private static func closureReading(_ value: String) -> String {
		let pieces = value.namesAndWhatIsBetween
		let names = Set(pieces.lazy.filter(\.isName).map(\.text))
		guard names.contains(closureParameter) else { return "{ \(value) }" }
		let name = InventedName(.level, of: "\(ReservedName.levelParameterName)_forwarded").free { names.contains($0) }
		return "{ \(closureParameters([], capturing: ["\(name) = \(closureParameter)"]))\(replacingClosureParameter(in: pieces, with: name)) }"
	}

	/// What a closure that names nothing it takes reads its one parameter as.
	private static let closureParameter = "$0"

	/// The code of `pieces`, reading `name` where it reads `$0`.
	private static func replacingClosureParameter(in pieces: [(text: String, isName: Bool)], with name: String) -> String {
		pieces.map { $0.text == closureParameter ? name : $0.text }.joined()
	}

	/// The parameter the row is, or `nil` where no call has a value for it or the function captures the value.
	private func parameter(ofRow row: Int, in function: Int) -> Property? {
		let index = reads.functions[function].firstRow + row
		let taken = reads.rows[index]
		guard taken.isParameter else { return nil }
		let body = module.bodies[reads.functions[function].body]
		var type = module.spellings[Int(body.rows[row].spelling)].typeDescription
		if taken.holdsSharedLazyValue {
			type = Self.sharedLazyValueType(of: type)
		} else if taken.form.contains(.isLazy) {
			type = Self.wrapper(of: type, as: taken)
		} else if taken.form.contains(.mayBeNil) {
			type = .optional(type)
		}
		return if taken.isWrapperReturnedByClosure {
			Property(label: rowNames[index], typeDescription: .closure(arguments: [], isAsync: false, doesThrow: false, returnType: type))
		} else if taken.isReadByClosureForActor {
			// `sending` has Swift check in the closure that the level holds nothing the caller still reaches. Without it, Swift
			// 6.2.3 lets the actor take a value that isn’t `Sendable` and that the caller keeps, with no diagnostic. In a loop that
			// leads from the actor back through another library type, the level’s member doesn’t say it, so the closure doesn’t
			// either: with `sending` here alone, Swift 6.2.3 refuses every such level (“task or actor isolated value cannot be
			// sent”).
			Property(label: rowNames[index], typeDescription: .closure(arguments: [], isAsync: false, doesThrow: false, returnType: HolderOfValue(isGivenAway: !taken.isReadUncheckedForActor).spelling(type)))
		} else if taken.takesMaker {
			// Swift 6.2.3 lets an actor take whatever a closure returns, so without `sending` it reports nothing where the
			// builder an actor takes holds a value that isn’t `Sendable` and that the caller keeps too. With it, Swift reports
			// the closure that gives such a builder away (“task or actor isolated value cannot be sent”).
			Property(label: makerParameterNames[rowNames[index]] ?? "", typeDescription: .closure(arguments: [], isAsync: false, doesThrow: false, returnType: HolderOfValue(isGivenAway: taken.isGivenToActor).spelling(type)))
		} else {
			// What an actor’s initializer takes holds the level its places are read from.
			Property(label: rowNames[index], typeDescription: HolderOfValue(isGivenAway: taken.isSentToActor).spelling(type))
		}
	}

	private static func wrapper(of type: TypeDescription, as taken: RootReads.Row) -> TypeDescription {
		.simple(name: taken.isGeneratedWrapper ? Dependency.sharedLazyValueType : taken.isSendableWrapper ? Dependency.sendableLazilyInstantiatedType : Dependency.lazilyInstantiatedType, generics: [taken.form.contains(.mayBeNil) ? .optional(type) : type])
	}

	/// `source` as the lazy wrapper `taken` takes: the wrapper that holds it where that is of the same type.
	private func wrapped(_ source: Source, of type: TypeDescription, as taken: RootReads.Row) -> String {
		if taken.takesWrapperAsItIs(of: source.form) {
			source.expression
		} else {
			// A library's plain wrapper reaches a fill that hands a `@Sendable` wrapper on where another call of the fill
			// gives one. That closure can't capture the plain wrapper, so it captures the instance, made here.
			ScopeGenerator.wrapperClosure(
				of: Self.wrapper(of: type, as: taken).asSource,
				calling: source.form.isSuperset(of: [.isLazy, .isNotSendableWrapper]) && taken.isSendableWrapper
					? "[handed = \(source.value)] in handed"
					: "\(Self.closureParameters([], capturing: source.nameInsideClosure.map { ["\($0) = \(source.expression)"] } ?? []))\(source.insideClosure.value)",
				onOneLine: true,
			)
		}
	}

	/// What a read finds.
	private struct Source {
		var expression = "nil"
		var form = ReadForm()
		/// The name a closure captures the value under where `expression` reads it out of a struct of a level's values, which the
		/// closure would capture whole.
		var nameInsideClosure: String?
		/// What follows that name where the value is what the closure calls it for.
		var callInsideClosure = ""
		/// The closure that `expression` calls for the value’s wrapper, where the function takes one
		/// (`RootReads.Row.isWrapperReturnedByClosure`).
		var closureReturningWrapper: String?
		/// Where the value is a lazy wrapper that carries what creates its value for every thread, what reads that.
		var sharedLazyValue: String?
		/// Whether the function captures a value declared as no optional, in place of taking it as an optional parameter.
		var isCapturedValue = false

		/// What a function that takes `row` is handed: what the wrapper carries, where the function takes that.
		func handed(to row: RootReads.Row) -> Source {
			row.holdsSharedLazyValue ? readingSharedLazyValue : self
		}

		/// What the wrapper carries, or the source itself where it is no such wrapper.
		var readingSharedLazyValue: Source {
			guard let sharedLazyValue else { return self }
			return Source(expression: sharedLazyValue, form: form, nameInsideClosure: nameInsideClosure.map { "\($0)_shared".spelledAsJoinedIdentifier })
		}

		var exists: Bool {
			form.contains(.exists)
		}

		/// What a closure that captures the value reads.
		var insideClosure: Source {
			Source(expression: nameInsideClosure.map { $0 + callInsideClosure } ?? expression, form: form, closureReturningWrapper: closureReturningWrapper)
		}

		/// The value, read out of the wrapper that holds it.
		var value: String {
			form.contains(.isLazy) ? "\(expression).\(Dependency.lazilyInstantiatedInstancePropertyName)" : expression
		}
	}

	/// What the row of the index `row` is read as in its own function `function`. The closure of a wrapper reads what the function
	/// has read for its wrappers (`namesOfRowsReadFirst(in:apartFrom:)`).
	/// `nil` is read where nothing hands over what the function captures (`namesOfNothing`).
	/// - Parameter spot: The item the read is made for, where it is made for one.
	private func source(ofOwnRow row: Int, forItemAt spot: Int32?, answering answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> Source {
		if let name = namesOfRowsReadFirst[row], let spot, !module.bodies[reads.functions[function].body].items[Int(spot)].property.propertyType.isConstant {
			Source(expression: name, form: reads.form(of: answer, given: form, in: function))
		} else {
			source(ofRow: row, named: reads.rows[row].isReadWhereBound && namesOfNothing.contains(rowNames[row]) ? "nil" : rowNames[row], answering: answer, given: form, in: function)
		}
	}

	/// The name of the item of the index `item` in the body of `function`.
	private func name(ofItem item: Int, in function: Int) -> String {
		module.bodies[reads.functions[function].body].name(ofItem: item)
	}

	/// The row of the index `row`, whose parameter has the name `name`: nothing where no call hands it a value. Where the
	/// parameter is a closure that returns the value, the read calls it.
	private func source(ofRow row: Int, named name: String, answering answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> Source {
		let taken = reads.rows[row]
		guard taken.exists else { return Source() }
		guard !taken.holdsSharedLazyValue else {
			let body = module.bodies[reads.functions[function].body]
			let wrapper = module.values[Int(body.rows[row - reads.functions[function].firstRow].value)].property.typeDescription
			return Source(expression: "\(wrapper.spelledForConstruction)(\(Dependency.sharedLazyValueLabel): \(name))", form: reads.form(of: answer, given: form, in: function), sharedLazyValue: name)
		}
		return Source(
			expression: taken.isReadByClosureForActor || taken.isWrapperReturnedByClosure ? "\(name)()" : name,
			form: reads.form(of: answer, given: form, in: function),
			closureReturningWrapper: taken.isWrapperReturnedByClosure ? name : nil,
			isCapturedValue: !taken.form.contains(.isLazy) && (taken.isReadWhereBound || taken.capturedValue.flatMap(reads.property(ofRootValue:))?.typeDescription.isOptional == false),
		)
	}

	private func source(ofField field: Int32, ofMember member: Int32, readsWrapper: Bool, given form: ReadForm, in function: Int, isCarrying: Bool = false) -> Source {
		let read = fieldRead(field, ofMember: member, readsWrapper: readsWrapper, in: function)
		return Source(expression: read.expression, form: form, nameInsideClosure: read.nameInsideClosure, sharedLazyValue: isCarrying ? "\(read.expression).\(Dependency.sharedLazyValueLabel)" : nil)
	}

	/// What the use `use` of a level by the body of `function` hands on: the level the body is handed, what the member of it
	/// that the use names returns, or what the body makes of it.
	private func levelRead(_ use: Int32, in function: Int) -> String {
		let body = module.bodies[reads.functions[function].body]
		let readBeforeFillersMember = levelReadBeforeFillersMember(use, in: function)
		let use = body.levelUses[Int(use)]
		let read = use.memberOfFillersLevel.map { source(readingMemberOfFillersLevel: $0, of: readBeforeFillersMember, forItemAt: Int(use.spot), asFunctionOf: use.valuesOfFunction, takingStruct: use.isFunctionOfStruct, in: function) } ?? readBeforeFillersMember
		guard let made = use.levelMadeAroundMember, let (scopeEnum, position) = use.member ?? use.memberOfFillersLevel else { return read }
		return source(ofLevel: made, around: read, holding: scopeEnum.cases[position].levelsHeld.count, in: body)
	}

	/// What the member `step` of `level`, the level of the library that fills the place of the item at `spot`, returns: it takes
	/// what that library is forwarded, which the closure that builds the library is called with. Where the read is a function of
	/// `valuesOfFunction` values, what a library that fills a place of that library is forwarded, the member takes those too.
	private func source(readingMemberOfFillersLevel step: TypeBody.LevelStep, of level: String, forItemAt spot: Int, asFunctionOf valuesOfFunction: Int, takingStruct takesStruct: Bool, in function: Int) -> String {
		let enumCase = step.scopeEnum.cases[step.position]
		let body = module.bodies[reads.functions[function].body]
		guard case let .built(built, _, _) = body.items[spot].kind, let fields = enumCase.values?.fields, fields.count > valuesOfFunction else {
			return Self.source(readingMember: step, of: level, asFunctionOf: valuesOfFunction, takingStruct: takesStruct, writtenIn: body.library)
		}
		let forwarded = module.bodies[Int(built)].forwarded
		return Self.source(readingMember: step, of: level, asFunctionOf: valuesOfFunction, takingStruct: takesStruct, handing: fields.dropLast(valuesOfFunction).map { field in
			(name: SeamHoles.argumentName(of: field, inPayloadNamed: valuesNames[function]), value: ArgumentSource.forwardedSpread(label: field.property.label, isOnly: forwarded.count == 1, spreadName: "$0").spelled)
		}, writtenIn: body.library)
	}

	/// What `levelRead(_:in:)` reads before the member of the level of a library that fills the use's place
	/// (`TypeBody.LevelUse.memberOfFillersLevel`).
	/// Without `callingMember` it is the member itself, not what it returns.
	private func levelReadBeforeFillersMember(_ use: Int32, in function: Int, callingMember: Bool = true) -> String {
		let body = module.bodies[reads.functions[function].body]
		let read = levelHeld(use, in: function, callingMember: callingMember)
		guard callingMember else { return read }
		let use = body.levelUses[Int(use)]
		// Where another level is made around the one that the use makes, `levelHeld(_:in:callingMember:)` has read both.
		guard use.levelMadeAround == nil else { return read }
		return use.made.map { source(ofMade: $0, of: read, opensLevelFromValues: !use.fields.isEmpty, in: body) } ?? read
	}

	/// The level that the use `use` of a level by the body of `function` reads, of which the body may make another one.
	private func levelHeld(_ use: Int32, in function: Int, callingMember: Bool = true) -> String {
		let body = module.bodies[reads.functions[function].body]
		let memberName = memberNames.isEmpty || memberNames[function].isEmpty ? "" : memberNames[function][Int(use)]
		let run = runsHandedToMembers[function][Int(use)]
		let use = body.levelUses[Int(use)]
		let found = source(of: use.answer, given: [.exists], forItemAt: use.spot, in: function)
		// The way leads to the level that another is made around, where one is.
		let wayToHeldLevel = use.levelMadeAround == nil ? [] : use.way
		let foundLevel = found.expression + (use.callsClosure ? "()" : "")
		let handed = (use.levelMadeAround.map { level in
			let held = Self.source(readingAlong: wayToHeldLevel, from: foundLevel, writtenIn: body.library)
			return source(ofLevel: level, around: found.exists ? use.made.map { source(ofLevelOfCalledLibrary: $0, of: held, in: body) } ?? held : nil, holding: use.levelsHeldInMade, in: body)
		} ?? foundLevel) + (use.callsWithForwarded ? "(\(namesOfForwardedStructs[function] ?? forwardedNames(in: function).joined(separator: ", ")))" : "")
		let level = Self.source(readingAlong: use.levelMadeAround == nil ? use.way : [], from: handed, writtenIn: body.library)
		guard let (scopeEnum, position) = use.member else { return level }
		let enumCase = scopeEnum.cases[position]
		let member = callingMember && !memberName.isEmpty ? memberName : "\(level).\(enumCase.name)"
		guard callingMember else { return member }
		let isCarrier = ReservedName.seamCarrier(ofEnum: scopeEnum.type) != nil
		guard !isCarrier || !enumCase.isLetChildOfCarrier(inSendableEnum: scopeEnum.key.isSendable) else { return member }
		let isInLevel = if case .level = body.kind {
			true
		} else {
			false
		}
		guard !isInLevel else {
			return "\(member)(\(memberParameterNames(at: Int(use.spot), in: function).joined(separator: ", ")))"
		}
		let fields = enumCase.values?.fields ?? []
		guard use.valuesOfFunction == 0 else {
			return Self.source(readingMember: (scopeEnum, position), of: level, namedFirst: memberName, asFunctionOf: use.valuesOfFunction, takingStruct: use.isFunctionOfStruct, writtenIn: body.library)
		}
		let values = zip(fields, use.fields).map { field, read in
			let read = body.reads[Int(read)]
			return (label: field.property.label.spelledAsArgumentLabel, value: value(of: field, readAs: read, in: function))
		}
		if isCarrier {
			var arguments = [String]()
			let use = body.library.flatMap { module.libraries[$0]?.carrierValues.use(ofEnum: scopeEnum.type, fields: fields) }
			if let use, let taken = use.run {
				var spelled = run?.name ?? ""
				var start = run?.run.end ?? 0
				for run in use.runs where start < run.end && run.end <= taken.end {
					let arguments = (start == 0 ? [] : ["\(SeamCarrierValues.previousName): \(spelled)"]) + values[start..<run.end].map { "\($0.label): \($0.value)" }
					spelled = "\(run.typeName)(\(arguments.joined(separator: ", ")))"
					start = run.end
				}
				arguments.append(spelled)
			}
			arguments += values[(use?.extras.lowerBound ?? 0)...].map(\.value)
			return "\(member)(\(arguments.joined(separator: ", ")))"
		} else {
			return "\(member)(\(Self.payload(of: enumCase, in: scopeEnum, holding: values.map { "\($0.label): \($0.value)" }, writtenIn: body.library)))"
		}
	}

	/// What a member is handed for `field`, which the function reads as `read`: the value, or a lazy wrapper of it where the level
	/// hands it on lazily: the one the function holds, where that is of the type the member takes.
	private func value(of field: SeamSignature.Hole.Field, readAs read: TypeBody.Read, in function: Int) -> String {
		let source = source(of: read.answer, given: read.form, in: function)
		guard read.isHandedLazily, let wrapperType = field.wrapperTypeHanded else { return source.value }
		return if source.form.isSuperset(of: [.exists, .isLazy]), source.form.isDisjoint(with: [.isNotSendableWrapper, .isGeneratedWrapper]), source.form.contains(.mayBeNil) == field.property.typeDescription.isOptional {
			source.expression
		} else {
			ScopeGenerator.wrapperClosure(of: wrapperType.asSource, calling: source.value, onOneLine: true)
		}
	}

	/// What the member `step` of `level` returns, which takes the values `handed`, or, where the read is a function of
	/// `valuesOfFunction` values, which it takes one by one or in the struct of what a library type is forwarded
	/// (`takesStruct`), the function that hands the member those after `handed`. The function captures `handed` under
	/// their names, since it is made in the closure that is called with them. Where the body has bound the member first, it is
	/// read by that name (`namesOfMembersReadFirst(in:apartFrom:)`).
	///
	/// So the function keeps `handed`, what the library around it is forwarded, as long as the inner builder lives. Where the
	/// module that fills the place doesn’t read it, that module gets an error (`TypeBodies.valuesKeptUnread()`).
	private static func source(readingMember step: TypeBody.LevelStep, of level: String, namedFirst name: String = "", asFunctionOf valuesOfFunction: Int, takingStruct takesStruct: Bool, handing handed: [(name: String, value: String)] = [], writtenIn typeOfLibrary: TypeDescription?) -> String {
		let enumCase = step.scopeEnum.cases[step.position]
		let member = name.isEmpty ? "\(level).\(enumCase.name)" : name
		let fields = enumCase.values?.fields ?? []
		func call(holding values: [String]) -> String {
			"\(member)(\(payload(of: enumCase, in: step.scopeEnum, holding: zip(fields, values).map { "\($0.property.label.spelledAsArgumentLabel): \($1)" }, writtenIn: typeOfLibrary)))"
		}
		if valuesOfFunction == 0 {
			return handed.isEmpty ? source(reading: step, of: level, writtenIn: typeOfLibrary) : call(holding: handed.map(\.value))
		} else if ReservedName.seamCarrier(ofEnum: step.scopeEnum.type) != nil || takesStruct && handed.isEmpty {
			// The member of a carrier is the function; that of a builder struct takes the values in a struct, which is what the
			// function takes too where the library is forwarded many. Nothing is `handed` to a carrier's member: only a level that
			// leads through a fill takes such values, and it is no carrier (`leadsThroughFill` in `SeamBuilderFamilies.swift`).
			return member
		} else {
			let forwarded = takesStruct
				? fields.suffix(valuesOfFunction).map { ArgumentSource.forwardedSpread(label: $0.property.label, isOnly: false, spreadName: "$0").spelled }
				: (0..<valuesOfFunction).map { "$\($0)" }
			return "{ \(closureParameters([], capturing: handed.map { "\($0.name) = \($0.value)" }))\(call(holding: handed.map(\.name) + forwarded)) }"
		}
	}

	/// The struct of the values that the member of `enumCase` takes, made of `arguments`.
	private static func payload(of enumCase: SeamSignature.ScopeEnum.Case, in scopeEnum: SeamSignature.ScopeEnum, holding arguments: [String], writtenIn typeOfLibrary: TypeDescription?) -> String {
		"\(TypeDescription.nested(name: enumCase.memberValuesTypeName ?? "", parentType: spelling(of: scopeEnum, writtenIn: typeOfLibrary), generics: []).asSource)(\(arguments.joined(separator: ", ")))"
	}

	/// What binds that struct, once, so that the values are written once however many levels the function asks for.
	private func lineOfForwardedStruct(in function: Int) -> String? {
		let body = module.bodies[reads.functions[function].body]
		guard let name = namesOfForwardedStructs[function], let run = body.levelUses.lazy.compactMap(\.structOfForwarded).first else { return nil }
		let values = zip(body.forwarded, forwardedNames(in: function)).map { "\($0.label.spelledAsArgumentLabel): \($1)" }
		return "let \(name) = \(run.typeName)(\(values.joined(separator: ", ")))"
	}

	/// What the function reads each value it is forwarded by.
	private func forwardedNames(in function: Int) -> [String] {
		module.bodies[reads.functions[function].body].forwarded.indices.map { source(of: .forwarded(Int32($0)), given: [.exists], in: function).expression }
	}

	/// The level that the members of `way`, which take no values, lead to one after another from the level `level`. A place that
	/// a library holds in an instantiator returns the builder of the level, which is called.
	private static func source(readingAlong way: [TypeBody.LevelStep], from level: String, writtenIn typeOfLibrary: TypeDescription?) -> String {
		way.reduce(level) { level, step in
			source(reading: step, of: level, writtenIn: typeOfLibrary) + (step.scopeEnum.cases[step.position].isHeldInInstantiator ? "(())" : "")
		}
	}

	/// What the member `step` of `level`, which takes no values, returns. A member that a closure holds is called.
	private static func source(reading step: TypeBody.LevelStep, of level: String, writtenIn typeOfLibrary: TypeDescription?) -> String {
		let enumCase = step.scopeEnum.cases[step.position]
		let isLet = ReservedName.seamCarrier(ofEnum: step.scopeEnum.type) != nil && enumCase.isLetChildOfCarrier(inSendableEnum: step.scopeEnum.key.isSendable)
		return "\(level).\(enumCase.name)" + (isLet ? "" : "(\(valuesOfNone(of: enumCase, in: step.scopeEnum, writtenIn: typeOfLibrary)))")
	}

	/// What builds the levels of `key`’s library from one builder. The initializer made it, which it does for every level that a use
	/// names.
	private func levelsWithoutScope(ofLevel key: SeamSignature.ScopeEnum.Key, in body: TypeBody) -> ScopeGenerator.LevelsWithoutScope {
		levelsWithoutScope[LevelsWithoutScopeSource(library: body.library, seamType: key.seamType)] ?? ScopeGenerator.LevelsWithoutScope(scopeEnums: [], knownTypes: nil)
	}

	/// The level `level`, all of whose places hold `held`, or `nil` where that is `nil`, by functions that a closure called at
	/// once declares. The last `heldCount` of its keys are the levels that `held` is of.
	private func source(ofLevel level: TypeBody.Level, around held: String?, holding heldCount: Int = 1, in body: TypeBody) -> String {
		// The level itself is what its library's own root is handed.
		let keys = held == nil ? level.keys : level.keys.dropLast(heldCount)
		let bodyIndent = ScopeGenerator.standardIndent + ScopeGenerator.standardIndent
		var value = held ?? "nil"
		for key in keys.reversed() {
			var levels = levelsWithoutScope(ofLevel: key, in: body)
			value = levels.call(ofLevel: key, handing: levels.builder(ofLevel: key, returning: value))
		}
		var declaredKeys = Set<SeamSignature.ScopeEnum.Key>()
		let functions = keys.flatMap { key in
			var levels = levelsWithoutScope(ofLevel: key, in: body)
			// `held` may hold what the app goes on using, so Swift has to see what an actor of another module is given.
			levels.knownTypes = held == nil ? knownTypes : nil
			return levels.functions(reachedFrom: [key], declaredKeys: &declaredKeys, indent: bodyIndent).map(\.declaration)
		}.joined(separator: "\n")
		let ownKey = level.keys[level.keys.count - 1]
		let comment = if held == nil, let describedType = ownKey.describedType {
			"\(bodyIndent)// `\(describedType.asSource)`’s tree gets `nil` for each `\(ownKey.holeType.instantiatedType.asSource)` that the caller of `\(ownKey.seamType.asSource)` builds, as no builder for it can be handed on to here.\n"
		} else {
			""
		}
		let made = "{\n\(functions)\n\(comment)\(bodyIndent)return \(value)\n\(ScopeGenerator.standardIndent)}()"
		return level.isReturnedByClosure ? "{ \(made) }" : made
	}

	/// The level `made`, which the function of `body` makes of `handed`, the level it is handed.
	/// - Parameter opensLevelFromValues: Whether `handed` opens that level with values of the body, which no closure may keep
	/// alive as long as a type holds a builder: a closure captures the open level.
	private func source(ofMade made: TypeBody.MadeLevel, of handed: String, opensLevelFromValues: Bool, in body: TypeBody) -> String {
		let library = body.library.flatMap { module.libraries[$0] }
		// Each part as a closure around it reads it, which captures the open level, and as the function itself does. A part holds
		// only parts after it.
		var sources = [(insideClosure: String, inFunction: String)](repeating: ("", ""), count: made.parts.count)
		for (index, part) in made.parts.enumerated().reversed() {
			let isCarrier = ReservedName.seamCarrier(ofEnum: part.scopeEnum.type) != nil
			let type = library?.type(of: TypeBody.Level(keys: [part.scopeEnum.key])) ?? part.scopeEnum.type
			func source(isInsideClosure: Bool) -> String {
				let members = zip(part.scopeEnum.cases, part.members).map { enumCase, member in
					let isLet = isCarrier && enumCase.isLetChildOfCarrier(inSendableEnum: part.scopeEnum.key.isSendable)
					let capturesLevel = opensLevelFromValues && !isInsideClosure && !isLet
					let readsLevel = capturesLevel || isInsideClosure
					let value = switch member {
					case let .read(way):
						way.last.map { Self.source(reading: $0, of: Self.source(readingAlong: Array(way.dropLast()), from: readsLevel ? "level" : handed, writtenIn: body.library), writtenIn: body.library) } ?? (readsLevel ? "level" : handed)
					case let .made(held, _): readsLevel ? sources[held].insideClosure : sources[held].inFunction
					}
					return "\(enumCase.name.spelledAsArgumentLabel): " + (isLet ? value : "{ \(Self.closureParameters(Self.namesOfUnreadValues(of: enumCase, in: part.scopeEnum, passedAs: library?.carrierValues), capturing: capturesLevel ? ["level = \(handed)"] : []))\(value) }")
				}
				return "\(type.asSource)(\(members.joined(separator: ", ")))"
			}
			sources[index] = (opensLevelFromValues ? source(isInsideClosure: true) : "", source(isInsideClosure: false))
		}
		return sources[0].inFunction
	}

	/// The level `made` of a library that the body's tree calls, which the function of `body` makes of `handed`, the level it is
	/// handed. One function makes each part, since a part can hold itself again.
	private func source(ofLevelOfCalledLibrary made: TypeBody.MadeLevel, of handed: String, in body: TypeBody) -> String {
		let library = body.library.flatMap { module.libraries[$0] }
		let bodyIndent = ScopeGenerator.standardIndent + ScopeGenerator.standardIndent
		let functions = made.parts.enumerated().map { index, part in
			let isCarrier = ReservedName.seamCarrier(ofEnum: part.scopeEnum.type) != nil
			let type = library?.type(of: TypeBody.Level(keys: [part.scopeEnum.key] + [part.levelHeld].compactMap(\.self))) ?? part.scopeEnum.type
			let members = zip(part.scopeEnum.cases, part.members).map { enumCase, member in
				let value = switch member {
				case let .read(way): Self.source(readingAlong: way, from: handed, writtenIn: body.library)
				case let .made(held, outerLevels):
					outerLevels.isEmpty
						? "\(Self.nameOfFunctionMakingLevel(at: held))()"
						: source(ofLevel: TypeBody.Level(keys: outerLevels + [made.parts[held].scopeEnum.key]), around: "\(Self.nameOfFunctionMakingLevel(at: held))()", in: body)
				}
				let isLet = isCarrier && enumCase.isLetChildOfCarrier(inSendableEnum: part.scopeEnum.key.isSendable)
				return "\(enumCase.name.spelledAsArgumentLabel): " + (isLet ? value : "{ \(Self.closureParameters(Self.namesOfUnreadValues(of: enumCase, in: part.scopeEnum, passedAs: library?.carrierValues), capturing: []))\(value) }")
			}
			return "\(bodyIndent)func \(Self.nameOfFunctionMakingLevel(at: index))() -> \(type.asSource) {\n\(bodyIndent)\(ScopeGenerator.standardIndent).init(\(members.joined(separator: ", ")))\n\(bodyIndent)}"
		}
		return "{\n\(functions.joined(separator: "\n"))\n\(bodyIndent)return \(Self.nameOfFunctionMakingLevel(at: 0))()\n\(ScopeGenerator.standardIndent)}()"
	}

	private static func nameOfFunctionMakingLevel(at part: Int) -> String {
		"\(ReservedName.levelMakerPrefix)\(part == 0 ? "" : "\(part + 1)")"
	}

	/// The names under which a closure takes what a library's own type hands the member of `enumCase`, and reads none of it.
	/// The member of a level that is no carrier's takes one struct, since the library makes only levels that hold others.
	private static func namesOfUnreadValues(of enumCase: SeamSignature.ScopeEnum.Case, in scopeEnum: SeamSignature.ScopeEnum, passedAs carrierValues: SeamCarrierValues?) -> [String] {
		guard let use = carrierValues?.use(ofEnum: scopeEnum.type, fields: enumCase.values?.fields ?? []) else { return ["_"] }
		return [String](repeating: "_", count: (use.run == nil ? 0 : 1) + use.extras.count)
	}

	/// The type of `scopeEnum`, as code in the extension of the library type `typeOfLibrary` spells it, or that of an app’s root,
	/// where that is `nil`: the levels of another library type are named by it.
	private static func spelling(of scopeEnum: SeamSignature.ScopeEnum, writtenIn typeOfLibrary: TypeDescription?) -> TypeDescription {
		scopeEnum.key.seamType == typeOfLibrary ? SeamSignature.ScopeEnum.nestedType(named: scopeEnum.typeName, in: scopeEnum.rootTypeName) : scopeEnum.type
	}

	/// What a member that takes no values is called with: nothing, or the struct of its values, which holds none.
	private static func valuesOfNone(of enumCase: SeamSignature.ScopeEnum.Case, in scopeEnum: SeamSignature.ScopeEnum, writtenIn typeOfLibrary: TypeDescription?) -> String {
		guard ReservedName.seamCarrier(ofEnum: scopeEnum.type) == nil, let name = enumCase.memberValuesTypeName else { return "" }
		return "\(TypeDescription.nested(name: name, parentType: spelling(of: scopeEnum, writtenIn: typeOfLibrary), generics: []).asSource)()"
	}

	/// The use `use` of a level. A member of a level's function at a place held in an instantiator returns a builder, of what
	/// the closure that builds the fill hands the fill: that closure captures the builder.
	private func levelSource(_ use: Int32, given form: ReadForm, in function: Int) -> Source {
		let body = module.bodies[reads.functions[function].body]
		let nameInType = if case .type = body.kind {
			levelNames[function][Int(use)]
		} else {
			""
		}
		guard nameInType.isEmpty else { return Source(expression: Self.isGivenAsNew(body.levelUses[Int(use)]) ? "\(sharerName) { \(nameInType) }" : nameInType, form: form) }
		guard !body.levelUses[Int(use)].isMadeInClosure else { return Source(expression: "{ \(levelRead(use, in: function)) }", form: form) }
		let expression = levelRead(use, in: function)
		let memberOfFillersLevel = body.levelUses[Int(use)].memberOfFillersLevel
		let spot = Int(body.levelUses[Int(use)].spot)
		guard case .level = body.kind, let (scopeEnum, position) = body.levelUses[Int(use)].member, scopeEnum.cases[position].isHeldInInstantiator, case let .built(built, _, _) = body.items[spot].kind else {
			return Source(expression: expression, form: form)
		}
		let called = module.bodies[Int(built)]
		let takesValue = called.formsLevel ? scopeEnum.cases[position].isHandedValueByInstantiator : !called.forwarded.isEmpty
		let level = takesValue ? "($0)" : "(())"
		return Source(
			expression: levelReadBeforeFillersMember(use, in: function),
			form: form,
			nameInsideClosure: capturedBuilderNames[function][Int(use)],
			callInsideClosure: memberOfFillersLevel.map { source(readingMemberOfFillersLevel: $0, of: level, forItemAt: spot, asFunctionOf: 0, takingStruct: false, in: function) } ?? level,
		)
	}

	/// The instance of the lazy wrapper that is the item `item` of the function `function`, or `nil` where no test sets what makes
	/// it (`ReadForm.isOnlyWhereSet`).
	private func instanceOnlyWhereSet(ofItem item: Int, given form: ReadForm, in function: Int) -> Source {
		let body = reads.functions[function].body
		// Only a mock’s read takes what a test sets, so production, which has no `mockForm`, never gets here. A value that no
		// override replaces is one that no test sets.
		guard case let .built(_, call, _) = module.bodies[body].items[item].kind, let isUnset = self.form.mockForm?.conditionOfUnsetOverride(at: TypeCodeCall(caller: body, call: call)) else { return Source() }
		let instance = Source(expression: name(ofItem: item, in: function), form: [.exists, .isLazy]).value
		return Source(expression: "\(isUnset) ? nil : \(instance)", form: form.subtracting(.isOnlyWhereSet))
	}

	/// What a test sets for the value that the item `item` of the function `function` makes, and that value where no test sets one
	/// (`ReadForm.isBehindOverride`).
	private func valueBehindOverride(ofItem item: Int, given form: ReadForm, in function: Int) -> Source {
		let body = module.bodies[reads.functions[function].body]
		let property = body.items[item].property
		let override = body.overridesBeforeMadeValues[Int32(item)].map { "\(body.name(ofForwarded: Int($0), isHandedOn: true)) ?? " } ?? ""
		let made = Source(expression: name(ofItem: item, in: function), form: property.propertyType.isLazilyInstantiated ? [.exists, .isLazy] : .exists).value
		return Source(expression: override + made, form: form.subtracting(.isBehindOverride))
	}

	/// What `read`, one of the body’s own reads, finds.
	private func source(ofRead read: TypeBody.Read, in function: Int) -> Source {
		let source = source(of: read.answer, given: read.form, in: function)
		return read.isInSendableClosure || module.bodies[reads.functions[function].body].isMadeInSendableFunction(Int(read.spot))
			? capturedBySendableClosure(source, answering: read.answer, in: function)
			: source
	}

	/// What reads the item at `spot` where it is a value that a loop keeps, and the root knows whether the function hands it on:
	/// the value itself or nothing, so the function binds no name for it. `nil` for any other item.
	private func sourceOfKeptValue(at spot: Int, in function: Int) -> Source? {
		let index = reads.functions[function].body
		guard case let .keptByLoop(read, number) = module.bodies[index].items[spot].kind else { return nil }
		// Only a mock has such an item, so production, which has no `mockForm`, never gets here.
		return switch form.mockForm?.valueHandedOn(number, fromBody: index) ?? .asEntered {
		case .asEntered: source(of: module.bodies[index].reads[Int(read)].answer, given: module.bodies[index].reads[Int(read)].form, in: function)
		case .nothing: Source()
		case .unless: nil
		}
	}

	/// - Parameter isHandedOn: Whether the read is of what the function hands on to a type it builds.
	private func source(of answer: TypeBody.Answer, given form: ReadForm, isHandedOn: Bool = false, forItemAt spot: Int32? = nil, in function: Int) -> Source {
		// The body is read only where an answer needs it, since a copy of it for each value handed takes longer than the rest.
		switch answer {
		case let .item(item):
			if form.contains(.isLazy), let name = namesOfSharedLazyValues[RootReads.LoopMember(function: function, item: Int(item))] {
				Source(expression: name, form: reads.form(of: answer, given: form, in: function))
			} else if form.contains(.isOnlyWhereSet) {
				instanceOnlyWhereSet(ofItem: Int(item), given: form, in: function)
			} else if form.contains(.isBehindOverride) {
				valueBehindOverride(ofItem: Int(item), given: form, in: function)
			} else if let source = sourceOfKeptValue(at: Int(item), in: function) {
				source
			} else {
				Source(expression: name(ofItem: Int(item), in: function), form: form)
			}
		case let .made(item):
			Source(expression: "\(makerNames[function][Int(item)])()", form: form)
		case let .forwarded(position):
			Source(expression: module.bodies[reads.functions[function].body].name(ofForwarded: Int(position), isHandedOn: isHandedOn), form: form)
		case let .row(row):
			source(ofOwnRow: reads.index(ofRow: row, in: function), forItemAt: spot, answering: answer, given: form, in: function)
		case let .handed(call, row):
			source(ofRow: reads.index(ofRow: row, handedByCallAt: call, of: function), named: handedNames[HandingCall(function: function, call: call)]?[Int(row)] ?? "", answering: answer, given: form, in: function)
		case let .level(use):
			levelSource(use, given: form, in: function)
		case .nothing, .notBoundYet:
			Source()
		case let .field(member, field):
			// A library's field, which a level's function reads out of the values its member is handed.
			if !form.contains(.isLazy), module.bodies[reads.functions[function].body].members[Int(member)].fields[Int(field)].propertyType.isLazilyInstantiated {
				// The wrapper itself is read.
				source(ofField: field, ofMember: member, readsWrapper: true, given: form, in: function, isCarrying: reads.carriesSharedLazyValue(answer, in: function))
			} else if form.contains(.isGeneratedWrapper) {
				source(ofField: field, ofMember: member, readsWrapper: true, given: form, in: function, isCarrying: true).readingSharedLazyValue
			} else if let isSendable = handedWrapper(ofField: field, ofMember: member, in: function) {
				// A value the library defers is handed in its wrapper, which a read takes as it is or reads the instance of.
				source(ofField: field, ofMember: member, readsWrapper: true, given: form.subtracting(.isNotSendableWrapper).union(isSendable ? [.exists, .isLazy] : [.exists, .isLazy, .isNotSendableWrapper]), in: function)
			} else {
				source(ofField: field, ofMember: member, readsWrapper: form.contains(.isLazy), given: form, in: function)
			}
		}
	}
}

/// A function a module declares once at file scope, which each root that needs it calls.
public struct FunctionDeclaredOncePerModule: Sendable {
	public let name: String
	public let code: String
}

extension GeneratedNameAllocator {
	/// Claims `name`, from its second spelling where `form` may give a local the first, which then ends as no local’s does.
	fileprivate mutating func claim(_ name: InventedName, apartFrom form: any TypeCodeForm) -> String {
		form.mayNameLocal(name.spelling(0)) ? claim(name.spelling(1), spelling: { name.spelling($0 + 1) }) : claim(name)
	}
}
