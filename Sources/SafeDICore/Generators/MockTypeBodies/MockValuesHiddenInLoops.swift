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

/// In which functions of one mock the values its loops keep (`TypeBodies.valuesKeptByLoops(_:)`) are hidden from the readers
/// outside the loop.
struct MockValuesHiddenInLoops {
	/// By body, then by the value's number: whether every way of the mock to the function hides the value. No element where
	/// some way does and another doesn't.
	fileprivate var isHiddenByBody = [Int: [Int32: Bool]]()
	/// The values that some function of the mock asks the places entered for.
	fileprivate(set) var valuesAskedFor = Set<Int32>()
	/// The values of `valuesAskedFor` that a type of the mock declares above the loop, so that an app hands them on too.
	fileprivate var valuesDeclaredAbove = Set<Int32>()
	/// By body: the rows that lead only to functions that hide what the rows hold, so no function of the mock takes them.
	fileprivate(set) var rowsLeftOut = [Int: [Int]]()

	/// Whether the value of the number `value` is hidden in the function of the body of the index `body`, or `nil` where that
	/// depends on the way to it.
	func isHidden(_ value: Int32, inBody body: Int) -> Bool? {
		isHiddenByBody[body]?[value]
	}

	/// The values that `call` hides from what it builds where the mock asks the places entered for them, and those of them that
	/// stay hidden where the loop comes back to a place entered before.
	///
	/// A caller that binds the label itself, after the call, hides a value in an app for good, and so does a call that builds
	/// the value. A value that no type above the loop declares comes from a test alone: 2.4.6 hands it on again at the place
	/// entered before, unless the call builds it.
	func valuesHidden(by call: TypeBody.Call) -> (all: [Int32], forGood: [Int32]) {
		let hidden = call.valuesHidden.filter(valuesAskedFor.contains)
		return (hidden, hidden.filter { call.valuesBuilt.contains($0) || call.valuesBoundLater.contains($0) && valuesDeclaredAbove.contains($0) })
	}
}

/// The types that hide or read a value that a loop of a module's mocks keeps, which each mock follows its own ways through.
///
/// SafeDI 2.4.6 wrote a mock out in one of two ways, and which readers get a value differs between them:
///
/// - A mock in which each property gives its value to a reader always or never had one function per property. A loop came back
///   to the function of a property that is also built from outside the loop, whatever stood between.
/// - Any other mock had its tree written out, and a loop came back to a place with what was hidden there.
///
/// Made once per module. The work grows with the dependencies of the module's types, where a loop keeps a value.
struct MockValuesKeptByLoops: Sendable {
	init(of module: TypeBodies) {
		valuesHiddenByNeed = module.numbersOfValuesKept.map(\.isHiddenByNeed)
		guard !valuesHiddenByNeed.isEmpty else { return }
		let values = module.numbersOfValuesKept.map { module.values[Int($0.value)] }
		let numbersByLabel = Dictionary(grouping: values.indices, by: { values[$0].property.label })
		for (index, body) in module.bodies.enumerated() {
			GenerationWork.record(body.scope.instantiable.dependencies.count, by: .answeringReadsFromAbove)
			for (label, needed) in module.neededFromAbove(by: body) {
				for number in numbersByLabel[label, default: []] where TypeBodies.isHidden(values[number], by: [label: needed]) {
					hidden[index, default: []].insert(Int32(number))
				}
			}
			let propertiesReceived = body.scope.instantiable.dependencies.compactMap(\.propertyReceivedOnlyIfAvailable)
			if !propertiesReceived.isEmpty {
				bodiesReceivingOnlyIfAvailable.insert(index)
			}
			for property in propertiesReceived {
				for number in numbersByLabel[property.label, default: []] where values[number].property == property.asUnwrappedProperty {
					read[index, default: []].insert(Int32(number))
				}
			}
		}
	}

	/// By number: whether a type of the loop hides the value because it needs the label in another form.
	private let valuesHiddenByNeed: [Bool]
	/// By body: the values that its type hides from what it builds.
	private var hidden = [Int: Set<Int32>]()
	/// By body: the values that its type receives only if available.
	private var read = [Int: Set<Int32>]()
	/// The bodies whose types receive something only if available.
	private var bodiesReceivingOnlyIfAvailable = Set<Int>()

	/// Where the mock that writes the functions of `reads` hides the values its loops keep.
	///
	/// The work grows with the calls of the functions the mock writes, times the values that its own loops keep.
	func hidden(inMockWriting reads: RootReads, of module: TypeBodies) -> MockValuesHiddenInLoops {
		var hidden = MockValuesHiddenInLoops()
		guard !valuesHiddenByNeed.isEmpty else { return hidden }
		// The bodies that hand each value on, in the order of the mock's functions.
		var bodiesByValue = [Int32: [Int]]()
		for function in reads.functions {
			for case let .keptByLoop(_, number) in module.bodies[function.body].items.lazy.map(\.kind) {
				bodiesByValue[number, default: []].append(function.body)
			}
		}
		GenerationWork.record(reads.functions.count, by: .findingLoopsOfMock)
		guard !bodiesByValue.isEmpty else { return hidden }
		let ways = Ways(among: reads.functions.map(\.body), in: module)
		let numbersHiddenByNeed = bodiesByValue.keys.sorted().filter { valuesHiddenByNeed[Int($0)] }
		let namesOfOverrides = module.namesOfOverrides(ofRoot: module.bodies[ways.bodies[0]])
		let answers = numbersHiddenByNeed.map { answersByProperty(of: $0, on: ways, namesOfOverrides: namesOfOverrides, in: module) }
		let isReading = ways.nodes.map { !$0.bodies.isDisjoint(with: bodiesReceivingOnlyIfAvailable) }
		let haveOneFunctionPerProperty = ways.haveOneFunctionPerProperty(answering: answers, isReading: isReading)
		lazy var entriesOfLoops = EntriesOfLoops(ofMockWriting: reads, in: module)
		let answersByNumber = zip(numbersHiddenByNeed, answers).reduce(into: [:]) { $0[$1.0] = $1.1 }
		for (number, bodies) in bodiesByValue.sorted(by: { $0.key < $1.key }) {
			let hiddenByProperty = haveOneFunctionPerProperty ? answersByNumber[number].flatMap { isHiddenByProperty(number, answering: $0, on: ways, in: module) } : nil
			let isHiddenByWay = hiddenByProperty ?? isHiddenByWay(number, on: ways, in: module)
			for body in bodies {
				if let isHidden = isHiddenByWay[body] {
					hidden.isHiddenByBody[body, default: [:]][number] = isHidden
				} else {
					hidden.valuesAskedFor.insert(number)
				}
			}
			if hidden.valuesAskedFor.contains(number), isDeclaredAboveLoop(number, enteredBy: entriesOfLoops, in: module) {
				hidden.valuesDeclaredAbove.insert(number)
			}
		}
		hidden.rowsLeftOut = rowsLeftOut(hiding: hidden, of: reads, in: module)
		return hidden
	}

	/// What the loops of one mock are entered with, and by which calls. Made once for a mock; the work grows with the rows and
	/// the calls of the functions it writes.
	private struct EntriesOfLoops {
		init(ofMockWriting reads: RootReads, in module: TypeBodies) {
			var steps = 0
			for function in reads.functions {
				let body = module.bodies[function.body]
				steps += body.rows.count + body.calls.count
				for (row, value) in body.rows.enumerated() where value.isEnteredWithLoop {
					rowsByValue[value.value, default: []].append(RowOfBody(body: function.body, row: row))
				}
				for (index, call) in body.calls.enumerated() {
					callersByBody[call.body, default: []].append((function.body, index))
				}
			}
			GenerationWork.record(steps, by: .findingLoopsOfMock)
		}

		private(set) var rowsByValue = [Int32: [RowOfBody]]()
		private(set) var callersByBody = [Int32: [(caller: Int, call: Int)]]()
	}

	/// Whether a type of the mock whose loops `entries` enter declares the value of the number `number` above the loop that
	/// keeps it: the loop is entered with what that type binds, or a mock is forwarded.
	///
	/// The work grows with the calls that hand the value on.
	private func isDeclaredAboveLoop(_ number: Int32, enteredBy entries: EntriesOfLoops, in module: TypeBodies) -> Bool {
		var pending = entries.rowsByValue[module.numbersOfValuesKept[Int(number)].value, default: []]
		var steps = pending.count
		defer { GenerationWork.record(steps, by: .findingLoopsOfMock) }
		var isFollowed = Set(pending)
		while let row = pending.popLast() {
			for (caller, call) in entries.callersByBody[Int32(row.body), default: []] {
				steps += 1
				let answer = module.bodies[caller].calls[call].answers[row.row]
				switch answer {
				case let .row(above):
					let rowAbove = RowOfBody(body: caller, row: Int(above))
					if isFollowed.insert(rowAbove).inserted {
						pending.append(rowAbove)
					}
				case .nothing, .notBoundYet:
					break
				case .item, .made, .forwarded, .field, .handed, .level:
					// What a mock offers as an override alone is no declaration of an app's.
					switch module.bodies[caller].origin(of: answer) {
					case .overrideOfOnlyIfAvailable, .takenForInstantiatingType:
						break
					case .declaredByType, .declaredByTypeBehindOverride, .takenInFrontOfForwarded, .takenForTypesBeneath, .madeForTypesBeneath, nil:
						return true
					}
				}
			}
		}
		return false
	}

	/// The rows of the values that loops keep which lead to no function that hands the value on, by body. A function that took
	/// one all the same would capture it, which Swift refuses in a `@Sendable` function where the value isn't `Sendable`.
	///
	/// The work grows with the rows of the functions the mock writes and what their calls hand.
	private func rowsLeftOut(hiding hidden: MockValuesHiddenInLoops, of reads: RootReads, in module: TypeBodies) -> [Int: [Int]] {
		guard !hidden.isHiddenByBody.values.allSatisfy({ !$0.values.contains(true) }) else { return [:] }
		let properties = Set(module.numbersOfValuesKept.map { module.values[Int($0.value)].property })
		var rowsByBody = [Int: [Int]]()
		var callers = [RowOfBody: [RowOfBody]]()
		var pending = [RowOfBody]()
		var steps = 0
		// A type that the mock builds where it is needed has no function, and reads what its call hands.
		let bodiesOfFunctions = Set(reads.functions.map(\.body))
		for function in reads.functions {
			let body = module.bodies[function.body]
			steps += body.rows.count + body.calls.reduce(0) { $0 + $1.answers.count }
			rowsByBody[function.body] = body.rows.indices.filter { properties.contains(module.values[Int(body.rows[$0].value)].property) }
			for row in rowsByBody[function.body, default: []] {
				let isRead = function.takesRowsAsShared || row < body.handedUses.count && !body.handedUses[row].isEmpty || body.reads(ofRow: row).contains { read in
					let spot = Int(body.reads[Int(read)].spot)
					return if spot < body.items.count, case let .keptByLoop(_, number) = body.items[spot].kind {
						hidden.isHidden(number, inBody: function.body) != true
					} else {
						true
					}
				} || body.uses(ofRow: row).contains { !bodiesOfFunctions.contains(Int(body.calls[Int($0.call)].body)) }
				if isRead {
					pending.append(RowOfBody(body: function.body, row: row))
				}
				for use in body.uses(ofRow: row) {
					callers[RowOfBody(body: Int(body.calls[Int(use.call)].body), row: Int(use.row)), default: []].append(RowOfBody(body: function.body, row: row))
				}
			}
		}
		var needed = Set(pending)
		while let row = pending.popLast() {
			steps += 1
			pending += callers[row, default: []].filter { needed.insert($0).inserted }
		}
		GenerationWork.record(steps, by: .findingLoopsOfMock)
		return rowsByBody.reduce(into: [:]) { result, element in
			let rows = element.value.filter { !needed.contains(RowOfBody(body: element.key, row: $0)) }
			if !rows.isEmpty {
				result[element.key] = rows
			}
		}
	}

	/// What each property of a mock that has one function per property is called with for one value, by node of `Ways`.
	fileprivate struct AnswersByProperty {
		/// Whether the property's type hides the value from what it builds.
		var isHiding: [Bool]
		/// Whether some call of the property hands the value on, and whether some call hides it.
		var states: [Set<Bool>]
		/// Whether the property hands the value to a reader, itself or through others, that another call hides it from.
		var isHandingToReaderOfBoth: [Bool]
		/// Whether `mock()` binds an override of the value under the value's own label and one call hands it to a reader that
		/// another call hides it from. SafeDI 2.4.6 could then not tell such a reader's one function which of the two it was called
		/// for, as it could by an override's name apart from the label.
		var isBoundUnderLabelForReaderOfBoth: Bool
	}

	private func answersByProperty(of number: Int32, on ways: Ways, namesOfOverrides: [Property: String], in module: TypeBodies) -> AnswersByProperty {
		let value = module.values[Int(module.numbersOfValuesKept[Int(number)].value)]
		return ways.answersByProperty(isHiding: ways.nodes.map { node in
			node.bodies.contains { hidden[$0]?.contains(number) == true } || node.propertyHandedToItself.map { value.isHidden(by: $0) } == true
		}, isReading: ways.nodes.map { $0.bodies.contains { read[$0]?.contains(number) == true } }, isBoundUnderLabel: namesOfOverrides[value.property.asUnwrappedProperty] == value.property.label)
	}

	/// Whether each body's function hides the value of the number `number` in a mock that has one function per property, and
	/// `nil` where one body builds two properties of which one hides it. A function that is called where the value is hidden
	/// and where it isn't reads the mock's own.
	private func isHiddenByProperty(_ number: Int32, answering answers: AnswersByProperty, on ways: Ways, in module: TypeBodies) -> [Int: Bool]? {
		// Only a type that needs the label in another form hides a value here, or a property that is handed to itself.
		guard ways.bodies.allSatisfy({ body in
			hidden[body]?.contains(number) == true || !module.bodies[body].calls.contains { $0.valuesHidden.contains(number) && $0.propertyHandedToItself(by: module.bodies[body]) == nil }
		}) else { return nil }
		let isHiddenByNode = answers.states.map { $0.contains(false) ? [false] : $0 }
		var isHiddenByBody = ways.stateByBody(isHiddenByNode)
		// What a function hands the types it builds outside its loop, those read as their own properties do.
		for body in ways.bodies where !module.bodies[body].isSendable {
			guard let item = module.bodies[body].items.firstIndex(where: { $0.isKeptByLoop(as: number) }) else { continue }
			let answer = TypeBody.Answer.item(Int32(item))
			let states = zip(module.bodies[body].calls, ways.nodesOfCallsByBody[body, default: []]).filter { $0.0.answers.contains(answer) }.reduce(into: Set<Bool>()) { $0.formUnion(isHiddenByNode[$1.1]) }
			if states.contains(false) {
				isHiddenByBody[body] = false
			}
		}
		return ways.bodies.allSatisfy { body in
			isHiddenByBody[body] != nil || !module.bodies[body].items.contains(where: { $0.isKeptByLoop(as: number) })
		} ? isHiddenByBody : nil
	}

	/// Whether each body's function hides the value of the number `number`, where every way to it does or none does. A way
	/// that comes back to a property it is already in finds what was hidden there, in whichever function builds the type now.
	private func isHiddenByWay(_ number: Int32, on ways: Ways, in module: TypeBodies) -> [Int: Bool] {
		var states = [Set<Bool>](repeating: [], count: ways.nodes.count)
		states[0] = [false]
		var pending = [0]
		var steps = 0
		let value = module.numbersOfValuesKept[Int(number)].value
		var enteredRowByBody = [Int32: Int?]()
		func isEnteredWithNothing(_ call: TypeBody.Call) -> Bool {
			let row: Int?
			if let known = enteredRowByBody[call.body] {
				row = known
			} else {
				let rows = module.bodies[Int(call.body)].rows
				steps += rows.count
				row = rows.firstIndex { $0.isEnteredWithLoop && $0.value == value }
				enteredRowByBody[call.body] = row
			}
			return row.map { call.answers[$0] == .nothing } ?? false
		}
		while let node = pending.popLast() {
			for caller in ways.nodes[node].bodies {
				for (call, built) in zip(module.bodies[caller].calls, ways.nodesOfCallsByBody[caller, default: []]) {
					steps += 1
					let staysInLoop = !module.bodies[caller].isRoot && module.bodies[Int(call.body)].loopOfCalls == module.bodies[caller].loopOfCalls
					let count = states[built].count
					// A type outside the loop that hides the value or has yet to bind it enters the loop with nothing, which hiding
					// changes nothing about.
					states[built].formUnion(call.valuesHidden.contains(number) ? [true] : staysInLoop ? states[node] : [hidden[caller]?.contains(number) == true || isEnteredWithNothing(call)])
					if states[built].count > count {
						pending.append(built)
					}
				}
			}
		}
		GenerationWork.record(steps, by: .findingLoopsOfMock)
		return ways.stateByBody(states)
	}

	/// The properties that a mock builds types for, and which types build which. The first node is the mocked type.
	fileprivate struct Ways {
		private struct FunctionOfProperty: Hashable {
			let property: Int
			/// The body, where a property's body in a `@Sendable` function and its other one are two nodes.
			let body: Int32?
		}

		struct Node {
			/// The bodies that build the property, one in a `@Sendable` function and one outside at the most.
			var bodies: Set<Int>
			/// The nodes of what they build, and of what builds the property.
			var built = Set<Int>()
			var builders = Set<Int>()
			/// The property, where a type beneath it needs the property itself from above. The function that builds it then
			/// declares it again, before it builds the rest, and hides every other form of the label from all of that.
			var propertyHandedToItself: Property?
		}

		init(among bodies: [Int], in module: TypeBodies, keepsBodiesApart: Bool = false) {
			self.bodies = bodies
			var nodeByFunction = [FunctionOfProperty: Int]()
			var propertyByIdentity = [MockTypePlaces.Identity: Int]()
			var nodesByBody = [Int: [Int]]()
			var steps = 0
			for body in bodies where module.bodies[body].isRoot {
				nodes.append(Node(bodies: [body]))
				nodesByBody[body] = [0]
			}
			for caller in bodies {
				for call in module.bodies[caller].calls {
					let identity = MockTypePlaces.Identity(of: call, in: module.bodies[caller], module: module)
					let property = propertyByIdentity[identity] ?? propertyByIdentity.count
					propertyByIdentity[identity] = property
					let function = FunctionOfProperty(property: property, body: keepsBodiesApart ? call.body : nil)
					let node = nodeByFunction[function] ?? nodes.count
					if node == nodes.count {
						nodeByFunction[function] = node
						nodes.append(Node(bodies: []))
						propertyOfNode.append(property)
					}
					if nodes[node].bodies.insert(Int(call.body)).inserted {
						nodesByBody[Int(call.body), default: []].append(node)
					}
					nodesOfCallsByBody[caller, default: []].append(node)
					if module.bodies[caller].items[Int(call.spot)].property.propertyType.isSendable {
						propertiesMadeByThreadSafeWrapper.insert(property)
					}
					if module.bodies[caller].isRoot, module.bodies[caller].instantiatesItself(call) {
						nodesInstantiatedByRoot.insert(node)
					}
					steps += call.answers.count
					if let property = call.propertyHandedToItself(by: module.bodies[caller]) {
						nodes[node].propertyHandedToItself = property
					}
				}
			}
			for caller in bodies {
				for node in nodesByBody[caller, default: []] {
					for built in nodesOfCallsByBody[caller, default: []] {
						nodes[node].built.insert(built)
						nodes[built].builders.insert(node)
					}
				}
			}
			let loops = ScopeGenerator.stronglyConnectedComponents(of: nodes.map(\.built))
			// The mocked type is one type, so a loop that builds it again is not entered from outside where only it enters.
			let mockedType = module.bodies[bodies[0]].scope.instantiable.concreteInstantiable
			let loopsOfMockedType = Set(zip(nodes, loops).dropFirst().lazy.filter { node, _ in node.bodies.contains { module.bodies[$0].scope.instantiable.concreteInstantiable == mockedType } }.map(\.1))
			isEnteredFromOutside = zip(nodes, loops).map { node, loop in node.builders.contains { loops[$0] != loop && ($0 != 0 || !loopsOfMockedType.contains(loop)) } }
			self.loops = loops
			GenerationWork.record(nodes.reduce(steps + nodes.count) { $0 + $1.built.count }, by: .findingLoopsOfMock)
		}

		/// What each property is called with for one value, where `isHiding` says which properties hide it from what they build
		/// and `isReading` which take it themselves. What the mocked type needs hides the value from what that type builds, and
		/// from nothing that `mock()` makes for the types beneath.
		func answersByProperty(isHiding: [Bool], isReading: [Bool], isBoundUnderLabel: Bool) -> AnswersByProperty {
			var states = [Set<Bool>](repeating: [], count: nodes.count)
			states[0] = [false]
			var pending = [0]
			var steps = 0
			while let node = pending.popLast() {
				steps += 1 + nodes[node].built.count
				for built in nodes[node].built where loops[built] != loops[node] || !isEnteredFromOutside[built] {
					let count = states[built].count
					states[built].formUnion(node == 0 ? isHiding[0] && nodesInstantiatedByRoot.contains(built) ? [true] : [false] : isHiding[node] ? [true] : states[node])
					if states[built].count > count {
						pending.append(built)
					}
				}
			}
			pending = nodes.indices.filter { states[$0].count > 1 && isReading[$0] }
			var isLeadingToReader = [Bool](repeating: false, count: nodes.count)
			while let node = pending.popLast() {
				guard !isLeadingToReader[node] else { continue }
				isLeadingToReader[node] = true
				// A type that hides the value leads to the reader itself, and nothing above it does through it.
				guard !isHiding[node] else { continue }
				steps += 1 + nodes[node].builders.count
				pending += nodes[node].builders
			}
			GenerationWork.record(steps, by: .findingLoopsOfMock)
			return AnswersByProperty(isHiding: isHiding, states: states, isHandingToReaderOfBoth: zip(states, isLeadingToReader).map { $0.contains(false) && $1 }, isBoundUnderLabelForReaderOfBoth: isBoundUnderLabel && nodes.indices.contains { isReading[$0] && states[$0].count > 1 })
		}

		/// Whether SafeDI 2.4.6 wrote one function per property, as it did where nothing but the mocked type calls a property of
		/// a loop twice, not counting a call that returns to a property it is made in, a second call of the property that the
		/// mocked type enters the loop at, and those of a property that leads to no type that receives something only if
		/// available but through that entry.
		///
		/// It declared each function where its walk first met the property. So none could hand the value of `mock()` on that it
		/// first met beneath a type that hides the value and binds `nil` for a reader that is also called where it isn't hidden.
		///
		/// The order of the mocked type's properties decided at which one 2.4.6 entered a loop. Here one that fits is enough, so
		/// that no order loses a value that another has.
		///
		/// The work grows with the calls between the mock's properties and with these times the values its loops keep, for each
		/// loop once per property it may be entered at until one fits.
		func haveOneFunctionPerProperty(answering values: [AnswersByProperty], isReading: [Bool]) -> Bool {
			guard !hasTypeBesideThreadSafeWrapper, !values.contains(where: \.isBoundUnderLabelForReaderOfBoth) else { return false }
			var steps = nodes.count
			defer { GenerationWork.record(steps, by: .findingLoopsOfMock) }
			// Whether the node leads to a reader, by ways that stay out of its loop from the first call on.
			var leadsOutToReader = isReading
			let membersByLoop = Dictionary(grouping: nodes.indices.dropFirst(), by: { loops[$0] })
			// A loop's number is lower than that of each that leads to it.
			for (loop, members) in membersByLoop.sorted(by: { $0.key < $1.key }) {
				for member in members where nodes[member].built.contains(where: { loops[$0] != loop && leadsOutToReader[$0] }) {
					leadsOutToReader[member] = true
				}
				guard members.contains(where: { node in nodes[node].built.contains { loops[$0] == loop } }) else { continue }
				defer {
					if members.contains(where: { leadsOutToReader[$0] }) {
						for member in members {
							leadsOutToReader[member] = true
						}
					}
				}
				guard members.contains(where: { leadsOutToReader[$0] }) else { continue }
				let calledFromOutside = members.flatMap { member in nodes[member].builders.filter { $0 != 0 && loops[$0] != loop }.map { _ in member } }
				let calledByMockedType = Set(members.filter { nodes[$0].builders.contains(0) })
				guard calledByMockedType.union(calledFromOutside).sorted().contains(where: { entry in
					var isLeadingToReader = Set(members.filter { $0 != entry && leadsOutToReader[$0] })
					var pending = Array(isLeadingToReader)
					while let node = pending.popLast() {
						steps += 1 + nodes[node].builders.count
						pending += nodes[node].builders.filter { $0 != entry && loops[$0] == loop && isLeadingToReader.insert($0).inserted }
					}
					let callsOfEntry = calledFromOutside.lazy.filter { $0 == entry }.count
					guard calledByMockedType.contains(entry) || callsOfEntry == 1, !calledFromOutside.contains(where: { $0 != entry && isLeadingToReader.contains($0) }) else { return false }
					// A walk in depth: every call leads to a property not met yet or returns to one it is made in.
					func properties(builtBy node: Int) -> [Int] {
						nodes[node].built.filter { loops[$0] == loop && ($0 == entry || isLeadingToReader.contains($0)) }.sorted()
					}
					var isMet = Set([entry])
					var isEntered = Set([entry])
					var hidingCounts = values.map { $0.isHiding[entry] ? 1 : 0 }
					var stack = [(node: entry, built: properties(builtBy: entry))]
					while let top = stack.last {
						steps += 1 + values.count
						guard let built = top.built.last else {
							isEntered.remove(top.node)
							for (index, value) in values.enumerated() where value.isHiding[top.node] {
								hidingCounts[index] -= 1
							}
							stack.removeLast()
							continue
						}
						stack[stack.count - 1].built.removeLast()
						if isMet.insert(built).inserted {
							guard !zip(hidingCounts, values).contains(where: { $0 > 0 && $1.isHandingToReaderOfBoth[built] }) else { return false }
							isEntered.insert(built)
							for (index, value) in values.enumerated() where value.isHiding[built] {
								hidingCounts[index] += 1
							}
							stack.append((built, properties(builtBy: built)))
						} else if !isEntered.contains(built) {
							return false
						}
					}
					return true
				}) else { return false }
			}
			return true
		}

		/// Whether a thread-safe builder or lazy wrapper in no loop makes a type whose own properties SafeDI 2.4.6 wrote no
		/// shared functions for: the wrapper’s property is built twice, or a property beneath it that is in no loop is built
		/// twice, is itself such a wrapper, or leads into a loop.
		private var hasTypeBesideThreadSafeWrapper: Bool {
			var builders = [Set<Int>](repeating: [], count: nodes.count)
			var built = builders
			var isInLoop = [Bool](repeating: false, count: nodes.count)
			for (node, element) in nodes.enumerated().dropFirst() {
				builders[propertyOfNode[node]].formUnion(element.builders.map { propertyOfNode[$0] })
				built[propertyOfNode[node]].formUnion(element.built.map { propertyOfNode[$0] })
				if element.built.contains(where: { loops[$0] == loops[node] }) {
					isInLoop[propertyOfNode[node]] = true
				}
			}
			GenerationWork.record(nodes.reduce(nodes.count) { $0 + $1.built.count }, by: .findingLoopsOfMock)
			return propertiesMadeByThreadSafeWrapper.contains { property in
				guard !isInLoop[property] else { return false }
				guard builders[property].count == 1 else { return true }
				var beneath = built[property].filter { !isInLoop[$0] }
				while let next = beneath.popFirst() {
					GenerationWork.record(1 + built[next].count, by: .findingLoopsOfMock)
					guard builders[next].count == 1, !propertiesMadeByThreadSafeWrapper.contains(next), !isInLoop[next] else { return true }
					beneath.formUnion(built[next])
				}
				return false
			}
		}

		/// Whether the property comes back to itself.
		func isInLoop(_ node: Int) -> Bool {
			nodes[node].built.contains { loops[$0] == loops[node] }
		}

		/// Whether some properties are in a loop.
		var haveLoop: Bool {
			nodes.enumerated().contains { node, element in element.built.contains { loops[$0] == loops[node] } }
		}

		/// Whether a property that `isHiding` doesn't name leads from the property `start` to one of `readers`.
		func isLeadingToReader(from start: Int, among readers: [Int], isHiding: [Bool]) -> Bool {
			let readers = Set(readers)
			var isFollowed = Set([start])
			var pending = [start]
			while let node = pending.popLast() {
				GenerationWork.record(1 + nodes[node].built.count, by: .findingLoopsOfMock)
				guard !readers.contains(node) else { return true }
				guard !isHiding[node] else { continue }
				pending += nodes[node].built.filter { isFollowed.insert($0).inserted }
			}
			return false
		}

		/// The bodies of the mock's functions.
		let bodies: [Int]
		private(set) var nodes = [Node]()
		/// By body: the node of what each of its calls builds, in the order of the calls.
		private(set) var nodesOfCallsByBody = [Int: [Int]]()
		/// By node: the property it stands for, which another node stands for too where its bodies are kept apart. The mocked
		/// type is none.
		private(set) var propertyOfNode = [-1]
		/// The properties of thread-safe builders and lazy wrappers.
		private(set) var propertiesMadeByThreadSafeWrapper = Set<Int>()
		/// The nodes of the properties that the mocked type instantiates itself.
		private(set) var nodesInstantiatedByRoot = Set<Int>()
		/// By node: the loop of properties it is in.
		let loops: [Int]
		/// By node: whether a type outside its loop builds the property.
		let isEnteredFromOutside: [Bool]

		/// By body: the one element of the `states` of the nodes it builds, and nothing where they hold both.
		func stateByBody(_ states: [Set<Bool>]) -> [Int: Bool] {
			var statesByBody = [Int: Set<Bool>]()
			for (node, states) in zip(nodes, states) {
				for body in node.bodies {
					statesByBody[body, default: []].formUnion(states)
				}
			}
			return statesByBody.compactMapValues { $0.count == 1 ? $0.first : nil }
		}
	}
}

extension TypeBody.Item {
	/// Whether the item binds the value of the number `number` that the body's loop keeps.
	fileprivate func isKeptByLoop(as number: Int32) -> Bool {
		if case .keptByLoop(_, number) = kind {
			true
		} else {
			false
		}
	}
}

extension Dependency {
	/// What the dependency receives only if available, under the label that a type above declares it by.
	fileprivate var propertyReceivedOnlyIfAvailable: Property? {
		switch source {
		case .received(onlyIfAvailable: true): property
		case let .aliased(fulfillingProperty, _, onlyIfAvailable: true): fulfillingProperty
		case .received(onlyIfAvailable: false), .aliased(_, _, onlyIfAvailable: false), .instantiated, .forwarded: nil
		}
	}
}

extension TypeBody {
	/// Whether the body's type declares the property that `call` builds, and not a mock for the types beneath it.
	func instantiatesItself(_ call: Call) -> Bool {
		let dependencies = scope.instantiable.dependencies
		let position = Int(items[Int(call.spot)].dependency)
		return dependencies.indices.contains(position) && dependencies[position].isInstantiated
	}
}

extension TypeBodies {
	/// By body: the rows that a type which the mocked type instantiates reads itself, where the mocked type hides them from it
	/// alone (`callsHandingValueHiddenByMockedType(_:ofRoot:)`) and every call of the mock builds the type as that property.
	/// SafeDI 2.4.6 wrote the property’s function once, with the `nil` of the first call.
	///
	/// The work grows with what the mocked type’s calls hand, and with the mock’s calls where one of them hides a row so.
	func rowsNeverRead(inMockWriting reads: RootReads) -> [Int: [Int]] {
		let root = bodies[reads.functions[0].body]
		let neededByRoot = neededFromAbove(by: root)
		guard !neededByRoot.isEmpty else { return [:] }
		var rowsByBody = [Int: [Int]]()
		for call in root.calls where root.instantiatesItself(call) {
			let rows = bodies[Int(call.body)].rows
			GenerationWork.record(rows.count, by: .findingLoopsOfMock)
			let valuesReadBeneath = Set(rows.indices.filter { rows[$0].isReadOnlyBeneath && root.origin(of: call.answers[$0]) == .overrideOfOnlyIfAvailable }.map { rows[$0].value })
			guard !valuesReadBeneath.isEmpty else { continue }
			let rowsHidden = rows.indices.filter { row in
				if case .nothing = call.answers[row] {
					!rows[row].isReadOnlyBeneath && valuesReadBeneath.contains(rows[row].value) && Self.isHidden(values[Int(rows[row].value)], by: neededByRoot)
				} else {
					false
				}
			}
			if !rowsHidden.isEmpty {
				rowsByBody[Int(call.body)] = rowsHidden
			}
		}
		guard !rowsByBody.isEmpty else { return [:] }
		var properties = [Int: Set<MockTypePlaces.Identity>]()
		for function in reads.functions {
			let body = bodies[function.body]
			GenerationWork.record(body.calls.count, by: .findingLoopsOfMock)
			for call in body.calls where rowsByBody[Int(call.body)] != nil {
				properties[Int(call.body), default: []].insert(MockTypePlaces.Identity(of: call, in: body, module: self))
			}
		}
		return rowsByBody.filter { properties[$0.key]?.count == 1 }
	}

	/// Those of `calls`, which the mock's root of the index `root` makes, that hand on the value of their row although the
	/// mocked type needs the label in another form: where SafeDI 2.4.6 wrote one function per property, one that is also
	/// called where nothing hides the value read the mock's own, whoever called it.
	///
	/// The work grows with the bodies beneath the root and their calls, once for each value among `calls`.
	func callsHandingValueHiddenByMockedType(_ calls: [(call: Int, row: Int)], ofRoot root: Int) -> [(call: Int, row: Int)] {
		var bodiesOfMock = [root]
		var isOfMock = Set(bodiesOfMock)
		var position = 0
		while position < bodiesOfMock.count {
			let called = bodies[bodiesOfMock[position]].calls
			GenerationWork.record(1 + called.count, by: .findingLoopsOfMock)
			bodiesOfMock += called.map { Int($0.body) }.filter { isOfMock.insert($0).inserted }
			position += 1
		}
		let ways = MockValuesKeptByLoops.Ways(among: bodiesOfMock, in: self, keepsBodiesApart: true)
		guard ways.haveLoop else { return [] }
		let namesOfOverrides = namesOfOverrides(ofRoot: bodies[root])
		let neededByBody = bodiesOfMock.reduce(into: [:]) { $0[$1] = neededFromAbove(by: bodies[$1]) }
		let isReadingAny = ways.nodes.map { node in node.bodies.contains { bodies[$0].scope.instantiable.dependencies.contains { $0.propertyReceivedOnlyIfAvailable != nil } } }
		GenerationWork.record(bodiesOfMock.reduce(0) { $0 + bodies[$1].scope.instantiable.dependencies.count }, by: .findingLoopsOfMock)
		return Dictionary(grouping: calls) { values[Int(bodies[Int(bodies[root].calls[$0.call].body)].rows[$0.row].value)] }.flatMap { value, calls -> [(call: Int, row: Int)] in
			let isReading = ways.nodes.map { node in node.bodies.contains { bodies[$0].scope.instantiable.dependencies.contains { $0.propertyReceivedOnlyIfAvailable?.asUnwrappedProperty == value.property } } }
			let isHiding = ways.nodes.map { node in
				node.bodies.contains { Self.isHidden(value, by: neededByBody[$0, default: [:]]) } || node.propertyHandedToItself.map { value.isHidden(by: $0) } == true
			}
			let answers = ways.answersByProperty(isHiding: isHiding, isReading: isReading, isBoundUnderLabel: namesOfOverrides[value.property.asUnwrappedProperty] == value.property.label)
			guard ways.haveOneFunctionPerProperty(answering: [answers], isReading: isReadingAny) else { return [] }
			let propertiesRead = Set(isReading.indices.filter { isReading[$0] && answers.states[$0].contains(false) }.map { ways.propertyOfNode[$0] })
			let readers = isReading.indices.filter { node in
				isReading[node] && (answers.states[node].contains(false) || propertiesRead.contains(ways.propertyOfNode[node]) && (ways.isInLoop(node) || ways.nodes[node].builders.contains(where: ways.isInLoop)))
			}
			return calls.filter { call, _ in
				ways.isLeadingToReader(from: ways.nodesOfCallsByBody[root, default: []][call], among: readers, isHiding: isHiding)
			}
		}
	}
}
