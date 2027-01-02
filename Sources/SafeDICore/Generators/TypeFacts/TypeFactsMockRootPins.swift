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

/// What a mock root's world pins: the receives only if available that the mock passes `nil`, as production always does,
/// because a required receive of their label pins the one declaration both read to a form they cannot read
/// (`DependencyTreeGenerator.receivesPassedNilInMockTree`).
/// It is the producer of the mock root's pins, which the facts no longer owe, made from the graph's nodes and edges,
/// never from the walk.
///
/// A receive is pinned only where the nearest declaration of its label is the mock root's, and then either wherever its
/// type is built (a required receive on its type, or beneath it back to a declaration of the label, pins it) or in the
/// places beneath a required receive above it that pins it. A pin never keys a variant: a pinned receive is handed `nil`
/// where another place of its type is handed the mock root's value, one optional of the receive's own form, which one
/// parameter carries, so a variant that split on it would grow as two to the power of the pinned labels
/// (`TypeFactsFormDebt`). So the pins are facts of the nodes, folded along a path only for a place: what a place passes
/// `nil` given the path that reaches it (`receivesPassedNil(alongPath:)`).
///
/// It holds, for its owner's lifetime, a few entries per label some required receive can pin a receive of: the receive
/// sets, the types pinned wherever built, and each node's required read sets of such labels.
struct TypeFactsMockRootPins: Sendable {
	/// - Parameters:
	///   - graph: The mock root's world, or a graph that holds it.
	///   - root: The node of `graph` that is the mock root, whose own and promoted children the walk starts from.
	///   - edgeIsFill: Whether each edge, by its position among every node's edges, is a fill, which the walk enters no
	///     tree of.
	///   - step: The step the walk's visits are counted as, `nil` where they are not counted.
	init(
		graph: OrderedGraph<TypeFactsDeclaration>,
		root: Int,
		edgeIsFill: [Bool],
		countingWorkAs step: GenerationWork.Step? = nil,
	) {
		let nodes = graph.nodes
		var pinSets = TypeFactsInterner<Set<Property>>()
		// Each node's required receives of a label and its receives of one only if available, as the walk judges them.
		var requiredByNode = [[(label: String, set: Int32)]]()
		var onlyIfAvailableByNode = [[(property: Property, dependency: Dependency)]]()
		var declaredLabelsByNode = [Set<String>]()
		var declaredPropertiesByNode = [[Property]]()
		requiredByNode.reserveCapacity(nodes.count)
		for node in nodes {
			guard node.key.leaf == .none else {
				requiredByNode.append([])
				onlyIfAvailableByNode.append([])
				declaredLabelsByNode.append([])
				declaredPropertiesByNode.append([])
				continue
			}
			let reads = DependencyTreeGenerator.mockRootPinReads(of: node.scope)
			requiredByNode.append(reads.required.map { ($0.label, pinSets.id(of: $0.propertiesRead)) })
			onlyIfAvailableByNode.append(reads.onlyIfAvailable)
			declaredLabelsByNode.append(reads.declaredLabels)
			declaredPropertiesByNode.append(reads.declaredProperties)
		}

		// A label is pinnable where some required receive of it in the world pins some receive of it only if available, or some
		// declaration of it hides every form such a receive reads.
		var requiredSetsByLabel = [String: [Int32]]()
		for required in requiredByNode {
			for (label, set) in required where !(requiredSetsByLabel[label]?.contains(set) ?? false) {
				requiredSetsByLabel[label, default: []].append(set)
			}
		}
		let labelsReceivedOnlyIfAvailable = Set(onlyIfAvailableByNode.joined().map(\.property.label))
		var declaredPropertiesByLabel = [String: Set<Property>]()
		for property in declaredPropertiesByNode.joined() where labelsReceivedOnlyIfAvailable.contains(property.label) {
			declaredPropertiesByLabel[property.label, default: []].insert(property)
		}
		var pinnableLabels = Set<String>()
		var labelsHiddenByDeclarations = Set<String>()
		for onlyIfAvailable in onlyIfAvailableByNode {
			for receive in onlyIfAvailable where !labelsHiddenByDeclarations.contains(receive.property.label) {
				let isHidden = declaredPropertiesByLabel[receive.property.label, default: []].contains {
					DependencyTreeGenerator.declaration(of: $0, hidesEveryFormReadByReceiveOf: receive.dependency)
				}
				if isHidden {
					labelsHiddenByDeclarations.insert(receive.property.label)
				}
			}
			for receive in onlyIfAvailable where !pinnableLabels.contains(receive.property.label) && !labelsHiddenByDeclarations.contains(receive.property.label) {
				let pins = requiredSetsByLabel[receive.property.label, default: []].contains {
					DependencyTreeGenerator.requiredReceive(reading: pinSets.values[Int($0)], pinsReceiveOf: receive.dependency)
				}
				if pins {
					pinnableLabels.insert(receive.property.label)
				}
			}
		}
		pinnableLabels.formUnion(labelsHiddenByDeclarations)

		// The root's edges to the children it promotes, whose trees production builds above the mocked type: the walk starts
		// each of them afresh, and the mocked type's own receives pin nothing in them.
		let rootScope = nodes[root].scope
		let ownChildProperties = Set(rootScope.instantiable.dependencies.compactMap { dependency -> Property? in
			switch dependency.source {
			case .instantiated:
				dependency.property
			case .received, .aliased, .forwarded:
				nil
			}
		})
		var promotedEdges = Set<Int>()
		var promotedChildren = Set<Int>()
		for (index, target) in graph.edges(from: root).enumerated() {
			if let property = nodes[Int(target)].property, nodes[Int(target)].key.leaf == .none, !edgeIsFill[index], !ownChildProperties.contains(property) {
				promotedEdges.insert(index)
				promotedChildren.insert(Int(target))
			}
		}
		/// The children of `node` a tree of the walk enters: no fill, no leaf, and at the root only the mocked type's own.
		func children(of node: Int) -> [Int] {
			let offset = graph.edgeOffset(of: node)
			var children = [Int]()
			for (index, target) in graph.edges(from: node).enumerated()
				where !edgeIsFill[offset + index] && nodes[Int(target)].key.leaf == .none && !(node == root && promotedEdges.contains(index))
			{
				children.append(Int(target))
			}
			return children
		}

		// Each pinnable label's receives pinned wherever their type is built, by the type that declares each: the walk
		// starts at the mocked type and at each promoted child, and judges every type it reaches before a declaration of the
		// label against the required receives on it and beneath it, back to a declaration of the label.
		var pinnedWhereverBuilt = [String: [TypeDescription: Set<Property>]]()
		let starts = [root] + graph.edges(from: root).enumerated().compactMap { index, target in
			promotedEdges.contains(index) ? Int(target) : nil
		}
		// Counts each node a walk visits.
		var visitCount = 0
		for label in pinnableLabels.sorted() {
			var reached = Set(starts)
			var pending = starts
			while let node = pending.popLast() {
				visitCount += 1
				let receives = onlyIfAvailableByNode[node].filter { $0.property.label == label }
				if !receives.isEmpty {
					// The required receives on the receiving type and beneath it, back to a declaration of the label: the
					// receiving type's own children are entered whatever it declares, a child\'s only where it does not
					// declare the label.
					var requiredSets = [Int32]()
					var visited = Set<Int>()
					var beneath = [(node: node, entersChildren: true)]
					while let (child, entersChildren) = beneath.popLast() {
						guard visited.insert(child).inserted else { continue }
						visitCount += 1
						requiredSets.append(contentsOf: requiredByNode[child].filter { $0.label == label }.map(\.set))
						guard entersChildren || !declaredLabelsByNode[child].contains(label) else { continue }
						beneath.append(contentsOf: children(of: child).map { ($0, false) })
					}
					for receive in receives {
						let isPinned = requiredSets.contains {
							DependencyTreeGenerator.requiredReceive(reading: pinSets.values[Int($0)], pinsReceiveOf: receive.dependency)
						}
						if isPinned {
							pinnedWhereverBuilt[label, default: [:]][nodes[node].scope.instantiable.concreteInstantiable, default: []].insert(receive.property)
						}
					}
				}
				guard !declaredLabelsByNode[node].contains(label) else { continue }
				for child in children(of: node) where reached.insert(child).inserted {
					pending.append(child)
				}
			}
		}

		GenerationWork.record(visitCount, by: step)

		var requiredSetsByNodeAndLabel = [[String: [Int32]]]()
		requiredSetsByNodeAndLabel.reserveCapacity(nodes.count)
		for required in requiredByNode {
			var setsByLabel = [String: [Int32]]()
			for (label, set) in required where pinnableLabels.contains(label) {
				setsByLabel[label, default: []].append(set)
			}
			requiredSetsByNodeAndLabel.append(setsByLabel)
		}
		declaredPropertiesByNodeAndLabel = declaredPropertiesByNode.map { properties in
			Dictionary(grouping: properties.lazy.filter { pinnableLabels.contains($0.label) }, by: \.label)
		}
		self.labelsHiddenByDeclarations = labelsHiddenByDeclarations
		self.nodes = nodes
		self.pinSets = pinSets.values
		self.pinnableLabels = pinnableLabels
		self.pinnedWhereverBuilt = pinnedWhereverBuilt
		self.requiredSetsByNodeAndLabel = requiredSetsByNodeAndLabel
		self.promotedChildren = promotedChildren
		self.onlyIfAvailableByNode = onlyIfAvailableByNode
		self.declaredLabelsByNode = declaredLabelsByNode
		var dependenciesByReceive = [Property: [Dependency]]()
		for receives in onlyIfAvailableByNode {
			for receive in receives where pinnableLabels.contains(receive.property.label) {
				dependenciesByReceive[receive.property, default: []].append(receive.dependency)
			}
		}
		self.dependenciesByReceive = dependenciesByReceive
	}

	/// The same pins of `labels` alone.
	func pinning(labels: Set<String>) -> Self {
		var pins = self
		pins.pinnableLabels.formIntersection(labels)
		pins.pinnedWhereverBuilt = pinnedWhereverBuilt.filter { labels.contains($0.key) }
		pins.requiredSetsByNodeAndLabel = requiredSetsByNodeAndLabel.map { sets in sets.filter { labels.contains($0.key) } }
		pins.declaredPropertiesByNodeAndLabel = declaredPropertiesByNodeAndLabel.map { properties in properties.filter { labels.contains($0.key) } }
		return pins
	}

	/// Whether some required receive of the world pins some receive only if available, so that the mock passes `nil`
	/// somewhere.
	var pinsAnyReceive: Bool {
		!pinnableLabels.isEmpty
	}

	/// Whether some required receive of the world can pin a receive only if available of `label`.
	func isPinnable(_ label: String) -> Bool {
		pinnableLabels.contains(label)
	}

	/// Whether the receive only if available of `property` that `type` declares is pinned wherever `type` is built, where
	/// the mock root's declaration of its label is the nearest.
	func isPinnedWhereverBuilt(_ property: Property, declaredBy type: TypeDescription) -> Bool {
		pinnedWhereverBuilt[property.label]?[type]?.contains(property) == true
	}

	/// Whether `node`'s type passes `nil` to the receive only if available of `dependency`, of a pinnable label, that a node
	/// beneath it makes: a required receive of the type pins it, or what the type declares hides every form it reads.
	func typeOfNode(_ node: Int, passesNilToReceiveOf dependency: Dependency, receiving property: Property) -> Bool {
		requiredSetsByNodeAndLabel[node][property.label]?.contains { DependencyTreeGenerator.requiredReceive(reading: pinSets[Int($0)], pinsReceiveOf: dependency) } == true
			|| typeOfNode(node, hidesEveryFormReadByReceiveOf: dependency, receiving: property)
	}

	/// Whether what `node`'s type declares hides every form that the receive only if available of `dependency`, of a pinnable
	/// label, reads where a node beneath makes it.
	func typeOfNode(_ node: Int, hidesEveryFormReadByReceiveOf dependency: Dependency, receiving property: Property) -> Bool {
		declaredPropertiesByNodeAndLabel[node][property.label]?.allSatisfy { DependencyTreeGenerator.declaration(of: $0, hidesEveryFormReadByReceiveOf: dependency) } == true
	}

	/// Whether `node`'s type passes `nil` to every receive only if available of `property` the world makes, each of the
	/// dependencies that receive it: a property received by a plain receive in one type and by an alias in another is
	/// passed `nil` only where both are, so a node that passes `nil` to one of them alone passes none here.
	func typeOfNode(_ node: Int, passesNilToEveryReceiveOf property: Property) -> Bool {
		dependenciesByReceive[property]?.allSatisfy { typeOfNode(node, passesNilToReceiveOf: $0, receiving: property) } == true
	}

	/// The pinnable labels that `node`'s type requires or declares, in label order.
	func pinnableLabelsRequiredOrDeclared(by node: Int) -> [String] {
		Set(requiredSetsByNodeAndLabel[node].keys).union(declaredPropertiesByNodeAndLabel[node].keys).sorted()
	}

	/// The pinnable labels that some declaration in the world hides a receive only if available of.
	let labelsHiddenByDeclarations: Set<String>

	/// Whether `node` is a child the root promotes, whose tree production builds above the mocked type, so that neither
	/// the mocked type's declarations nor its required receives are above the places of its tree.
	func isPromotedChild(_ node: Int) -> Bool {
		promotedChildren.contains(node)
	}

	/// Whether `node`'s type declares `label`, so that no receive of it beneath reads the mock root's declaration.
	func declares(_ label: String, node: Int) -> Bool {
		declaredLabelsByNode[node].contains(label)
	}

	private let nodes: [TypeFactsDeclaration]
	private let pinSets: [Set<Property>]
	private var pinnableLabels: Set<String>
	/// Each pinnable label's receives pinned wherever their type is built, by the type that declares each.
	private(set) var pinnedWhereverBuilt: [String: [TypeDescription: Set<Property>]]
	private var requiredSetsByNodeAndLabel: [[String: [Int32]]]
	/// What each node's type declares of each pinnable label.
	private var declaredPropertiesByNodeAndLabel: [[String: [Property]]]
	/// The root's children it promotes, whose trees production builds above the mocked type.
	private let promotedChildren: Set<Int>
	private let onlyIfAvailableByNode: [[(property: Property, dependency: Dependency)]]
	private let declaredLabelsByNode: [Set<String>]
	/// Each receive only if available of a pinnable label by its property, with every dependency that makes it.
	private let dependenciesByReceive: [Property: [Dependency]]
}
