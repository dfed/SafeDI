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

/// The declarations in each public mock's tree that receive or instantiate the labels a diagnostic asks for, worked out once
/// for the module and asked per mock: a parameter no `public` tier can take names them, and so does the plan another module
/// reads.
///
/// A row is keyed by a declaration and one of the labels asked for, and only where the declaration's tree reads that label.
/// So the work grows with the module's declarations times the labels asked for that each reads, and a mock's own with what it
/// lists.
struct PublicMockReceivers {
	typealias Receiver = (declaringType: TypeDescription, dependency: Dependency)

	/// - Parameter labels: The labels to list the receivers of. None costs nothing.
	init(facts: MockParameterFacts, labels: Set<String>) {
		self.facts = facts
		let nodes = facts.graph.nodes
		var labelIDs = TypeFactsInterner<String>()
		for label in labels.sorted() {
			_ = labelIDs.id(of: label)
		}
		let children = labels.isEmpty ? [] : facts.children.map { children in children.built.map { Int32($0.node) } }
		let labelRows = MockParameterStates(targets: children).folded(columnCount: labels.count, children.indices.map { node in
			nodes[node].scope.instantiable.dependencies.flatMap(\.labelsRead).compactMap { labelIDs.existingID(of: $0) }
		})

		// A state is a declaration whose tree reads a label asked for, with that label.
		var stateByNode = [[Int32: Int32]]()
		stateByNode.reserveCapacity(children.count)
		var nodeAndLabelByState = [(node: Int, label: Int32)]()
		for node in children.indices {
			var states = [Int32: Int32]()
			for label in labelRows.columns(of: Int32(node)) {
				states[label] = Int32(nodeAndLabelByState.count)
				nodeAndLabelByState.append((node, label))
			}
			stateByNode.append(states)
		}
		let targets = nodeAndLabelByState.map { node, label in
			children[node].compactMap { stateByNode[Int($0)][label] }
		}
		// A walk reads one label, so the receivers of each are numbered from zero, and the rows are no wider than the longest list.
		// Those of one type are told apart one by one, since few of a type's dependencies read one label.
		var receiversByTypeAndLabel = [[TypeDescription: [Int32]]](repeating: [:], count: labels.count)
		var receiversByLabel = [[Receiver]](repeating: [], count: labels.count)
		let ownItems = nodeAndLabelByState.map { node, label -> [Int32] in
			let instantiable = nodes[node].scope.instantiable
			return instantiable.dependencies.filter { $0.labelsRead.contains(labelIDs.values[Int(label)]) }.map { dependency in
				let receiver = Receiver(declaringType: instantiable.concreteInstantiable, dependency: dependency)
				let ofType = receiversByTypeAndLabel[Int(label)][receiver.declaringType] ?? []
				guard let id = ofType.first(where: { Declaration(receiversByLabel[Int(label)][Int($0)]) == Declaration(receiver) }) else {
					let id = Int32(receiversByLabel[Int(label)].count)
					receiversByLabel[Int(label)].append(receiver)
					receiversByTypeAndLabel[Int(label)][receiver.declaringType, default: []].append(id)
					return id
				}
				return id
			}
		}
		let items = Array(0..<Int32(receiversByLabel.map(\.count).max() ?? 0))
		let states = MockParameterStates(targets: targets)
		lists = MockParameterLists(states: states, items: items, ownItems: ownItems, rows: states.folded(columnCount: items.count, ownItems), children: targets)
		self.labelIDs = labelIDs
		self.stateByNode = stateByNode
		self.receiversByLabel = receiversByLabel
	}

	/// The declarations of the tree of the public mock of `instantiable`, the root at `index` of the facts' roots, that read
	/// `label`, one of the labels asked for, or name a dependency by it: the mocked type's own, then each other in the order
	/// the tree first builds its type.
	func receivers(ofRoot index: Int, instantiable: Instantiable, label: String) -> [Receiver] {
		guard let labelID = labelIDs.existingID(of: label) else { return [] }
		// The walk lists each receiver once, so only the mocked type's own can come a second time.
		var ownReceivers = [Receiver]()
		func isOwn(_ receiver: Receiver) -> Bool {
			ownReceivers.contains { Declaration($0) == Declaration(receiver) }
		}
		for dependency in instantiable.dependencies where dependency.labelsRead.contains(label) {
			let receiver = Receiver(declaringType: instantiable.concreteInstantiable, dependency: dependency)
			if !isOwn(receiver) {
				ownReceivers.append(receiver)
			}
		}
		return ownReceivers + lists.items(from: facts.children[facts.roots[index]].built.compactMap { stateByNode[$0.node][labelID] })
			.map { receiversByLabel[Int(labelID)][Int($0)] }
			.filter { !isOwn($0) }
	}

	/// What tells two receivers apart. One read from another module's info has no location, so two that differ only in how the
	/// value reaches them stay two.
	private struct Declaration: Equatable {
		init(_ receiver: Receiver) {
			declaringType = receiver.declaringType
			property = receiver.dependency.property
			source = receiver.dependency.source
			location = receiver.dependency.declarationLocation
		}

		let declaringType: TypeDescription
		let property: Property
		let source: Dependency.Source
		let location: Dependency.DeclarationLocation?
	}

	private let facts: MockParameterFacts
	private let labelIDs: TypeFactsInterner<String>
	private let stateByNode: [[Int32: Int32]]
	private let receiversByLabel: [[Receiver]]
	private let lists: MockParameterLists<Int32>
}

extension Dependency {
	/// The dependency's label, and before it that of the property an alias reads.
	fileprivate var labelsRead: [String] {
		switch source {
		case let .aliased(fulfillingProperty, _, _):
			[fulfillingProperty.label, property.label]
		case .instantiated, .received, .forwarded:
			[property.label]
		}
	}
}
