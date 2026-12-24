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

/// The receives only if available that a mock passes `nil`, as production does, because a required receive of their label
/// on the way from the mocked type to them, on their own type or beneath it reads the one declaration both read in a form
/// they cannot take (`TypeFactsMockRootPins`). Such a receive leaves nothing to `mock()`: it neither adds a parameter nor
/// sets another parameter's name apart.
///
/// Every row is keyed by a declaration, never by a root. A column is a receive only if available, or a required receive's
/// read set, of a label that some required receive of the module can pin, so a module whose labels have one form each
/// folds nothing. The three folds follow each edge once, and a root reads the rows of itself and of the children it
/// promotes. Judging which required read sets pin which receives grows with the forms one label is received in, squared.
struct MockParameterPins {
	init(graph: OrderedGraph<TypeFactsDeclaration>, roots: [Int], edgeIsFill: [Bool]) {
		let nodes = graph.nodes
		let reads = nodes.map { node in
			node.key.leaf == .none ? DependencyTreeGenerator.mockRootPinReads(of: node.scope) : (required: [], onlyIfAvailable: [], declaredLabels: [])
		}
		declaredLabels = reads.map(\.declaredLabels)
		ownReceivesByRoot = roots.reduce(into: [:]) { $0[$1] = Set(reads[$1].onlyIfAvailable.map(\.property.asUnwrappedProperty)) }

		// The required read sets and the receives only if available of each label, each once.
		var required = TypeFactsInterner<RequiredReceive>()
		var receives = TypeFactsInterner<Receive>()
		var ownRequired = reads.map { $0.required.map { required.id(of: RequiredReceive(label: $0.label, propertiesRead: $0.propertiesRead)) } }
		var ownReceives = reads.map { $0.onlyIfAvailable.map { receives.id(of: Receive(property: $0.property, propertiesRead: DependencyTreeGenerator.propertiesRead(byReceiveOf: $0.dependency))) } }
		let requiredByLabel = Dictionary(grouping: required.values.indices.map(Int32.init)) { required.values[Int($0)].label }
		var receivesByLabel = [String: [Int32]]()
		var pinnedBy = [Int32: Set<Int32>]()
		for (index, receive) in receives.values.enumerated() {
			receivesByLabel[receive.property.label, default: []].append(Int32(index))
			for requiredReceive in requiredByLabel[receive.property.label] ?? []
				where !DependencyTreeGenerator.oneDeclarationFulfills(receive.propertiesRead, and: required.values[Int(requiredReceive)].propertiesRead)
			{
				pinnedBy[requiredReceive, default: []].insert(Int32(index))
			}
		}
		self.receives = receives.values
		pinnableLabels = Set(pinnedBy.keys.map { required.values[Int($0)].label })
		ownRequired = ownRequired.map { $0.filter { pinnedBy[$0] != nil } }
		let pinnableLabels = pinnableLabels
		ownReceives = ownReceives.map { $0.filter { pinnableLabels.contains(receives.values[Int($0)].property.label) } }

		// The children a root promotes are built above the mocked type, so nothing of the mocked type pins in their trees.
		var promotedChildren = [Int: [Int]]()
		var followsEdge = edgeIsFill.map { !$0 }
		for root in roots where promotedChildren[root] == nil {
			let instantiated = Set(nodes[root].scope.instantiable.dependencies.compactMap { $0.source.isInstantiated ? $0.property : nil })
			var promoted = [Int]()
			for edge in graph.edgeIndices(from: root) where followsEdge[edge] {
				let target = Int(graph.edgeTargets[edge])
				if let property = nodes[target].property, nodes[target].key.leaf == .none, !instantiated.contains(property) {
					promoted.append(target)
					followsEdge[edge] = false
				}
			}
			promotedChildren[root] = promoted
		}
		self.promotedChildren = promotedChildren

		// What each declaration's tree requires, back to a declaration of each label.
		let requiredRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: required.values.count) { node, insert in ownRequired[node].forEach(insert) },
			hidden: BitRows(rowCount: nodes.count, columnCount: required.values.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					requiredByLabel[label]?.forEach(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters
		// What no required receive on the receiving type or beneath it pins, back to the root.
		unpinnedRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: receives.values.count) { node, insert in
				guard !ownReceives[node].isEmpty else { return }
				var pinned = ownRequired[node].reduce(into: Set<Int32>()) { $0.formUnion(pinnedBy[$1] ?? []) }
				for edge in graph.edgeIndices(from: node) where followsEdge[edge] {
					for requiredReceive in requiredRows.columns(inRow: Int(graph.edgeTargets[edge])) {
						pinned.formUnion(pinnedBy[requiredReceive] ?? [])
					}
				}
				for receive in ownReceives[node] where !pinned.contains(receive) {
					insert(receive)
				}
			},
			hidden: BitRows(rowCount: nodes.count, columnCount: receives.values.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					receivesByLabel[label]?.forEach(insert)
				}
				for requiredReceive in ownRequired[node] {
					pinnedBy[requiredReceive]?.forEach(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters
	}

	/// The properties, unwrapped, of those `received` only if available by the tree of the root at `root` that every
	/// receiver is passed `nil` for.
	func receivedAsNil(byRootAt root: Int, among received: some Sequence<Property>) -> Set<Property> {
		// Beneath a root that declares a label, only a receive of the root's own, a rename's, reads that label from above it.
		let pinnable = received.filter { property in
			pinnableLabels.contains(property.label) && (!declaredLabels[root].contains(property.label) || ownReceivesByRoot[root]?.contains(property.asUnwrappedProperty) == true)
		}
		guard !pinnable.isEmpty else { return [] }
		var unpinned = Set<Property>()
		for node in [root] + (promotedChildren[root] ?? []) {
			for receive in unpinnedRows.columns(inRow: node) {
				unpinned.insert(receives[Int(receive)].property.asUnwrappedProperty)
			}
		}
		return Set(pinnable.map(\.asUnwrappedProperty)).subtracting(unpinned)
	}

	/// A required receive as a pin reads it: its label, and the properties it reads.
	private struct RequiredReceive: Hashable {
		let label: String
		let propertiesRead: Set<Property>
	}

	/// A receive only if available: the property it receives from above, and the properties it reads.
	private struct Receive: Hashable {
		let property: Property
		let propertiesRead: Set<Property>
	}

	private let receives: [Receive]
	private let pinnableLabels: Set<String>
	private let declaredLabels: [Set<String>]
	/// What each root receives itself only if available, unwrapped.
	private let ownReceivesByRoot: [Int: Set<Property>]
	private let promotedChildren: [Int: [Int]]
	/// The receives only if available beneath each declaration that nothing in its tree pins.
	private let unpinnedRows: BitRows
}
