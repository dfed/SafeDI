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
		/// Whether the body takes the instance of a lazy wrapper its callers hold, since its `@Sendable` functions cannot
		/// capture the wrapper.
		var isHeldInstance = false
		/// The item of the root's that every call's value is, or one of the two below.
		var rootItem = Self.noItem
		/// No call was asked yet.
		static let noItem: Int32 = -1
		/// The calls hand different values, or one that is no item of the root's.
		static let severalItems: Int32 = -2

		var exists: Bool {
			form.contains(.exists)
		}

		/// The root's item the function captures in place of taking a parameter.
		var capturedItem: Int?
	}

	/// The bodies the root reaches, the root's own first, in the order a walk from the root first reaches them.
	private(set) var functions = [Function]()
	private(set) var rows = [Row]()
	/// Whether a `@Sendable` function may capture a wrapper that is not `Sendable`, which the root's build refuses
	/// (`RootCaptures`).
	private(set) var mayCaptureNonSendableWrapper = false
	/// Whether the root's tree needs a value that nothing gives it.
	private(set) var lacksValue = false

	private let bodies: [TypeBody]
	private let values: [TypeBody.ReadValue]
	private let functionByBody: [Int: Int]

	/// - Parameter root: The index of the root's body among the module's.
	init(root: Int, in module: TypeBodies) {
		bodies = module.bodies
		values = module.values
		var functionByBody = [Int: Int]()
		var toVisit = [(body: root, label: "", firstRootItem: 0)]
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
			}
		}
		lacksValue = bodies[root].rows.contains(where: \.isRequired) || functions.contains { module.bodies[$0.body].readsBeforeBound }
		answerRows()
		holdInstances()
		mayCaptureNonSendableWrapper = findCapturesOfNonSendableWrappers()
		findRootItems()
		GenerationWork.record(functions.count + rowSteps, by: .settlingReadsOfRoot)
	}

	private var rowSteps = 0

	/// The function that builds the body of index `body`, which the root reaches.
	func function(ofBody body: Int32) -> Int {
		functionByBody[Int(body)] ?? 0
	}

	/// Where the root's answer to the row `row` of the function `function` is.
	func index(ofRow row: Int32, in function: Int) -> Int {
		functions[function].firstRow + Int(row)
	}

	/// The form a read answered by `answer` finds its value in, where `form` is the form the body itself gives it in.
	func form(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> ReadForm {
		guard case let .row(row) = answer else { return form }
		let above = rows[index(ofRow: row, in: function)]
		guard above.exists else { return [] }
		var form = above.form
		if above.isCaptured {
			form.remove(.isNotSendableWrapper)
		}
		return form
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
			for use in body.uses(ofRow: row) {
				rowSteps += 1
				let call = body.calls[Int(use.call)]
				guard !call.isInPlace else { continue }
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
			var form = reads.form(of: call.answers[row], given: call.forms[row], in: caller).subtracting(.isNotSendableWrapper)
			if reads.rows[called].isHeldInstance {
				form.subtract([.isLazy, .isDeclaredLazy])
			}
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
			let form = reads.form(of: call.answers[row], given: call.forms[row], in: caller)
			guard form.contains(.mayBeNil) || !form.contains(.exists) else { return false }
			reads.rows[called].form.insert(.mayBeNil)
			return true
		}
		settle { reads, caller, call, row, called in
			guard reads.rows[called].form.contains(.isLazy), !reads.rows[called].form.contains(.isNotSendableWrapper) else { return false }
			let form = reads.form(of: call.answers[row], given: call.forms[row], in: caller)
			guard form.contains(.exists), !form.contains(.isLazy) || form.contains(.isNotSendableWrapper) else { return false }
			reads.rows[called].form.insert(.isNotSendableWrapper)
			return true
		}
	}

	/// A value a type reads from above, in either of its functions.
	private struct TypeRow: Hashable {
		let type: ObjectIdentifier
		let value: Int32
	}

	/// A value in a loop of calls, by the loop's number (`TypeBody.loopOfCalls`).
	private struct LoopValue: Hashable {
		let loop: Int32
		let value: Int32
	}

	/// Has a function take the instance of a plain `LazilyInstantiated` that a caller hands it, where a `@Sendable` function
	/// it makes captures the value: the caller reads the instance, as 2.4.6 does. A value that something beneath needs, and
	/// that every call of the type's functions holds in such a wrapper, is left as the wrapper, which the root's build
	/// refuses (`RootCaptures`).
	///
	/// Done only where a wrapper reaches a captured row at all.
	private mutating func holdInstances() {
		guard rows.contains(where: { $0.isCaptured && $0.form.contains(.isDeclaredLazy) }) else { return }
		// Both functions of a type, the plain one and the `@Sendable` one, count: a loop that enters the plain one from
		// outside with a value closes on the other.
		var capturable = Set<TypeRow>()
		// A type a loop of calls goes through, in either function, where a member of the loop holds the value as a plain
		// wrapper and hands it on around the loop: the value reaches the `@Sendable` function in no other form. A caller
		// that builds the type through a builder takes the instance when the builder runs, as line 399 does; one that builds
		// it as a constant would make the value with itself, and is refused as 2.4.6 refuses it. A loop that only hands on a
		// wrapper declared outside it is refused too, as 2.4.6 refuses it.
		var loopOfType = [ObjectIdentifier: Int32]()
		var wrappedInLoops = Set<LoopValue>()
		for function in functions {
			let body = bodies[function.body]
			rowSteps += body.rows.count + body.calls.count
			for call in body.calls where bodies[Int(call.body)].loopOfCalls == body.loopOfCalls {
				loopOfType[ObjectIdentifier(body.scope.identity)] = body.loopOfCalls
				rowSteps += call.answers.count
				for (row, answer) in call.answers.enumerated() where call.forms[row].contains(.isDeclaredLazy) {
					if case .item = answer {
						wrappedInLoops.insert(LoopValue(loop: body.loopOfCalls, value: bodies[Int(call.body)].rows[row].value))
					}
				}
			}
			for (row, held) in body.rows.enumerated() where rows[function.firstRow + row].form.contains(.isCapturable) {
				capturable.insert(TypeRow(type: ObjectIdentifier(body.scope.identity), value: held.value))
			}
		}
		var mayHold = [Bool](repeating: false, count: rows.count)
		var mayHoldThroughBuilder = [Bool](repeating: false, count: rows.count)
		for (caller, function) in functions.enumerated() {
			let body = bodies[function.body]
			let loop = loopOfType[ObjectIdentifier(body.scope.identity)]
			func hold(_ answer: TypeBody.Answer) {
				rowSteps += 1
				guard case let .row(row) = answer else { return }
				let held = body.rows[Int(row)]
				mayHold[index(ofRow: row, in: caller)] = !held.isRequired || capturable.contains(TypeRow(type: ObjectIdentifier(body.scope.identity), value: held.value))
				mayHoldThroughBuilder[index(ofRow: row, in: caller)] = loop.map { wrappedInLoops.contains(LoopValue(loop: $0, value: held.value)) } ?? false
			}
			for call in body.calls where call.isInSendableFunction {
				call.answers.forEach(hold)
			}
			for read in body.reads where body.isMadeInSendableFunction(Int(read.spot)) {
				hold(read.answer)
			}
		}
		// A row beneath one that takes the instance is handed the instance.
		var takesWrapper = [Bool](repeating: false, count: rows.count)
		settle { reads, caller, call, row, called in
			let holdsWrapper = if case let .row(above) = call.answers[row] {
				takesWrapper[reads.index(ofRow: above, in: caller)]
			} else {
				call.forms[row].contains(.isDeclaredLazy)
			}
			guard holdsWrapper, !takesWrapper[called] else { return false }
			if mayHold[called] || mayHoldThroughBuilder[called] && !reads.bodies[reads.functions[caller].body].items[Int(call.spot)].property.propertyType.isConstant {
				reads.rows[called].isHeldInstance = true
				return false
			} else {
				takesWrapper[called] = true
				return true
			}
		}
		guard rows.contains(where: \.isHeldInstance) else { return }
		findCapturesBesideHeldInstances()
		for row in rows.indices {
			rows[row].form = []
		}
		answerRows()
	}

	/// Finds the captured rows again: the reads above a row that takes the instance hand it before the `@Sendable` function
	/// is made, so none of them is captured for it.
	private mutating func findCapturesBesideHeldInstances() {
		for row in rows.indices {
			rows[row].isCaptured = false
		}
		var callers = [[(function: Int, call: Int)]](repeating: [], count: functions.count)
		var toVisit = [(function: Int, row: Int32)]()
		func mark(_ answer: TypeBody.Answer, in function: Int, of reads: inout RootReads) {
			reads.rowSteps += 1
			guard case let .row(row) = answer else { return }
			let index = reads.index(ofRow: row, in: function)
			guard !reads.rows[index].isCaptured else { return }
			reads.rows[index].isCaptured = true
			if !reads.rows[index].isHeldInstance {
				toVisit.append((function, row))
			}
		}
		for (caller, function) in functions.enumerated() {
			let body = bodies[function.body]
			for (index, call) in body.calls.enumerated() {
				if !call.isInPlace {
					callers[self.function(ofBody: call.body)].append((caller, index))
				}
				for answer in call.answers where call.isInSendableFunction {
					mark(answer, in: caller, of: &self)
				}
			}
			for read in body.reads where body.isMadeInSendableFunction(Int(read.spot)) {
				mark(read.answer, in: caller, of: &self)
			}
		}
		while let (function, row) = toVisit.popLast() {
			for (caller, call) in callers[function] {
				mark(bodies[functions[caller].body].calls[call].answers[Int(row)], in: caller, of: &self)
			}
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
					let isCapturedBeneath = firstRow.map { rows[$0 + row].isCaptured && rows[$0 + row].form.contains(.isLazy) } ?? false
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

	/// Finds the rows whose value every call takes from one item of the root's, which the function captures in place of
	/// taking: the function is declared after the item, and no name of its own hides the item's.
	private mutating func findRootItems() {
		for row in rows.indices where rows[row].isHeldInstance {
			rows[row].rootItem = Row.severalItems
		}
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, reads.rows[called].rootItem != Row.severalItems else { return false }
			let item: Int32
			switch call.answers[row] {
			case let .item(index):
				item = caller == 0 ? index : Row.severalItems
			case let .row(above):
				let above = reads.rows[reads.index(ofRow: above, in: caller)]
				// A caller that has no value hands `nil`.
				item = above.exists ? above.rootItem : Row.severalItems
			case .made, .forwarded, .nothing, .notBoundYet:
				item = Row.severalItems
			}
			guard item != Row.noItem, item != reads.rows[called].rootItem else { return false }
			reads.rows[called].rootItem = reads.rows[called].rootItem == Row.noItem ? item : Row.severalItems
			return true
		}
		let rootItems = bodies[functions[0].body].items
		for function in functions.dropFirst() {
			let body = bodies[function.body]
			guard !body.rows.isEmpty else { continue }
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootItem >= 0 {
				let item = Int(rows[row].rootItem)
				let property = rootItems[item].property
				guard item < function.firstRootItem, !body.ownNames.contains(property.label), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedItem = item
			}
		}
	}
}
