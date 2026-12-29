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

/// A value that a loop of types hands to readers outside it, which some type of the loop hides from what it builds
/// (`TypeBodies.valuesKeptByLoops(_:)`).
struct ValueKeptByLoop {
	/// The loop's bodies.
	let bodies: [Int]
	/// The value, by its index, as a read made only if available asks for it that passes no type.
	let value: Int32
	let spelling: Int32
	/// Whether a type of the loop hides the value because it needs the label from above in another form.
	let isHiddenByNeed: Bool
}

/// Which readers beneath a loop of a mock's types get an override that a test sets, in every round of the loop.
///
/// Going down from the mocked type, a reader made only if available gets the override unless a type on the way needs the
/// label in another form. Where the way comes back to a place it is already in, everything is again as it was there. That is
/// what SafeDI 2.4.6 does, which wrote out the mock's tree once around and called a function of the first round for the next.
///
/// One function builds a type in every round, so no table of the module can say what a reader beneath it gets: the function
/// takes the value the loop was entered with, and the places entered say whether the value is hidden where it is called
/// (`TypeBody.Call.valuesHidden`). A call that returns to a place entered before returns to what was hidden there.
extension TypeBodies {
	/// The values that some loop of `loops` hides from a reader outside it on some ways and hands it on others, in the
	/// order of the bodies and their rows.
	///
	/// A loop that builds or forwards the value itself hands its own on in every round, as an app does, and is none of these.
	/// Nor is one with a wrapper for the value, which no function of the loop may open before a reader does.
	///
	/// The work grows with the bodies' rows, what their calls hand and the types' dependencies.
	func valuesKeptByLoops(_ loops: [Int]) -> [ValueKeptByLoop] {
		var bodiesByLoop = [Int: [Int]]()
		var loopsInOrder = [Int]()
		for index in bodies.indices where !bodies[index].isRoot {
			if bodiesByLoop[loops[index]] == nil {
				loopsInOrder.append(loops[index])
			}
			bodiesByLoop[loops[index], default: []].append(index)
		}
		return loopsInOrder.flatMap { loop -> [ValueKeptByLoop] in
			let members = bodiesByLoop[loop, default: []]
			guard members.contains(where: { bodies[$0].calls.contains { loops[Int($0.body)] == loop } }), members.allSatisfy({ isType(bodies[$0]) }) else { return [] }
			return valuesKept(byLoop: loop, of: members, in: loops)
		}
	}

	private func isType(_ body: TypeBody) -> Bool {
		switch body.kind {
		case .type: !body.isBuiltInFill
		case .libraryCall, .level, .placeBuilder: false
		}
	}

	private func valuesKept(byLoop loop: Int, of members: [Int], in loops: [Int]) -> [ValueKeptByLoop] {
		/// What is known of a value while the loop's bodies are read.
		struct Candidate {
			let spelling: Int32
			/// Whether a body of the loop hands it to a type outside, or to what fills a place.
			var isHandedOut = false
			/// Whether a type of the loop reads it.
			var isReadByType = false
			/// Whether a call in the loop answers it with nothing, as its caller binds the label after the call. One that builds the
			/// value itself is none of these: the value stays hidden from there on, as rows hand on what they were handed.
			var isAnsweredByNothing = false
			/// Whether a call answers it with a value of the caller's own, or in a wrapper.
			var isGiven = false
		}
		var candidates = [Int32: Candidate]()
		var valuesInOrder = [Int32]()
		var steps = 0
		for index in members {
			let body = bodies[index]
			steps += body.rows.count + body.reads.count
			for row in body.rows {
				guard let value = valueKept(by: row) else { continue }
				if candidates[value] == nil {
					candidates[value] = Candidate(spelling: row.spelling)
					valuesInOrder.append(value)
				}
			}
			let readsForPlaces = readsForPlaces(of: body)
			for (position, read) in body.reads.enumerated() {
				guard case let .row(row) = read.answer, let value = valueKept(by: body.rows[Int(row)]) else { continue }
				if readsForPlaces.contains(Int32(position)) {
					candidates[value]?.isHandedOut = true
				} else {
					candidates[value]?.isReadByType = true
				}
			}
			for call in body.calls where loops[Int(call.body)] != loop {
				steps += call.answers.count
				for case let .row(row) in call.answers {
					guard let value = valueKept(by: body.rows[Int(row)]) else { continue }
					candidates[value]?.isHandedOut = true
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		guard !candidates.isEmpty else { return [] }
		steps = 0
		let areMembers = Set(members)
		for index in bodies.indices {
			for call in bodies[index].calls where areMembers.contains(Int(call.body)) {
				steps += call.answers.count
				for (row, answer) in call.answers.enumerated() {
					guard let value = valueKept(by: bodies[Int(call.body)].rows[row]) else { continue }
					switch answer {
					case .row:
						break
					case .nothing, .notBoundYet:
						if areMembers.contains(index), !builds(value, at: call, of: bodies[index]) {
							candidates[value]?.isAnsweredByNothing = true
						}
					case .item, .made, .forwarded, .field, .handed, .level:
						if areMembers.contains(index) || call.forms[row].contains(.isLazy) {
							candidates[value]?.isGiven = true
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		let needed = members.map { neededFromAbove(by: bodies[$0]) }
		GenerationWork.record(members.reduce(0) { $0 + bodies[$1].scope.instantiable.dependencies.count }, by: .answeringReadsFromAbove)
		return valuesInOrder.compactMap { value in
			guard let candidate = candidates[value], !candidate.isGiven else { return nil }
			let isHiddenByNeed = needed.contains { Self.isHidden(values[Int(value)], by: $0) }
			guard candidate.isHandedOut ? isHiddenByNeed || candidate.isAnsweredByNothing : candidate.isReadByType && !isHiddenByNeed && candidate.isAnsweredByNothing else { return nil }
			return ValueKeptByLoop(bodies: members, value: value, spelling: candidate.spelling, isHiddenByNeed: isHiddenByNeed)
		}
	}

	/// The value of `row`, by its index, where a loop may keep it: one that a type receives only if available outside every
	/// fill, by value. A read past a type that declares the value only if available, where nothing builds it, takes what that
	/// type was handed in every round, so no loop keeps it.
	private func valueKept(by row: TypeBody.Row) -> Int32? {
		let value = values[Int(row.value)]
		guard !value.passesUnprovided, !row.isRequired, row.readers.contains(.receivingOutsideFills), !row.readers.contains(.declaring), !value.isGivenOnlyByOverride, !value.isRenamedBesideReceive, value.level == nil, !value.property.propertyType.isLazilyInstantiated else { return nil }
		return row.value
	}

	/// Has each body of the loops of `kept` take the value its loop was entered with, and hand readers outside the loop that
	/// value or `nil`, as the places entered say. Every body has a row of each value already.
	///
	/// The work grows with the bodies' rows and what their calls hand, once for each of `kept`.
	/// - Returns: The rows that lead to the loops and that a call no longer hands on, and how many items now stand before the
	///   first that each body had.
	mutating func handOnValuesKept(_ kept: [ValueKeptByLoop], byLoops loops: [Int]) -> (rowsNotHandedOn: [RowOfBody], insertedItemCounts: [Int: Int32]) {
		var insertedItems = [Int: [(value: ValueKeptByLoop, row: Int32, number: Int32)]]()
		var rowsNotHandedOn = [RowOfBody]()
		for (number, value) in kept.enumerated() {
			let number = Int32(number)
			var rowByBody = [Int: Int]()
			for index in value.bodies {
				rowByBody[index] = bodies[index].rows.firstIndex { $0.value == value.value && !$0.isEnteredWithLoop }
			}
			let hidingBodies = Set((value.isHiddenByNeed ? bodies.indices.filter { bodies[$0].calls.contains { rowByBody[Int($0.body)] != nil } } : []).filter { Self.isHidden(values[Int(value.value)], by: neededFromAbove(by: bodies[$0])) })
			// The row of the value the loop was entered with, in each body of the loop, and what each caller hands it.
			var enteredRowByBody = [Int: Int32]()
			for index in value.bodies {
				enteredRowByBody[index] = Int32(bodies[index].rows.count)
				var row = TypeBody.Row(value: value.value, spelling: value.spelling, isRequired: false, readers: [.receiving, .receivingOutsideFills])
				row.isEnteredWithLoop = true
				bodies[index].rows.append(row)
			}
			for index in bodies.indices {
				GenerationWork.record(bodies[index].calls.count, by: .answeringReadsFromAbove)
				for call in bodies[index].calls.indices {
					guard let row = rowByBody[Int(bodies[index].calls[call].body)] else { continue }
					let answer = bodies[index].calls[call].answers[row]
					let form = bodies[index].calls[call].forms[row]
					let isHidden = hidingBodies.contains(index)
					if let entered = enteredRowByBody[index] {
						bodies[index].calls[call].answers.append(.row(entered))
						bodies[index].calls[call].forms.append([])
						if isHidden || !isRow(answer, ofValue: value.value, in: bodies[index]) {
							bodies[index].calls[call].valuesHidden.append(number)
							if builds(value.value, at: bodies[index].calls[call], of: bodies[index]) {
								bodies[index].calls[call].valuesBuilt.append(number)
							} else if !isHidden {
								bodies[index].calls[call].valuesBoundLater.append(number)
							}
						}
					} else {
						GenerationWork.record(bodies[index].calls[call].answers.count, by: .answeringReadsFromAbove)
						// A mock enters the loop with its own value all the same, for the functions that read it whoever calls them.
						let isHiddenOverride = isHidden && bodies[index].isRoot && bodies[index].origin(of: answer) == .overrideOfOnlyIfAvailable
						if isHiddenOverride || bodies[index].calls[call].propertyHandedToItself(by: bodies[index]).map({ values[Int(value.value)].isHidden(by: $0) }) == true {
							bodies[index].calls[call].valuesHidden.append(number)
						}
						bodies[index].calls[call].answers.append(isHidden && !isHiddenOverride ? .nothing : answer)
						bodies[index].calls[call].forms.append(isHidden && !isHiddenOverride ? [] : form)
					}
				}
			}
			// What a body of the loop hands out.
			for index in value.bodies {
				guard let entered = enteredRowByBody[index] else { continue }
				let position = Int32(insertedItems[index]?.count ?? 0)
				/// The item to be, spelled as one before the body's first until the items move (`insert(_:inBody:)`).
				let item = TypeBody.Answer.item(-position - 1)
				let form: ReadForm = [.exists, .mayBeNil, .isNotSendableWrapper]
				var isUsed = false
				let isHidden = hidingBodies.contains(index)
				let readsForPlaces = readsForPlaces(of: bodies[index])
				for read in bodies[index].reads.indices where !value.isHiddenByNeed || readsForPlaces.contains(Int32(read)) {
					guard case let .row(row) = bodies[index].reads[read].answer, valueKept(by: bodies[index].rows[Int(row)]) == value.value else { continue }
					bodies[index].reads[read].answer = item
					bodies[index].reads[read].form = form
					isUsed = true
				}
				for call in bodies[index].calls.indices where loops[Int(bodies[index].calls[call].body)] != loops[index] {
					GenerationWork.record(bodies[index].calls[call].answers.count, by: .answeringReadsFromAbove)
					for (row, answer) in bodies[index].calls[call].answers.enumerated() {
						guard case let .row(above) = answer, valueKept(by: bodies[index].rows[Int(above)]) == value.value else { continue }
						if isHidden || !isRow(answer, ofValue: value.value, in: bodies[index]) {
							bodies[index].calls[call].answers[row] = .nothing
							bodies[index].calls[call].forms[row] = []
						} else {
							bodies[index].calls[call].answers[row] = item
							bodies[index].calls[call].forms[row] = form
							isUsed = true
						}
					}
				}
				if isUsed {
					insertedItems[index, default: []].append((value, entered, number))
				}
			}
			rowsNotHandedOn += leaveOutRowsNoTypeReads(of: value, inLoopOf: rowByBody)
		}
		for index in insertedItems.keys.sorted() {
			insert(insertedItems[index, default: []], inBody: index)
		}
		return (rowsNotHandedOn, insertedItems.mapValues { Int32($0.count) })
	}

	/// Whether `call` of `body` builds the value of the index `value`, at once or lazily, for the label the type reads it by.
	private func builds(_ value: Int32, at call: TypeBody.Call, of body: TypeBody) -> Bool {
		let built = body.items[Int(call.spot)].property
		let kept = values[Int(value)].property
		return built.label == kept.label && (built.propertyType.isConstant || built.propertyType.isLazilyInstantiated) && built.typeDescription.asInstantiatedType == kept.typeDescription.asInstantiatedType
	}

	/// Whether `answer` is the row of `body` that holds the value of the index `value`, and not one read past a type that
	/// instantiates the value only if available.
	private func isRow(_ answer: TypeBody.Answer, ofValue value: Int32, in body: TypeBody) -> Bool {
		if case let .row(row) = answer {
			body.rows[Int(row)].value == value
		} else {
			false
		}
	}

	/// Answers with nothing each row of the value in a body of its loop that leads to no read of a type in the loop, now that
	/// readers outside it take the value another way. A loop's rows hand one another on, so no count of uses finds them.
	/// - Returns: The rows of callers that handed those on.
	private mutating func leaveOutRowsNoTypeReads(of value: ValueKeptByLoop, inLoopOf rowByBody: [Int: Int]) -> [RowOfBody] {
		var callers = [RowOfBody: [RowOfBody]]()
		var read = Set<RowOfBody>()
		var rows = [RowOfBody]()
		for index in value.bodies {
			let body = bodies[index]
			let rowsOfValue = Set(body.rows.indices.filter { !body.rows[$0].isEnteredWithLoop && valueKept(by: body.rows[$0]) == value.value })
			GenerationWork.record(body.rows.count + body.reads.count, by: .answeringReadsFromAbove)
			rows += rowsOfValue.sorted().map { RowOfBody(body: index, row: $0) }
			for case let .row(row) in body.reads.lazy.map(\.answer) where rowsOfValue.contains(Int(row)) {
				read.insert(RowOfBody(body: index, row: Int(row)))
			}
			for call in body.calls {
				GenerationWork.record(call.answers.count, by: .answeringReadsFromAbove)
				for case let (called, .row(row)) in call.answers.enumerated() where rowsOfValue.contains(Int(row)) {
					callers[RowOfBody(body: Int(call.body), row: called), default: []].append(RowOfBody(body: index, row: Int(row)))
				}
			}
		}
		var pending = Array(read)
		while let row = pending.popLast() {
			pending += callers[row, default: []].filter { read.insert($0).inserted }
		}
		let unread = [Int: [RowOfBody]](grouping: rows.filter { !read.contains($0) }, by: \.body).mapValues { $0.map(\.row) }
		guard !unread.isEmpty else { return [] }
		var rowsNotHandedOn = [RowOfBody]()
		for index in bodies.indices {
			GenerationWork.record(bodies[index].calls.count, by: .answeringReadsFromAbove)
			for call in bodies[index].calls.indices {
				for row in unread[Int(bodies[index].calls[call].body)] ?? [] {
					if case let .row(above) = bodies[index].calls[call].answers[row], rowByBody[index] == nil {
						rowsNotHandedOn.append(RowOfBody(body: index, row: Int(above)))
					}
					bodies[index].calls[call].answers[row] = .nothing
					bodies[index].calls[call].forms[row] = []
				}
			}
		}
		return rowsNotHandedOn
	}

	/// Binds each of `kept` before every other item of the body at `index`: the value the loop was entered with, or `nil`
	/// where the places entered say that it is hidden. The names step aside for those the body has.
	///
	/// The work grows with the body's items, reads and what its calls hand.
	private mutating func insert(_ kept: [(value: ValueKeptByLoop, row: Int32, number: Int32)], inBody index: Int) {
		let count = Int32(kept.count)
		bodies[index].moveItems(by: count)
		var items = [TypeBody.Item]()
		for (value, row, number) in kept {
			let property = values[Int(value.value)].property
			let name = InventedName(.keptByLoop, of: property.label).free { bodies[index].ownNames.contains($0) }
			bodies[index].ownNames.insert(name)
			let spot = items.count
			items.append(TypeBody.Item(property: Property(label: name, typeDescription: .optional(spellings[Int(value.spelling)].typeDescription)), kind: .keptByLoop(read: Int32(bodies[index].reads.count), hiddenAs: number), dependency: -1, loop: -1))
			bodies[index].reads.append(TypeBody.Read(spot: Int32(spot), value: value.value, spelling: value.spelling, isRequired: false, isUnprovided: false, dependency: -1, answer: .row(row)))
		}
		bodies[index].items = items + bodies[index].items
	}
}

extension TypeBody.ReadValue {
	/// Whether a declaration of `property` under the value's label gives no read of the value anything.
	func isHidden(by property: Property) -> Bool {
		TypeBodies.isHidden(self, by: [property.label: [TypeBody.ReadValue(property: property.asUnwrappedProperty, acceptsOptional: property.typeDescription.isOptional)]])
	}
}

extension TypeBody.Call {
	/// The property that the call builds, where `caller` hands the call that property too, as a type beneath needs it from
	/// above. The function that builds the property declares it again for the types beneath, as in SafeDI 2.4.6.
	///
	/// The work grows with what the call hands.
	func propertyHandedToItself(by caller: TypeBody) -> Property? {
		answers.contains(.item(spot)) || answers.contains(.made(spot)) ? caller.items[Int(spot)].property : nil
	}
}

extension TypeBody {
	/// Makes room for `count` items before the body's first: everything that names an item by its position names it by its new
	/// one, and what names one before the first (`TypeBodies.handOnValuesKept(_:byLoops:)`) names that one.
	fileprivate mutating func moveItems(by count: Int32) {
		func moved(_ answer: Answer) -> Answer {
			switch answer {
			case let .item(item): .item(item < 0 ? -item - 1 : item + count)
			case let .made(item): .made(item + count)
			case .forwarded, .field, .row, .handed, .level, .nothing, .notBoundYet: answer
			}
		}
		items = items.map { item in
			var moved = item
			moved.loop = item.loop < 0 ? item.loop : item.loop + count
			moved.nextInLoop = item.nextInLoop < 0 ? item.nextInLoop : item.nextInLoop + count
			return moved
		}
		for index in reads.indices {
			reads[index].spot += count
			reads[index].answer = moved(reads[index].answer)
		}
		for index in calls.indices {
			calls[index].spot += count
			calls[index].answers = calls[index].answers.map(moved)
		}
		for index in levelUses.indices {
			levelUses[index].spot += count
		}
	}
}
