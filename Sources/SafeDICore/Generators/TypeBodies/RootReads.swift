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
	}

	/// The bodies the root reaches, the root's own first, in the order a walk from the root first reaches them.
	private(set) var functions = [Function]()
	private(set) var rows = [Row]()
	/// Whether a `@Sendable` function may capture a wrapper that is not `Sendable`, which the root's build refuses
	/// (`RootCaptures`).
	private(set) var mayCaptureNonSendableWrapper = false

	/// A field that a library hands at a member of one of its levels.
	private struct FieldOfLevel: Hashable {
		let body: Int
		let member: Int32
		let field: Int32
	}

	/// The fields whose value is a parameter of the library that every call of the root hands `nil`, as far as the answers found
	/// so far say. Empty until `leaveOutParametersThatEveryCallHandsNil()`.
	private var parametersHandedNil = Set<FieldOfLevel>()
	/// The parameters that each of the root's rows is handed to, by the row's index, and what each parameter answers.
	private var parametersByRow = [Int: [FieldOfLevel]]()
	private var usesByParameter = [FieldOfLevel: [(caller: Int, call: TypeBody.Call, row: Int)]]()

	private let bodies: [TypeBody]
	private let values: [TypeBody.ReadValue]
	private let functionByBody: [Int: Int]

	/// - Parameter root: The index of the root's body among the module's.
	init(root: Int, in module: TypeBodies) {
		self.init(from: [root], in: module)
	}

	/// What the functions the module declares once, for every root, hand one another (`TypeBody.isDeclaredOncePerModule`):
	/// none reads anything of a root. `nil` where the module declares none.
	init?(functionsDeclaredOnceIn module: TypeBodies) {
		let functions = module.bodies.indices.filter { module.bodies[$0].isDeclaredOncePerModule }
		guard !functions.isEmpty else { return nil }
		self.init(from: functions, in: module)
	}

	private init(from starts: [Int], in module: TypeBodies) {
		bodies = module.bodies
		values = module.values
		var functionByBody = [Int: Int]()
		var toVisit = starts.reversed().map { (body: $0, label: "", firstRootItem: 0) }
		var rowCount = 0
		while let next = toVisit.popLast() {
			guard functionByBody[next.body] == nil else { continue }
			functionByBody[next.body] = functions.count
			let body = bodies[next.body]
			functions.append(Function(body: next.body, label: next.label, firstRootItem: next.firstRootItem, firstRow: rowCount))
			rowCount += body.rows.count
			for call in body.calls.reversed() where !call.isInPlace {
				let item = body.items[Int(call.spot)]
				let firstRootItem = body.isRoot ? Int(item.loop >= 0 ? item.loop : call.spot) : next.firstRootItem
				toVisit.append((Int(call.body), item.property.label, firstRootItem))
			}
		}
		self.functionByBody = functionByBody
		rows = [Row](repeating: Row(), count: rowCount)
		for function in functions {
			for (row, held) in bodies[function.body].rows.enumerated() {
				rows[function.firstRow + row].isCaptured = held.isCaptured
				rows[function.firstRow + row].isCapturedByActor = held.isCapturedByActor
				rows[function.firstRow + row].isSentToActor = held.isSentToActor
			}
		}
		answerRows()
		mayCaptureNonSendableWrapper = findCapturesOfNonSendableWrappers()
		findRootValues()
		GenerationWork.record(functions.count + rowSteps, by: .settlingReadsOfRoot)
	}

	private var rowSteps = 0

	/// Answers the rows again, reading what a library hands its places of its own parameters as what the root's calls of the
	/// library hand it. A parameter only if available that every call hands `nil` is `nil` at each place too, so no function
	/// takes it or captures it. Asked only where a `@Sendable` function would capture a wrapper that is not `Sendable`.
	///
	/// A library whose own tree builds it again under a declaration of the label hands its places other values too, which is an
	/// error before any root is written (`boundByPassingUpSeam`). What a library hands that another library calls is read as a
	/// value that is always there. It visits each answer of the root's levels once, and for each parameter that a level reads
	/// the calls that hand the level on, as many as the root writes.
	mutating func leaveOutParametersThatEveryCallHandsNil() {
		let stepsBefore = rowSteps
		var callersByLevel = [Int: [Int]]()
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls {
				callersByLevel[Int(call.body), default: []].append(caller)
			}
		}
		var parametersByCaller = [Int: [String: TypeBody.Answer]]()
		var parametersVisited = Set<FieldOfLevel>()
		for (caller, function) in functions.enumerated() {
			let level = bodies[function.body]
			guard case let .level(key) = level.kind, !level.isDeclaredOncePerModule else { continue }
			for call in level.calls {
				for (row, answer) in call.answers.enumerated() {
					guard case let .field(member, field) = answer else { continue }
					let handed = level.members[Int(member)]
					guard handed.fieldsAreParameters[Int(field)] else { continue }
					let parameter = FieldOfLevel(body: function.body, member: member, field: field)
					if parametersVisited.insert(parameter).inserted,
					   let rows = rowsHanded(for: handed.fields[Int(field)].label, byCalls: callersByLevel[function.body] ?? [], of: key.seamType, parametersByCaller: &parametersByCaller)
					{
						parametersHandedNil.insert(parameter)
						for row in rows {
							parametersByRow[row, default: []].append(parameter)
						}
					}
					if !call.isInPlace, parametersHandedNil.contains(parameter) {
						usesByParameter[parameter, default: []].append((caller, call, row))
					}
				}
			}
		}
		guard !parametersHandedNil.isEmpty else { return }
		for row in rows.indices {
			rows[row].form = []
			rows[row].rootValue = Row.noValue
			rows[row].capturedValue = nil
		}
		answerRows()
		mayCaptureNonSendableWrapper = findCapturesOfNonSendableWrappers()
		findRootValues()
		GenerationWork.record(rowSteps - stepsBefore, by: .settlingReadsOfRoot)
	}

	/// Where the root's answers to what the functions `callers` hand the parameter `label` of `library`'s initializer are;
	/// `nil` where one of them is no call of that library, or always hands a value.
	private mutating func rowsHanded(for label: String, byCalls callers: [Int], of library: TypeDescription, parametersByCaller: inout [Int: [String: TypeBody.Answer]]) -> [Int]? {
		var rows = [Int]()
		for caller in callers {
			rowSteps += 1
			let body = bodies[functions[caller].body]
			guard case .libraryCall = body.kind, body.scope.instantiable.concreteInstantiable == library else { return nil }
			if parametersByCaller[caller] == nil {
				rowSteps += body.reads.count
				parametersByCaller[caller] = Dictionary(body.reads.map { (values[Int($0.value)].property.label, $0.answer) }, uniquingKeysWith: { first, _ in first })
			}
			guard case let .row(row) = parametersByCaller[caller]?[label] else { return nil }
			rows.append(index(ofRow: row, in: caller))
		}
		return rows
	}

	/// Whether some call of the root hands what `answer` finds in the function `function`, for a parameter that a library hands
	/// its places; `true` for every other answer.
	func isHandedToParameter(_ answer: TypeBody.Answer, in function: Int) -> Bool {
		if case let .field(member, field) = answer {
			!parametersHandedNil.contains(FieldOfLevel(body: functions[function].body, member: member, field: field))
		} else {
			true
		}
	}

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
		case .field:
			return isHandedToParameter(answer, in: function) ? form : []
		case .item, .made, .forwarded, .level, .nothing, .notBoundYet:
			return form
		}
		guard above.exists else { return [] }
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
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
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
			for parameter in parametersByRow[functions[caller].firstRow + row] ?? [] where parametersHandedNil.remove(parameter) != nil {
				for use in usesByParameter[parameter] ?? [] {
					rowSteps += 1
					let called = function(ofBody: use.call.body)
					if merge(&self, use.caller, use.call, use.row, functions[called].firstRow + use.row) {
						changed.append((called, use.row))
					}
				}
			}
			for use in body.uses(ofRow: row) {
				rowSteps += 1
				let call = body.calls[Int(use.call)]
				guard !call.isInPlace else { continue }
				let called = function(ofBody: call.body)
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
	private mutating func answerRows() {
		settle { reads, caller, call, row, called in
			// Whether a wrapper is `Sendable` is asked once every row knows whether a wrapper holds it.
			let form = reads.form(handedBy: call, atRow: row, in: caller, to: called).subtracting(.isNotSendableWrapper)
			guard !reads.rows[called].form.isSuperset(of: form) else { return false }
			reads.rows[called].form.formUnion(form)
			return true
		}
		// A parameter read only if available is declared optional, so what it hands on may be `nil`.
		for function in functions {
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
	/// itself, or a `LazilyInstantiated` it reads the instance of, which would be made before anything reads it.
	private func findCapturesOfNonSendableWrappers() -> Bool {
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
	/// taking: the function is declared after the value, and no name of its own hides the value's.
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
				// A caller that has no value hands `nil`.
				value = above.exists ? above.rootValue : Row.severalValues
			case .made, .nothing, .field, .handed, .level, .notBoundYet:
				value = Row.severalValues
			}
			guard value != Row.noValue, value != reads.rows[called].rootValue else { return false }
			reads.rows[called].rootValue = reads.rows[called].rootValue == Row.noValue ? value : Row.severalValues
			return true
		}
		let namesOfItems = root.forwarded.isEmpty ? [] : Set(root.items.map(\.property.label))
		for function in functions.dropFirst() {
			let body = bodies[function.body]
			// A level's function hands its closure what the closure reads.
			if case .placeBuilder = body.kind {
				continue
			}
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootValue >= 0 {
				let value = Int(rows[row].rootValue)
				let isForwarded = value >= root.items.count
				let property = isForwarded ? root.forwarded[value - root.items.count] : root.items[value].property
				let name = isForwarded ? root.name(ofForwarded: property) : property.label
				guard isForwarded ? !namesOfItems.contains(name) : value < function.firstRootItem, !body.ownNames.contains(name), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedValue = value
			}
		}
	}
}
