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
	/// What `worldBindings(of:…)` finds of the bindings of a world’s nodes.
	struct WorldBindings {
		let bindings: [TypeFactsWorldBinding]
		let bindingOffsets: [Int32]
		let bindingsBefore: [Int32]
	}

	/// The bindings of each node of a world, in the order its scope binds them, and how many of its node’s bindings come
	/// before each edge.
	static func worldBindings(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		edgeEntries: [Int32],
		edgeIsFill: [Bool],
		builtTypes: [Int32],
		positions: [Int32],
		loops: [Int32],
		ids: inout TypeFactsWorldIDs,
		recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord,
	) -> WorldBindings {
		let nodes = graph.nodes
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}
		// What each record of the world gives its facts, made once per record (`TypeFactsRecordFacts`).
		func recordFacts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
			recordFactsByRecord.facts(of: scope)
		}

		// The bindings of each node, in the order its scope binds them (`forEachBinding(of:…)`). A seam's own parameters are
		// read from above its root, as its caller hands them, and are no binding yet.
		var bindings = [TypeFactsWorldBinding]()
		var bindingOffsets = [Int32]()
		bindingOffsets.reserveCapacity(nodes.count + 1)
		var bindingsBefore = [Int32](repeating: 0, count: graph.edgeCount)
		for (index, node) in nodes.enumerated() {
			bindingOffsets.append(Int32(bindings.count))
			guard node.key.leaf == .none else { continue }
			let nodeRecordFacts = recordFacts(of: node.scope)
			let declaringType = builtTypes[index]
			let module = node.scope.instantiable.moduleName.map { ids.moduleID(ofName: $0) } ?? -1
			let edges = graph.edgeIndices(from: index)
			var childEdgesByPosition = [Int](repeating: 0, count: edges.count(where: followsEdge))
			for edge in edges where followsEdge(edge) {
				childEdgesByPosition[Int(positions[edge])] = edge
			}
			TypeFactsGraph.forEachBinding(
				of: node,
				recordFacts: nodeRecordFacts,
				children: childEdgesByPosition.lazy.map { edge in (child: nodes[Int(graph.edgeTargets[edge])], entry: Int(edgeEntries[edge]), isRebound: loops[edge] >= 0) },
				beforeChild: { position in
					bindingsBefore[childEdgesByPosition[position]] = Int32(bindings.count) - bindingOffsets[index]
				},
				bind: { binding in
					// Each binding names the location of the first dependency of its label (`TypeFactsRecordFacts`), then gives
					// its property's label and the property their IDs, in that order.
					let location = binding.location.map { ids.id(of: $0) } ?? -1
					let (label, property) = switch binding.property {
					case let .id(propertyID):
						(ids.labelID(of: propertyID), ids.id(of: propertyID))
					case let .value(property):
						(ids.labelID(of: property), ids.id(of: property))
					}
					bindings.append(TypeFactsWorldBinding(
						label: label,
						property: property,
						declaringType: declaringType,
						declarationLocation: location,
						parameterTakingType: -1,
						declaringModule: module,
						isReceivedOnlyIfAvailable: binding.isReceivedOnlyIfAvailable,
						isSeamParameter: false,
						isCycleParameter: false,
						isReboundByBuilderFunction: binding.isRebound,
						isForwarded: binding.isForwarded,
					))
				},
			)
			for edge in edges where !followsEdge(edge) {
				bindingsBefore[edge] = Int32(bindings.count) - bindingOffsets[index]
			}
		}
		bindingOffsets.append(Int32(bindings.count))
		return WorldBindings(bindings: bindings, bindingOffsets: bindingOffsets, bindingsBefore: bindingsBefore)
	}

	/// One binding a node's scope makes, before any ID is given: the property it binds, by the generator's ID where its
	/// record holds one, where the first dependency of its label is declared, and how it is bound.
	struct BindingInput {
		enum BoundProperty {
			case id(PropertyID)
			case value(Property)
		}

		let property: BoundProperty
		let location: Dependency.DeclarationLocation?
		let isForwarded: Bool
		let isReceivedOnlyIfAvailable: Bool
		let isRebound: Bool
	}

	/// Calls `bind` with each binding `node`'s scope makes, in the order it binds them: the forwarded properties, the
	/// dependencies a mock is passed, then each child as it is built. `children` are the node's declared children in the
	/// order its scope builds them, each with its record's entry and whether its scope's builder functions make it again;
	/// `beforeChild` is called with each child's position before its binding. A world and the module's bindings column
	/// (`TypeFactsModuleBindings`) both read a node's bindings from here, each giving them IDs of its own.
	static func forEachBinding(
		of node: TypeFactsDeclaration,
		recordFacts: TypeFactsRecordFacts,
		children: some Sequence<(child: TypeFactsDeclaration, entry: Int, isRebound: Bool)>,
		beforeChild: (Int) -> Void,
		bind: (BindingInput) -> Void,
	) {
		for (dependencyIndex, dependency) in node.scope.instantiable.dependencies.enumerated() where dependency.source == .forwarded {
			bind(BindingInput(property: .value(dependency.property), location: recordFacts.dependencyLocations[dependencyIndex], isForwarded: true, isReceivedOnlyIfAvailable: false, isRebound: false))
		}
		for (dependency, location) in zip(node.scope.instantiatedDependenciesNotGenerated, recordFacts.notGeneratedLocations) {
			bind(BindingInput(property: .value(dependency.property), location: location, isForwarded: false, isReceivedOnlyIfAvailable: false, isRebound: false))
		}
		for (position, (child, entry, isRebound)) in children.enumerated() {
			beforeChild(position)
			if let propertyID = child.propertyID {
				bind(BindingInput(property: .id(propertyID), location: recordFacts.entryLocations[entry], isForwarded: false, isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: isRebound))
			} else if let property = child.property {
				bind(BindingInput(property: .value(property), location: recordFacts.entryLocations[entry], isForwarded: false, isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: isRebound))
			}
		}
	}
}
