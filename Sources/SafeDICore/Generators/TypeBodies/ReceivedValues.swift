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
			unfulfilledReceiveLocations.isEmpty || body.isLoopValue ? [] : body.scope.instantiable.dependencies.filter { $0.declarationLocation.map(unfulfilledReceiveLocations.contains) == true }
		}
		for (body, receives) in zip(module.bodies, unfulfilledReceivesByBody) {
			for receive in receives where receive.source.isReceived {
				unfulfilledPropertyBySupplier[ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: receive.property.label)] = receive.property
			}
		}
		findValuesOfRows()
	}

	private let module: TypeBodies
	/// The receives and aliases of each body's type that nothing provides somewhere.
	private let unfulfilledReceivesByBody: [[Dependency]]
	/// The property each of those receives has, by the supplier that names it. A type's bodies declare the same.
	private var unfulfilledPropertyBySupplier = [ReceivedValueSupply.Supplier: Property]()
	/// What each row of each body is handed, each value once.
	private var valuesByRow = [[[ReceivedValueSupply.Value]]]()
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
				let row: Int32
				let holder: Int
				switch read.answer {
				case let .row(own):
					(row, holder) = (own, index)
				case let .loop(shared):
					(row, holder) = (shared, Int(body.loopValue))
				case .item, .made, .forwarded, .nothing:
					if let value = value(of: read.answer, in: body) {
						supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: value))
					}
					continue
				}
				var values = valuesByRow[holder][Int(row)]
				if isUnprovidedByRow[holder][Int(row)] {
					// An alias reads what the body itself receives, unless it hides that under its own name or is reported itself.
					let receiveBesideAlias = isAlias && unfulfilledReceive == nil && label != module.values[Int(read.value)].property.label ? receive(standingFor: Int(row), of: holder) : nil
					values.append(receiveBesideAlias.map { .unfulfilled($0) } ?? .passedNil(.noProvidingDeclaration))
				}
				for value in values {
					let handed: ReceivedValueSupply.Value
					switch value {
					case .declaration, .passedNil(.providerNotYetBuilt):
						handed = value
					case .passedNil(.noProvidingDeclaration):
						handed = unfulfilledReceive == nil ? value : .unfulfilled(nil)
					case let .unfulfilled(supplier):
						// A receive that is reported needs exactly its property above it, never one that merely gives its value.
						let required = unfulfilledReceive.map { $0.source.fulfillingProperty ?? $0.property }
						handed = required == nil || supplier.flatMap { unfulfilledPropertyBySupplier[$0] } == required ? value : .unfulfilled(nil)
					}
					supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: handed))
				}
			}
		}
		GenerationWork.record(work + supplies.count, by: .findingReceivedValueSupplies)
		return ReceivedValueSupplies(supplies: supplies.uniqued(), constructedTypes: module.bodies.map(\.scope.instantiable.concreteInstantiable).uniqued())
	}

	/// Finds what each row is handed, over the graph of the rows, each with an arrow to every row a call passes it on to:
	/// rows that pass values round to one another are handed the same ones, and a row handed only what one other holds shares
	/// its list, so a chain of types that pass a label on copies nothing.
	private mutating func findValuesOfRows() {
		let firstRows = module.bodies.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.rows.count) }
		var arrows = [Set<Int>](repeating: [], count: firstRows.last ?? 0)
		var handedByCalls = [[ReceivedValueSupply.Value]](repeating: [], count: arrows.count)
		// Rows nothing above a root provides, which each caller that receives the label itself answers from there on.
		var pending = [Int]()
		var bodies = [Int](repeating: 0, count: arrows.count)
		for (index, body) in module.bodies.enumerated() {
			for row in body.rows.indices {
				bodies[firstRows[index] + row] = index
				if body.isRoot {
					pending.append(firstRows[index] + row)
				}
				for use in body.uses(ofRow: row) {
					arrows[firstRows[index] + row].insert(firstRows[Int(use.target)] + Int(use.row))
				}
			}
			for call in body.calls {
				for (row, answer) in call.answers.enumerated() {
					work += 1
					guard let value = value(of: answer, in: body) else { continue }
					handedByCalls[firstRows[Int(call.body)] + row].append(value)
				}
				for (row, answer) in call.loopAnswers.enumerated() {
					work += 1
					guard let value = value(of: answer, in: body) else { continue }
					handedByCalls[firstRows[Int(module.bodies[Int(call.body)].loopValue)] + row].append(value)
				}
			}
		}
		var isUnprovided = [Bool](repeating: false, count: arrows.count)
		while let row = pending.popLast() {
			guard !isUnprovided[row] else { continue }
			isUnprovided[row] = true
			if let receive = receive(standingFor: row - firstRows[bodies[row]], of: bodies[row]) {
				for use in arrows[row].sorted() {
					handedByCalls[use].append(.unfulfilled(receive))
				}
			} else {
				pending += arrows[row].sorted()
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
		isUnprovidedByRow = module.bodies.enumerated().map { index, body in
			body.rows.indices.map { isUnprovided[firstRows[index] + $0] }
		}
	}

	/// The receive of `body` that stands for `row` in the bodies beneath it where nothing above provides the row's value, or
	/// `nil` where the body makes no such receive, or one that something provides everywhere.
	private func receive(standingFor row: Int, of body: Int) -> ReceivedValueSupply.Supplier? {
		let read = module.values[Int(module.bodies[body].rows[row].value)]
		guard unfulfilledReceivesByBody[body].contains(where: { $0.source.isReceived && $0.property.label == read.property.label && TypeBodies.form(of: read, givenBy: $0.property) != nil })
		else { return nil }
		return ReceivedValueSupply.Supplier(declaringType: module.bodies[body].scope.instantiable.concreteInstantiable, label: read.property.label)
	}

	/// The value `answer` hands a read in `body`, or `nil` where it is what `body` itself is handed.
	private func value(of answer: TypeBody.Answer, in body: TypeBody) -> ReceivedValueSupply.Value? {
		let label: String
		switch answer {
		case let .item(item), let .made(item):
			label = body.items[Int(item)].property.label
		case let .forwarded(position):
			label = body.forwarded[Int(position)].label
		case .nothing:
			return .passedNil(.providerNotYetBuilt)
		case .row, .loop:
			return nil
		}
		return .declaration(ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: label))
	}
}
