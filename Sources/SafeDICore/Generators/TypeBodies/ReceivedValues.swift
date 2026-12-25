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

/// The value each receive of the trees a module's production roots build is handed, wherever one of them builds its type,
/// read from the module's bodies (`TypeBodies`) as the code laid out from them hands it: what a body binds answers a read
/// there, and what it reads from above is what its callers' answers are, over every call.
///
/// Around received dependencies nothing provides (`unfulfilledReceiveLocations`), a body that receives one stands for the
/// declaration the bodies beneath it read, wherever nothing above it gives the value.
///
/// The work grows with the calls and their rows, and with the values a row takes from several callers, never with the paths
/// to it.
struct ReceivedValues {
	init(in module: TypeBodies, around unfulfilledReceiveLocations: Set<Dependency.DeclarationLocation>) {
		self.module = module
		unfulfilledReceivesByBody = module.bodies.map { body in
			unfulfilledReceiveLocations.isEmpty ? [] : body.scope.instantiable.dependencies.filter { $0.declarationLocation.map(unfulfilledReceiveLocations.contains) == true }
		}
		findValuesOfRows()
	}

	private let module: TypeBodies
	/// The receives and aliases of each body's type that nothing provides somewhere.
	private let unfulfilledReceivesByBody: [[Dependency]]
	/// What each row of each body is handed, each value once, where neither the declaration that gives it nor a receive between
	/// the two has exactly the property a required receive of the row asks for: there, `generate` reports such a receive.
	private var valuesByRow = [[[ReceivedValueSupply.Value]]]()
	/// What each row of each body is handed, each value once, where that declaration or a receive between has that property.
	private var valuesGivenExactlyByRow = [[[ReceivedValueSupply.Value]]]()
	/// Whether a call hands each row of each body nothing, as no declaration above it provides the row's value.
	private var isUnprovidedByRow = [[Bool]]()
	private var work = 0

	/// The supplies, each once, and the types the bodies construct.
	func supplies() -> ReceivedValueSupplies {
		var supplies = [ReceivedValueSupply]()
		for (index, body) in module.bodies.enumerated() {
			let receivingType = body.scope.instantiable.concreteInstantiable
			for read in body.reads {
				let isAlias = Int(read.spot) < body.items.count
				let label = isAlias ? body.items[Int(read.spot)].property.label : module.values[Int(read.value)].property.label
				let unfulfilledReceive = unfulfilledReceivesByBody[index].first { $0.property.label == label }
				guard case let .row(row) = read.answer else {
					if let value = value(of: read.answer, in: body) {
						supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: value))
					}
					continue
				}
				var values = valuesByRow[index][Int(row)]
				if isUnprovidedByRow[index][Int(row)] {
					// An alias reads what the body itself receives, unless it is reported itself.
					let receiveBesideAlias = isAlias && unfulfilledReceive == nil ? receive(standingFor: Int(row), of: index) : nil
					values.append(receiveBesideAlias.map { .unfulfilled(supplier(of: $0, in: body)) } ?? .passedNil(.noProvidingDeclaration))
				}
				for value in values {
					let handed: ReceivedValueSupply.Value = switch value {
					case .passedNil(.providerNotYetBuilt):
						value
					case .declaration, .passedNil(.noProvidingDeclaration), .unfulfilled:
						unfulfilledReceive == nil ? value : .unfulfilled(nil)
					}
					supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: handed))
				}
				for value in valuesGivenExactlyByRow[index][Int(row)] {
					supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: value))
				}
			}
		}
		GenerationWork.record(work + supplies.count, by: .findingReceivedValueSupplies)
		return ReceivedValueSupplies(supplies: supplies.uniqued(), constructedTypes: module.bodies.map(\.scope.instantiable.concreteInstantiable).uniqued())
	}

	/// Finds what each row is handed, over the graph of the rows, each with an arrow to every row a call passes it on to:
	/// rows that pass values round to one another are handed the same ones, and a row handed only what one other holds shares
	/// its list, so a chain of types that pass a label on copies nothing. A row is in the graph twice, the second time for what
	/// it is given exactly as a required receive asks for it (`valuesGivenExactlyByRow`): an arrow from the first leads to the
	/// second where the row's body receives the value itself.
	private mutating func findValuesOfRows() {
		let firstRows = module.bodies.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.rows.count) }
		let rowCount = firstRows.last ?? 0
		var arrows = [Set<Int>](repeating: [], count: rowCount * 2)
		var handedByCalls = [[ReceivedValueSupply.Value]](repeating: [], count: arrows.count)
		// Rows nothing above a root provides, which each caller that receives the label itself answers from there on.
		var pending = [Int]()
		var bodies = [Int](repeating: 0, count: rowCount)
		for (index, body) in module.bodies.enumerated() {
			// The rows the body's own receives read, each of exactly the property of its receive. An alias declares another.
			let receivedRows = Set(body.reads.compactMap { read in
				if Int(read.spot) >= body.items.count, case let .row(row) = read.answer {
					Int(row)
				} else {
					nil
				}
			})
			for row in body.rows.indices {
				bodies[firstRows[index] + row] = index
				if body.isRoot {
					pending.append(firstRows[index] + row)
				}
				for use in body.uses(ofRow: row) {
					let used = firstRows[Int(body.calls[Int(use.call)].body)] + Int(use.row)
					arrows[firstRows[index] + row].insert(receivedRows.contains(row) ? rowCount + used : used)
					arrows[rowCount + firstRows[index] + row].insert(rowCount + used)
				}
			}
			for call in body.calls {
				for (row, answer) in call.answers.enumerated() {
					work += 1
					guard let value = value(of: answer, in: body) else { continue }
					let handedTo = firstRows[Int(call.body)] + row
					let readValue = module.values[Int(module.bodies[Int(call.body)].rows[row].value)]
					handedByCalls[isExact(answer, in: body, for: readValue) ? rowCount + handedTo : handedTo].append(value)
				}
			}
		}
		var isUnprovided = [Bool](repeating: false, count: rowCount)
		while let row = pending.popLast() {
			guard !isUnprovided[row] else { continue }
			isUnprovided[row] = true
			work += arrows[row].count
			if let receive = receive(standingFor: row - firstRows[bodies[row]], of: bodies[row]) {
				for use in arrows[row].sorted() {
					handedByCalls[use].append(.unfulfilled(supplier(of: receive, in: module.bodies[bodies[row]])))
				}
			} else {
				// Nothing is handed on, exactly or not, so each row stays the first of its two.
				pending += arrows[row].sorted().map { $0 % rowCount }
			}
		}

		// A component is numbered after every one it hands values to.
		let componentByRow = ScopeGenerator.stronglyConnectedComponents(of: arrows)
		var rowsByComponent = [[Int]](repeating: [], count: (componentByRow.max() ?? -1) + 1)
		var callersByComponent = [[Int]](repeating: [], count: rowsByComponent.count)
		for (row, component) in componentByRow.enumerated() {
			rowsByComponent[component].append(row)
			for use in arrows[row] where componentByRow[use] != component {
				callersByComponent[componentByRow[use]].append(component)
			}
		}
		var valuesByComponent = [[ReceivedValueSupply.Value]](repeating: [], count: rowsByComponent.count)
		for component in rowsByComponent.indices.reversed() {
			let handed = rowsByComponent[component].flatMap { handedByCalls[$0] }
			let callers = Set(callersByComponent[component]).sorted().filter { !valuesByComponent[$0].isEmpty }
			work += handed.count + callers.count
			if handed.isEmpty, let onlyCaller = callers.first, callers.count == 1 {
				valuesByComponent[component] = valuesByComponent[onlyCaller]
			} else {
				let values = handed + callers.flatMap { valuesByComponent[$0] }
				work += values.count
				valuesByComponent[component] = values.uniqued()
			}
		}
		valuesByRow = module.bodies.enumerated().map { index, body in
			body.rows.indices.map { valuesByComponent[componentByRow[firstRows[index] + $0]] }
		}
		valuesGivenExactlyByRow = module.bodies.enumerated().map { index, body in
			body.rows.indices.map { valuesByComponent[componentByRow[rowCount + firstRows[index] + $0]] }
		}
		isUnprovidedByRow = module.bodies.enumerated().map { index, body in
			body.rows.indices.map { isUnprovided[firstRows[index] + $0] }
		}
	}

	/// The receive of `body` that stands for `row` in the bodies beneath it where nothing above provides the row's value, or
	/// `nil` where the body makes no such receive, or one that something provides everywhere.
	private func receive(standingFor row: Int, of body: Int) -> Dependency? {
		let read = module.values[Int(module.bodies[body].rows[row].value)]
		return unfulfilledReceivesByBody[body].first { $0.source.isReceived && $0.property.label == read.property.label && TypeBodies.form(of: read, givenBy: $0.property) != nil }
	}

	/// The supplier that names `receive`, which `body` makes.
	private func supplier(of receive: Dependency, in body: TypeBody) -> ReceivedValueSupply.Supplier {
		ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: receive.property.label)
	}

	/// Whether `answer` is a declaration of exactly the property a required receive of `value` asks for, or of a lazy wrapper
	/// it takes the instance of: a receive of an optional takes only a declaration of the optional.
	private func isExact(_ answer: TypeBody.Answer, in body: TypeBody, for value: TypeBody.ReadValue) -> Bool {
		switch answer {
		case let .item(item), let .made(item):
			!value.acceptsOptional || body.items[Int(item)].property.typeDescription.isOptional
		case let .forwarded(position):
			!value.acceptsOptional || body.forwarded[Int(position)].typeDescription.isOptional
		case .nothing, .notBoundYet, .row, .field, .handed, .level:
			// Of these a query meets only a row and a read that finds nothing, as `value(of:in:)` says of the others.
			false
		}
	}

	/// The value `answer` hands a read in `body`, or `nil` where it is what `body` itself is handed.
	private func value(of answer: TypeBody.Answer, in body: TypeBody) -> ReceivedValueSupply.Value? {
		let label: String
		switch answer {
		case let .item(item), let .made(item):
			label = body.items[Int(item)].property.label
		case let .forwarded(position):
			label = body.forwarded[Int(position)].label
		case .nothing, .notBoundYet:
			return .passedNil(.providerNotYetBuilt)
		case .row, .field, .handed, .level:
			// A query builds each library type in place (`DependencyTreeGenerator.receivedValueSupplies()`), so no body it reads
			// is a level of a library, which alone holds a field or is handed values.
			return nil
		}
		return .declaration(ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: label))
	}
}
