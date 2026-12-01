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
	/// What `edgeColumns(of:…)` finds of a world’s edges and parents.
	struct EdgeColumns {
		let cycleIDs: [CycleID]
		let twins: [Int32]
		let edgeFacts: [TypeFactsEdge]
		let buildsInsideSendableFunction: [Bool]
		let parentOffsets: [Int32]
		let parents: [TypeFactsParent]
	}

	/// The cycle identity of each node of a world, the facts of its edges, the nodes some route builds inside a
	/// `@Sendable` function, and the parents of each node.
	static func edgeColumns(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
		edgeIsFill: [Bool],
		positions: [Int32],
		loops: [Int32],
		carrierEdges: Set<Int>,
		bindingOffsets: [Int32],
		bindingsBefore: [Int32],
	) -> EdgeColumns {
		let nodes = graph.nodes

		let (cycleIDs, twins) = TypeFactsGraph.cycleIdentitiesAndTwins(count: nodes.count) { nodes[$0] }

		// The edges' facts.
		var edgeFacts = [TypeFactsEdge]()
		edgeFacts.reserveCapacity(graph.edgeCount)
		var fillHoleByEdge = [Int32: SeamSignature.Hole]()
		for (edge, hole) in fillHoles {
			fillHoleByEdge[edge] = hole
		}
		for index in nodes.indices {
			for edge in graph.edgeIndices(from: index) {
				let target = graph.edgeTargets[edge]
				// A fill opens what its fulfiller's wrapper opens, or, where the place is built in another `@Sendable` function,
				// that function.
				let targetOpens = TypeFactsGraph.opens(nodes[Int(target)])
				let opens = fillHoleByEdge[Int32(edge)].map { $0.isSendable && targetOpens != .sendableInstantiatorBuilder && targetOpens != .sendableLazyWrapper ? TypeFactsFunctionOpened.otherSendableFunction : targetOpens } ?? targetOpens
				edgeFacts.append(TypeFactsEdge(
					child: target,
					buildPosition: positions[edge],
					loop: loops[edge],
					opens: opens,
					isFill: edgeIsFill[edge],
					bindingsBefore: bindingsBefore[edge],
					isCallEdge: graph.componentByNode[Int(target)] == graph.componentByNode[index] && graph.isOnCycle(index),
					isCarrier: carrierEdges.contains(edge),
				))
			}
		}

		// The nodes some route builds inside a `@Sendable` function: beneath an edge that opens one, through every edge but a
		// call of a cycle, whose callee's function is declared apart. Each node is marked once.
		var buildsInsideSendableFunction = [Bool](repeating: false, count: nodes.count)
		var insideSendableToVisit = [Int]()
		for edge in edgeFacts.indices where edgeFacts[edge].opens.isSendable && !edgeFacts[edge].isCallEdge && !buildsInsideSendableFunction[Int(edgeFacts[edge].child)] {
			buildsInsideSendableFunction[Int(edgeFacts[edge].child)] = true
			insideSendableToVisit.append(Int(edgeFacts[edge].child))
		}
		while let node = insideSendableToVisit.popLast() {
			for edge in graph.edgeIndices(from: node) where !edgeFacts[edge].isCallEdge && !buildsInsideSendableFunction[Int(edgeFacts[edge].child)] {
				buildsInsideSendableFunction[Int(edgeFacts[edge].child)] = true
				insideSendableToVisit.append(Int(edgeFacts[edge].child))
			}
		}

		// The parents of each node, in the order the walk meets each edge, each with the bindings before its edge.
		var parentCounts = [Int32](repeating: 0, count: nodes.count + 1)
		for edge in 0..<graph.edgeCount {
			parentCounts[Int(graph.edgeTargets[edge]) + 1] += 1
		}
		for index in nodes.indices {
			parentCounts[index + 1] += parentCounts[index]
		}
		let parentOffsets = parentCounts
		var parentSlots = parentCounts
		var parents = [TypeFactsParent](repeating: TypeFactsParent(parent: -1, segmentStart: 0, segmentCount: 0), count: graph.edgeCount)
		for index in nodes.indices {
			for edge in graph.edgeIndices(from: index) {
				let target = Int(graph.edgeTargets[edge])
				parents[Int(parentSlots[target])] = TypeFactsParent(parent: Int32(index), segmentStart: bindingOffsets[index], segmentCount: bindingsBefore[edge])
				parentSlots[target] += 1
			}
		}
		return EdgeColumns(cycleIDs: cycleIDs, twins: twins, edgeFacts: edgeFacts, buildsInsideSendableFunction: buildsInsideSendableFunction, parentOffsets: parentOffsets, parents: parents)
	}
}
