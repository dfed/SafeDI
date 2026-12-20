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
		let carrierEdges: Set<Int>
		let positions: [Int32]
		/// Each edge's position in the inline order: its parent's build order without a child that holds a place starting
		/// after its siblings (`ScopeGenerator.inlineOrdered(_:property:)`), which orders a mock's overrides and its
		/// configurations' fields. The build order where no sibling holds a place.
		let inlinePositions: [Int32]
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
		forMockGeneration: Bool,
		seeds: [Seed]?,
		nodeProperties: [Int32],
		builtTypes: [Int32],
		childProperties: [(instance: Int32, aliasFulfilling: Int32)],
		siblingOrderReceives: TypeFactsReceives,
		rootLevelSiblingOrderReceives: TypeFactsReceives?,
		propertyFactsOfNodes: TypeFactsPropertyFacts,
		moduleDeclarationIDs: [Int32],
		ids: inout TypeFactsWorldIDs,
	) -> BuildOrder {
		let nodes = graph.nodes
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}

		// A hole is a place only in a seam's own tree or a public mock's: in any other world it is a property passed `nil`.
		// The shared graph holds no place, and may hold no node.
		let holesArePlaces = if seeds == nil, let rootInstantiable = nodes.first?.scope.instantiable {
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
		let carrierEdges = worldHoldsHoles ? TypeFactsGraph.carrierEdges(of: graph, edgeIsFill: edgeIsFill, builtTypes: builtTypes, nodeProperties: nodeProperties) : []

		// The order each scope builds its children in, and the loops of builders among them.
		var positions = [Int32](repeating: -1, count: graph.edgeCount)
		var inlinePositions = [Int32](repeating: -1, count: graph.edgeCount)
		var loops = [Int32](repeating: -1, count: graph.edgeCount)
		// What each edge's member makes again as a member of its parent's loop of builders: a set per edge, never per node, so
		// one node that two parents' loops make different members again (or that one parent builds off its loop) is made
		// again per parent, each variant from the edge that made it.
		var madeAgainByEdge = [[LoopTarget]](repeating: [], count: graph.edgeCount)
		var hasLoop = false
		var rootLoopMembersReadOutsideTheirLoop = [DeclarationID]()
		// A production declaration no fill is built beneath orders its children alike in every world that reaches it, its
		// root's included, whose level nothing pins outside a mock: the module holds that order once
		// (`TypeFactsModuleOrders`). A world that holds a place starts the children that hold one last, by its own places.
		let readsModuleOrders = !forMockGeneration && seeds == nil && !worldHoldsHoles
		let holdsFillBeneath = readsModuleOrders ? TypeFactsGraph.componentsHoldingFillBeneath(of: graph, edgeIsFill: edgeIsFill) : []
		// A test's observer, read once for the world.
		let observer = TypeFactsModuleOrdersObservation.observer
		// A node with no edge, a leaf among them, has no child to order.
		for index in nodes.indices where !graph.edgeIndices(from: index).isEmpty {
			let edges = graph.edgeIndices(from: index)
			let childEdges = edges.filter(followsEdge)
			func sorted() -> SiblingOrder.Result {
				let children = childEdges.map { edge -> SiblingOrder.Child in
					let target = Int(graph.edgeTargets[edge])
					return SiblingOrder.Child(
						property: nodeProperties[target],
						instance: childProperties[target].instance,
						node: Int32(target),
						isAlias: nodes[target].key.leaf == .alias,
						isErasedAlias: nodes[target].key.leaf == .alias && nodes[target].key.erasedToConcreteExistential,
						onlyIfAvailableAliasFulfilling: childProperties[target].aliasFulfilling,
						isCarrier: carrierEdges.contains(edge),
					)
				}
				return SiblingOrder.order(of: children, receives: index == 0 ? rootLevelSiblingOrderReceives ?? siblingOrderReceives : siblingOrderReceives, facts: propertyFactsOfNodes)
			}
			let order: SiblingOrder.Result
			var isHeld = false
			if readsModuleOrders, !holdsFillBeneath[graph.component(of: index)] {
				let declaration = moduleDeclarationIDs[index]
				if let held = ids.changeModuleOrders({ $0.order(of: declaration, childCount: childEdges.count) }) {
					order = held
					isHeld = true
				} else {
					order = sorted()
					GenerationWork.record(ids.changeModuleOrders { orders in
						let elementCount = orders.elementCount
						orders.insert(order, of: declaration)
						return orders.elementCount - elementCount
					}, by: .holdingModuleOrders)
				}
			} else {
				order = sorted()
			}
			if let observer, !forMockGeneration, seeds == nil {
				observer(TypeFactsModuleOrdersObservation(
					type: nodes[index].scope.instantiable.concreteInstantiable.asSource,
					order: labels(of: childEdges, in: order, of: graph),
					sorted: labels(of: childEdges, in: isHeld ? sorted() : order, of: graph),
				))
			}
			for (position, child) in order.orderedIndices.enumerated() {
				positions[childEdges[child]] = Int32(position)
			}
			if let inlineOrderedIndices = order.inlineOrderedIndices {
				for (position, child) in inlineOrderedIndices.enumerated() {
					inlinePositions[childEdges[child]] = Int32(position)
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
				for edge in edges where !followsEdge(edge) && carrierEdges.contains(edge) == startsAsCarrier {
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
		return BuildOrder(holesArePlaces: holesArePlaces, casesBeneath: casesBeneath, carrierEdges: carrierEdges, positions: positions, inlinePositions: inlinePositions, loops: loops, madeAgainByEdge: madeAgainByEdge, hasLoop: hasLoop, rootLoopMembersReadOutsideTheirLoop: rootLoopMembersReadOutsideTheirLoop)
	}

	/// Whether a fill is built by some member of each component of `graph`, or by a node one reaches, by component.
	private static func componentsHoldingFillBeneath(of graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool]) -> [Bool] {
		var holdsFill = [Bool](repeating: false, count: graph.componentCount)
		guard edgeIsFill.contains(true) else { return holdsFill }
		var nodesByComponent = [[Int32]](repeating: [], count: graph.componentCount)
		for index in graph.nodes.indices {
			nodesByComponent[graph.component(of: index)].append(Int32(index))
		}
		// A component's number is lower than that of every other component that reaches it.
		for component in holdsFill.indices {
			holdsFill[component] = nodesByComponent[component].contains { member in
				graph.edgeIndices(from: Int(member)).contains { edgeIsFill[$0] || holdsFill[graph.component(of: Int(graph.edgeTargets[$0]))] }
			}
		}
		return holdsFill
	}

	/// The labels of the children `edges` build, in `order`, for an observer: a loop's members in brackets.
	private static func labels(of edges: [Int], in order: SiblingOrder.Result, of graph: OrderedGraph<TypeFactsDeclaration>) -> [String] {
		order.orderedIndices.map { child in
			let label = graph.nodes[Int(graph.edgeTargets[edges[child]])].property?.label ?? ""
			return order.loopByChild[child] < 0 ? label : "[\(label)]"
		}
	}
}
