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

		// The bindings of each node, in the order its scope binds them: the forwarded properties, the dependencies a mock is
		// passed, then each child as it is built. A seam's own parameters are read from above its root, as its caller
		// hands them, and are no binding yet.
		var bindings = [TypeFactsWorldBinding]()
		var bindingOffsets = [Int32]()
		bindingOffsets.reserveCapacity(nodes.count + 1)
		var bindingsBefore = [Int32](repeating: 0, count: graph.edgeCount)
		for (index, node) in nodes.enumerated() {
			bindingOffsets.append(Int32(bindings.count))
			guard node.key.leaf == .none else { continue }
			let instantiable = node.scope.instantiable
			let recordIDs = recordFacts(of: node.scope)
			let declaringType = builtTypes[index]
			let module = instantiable.moduleName.map { ids.moduleID(ofName: $0) } ?? -1
			// Each binding names the location of the first dependency of its label (`TypeFactsRecordFacts`), then gives its
			// property's label and the property their IDs, in that order.
			func append(_ propertyIDs: (inout TypeFactsWorldIDs) -> (label: Int32, property: Int32), location: Dependency.DeclarationLocation?, isSeamParameter: Bool = false, isForwarded: Bool = false, isReceivedOnlyIfAvailable: Bool = false, isRebound: Bool = false) {
				let location = location.map { ids.id(of: $0) } ?? -1
				let (label, property) = propertyIDs(&ids)
				bindings.append(TypeFactsWorldBinding(
					label: label,
					property: property,
					declaringType: declaringType,
					declarationLocation: location,
					parameterTakingType: -1,
					declaringModule: module,
					isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable,
					isSeamParameter: isSeamParameter,
					isCycleParameter: false,
					isReboundByBuilderFunction: isRebound,
					isForwarded: isForwarded,
				))
			}
			for (dependencyIndex, dependency) in instantiable.dependencies.enumerated() where dependency.source == .forwarded {
				append({ ($0.labelID(of: dependency.property), $0.id(of: dependency.property)) }, location: recordIDs.dependencyLocations[dependencyIndex], isForwarded: true)
			}
			for (dependency, location) in zip(node.scope.instantiatedDependenciesNotGenerated, recordIDs.notGeneratedLocations) {
				append({ ($0.labelID(of: dependency.property), $0.id(of: dependency.property)) }, location: location)
			}
			let edges = graph.edgeIndices(from: index)
			var childEdgesByPosition = [Int](repeating: 0, count: edges.count(where: followsEdge))
			for edge in edges where followsEdge(edge) {
				childEdgesByPosition[Int(positions[edge])] = edge
			}
			for edge in childEdgesByPosition {
				bindingsBefore[edge] = Int32(bindings.count) - bindingOffsets[index]
				let target = Int(graph.edgeTargets[edge])
				let child = nodes[target]
				if let propertyID = child.propertyID {
					append({ ($0.labelID(of: propertyID), $0.id(of: propertyID)) }, location: recordIDs.entryLocations[Int(edgeEntries[edge])], isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: loops[edge] >= 0)
				} else if let property = child.property {
					append({ ($0.labelID(of: property), $0.id(of: property)) }, location: recordIDs.entryLocations[Int(edgeEntries[edge])], isReceivedOnlyIfAvailable: child.isOnlyIfAvailableAlias, isRebound: loops[edge] >= 0)
				}
			}
			for edge in edges where !followsEdge(edge) {
				bindingsBefore[edge] = Int32(bindings.count) - bindingOffsets[index]
			}
		}
		bindingOffsets.append(Int32(bindings.count))
		return WorldBindings(bindings: bindings, bindingOffsets: bindingOffsets, bindingsBefore: bindingsBefore)
	}
}
