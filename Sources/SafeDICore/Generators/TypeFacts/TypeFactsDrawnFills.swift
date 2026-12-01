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

/// The fills of a world's calls whose code is generated and whose tree leads to a place, the fills a call inside a fill of
/// the same call can pass by name and so re-enter: the per-type facts' column of what the tree finds as
/// `DependencyTreeGenerator.emittingFillsByKey(inTreeRootedAt:)` and `leadsToPlace(_:reenteringFills:)`.
///
/// A fill's code is generated where no call enclosing its call passes a fill of its key, which its call then re-enters
/// rather than builds, and where it is the first of its call's fills of its case nested by type, whose one function
/// generates the code of every place of the case (`ScopeGenerator.fillCaseKey(of:)`). Such a fill leads to a place where
/// its tree builds a place or a call that passes one up, or holds a call that re-enters a fill of a key some such fill
/// has, found as a fixed point, so a chain of re-entries leads there too; a fill of a key another fill leads by is in the
/// set too, as `leadsToPlace` reads the key.
///
/// Built once per world, children before parents: one walk of the graph from each root marks each node whose tree leads
/// to a place, and finds each call that re-enters a fill; then a worklist over the keys that lead marks each call that
/// re-enters one, and each node above it, along every edge the tree builds (no edge that closes a cycle or re-enters a
/// fill), each node at most once, and a fill whose node is newly marked pushes its key. So the work is linear in the
/// edges and the re-entries. It reads no root's pins or receives, only the graph and its fills. Held for as long as its
/// world.
///
/// Only what a seam's signature reads of its tree reads the set (`DependencyTreeGenerator.drawnFillKeys(of:world:)`), so a
/// mock world holds the empty set, made with no walk: drawing every mock world's fills grew with the mock roots times the
/// places of the calls they share (`SafeDIToolMockRootScalingTests`' `mock_drawsNoFills_…`).
struct TypeFactsDrawnFills: Sendable {
	/// The indices into the world's fills (`TypeFactsGraph.fills`) of the fills in the set, in edge order.
	let fills: [Int32]
	/// The first of `fills` of each fill key (`TypeFactsFill.key`), indexed by that key, or -1 for a key no fill of the set
	/// has: a flat column, as every column of the graph is, since the keys are dense IDs.
	let fillByKey: [Int32]

	/// Whether the fill at `fill` among the world's fills is in the set.
	func contains(fill: Int32) -> Bool {
		Int(fill) < isDrawn.count && isDrawn[Int(fill)]
	}

	/// Each of the world's fills, whether it is in the set.
	private let isDrawn: [Bool]

	/// The empty set, of a world nothing asks the set of.
	init() {
		fills = []
		fillByKey = []
		isDrawn = []
	}

	/// - Parameters:
	///   - fills: The world's fills, in edge order.
	///   - caseKeys: For each of `fills`, the ID of its case nested by type (`ScopeGenerator.fillCaseKey(of:)`), of which
	///     the first fill of a call generates the code; a place with no such case is a case of its own.
	///   - caseKeyCount: How many IDs `caseKeys` names.
	///   - keyCount: How many fill keys the world interns.
	///   - nodeLeadsToPlace: Whether each node is itself a place or a call that passes one up.
	init(graph: OrderedGraph<TypeFactsDeclaration>, fills: [TypeFactsFill], caseKeys: [Int32], caseKeyCount: Int, keyCount: Int, nodeLeadsToPlace: [Bool]) {
		let nodeCount = graph.nodes.count
		let edgeCount = graph.edgeCount
		var fillByEdge = [Int32](repeating: -1, count: edgeCount)
		for (index, fill) in fills.enumerated() {
			fillByEdge[Int(fill.edge)] = Int32(index)
		}
		// Per fill: whether the walk found its call re-entering it rather than building it, and whether its code is generated.
		var isReentry = [Bool](repeating: false, count: fills.count)
		var emitsCode = [Bool](repeating: false, count: fills.count)
		// The calls that re-enter a fill of each key, by the key.
		var reenteringCallsByKey = [[Int32]](repeating: [], count: keyCount)
		// Whether the tree builds each edge: none that closes a cycle on a declaration above, re-enters a fill, or leaves a
		// node the walk never reaches.
		var isBuilt = [Bool](repeating: false, count: edgeCount)
		var leads = nodeLeadsToPlace
		// How many calls on the walk's stack build a fill of each key, and the last call that claimed each case.
		var openCountByKey = [Int32](repeating: 0, count: keyCount)
		var callClaimingCase = [Int32](repeating: -1, count: caseKeyCount)
		// 0: not reached; 1: on the walk's stack; 2: finished.
		var state = [UInt8](repeating: 0, count: nodeCount)
		var work = 0

		struct Frame {
			let node: Int
			var nextEdge: Int
		}
		func open(_ node: Int) -> Frame {
			state[node] = 1
			let edges = graph.edgeIndices(from: node)
			for edge in edges where fillByEdge[edge] >= 0 {
				let fill = Int(fillByEdge[edge])
				let key = Int(fills[fill].key)
				work += 1
				if openCountByKey[key] > 0 {
					isReentry[fill] = true
					reenteringCallsByKey[key].append(Int32(node))
				} else {
					let caseKey = Int(caseKeys[fill])
					if callClaimingCase[caseKey] != Int32(node) {
						callClaimingCase[caseKey] = Int32(node)
						emitsCode[fill] = true
					}
				}
			}
			for edge in edges where fillByEdge[edge] >= 0 && !isReentry[Int(fillByEdge[edge])] {
				openCountByKey[Int(fills[Int(fillByEdge[edge])].key)] += 1
			}
			return Frame(node: node, nextEdge: edges.lowerBound)
		}

		for start in 0..<nodeCount where graph.isRoot(start) && state[start] == 0 {
			var frames = [open(start)]
			while let frame = frames.last {
				let node = frame.node
				let edges = graph.edgeIndices(from: node)
				if frame.nextEdge < edges.upperBound {
					let edge = frame.nextEdge
					frames[frames.count - 1].nextEdge += 1
					work += 1
					// A re-entered fill is not built again: its edge reaches nothing.
					guard fillByEdge[edge] < 0 || !isReentry[Int(fillByEdge[edge])] else { continue }
					let target = Int(graph.edgeTargets[edge])
					switch state[target] {
					case 0:
						isBuilt[edge] = true
						frames.append(open(target))
					case 1:
						// A cycle closed on a declaration above: the place that closes it builds nothing.
						break
					default:
						isBuilt[edge] = true
						leads[node] = leads[node] || leads[target]
					}
					continue
				}
				frames.removeLast()
				state[node] = 2
				for edge in edges where fillByEdge[edge] >= 0 && !isReentry[Int(fillByEdge[edge])] {
					openCountByKey[Int(fills[Int(fillByEdge[edge])].key)] -= 1
				}
				if let parent = frames.last?.node {
					leads[parent] = leads[parent] || leads[node]
				}
			}
		}

		// Each node's edges from the nodes that build it, and each edge's source.
		var sourceByEdge = [Int32](repeating: -1, count: edgeCount)
		var builtEdgeOffsets = [Int32](repeating: 0, count: nodeCount + 1)
		for node in 0..<nodeCount {
			for edge in graph.edgeIndices(from: node) {
				sourceByEdge[edge] = Int32(node)
				if isBuilt[edge] {
					builtEdgeOffsets[Int(graph.edgeTargets[edge]) + 1] += 1
				}
			}
		}
		for node in 0..<nodeCount {
			builtEdgeOffsets[node + 1] += builtEdgeOffsets[node]
		}
		var slots = builtEdgeOffsets
		var builtEdgesByTarget = [Int32](repeating: -1, count: Int(builtEdgeOffsets[nodeCount]))
		for edge in 0..<edgeCount where isBuilt[edge] {
			let target = Int(graph.edgeTargets[edge])
			builtEdgesByTarget[Int(slots[target])] = Int32(edge)
			slots[target] += 1
		}

		// The marked nodes are closed upward along the built edges, so a walk up from a newly marked node stops at the nodes
		// already marked.
		var keyLeads = [Bool](repeating: false, count: keyCount)
		var keysToVisit = [Int32]()
		func reach(_ fill: Int) {
			let key = Int(fills[fill].key)
			if emitsCode[fill], !keyLeads[key] {
				keyLeads[key] = true
				keysToVisit.append(Int32(key))
			}
		}
		for (index, fill) in fills.enumerated() where isBuilt[Int(fill.edge)] && leads[Int(graph.edgeTargets[Int(fill.edge)])] {
			reach(index)
		}
		var nodesToVisit = [Int32]()
		while let key = keysToVisit.popLast() {
			for call in reenteringCallsByKey[Int(key)] where !leads[Int(call)] {
				leads[Int(call)] = true
				nodesToVisit.append(call)
				while let node = nodesToVisit.popLast() {
					work += 1
					for edge in builtEdgesByTarget[Int(builtEdgeOffsets[Int(node)])..<Int(builtEdgeOffsets[Int(node) + 1])] {
						work += 1
						if fillByEdge[Int(edge)] >= 0 {
							reach(Int(fillByEdge[Int(edge)]))
						}
						let source = Int(sourceByEdge[Int(edge)])
						if !leads[source] {
							leads[source] = true
							nodesToVisit.append(Int32(source))
						}
					}
				}
			}
			work += reenteringCallsByKey[Int(key)].count
		}

		var drawn = [Int32]()
		var fillByKey = [Int32](repeating: -1, count: keyCount)
		var isDrawn = [Bool](repeating: false, count: fills.count)
		for (index, fill) in fills.enumerated() where isBuilt[Int(fill.edge)] && emitsCode[index] && (leads[Int(graph.edgeTargets[Int(fill.edge)])] || keyLeads[Int(fill.key)]) {
			drawn.append(Int32(index))
			isDrawn[index] = true
			if fillByKey[Int(fill.key)] < 0 {
				fillByKey[Int(fill.key)] = Int32(index)
			}
		}
		GenerationWork.record(work, by: .drawingFills)
		self.fills = drawn
		self.fillByKey = fillByKey
		self.isDrawn = isDrawn
	}
}
