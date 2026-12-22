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
			return declared.propertyType.isSendable ? [.exists, .isCapturable] : [.exists, .isCapturable, .isNotSendableWrapper]
		} else if value.acceptsOptional, type.isOptional, declared.asUnwrappedProperty.typeDescription == value.property.typeDescription {
			return [.exists, .isCapturable, .mayBeNil, .isNotSendableWrapper]
		} else {
			// A wrapper that may be `nil`, or whose instance may be, is received only as the wrapper.
			guard type.lazilyInstantiatedInstanceType == value.property.typeDescription else { return nil }
			return declared.propertyType.isSendable ? [.exists, .isLazy, .isCapturable] : [.exists, .isLazy, .isDeclaredLazy, .isNotSendableWrapper]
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

	/// Orders the rows of each body as its function takes them, by one rule for every function: in the order a walk from it
	/// meets them, what the type itself receives, in the order it declares it, then what each type it builds takes, in the
	/// order it declares them, going into the types of its own loop of calls as that walk meets them (`orderRows(ofLoop:)`),
	/// where a read beneath a type that declares the label again is that type's. Only declarations
	/// decide it: the order a type declares its properties in. No label does, and neither does where a type stands in the
	/// source, the root that reaches the types first, or the place it enters a loop at.
	///
	/// The work grows with the reads and calls of the bodies added and what each call hands, and sorts them, and for each
	/// member of a loop with the members a walk from it enters before it has met its rows, and once more for each value a
	/// declaration on the way answers: listed growth.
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
	/// A body that calls no member of its own loop takes its rows as `rowsReadOutsideItsLoop` lists them. A member of a loop
	/// takes them in the order a walk from it meets them (`rowsMetWalking(from:through:of:steps:)`): its own reads, then each
	/// call in the order its type declares what the call builds, going into a call of the loop where the walk meets it. A
	/// read counts only where the calls on the way hand it up, so a member is entered once, and again where a row answered
	/// on the way before is handed up now. So a function reads the instances it takes out of their wrappers in the order the
	/// types beneath it read them, wherever the types stand in the source. No type has two bodies in a loop: what a `@Sendable` body calls is `@Sendable`
	/// too, so no call leads back to the plain one.
	private mutating func orderRows(ofLoop members: [Int]) -> Int {
		var steps = 0
		var walked = [Int]()
		for index in members {
			if bodies[index].calls.contains(where: { bodies[Int($0.body)].loopOfCalls == bodies[index].loopOfCalls }) {
				walked.append(index)
			} else {
				bodies[index].rowsInParameterOrder = rowsReadOutsideItsLoop(by: index, steps: &steps)
			}
		}
		guard !walked.isEmpty else { return steps }
		// What each walked member meets in itself, once for the loop: the values of its own reads, then, for each call as
		// its type declares what the call builds, the values the call hands a body out of the loop, or the member of the
		// loop it goes into.
		var memberByBody = [Int: Int]()
		for (member, index) in walked.enumerated() {
			memberByBody[index] = member
		}
		var sequences = [[Met]]()
		for index in walked {
			let body = bodies[index]
			var sequence = [Met]()
			for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
				if case let .row(row) = read.answer {
					sequence.append(.value(body.rows[Int(row)].value))
				}
			}
			for call in callsAsDeclared(of: index) {
				let called = bodies[Int(body.calls[call].body)]
				if let member = memberByBody[Int(body.calls[call].body)] {
					// The values the call does not hand up from this member's rows: a declaration on the way answers them.
					var answeredOnTheWay = [Int32]()
					for (row, answer) in body.calls[call].answers.enumerated() {
						if case .row = answer {} else {
							answeredOnTheWay.append(called.rows[row].value)
						}
					}
					steps += body.calls[call].answers.count
					sequence.append(.member(member, answeredOnTheWay: answeredOnTheWay))
				} else if called.loopOfCalls != body.loopOfCalls {
					for row in called.rowsInParameterOrder {
						if case let .row(above) = body.calls[call].answers[Int(row)] {
							sequence.append(.value(body.rows[Int(above)].value))
						}
					}
				}
			}
			steps += body.reads.count + body.calls.count + sequence.count
			sequences.append(sequence)
		}
		// Each walk reads the order the others make of no member: it goes into every member of the loop it meets.
		for (member, index) in walked.enumerated() {
			bodies[index].rowsInParameterOrder = rowsMetWalking(from: member, through: sequences, of: walked, steps: &steps)
		}
		return steps
	}

	/// What a walk of a loop meets in a member: a value it reads from above, or another walked member it goes into.
	private enum Met {
		case value(Int32)
		case member(Int, answeredOnTheWay: [Int32])
	}

	/// The rows of `members[first]`, a member of a loop, in the order a walk from it meets them: a read a member the walk
	/// enters makes is the row of `members[first]` with its value only where every call on the way hands that row up, and
	/// not a declaration on the way that answers the same label. A member is entered again where a row that was answered on
	/// the way at each earlier entry is handed up this time, which it can meet only then.
	///
	/// The walk stops once it has met every row, so it grows with the members it enters before then and what they meet,
	/// and with the rows a declaration on the way answers: a member is entered once, and again at most once for each such
	/// row, and each entry tests the rows by words of 64.
	private func rowsMetWalking(from first: Int, through sequences: [[Met]], of members: [Int], steps: inout Int) -> [Int32] {
		let rowCount = bodies[members[first]].rows.count
		var rowByValue = [Int32: Int32]()
		for (row, made) in bodies[members[first]].rows.enumerated() {
			rowByValue[made.value] = Int32(row)
		}
		let wordCount = (rowCount + 63) / 64
		func bit(_ row: Int32) -> (word: Int, mask: UInt64) {
			(Int(row) / 64, 1 << UInt64(Int(row) % 64))
		}
		var met = [UInt64](repeating: 0, count: wordCount)
		var rows = [Int32]()
		// How many calls on the walk's path answer each row on the way, and the rows at least one does: made at the first
		// call that answers a row, so that a loop without one does no more work.
		var answeringCalls = [Int32]()
		var answered = [UInt64]()
		var answeredRowCount = 0
		// For each member entered, the rows not met that were answered on the way at every entry so far: none, where no
		// call on the way answered a row.
		var answeredAtEveryEntry = [first: [UInt64]()]
		func leave(_ answeredRows: [Int32]) {
			steps += answeredRows.count
			for row in answeredRows {
				answeringCalls[Int(row)] -= 1
				if answeringCalls[Int(row)] == 0 {
					let (word, mask) = bit(row)
					answered[word] &= ~mask
					answeredRowCount -= 1
				}
			}
		}
		var stack = [(member: first, next: 0, answeredRows: [Int32]())]
		while rows.count < rowCount, let frame = stack.last {
			let sequence = sequences[frame.member]
			guard frame.next < sequence.count else {
				leave(frame.answeredRows)
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].next += 1
			steps += 1
			switch sequence[frame.next] {
			case let .value(value):
				if let row = rowByValue[value] {
					let (word, mask) = bit(row)
					if met[word] & mask == 0, answeredRowCount == 0 || answered[word] & mask == 0 {
						met[word] |= mask
						rows.append(row)
					}
				}
			case let .member(member, answeredOnTheWay):
				let answeredRows = answeredOnTheWay.compactMap { rowByValue[$0] }
				steps += answeredOnTheWay.count
				if !answeredRows.isEmpty, answeringCalls.isEmpty {
					answeringCalls = [Int32](repeating: 0, count: rowCount)
					answered = [UInt64](repeating: 0, count: wordCount)
					steps += rowCount + wordCount
				}
				for row in answeredRows {
					answeringCalls[Int(row)] += 1
					if answeringCalls[Int(row)] == 1 {
						let (word, mask) = bit(row)
						answered[word] |= mask
						answeredRowCount += 1
					}
				}
				let isEntered: Bool
				if let earlier = answeredAtEveryEntry[member] {
					steps += earlier.count
					isEntered = earlier.indices.contains { earlier[$0] & ~answered[$0] & ~met[$0] != 0 }
				} else {
					isEntered = true
				}
				if isEntered {
					let earlier = answeredAtEveryEntry[member]
					if answeredRowCount == 0 || earlier?.isEmpty == true {
						answeredAtEveryEntry[member] = []
					} else {
						steps += wordCount
						answeredAtEveryEntry[member] = answered.indices.map { word in answered[word] & ~met[word] & (earlier?[word] ?? ~0) }
					}
					stack.append((member, 0, answeredRows))
				} else {
					leave(answeredRows)
				}
			}
		}
		steps += rowCount
		// Each row is what a read or a call out of the loop takes in a member that some path hands it up to, so the walk
		// meets every row and nothing is added here; the list stays whole if a row were missed.
		return rows + (0..<Int32(rowCount)).filter { met[bit($0).word] & bit($0).mask == 0 }
	}

	/// The calls of the body `index`, in the order its type declares what they build.
	private func callsAsDeclared(of index: Int) -> [Int] {
		let body = bodies[index]
		return body.calls.indices.sorted { body.items[Int(body.calls[$0].spot)].dependency < body.items[Int(body.calls[$1].spot)].dependency }
	}

	/// The rows the body `index` reads itself, in the order its type declares the reads, then those its calls out of its
	/// loop take, in the order its type declares what they build and each in the order of the type it builds.
	private func rowsReadOutsideItsLoop(by index: Int, steps: inout Int) -> [Int32] {
		let body = bodies[index]
		var isListed = [Bool](repeating: false, count: body.rows.count)
		var rows = [Int32]()
		func list(_ answer: TypeBody.Answer) {
			steps += 1
			if case let .row(row) = answer, !isListed[Int(row)] {
				isListed[Int(row)] = true
				rows.append(row)
			}
		}
		for read in body.reads.sorted(by: { $0.dependency < $1.dependency }) {
			list(read.answer)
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
