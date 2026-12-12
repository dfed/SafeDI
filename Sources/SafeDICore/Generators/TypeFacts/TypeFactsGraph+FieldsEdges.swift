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
	/// What each edge of a world opens and which nodes some route builds inside a `@Sendable` function, read of the graph and
	/// its fills alone, so the receives' folds (`receiveColumns(of:…)`) and the edges' facts (`edgeColumns(of:…)`) share one
	/// computation: an array per edge and one per node, which the world keeps in its edges' facts.
	struct SendableFunctionColumns {
		/// What the function each edge's target is built in opens, by the edge's position among the graph's edges.
		let opensByEdge: [TypeFactsFunctionOpened]
		/// Whether some route builds each node inside a `@Sendable` function.
		let buildsInsideSendableFunction: [Bool]

		/// Whether `edge`, from `source`, is a call of a cycle, whose callee's function is declared apart.
		func isCallEdge(_ edge: Int, from source: Int, in graph: OrderedGraph<TypeFactsDeclaration>) -> Bool {
			graph.componentByNode[Int(graph.edgeTargets[edge])] == graph.componentByNode[source] && graph.isOnCycle(source)
		}
	}

	/// What each edge of `graph` opens and the nodes some route builds inside a `@Sendable` function (`SendableFunctionColumns`).
	static func sendableFunctionColumns(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
	) -> SendableFunctionColumns {
		let nodes = graph.nodes
		var fillHoleByEdge = [Int32: SeamSignature.Hole]()
		for (edge, hole) in fillHoles {
			fillHoleByEdge[edge] = hole
		}
		var opensByEdge = [TypeFactsFunctionOpened]()
		opensByEdge.reserveCapacity(graph.edgeCount)
		for edge in 0..<graph.edgeCount {
			// A fill opens what its fulfiller's wrapper opens, or, where the place is built in another `@Sendable` function,
			// that function.
			let targetOpens = TypeFactsGraph.opens(nodes[Int(graph.edgeTargets[edge])])
			opensByEdge.append(fillHoleByEdge[Int32(edge)].map { $0.isSendable && targetOpens != .sendableInstantiatorBuilder && targetOpens != .sendableLazyWrapper ? TypeFactsFunctionOpened.otherSendableFunction : targetOpens } ?? targetOpens)
		}
		let columns = SendableFunctionColumns(opensByEdge: opensByEdge, buildsInsideSendableFunction: [])

		// The nodes some route builds inside a `@Sendable` function: beneath an edge that opens one, through every edge but a
		// call of a cycle, whose callee's function is declared apart. Each node is marked once.
		var buildsInsideSendableFunction = [Bool](repeating: false, count: nodes.count)
		var insideSendableToVisit = [Int]()
		for source in nodes.indices {
			for edge in graph.edgeIndices(from: source) where opensByEdge[edge].isSendable && !columns.isCallEdge(edge, from: source, in: graph) && !buildsInsideSendableFunction[Int(graph.edgeTargets[edge])] {
				buildsInsideSendableFunction[Int(graph.edgeTargets[edge])] = true
				insideSendableToVisit.append(Int(graph.edgeTargets[edge]))
			}
		}
		while let node = insideSendableToVisit.popLast() {
			for edge in graph.edgeIndices(from: node) where !columns.isCallEdge(edge, from: node, in: graph) && !buildsInsideSendableFunction[Int(graph.edgeTargets[edge])] {
				buildsInsideSendableFunction[Int(graph.edgeTargets[edge])] = true
				insideSendableToVisit.append(Int(graph.edgeTargets[edge]))
			}
		}
		return SendableFunctionColumns(opensByEdge: opensByEdge, buildsInsideSendableFunction: buildsInsideSendableFunction)
	}

	/// Whether some route builds each node of `graph` inside a `@Sendable` function that opens beneath the outermost seam
	/// call's fill on that route, whose own function holds what the root keeps after its body: a node's own builder
	/// function between the outermost fill and the node, the node's included (a `Sendable` wrapper's, or one a cycle makes
	/// `@Sendable`, `nodeBuildsInSendableFunction`). A fill's own function counts for nothing, outermost or nested: the root
	/// declares each fill once, and a function kept after a fill's body is inside that fill's function. Along every edge but
	/// a re-entered fill (`OrderedGraph.isReentered(_:)`), which a call passes by name and builds nothing of, a cycle's
	/// included: a call inside a fill that builds its seam again reaches the declarations the fill's tree builds again, of
	/// one component with the call, and the call's fills are spelled there too. A second fold also counts each fill's
	/// own `@Sendable` function, for the functions the root declares at its top, outside every fill. Each fold
	/// enters each node at most twice, once beneath a fill and once inside such a function, so the work grows with the
	/// graph's edges.
	static func buildsInsideSendableFunctionBeneathFill(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		fillHoles: [(edge: Int32, hole: SeamSignature.Hole)],
		sendableFunctions: SendableFunctionColumns,
		fillBuildsInSendableFunction: [Bool],
		nodeBuildsInSendableFunction: [Bool],
	) -> SendableFunctionsBeneathFills {
		var work = 0
		var isFillEdge = [Bool](repeating: false, count: graph.edgeCount)
		for (edge, _) in fillHoles {
			isFillEdge[Int(edge)] = true
		}
		/// One fold from every fill, its own function counted as `countsOutermostFillsOwnFunction` says.
		func fold(countsOutermostFillsOwnFunction: Bool) -> [Bool] {
			var isBeneathFill = [Bool](repeating: false, count: graph.nodes.count)
			var isInsideSendableFunction = [Bool](repeating: false, count: graph.nodes.count)
			var toVisit = [Int]()
			func enter(_ node: Int, insideSendableFunction: Bool) {
				let insideSendableFunction = insideSendableFunction || nodeBuildsInSendableFunction[node]
				if insideSendableFunction, !isInsideSendableFunction[node] {
					isInsideSendableFunction[node] = true
					isBeneathFill[node] = true
					toVisit.append(node)
				} else if !isBeneathFill[node] {
					isBeneathFill[node] = true
					toVisit.append(node)
				}
			}
			func opensSendableFunction(_ edge: Int) -> Bool {
				if isFillEdge[edge] {
					// A fill's own `@Sendable` function (its hole's or its wrapper's, or made so by a `@Sendable` function
					// that refers to it, `fillBuildsInSendableFunction`) is declared once, and what is kept after its body
					// is inside it, so only the second fold counts it.
					countsOutermostFillsOwnFunction && (sendableFunctions.opensByEdge[edge].isSendable || fillBuildsInSendableFunction[edge])
				} else {
					sendableFunctions.opensByEdge[edge].isSendable
				}
			}
			// Each fill as the outermost on some route.
			for (edge, _) in fillHoles {
				let edge = Int(edge)
				work += 1
				enter(Int(graph.edgeTargets[edge]), insideSendableFunction: opensSendableFunction(edge))
			}
			// Beneath a fill, a `@Sendable` function that opens between the outermost fill and what it builds.
			while let node = toVisit.popLast() {
				for edge in graph.edgeIndices(from: node) where !graph.isReentered(edge) {
					work += 1
					enter(Int(graph.edgeTargets[edge]), insideSendableFunction: isInsideSendableFunction[node] || opensSendableFunction(edge))
				}
			}
			return isInsideSendableFunction
		}
		let columns = SendableFunctionsBeneathFills(
			beneathOutermostFill: fold(countsOutermostFillsOwnFunction: false),
			includingOutermostFillsOwn: fold(countsOutermostFillsOwnFunction: true),
		)
		GenerationWork.record(work, by: .foldingSendableFunctionsBeneathFills)
		return columns
	}

	/// What `buildsInsideSendableFunctionBeneathFill(of:…)` finds of each node.
	struct SendableFunctionsBeneathFills {
		/// Whether some route builds the node inside a `@Sendable` function that opens beneath the outermost fill on it.
		let beneathOutermostFill: [Bool]
		/// Whether some route builds the node inside a `@Sendable` function that is a fill's own or opens beneath a fill.
		let includingOutermostFillsOwn: [Bool]
	}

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
		edgeIsFill: [Bool],
		positions: [Int32],
		inlinePositions: [Int32],
		loops: [Int32],
		carrierEdges: Set<Int>,
		bindingOffsets: [Int32],
		bindingsBefore: [Int32],
		sendableFunctions: SendableFunctionColumns,
	) -> EdgeColumns {
		let nodes = graph.nodes

		let (cycleIDs, twins) = TypeFactsGraph.cycleIdentitiesAndTwins(count: nodes.count) { nodes[$0] }

		// The edges' facts.
		var edgeFacts = [TypeFactsEdge]()
		edgeFacts.reserveCapacity(graph.edgeCount)
		for index in nodes.indices {
			for edge in graph.edgeIndices(from: index) {
				let target = graph.edgeTargets[edge]
				edgeFacts.append(TypeFactsEdge(
					child: target,
					buildPosition: positions[edge],
					inlinePosition: inlinePositions[edge],
					loop: loops[edge],
					opens: sendableFunctions.opensByEdge[edge],
					isFill: edgeIsFill[edge],
					bindingsBefore: bindingsBefore[edge],
					isCallEdge: sendableFunctions.isCallEdge(edge, from: index, in: graph),
					isCarrier: carrierEdges.contains(edge),
				))
			}
		}
		let buildsInsideSendableFunction = sendableFunctions.buildsInsideSendableFunction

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

/// What a world holds itself of each edge, whatever the module serves: the loop of builders it is a member of, whether
/// it is a fill, the bindings before it, whether it is a call of a cycle and whether its child is a carrier. Its child,
/// build position and opened function are in the world's rows (`TypeFactsWorldEdgeRows`).
struct TypeFactsEdgeFlags: Sendable {
	let loop: Int32
	let isFill: Bool
	let bindingsBefore: Int32
	let isCallEdge: Bool
	let isCarrier: Bool
	let inlinePosition: Int32

	/// The 32-bit elements one holds.
	static let elementCount = 6
}

/// What each node of a world is and how it builds its edges, by node: a node the module holds a row of reads it
/// (`TypeFactsModuleEdges`), and the world holds a row only of a node that is not clean or that the module held no row
/// of when the world reached it. The world's own rows are its first run; each run of the module's it reads one of is
/// held by reference. Lives as long as the world.
struct TypeFactsWorldEdgeRows: Sendable {
	/// The world's own rows first, then the module's runs it reads.
	let runs: [TypeFactsEdgeRows]
	/// Where each node's row is, its run by its index in `runs`.
	let addressByNode: [TypeFactsModuleEdges.Address]

	func header(of node: Int) -> TypeFactsEdgeRows.Header {
		let address = addressByNode[node]
		return runs[Int(address.run)].headers[Int(address.row)]
	}

	/// The edge at `ordinal` among `node`'s edges.
	func edge(_ ordinal: Int, of node: Int) -> TypeFactsModuleEdges.Edge {
		let address = addressByNode[node]
		let run = runs[Int(address.run)]
		return run.edges[Int(run.headers[Int(address.row)].edgeStart) + ordinal]
	}

	/// The 32-bit elements of the rows the world holds itself.
	var ownElementCount: Int {
		runs.first?.elementCount ?? 0
	}
}

/// Each edge's facts, by edge, parallel to the graph's edge targets: what the world holds of each edge
/// (`TypeFactsEdgeFlags`) joined with its child and its row's build position and opened function, read from the world's
/// row of the edge's source or the module's (`TypeFactsWorldEdgeRows`). Reading an edge by its index alone finds its
/// source by a binary search; `edgeFacts(from:)` reads a node's edges with none, and iterating reads each edge once.
struct TypeFactsEdgeColumn: RandomAccessCollection, Sendable {
	init(graph: OrderedGraph<TypeFactsDeclaration>, rows: TypeFactsWorldEdgeRows, flags: [TypeFactsEdgeFlags]) {
		self.graph = graph
		self.rows = rows
		self.flags = flags
	}

	var startIndex: Int {
		0
	}

	var endIndex: Int {
		flags.count
	}

	subscript(edge: Int) -> TypeFactsEdge {
		fact(edge, from: graph.source(ofEdge: edge))
	}

	/// The facts of `node`'s edges, by edge index.
	func from(_ node: Int) -> TypeFactsNodeEdges {
		TypeFactsNodeEdges(column: self, node: node, edges: graph.edgeIndices(from: node))
	}

	func makeIterator() -> Iterator {
		Iterator(column: self)
	}

	struct Iterator: IteratorProtocol {
		fileprivate init(column: TypeFactsEdgeColumn) {
			self.column = column
		}

		mutating func next() -> TypeFactsEdge? {
			guard edge < column.flags.count else { return nil }
			while column.graph.edgeIndices(from: node).upperBound <= edge {
				node += 1
			}
			let fact = column.fact(edge, from: node)
			edge += 1
			return fact
		}

		private let column: TypeFactsEdgeColumn
		private var node = 0
		private var edge = 0
	}

	fileprivate func fact(_ edge: Int, from node: Int) -> TypeFactsEdge {
		let flags = flags[edge]
		let served = rows.edge(edge - graph.edgeOffset(of: node), of: node)
		return TypeFactsEdge(
			child: graph.edgeTargets[edge],
			buildPosition: served.buildPosition,
			inlinePosition: flags.inlinePosition,
			loop: flags.loop,
			opens: served.opens,
			isFill: flags.isFill,
			bindingsBefore: flags.bindingsBefore,
			isCallEdge: flags.isCallEdge,
			isCarrier: flags.isCarrier,
		)
	}

	fileprivate let graph: OrderedGraph<TypeFactsDeclaration>
	fileprivate let rows: TypeFactsWorldEdgeRows
	private let flags: [TypeFactsEdgeFlags]
}

/// One node's edges' facts (`TypeFactsEdgeColumn.from(_:)`), indexed by edge as the whole column is.
struct TypeFactsNodeEdges: RandomAccessCollection, Sendable {
	init(column: TypeFactsEdgeColumn, node: Int, edges: Range<Int>) {
		self.column = column
		self.node = node
		startIndex = edges.lowerBound
		endIndex = edges.upperBound
	}

	let startIndex: Int
	let endIndex: Int

	subscript(edge: Int) -> TypeFactsEdge {
		column.fact(edge, from: node)
	}

	private let column: TypeFactsEdgeColumn
	private let node: Int
}

/// Each node's kind, by node, read from the world's row of the node or the module's (`TypeFactsWorldEdgeRows`).
struct TypeFactsNodeKinds: Sendable {
	let rows: TypeFactsWorldEdgeRows

	subscript(node: Int) -> TypeFactsKind {
		rows.header(of: node).kind
	}
}

/// Each node's construction, by node, read from the world's row of the node or the module's (`TypeFactsWorldEdgeRows`).
struct TypeFactsNodeConstructions: Sendable {
	let rows: TypeFactsWorldEdgeRows

	subscript(node: Int) -> TypeFactsConstruction {
		rows.header(of: node).construction
	}
}

extension TypeFactsGraph {
	/// The world's rows of what each node is and how it builds its edges (`TypeFactsWorldEdgeRows`), from what the world
	/// folded of every node: a clean node the module holds a row of reads it, and stores nothing; a clean node the module
	/// holds none of gives the module its row, in one run with the other such nodes', in the serial phase; every other node
	/// keeps its own row. Under a test (`TypeFactsModuleEdgesObservation`), a node that reads the module's row has its own
	/// compared with it, and a node that gives one has its subtree walked again to show it clean.
	static func servedEdgeRows(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		kinds: [TypeFactsKind],
		constructions: [TypeFactsConstruction],
		edgeFacts: [TypeFactsEdge],
		isCleanNode: [Bool],
		moduleDeclarationIDs: [Int32],
		isNodeWorldBound: (_ node: Int) -> Bool,
		isEdgeWorldBound: (_ edge: Int) -> Bool,
		forMockGeneration: Bool,
		holesArePlaces: Bool,
		ids: inout TypeFactsWorldIDs,
	) -> TypeFactsWorldEdgeRows {
		let nodes = graph.nodes
		let observer = TypeFactsModuleEdgesObservation.observer
		let heldObserver = TypeFactsModuleEdgesObservation.heldObserver
		enum Pending {
			case own(Int32)
			case module(TypeFactsModuleEdges.Address)
			case given(Int32)
		}
		var own = TypeFactsEdgeRows.Builder()
		var given = TypeFactsEdgeRows.Builder()
		var givenDeclarations = [Int32]()
		var pending = [Pending]()
		pending.reserveCapacity(nodes.count)
		// The row of `node` as this world folded it, its children by the module's declaration IDs.
		func moduleRow(of node: Int) -> [TypeFactsModuleEdges.Edge] {
			graph.edgeIndices(from: node).map { edge in
				// A marked seam (`TypeFactsModuleEdges`): the position is this world's sibling order.
				TypeFactsModuleEdges.Edge(child: moduleDeclarationIDs[Int(graph.edgeTargets[edge])], buildPosition: edgeFacts[edge].buildPosition, opens: edgeFacts[edge].opens)
			}
		}
		for node in nodes.indices {
			if isCleanNode[node] {
				let declaration = moduleDeclarationIDs[node]
				if let address = ids.changeModuleEdges(forMockGeneration: forMockGeneration, { $0.address(of: declaration, holesArePlaces: holesArePlaces) }) {
					pending.append(.module(address))
					if let observer {
						let held = ids.changeModuleEdges(forMockGeneration: forMockGeneration) { $0.row(of: declaration, holesArePlaces: holesArePlaces) }
						observer(TypeFactsModuleEdgesObservation(
							declaration: description(of: nodes[node]),
							comparison: .laterWorld,
							held: held.map { describing(kind: $0.kind, construction: $0.construction, edges: Array($0.edges)) } ?? [],
							folded: describing(kind: kinds[node], construction: constructions[node], edges: moduleRow(of: node)),
						))
					}
				} else {
					let edges = moduleRow(of: node)
					pending.append(.given(given.append(kind: kinds[node], construction: constructions[node], edges: edges)))
					givenDeclarations.append(declaration)
					if let observer {
						let held = describing(kind: kinds[node], construction: constructions[node], edges: edges)
						observer(TypeFactsModuleEdgesObservation(
							declaration: description(of: nodes[node]),
							comparison: .firstReacher,
							held: held,
							folded: subtreeIsClean(of: node, in: graph, isNodeWorldBound: isNodeWorldBound, isEdgeWorldBound: isEdgeWorldBound) ? held : [],
						))
					}
					if let heldObserver {
						let held = [describing(kind: kinds[node], construction: constructions[node])] + graph.edgeIndices(from: node).map { edge in
							"\(description(of: nodes[Int(graph.edgeTargets[edge])])) at \(edgeFacts[edge].buildPosition) opens \(edgeFacts[edge].opens)"
						}
						heldObserver(TypeFactsModuleEdgesObservation(declaration: description(of: nodes[node]), comparison: .firstReacher, held: held, folded: held))
					}
				}
			} else {
				pending.append(.own(own.append(kind: kinds[node], construction: constructions[node], edges: graph.edgeIndices(from: node).map { edge in
					TypeFactsModuleEdges.Edge(child: graph.edgeTargets[edge], buildPosition: edgeFacts[edge].buildPosition, opens: edgeFacts[edge].opens)
				})))
			}
		}
		var runs = [own.built()]
		let givenRun: Int32
		if given.isEmpty {
			givenRun = -1
		} else {
			let rows = given.built()
			givenRun = Int32(runs.count)
			runs.append(rows)
			let heldElementCount = ids.changeModuleEdges(forMockGeneration: forMockGeneration) { $0.elementCount }
			_ = ids.changeModuleEdges(forMockGeneration: forMockGeneration) { $0.insert(rows, of: givenDeclarations, holesArePlaces: holesArePlaces) }
			GenerationWork.record(ids.changeModuleEdges(forMockGeneration: forMockGeneration) { $0.elementCount } - heldElementCount, by: .holdingEdgeColumns)
		}
		// Each run of the module's the world reads, in the order its nodes first read one.
		var runByModuleRun = [Int32: Int32]()
		var addressByNode = [TypeFactsModuleEdges.Address]()
		addressByNode.reserveCapacity(nodes.count)
		for entry in pending {
			switch entry {
			case let .own(row):
				addressByNode.append(TypeFactsModuleEdges.Address(run: 0, row: row))
			case let .given(row):
				addressByNode.append(TypeFactsModuleEdges.Address(run: givenRun, row: row))
			case let .module(address):
				let run: Int32
				if let held = runByModuleRun[address.run] {
					run = held
				} else {
					run = Int32(runs.count)
					runs.append(ids.changeModuleEdges(forMockGeneration: forMockGeneration) { $0.rows(inRun: address.run) })
					runByModuleRun[address.run] = run
				}
				addressByNode.append(TypeFactsModuleEdges.Address(run: run, row: address.row))
			}
		}
		return TypeFactsWorldEdgeRows(runs: runs, addressByNode: addressByNode)
	}

	private static func describing(kind: TypeFactsKind, construction: TypeFactsConstruction) -> String {
		"\(kind) \(construction)"
	}

	private static func describing(kind: TypeFactsKind, construction: TypeFactsConstruction, edges: [TypeFactsModuleEdges.Edge]) -> [String] {
		[describing(kind: kind, construction: construction)] + edges.map { "\($0.child) at \($0.buildPosition) opens \($0.opens)" }
	}

	/// Whether nothing world-bound is beneath `node`, by a walk of its subtree: for a test's check of the rows the module
	/// takes, apart from the fold of components that decides which nodes are clean (`TypeFactsCleanDeclarations`).
	private static func subtreeIsClean(of node: Int, in graph: OrderedGraph<TypeFactsDeclaration>, isNodeWorldBound: (Int) -> Bool, isEdgeWorldBound: (Int) -> Bool) -> Bool {
		var isVisited = [Bool](repeating: false, count: graph.nodes.count)
		var toVisit = [node]
		isVisited[node] = true
		while let visited = toVisit.popLast() {
			guard !isNodeWorldBound(visited) else { return false }
			for edge in graph.edgeIndices(from: visited) {
				guard !isEdgeWorldBound(edge) else { return false }
				let target = Int(graph.edgeTargets[edge])
				if !isVisited[target] {
					isVisited[target] = true
					toVisit.append(target)
				}
			}
		}
		return true
	}
}
