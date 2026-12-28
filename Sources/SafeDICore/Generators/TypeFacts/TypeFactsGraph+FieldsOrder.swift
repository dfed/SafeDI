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

extension TypeFactsGraph {
	/// What `buildOrder(of:…)` finds of the order a world’s scopes build their children in.
	struct BuildOrder {
		let holesArePlaces: Bool
		let casesBeneath: BitRows
		let carrierEdges: [Int: SiblingOrder.Start]
		let positions: [Int32]
		/// Each edge's position in the inline order: its parent's build order without a child that holds a place starting
		/// after its siblings (`ScopeGenerator.inlineOrdered(_:property:)`), which orders a mock's overrides and its
		/// configurations' fields. The build order where no sibling holds a place.
		let inlinePositions: [Int32]
		/// The nodes whose build order isn't their inline order: a child that holds a place starts after a sibling it would
		/// start before without the place.
		let nodesReorderedByPlaces: Set<Int>
		let loops: [Int32]
		let madeAgainByEdge: [[LoopTarget]]
		let hasLoop: Bool
		let rootLoopMembersReadOutsideTheirLoop: [DeclarationID]
	}

	/// Where a world’s holes are places, and the order each scope builds its children in, with the loops of builders among
	/// them and what each edge’s member makes again.
	static func buildOrder(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		carrierEdges knownCarrierEdges: [Int: SiblingOrder.Start]? = nil,
		propertiesBuiltFirst: PropertiesBuiltFirst = PropertiesBuiltFirst(),
		forMockGeneration: Bool,
		seeds: [Seed]?,
		readsEveryRoot: Bool = false,
		nodeProperties: [Int32],
		builtTypes: [Int32],
		childProperties: [(instance: Int32, aliasFulfilling: Int32)],
		siblingOrderReceives: SiblingOrderReceives,
		rootLevelSiblingOrderReceives: TypeFactsReceives?,
		propertyFactsOfNodes: TypeFactsPropertyFacts,
		ids: inout TypeFactsWorldIDs,
	) -> BuildOrder {
		let nodes = graph.nodes
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}

		// A hole is a place only in a seam's own tree or a public mock's: in any other world it is a property passed `nil`.
		// The shared graph holds no place, and may hold no node. A module's declarations are read by the bodies of apps and
		// of libraries, so a hole is no place there and the library's bodies ask for an order of their own
		// (`TypeFactsModuleDeclarations.children(of:startingAfterSiblings:)`).
		let holesArePlaces = if !readsEveryRoot, seeds == nil, let rootInstantiable = nodes.first?.scope.instantiable {
			rootInstantiable.generatesDependencyTree || (forMockGeneration && rootInstantiable.generateMock == .public)
		} else {
			false
		}
		// Whether a hole is beneath each node along every edge, fills included: a body whose subtree reads a case, its own or
		// through a fill it hands a seam it calls, reads it from the carrier of the function that encloses it.
		let casesBeneath = holesArePlaces && !forMockGeneration ? ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: nodes.count, columnCount: 1) { node, insert in
				if nodes[node].key.leaf == .hole {
					insert(0)
				}
			},
			hidden: BitRows(rowCount: nodes.count, columnCount: 1) { _, _ in },
		).rows : BitRows(rowCount: nodes.count, columnCount: 1) { _, _ in }
		// A hole inside a fill is a place too, whose siblings in the fill's tree start before it.
		let worldHoldsHoles = holesArePlaces && nodes.contains { $0.key.leaf == .hole }
		let carrierEdges = knownCarrierEdges ?? (worldHoldsHoles ? TypeFactsGraph.carrierEdges(of: graph, propertiesBuiltFirst: propertiesBuiltFirst, forMockGeneration: forMockGeneration, edgeIsFill: edgeIsFill, builtTypes: builtTypes, nodeProperties: nodeProperties, childProperties: childProperties) : [:])

		let waitsByType = worldHoldsHoles && !forMockGeneration ? waitsByTypeOfScopesLeadingToPlaces(
			of: graph,
			builtTypes: builtTypes,
			nodeProperties: nodeProperties,
			childProperties: childProperties,
			carrierEdges: carrierEdges,
			followsEdge: followsEdge,
			siblingOrderReceives: siblingOrderReceives,
			facts: propertyFactsOfNodes,
		) : [:]

		// The order each scope builds its children in, and the loops of builders among them.
		var positions = [Int32](repeating: -1, count: graph.edgeCount)
		var inlinePositions = [Int32](repeating: -1, count: graph.edgeCount)
		var nodesReorderedByPlaces = Set<Int>()
		var loops = [Int32](repeating: -1, count: graph.edgeCount)
		// What each edge's member makes again as a member of its parent's loop of builders: a set per edge, never per node, so
		// one node that two parents' loops make different members again (or that one parent builds off its loop) is made
		// again per parent, each variant from the edge that made it.
		var madeAgainByEdge = [[LoopTarget]](repeating: [], count: graph.edgeCount)
		var hasLoop = false
		var rootLoopMembersReadOutsideTheirLoop = [DeclarationID]()
		// A test's observer, read once for the world.
		let observer = TypeFactsBuildOrderObservation.observer
		// A node with no edge, a leaf among them, has no child to order.
		for index in nodes.indices where !graph.edgeIndices(from: index).isEmpty {
			let edges = graph.edgeIndices(from: index)
			let childEdges = edges.filter(followsEdge)
			let children = childEdges.map { edge in
				SiblingOrder.Child(of: Int(graph.edgeTargets[edge]), in: graph, nodeProperties: nodeProperties, childProperties: childProperties, start: carrierEdges[edge] ?? .withSiblings)
			}
			let order = SiblingOrder.order(of: children, receives: index == 0 ? rootLevelSiblingOrderReceives ?? siblingOrderReceives.ofChildren(of: 0) : siblingOrderReceives.ofChildren(of: index), facts: propertyFactsOfNodes, waits: waitsByType[TypeInTree(tree: nodes[index].key.tree, type: builtTypes[index])] ?? [:])
			if let observer, !forMockGeneration, seeds == nil {
				observer(TypeFactsBuildOrderObservation(
					type: nodes[index].scope.instantiable.concreteInstantiable.asSource,
					order: labels(of: childEdges, in: order, of: graph),
				))
			}
			for (position, child) in order.orderedIndices.enumerated() {
				positions[childEdges[child]] = Int32(position)
			}
			if let inlineOrderedIndices = order.inlineOrderedIndices {
				for (position, child) in inlineOrderedIndices.enumerated() {
					inlinePositions[childEdges[child]] = Int32(position)
				}
				if inlineOrderedIndices != order.orderedIndices {
					nodesReorderedByPlaces.insert(index)
				}
			}
			// A loop is named by its first member's position, which a member ordered before it does not know yet.
			for (child, edge) in childEdges.enumerated() where order.loopByChild[child] >= 0 {
				loops[edge] = positions[childEdges[order.loopByChild[child]]]
			}
			if index == 0 {
				rootLoopMembersReadOutsideTheirLoop = order.readOutsideTheirLoop.map { DeclarationID(graph.edgeTargets[childEdges[$0]]) }.sorted()
			}
			// Each member a child rebinds is a call of that member's node, sorted by property as the rebindings are. A rename
			// has no body and is no node a call reaches: a rebound rename is a call of the member it renames, the sibling
			// built as its fulfilling property, under the rename's label and property (`ScopeGenerator.LoopRebinding`).
			for (child, edge) in childEdges.enumerated() {
				let member = Int(graph.edgeTargets[edge])
				var targets = [(property: Property, target: LoopTarget)]()
				if nodes[member].key.leaf == .none {
					for rebound in order.reboundByChild[child] {
						let reboundEdge = childEdges[rebound]
						let target = Int(graph.edgeTargets[reboundEdge])
						// A leaf holds no property ID (`TypeFactsDeclaration.propertyID`), so a rename is labeled by its property.
						guard let property = nodes[target].property else { continue }
						switch nodes[target].key.leaf {
						case .none:
							guard let propertyID = nodes[target].propertyID else { continue }
							let label = ids.labelID(of: propertyID)
							targets.append((property, LoopTarget(node: Int32(target), label: label, memberLabel: label, parentEdge: Int32(reboundEdge), reboundDeclaration: Int32(target))))
						case .alias,
						     .hole:
							// A hole is no builder, so only a rename's fulfilling member is found.
							if let fulfillingProperty = nodes[target].aliasFulfillingProperty, let memberEdge = childEdges.first(where: { nodes[Int(graph.edgeTargets[$0])].key.leaf == .none && nodes[Int(graph.edgeTargets[$0])].property == fulfillingProperty }) {
								targets.append((property, LoopTarget(node: graph.edgeTargets[memberEdge], label: ids.labelID(of: property), memberLabel: ids.labelID(of: fulfillingProperty), parentEdge: Int32(memberEdge), reboundDeclaration: Int32(target))))
							}
						}
					}
				}
				// In the order the member's body first receives each, as `ScopeGenerator.reboundProperties` rebinds them.
				let positions = targets.isEmpty ? [:] : TypeFactsGraph.firstReceivePositions(of: Set(targets.map(\.property.label)), beneath: member, in: graph)
				let sortedTargets = targets.sorted {
					(positions[$0.property.label] ?? Int.max, $0.property) < (positions[$1.property.label] ?? Int.max, $1.property)
				}.map(\.target)
				hasLoop = hasLoop || !sortedTargets.isEmpty
				madeAgainByEdge[edge] = sortedTargets
			}
			// A child that lists a property a sibling before it lists is never built: it follows the children built.
			var unbuiltPosition = Int32(order.orderedIndices.count)
			for edge in childEdges where positions[edge] < 0 {
				positions[edge] = unbuiltPosition
				unbuiltPosition += 1
			}
			// The fills follow the children, as the generator orders a call's fills after what it builds: a fill whose tree
			// holds a place starts after the fills that hold none (`ScopeGenerator.startsAsCarrier`).
			var fillPosition = Int32(childEdges.count)
			for startsAsCarrier in [false, true] {
				for edge in edges where !followsEdge(edge) && (carrierEdges[edge] == .last) == startsAsCarrier {
					positions[edge] = fillPosition
					fillPosition += 1
				}
			}
		}
		// Where no sibling holds a place, and for every edge the order leaves unbuilt or a fill, the inline order is the build
		// order.
		for edge in inlinePositions.indices where inlinePositions[edge] < 0 {
			inlinePositions[edge] = positions[edge]
		}
		return BuildOrder(holesArePlaces: holesArePlaces, casesBeneath: casesBeneath, carrierEdges: carrierEdges, positions: positions, inlinePositions: inlinePositions, nodesReorderedByPlaces: nodesReorderedByPlaces, loops: loops, madeAgainByEdge: madeAgainByEdge, hasLoop: hasLoop, rootLoopMembersReadOutsideTheirLoop: rootLoopMembersReadOutsideTheirLoop)
	}

	/// For each type of a library's tree that a place or a way to one stands in and that several declarations build, the
	/// siblings each of its properties waits on at any of them. The library's code builds such a type in one order wherever it
	/// stands, but a declaration further around a cycle may not show what a property reads: what fills a place of another
	/// library is entered again there and reads nothing of the scope. So every declaration orders its children by what the
	/// type's declarations read together, and by what each child's type reads at its first declaration.
	private static func waitsByTypeOfScopesLeadingToPlaces(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		builtTypes: [Int32],
		nodeProperties: [Int32],
		childProperties: [(instance: Int32, aliasFulfilling: Int32)],
		carrierEdges: [Int: SiblingOrder.Start],
		followsEdge: (Int) -> Bool,
		siblingOrderReceives: SiblingOrderReceives,
		facts: TypeFactsPropertyFacts,
	) -> [TypeInTree: [Int32: Set<Int32>]] {
		var nodesByType = [TypeInTree: [Int]]()
		for index in graph.nodes.indices where graph.nodes[index].key.leaf == .none && graph.edgeIndices(from: index).contains(where: { followsEdge($0) && carrierEdges[$0] != nil }) {
			nodesByType[TypeInTree(tree: graph.nodes[index].key.tree, type: builtTypes[index]), default: []].append(index)
		}
		var firstNodeByType = [TypeInTree: Int32]()
		for index in graph.nodes.indices where graph.nodes[index].key.leaf == .none {
			let type = TypeInTree(tree: graph.nodes[index].key.tree, type: builtTypes[index])
			if firstNodeByType[type] == nil {
				firstNodeByType[type] = Int32(index)
			}
		}
		return nodesByType.compactMapValues { nodes in
			var waits = [Int32: Set<Int32>]()
			for (position, node) in nodes.enumerated() {
				let children = graph.edgeIndices(from: node).filter(followsEdge).map { edge in
					SiblingOrder.Child(of: Int(graph.edgeTargets[edge]), in: graph, nodeProperties: nodeProperties, childProperties: childProperties, start: carrierEdges[edge] ?? .withSiblings)
				}
				var dependencies = SiblingOrder.siblingGraph(of: children, receives: siblingOrderReceives.ofChildren(of: node), facts: facts).dependencies
				// The children's types are the same at each of the declarations, so one asks for all.
				if position == 0 {
					let childrenAtFirstDeclaration = children.map { child in
						guard graph.nodes[Int(child.node)].key.leaf == .none else { return child }
						var childAtFirstDeclaration = child
						childAtFirstDeclaration.node = firstNodeByType[TypeInTree(tree: graph.nodes[Int(child.node)].key.tree, type: builtTypes[Int(child.node)])] ?? child.node
						return childAtFirstDeclaration
					}
					// Where every child stands at its type's first declaration already, the answer would be the one above.
					if zip(children, childrenAtFirstDeclaration).contains(where: { $0.node != $1.node }) {
						for (index, siblings) in SiblingOrder.siblingGraph(of: childrenAtFirstDeclaration, receives: siblingOrderReceives.ofChildren(of: node), facts: facts).dependencies.enumerated() {
							dependencies[index].formUnion(siblings)
						}
					}
				}
				GenerationWork.record(children.count + dependencies.lazy.map(\.count).reduce(0, +), by: .orderingSiblings)
				for (child, siblings) in zip(children, dependencies) where !siblings.isEmpty {
					waits[child.property, default: []].formUnion(siblings.lazy.map { children[$0].property })
				}
			}
			return waits.isEmpty ? nil : waits
		}
	}

	/// A type as one tree builds it.
	private struct TypeInTree: Hashable {
		let tree: Int32
		let type: Int32
	}

	/// The labels of the children `edges` build, in `order`, for an observer: a loop's members in brackets.
	private static func labels(of edges: [Int], in order: SiblingOrder.Result, of graph: OrderedGraph<TypeFactsDeclaration>) -> [String] {
		order.orderedIndices.map { child in
			let label = graph.nodes[Int(graph.edgeTargets[edges[child]])].property?.label ?? ""
			return order.loopByChild[child] < 0 ? label : "[\(label)]"
		}
	}
}

/// What a test sees of the order the children of a production declaration are built in, once for each time they are sorted.
public struct TypeFactsBuildOrderObservation: Sendable {
	/// The type the declaration builds.
	public let type: String
	/// The children's labels in the order they are built, each member of a loop of builders in brackets.
	public let order: [String]

	/// Called with each order, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsBuildOrderObservation) -> Void>?
}
