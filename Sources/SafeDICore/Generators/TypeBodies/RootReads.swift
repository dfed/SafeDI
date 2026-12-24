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
		/// Whether the initializer of an `actor` takes the value, from the function or from one it hands the value on to.
		var isSentToActor = false
		/// Whether it takes the value only inside instances that are `Sendable` (`TypeBody.Row.isSentOnlyInsideSendable`).
		var isSentOnlyInsideSendable = false
		/// The item of the root's that every call's value is, or one of the three below.
		var rootItem = Self.noItem
		/// No call was asked yet.
		static let noItem: Int32 = -1
		/// The calls hand different values, or one that is no item of the root's.
		static let severalItems: Int32 = -2
		/// Every call hands a member of a loop of builders that is made for the call and shares nothing with what is outside
		/// the call, or `nil`, which shares nothing either.
		static let madeForCall: Int32 = -3

		var exists: Bool {
			form.contains(.exists)
		}

		/// Whether the function takes the `Sendable` wrapper because a `@Sendable` function captures it. Where some call has the
		/// plain one, it takes and captures that: its value stays lazy, and the compiler reports the capture.
		var isCapturedAsSendable: Bool {
			isCaptured && !form.contains(.isDeclaredLazy)
		}

		/// Whether the function takes the value as `sending`. A parameter without it can't be handed to an actor’s initializer:
		/// Swift 6.2 reports "sending 'serviceBuilder' risks causing data races" in the Swift 6 language mode. Only a value made
		/// for the call can be handed to a `sending` parameter, since nothing else holds it.
		var isSending: Bool {
			isSentToActor && !isHeldOutsideCall
		}

		/// Whether some call hands a value that something outside the call holds or shares.
		var isHeldOutsideCall = false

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
	private let instantiables: [TypeDescription: Instantiable]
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
		instantiables = module.instantiables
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
				rows[function.firstRow + row].isSentToActor = held.isSentToActor
				rows[function.firstRow + row].isSentOnlyInsideSendable = held.isSentOnlyInsideSendable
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

	/// Finds the rows whose value every call takes from one item of the root's, which the function captures in place of
	/// taking: the function is declared after the item, and no name of its own hides the item's.
	private mutating func findRootItems() {
		let sharingOfMembers = findSharingOfMembers()
		settle { reads, caller, call, row, called in
			guard reads.rows[called].exists, reads.rows[called].rootItem != Row.severalItems || !reads.rows[called].isHeldOutsideCall else { return false }
			let item: Int32
			// Whether `caller` can’t give away what it hands on from above.
			var isHeldAbove: Bool?
			switch call.answers[row] {
			case let .item(index):
				item = caller == 0 ? index : Row.severalItems
			case let .row(row):
				let handed = reads.rows[reads.index(ofRow: row, in: caller)]
				// A caller that has no value hands `nil`.
				item = handed.exists ? handed.rootItem : Row.madeForCall
				isHeldAbove = handed.exists && !handed.isSending
			case let .made(member):
				item = switch sharingOfMembers[caller]?[member] {
				case .wrapper:
					Row.severalItems
				case .instance:
					// Only a type that is `Sendable` surely takes a value that may be shared without it being given away.
					reads.rows[called].isSentOnlyInsideSendable ? Row.severalItems : Row.madeForCall
				case nil:
					Row.madeForCall
				}
			case .nothing:
				item = Row.madeForCall
			case .forwarded, .notBoundYet, .field, .handed:
				item = Row.severalItems
			}
			guard item != Row.noItem else { return false }
			var answered = reads.rows[called]
			if isHeldAbove ?? (item != Row.madeForCall), !reads.isWrappedForCall(call, atRow: row, in: caller, to: called) {
				answered.isHeldOutsideCall = true
			}
			if item != answered.rootItem {
				answered.rootItem = answered.rootItem == Row.noItem ? item : Row.severalItems
			}
			guard answered.rootItem != reads.rows[called].rootItem || answered.isHeldOutsideCall != reads.rows[called].isHeldOutsideCall else { return false }
			reads.rows[called] = answered
			return true
		}
		let rootItems = bodies[functions[0].body].items
		for function in functions.dropFirst() {
			let body = bodies[function.body]
			// A level's function hands its closure what the closure reads.
			if case .placeBuilder = body.kind {
				continue
			}
			for row in function.firstRow..<(function.firstRow + body.rows.count) where rows[row].rootItem >= 0 {
				let item = Int(rows[row].rootItem)
				let property = rootItems[item].property
				guard item < function.firstRootItem, !body.ownNames.contains(property.label), !body.isSendable || !property.propertyType.isNonSendableWrapper || property.propertyType.isConstant else { continue }
				rows[row].capturedItem = item
			}
		}
	}

	/// Whether `call` of the function `caller` makes a plain lazy wrapper for the row `called`, around what its own row `row` is
	/// answered by, that can be given away with the call. An instance may be shared through the wrapper, so where only a type
	/// that is `Sendable` surely takes it, it isn’t given away.
	private func isWrappedForCall(_ call: TypeBody.Call, atRow row: Int, in caller: Int, to called: Int) -> Bool {
		guard rows[called].form.isSuperset(of: [.isLazy, .isNotSendableWrapper]) else { return false }
		let handed = form(of: call.answers[row], given: call.forms[row], in: caller)
		return if handed.contains(.isLazy) {
			!handed.contains(.isNotSendableWrapper)
		} else {
			!rows[called].isSentOnlyInsideSendable
		}
	}

	/// What a member of a loop of builders shares with what is outside the loop.
	private enum Sharing {
		/// An instance or a forwarded value that no declaration says is `Sendable`.
		case instance
		/// A builder or a lazy wrapper that isn’t `Sendable`.
		case wrapper
	}

	/// What the members of loops of builders share with what is outside the loop, by function and item, such as a second builder
	/// the function around the loop is handed. Swift 6.2 lets nothing take such a member away, even one made for the call:
	/// "sending value of non-Sendable type 'Instantiator<Screen>' risks causing data races".
	///
	/// It asks each answer of the calls that make members once, and each call that makes a member of another at most twice, and
	/// nothing where no actor takes a value.
	private mutating func findSharingOfMembers() -> [Int: [Int32: Sharing]] {
		guard rows.contains(where: \.isSentToActor) else { return [:] }
		var sharingByFunction = [Int: [Int32: Sharing]]()
		for (index, function) in functions.enumerated() {
			let body = bodies[function.body]
			var sharingByMember = [Int32: Sharing]()
			var makers = [Int32: [Int32]]()
			var toVisit = [Int32]()
			func note(_ sharing: Sharing, of member: Int32) {
				switch (sharingByMember[member], sharing) {
				case (nil, _), (.instance, .wrapper):
					sharingByMember[member] = sharing
					toVisit.append(member)
				case (.instance, .instance), (.wrapper, _):
					break
				}
			}
			for call in body.calls where body.items[Int(call.spot)].loop >= 0 {
				for (row, answer) in call.answers.enumerated() {
					rowSteps += 1
					if case let .made(mate) = answer {
						makers[mate, default: []].append(call.spot)
					} else if let sharing = sharing(of: answer, given: call.forms[row], in: index) {
						note(sharing, of: call.spot)
					}
				}
			}
			while let member = toVisit.popLast() {
				guard let sharing = sharingByMember[member] else { continue }
				for maker in makers[member, default: []] {
					rowSteps += 1
					note(sharing, of: maker)
				}
			}
			if !sharingByMember.isEmpty {
				sharingByFunction[index] = sharingByMember
			}
		}
		return sharingByFunction
	}

	/// What a member of a loop shares by holding `answer`, which the function `function` binds or is handed, or `nil` where that
	/// is `Sendable` or no value.
	private func sharing(of answer: TypeBody.Answer, given form: ReadForm, in function: Int) -> Sharing? {
		let body = bodies[functions[function].body]
		let property: Property
		switch answer {
		case let .item(item):
			property = body.items[Int(item)].property
		case let .row(row):
			property = values[Int(body.rows[Int(row)].value)].property
		case .forwarded, .field, .handed:
			return .instance
		case .made, .nothing, .notBoundYet:
			return nil
		}
		let form = self.form(of: answer, given: form, in: function)
		if !form.contains(.exists) || property.propertyType.isSendable {
			return nil
		} else if property.propertyType.isNonSendableWrapper || form.isSuperset(of: [.isLazy, .isNotSendableWrapper]) {
			return .wrapper
		} else if let instantiable = instantiables[property.typeDescription.unwrapped],
		          instantiable.concreteInstantiable == property.typeDescription.unwrapped,
		          instantiable.isDeclaredSendable || instantiable.attributesNameMainActor
		{
			return nil
		} else {
			return .instance
		}
	}
}
