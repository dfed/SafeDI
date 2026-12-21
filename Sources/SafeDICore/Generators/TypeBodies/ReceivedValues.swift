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
/// A row takes each value once and hands it to each call that passes the row on, so the work grows with the values a row
/// may hold times its uses, never with the paths to it.
struct ReceivedValues {
	init(in module: TypeBodies, around unfulfilledReceiveLocations: Set<Dependency.DeclarationLocation>) {
		self.module = module
		unfulfilledReceivesByBody = module.bodies.map { body in
			unfulfilledReceiveLocations.isEmpty ? [] : body.scope.instantiable.dependencies.filter { $0.declarationLocation.map(unfulfilledReceiveLocations.contains) == true }
		}
		valuesByRow = module.bodies.map { [[ReceivedValueSupply.Value]](repeating: [], count: $0.rows.count) }
		findValuesOfRows()
	}

	private let module: TypeBodies
	/// The receives and aliases of each body's type that nothing provides somewhere.
	private let unfulfilledReceivesByBody: [[Dependency]]
	/// What each row of each body is handed, each value once.
	private var valuesByRow: [[[ReceivedValueSupply.Value]]]
	private var work = 0

	/// The supplies, each once, and the types the bodies construct.
	func supplies() -> ReceivedValueSupplies {
		var supplies = [ReceivedValueSupply]()
		for (index, body) in module.bodies.enumerated() {
			let receivingType = body.scope.instantiable.concreteInstantiable
			for read in body.reads {
				let isAlias = Int(read.spot) < body.items.count
				let label = isAlias ? body.items[Int(read.spot)].property.label : module.values[Int(read.value)].property.label
				let isUnfulfilled = unfulfilledReceivesByBody[index].contains { $0.property.label == label }
				let values: [ReceivedValueSupply.Value] = if case let .row(row) = read.answer {
					valuesByRow[index][Int(row)]
				} else {
					value(of: read.answer, in: body).map { [$0] } ?? []
				}
				for value in values {
					supplies.append(ReceivedValueSupply(receivingType: receivingType, label: label, value: isUnfulfilled && value == .passedNil(.noProvidingDeclaration) ? .unfulfilled(nil) : value))
				}
			}
		}
		GenerationWork.record(work + supplies.count, by: .findingReceivedValueSupplies)
		return ReceivedValueSupplies(supplies: supplies.uniqued(), constructedTypes: module.bodies.map(\.scope.instantiable.concreteInstantiable).uniqued())
	}

	/// A value a call of a body hands one of its rows.
	private struct Handed: Hashable {
		let body: Int
		let row: Int
		let value: ReceivedValueSupply.Value
	}

	private mutating func findValuesOfRows() {
		var handed = [Handed]()
		var seen = Set<Handed>()
		for (index, body) in module.bodies.enumerated() {
			if body.isRoot {
				// Nothing is above a root.
				for row in body.rows.indices {
					handed.append(Handed(body: index, row: row, value: .passedNil(.noProvidingDeclaration)))
				}
			}
			for call in body.calls {
				for (row, answer) in call.answers.enumerated() {
					guard let value = value(of: answer, in: body) else { continue }
					handed.append(Handed(body: Int(call.body), row: row, value: value))
				}
			}
		}
		while let next = handed.popLast() {
			work += 1
			guard seen.insert(next).inserted else { continue }
			valuesByRow[next.body][next.row].append(next.value)
			let body = module.bodies[next.body]
			let valueBeneath = value(beneath: next)
			for use in body.uses(ofRow: next.row) {
				handed.append(Handed(body: Int(body.calls[Int(use.call)].body), row: Int(use.row), value: valueBeneath))
			}
		}
	}

	/// What the calls that pass on the row `handed` is handed to hand in turn: the body's own receive, where nothing above
	/// provides the value.
	private func value(beneath handed: Handed) -> ReceivedValueSupply.Value {
		let body = module.bodies[handed.body]
		let read = module.values[Int(body.rows[handed.row].value)]
		guard handed.value == .passedNil(.noProvidingDeclaration),
		      unfulfilledReceivesByBody[handed.body].contains(where: { $0.source.isReceived && $0.property.label == read.property.label && TypeBodies.form(of: read, givenBy: $0.property) != nil })
		else { return handed.value }
		return .unfulfilled(ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: read.property.label))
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
		case .row:
			return nil
		}
		return .declaration(ReceivedValueSupply.Supplier(declaringType: body.scope.instantiable.concreteInstantiable, label: label))
	}
}
