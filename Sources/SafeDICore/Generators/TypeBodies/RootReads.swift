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
		/// The value of the root's that every call hands, or one of the two below: the root's items, then what it forwards.
		var rootValue = Self.noValue
		/// No call was asked yet.
		static let noValue: Int32 = -1
		/// The calls hand different values, or one that is no value of the root's.
		static let severalValues: Int32 = -2

		var exists: Bool {
			form.contains(.exists)
		}

		/// Whether the function takes the `Sendable` wrapper because a `@Sendable` function captures it. Where some call has the
		/// plain one, it takes and captures that: its value stays lazy, and the compiler reports the capture.
		var isCapturedAsSendable: Bool {
			isCaptured && !form.contains(.isDeclaredLazy)
		}

		/// The root's value the function captures in place of taking a parameter, counted as `rootValue` is.
		var capturedValue: Int?
		/// The item of the function that would bind the captured value again, under the same name and type: it is not written, and
		/// what reads it reads the root's value.
		var itemStoodInFor: Int32?
	}

	/// The bodies the root reaches, the root's own first, in the order a walk from the root first reaches them.
	private(set) var functions = [Function]()
	private(set) var rows = [Row]()

	private let bodies: [TypeBody]
	private let values: [TypeBody.ReadValue]
	private let functionByBody: [Int: Int]
	/// Whether the `@Sendable` functions of the root are handed what nothing provides, but for `overridesReceived`.
	private let handsUnprovidedValues: Bool
	private let overridesReceived: Set<Property>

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
		self.handsUnprovidedValues = handsUnprovidedValues
		overridesReceived = handsUnprovidedValues ? module.overridesReceived(fromRoot: module.bodies[roots[0]]) : []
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
		rows = [Row](repeating: Row(), count: rowCount)
		for function in functions {
			for (row, held) in bodies[function.body].rows.enumerated() {
				rows[function.firstRow + row].isCaptured = held.isCaptured
			}
		}
		for (function, shared) in sharedRows {
			rows.replaceSubrange(functions[function].firstRow..<(functions[function].firstRow + shared.count), with: shared)
		}
		answerRows()
		if capturesRootValues {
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
		case .item, .made, .forwarded, .field, .nothing, .notBoundYet:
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

	/// What answers the row `row` of the body that `call`, of the function `caller`, calls, under this root.
	func answer(toRow row: Int, handedBy call: TypeBody.Call, of caller: Int) -> TypeBody.Answer {
		leavesOut(row, handedBy: call, of: caller) ? .nothing : call.answers[row]
	}

	/// Whether `call`, of the function `caller`, hands `nil` for what nothing provides because a `@Sendable` function makes the
	/// call again (`TypeBody.Call.isRepeatedInSendableFunction`), whose types get `nil` under this root.
	private func leavesOut(_ row: Int, handedBy call: TypeBody.Call, of caller: Int) -> Bool {
		guard call.isRepeatedInSendableFunction else { return false }
		let held = bodies[Int(call.body)].rows[row]
		let value = values[Int(held.value)]
		return (value.passesUnprovided || !held.readers.contains(.receiving)) && !handsUnprovided(value, answeredBy: call.answers[row], in: caller)
	}

	/// Whether a `@Sendable` function gets `value`, which nothing provides, where `answer` finds it in the function `caller`:
	/// under a root whose `@Sendable` functions are handed such values, or past a type that instantiates it only if available.
	private func handsUnprovided(_ value: TypeBody.ReadValue, answeredBy answer: TypeBody.Answer, in caller: Int) -> Bool {
		handsUnprovidedValues && !overridesReceived.contains(value.property)
			|| value.passesUnprovided && isHandedPastUnprovided(value, answeredBy: answer, in: caller)
	}

	/// The form `call` of the function `caller` hands the row `called`, which its own row `row` answers. A plain wrapper a
	/// library makes around a value it is handed is no declaration that could be made `Sendable`, so a row a `@Sendable`
	/// function captures takes its instance.
	private func form(handedBy call: TypeBody.Call, atRow row: Int, in caller: Int, to called: Int) -> ReadForm {
		guard !leavesOut(row, handedBy: call, of: caller) else { return [] }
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

	/// Whether what `answer` finds in the function `caller` reaches a `@Sendable` function past a type that instantiates it
	/// only if available, where nothing builds it: unless it is an override that no type beneath the mock reads under a rename
	/// (`TypeBody.overridesReadUnderRename`), as in 2.4.6. SafeDI doesn’t know whether the override is `Sendable`, and
	/// elsewhere a mock compiles without the capture.
	private func isHandedPastUnprovided(_ value: TypeBody.ReadValue, answeredBy answer: TypeBody.Answer, in caller: Int) -> Bool {
		let body = bodies[functions[caller].body]
		return body.origin(of: answer) != .overrideOfOnlyIfAvailable || body.overridesReadUnderRename.contains(value.property)
	}

	/// Joins, for each row, the forms its calls' values are in.
	private mutating func answerRows() {
		settle { reads, caller, call, row, called in
			let held = reads.bodies[Int(call.body)].rows[row]
			let value = reads.values[Int(held.value)]
			guard !value.isUnprovidedInSendableFunction || reads.handsUnprovided(value, answeredBy: call.answers[row], in: caller) else { return false }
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
			switch reads.answer(toRow: row, handedBy: call, of: caller) {
			case let .item(index):
				value = caller == 0 ? index : Row.severalValues
			case let .forwarded(position):
				value = caller == 0 ? Int32(root.items.count) + position : Row.severalValues
			case let .row(above):
				let above = reads.rows[reads.index(ofRow: above, in: caller)]
				// A caller that has no value hands `nil`. What a shared function takes is no value it makes.
				value = above.exists && caller > 0 ? above.rootValue : Row.severalValues
			case .made, .nothing, .notBoundYet, .field, .handed:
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
				let name = isForwarded ? root.nameHandedOn(ofForwarded: value - root.items.count) : root.nameHandedOn(of: property)
				let itemStoodInFor = Self.item(of: body, bindingAgain: property, named: name, readThroughRow: row - function.firstRow)
				guard isForwarded ? !namesOfItems.contains(name) : value < function.firstRootItem, itemStoodInFor != nil || !body.ownNames.contains(name), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedValue = value
				rows[row].itemStoodInFor = itemStoodInFor
			}
		}
	}

	/// The item with which `body` binds the root's value `property` under the name the root binds it under, read through its
	/// row `row`: a type instantiates the value only if available, and nothing in the module builds it. A type declares a
	/// label once, so no other item of the body is of that name.
	private static func item(of body: TypeBody, bindingAgain property: Property, named name: String, readThroughRow row: Int) -> Int32? {
		let reads = body.reads(ofRow: row)
		GenerationWork.record(reads.count, by: .settlingReadsOfRoot)
		return reads.lazy.map { body.reads[Int($0)].spot }.first { spot in
			guard body.items.indices.contains(Int(spot)), case .alias(_, _, isErased: false, _) = body.items[Int(spot)].kind else { return false }
			let bound = body.items[Int(spot)].property
			return bound.typeDescription == property.typeDescription && body.name(of: bound) == name
		}
	}
}
