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
/// folds nothing. The four folds follow each edge once, and a root reads the rows of itself and of its children. Where a fill
/// requires a label that a receive outside the fills leaves unpinned, three more folds, each over every edge once, say what
/// `mock()` offers for it all the same. Judging which required read sets pin which receives grows with the forms one label is
/// received in, squared.
struct MockParameterPins {
	/// - Parameters:
	///   - receives: What each declaration's tree receives from above it, by the positions of `properties`.
	///   - declaredProperties: What a declaration's type declares for its tree.
	init(graph: OrderedGraph<TypeFactsDeclaration>, roots: [Int], edgeIsFill: [Bool], receives receivesFromAbove: TypeFactsReceives, properties: [Property], declaredProperties: (TypeFactsDeclaration) -> [Property]) {
		let nodes = graph.nodes
		let reads = nodes.map { node in
			node.key.leaf == .none ? DependencyTreeGenerator.mockRootPinReads(of: node.scope) : (required: [], onlyIfAvailable: [], declaredLabels: [])
		}

		// The required read sets and the receives only if available of each label, each once.
		var required = [RequiredReceive]()
		var requiredByLabel = [String: [Int32]]()
		var receives = [Receive]()
		var receivesByLabel = [String: [Int32]]()
		var ownRequired = reads.map { read in
			read.required.map { receive -> Int32 in
				guard let id = requiredByLabel[receive.label]?.first(where: { required[Int($0)].propertiesRead == receive.propertiesRead }) else {
					let id = Int32(required.count)
					required.append(RequiredReceive(label: receive.label, propertiesRead: receive.propertiesRead))
					requiredByLabel[receive.label, default: []].append(id)
					return id
				}
				return id
			}
		}
		var ownReceives = reads.map { read in
			read.onlyIfAvailable.map { receive -> Int32 in
				let propertiesRead = DependencyTreeGenerator.propertiesRead(byReceiveOf: receive.dependency)
				guard let id = receivesByLabel[receive.property.label]?.first(where: { receives[Int($0)].property == receive.property && receives[Int($0)].propertiesRead == propertiesRead }) else {
					let id = Int32(receives.count)
					receives.append(Receive(property: receive.property, propertiesRead: propertiesRead))
					receivesByLabel[receive.property.label, default: []].append(id)
					return id
				}
				return id
			}
		}
		var pinnedBy = [Int32: Set<Int32>]()
		for (index, receive) in receives.enumerated() {
			for requiredReceive in requiredByLabel[receive.property.label] ?? []
				where !DependencyTreeGenerator.oneDeclarationFulfills(receive.propertiesRead, and: required[Int(requiredReceive)].propertiesRead)
			{
				pinnedBy[requiredReceive, default: []].insert(Int32(index))
			}
		}
		let pinnableLabels = Set(pinnedBy.keys.map { required[Int($0)].label })
		ownRequired = ownRequired.map { $0.filter { pinnedBy[$0] != nil } }
		ownReceives = ownReceives.map { $0.filter { pinnableLabels.contains(receives[Int($0)].property.label) } }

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

		// What each declaration's tree requires, back to a declaration of each label.
		let requiredRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: required.count) { node, insert in ownRequired[node].forEach(insert) },
			hidden: BitRows(rowCount: nodes.count, columnCount: required.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					requiredByLabel[label]?.forEach(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters
		// What no required receive on the receiving type or beneath it pins of the type's own.
		func unpinnedOwnReceives(of node: Int) -> [Int32] {
			guard !ownReceives[node].isEmpty else { return [] }
			var pinned = ownRequired[node].reduce(into: Set<Int32>()) { $0.formUnion(pinnedBy[$1] ?? []) }
			for edge in graph.edgeIndices(from: node) where followsEdge[edge] {
				for requiredReceive in requiredRows.columns(inRow: Int(graph.edgeTargets[edge])) {
					pinned.formUnion(pinnedBy[requiredReceive] ?? [])
				}
			}
			return ownReceives[node].filter { !pinned.contains($0) }
		}
		// The same, back to the root.
		let unpinnedRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: receives.count) { node, insert in unpinnedOwnReceives(of: node).forEach(insert) },
			hidden: BitRows(rowCount: nodes.count, columnCount: receives.count) { node, insert in
				for label in reads[node].declaredLabels where pinnableLabels.contains(label) {
					receivesByLabel[label]?.forEach(insert)
				}
				for requiredReceive in ownRequired[node] {
					pinnedBy[requiredReceive]?.forEach(insert)
				}
			},
			followsEdge: { followsEdge[$0] },
		).rowsCountedForMockParameters

		// What a declaration built as a pinnable label receives of that label only if available, in a form it is not.
		var receivesBeneathOwnLabel = [Int: [Int32]]()
		for (node, declaration) in nodes.enumerated() where declaration.key.leaf == .none {
			guard let label = declaration.property?.label, pinnableLabels.contains(label) else { continue }
			let requiredProperties = Set(receivesFromAbove.required.columns(inRow: node))
			let received = receivesFromAbove.received.columns(inRow: node).filter { properties[Int($0)].label == label && !requiredProperties.contains($0) }
			if !received.isEmpty {
				receivesBeneathOwnLabel[node] = received
			}
		}
		let columnsBeneathOwnLabel = Set(receivesBeneathOwnLabel.values.joined()).sorted()
		let beneathOwnLabelRows: BitRows? = if columnsBeneathOwnLabel.isEmpty {
			nil
		} else {
			{
				let space = BitColumnSpace(ids: columnsBeneathOwnLabel)
				// A receive only if available reads a declaration of any of its forms.
				var columnsByFormRead = [Property: [Int32]]()
				for column in columnsBeneathOwnLabel {
					for form in Self.formsThatHide(properties[Int(column)]) {
						columnsByFormRead[form, default: []].append(column)
					}
				}
				return ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: space) { node, insert in
						receivesBeneathOwnLabel[node]?.forEach(insert)
					},
					hidden: BitRows(rowCount: nodes.count, space: space) { node, insert in
						guard nodes[node].key.leaf == .none else { return }
						for property in declaredProperties(nodes[node]) {
							columnsByFormRead[property]?.forEach(insert)
						}
					},
					followsEdge: { !edgeIsFill[$0] },
				).rowsCountedForMockParameters
			}()
		}

		var rootLevels = [Int: RootLevel]()
		for root in pinnableLabels.isEmpty ? [] : roots {
			guard rootLevels[root] == nil else { continue }
			let labels = Self.labelsBoundInSeveralForms(byRootAt: root, among: pinnableLabels, graph: graph, receives: receivesFromAbove, properties: properties)
			guard !labels.isEmpty else { continue }
			/// What `node` receives only if available, of the labels the root binds in several forms.
			func received(by node: Int) -> [Int32] {
				let received = receivesFromAbove.received.columns(inRow: node)
				GenerationWork.record(received.count, by: .workingOutMockParameters)
				return received.filter { labels.contains(properties[Int($0)].label) && !receivesFromAbove.required.contains($0, inRow: node) }
			}
			let ownReceivesRead = Set(unpinnedOwnReceives(of: root).map { receives[Int($0)].property })
			let pinnedByRoot = ownRequired[root].reduce(into: Set<Int32>()) { $0.formUnion(pinnedBy[$1] ?? []) }
			let declaredByRoot = Set(declaredProperties(nodes[root]))
			var level = RootLevel()
			var read = ownReceivesRead
			for edge in graph.edgeIndices(from: root) where !edgeIsFill[edge] {
				let child = Int(graph.edgeTargets[edge])
				let receivedByChild = received(by: child)
				guard !receivedByChild.isEmpty else { continue }
				let isPromoted = promotedChildren[root]?.contains(child) == true
				let unpinned = nodes[child].key.leaf == .alias
					? ownReceivesRead
					: Set(unpinnedRows.columns(inRow: child).filter { isPromoted || !pinnedByRoot.contains($0) }.map { receives[Int($0)].property })
				let beneathOwnLabel = Set(beneathOwnLabelRows?.columns(inRow: child) ?? [])
				for column in receivedByChild {
					let property = properties[Int(column)]
					// A receive of a label the root declares reads no declaration of the mock's in the trees of the root's own
					// children.
					if unpinned.contains(property) || (!isPromoted && nodes[child].key.leaf == .none && reads[root].declaredLabels.contains(property.label)) {
						if Self.formsThatHide(property).isDisjoint(with: declaredByRoot) {
							read.insert(property)
						}
					} else if !beneathOwnLabel.contains(column) {
						level.passedNilByChild[child, default: []].insert(column)
					}
				}
			}
			let receivedByRoot = received(by: root).map { properties[Int($0)] }
			level.passedNil = Set(receivedByRoot.lazy.filter { !read.contains($0) }.map(\.asUnwrappedProperty))
				.subtracting(receivedByRoot.lazy.filter { read.contains($0) }.map(\.asUnwrappedProperty))
			rootLevels[root] = level
		}

		// A fill reads a value that every other receiver is passed `nil` for, unless a required receive of a type above the
		// fill pins it. As in 2.4.6, that receive pins only where some receiver of the value isn't pinned by its own type or
		// what is beneath it. What the fills of the calls beneath each declaration read from above it, of what some root's
		// level passes `nil`:
		let propertiesPassedNil = rootLevels.values.reduce(into: Set<Property>()) { $0.formUnion($1.passedNil) }
		if !propertiesPassedNil.isEmpty {
			let readByFillAtEdge = edgeIsFill.indices.reduce(into: [Int: [Int32]]()) { readByFillAtEdge, edge in
				guard edgeIsFill[edge] else { return }
				let received = receivesFromAbove.receivedIncludingFills(inRow: Int(graph.edgeTargets[edge]))
				GenerationWork.record(received.count, by: .workingOutMockParameters)
				let hidden = Set(receivesFromAbove.hiddenFromCaller(atEdge: edge))
				let read = received.filter { propertiesPassedNil.contains(properties[Int($0)].asUnwrappedProperty) && !hidden.contains($0) }
				if !read.isEmpty {
					readByFillAtEdge[edge] = read
				}
			}
			let space = BitColumnSpace(ids: Set(readByFillAtEdge.values.joined()).sorted())
			var columnsByFormRead = [Property: [Int32]]()
			var columnByProperty = [Property: (column: Int32, receives: [Int32])]()
			for column in space.ids {
				let property = properties[Int(column)]
				columnByProperty[property] = (column, (receivesByLabel[property.label] ?? []).filter { receives[Int($0)].property == property })
				for form in Self.formsThatHide(property) {
					columnsByFormRead[form, default: []].append(column)
				}
			}
			let declared = BitRows(rowCount: nodes.count, space: space) { node, insert in
				guard nodes[node].key.leaf == .none else { return }
				for property in declaredProperties(nodes[node]) {
					columnsByFormRead[property]?.forEach(insert)
				}
			}
			func foldedOutsideFills(_ own: (Int) -> [Int32], hidden: BitRows) -> BitRows {
				ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, space: space) { node, insert in
						own(node).filter { !hidden.contains($0, inRow: node) }.forEach(insert)
					},
					hidden: hidden,
					followsEdge: { !edgeIsFill[$0] },
				).rowsCountedForMockParameters
			}
			func readByFills(ofCallAt node: Int) -> [Int32] {
				graph.edgeIndices(from: node).flatMap { readByFillAtEdge[$0] ?? [] }
			}
			let readByFillsRows = foldedOutsideFills(readByFills(ofCallAt:), hidden: declared)
			let unpinnedReadByFillsRows = foldedOutsideFills(readByFills(ofCallAt:), hidden: BitRows(rowCount: nodes.count, space: space) { node, insert in
				declared.columns(inRow: node).forEach(insert)
				let pinned = ownRequired[node].reduce(into: Set<Int32>()) { $0.formUnion(pinnedBy[$1] ?? []) }
				for receive in pinned {
					if let readByFills = columnByProperty[receives[Int(receive)].property], readByFills.receives.allSatisfy(pinned.contains) {
						insert(readByFills.column)
					}
				}
			})
			let pinnableFromAboveRows = foldedOutsideFills({ node in
				unpinnedOwnReceives(of: node).compactMap { columnByProperty[receives[Int($0)].property]?.column }
			}, hidden: declared)
			for (root, var level) in rootLevels where !level.passedNil.isEmpty {
				let pinnableFromAbove = Set(pinnableFromAboveRows.columns(inRow: root))
				let read = unpinnedReadByFillsRows.columns(inRow: root) + readByFillsRows.columns(inRow: root).filter { !pinnableFromAbove.contains($0) }
				level.passedNil.subtract(read.map { properties[Int($0)].asUnwrappedProperty })
				rootLevels[root] = level
			}
		}
		for (root, var level) in rootLevels {
			level.offeredUnread = level.passedNil.intersection((beneathOwnLabelRows?.columns(inRow: root) ?? []).map { properties[Int($0)].asUnwrappedProperty })
			rootLevels[root] = level
		}
		Self.findTypesHeldTwice(in: &rootLevels, graph: graph, edgeIsFill: edgeIsFill)
		self.rootLevels = rootLevels
	}

	/// What the mock of a root passes `nil` at the root's level.
	struct RootLevel {
		/// For each child of the root, the properties, by position, its tree receives only if available that every receiver in
		/// it is passed `nil` for, so that it waits on no sibling for them.
		fileprivate(set) var passedNilByChild = [Int: Set<Int32>]()
		/// The properties, unwrapped, the root's tree receives only if available that every receiver is passed `nil` for.
		fileprivate(set) var passedNil = Set<Property>()
		/// Those of `passedNil` that a declaration of their label in another form leaves `nil` at some place. `mock()` offers
		/// such a value, as 2.4.6 does, though nothing reads it.
		fileprivate(set) var offeredUnread = Set<Property>()
		/// Those of `offeredUnread` whose label's builder in the mock builds a type that two or more types beneath the mock hold
		/// as a value (`TypeFactsReceives.offeredUnreadOfTypeHeldTwice`).
		fileprivate(set) var offeredUnreadOfTypeHeldTwice = Set<Property>()
	}

	/// Finds `RootLevel.offeredUnreadOfTypeHeldTwice` of each level. One pass over the graph for the module, children first; none
	/// where no mock offers a value that nothing reads. A group of types that build one another keeps, for each type that such
	/// a mock builds under the value’s label, the first two places beneath it that hold the type, so the work grows with the
	/// graph times those types, and a mock reads only what its own children keep.
	private static func findTypesHeldTwice(in rootLevels: inout [Int: RootLevel], graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool]) {
		let nodes = graph.nodes
		var typesByLabelOfRoot = [Int: [String: Set<TypeDescription>]]()
		for (root, level) in rootLevels where !level.offeredUnread.isEmpty {
			let labels = Set(level.offeredUnread.map(\.label))
			for edge in graph.edgeIndices(from: root) where !edgeIsFill[edge] {
				let child = nodes[Int(graph.edgeTargets[edge])]
				guard child.key.leaf == .none, let label = child.property?.label, labels.contains(label) else { continue }
				typesByLabelOfRoot[root, default: [:]][label, default: []].insert(child.scope.instantiable.concreteInstantiable)
			}
			GenerationWork.record(graph.edgeIndices(from: root).count, by: .workingOutMockParameters)
		}
		guard !typesByLabelOfRoot.isEmpty else { return }
		let typesBuilt = typesByLabelOfRoot.values.reduce(into: Set<TypeDescription>()) { types, typesByLabel in
			typesByLabel.values.forEach { types.formUnion($0) }
		}
		var steps = nodes.count + graph.edgeTargets.count
		/// The first two places, by edge, that hold each type of `typesBuilt`.
		typealias Holders = [TypeDescription: [Int]]
		func add(_ places: [Int], of type: TypeDescription, to holders: inout Holders) {
			steps += places.count
			holders[type] = Array(Set(holders[type, default: []] + places).sorted().prefix(2))
		}
		var holdersByComponent = [Holders](repeating: [:], count: graph.componentCount)
		for node in nodes.indices.sorted(by: { (graph.componentByNode[$0], $0) < (graph.componentByNode[$1], $1) }) {
			let component = Int(graph.componentByNode[node])
			for edge in graph.edgeIndices(from: node) {
				let target = Int(graph.edgeTargets[edge])
				let targetComponent = Int(graph.componentByNode[target])
				if targetComponent != component {
					for (type, places) in holdersByComponent[targetComponent] {
						add(places, of: type, to: &holdersByComponent[component])
					}
				}
				let held = nodes[target]
				if !edgeIsFill[edge], held.key.leaf == .none, held.property?.propertyType.isConstant == true, typesBuilt.contains(held.scope.instantiable.concreteInstantiable) {
					add([edge], of: held.scope.instantiable.concreteInstantiable, to: &holdersByComponent[component])
				}
			}
		}
		for (root, typesByLabel) in typesByLabelOfRoot {
			var holders = Holders()
			for target in graph.edges(from: root) {
				let beneath = holdersByComponent[Int(graph.componentByNode[Int(target)])]
				for type in typesByLabel.values.joined() {
					if let places = beneath[type] {
						add(places, of: type, to: &holders)
					}
				}
			}
			let offeredUnread = rootLevels[root]?.offeredUnread ?? []
			rootLevels[root]?.offeredUnreadOfTypeHeldTwice = offeredUnread.filter { property in
				typesByLabel[property.label, default: []].contains { holders[$0, default: []].count > 1 }
			}
		}
		GenerationWork.record(steps, by: .workingOutMockParameters)
	}

	/// The level of each root that binds a label in several forms, some receive of which may be passed `nil`.
	let rootLevels: [Int: RootLevel]

	/// The labels among `pinnableLabels` that the mock of the root at `root` binds in several forms: a label bound in one form
	/// hands every receive of it that one declaration, so nothing is passed `nil` for it. What binds a label is a receive
	/// that reaches the root or a child it builds, and what the root declares itself.
	private static func labelsBoundInSeveralForms(byRootAt root: Int, among pinnableLabels: Set<String>, graph: OrderedGraph<TypeFactsDeclaration>, receives: TypeFactsReceives, properties: [Property]) -> Set<String> {
		var formsByLabel = [String: Set<Property>]()
		func bind(_ property: Property) {
			if pinnableLabels.contains(property.label) {
				formsByLabel[property.label, default: []].insert(property.asUnwrappedProperty)
			}
		}
		for node in [root] + graph.edges(from: root).map(Int.init) {
			let received = receives.received.columns(inRow: node)
			GenerationWork.record(received.count, by: .workingOutMockParameters)
			for property in received {
				bind(properties[Int(property)])
			}
			if let property = graph.nodes[node].property {
				bind(property)
			}
		}
		for dependency in graph.nodes[root].scope.instantiable.dependencies where !dependency.source.isReceived {
			bind(dependency.property)
		}
		return Set(formsByLabel.lazy.filter { $0.value.count > 1 }.map(\.key))
	}

	/// The forms whose declaration hides a receive only if available of `property` from what is above it.
	private static func formsThatHide(_ property: Property) -> Set<Property> {
		Set([property, property.asUnwrappedProperty] + property.formsReadByOnlyIfAvailableReceive)
	}

	/// A required receive as a pin reads it: its label, and the properties it reads.
	private struct RequiredReceive {
		let label: String
		let propertiesRead: Set<Property>
	}

	/// A receive only if available: the property it receives from above, and the properties it reads.
	private struct Receive {
		let property: Property
		let propertiesRead: Set<Property>
	}
}
