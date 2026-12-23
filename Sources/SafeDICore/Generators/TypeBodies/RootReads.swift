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
		/// The item of the root's that every call's value is, or one of the two below.
		var rootItem = Self.noItem
		/// No call was asked yet.
		static let noItem: Int32 = -1
		/// The calls hand different values, or one that is no item of the root's.
		static let severalItems: Int32 = -2

		var exists: Bool {
			form.contains(.exists)
		}

		/// Whether the function takes the `Sendable` wrapper because a `@Sendable` function captures it. Where some call has the
		/// plain one, it takes and captures that: its value stays lazy, and the compiler reports the capture.
		var isCapturedAsSendable: Bool {
			isCaptured && !form.contains(.isDeclaredLazy)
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
			if body.loopValue >= 0, functionByBody[Int(body.loopValue)] == nil {
				functionByBody[Int(body.loopValue)] = functions.count
				functions.append(Function(body: Int(body.loopValue), label: next.label, firstRootItem: next.firstRootItem, firstRow: rowCount))
				rowCount += bodies[Int(body.loopValue)].rows.count
			}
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
		answerRows()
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

	/// Where the root's answer to the row that `answer`, given in the function `function`, names is.
	func index(ofRowAnswering answer: TypeBody.Answer, in function: Int) -> Int? {
		switch answer {
		case let .row(row):
			index(ofRow: row, in: function)
		case let .loop(row):
			index(ofRow: row, in: self.function(ofBody: bodies[functions[function].body].loopValue))
		case .item, .made, .forwarded, .nothing:
			nil
		}
	}

	/// The function of the value of the loop that `call` of the function `caller` enters.
	func loopEntered(by call: TypeBody.Call, of caller: Int) -> Int? {
		let loop = bodies[Int(call.body)].loopValue
		return loop >= 0 && loop != bodies[functions[caller].body].loopValue ? function(ofBody: loop) : nil
	}

	/// Whether the root's calls hand the function a loop's value: one that holds something.
	func holdsSomething(_ function: Int) -> Bool {
		rows[functions[function].firstRow..<(functions[function].firstRow + bodies[functions[function].body].rows.count)].contains(where: \.exists)
	}

	/// The form a read answered by `answer` finds its value in, where `form` is the form the body itself gives it in.
	func form(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> ReadForm {
		guard let index = index(ofRowAnswering: answer, in: function) else { return form }
		let above = rows[index]
		guard above.exists else { return [] }
		var form = above.form
		if above.isCapturedAsSendable {
			form.remove(.isNotSendableWrapper)
		}
		return form
	}

	/// Visits every row of a function that the calls of its callers answer from a row of theirs, as the callers' rows
	/// change, from what the calls answer themselves. `answer` merges one call's answer into the called row and says whether
	/// that changed it.
	private mutating func settle(_ merge: (_ reads: inout RootReads, _ caller: Int, _ answer: TypeBody.Answer, _ form: ReadForm, _ called: Int) -> Bool) {
		var changed = [(function: Int, row: Int)]()
		for (caller, function) in functions.enumerated() {
			for call in bodies[function.body].calls where !call.isInPlace {
				let called = self.function(ofBody: call.body)
				for row in call.answers.indices {
					rowSteps += 1
					if merge(&self, caller, call.answers[row], call.forms[row], functions[called].firstRow + row) {
						changed.append((called, row))
					}
				}
				guard let loop = loopEntered(by: call, of: caller) else { continue }
				for row in call.loopAnswers.indices {
					rowSteps += 1
					if merge(&self, caller, call.loopAnswers[row], call.loopForms[row], functions[loop].firstRow + row) {
						changed.append((loop, row))
					}
				}
			}
		}
		while let (holder, row) = changed.popLast() {
			for use in bodies[functions[holder].body].uses(ofRow: row) {
				rowSteps += 1
				let call = bodies[Int(use.body)].calls[Int(use.call)]
				guard !call.isInPlace else { continue }
				let caller = function(ofBody: use.body)
				let called = function(ofBody: use.target)
				let isOfLoop = bodies[Int(use.target)].isLoopValue
				let answer = isOfLoop ? call.loopAnswers[Int(use.row)] : call.answers[Int(use.row)]
				if merge(&self, caller, answer, isOfLoop ? call.loopForms[Int(use.row)] : call.forms[Int(use.row)], functions[called].firstRow + Int(use.row)) {
					changed.append((called, Int(use.row)))
				}
			}
		}
	}

	/// Joins, for each row, the forms its calls' values are in.
	private mutating func answerRows() {
		settle { reads, caller, answer, form, called in
			// Whether a wrapper is `Sendable` is asked once every row knows whether a wrapper holds it.
			let form = reads.form(of: answer, given: form, in: caller).subtracting(.isNotSendableWrapper)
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
		settle { reads, caller, answer, form, called in
			guard reads.rows[called].exists, !reads.rows[called].form.contains(.mayBeNil) else { return false }
			// A call without the value hands `nil`.
			let form = reads.form(of: answer, given: form, in: caller)
			guard form.contains(.mayBeNil) || !form.contains(.exists) else { return false }
			reads.rows[called].form.insert(.mayBeNil)
			return true
		}
		settle { reads, caller, answer, form, called in
			guard reads.rows[called].form.contains(.isLazy), !reads.rows[called].form.contains(.isNotSendableWrapper) else { return false }
			let form = reads.form(of: answer, given: form, in: caller)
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
				let loop = loopEntered(by: call, of: caller)
				for (row, answer) in call.loopAnswers.enumerated() {
					guard let loop else { continue }
					let taken = rows[functions[loop].firstRow + row]
					let form = form(of: answer, given: call.loopForms[row], in: caller)
					let isWrapper = values[Int(bodies[functions[loop].body].rows[row].value)].property.propertyType.isNonSendableWrapper
					if call.isInSendableFunction, isWrapper, form.contains(.exists) {
						return true
					} else if form.contains(.isDeclaredLazy), call.isInSendableFunction || (taken.isCaptured && taken.form.contains(.isLazy)) {
						return true
					}
				}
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
		settle { reads, caller, answer, form, called in
			guard reads.rows[called].exists, reads.rows[called].rootItem != Row.severalItems else { return false }
			let item: Int32
			switch answer {
			case let .item(index):
				item = caller == 0 ? index : Row.severalItems
			case .row, .loop:
				let above = reads.index(ofRowAnswering: answer, in: caller).map { reads.rows[$0] } ?? Row()
				// A caller that has no value hands `nil`.
				item = above.exists ? above.rootItem : Row.severalItems
			case .made, .forwarded, .nothing:
				item = Row.severalItems
			}
			guard item != Row.noItem, item != reads.rows[called].rootItem else { return false }
			reads.rows[called].rootItem = reads.rows[called].rootItem == Row.noItem ? item : Row.severalItems
			return true
		}
		let rootItems = bodies[functions[0].body].items
		for function in functions.dropFirst() {
			let body = bodies[function.body]
			guard !body.rows.isEmpty, !body.isLoopValue else { continue }
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootItem >= 0 {
				let item = Int(rows[row].rootItem)
				let property = rootItems[item].property
				guard item < function.firstRootItem, !body.ownNames.contains(property.label), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedItem = item
			}
		}
	}
}
