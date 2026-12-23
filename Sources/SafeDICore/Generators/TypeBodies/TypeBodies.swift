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

import Foundation

/// The bodies of a module's types, each made once for the module and read by every root that reaches its type (`TypeBody`):
/// what each binds, what it reads from above, and what answers each read, settled for all of them together.
///
/// Made in the driver's serial phase from the module's declarations (`TypeFactsModuleDeclarations`), and dropped once the
/// roots' code is laid out from it.
struct TypeBodies: Sendable {
	/// - Throws: What an initializer's arguments throw.
	init(of declarations: TypeFactsModuleDeclarations, declaredTypeNames: DeclaredTypeNames) throws {
		var pending = [(body: Int, declaration: Int)]()
		for root in declarations.roots {
			roots.append(index(of: root, in: declarations, isSendable: false, isRoot: true, pending: &pending))
		}
		// The first root's bodies come first.
		pending.reverse()
		while let next = pending.popLast() {
			try bind(next.body, as: next.declaration, in: declarations, declaredTypeNames: declaredTypeNames, pending: &pending)
		}
		findLoopsOfCalls()
		settleReads()
		orderRows()
		listUsesOfRows()
		if ProcessInfo.processInfo.environment["TRIAL_STATS"] != nil {
			for body in bodies where body.isLoopValue {
				let members = bodies.filter { $0.loopValue == body.loopValue && !$0.isLoopValue }
				let entered = bodies.indices.filter { bodies[$0].loopValue == body.loopValue && isEnteredFromOutsideItsLoop.contains($0) }.count
				FileHandle.standardError.write(Data("LOOP members \(members.count) entries \(entered) shared \(body.rows.count) own \(members.map(\.rows.count).reduce(0, +))\n".utf8))
			}
		}
		markLoopMembersMadeInSendableFunctions()
		markCaptures()
	}

	/// The body of each root of the declarations, in their order.
	private(set) var roots = [Int]()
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
	}

	private mutating func index(of declaration: Int, in declarations: TypeFactsModuleDeclarations, isSendable: Bool, isRoot: Bool, pending: inout [(body: Int, declaration: Int)]) -> Int {
		let scope = declarations.graph.nodes[declaration].scope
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

	private mutating func bind(_ index: Int, as declaration: Int, in declarations: TypeFactsModuleDeclarations, declaredTypeNames: DeclaredTypeNames, pending: inout [(body: Int, declaration: Int)]) throws {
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
		var bound = Set<Property>()
		var firstMemberByLoop = [Int32: Int32]()
		for child in declarations.children(of: declaration) {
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
			case .alias, .hole:
				// Only a library type's own tree holds an open place, which renames nothing, and no module with a library type
				// is built here.
				guard let fulfilling = node.alias?.fulfillingProperty, let reference = references[property] else { continue }
				body.items.append(TypeBody.Item(property: property, kind: .alias(of: fulfilling, read: Int32(body.reads.count), isErased: node.key.erasedToConcreteExistential, reference: reference), dependency: dependency, loop: loop))
				body.reads.append(read(fulfilling, onlyIfAvailable: node.isOnlyIfAvailableAlias, at: Int(spot), for: dependency))
			case .none where node.scope.isUnavailableDependency:
				body.items.append(TypeBody.Item(property: property, kind: .unavailable, dependency: dependency, loop: -1))
			case .none:
				let called = self.index(of: child.declaration, in: declarations, isSendable: body.isSendable || property.propertyType.isSendable, isRoot: false, pending: &pending)
				body.items.append(TypeBody.Item(property: property, kind: .built(body: Int32(called), call: Int32(body.calls.count), isErased: node.key.erasedToConcreteExistential), dependency: dependency, loop: loop))
				body.calls.append(TypeBody.Call(spot: spot, body: Int32(called)))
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

	/// Answers each read and each row, and finds each body's rows: what it reads itself or
	/// hands a body it calls, and binds nowhere. A row is added once, turns required once and takes a more explicit
	/// spelling as often as its value has one, and each time asks every call of its body once.
	private mutating func settleReads() {
		var labelsBoundInLoop = [Int32: Set<String>]()
		var unsettled = [Unsettled](repeating: Unsettled(), count: bodies.count)
		var changedRows = [(body: Int, row: Int32)]()
		for index in bodies.indices {
			for (item, bound) in bodies[index].items.enumerated() {
				unsettled[index].bindingsByLabel[bound.property.label, default: []].append(.item(Int32(item)))
			}
			for (position, property) in bodies[index].forwarded.enumerated() {
				unsettled[index].bindingsByLabel[property.label, default: []].append(.forwarded(Int32(position)))
			}
			bodies[index].ownNames = Set(unsettled[index].bindingsByLabel.keys)
			if bodies[index].loopValue >= 0 {
				labelsBoundInLoop[bodies[index].loopValue, default: []].formUnion(bodies[index].ownNames)
			}
			for (call, called) in bodies[index].calls.enumerated() {
				let isConstant = bodies[index].items[Int(called.spot)].property.propertyType.isConstant
				bodies[index].calls[call].isInPlace = isConstant && bodies[Int(called.body)].constructsConstantsInPlace
				unsettled[Int(called.body)].callers.append((index, call))
				if let loop = loopEntered(by: called, of: index) {
					unsettled[loop].callers.append((index, call))
				}
			}
		}
		var lookUps = 0
		func row(of value: Int32, isRequired: Bool, spelledAs spelling: Int32, in index: Int) -> Int32 {
			guard let row = unsettled[index].rowByValue[value] else {
				let row = Int32(bodies[index].rows.count)
				unsettled[index].rowByValue[value] = row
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
			let (answer, form) = lookUp(values[Int(value)], at: spot, in: bodies[index], bindings: unsettled[index].bindingsByLabel)
			guard let answer else {
				let loop = bodies[index].loopValue
				if loop >= 0, labelsBoundInLoop[loop]?.contains(values[Int(value)].property.label) != true {
					return (.loop(row(of: value, isRequired: isRequired, spelledAs: spelling, in: Int(loop))), [])
				}
				return (.row(row(of: value, isRequired: isRequired, spelledAs: spelling, in: index)), [])
			}
			return (answer, form)
		}
		func hand(row: Int32, ofBody body: Int, atCall call: Int, of index: Int) {
			let called = bodies[body].rows[Int(row)]
			let (answer, form) = answer(called.value, at: bodies[index].calls[call].spot, isRequired: called.isRequired, spelledAs: called.spelling, in: index)
			if bodies[body].isLoopValue {
				while bodies[index].calls[call].loopAnswers.count <= Int(row) {
					bodies[index].calls[call].loopAnswers.append(.nothing)
					bodies[index].calls[call].loopForms.append([])
				}
				bodies[index].calls[call].loopAnswers[Int(row)] = answer
				bodies[index].calls[call].loopForms[Int(row)] = form
				return
			}
			while bodies[index].calls[call].answers.count <= Int(row) {
				bodies[index].calls[call].answers.append(.nothing)
				bodies[index].calls[call].forms.append([])
			}
			bodies[index].calls[call].answers[Int(row)] = answer
			bodies[index].calls[call].forms[Int(row)] = form
		}
		for index in bodies.indices {
			for read in bodies[index].reads.indices {
				let made = bodies[index].reads[read]
				let (answer, form) = answer(made.value, at: made.spot, isRequired: made.isRequired, spelledAs: made.spelling, in: index)
				bodies[index].reads[read].answer = answer
				bodies[index].reads[read].form = form
			}
		}
		while let (body, row) = changedRows.popLast() {
			for (caller, call) in unsettled[body].callers {
				hand(row: row, ofBody: body, atCall: call, of: caller)
			}
		}
		GenerationWork.record(lookUps, by: .answeringReadsFromAbove)
	}

	/// What `value`, read at `spot` of `body`, finds there: `nil` where the body binds nothing that gives the value.
	private func lookUp(_ value: TypeBody.ReadValue, at spot: Int32, in body: TypeBody, bindings: [String: [Binding]]) -> (TypeBody.Answer?, ReadForm) {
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
					return (.nothing, [])
				}
			case let .forwarded(position):
				guard let form = Self.form(of: value, givenBy: body.forwarded[Int(position)]) else { continue }
				return (.forwarded(position), form)
			}
		}
		return (nil, [])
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

	/// Finds the loops of calls, and gives each a value its members hand each other.
	private mutating func findLoopsOfCalls() {
		let loops = ScopeGenerator.stronglyConnectedComponents(of: bodies.map { Set($0.calls.map { Int($0.body) }) })
		// A loop's number is lower than that of every other that calls into it.
		membersByLoop = [[Int]](repeating: [], count: loops.count)
		for (index, loop) in loops.enumerated() {
			membersByLoop[loop].append(index)
			bodies[index].loopOfCalls = Int32(membersByLoop[loop][0])
		}
		for members in membersByLoop where !members.isEmpty && (members.count > 1 || bodies[members[0]].calls.contains { Int($0.body) == members[0] }) {
			var value = TypeBody(ofLoopOf: bodies[members[0]])
			value.loopOfCalls = Int32(members[0])
			value.loopValue = Int32(bodies.count)
			for index in members {
				bodies[index].isInLoopOfCalls = true
				bodies[index].loopValue = Int32(bodies.count)
			}
			bodies.append(value)
		}
		for body in bodies {
			for call in body.calls where bodies[Int(call.body)].loopValue != body.loopValue {
				isEnteredFromOutsideItsLoop.insert(Int(call.body))
			}
		}
	}

	private var membersByLoop = [[Int]]()
	private var isEnteredFromOutsideItsLoop = Set<Int>()

	/// The value of the loop `call` of the body `index` enters, or `nil` where it stays in its loop or enters none.
	private func loopEntered(by call: TypeBody.Call, of index: Int) -> Int? {
		let loop = bodies[Int(call.body)].loopValue
		return loop >= 0 && loop != bodies[index].loopValue ? Int(loop) : nil
	}

	/// Lists, for each row, the calls that hand it on, in build order, and the reads it answers.
	private mutating func listUsesOfRows() {
		var uses = bodies.map { [[TypeBody.RowUse]](repeating: [], count: $0.rows.count) }
		var reads = bodies.map { [[TypeBody.RowRead]](repeating: [], count: $0.rows.count) }
		func above(_ answer: TypeBody.Answer, in index: Int) -> (body: Int, row: Int)? {
			switch answer {
			case let .row(row): (index, Int(row))
			case let .loop(row): (Int(bodies[index].loopValue), Int(row))
			case .item, .made, .forwarded, .nothing: nil
			}
		}
		for (index, body) in bodies.enumerated() {
			for (call, called) in body.calls.enumerated() {
				for row in bodies[Int(called.body)].rowsInParameterOrder {
					if let above = above(called.answers[Int(row)], in: index) {
						uses[above.body][above.row].append(TypeBody.RowUse(body: Int32(index), call: Int32(call), target: called.body, row: row))
					}
				}
				if let loop = loopEntered(by: called, of: index) {
					for row in bodies[loop].rowsInParameterOrder {
						if let above = above(called.loopAnswers[Int(row)], in: index) {
							uses[above.body][above.row].append(TypeBody.RowUse(body: Int32(index), call: Int32(call), target: Int32(loop), row: row))
						}
					}
				}
			}
			for (read, made) in body.reads.enumerated() {
				if let above = above(made.answer, in: index) {
					reads[above.body][above.row].append(TypeBody.RowRead(body: Int32(index), read: Int32(read)))
				}
			}
		}
		for index in bodies.indices {
			bodies[index].rowUses = uses[index].flatMap(\.self)
			bodies[index].rowUseStarts = uses[index].reduce(into: [Int32(0)]) { $0.append($0[$0.count - 1] + Int32($1.count)) }
			bodies[index].rowReads = reads[index].flatMap(\.self)
			bodies[index].rowReadStarts = reads[index].reduce(into: [Int32(0)]) { $0.append($0[$0.count - 1] + Int32($1.count)) }
		}
	}

	/// Whether the type of `body` builds itself again, directly or through others. A loop with a `Sendable` builder calls back
	/// only `@Sendable` functions, so the type’s `@Sendable` body is in it and its plain one is not.
	func isInLoop(typeOf body: TypeBody) -> Bool {
		body.isInLoopOfCalls || indexByKey[Key(record: ObjectIdentifier(body.scope.identity), isSendable: true, isRoot: false)].map { bodies[Int($0)].isInLoopOfCalls } ?? false
	}

	/// Orders the rows of each body as its function takes them, by one rule for every function: what the type itself
	/// receives, in the order it declares it, then what each type it builds takes, in that type's order, then what only a
	/// call that stays in the body's own loop of calls reads (`orderRows(ofLoop:)`). Only declarations decide it: the order
	/// a type declares its properties in. No label does, and neither does where a type stands in the source, the root that
	/// reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies and what each call hands, and sorts them.
	private mutating func orderRows() {
		var steps = 0
		for members in membersByLoop where !members.isEmpty {
			steps += orderRows(ofLoop: members)
			if bodies[members[0]].loopValue >= 0 {
				steps += orderRowsOfValue(ofLoop: members)
			}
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
		}
		return steps
	}

	/// Orders what a loop's value holds as the function of the member it is entered at would take it: nearest reader first,
	/// equally far ones by the order of calls.
	private mutating func orderRowsOfValue(ofLoop members: [Int]) -> Int {
		let loop = Int(bodies[members[0]].loopValue)
		var steps = 0
		var isListed = [Bool](repeating: false, count: bodies[loop].rows.count)
		var rows = [Int32]()
		var isVisited = Set<Int>()
		var toVisit = [members.first { isEnteredFromOutsideItsLoop.contains($0) } ?? members[0]]
		var next = 0
		while next < toVisit.count, rows.count < isListed.count {
			let index = toVisit[next]
			next += 1
			guard isVisited.insert(index).inserted else { continue }
			for case let .loop(row) in answersOutsideItsLoop(of: index, steps: &steps) where !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
			for call in callsAsDeclared(of: index) {
				let called = Int(bodies[index].calls[call].body)
				if Int(bodies[called].loopValue) == loop {
					steps += 1
					toVisit.append(called)
				}
			}
		}
		bodies[loop].rowsInParameterOrder = rows
		return steps
	}

	/// The calls of the body `index`, in the order its type declares what they build.
	private func callsAsDeclared(of index: Int) -> [Int] {
		let body = bodies[index]
		return body.calls.indices.sorted { body.items[Int(body.calls[$0].spot)].dependency < body.items[Int(body.calls[$1].spot)].dependency }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		var isListed = [Bool](repeating: false, count: bodies[index].rows.count)
		var rows = [Int32]()
		for case let .row(row) in answersOutsideItsLoop(of: index, steps: &steps) where !isListed[Int(row)] {
			isListed[Int(row)] = true
			rows.append(row)
		}
		return rows
	}

	private func answersOutsideItsLoop(of index: Int, steps: inout Int) -> [TypeBody.Answer] {
		let body = bodies[index]
		var answers = [TypeBody.Answer]()
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			steps += 1
			answers.append(read.answer)
		}
		for call in callsAsDeclared(of: index) {
			let called = bodies[Int(body.calls[call].body)]
			steps += 1
			guard called.loopOfCalls != body.loopOfCalls else { continue }
			for row in called.rowsInParameterOrder {
				steps += 1
				answers.append(body.calls[call].answers[Int(row)])
			}
			if called.loopValue >= 0 {
				for row in bodies[Int(called.loopValue)].rowsInParameterOrder {
					steps += 1
					answers.append(body.calls[call].loopAnswers[Int(row)])
				}
			}
		}
		return answers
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
					for case let .made(mate) in call.answers + call.loopAnswers {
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
	private mutating func markCaptures() {
		var callers = [[(body: Int, call: Int)]](repeating: [], count: bodies.count)
		var toVisit = [(body: Int, row: Int)]()
		func mark(_ answer: TypeBody.Answer, in index: Int) {
			let above: (body: Int, row: Int)
			switch answer {
			case let .row(row):
				above = (index, Int(row))
			case let .loop(row):
				above = (Int(bodies[index].loopValue), Int(row))
			case .item, .made, .forwarded, .nothing:
				return
			}
			guard !bodies[above.body].rows[above.row].isCaptured else { return }
			bodies[above.body].rows[above.row].isCaptured = true
			toVisit.append(above)
		}
		for index in bodies.indices {
			for (call, called) in bodies[index].calls.enumerated() {
				callers[Int(called.body)].append((index, call))
				let loop = loopEntered(by: called, of: index)
				if let loop {
					callers[loop].append((index, call))
				}
				if called.isInSendableFunction {
					called.answers.forEach { mark($0, in: index) }
					called.loopAnswers.forEach { mark($0, in: index) }
					let value = Int(bodies[index].loopValue)
					if value >= 0, bodies[Int(called.body)].loopValue == bodies[index].loopValue, !bodies[value].isCapturedInLoop {
						bodies[value].isCapturedInLoop = true
						bodies[value].rows.indices.forEach { mark(.loop(Int32($0)), in: index) }
					}
				}
			}
			for read in bodies[index].reads where bodies[index].isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: index)
			}
		}
		while let (body, row) = toVisit.popLast() {
			for (caller, call) in callers[body] {
				let called = bodies[caller].calls[call]
				mark(bodies[body].isLoopValue ? called.loopAnswers[row] : called.answers[row], in: caller)
			}
		}
	}
}

extension TypeBody {
	func isMadeInSendableFunction(_ item: Int) -> Bool {
		isMadeInSendableFunction.indices.contains(item) && isMadeInSendableFunction[item]
	}
}
