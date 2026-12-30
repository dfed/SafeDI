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

extension TypeBodies {
	/// Orders, for each item of a type’s body, the levels that the body makes for it where making one can create an object:
	/// as the types declare the places that the levels lead to. A nested type’s places stand where the property that holds the
	/// type is declared, so no name decides the order (`TypeBody.levelUsesInPlaceOrder`).
	///
	/// A library’s caller sees that order. The member of a level is a closure of the caller, and one that is handed a
	/// `LazilyInstantiated` and passes its instance to a `Sendable` builder creates the object there and then.
	///
	/// A module that hands no such value over reads the forms its values are spelled in and nothing more. One where the levels
	/// made at one place are handed fewer than two reads its uses of levels too.
	mutating func orderLevelsHandedLazyValues() {
		guard bodies.contains(where: { $0.levelUses.count > 1 }) else { return }
		let isLazyBySpelling = spellings.map(\.propertyType.isLazilyInstantiated)
		var steps = isLazyBySpelling.count
		guard isLazyBySpelling.contains(true) else {
			GenerationWork.record(steps, by: .orderingLevelsOfLazyValues)
			return
		}
		var spots = [(body: Int, spot: Int32, called: Int, call: Int, uses: [Int32])]()
		for (index, body) in bodies.enumerated() where body.levelUses.count > 1 {
			guard case .type = body.kind else { continue }
			steps += body.levelUses.count
			var usesBySpot = [Int32: [Int32]]()
			for (position, use) in body.levelUses.enumerated() where use.member != nil && !use.fields.isEmpty && !use.isMadeInClosure && use.valuesOfFunction == 0 {
				usesBySpot[use.spot, default: []].append(Int32(position))
			}
			for (spot, uses) in usesBySpot where uses.count > 1 && body.items.indices.contains(Int(spot)) {
				guard case let .built(called, call, _) = body.items[Int(spot)].kind else { continue }
				let fields = uses.flatMap { body.levelUses[Int($0)].fields }
				steps += fields.count
				let lazyValues = Set(fields.map { body.reads[Int($0)] }.filter { isLazyBySpelling[Int($0.spelling)] }.map(\.answer))
				// One lazy value alone is made by whichever level comes first.
				if lazyValues.count > 1 {
					spots.append((index, spot, Int(called), Int(call), uses))
				}
			}
		}
		guard !spots.isEmpty else {
			GenerationWork.record(steps, by: .orderingLevelsOfLazyValues)
			return
		}
		let positions = PositionsOfPlaces(beneath: spots.map(\.called).sorted(), in: bodies)
		for (index, spot, called, call, uses) in spots {
			let answers = bodies[index].calls[call].answers
			steps += 2 * answers.count
			var positionByUse = [Int32: Int32]()
			for (row, answer) in answers.enumerated() {
				if case let .level(use) = answer {
					positionByUse[use] = min(positionByUse[use] ?? .max, positions.position(ofRow: Int32(row), in: called))
				}
			}
			let usesInPlaceOrder = uses.sorted { (positionByUse[$0] ?? .max, $0) < (positionByUse[$1] ?? .max, $1) }
			let ordered = Set(uses)
			// A call that makes the levels itself makes them as the called function takes them.
			let usesAsCalled = bodies[called].rowsInParameterOrder.compactMap { row -> Int32? in
				guard case let .level(use) = answers[Int(row)], ordered.contains(use) else { return nil }
				return use
			}
			if !bodies[index].items[Int(spot)].property.propertyType.isConstant || usesAsCalled != usesInPlaceOrder {
				bodies[index].levelUsesInPlaceOrder[spot] = usesInPlaceOrder
			}
		}
		GenerationWork.record(steps + positions.steps, by: .orderingLevelsOfLazyValues)
	}

	/// The order in which the types beneath some bodies declare the first places that the bodies’ rows lead to.
	///
	/// A wrapper that opens a type of the loop it stands on leads round to places that the types have already, so a place that
	/// lies behind fewer of them comes first, and places behind equally many come as declared. That order is the same
	/// wherever the loop is entered. Each body and each row that a call hands over is read once, however many ways lead to it.
	private struct PositionsOfPlaces {
		/// A row of a body.
		private struct Row: Hashable {
			let body: Int
			let row: Int32
		}

		/// A property of a type that hands on what a row holds: to the type’s own place, or to a row of the body it calls.
		private struct Use {
			let dependency: Int32
			let called: Row?
			let leadsRoundLoop: Bool
		}

		/// The position of each row among those of its body.
		private var positions = [Row: Int32]()
		private(set) var steps = 0

		/// The position of the row `row` of the body `body`, the last of all where it leads to no place.
		func position(ofRow row: Int32, in body: Int) -> Int32 {
			positions[Row(body: body, row: row)] ?? .max
		}

		init(beneath roots: [Int], in bodies: [TypeBody]) {
			var usesByRow = [Row: [Use]]()
			var callersByRow = [Row: [(row: Row, leadsRoundLoop: Bool)]]()
			// A body’s number is higher than that of each it calls but round a loop.
			var numberByBody = [Int: Int]()
			var rowsToVisit = [Row]()
			var entered = Set<Int>()
			var toVisit = roots.map { (body: $0, isLeft: false) }
			var toVisitRoundLoops = [Int]()
			while let (index, isLeft) = toVisit.popLast() ?? toVisitRoundLoops.popLast().map({ ($0, false) }) {
				guard !isLeft else {
					numberByBody[index] = numberByBody.count
					continue
				}
				guard entered.insert(index).inserted else { continue }
				toVisit.append((index, true))
				let body = bodies[index]
				steps += body.items.count
				for item in body.items {
					if case let .place(use) = item.kind, case let .row(row) = body.levelUses[Int(use)].answer {
						let row = Row(body: index, row: row)
						usesByRow[row, default: []].append(Use(dependency: item.dependency, called: nil, leadsRoundLoop: false))
						rowsToVisit.append(row)
					}
				}
				for call in body.calls {
					let called = Int(call.body)
					let item = body.items[Int(call.spot)]
					let leadsRoundLoop = body.isInLoopOfCalls && bodies[called].loopOfCalls == body.loopOfCalls && !item.property.propertyType.isConstant
					if leadsRoundLoop {
						toVisitRoundLoops.append(called)
					} else {
						toVisit.append((called, false))
					}
					steps += call.answers.count
					for (calledRow, answer) in call.answers.enumerated() {
						if let row = Self.row(handedOnBy: answer, in: body) {
							let row = Row(body: index, row: row)
							let calledRow = Row(body: called, row: Int32(calledRow))
							usesByRow[row, default: []].append(Use(dependency: item.dependency, called: calledRow, leadsRoundLoop: leadsRoundLoop))
							callersByRow[calledRow, default: []].append((row, leadsRoundLoop))
						}
					}
				}
			}
			var wrappersByRow = [Row: Int]()
			var countByBody = [Int: Int32]()
			var wrappers = 0
			while !rowsToVisit.isEmpty {
				var rowsBehindNextWrapper = [Row]()
				var rowsByBody = [Int: [Row]]()
				while let row = rowsToVisit.popLast() {
					guard wrappersByRow[row] == nil else { continue }
					wrappersByRow[row] = wrappers
					rowsByBody[row.body, default: []].append(row)
					for (caller, leadsRoundLoop) in callersByRow[row] ?? [] {
						if leadsRoundLoop {
							rowsBehindNextWrapper.append(caller)
						} else {
							rowsToVisit.append(caller)
						}
					}
				}
				for (_, rows) in rowsByBody.sorted(by: { (numberByBody[$0.key] ?? 0) < (numberByBody[$1.key] ?? 0) }) {
					let firstPlaces = rows.map { row in
						(row: row, place: (usesByRow[row] ?? []).compactMap { use -> (dependency: Int32, position: Int32)? in
							guard let called = use.called else { return (use.dependency, -1) }
							guard wrappersByRow[called] == wrappers - (use.leadsRoundLoop ? 1 : 0) else { return nil }
							return (use.dependency, positions[called] ?? .max)
						}.min { $0 < $1 } ?? (.max, .max))
					}.sorted { $0.place < $1.place }
					for (index, first) in firstPlaces.enumerated() {
						// Rows that lead to one place first share a position.
						let isShared = index > 0 && firstPlaces[index - 1].place == first.place
						let position = (countByBody[first.row.body] ?? 0) - (isShared ? 1 : 0)
						positions[first.row] = position
						countByBody[first.row.body] = position + 1
					}
				}
				rowsToVisit = rowsBehindNextWrapper
				wrappers += 1
			}
		}

		/// The row of `body` that `answer` hands on, itself or a level read from it.
		private static func row(handedOnBy answer: TypeBody.Answer, in body: TypeBody) -> Int32? {
			let handed = if case let .level(use) = answer {
				body.levelUses[Int(use)].answer
			} else {
				answer
			}
			guard case let .row(row) = handed else { return nil }
			return row
		}
	}
}
