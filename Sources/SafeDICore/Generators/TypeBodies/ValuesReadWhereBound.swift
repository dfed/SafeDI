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

/// The functions of a root that capture a value where a type binds it, in place of taking a parameter, which would name the
/// value’s type (`RootReads.readWhereBound(valuesWhere:)`).
///
/// They are those that call a library or build what a library’s places hold, and the types’ functions between those and what
/// binds the value. Each is declared in every function that binds such a value and leads to it, before the first item that does,
/// under the same name: SafeDI 2.4.6 wrote a library’s call once for each of these callers too. A function that nothing hands the
/// value reads `nil` there.
///
/// A function takes the value as before where:
/// - the value stands in a lazy wrapper, which names its type wherever it is made;
/// - the capture would read another value, under another name or in a loop of builders, or belongs to an `actor`;
/// - it would be written more often than the root has functions, since the functions it would be declared in are written more than
///   once themselves, whose number could double with each library beneath another, or it would be declared in itself.
struct ValuesReadWhereBound {
	/// The rows whose value their function captures, by their index among the root’s.
	fileprivate(set) var rows = [Int]()
	/// The functions that capture a value, by their index among the root’s, by the function and the item they are declared in and
	/// before, in the order of their indexes.
	fileprivate(set) var functionsByPlace = [Int: [Int: [Int]]]()
	/// Those functions.
	fileprivate(set) var functions = Set<Int>()
	/// Those that no `@Sendable` closure calls, though their body asks for `@Sendable`: the function they are declared in is
	/// `@Sendable`, and what they capture stays in it.
	fileprivate(set) var functionsNotSendable = Set<Int>()
	/// The names under which a function binds what those declared in it capture, by the function.
	fileprivate(set) var namesBound = [Int: Set<String>]()
	/// The names under which those declared in a function read a value that nothing hands them there, by the function.
	fileprivate(set) var namesOfNothing = [Int: Set<String>]()

	/// What the functions of `reads` capture of the values that `isToRead` names, by their index among the module’s, or `nil`
	/// where they capture none.
	static func find(in reads: RootReads, valuesWhere isToRead: (_ value: Int32) -> Bool) -> ValuesReadWhereBound? {
		var search = SearchForValuesReadWhereBound(reads: reads)
		let found = search.found(valuesWhere: isToRead)
		GenerationWork.record(search.steps, by: .settlingReadsOfRoot)
		return found
	}
}

/// Finds what the functions of a root capture where a type binds it (`ValuesReadWhereBound`).
private struct SearchForValuesReadWhereBound {
	init(reads: RootReads) {
		self.reads = reads
	}

	/// What the functions capture of the values that `isToRead` names, or `nil` where they capture none.
	///
	/// It looks once at each row of the functions that lead to a place. Where it finds such a value, it looks at the calls of the
	/// functions that read one, and again for each time that it leaves some of them out, with all that read the same value
	/// through them.
	mutating func found(valuesWhere isToRead: (_ value: Int32) -> Bool) -> ValuesReadWhereBound? {
		for function in reads.functions.indices.dropFirst() where !isType(function) {
			read(valuesWhere: isToRead, in: function)
		}
		guard !names.isEmpty else { return nil }
		for function in reads.functions.indices.dropFirst() where isType(function) {
			read(valuesWhere: isToRead, in: function)
		}
		findCalls()
		while !names.isEmpty {
			let rowsToTake = settlePlaces()
			guard !rowsToTake.isEmpty else {
				found.rows = Array(names.keys)
				findFunctionsNotSendable()
				return found
			}
			var toVisit = Array(rowsToTake)
			while let row = toVisit.popLast() {
				guard names.removeValue(forKey: row) != nil else { continue }
				toVisit += rowsReadingThrough[row] ?? []
			}
		}
		return nil
	}

	private(set) var steps = 0

	/// A call of a function by another.
	private struct Caller {
		let function: Int
		let call: TypeBody.Call
	}

	private let reads: RootReads
	private var found = ValuesReadWhereBound()
	/// The calls of each function that captures a value, or might.
	private var callers = [[Caller]]()
	/// The name each row is read by whose value its function captures, by its index among the root’s.
	private var names = [Int: String]()
	private var functionsByRow = [Int: Int]()
	/// The rows whose value a function captures as the function around it does, by the row of that one.
	private var rowsReadingThrough = [Int: [Int]]()

	private func isType(_ function: Int) -> Bool {
		switch reads.body(of: function).kind {
		case .type:
			true
		case .libraryCall, .level, .placeBuilder:
			false
		}
	}

	/// Notes the rows of `function` whose value it can capture, and the name each is bound under.
	private mutating func read(valuesWhere isToRead: (_ value: Int32) -> Bool, in function: Int) {
		let body = reads.body(of: function)
		switch body.kind {
		case .placeBuilder:
			// What a level’s function takes for what its places hold is a closure that each caller writes, so none is declared.
			return
		case .type, .libraryCall, .level:
			steps += body.rows.count
		}
		var namesOfRows = [Int: String]()
		for (position, held) in body.rows.enumerated() where isToRead(held.value) {
			let row = reads.functions[function].firstRow + position
			let taken = reads.rows[row]
			let name = reads.value(of: held).property.label
			guard taken.isParameter, !taken.form.contains(.isLazy), !taken.takesMaker, !taken.isReadByClosureForActor, !taken.isSentToActor, !taken.isCapturedByActor,
			      !body.ownNames.contains(name)
			else { continue }
			namesOfRows[row] = name
		}
		guard !namesOfRows.isEmpty, canCapture(function) else { return }
		for (row, name) in namesOfRows {
			names[row] = name
			functionsByRow[row] = function
		}
	}

	/// Whether `function` can be declared in each of its callers: the root writes it among its own, and nothing else asks for
	/// another place or form.
	private func canCapture(_ function: Int) -> Bool {
		let body = reads.body(of: function)
		let firstRow = reads.functions[function].firstRow
		let rows = reads.rows[firstRow..<firstRow + body.rows.count]
		return reads.functions[function].sharedName == nil && !body.isDeclaredOncePerModule && reads.places[function] == nil
			&& !rows.contains { $0.madeMember != nil || $0.takesMaker }
			&& Set(names(ofRootValuesReadBy: function)).isDisjoint(with: namesTaken(by: function))
	}

	/// The names of the values of the root’s that `function` captures (`RootReads.Row.capturedValue`).
	private func names(ofRootValuesReadBy function: Int) -> [String] {
		let (first, root) = (reads.functions[function], reads.body(of: 0))
		return reads.body(of: function).rows.indices.compactMap { reads.rows[first.firstRow + $0].capturedValue }.map { value in
			value >= root.items.count ? root.name(ofForwarded: value - root.items.count, isHandedOn: true) : root.name(of: root.items[value].property)
		}
	}

	/// The names that `function` takes values under, or captures those that a type binds.
	private func namesTaken(by function: Int) -> [String] {
		let firstRow = reads.functions[function].firstRow
		return reads.body(of: function).rows.enumerated().compactMap { position, held in
			let taken = reads.rows[firstRow + position]
			return taken.exists && taken.capturedValue == nil ? reads.value(of: held).property.label : nil
		}
	}

	private mutating func findCalls() {
		callers = [[Caller]](repeating: [], count: reads.functions.count)
		for (function, written) in reads.functions.enumerated() where written.sharedName == nil {
			let calls = reads.body(of: function).calls
			steps += calls.count
			for call in calls where !call.isInPlace {
				callers[reads.function(ofBody: call.body)].append(Caller(function: function, call: call))
			}
		}
	}

	/// The rows of `function` whose value it captures.
	private func rowsRead(by function: Int) -> [Int] {
		let first = reads.functions[function].firstRow
		return (first..<first + reads.body(of: function).rows.count).filter { names[$0] != nil }
	}

	/// What a caller has for a value that a function captures.
	private enum Hold: Equatable {
		/// The caller binds it before the call, under the name it is captured by.
		case bound
		/// The caller captures it too, under the same name.
		case captured(row: Int)
		/// The caller has none.
		case nothing
		/// The caller has it in another form or under another name.
		case otherwise
	}

	/// What `caller` has for the row `row` of `function`, which captures it.
	private func hold(ofRow row: Int, of function: Int, by caller: Caller) -> Hold {
		let position = row - reads.functions[function].firstRow
		guard reads.form(handedBy: caller.call, atRow: position, in: caller.function, to: row).contains(.exists) else { return .nothing }
		switch reads.answer(toRow: position, handedBy: caller.call, of: caller.function) {
		case let .item(item):
			let body = reads.body(of: caller.function)
			let bound = body.items[Int(item)]
			return isType(caller.function) && bound.loop < 0 && Int(item) < Self.itemWritten(with: caller.call, in: body) && body.name(of: bound.property) == names[row] ? .bound : .otherwise
		case let .row(above):
			let rowAbove = reads.index(ofRow: above, in: caller.function)
			return names[rowAbove] == names[row] ? .captured(row: rowAbove) : .otherwise
		case .nothing, .notBoundYet, .made, .forwarded, .field, .handed, .level:
			return .otherwise
		}
	}

	/// The item whose lines hold `call`: the first member of its loop, where it is in one.
	private static func itemWritten(with call: TypeBody.Call, in body: TypeBody) -> Int {
		let spot = Int(call.spot)
		return body.items.indices.contains(spot) && body.items[spot].loop >= 0 ? Int(body.items[spot].loop) : spot
	}

	/// Finds where each function that captures a value is declared, and returns the rows whose value has to be taken as a
	/// parameter instead: none once every function reads the value that it would be handed.
	private mutating func settlePlaces() -> Set<Int> {
		found.functions = Set(names.keys.compactMap { functionsByRow[$0] })
		found.namesBound = [:]
		found.namesOfNothing = [:]
		found.functionsByPlace = [:]
		rowsReadingThrough = [:]
		var rowsToTake = Set<Int>()
		var declared = [Int: [(item: Int, function: Int)]]()
		var calledBesides = [Int: [Int]]()
		for function in found.functions.sorted() {
			let rows = rowsRead(by: function)
			for caller in callers[function] {
				steps += rows.count
				let holds = rows.map { (row: $0, hold: hold(ofRow: $0, of: function, by: caller)) }
				let isDeclaredThere = isType(caller.function) && (!found.functions.contains(caller.function) || holds.contains { $0.hold == .bound })
				for (row, hold) in holds {
					switch hold {
					case .bound where isDeclaredThere:
						found.namesBound[caller.function, default: []].insert(names[row] ?? "")
					case .nothing where isDeclaredThere:
						found.namesOfNothing[caller.function, default: []].insert(names[row] ?? "")
					case let .captured(above):
						rowsReadingThrough[above, default: []].append(row)
					case .bound, .nothing, .otherwise:
						rowsToTake.insert(row)
					}
				}
				if isDeclaredThere {
					declared[caller.function, default: []].append((Self.itemWritten(with: caller.call, in: reads.body(of: caller.function)), function))
				} else {
					calledBesides[caller.function, default: []].append(function)
				}
			}
		}
		guard rowsToTake.isEmpty else { return rowsToTake }
		var holders = [Int: Set<Int>]()
		for (holder, calls) in declared {
			var visited = Set<Int>()
			for (item, first) in calls.sorted(by: { ($0.item, $0.function) < ($1.item, $1.function) }) {
				var toVisit = [first]
				while let function = toVisit.popLast() {
					steps += 1
					guard visited.insert(function).inserted else { continue }
					found.functionsByPlace[holder, default: [:]][item, default: []].append(function)
					holders[function, default: []].insert(holder)
					toVisit += calledBesides[function] ?? []
				}
			}
			for item in (found.functionsByPlace[holder] ?? [:]).keys {
				found.functionsByPlace[holder]?[item]?.sort()
			}
			// One name can’t stand for a value and for none.
			let namesOfBoth = (found.namesBound[holder] ?? []).intersection(found.namesOfNothing[holder] ?? [])
			for function in visited {
				rowsToTake.formUnion(rowsRead(by: function).filter { names[$0].map(namesOfBoth.contains) == true })
			}
		}
		for function in functionsWrittenTooOften(holders: holders) {
			rowsToTake.formUnion(rowsRead(by: function))
		}
		return rowsToTake
	}

	/// The functions that would be written more often than the root has functions, since those they are declared in are written
	/// more than once themselves, and those that would be declared in themselves: the ones the others stand in alone.
	private mutating func functionsWrittenTooOften(holders: [Int: Set<Int>]) -> [Int] {
		var held = [Int: [Int]]()
		var holdersLeft = [Int: Int]()
		var timesWritten = [Int: Int]()
		for (function, holders) in holders {
			steps += holders.count
			timesWritten[function] = holders.count { !found.functions.contains($0) }
			for holder in holders where found.functions.contains(holder) {
				held[holder, default: []].append(function)
				holdersLeft[function, default: 0] += 1
			}
		}
		var tooOften = [Int]()
		var toVisit = holders.keys.filter { holdersLeft[$0] == nil }
		while let function = toVisit.popLast() {
			steps += 1 + (held[function]?.count ?? 0)
			let times = timesWritten[function] ?? 0
			if times > reads.functions.count {
				tooOften.append(function)
			}
			for inner in held[function] ?? [] {
				// What stands in one written too often is written as often as the root has functions once that one takes its values.
				timesWritten[inner, default: 0] += min(times, reads.functions.count)
				holdersLeft[inner, default: 0] -= 1
				if holdersLeft[inner] == 0 {
					toVisit.append(inner)
				}
			}
		}
		return tooOften + holdersLeft.filter { $0.value > 0 }.keys
	}

	/// Finds the functions that no `@Sendable` closure leads to from where they are declared.
	private mutating func findFunctionsNotSendable() {
		var sendable = Set<Int>()
		var toVisit = [Int]()
		var called = [Int: [Int]]()
		for function in found.functions where reads.body(of: function).isSendable {
			for caller in callers[function] {
				steps += 1
				if isMadeInSendableClosure(caller, calling: function) {
					toVisit.append(function)
				} else {
					called[caller.function, default: []].append(function)
				}
			}
		}
		while let function = toVisit.popLast() {
			guard sendable.insert(function).inserted else { continue }
			toVisit += called[function] ?? []
		}
		found.functionsNotSendable = found.functions.filter { reads.body(of: $0).isSendable && !sendable.contains($0) }
	}

	/// Whether `caller` makes its call of `function` in a `@Sendable` closure, and not only in a `@Sendable` function.
	private func isMadeInSendableClosure(_ caller: Caller, calling function: Int) -> Bool {
		let body = reads.body(of: caller.function)
		let spot = Int(caller.call.spot)
		let isInClosure = body.items.indices.contains(spot) && body.items[spot].property.propertyType.isSendable
			|| caller.call.within.contains { body.calls[Int($0)].handsSendableClosure }
		return switch (body.kind, reads.body(of: function).kind) {
		case let (.level(key), _), let (.libraryCall, .level(key)):
			isInClosure || key.isSendable || !body.isSendable
		case (.type, _), (.libraryCall, _), (.placeBuilder, _):
			isInClosure || !body.isSendable
		}
	}
}
