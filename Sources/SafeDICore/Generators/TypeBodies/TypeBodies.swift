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

/// The bodies of a module's types, each made once for the module by the first root that reaches its type and read by every
/// root after it (`TypeBody`).
///
/// A root adds the bodies no root before it reached. A body calls only bodies the module holds, so what a body reads from
/// above, and what answers each read, is settled when its root is added and never changes.
///
/// Filled only in the driver's serial phase, and held as long as the module's type facts are being built
/// (`TypeFactsModuleSet.Builder`).
struct TypeBodies: Sendable {
	private(set) var bodies = [TypeBody]()
	/// Each value some body reads, by its index.
	private(set) var values = [TypeBody.ReadValue]()
	/// Each way some read spells the property of a value, its type unwrapped: `any Service` and `Service` are one value.
	private(set) var spellings = [Property]()

	private struct Key: Hashable {
		let record: ObjectIdentifier
		let isSendable: Bool
		/// A root another root builds has a body of its own as the root it is, which constructs nothing.
		let isRoot: Bool
	}

	private var indexByKey = [Key: Int32]()
	private struct Spelling: Hashable {
		let value: Int32
		let type: String
	}

	/// The labels the types of each loop of types declare: types that build one another, directly or through others.
	private var labelsByLoopOfTypes = [LoopLabels]()
	/// The types whose loop is settled, those in none among them.
	private var typesWithLoopSettled = Set<ObjectIdentifier>()
	/// The loop of types each type is in, by its place in `labelsByLoopOfTypes`; no entry for a type in none.
	private var loopByType = [ObjectIdentifier: Int]()
	private var indexByValue = [TypeBody.ReadValue: Int32]()
	private var indexBySpelling = [Spelling: Int32]()

	/// The labels the types of one loop of types declare: by label, the type that does, or `nil` where several do.
	private typealias LoopLabels = [String: ObjectIdentifier?]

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
	}

	/// Adds the bodies `world`'s root reaches that the module does not hold, and returns the index of the root's.
	mutating func add(rootOf world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames) throws -> Int {
		let first = bodies.count
		var pending = [(body: Int, declaration: DeclarationID)]()
		let root = index(of: world.rootDeclaration, in: world, isSendable: false, isRoot: true, pending: &pending)
		// What a body's construction throws ends the run, so no root reads a body left unsettled here.
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: world, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		settleReads(from: first)
		orderRows(from: first)
		findLabelsLoopsDeclareAgain(from: first)
		for index in first..<bodies.count {
			listUsesOfRows(ofBody: index)
		}
		markLoopMembersMadeInSendableFunctions(from: first)
		markCaptures(from: first)
		return root
	}

	private mutating func index(of declaration: DeclarationID, in world: TypeFactsGraph, isSendable: Bool, isRoot: Bool, pending: inout [(body: Int, declaration: DeclarationID)]) -> Int {
		let scope = world.scope(of: declaration)
		let key = Key(record: ObjectIdentifier(scope.identity), isSendable: isSendable, isRoot: isRoot)
		if let index = indexByKey[key] {
			return Int(index)
		} else {
			let index = bodies.count
			indexByKey[key] = Int32(index)
			// The body holds the scope, so no other record takes the address its key names.
			bodies.append(TypeBody(scope: scope, isSendable: isSendable, isRoot: isRoot))
			pending.append((index, declaration))
			return index
		}
	}

	/// A read of `property`, made at `spot` for the type's dependency at the position `dependency`.
	private mutating func read(_ property: Property, onlyIfAvailable: Bool, at spot: Int, for dependency: Int32) -> TypeBody.Read {
		let unwrapped = property.asUnwrappedProperty
		let value = TypeBody.ReadValue(property: unwrapped, acceptsOptional: onlyIfAvailable || property.typeDescription.isOptional)
		let valueIndex = indexByValue[value] ?? Int32(values.count)
		if Int(valueIndex) == values.count {
			indexByValue[value] = valueIndex
			values.append(value)
		}
		let spelling = Spelling(value: valueIndex, type: unwrapped.typeDescription.asSource)
		let spellingIndex = indexBySpelling[spelling] ?? Int32(spellings.count)
		if Int(spellingIndex) == spellings.count {
			indexBySpelling[spelling] = spellingIndex
			spellings.append(unwrapped)
		}
		return TypeBody.Read(spot: Int32(spot), value: valueIndex, spelling: spellingIndex, isRequired: !onlyIfAvailable, dependency: dependency)
	}

	// MARK: What a body binds, reads and calls

	private mutating func bind(_ index: Int, as declaration: DeclarationID, in world: TypeFactsGraph, declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: DeclarationID)]) throws {
		var body = bodies[index]
		let edges = Array(world.edges(from: declaration))
		let facts = Array(world.edgeFacts(from: declaration))
		let instantiable = body.scope.instantiable
		var references = [Property: String]()
		for case let .aliased(property, _, _, _, reference) in body.scope.propertiesToGenerate {
			references[property] = reference
		}
		var dependencyByLabel = [String: Int32]()
		for (position, dependency) in instantiable.dependencies.enumerated() {
			dependencyByLabel[dependency.property.label] = Int32(position)
		}
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		for edge in edges.indices.sorted(by: { (facts[$0].buildPosition, $0) < (facts[$1].buildPosition, $1) }) {
			let node = world.graph.nodes[Int(edges[edge])]
			guard let property = node.property, bound.insert(property).inserted, let dependency = dependencyByLabel[property.label] else { continue }
			let spot = Int32(body.items.count)
			var loop = facts[edge].loop
			if loop >= 0 {
				loop = firstMemberByLoop[loop] ?? spot
				firstMemberByLoop[facts[edge].loop] = loop
			}
			switch node.key.leaf {
			case .alias, .hole:
				// Only a library type's own tree holds an open place, which renames nothing, and no module with a library type
				// is built here.
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential, reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: edges[edge], in: world, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, pending: &pending)
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential), dependency: dependency, loop: loop))
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called)))
				body.buildsThroughMismatchedErasedInstantiator = body.buildsThroughMismatchedErasedInstantiator || ErasedInstantiatorForwardedPropertiesMismatchError(
					property: property,
					declarationLocation: nil,
					parent: instantiable.concreteInstantiable,
					builtInstantiable: node.scope.instantiable,
					declaringModuleNames: [],
					declaredTypeNames: declaredTypeNames,
				) != nil
			}
		}
		var lastMemberByLoop = [Int32: Int]()
		for (spot, item) in body.items.enumerated() where item.loop >= 0 {
			if let last = lastMemberByLoop.updateValue(spot, forKey: item.loop) {
				body.items[last].nextInLoop = Int32(spot)
			}
		}
		if !body.isRoot, let initializer = instantiable.initializer {
			for (argument, dependency) in try initializer.createInitializerArguments(given: instantiable.dependencies) {
				guard case let .received(onlyIfAvailable) = dependency.source, let position = dependencyByLabel[dependency.property.label] else {
					body.arguments.append(.spelled(argument.spelled))
					continue
				}
				body.arguments.append(.read(label: argument.label.spelledAsArgumentLabel, read: Int32(body.reads.count)))
				body.reads.append(read(dependency.property, onlyIfAvailable: onlyIfAvailable, at: body.items.count, for: position))
			}
		}
		GenerationWork.record(1 + body.items.count + body.reads.count, by: .bindingTypeBodies)
		bodies[index] = body
	}

	// MARK: What a body reads from above

	/// Answers each read and each row of the bodies from `first` on, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required once and takes a more explicit
	/// spelling as often as its value has one, and each time asks every call of its body once.
	private mutating func settleReads(from first: Int) {
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count - first)
		var changedRows = [(body: Int, row: Int32)]()
		for index in first..<bodies.count {
			for (item, bound) in bodies[index].items.enumerated() {
				unsettled[index - first].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index - first].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			bodies[index].ownNames = Set(unsettled[index - first].bindingsByLabel.keys)
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				if Int(called.body) >= first {
					unsettled[Int(called.body) - first].callers.append((index, call))
				}
			}
		}
		var lookUps = 0
		func row(of value: Int32, isRequired: Bool, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index - first].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index - first].rowByValue[value] = row
				bodies[index].rows.append(TypeBody.Row(value: value, spelling: spelling, isRequired: isRequired))
				changedRows.append((index, row))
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
				changedRows.append((index, row))
			}
			return row
		}
		func answer(_ value: Int32, at spot: Int32, isRequired: Bool, spelledAs spelling: Int32, in index: Int) -> (TypeBody.Answer, ReadForm) {
			lookUps += 1
			let (answer, form) = lookUp(values[Int(value)], at: spot, isRequired: isRequired, in: bodies[index], bindings: unsettled[index - first].bindingsByLabel)
			guard let answer else {
				return (.row(row(of: value, isRequired: isRequired, spelledAs: spelling, in: index)), [])
			}
			bodies[index].readsBeforeBound = bodies[index].readsBeforeBound || answer == .notBoundYet
			return (answer, form)
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let (answer, form) = answer(called.value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, spelledAs: called.spelling, in: index)
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		for index in first..<bodies.count {
			for read in bodies[index].reads.indices {
				let made = bodies[index].reads[read]
				let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, spelledAs: made.spelling, in: index)
				bodies[index].reads[read].answer = answer
				bodies[index].reads[read].form = form
			}
			// A body an earlier root added has its rows already.
			for call in bodies[index].calls.indices {
				let called = Int(bodies[index].calls[call].body)
				guard called < first else { continue }
				for row in bodies[called].rows.indices {
					hand(row: Int32(row), ofBody: called, atCall: call, of: index)
				}
			}
		}
		while let (body, row) = changedRows.popLast() {
			for (caller, call) in unsettled[body - first].callers {
				hand(row: row, ofBody: body, atCall: call, of: caller)
			}
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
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
				guard let form = Self.form(of: value, givenBy: body.forwarded[Int(position)]) else { continue }
				return (.forwarded(position), form)
			}
		}
		return (nil, [])
	}

	/// The form `declared` gives `value` in, or `nil` where it does not give it.
	private static func form(of value: TypeBody.ReadValue, givenBy declared: Property) -> ReadForm? {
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
			}
		}
		bodies[index].rowReads = readsByRow.flatMap(\.self)
		bodies[index].rowReadStarts = readsByRow.reduce(into: [Int32(0)]) { starts, reads in
			starts.append(starts[starts.count - 1] + Int32(reads.count))
		}
	}

	/// Orders the rows of each body as its function takes them, by one rule for every function: what the type itself
	/// receives, in the order it declares it, then what each type it builds takes, in that type's order; a body in a loop of
	/// calls takes what its calls hand on by how near the reader is (`orderRows(ofLoop:)`). Only declarations decide it: the
	/// order a type declares its properties in. No label does, and neither does where a type stands in the source, the root that
	/// reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies added and what each call hands, and sorts them.
	private mutating func orderRows(from first: Int) {
		// A body an earlier root added calls none of these.
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies[first...].map { body in
			Set(body.calls.compactMap { $0.body < first ? nil : Int($0.body) - first })
		})
		var membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (index, loop) in loops.enumerated() {
			membersByLoop[loop].append(first + index)
			bodies[first + index].loopOfCalls = Int32(membersByLoop[loop][0])
		}
		// A loop's number is lower than that of every other that calls into it.
		var steps = 0
		for members in membersByLoop where !members.isEmpty {
			steps += orderRows(ofLoop: members)
		}
		GenerationWork.record(steps, by: .orderingRowsOfTypeBodies)
	}

	/// Orders the rows of bodies that call one another, or of the one body that is in no loop, and returns the work done.
	///
	/// A member takes what it reads itself, as its type declares the reads, then what its calls hand on, by how many calls of
	/// the loop away the nearest reader is: first what a member it calls directly reads itself and what a call that leaves the
	/// loop takes, however far beneath that call the reader is, then what is one call further, and so on. Of rows equally far,
	/// the one an earlier declared call hands on comes first, and what one call hands on keeps the order the called function
	/// takes it in. No type has two bodies in a loop: what a `@Sendable` body calls is `@Sendable`
	/// too, so no call leads back to the plain one.
	///
	/// Each step goes one call up from the rows the last one ordered, so each row a call of the loop hands on is met once.
	private mutating func orderRows(ofLoop members: [Int]) -> Int {
		var steps = 0
		var memberByBody = [Int: Int]()
		for (member, index) in members.enumerated() {
			memberByBody[index] = member
			bodies[index].rowsInParameterOrder = rowsReadByItself(index, steps: &steps)
		}
		// The calls of the loop that call each member: the calling member, the call, and its place as its type declares it.
		var callersByMember = [[(member: Int, call: Int, place: Int)]](repeating: [], count: members.count)
		// What the calls of each member hand on that the next step orders: the row, the call’s place, and the row’s place among
		// what the called function takes.
		var handedOn = [Int: [(row: Int32, place: Int, position: Int)]]()
		// How many rows of each member are ordered, and which of its rows are.
		var orderedCounts = [Int](repeating: 0, count: members.count)
		var isOrdered = members.map { index in
			var isOrdered = [Bool](repeating: false, count: bodies[index].rows.count)
			for row in bodies[index].rowsInParameterOrder {
				isOrdered[Int(row)] = true
			}
			return isOrdered
		}
		for (member, index) in members.enumerated() {
			for (place, call) in callsAsDeclared(of: index).enumerated() {
				steps += 1
				let called = Int(bodies[index].calls[call].body)
				if let calledMember = memberByBody[called] {
					callersByMember[calledMember].append((member, call, place))
				}
				// What a member takes is ordered step by step below.
				for (position, calledRow) in (memberByBody[called] == nil ? bodies[called].rowsInParameterOrder : []).enumerated() {
					steps += 1
					if case let .row(row) = bodies[index].calls[call].answers[Int(calledRow)], !isOrdered[member][Int(row)] {
						handedOn[member, default: []].append((row, place, position))
					}
				}
			}
		}
		var changed = Array(members.indices)
		while !changed.isEmpty {
			for called in changed {
				let rows = bodies[members[called]].rowsInParameterOrder
				for caller in callersByMember[called] {
					let answers = bodies[members[caller.member]].calls[caller.call].answers
					for position in orderedCounts[called]..<rows.count {
						steps += 1
						if case let .row(row) = answers[Int(rows[position])], !isOrdered[caller.member][Int(row)] {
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
			handedOn = [:]
		}
		return steps
	}

	/// The calls of the body `index`, in the order its type declares what they build.
	private func callsAsDeclared(of index: Int) -> [Int] {
		let body = bodies[index]
		return body.calls.indices.sorted { body.items[Int(body.calls[$0].spot)].dependency < body.items[Int(body.calls[$1].spot)].dependency }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads.
	private func rowsReadByItself(_ index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			steps += 1
			if case let .row(row) = read.answer, !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		return rows
	}

	// MARK: What a loop of types declares again

	/// Finds the rows of the bodies from `first` on whose label another type of the type's own loop declares
	/// (`TypeBody.Row.isDeclaredAgainInLoop`). A type's plain and `@Sendable` bodies are one type here: a loop entered
	/// outside every `@Sendable` function goes on inside one.
	///
	/// A type's first body decides its loop, since every type it reaches has a body then, and a later body of it builds the
	/// same types. The work grows with the calls, labels and rows of the bodies added.
	private mutating func findLabelsLoopsDeclareAgain(from first: Int) {
		var steps = 0
		var typeByRecord = [ObjectIdentifier: Int]()
		var firstBodies = [Int]()
		for index in first..<bodies.count {
			let record = ObjectIdentifier(bodies[index].scope.identity)
			if !typesWithLoopSettled.contains(record), typeByRecord[record] == nil {
				typeByRecord[record] = firstBodies.count
				firstBodies.append(index)
			}
		}
		let builtTypes = firstBodies.map { index in
			steps += 1 + bodies[index].calls.count
			return Set(bodies[index].calls.compactMap { typeByRecord[ObjectIdentifier(bodies[Int($0.body)].scope.identity)] })
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: builtTypes)
		var membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (type, loop) in loops.enumerated() {
			membersByLoop[loop].append(firstBodies[type])
			typesWithLoopSettled.insert(ObjectIdentifier(bodies[firstBodies[type]].scope.identity))
		}
		for members in membersByLoop where members.count > 1 {
			var labels = LoopLabels()
			for index in members {
				let record = ObjectIdentifier(bodies[index].scope.identity)
				loopByType[record] = labelsByLoopOfTypes.count
				steps += bodies[index].ownNames.count
				for label in bodies[index].ownNames {
					labels.updateValue(labels[label] == nil ? record : nil, forKey: label)
				}
			}
			labelsByLoopOfTypes.append(labels)
		}
		for index in first..<bodies.count {
			let record = ObjectIdentifier(bodies[index].scope.identity)
			guard let loop = loopByType[record] else { continue }
			for row in bodies[index].rows.indices {
				steps += 1
				let read = values[Int(bodies[index].rows[row].value)].property
				guard !read.propertyType.isNonSendableWrapper, let declaringType = labelsByLoopOfTypes[loop][read.label] else { continue }
				bodies[index].rows[row].isDeclaredAgainInLoop = declaringType != record
			}
		}
		GenerationWork.record(steps, by: .findingLabelsLoopsDeclareAgain)
	}

	// MARK: What `@Sendable` functions capture

	/// Finds the members of each loop of builders that a `@Sendable` function makes: each `Sendable` builder, and each mate
	/// one of them makes again.
	private mutating func markLoopMembersMadeInSendableFunctions(from first: Int) {
		for index in first..<bodies.count {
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
				bodies[index].calls[call].isInSendableFunction = body.items[Int(called.spot)].property.propertyType.isSendable || bodies[index].isMadeInSendableFunction(Int(called.spot))
			}
		}
	}

	/// Marks each row a `@Sendable` function captures the value of: one a call inside such a function hands on, and one
	/// whose value a body beneath captures.
	private mutating func markCaptures(from first: Int) {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count - first)
		var toVisit = [(body: Int, row: Int)]()
		func mark(_ answer: TypeBody.Answer, in index: Int) {
			guard case let .row(row) = answer, !bodies[index].rows[Int(row)].isCaptured else { return }
			bodies[index].rows[Int(row)].isCaptured = true
			toVisit.append((index, Int(row)))
		}
		for index in first..<bodies.count {
			for (call, called) in bodies[index].calls.enumerated() {
				if Int(called.body) >= first {
					callers[Int(called.body) - first].append((index, call))
				}
				for (row, answer) in called.answers.enumerated() where called.isInSendableFunction || Int(called.body) < first && bodies[Int(called.body)].rows[row].isCaptured {
					mark(answer, in: index)
				}
			}
			for read in bodies[index].reads where bodies[index].isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: index)
			}
		}
		while let (body, row) = toVisit.popLast() {
			for (caller, call) in callers[body - first] {
				mark(bodies[caller].calls[call].answers[row], in: caller)
			}
		}
	}
}

extension TypeBody {
	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
