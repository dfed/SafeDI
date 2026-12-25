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

/// What one root adds to the bodies of the types it builds (`TypeBodies`): which bodies it reaches, and, for each value a
/// body reads from above, whether this root's calls have it, in which form, and whether every call hands the same value of
/// the root's own.
///
/// The work and the memory grow with the functions the root writes and what each takes. Nothing here asks what a type
/// binds or what answers a read: the module holds both.
struct RootReads {
	/// A body the root reaches by a call of its function, by its place among them.
	struct Function {
		/// The body's index among the module's (`TypeBodies.bodies`).
		let body: Int
		/// The label the walk first reaches the body at, which names its function.
		let label: String
		/// The item of the root's whose construction first reaches the body, the first of its loop where it is in one: the
		/// function is declared before it.
		let firstRootItem: Int
		/// Where the function's rows start among the root's.
		let firstRow: Int
		/// The name the function is called by where the module declares it once, outside every root (`SharedFunction`): the
		/// root neither writes it nor reaches what it calls.
		let sharedName: String?
		/// Whether the forms of the function's rows are the module's, which no call of this root changes.
		let takesRowsAsShared: Bool
	}

	/// A function the module declares once, outside every root, which each root calls and none writes.
	struct SharedFunction {
		let name: String
		/// The form the function takes each of its body's rows in, whichever root calls it.
		let rows: [Row]
	}

	/// One row of a body the root reaches, as this root answers it.
	struct Row {
		/// The forms every call's value is in, joined.
		var form = ReadForm()
		var isCaptured = false
		/// Whether a closure that an `actor`’s initializer takes captures the value (`TypeBody.Row.isCapturedByActor`).
		var isCapturedByActor = false
		/// Whether the value is a level that the function takes as `sending` (`TypeBody.Row.isSentToActor`).
		var isSentToActor = false
		/// The value of the root's that every call hands, or one of the two below: the root's items, then what it forwards.
		var rootValue = Self.noValue
		/// No call was asked yet.
		static let noValue: Int32 = -1
		/// The calls hand different values, or one that is no value of the root's.
		static let severalValues: Int32 = -2

		var exists: Bool {
			form.contains(.exists)
		}

		/// Whether the function takes the `Sendable` wrapper because a `@Sendable` function captures it, or a closure that an
		/// `actor`’s initializer takes: with the plain one, Swift 6.2 reports "sending value of non-Sendable type '() -> Value'
		/// risks causing data races" in the Swift 6 language mode. Where some call has the plain wrapper as a declaration, it
		/// takes and captures that: its value stays lazy, and the compiler reports the capture.
		var isCapturedAsSendable: Bool {
			(isCaptured || isCapturedByActor) && !form.contains(.isDeclaredLazy)
		}

		/// The root's value the function captures in place of taking a parameter, counted as `rootValue` is.
		var capturedValue: Int?
		/// The member of a loop of builders that every call's value is, where a function that constructs an `actor` may make it.
		var origin = Origin.notAsked
		/// Whether a call hands a value that something else may hold too, and not one made for the call.
		var isHandedSharedValue = false
		/// Whether the function takes the value as `sending` (`markRowsSentToActors(of:)`).
		var isSending = false
		/// The member the function makes itself in place of taking a parameter (`findMembersMadeForActors()`).
		var madeMember: LoopMember?
		/// Whether the function only hands the value on to functions that make it themselves, or to none.
		var isUnneeded = false

		/// Whether the function makes the value itself.
		var isMade: Bool {
			madeMember != nil && !isUnneeded
		}

		/// Whether the function takes the value as a parameter.
		var isParameter: Bool {
			exists && capturedValue == nil && madeMember == nil && !isUnneeded
		}
	}

	/// What every call's value of a row is.
	enum Origin: Equatable {
		/// No call was asked yet.
		case notAsked
		/// The member of a loop of builders, made for the call or bound beside it.
		case member(LoopMember)
		/// The calls hand different values, or one that is no such member.
		case other
	}

	/// A member of a loop of builders: the function whose body binds the loop and the item's index in that body.
	struct LoopMember: Hashable {
		let function: Int
		let item: Int
	}

	/// Where a function is declared that can't stand among the root's own: in the function `function`, before its item `item`.
	struct Place: Equatable {
		let function: Int
		let item: Int
	}

	/// The bodies the root reaches, the root's own first, in the order a walk from the root first reaches them.
	private(set) var functions = [Function]()
	private(set) var rows = [Row]()
	/// The function each function is declared in, by the function's index: `nil` for one declared among the root's own.
	private(set) var places = [Place?]()
	/// The functions that aren’t `@Sendable` though their body asks for it (`leaveSendableOff`).
	private var functionsNotSendable = Set<Int>()

	private let bodies: [TypeBody]
	private let values: [TypeBody.ReadValue]
	private let functionByBody: [Int: Int]

	/// - Parameters:
	///   - root: The index of the root's body among the module's. A function the root declares captures a value that every call
	///     takes from one value of the root's, rather than taking it.
	///   - handsUnprovidedValues: Whether a type built in a `@Sendable` function gets the root's override of a value that the
	///     type declares and nothing provides (`TypeBody.ReadValue.isUnprovidedInSendableFunction`).
	///   - shared: The function the module declares for a body outside every root, where the root may call it.
	init(root: Int, in module: TypeBodies, handsUnprovidedValues: Bool = false, shared: (_ body: Int) -> SharedFunction? = { _ in nil }) {
		self.init(roots: [root], in: module, capturesRootValues: true, handsUnprovidedValues: handsUnprovidedValues, shared: shared)
	}

	/// The reads of every root of `module` together, whose rows are in every form some root's calls hand over.
	init(everyRootOf module: TypeBodies) {
		self.init(roots: module.roots, in: module, capturesRootValues: false, handsUnprovidedValues: false) { _ in nil }
	}

	/// What the functions the module declares once, for every root, hand one another (`TypeBody.isDeclaredOncePerModule`):
	/// none reads anything of a root. `nil` where the module declares none.
	init?(functionsDeclaredOnceIn module: TypeBodies) {
		let functions = module.bodies.indices.filter { module.bodies[$0].isDeclaredOncePerModule }
		guard !functions.isEmpty else { return nil }
		self.init(roots: functions, in: module, capturesRootValues: false, handsUnprovidedValues: false) { _ in nil }
	}

	private init(roots: [Int], in module: TypeBodies, capturesRootValues: Bool, handsUnprovidedValues: Bool, shared: (_ body: Int) -> SharedFunction?) {
		bodies = module.bodies
		values = module.values
		var functionByBody = [Int: Int]()
		var toVisit = roots.reversed().map { (body: $0, label: "", firstRootItem: 0) }
		var sharedRows = [(function: Int, rows: [Row])]()
		var rowCount = 0
		while let next = toVisit.popLast() {
			guard functionByBody[next.body] == nil else { continue }
			functionByBody[next.body] = functions.count
			let body = bodies[next.body]
			let isRoot = functions.isEmpty
			let shared = shared(next.body)
			if let shared {
				sharedRows.append((functions.count, shared.rows))
			}
			functions.append(Function(body: next.body, label: next.label, firstRootItem: next.firstRootItem, firstRow: rowCount, sharedName: isRoot ? nil : shared?.name, takesRowsAsShared: shared != nil))
			rowCount += body.rows.count
			guard isRoot || shared == nil else { continue }
			for call in body.calls.reversed() where !call.isInPlace {
				let item = body.items[Int(call.spot)]
				let firstRootItem = isRoot ? Int(item.loop >= 0 ? item.loop : call.spot) : next.firstRootItem
				toVisit.append((Int(call.body), item.property.label, firstRootItem))
			}
		}
		self.functionByBody = functionByBody
		places = [Place?](repeating: nil, count: functions.count)
		rows = [Row](repeating: Row(), count: rowCount)
		for function in functions {
			for (row, held) in bodies[function.body].rows.enumerated() {
				rows[function.firstRow + row].isCaptured = held.isCaptured
				rows[function.firstRow + row].isCapturedByActor = held.isCapturedByActor
				rows[function.firstRow + row].isSentToActor = held.isSentToActor
			}
		}
		for (function, shared) in sharedRows {
			rows.replaceSubrange(functions[function].firstRow..<(functions[function].firstRow + shared.count), with: shared)
		}
		answerRows(handsUnprovidedValues: handsUnprovidedValues)
		if capturesRootValues {
			findMembersMadeForActors()
			findRootValues()
		}
		GenerationWork.record(functions.count + rowSteps, by: .settlingReadsOfRoot)
	}

	private var rowSteps = 0

	/// The function that builds the body of index `body`, which the root reaches.
	func function(ofBody body: Int32) -> Int {
		functionByBody[Int(body)] ?? 0
	}

	/// Whether the root reaches the body of index `body`.
	func reaches(body: Int32) -> Bool {
		functionByBody[Int(body)] != nil
	}

	/// Where the root's answer to what `call`, of the function `caller`, hands its closure as the row `row` is.
	func index(ofRow row: Int32, handedByCallAt call: Int32, of caller: Int) -> Int {
		let level = bodies[Int(bodies[functions[caller].body].calls[Int(call)].body)]
		return index(ofRow: row, in: function(ofBody: level.placeBuilder))
	}

	/// Where the root's answer to the row `row` of the function `function` is.
	func index(ofRow row: Int32, in function: Int) -> Int {
		functions[function].firstRow + Int(row)
	}

	/// The form a read answered by `answer` finds its value in, where `form` is the form the body itself gives it in.
	func form(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> ReadForm {
		let above: Row
		switch answer {
		case let .row(row):
			above = rows[index(ofRow: row, in: function)]
		case let .handed(call, row):
			above = rows[index(ofRow: row, handedByCallAt: call, of: function)]
		case .item, .made, .forwarded, .field, .level, .nothing, .notBoundYet:
			return form
		}
		guard above.exists else { return [] }
		// The row is a lazy wrapper that the body's type declares, and the read takes its instance.
		guard !form.contains(.isLazy) else { return form }
		var form = above.form
		if above.isCapturedAsSendable {
			form.remove(.isNotSendableWrapper)
		}
		return form
	}

	/// The form `call` of the function `caller` hands the row `called`, which its own row `row` answers. A plain wrapper a
	/// library makes around a value it is handed is no declaration that could be made `Sendable`, so a row a `@Sendable`
	/// function captures takes its instance.
	private func form(handedBy call: TypeBody.Call, atRow row: Int, in caller: Int, to called: Int) -> ReadForm {
		let form = form(of: call.answers[row], given: call.forms[row], in: caller)
		guard case .field = call.answers[row], rows[called].isCaptured, form.isSuperset(of: [.isLazy, .isNotSendableWrapper]), !form.contains(.isDeclaredLazy) else { return form }
		return form.subtracting(.isLazy)
	}

	/// Visits every row of a function that the calls of its callers answer from a row of theirs, as the callers' rows
	/// change, from what the calls answer themselves. `answer` merges one call's answer into the called row and says whether
	/// that changed it.
	private mutating func settle(_ merge: (_ reads: inout RootReads, _ caller: Int, _ call: TypeBody.Call, _ row: Int, _ called: Int) -> Bool) {
		var changed = [(function: Int, row: Int)]()
		for (caller, function) in functions.enumerated() where function.sharedName == nil {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				guard !functions[called].takesRowsAsShared else { continue }
				for row in call.answers.indices {
					rowSteps += 1
					if merge(&self, caller, call, row, functions[called].firstRow + row) {
						changed.append((called, row))
					}
				}
			}
		}
		while let (caller, row) = changed.popLast() {
			let body = bodies[functions[caller].body]
			for use in body.uses(ofRow: row) {
				rowSteps += 1
				let call = body.calls[Int(use.call)]
				guard !call.isInPlace else { continue }
				let called = function(ofBody: call.body)
				guard !functions[called].takesRowsAsShared else { continue }
				if merge(&self, caller, call, Int(use.row), functions[called].firstRow + Int(use.row)) {
					changed.append((called, Int(use.row)))
				}
			}
			guard row < body.handedUses.count else { continue }
			// A caller another root alone reaches, by a copy of the level's callers, is none of this root's.
			for use in body.handedUses[row] {
				rowSteps += 1
				guard let caller = functionByBody[Int(use.body)] else { continue }
				let call = bodies[Int(use.body)].calls[Int(use.call)]
				let called = function(ofBody: call.body)
				if merge(&self, caller, call, Int(use.row), functions[called].firstRow + Int(use.row)) {
					changed.append((called, Int(use.row)))
				}
			}
		}
	}

	/// Joins, for each row, the forms its calls' values are in.
	private mutating func answerRows(handsUnprovidedValues: Bool) {
		settle { reads, caller, call, row, called in
			let held = reads.bodies[Int(call.body)].rows[row]
			let value = reads.values[Int(held.value)]
			guard handsUnprovidedValues || !value.isUnprovidedInSendableFunction else { return false }
			// Whether a wrapper is `Sendable` is asked once every row knows whether a wrapper holds it.
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called).subtracting(.isNotSendableWrapper)
			guard !reads.rows[called].form.isSuperset(of: form) else { return false }
			reads.rows[called].form.formUnion(form)
			return true
		}
		// A parameter read only if available is declared optional, so what it hands on may be `nil`.
		for function in functions where !function.takesRowsAsShared {
			for (row, held) in bodies[function.body].rows.enumerated() where values[Int(held.value)].acceptsOptional && rows[function.firstRow + row].form.intersection([.exists, .isLazy]) == .exists {
				rows[function.firstRow + row].form.insert(.mayBeNil)
			}
		}
		guard rows.contains(where: { $0.form.contains(.isLazy) }) else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, !reads.rows[called].form.contains(.mayBeNil) else { return false }
			// A call without the value hands `nil`.
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called)
			guard form.contains(.mayBeNil) || !form.contains(.exists) else { return false }
			reads.rows[called].form.insert(.mayBeNil)
			return true
		}
		settle { reads, caller, call, row, called in
			guard reads.rows[called].form.contains(.isLazy), !reads.rows[called].form.contains(.isNotSendableWrapper) else { return false }
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called)
			guard form.contains(.exists), !form.contains(.isLazy) || form.contains(.isNotSendableWrapper) else { return false }
			reads.rows[called].form.insert(.isNotSendableWrapper)
			return true
		}
	}

	/// Whether some `@Sendable` function would capture a wrapper that is not `Sendable`: a builder or a lazy wrapper it reads
	/// itself, or a `LazilyInstantiated` it reads the instance of, which would be made before anything reads it. The build of
	/// a root that calls no shared function refuses it (`RootCaptures`).
	func mayCaptureNonSendableWrapper() -> Bool {
		for (caller, function) in functions.enumerated() {
			let body = bodies[function.body]
			for (row, held) in body.rows.enumerated() {
				let answer = rows[function.firstRow + row]
				if answer.exists, answer.isCaptured, values[Int(held.value)].property.propertyType.isNonSendableWrapper {
					return true
				}
			}
			for call in body.calls {
				let firstRow = call.isInPlace ? nil : functions[self.function(ofBody: call.body)].firstRow
				for (row, answer) in call.answers.enumerated() {
					let isCapturedBeneath = firstRow.map { rows[$0 + row].isCaptured && rows[$0 + row].form.contains(.isLazy) } ?? bodies[Int(call.body)].rows[row].isCaptured
					let isWrapper = values[Int(bodies[Int(call.body)].rows[row].value)].property.propertyType.isNonSendableWrapper
					let form = form(of: answer, given: call.forms[row], in: caller)
					if call.isInSendableFunction, isWrapper, form.contains(.exists) {
						return true
					} else if form.contains(.isDeclaredLazy), call.isInSendableFunction || isCapturedBeneath {
						return true
					}
				}
			}
		}
		return false
	}

	/// Finds the rows whose value every call takes from one value of the root's, which the function captures in place of
	/// taking. Which value it is follows from what answers each call, never from a label. The function is declared after the
	/// value, so each of its calls is too, and no name of its own hides the value's: the root declares every function itself,
	/// so no other scope stands between them.
	private mutating func findRootValues() {
		let root = bodies[functions[0].body]
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, reads.rows[called].rootValue != Row.severalValues else { return false }
			let value: Int32
			switch call.answers[row] {
			case let .item(index):
				value = caller == 0 ? index : Row.severalValues
			case let .forwarded(position):
				value = caller == 0 ? Int32(root.items.count) + position : Row.severalValues
			case let .row(above):
				let above = reads.rows[reads.index(ofRow: above, in: caller)]
				// What a shared function takes is no value it makes, and a caller that has no value hands `nil`.
				value = above.exists && caller != 0 ? above.rootValue : Row.severalValues
			case .made, .nothing, .field, .handed, .level, .notBoundYet:
				value = Row.severalValues
			}
			guard value != Row.noValue, value != reads.rows[called].rootValue else { return false }
			reads.rows[called].rootValue = reads.rows[called].rootValue == Row.noValue ? value : Row.severalValues
			return true
		}
		let namesOfItems = root.forwarded.isEmpty ? [] : Set(root.items.map { root.name(of: $0.property) })
		for function in functions.dropFirst() where function.sharedName == nil {
			let body = bodies[function.body]
			// A level's function hands its closure what the closure reads.
			if case .placeBuilder = body.kind {
				continue
			}
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootValue >= 0 {
				let value = Int(rows[row].rootValue)
				let isForwarded = value >= root.items.count
				let property = isForwarded ? root.forwarded[value - root.items.count] : root.items[value].property
				let name = isForwarded ? root.name(ofForwarded: property, isHandedOn: true) : root.nameHandedOn(of: property)
				guard rows[row].madeMember == nil, isForwarded ? !namesOfItems.contains(name) : value < function.firstRootItem, !body.ownNames.contains(name), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedValue = value
			}
		}
	}

	// MARK: Builders a function makes itself

	/// Finds the builders of a loop that a function which constructs an `actor` makes itself, as its first
	/// statements, in place of taking them as parameters.
	///
	/// Swift takes away what the initializer of an `actor` is handed, and with it all it was built of, unless that is
	/// `Sendable`. A function can give away what it made itself, and no plain parameter: Swift 6.2 reports "sending
	/// 'serviceBuilder' risks causing data races" in the Swift 6 language mode. SafeDI can't know what is `Sendable`, and making
	/// the value in the function asks for nothing: it is made as often and at the same moment as the caller would make it.
	///
	/// A function that makes a member of a loop another function binds is declared in that function, beside the loop, and so is
	/// each function that calls it.
	private mutating func findMembersMadeForActors() {
		let constructingActors = functions.indices.dropFirst().filter { bodies[functions[$0].body].handsValuesToActor }
		guard !constructingActors.isEmpty else { return }
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists else { return false }
			var isChanged = false
			let origin = reads.origin(of: call.answers[row], in: caller)
			if reads.rows[called].origin != .other, origin != .notAsked, origin != reads.rows[called].origin {
				reads.rows[called].origin = reads.rows[called].origin == .notAsked ? origin : .other
				isChanged = true
			}
			if !reads.rows[called].isHandedSharedValue, reads.isShared(call.answers[row], in: caller) {
				reads.rows[called].isHandedSharedValue = true
				isChanged = true
			}
			return isChanged
		}
		var membersMade = Set<LoopMember>()
		var makingRows = [(function: Int, row: Int, member: LoopMember)]()
		for index in constructingActors {
			let body = bodies[functions[index].body]
			for (row, held) in body.rows.enumerated() {
				let taken = functions[index].firstRow + row
				guard case let .member(member) = rows[taken].origin, values[Int(held.value)].property.propertyType.isNonSendableWrapper else { continue }
				rows[taken].madeMember = member
				membersMade.insert(member)
				makingRows.append((index, taken, member))
			}
		}
		markRowsSentToActors(of: constructingActors)
		guard !membersMade.isEmpty else { return }
		leaveOutUnneededRows(of: membersMade)
		var toDeclareInside = [(function: Int, place: Place)]()
		var notSendable = [(function: Int, binding: Int)]()
		for (index, row, member) in makingRows where !rows[row].isUnneeded {
			let binding = bodies[functions[member.function].body]
			if bodies[functions[index].body].isSendable, !binding.isMadeInSendableFunction(member.item) {
				notSendable.append((index, member.function))
			}
			if member.function > 0 {
				toDeclareInside.append((index, Place(function: member.function, item: Int(binding.items[member.item].loop))))
			}
		}
		guard !toDeclareInside.isEmpty else { return }
		var callers = [[Int]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls where !call.isInPlace {
				rowSteps += 1
				callers[self.function(ofBody: call.body)].append(caller)
			}
		}
		declareInside(toDeclareInside, callers: callers)
		leaveSendableOff(notSendable, callers: callers)
	}

	private func origin(of answer: TypeBody.Answer, in caller: Int) -> Origin {
		switch answer {
		case let .made(item):
			return .member(LoopMember(function: caller, item: Int(item)))
		case let .item(item):
			// What is bound beside the loop is one more builder of the member, which builds the same.
			return bodies[functions[caller].body].items[Int(item)].loop >= 0 ? .member(LoopMember(function: caller, item: Int(item))) : .other
		case let .row(row):
			let above = rows[index(ofRow: row, in: caller)]
			// A caller that has no value hands `nil`.
			return above.exists ? above.origin : .other
		case .forwarded, .field, .handed, .level, .nothing, .notBoundYet:
			return .other
		}
	}

	/// Whether something other than the call that `answer` answers may hold its value.
	private func isShared(_ answer: TypeBody.Answer, in caller: Int) -> Bool {
		switch answer {
		case .made, .nothing:
			false
		case let .row(row):
			rows[index(ofRow: row, in: caller)].isHandedSharedValue
		case .item, .forwarded, .field, .handed, .level, .notBoundYet:
			true
		}
	}

	/// Marks as `sending` each builder that calls make in loops of several types, so that no function can make it itself, and
	/// that the initializer of an `actor` takes, itself or in a builder or lazy value of the actor’s own, with each row above
	/// that hands it on.
	///
	/// Code with a plain parameter surely doesn’t compile there, and only a value made for the call can be handed to a
	/// `sending` parameter. Where the actor takes only something else built with the builder, such as another instance, plain
	/// code compiles if that is `Sendable`, which SafeDI can’t know, so the parameter stays plain.
	private mutating func markRowsSentToActors(of constructingActors: [Int]) {
		var toVisit = constructingActors.flatMap { index in
			let body = bodies[functions[index].body]
			return body.rows.indices.filter { row in
				let taken = rows[functions[index].firstRow + row]
				return taken.isParameter && !taken.isHandedSharedValue && values[Int(body.rows[row].value)].property.propertyType.isNonSendableWrapper && body.isRowTakenByActor[row]
			}.map { (function: index, row: Int32($0)) }
		}
		guard !toVisit.isEmpty else { return }
		var callers = [[(function: Int, call: Int)]](repeating: [], count: functions.count)
		for (caller, function) in functions.enumerated() {
			for (index, call) in bodies[function.body].calls.enumerated() where !call.isInPlace {
				rowSteps += 1
				callers[self.function(ofBody: call.body)].append((caller, index))
			}
		}
		while let (function, row) = toVisit.popLast() {
			let taken = index(ofRow: row, in: function)
			guard !rows[taken].isSending else { continue }
			rows[taken].isSending = true
			for (caller, call) in callers[function] {
				rowSteps += 1
				if case let .row(above) = bodies[functions[caller].body].calls[call].answers[Int(row)] {
					toVisit.append((caller, above))
				}
			}
		}
	}

	/// Marks each row of `members` that its function neither reads nor hands to a function that takes it, whether the function
	/// would take the member or make it: Swift warns about a constant nothing reads.
	private mutating func leaveOutUnneededRows(of members: Set<LoopMember>) {
		var handedBy = [Int: [Int]]()
		var needed = Set<Int>()
		var candidates = [Int]()
		for function in functions {
			let body = bodies[function.body]
			for row in body.rows.indices {
				let taken = function.firstRow + row
				guard case let .member(member) = rows[taken].origin, members.contains(member) else { continue }
				candidates.append(taken)
				if !body.reads(ofRow: row).isEmpty {
					needed.insert(taken)
				}
				for use in body.uses(ofRow: row) {
					rowSteps += 1
					let call = body.calls[Int(use.call)]
					if call.isInPlace {
						needed.insert(taken)
					} else {
						let called = index(ofRow: use.row, in: self.function(ofBody: call.body))
						if rows[called].exists, rows[called].madeMember == nil {
							handedBy[called, default: []].append(taken)
							if rows[called].origin != rows[taken].origin {
								needed.insert(taken)
							}
						}
					}
				}
			}
		}
		var toVisit = Array(needed)
		while let called = toVisit.popLast() {
			for taken in handedBy[called] ?? [] {
				rowSteps += 1
				if needed.insert(taken).inserted {
					toVisit.append(taken)
				}
			}
		}
		for taken in candidates where !needed.contains(taken) {
			rows[taken].isUnneeded = true
		}
	}

	/// Declares each function of `functionsAtPlaces` at its place, with every function that calls it.
	///
	/// All calls of such a function hand on the member the place's function binds, so that function stands on every way from
	/// the root to it, and to whatever calls it. Where a function has two such places, one is inside the other, and it stands
	/// in the inner.
	private mutating func declareInside(_ functionsAtPlaces: [(function: Int, place: Place)], callers: [[Int]]) {
		// The function each one stands in, directly or further out, or itself: a way to the outermost found so far.
		var outermost = Array(functions.indices)
		// The walk reaches the outer function first, so the inner places come first here, and the last of one function's.
		for (function, place) in functionsAtPlaces.sorted(by: { ($0.place.function, $0.place.item, $0.function) > ($1.place.function, $1.place.item, $1.function) }) {
			var toVisit = [function]
			while var next = toVisit.popLast() {
				rowSteps += 1
				// What stands in an inner function already stands wherever that one does.
				while outermost[next] != next {
					rowSteps += 1
					outermost[next] = outermost[outermost[next]]
					next = outermost[next]
				}
				guard next != place.function else { continue }
				places[next] = place
				outermost[next] = place.function
				toVisit += callers[next]
			}
		}
	}

	/// Leaves `@Sendable` off each function of `functions` and off those between it and the function that binds the member it
	/// makes: that function’s plain builders call them, never a `@Sendable` closure, and what makes the member isn’t
	/// `@Sendable` either.
	private mutating func leaveSendableOff(_ functions: [(function: Int, binding: Int)], callers: [[Int]]) {
		// What binds the outer member comes first: the walk to it passes every function the walk to an inner one does.
		for (function, binding) in functions.sorted(by: { ($0.binding, $0.function) < ($1.binding, $1.function) }) {
			var toVisit = [function]
			while let next = toVisit.popLast() {
				rowSteps += 1
				guard next != binding, functionsNotSendable.insert(next).inserted else { continue }
				toVisit += callers[next]
			}
		}
	}

	/// Whether the function of index `index` is declared `@Sendable`.
	func isSendable(function index: Int) -> Bool {
		bodies[functions[index].body].isSendable && !functionsNotSendable.contains(index)
	}
}
