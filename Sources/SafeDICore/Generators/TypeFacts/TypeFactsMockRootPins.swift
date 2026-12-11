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
/// (`DependencyTreeGenerator.receivesPassedNilInMockTree`, `NearestDeclarations.resolvingPassesNil(to:receivedBy:on:)`).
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
	///   - requiredSetsBeneath: For each node of `graph`, by its position, the labels and read sets of the required receives
	///     beneath it that `graph` does not hold: beneath a mock world's frontier, a leaf of its top graph whose subtree is
	///     the shared graph's, what the mock worlds' pin columns fold there once for every world
	///     (`MockWorldsPinColumns.requiredSetsBeneath(sharedNode:)`), down to a declaration of each label, as the walk
	///     would have met them. Empty for a graph that holds every declaration of its world.
	///   - step: The step the walk's visits are counted as, `nil` where they are not counted.
	init(
		graph: OrderedGraph<TypeFactsDeclaration>,
		root: Int,
		edgeIsFill: [Bool],
		requiredSetsBeneath: (Int) -> [MockWorldsPinColumns.RequiredSet] = { _ in [] },
		countingWorkAs step: GenerationWork.Step? = nil,
	) {
		let nodes = graph.nodes
		var pinSets = TypeFactsInterner<Set<Property>>()
		// Each node's required receives of a label and its receives of one only if available, as the walk judges them, and
		// the required receives beneath a frontier.
		var requiredByNode = [[(label: String, set: Int32)]]()
		var requiredBeneathByNode = [[(label: String, set: Int32)]]()
		var onlyIfAvailableByNode = [[(property: Property, dependency: Dependency)]]()
		var declaredLabelsByNode = [Set<String>]()
		requiredByNode.reserveCapacity(nodes.count)
		for (index, node) in nodes.enumerated() {
			requiredBeneathByNode.append(requiredSetsBeneath(index).map { ($0.label, pinSets.id(of: $0.propertiesRead)) })
			guard node.key.leaf == .none else {
				requiredByNode.append([])
				onlyIfAvailableByNode.append([])
				declaredLabelsByNode.append([])
				continue
			}
			let reads = DependencyTreeGenerator.mockRootPinReads(of: node.scope)
			requiredByNode.append(reads.required.map { ($0.label, pinSets.id(of: $0.propertiesRead)) })
			onlyIfAvailableByNode.append(reads.onlyIfAvailable)
			declaredLabelsByNode.append(reads.declaredLabels)
		}

		// A label is pinnable where some required receive of it in the world pins some receive of it only if available.
		var requiredSetsByLabel = [String: [Int32]]()
		for required in requiredByNode + requiredBeneathByNode {
			for (label, set) in required where !(requiredSetsByLabel[label]?.contains(set) ?? false) {
				requiredSetsByLabel[label, default: []].append(set)
			}
		}
		var pinnableLabels = Set<String>()
		for onlyIfAvailable in onlyIfAvailableByNode {
			for receive in onlyIfAvailable where !pinnableLabels.contains(receive.property.label) {
				let pins = requiredSetsByLabel[receive.property.label, default: []].contains {
					DependencyTreeGenerator.requiredReceive(reading: pinSets.values[Int($0)], pinsReceiveOf: receive.dependency)
				}
				if pins {
					pinnableLabels.insert(receive.property.label)
				}
			}
		}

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
		// The mocked type's own children a promoted child's tree requires, at any depth back to a type that declares the
		// label: the mock builds one value for the mocked type and for that tree, which production builds above the mocked
		// type, so the mocked type's own required receives pin nothing in its tree, as in a promoted child's (2.4.5's mock
		// offers an override for a receive only if available there and reads it).
		var childrenPromotedTreesRequire = Set<Int>()
		for (index, target) in graph.edges(from: root).enumerated() where !promotedEdges.contains(index) && !edgeIsFill[graph.edgeOffset(of: root) + index] && nodes[Int(target)].key.leaf == .none {
			guard let property = nodes[Int(target)].property else { continue }
			var visited = Set<Int>()
			var pending = Array(promotedChildren)
			while let node = pending.popLast() {
				guard visited.insert(node).inserted else { continue }
				let requiredSets = (requiredByNode[node] + requiredBeneathByNode[node]).filter { $0.label == property.label }.map(\.set)
				if requiredSets.contains(where: { pinSets.values[Int($0)].contains(property) }) {
					childrenPromotedTreesRequire.insert(Int(target))
					break
				}
				guard !declaredLabelsByNode[node].contains(property.label) else { continue }
				for (childIndex, child) in graph.edges(from: node).enumerated() where !edgeIsFill[graph.edgeOffset(of: node) + childIndex] && nodes[Int(child)].key.leaf == .none {
					pending.append(Int(child))
				}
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
		// Counts each node a walk visits, a frontier's sets beneath it as one.
		var visitCount = 0
		for label in pinnableLabels.sorted() {
			var reached = Set(starts)
			var pending = starts
			while let node = pending.popLast() {
				visitCount += 1
				let receives = onlyIfAvailableByNode[node].filter { $0.property.label == label }
				if !receives.isEmpty {
					// The required receives on the receiving type and beneath it, back to a declaration of the label: the
					// receiving type's own children are entered whatever it declares, a child's only where it does not
					// declare the label, and a frontier stands for its subtree with the sets folded beneath it.
					var requiredSets = [Int32]()
					var visited = Set<Int>()
					var beneath = [(node: node, entersChildren: true)]
					while let (child, entersChildren) = beneath.popLast() {
						guard visited.insert(child).inserted else { continue }
						visitCount += 1
						requiredSets.append(contentsOf: requiredByNode[child].filter { $0.label == label }.map(\.set))
						guard entersChildren || !declaredLabelsByNode[child].contains(label) else { continue }
						requiredSets.append(contentsOf: requiredBeneathByNode[child].filter { $0.label == label }.map(\.set))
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
		self.nodes = nodes
		self.pinSets = pinSets.values
		self.pinnableLabels = pinnableLabels
		self.pinnedWhereverBuilt = pinnedWhereverBuilt
		self.requiredSetsByNodeAndLabel = requiredSetsByNodeAndLabel
		self.promotedChildren = promotedChildren
		self.childrenPromotedTreesRequire = childrenPromotedTreesRequire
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

	/// Whether a required receive of `node`'s type pins the receive only if available of `dependency`, of a pinnable label,
	/// that a node beneath it makes, where the mock root's declaration of the label is the nearest.
	func requiredReceive(of node: Int, pinsReceiveOf dependency: Dependency, receiving property: Property) -> Bool {
		requiredSetsByNodeAndLabel[node][property.label]?.contains { DependencyTreeGenerator.requiredReceive(reading: pinSets[Int($0)], pinsReceiveOf: dependency) } == true
	}

	/// Whether a required receive of `node`'s type pins every receive only if available of `property` the world makes,
	/// each of the dependencies that receive it: a property received by a plain receive in one type and by an alias in
	/// another is pinned only where both are, so a node that pins one of them alone pins nothing here.
	func requiredReceive(of node: Int, pinsEveryReceiveOf property: Property) -> Bool {
		guard let dependencies = dependenciesByReceive[property], let sets = requiredSetsByNodeAndLabel[node][property.label] else { return false }
		return dependencies.allSatisfy { dependency in
			sets.contains { DependencyTreeGenerator.requiredReceive(reading: pinSets[Int($0)], pinsReceiveOf: dependency) }
		}
	}

	/// The pinnable labels a required receive of `node`'s type reads, in label order.
	func pinnableLabelsRequired(by node: Int) -> [String] {
		requiredSetsByNodeAndLabel[node].keys.sorted()
	}

	/// Whether `node` is a child the root promotes, whose tree production builds above the mocked type, so that neither
	/// the mocked type's declarations nor its required receives are above the places of its tree.
	func isPromotedChild(_ node: Int) -> Bool {
		promotedChildren.contains(node)
	}

	/// Whether the mocked type's own required receives pin nothing in the tree of `node`, a child of the root: one it
	/// promotes, or one of its own that a promoted child's tree requires, which stands for a value production builds above
	/// the mocked type too.
	func mockedTypePinsNothing(beneath node: Int) -> Bool {
		promotedChildren.contains(node) || childrenPromotedTreesRequire.contains(node)
	}

	/// Whether `node`'s type declares `label`, so that no receive of it beneath reads the mock root's declaration.
	func declares(_ label: String, node: Int) -> Bool {
		declaredLabelsByNode[node].contains(label)
	}

	private let nodes: [TypeFactsDeclaration]
	private let pinSets: [Set<Property>]
	private let pinnableLabels: Set<String>
	/// Each pinnable label's receives pinned wherever their type is built, by the type that declares each.
	let pinnedWhereverBuilt: [String: [TypeDescription: Set<Property>]]
	private let requiredSetsByNodeAndLabel: [[String: [Int32]]]
	/// The root's children it promotes, whose trees production builds above the mocked type.
	private let promotedChildren: Set<Int>
	/// The mocked type's own children a promoted child's tree requires (`mockedTypePinsNothing(beneath:)`).
	private let childrenPromotedTreesRequire: Set<Int>
	private let onlyIfAvailableByNode: [[(property: Property, dependency: Dependency)]]
	private let declaredLabelsByNode: [Set<String>]
	/// Each receive only if available of a pinnable label by its property, with every dependency that makes it.
	private let dependenciesByReceive: [Property: [Dependency]]
}
