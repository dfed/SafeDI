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

/// What each declaration of a world's graph draws of its own in the DOT graph, and the DOT graph unfolded from it, one
/// line per edge of every path, as the tree of places draws it (`ScopeGenerator.generateDOT()`), byte for byte. The DOT
/// graph stays one line per path, and is unfolded from the declarations only when it is asked for: a path's lines are its
/// declaration's, and a path that repeats a declaration of its route closes a cycle there and draws only what its
/// declaration forwards.
///
/// The columns are read from the declarations alone, of a world, fills included (`init(graph:)`), or of a module's
/// production roots (`init(declarations:)`). It holds a column per node until its owner drops it.
struct TypeFactsDOT {
	/// One edge a declaration draws, in the order it draws them.
	enum Item: Equatable {
		/// An edge to the node of another declaration of the graph, drawn with that declaration's lines beneath it: an
		/// instantiated edge, or a fill's (`isFill`), beneath which a path closes cycles only on the fills above it.
		case declaration(node: String, target: Int, isFill: Bool)
		/// An edge to a node no declaration of the graph stands for (an alias or a hole), which draws nothing beneath it.
		case leaf(node: String)
	}

	/// What a declaration draws where a path builds its children.
	struct Column: Equatable {
		/// The declaration's own node.
		let node: String
		let items: [Item]
		/// The nodes of the properties the declaration forwards, sorted.
		let forwarded: [String]
	}

	/// What a declaration draws where a path closes a cycle on it, which builds no children: its node and what it forwards.
	struct ClosingColumn: Equatable {
		let node: String
		let forwarded: [String]
	}

	/// The drawing of the world `graph` roots, each declaration's children in the order it builds them
	/// (`TypeFactsEdge.buildPosition`, a fact of the declaration's edges, a call's fills among them, never of names). A call
	/// holds one place per case, however many ways of the library's types lead to it, and its fill is drawn once for each
	/// of them (`SeamPlaceWays.wayCounts(from:to:)`).
	init(graph: TypeFactsGraph, placeWays: SeamPlaceWays) {
		self.init(nodes: graph.graph.nodes) { index in
			let edges = graph.graph.edgeIndices(from: index)
			var wayCountByEdge = [Int: Int]()
			if let seamCall = graph.graph.nodes[index].scope.seamCall {
				let fills = graph.fillIndices(ofEdgesIn: edges).map(graph.filledEdge)
				let wayCounts = placeWays.wayCounts(from: graph.graph.nodes[index].scope.instantiable.concreteInstantiable, to: seamCall.holes)
				for fill in fills {
					wayCountByEdge[Int(fill.edge)] = wayCounts[Int(fill.holeIndex)]
				}
			}
			return zip(edges, graph.edgeFacts(from: index))
				.sorted { $0.1.buildPosition < $1.1.buildPosition }
				.flatMap { edge, facts in
					Array(repeating: (declaration: Int(facts.child), isFill: facts.isFill), count: wayCountByEdge[edge] ?? 1)
				}
		}
	}

	/// The drawing of every production root of a module that holds no seam, so no fill.
	init(declarations: TypeFactsModuleDeclarations) {
		self.init(nodes: declarations.graph.nodes) { index in
			declarations.children(of: index).map { (declaration: $0.declaration, isFill: false) }
		}
	}

	/// Reads each declaration's column: a declaration draws an edge to each of its children in the order given, a
	/// child that builds a scope, or a fill, as a declaration and an alias or a
	/// hole as a leaf that draws nothing beneath it, then an edge to each property it forwards, sorted. A fill is drawn as
	/// the property it fills (`dotNode(of:in:)`). A place that closes a cycle on a declaration draws what that declaration
	/// forwards.
	///
	/// Work and memory: one column per declaration and one item per edge of the world, made only where a run draws the
	/// graph, and dropped with the drawing.
	private init(nodes: [TypeFactsDeclaration], children: (_ of: Int) -> [(declaration: Int, isFill: Bool)]) {
		var columns = [Column?](repeating: nil, count: nodes.count)
		var closingColumns = [ClosingColumn?](repeating: nil, count: nodes.count)
		for index in nodes.indices where nodes[index].key.leaf == .none {
			let node = Self.dotNode(of: nodes[index])
			let items = children(index).map { target, isFill in
				let targetNode = Self.dotNode(of: nodes[target])
				return switch nodes[target].key.leaf {
				case .none:
					Item.declaration(node: targetNode, target: target, isFill: isFill)
				case .alias, .hole:
					Item.leaf(node: targetNode)
				}
			}
			// A root is built as no property, and forwards nothing.
			let forwarded = nodes[index].property == nil ? [] : nodes[index].scope.instantiable.dependencies
				.filter { $0.source == .forwarded }
				.map(\.property)
				.sorted()
				.map { "\"\($0.asSource)\"" }
			columns[index] = Column(node: node, items: items, forwarded: forwarded)
			closingColumns[index] = ClosingColumn(node: node, forwarded: forwarded)
		}
		self.nodes = nodes
		self.columns = columns
		self.closingColumns = closingColumns
	}

	/// The DOT node of `declaration`, as its place draws it (`ScopeGenerator.ScopeData.asDOTNode`):
	/// the root's type, a declaration's or a hole's property, and an alias's property with the property it renames.
	private static func dotNode(of declaration: TypeFactsDeclaration) -> String {
		if let alias = declaration.alias {
			"\"\(alias.property.asSource) <- \(alias.fulfillingProperty.asSource)\""
		} else if let property = declaration.property {
			"\"\(property.asSource)\""
		} else {
			declaration.scope.instantiable.concreteInstantiable.asSource
		}
	}

	/// A fill edge on a path: the type of the call whose hole it fills, which any declaration of that type makes, and the
	/// node of the fill.
	private struct FillEdge: Equatable {
		let callScope: ObjectIdentifier
		let target: Int
	}

	private let nodes: [TypeFactsDeclaration]
	/// Each node's column, `nil` for a node no place builds the children of.
	let columns: [Column?]
	/// Each node's column where a place closes a cycle on it, `nil` for a node no place closes a cycle as.
	let closingColumns: [ClosingColumn?]

	/// The DOT lines of the world's tree.
	var unfolded: String {
		unfolded(from: 0)
	}

	/// The DOT lines of the tree of the root at `root`, unfolded from the columns: a path that reaches a declaration whose cycle key a
	/// declaration of its route has closes a cycle there (`TypeFactsGraph.cycleKey(of:at:)`), as a place does. A fill's
	/// tree is built with the stack of the seam or mock it fills, not the caller's path, so the route beneath a fill edge
	/// starts again from the fills above it: a place there closes a cycle on a fill of the same hole, or on what the fill's
	/// own tree builds. A call beneath a fill of a call of its type, whichever declaration makes either, passes on every
	/// fill of the enclosing call rather than filling its holes again, so it draws no fill edges; and a call beneath a fill
	/// whose fill edge leads to a fill of any call above it (a seam that passes the enclosing call's place up, called inside
	/// one of its fills) re-enters that fill by name, as generation does (`SeamSiteWalk.reenteredFills(of:)`), so it draws
	/// no edge for it either. Walked on an explicit stack, one frame per path.
	func unfolded(from root: Int) -> String {
		struct Frame {
			let node: Int
			let route: [Int]
			let fills: [FillEdge]
			let fillsOfCallsAbove: [Int]
		}
		var lines = [String]()
		var frames = [Frame(node: root, route: [root], fills: [], fillsOfCallsAbove: [])]
		while let frame = frames.popLast() {
			let (node, route, fills, fillsOfCallsAbove) = (frame.node, frame.route, frame.fills, frame.fillsOfCallsAbove)
			let routeKeys = route.dropLast().map { TypeFactsGraph.cycleKey(of: nodes[$0], at: $0) }
			if route.count > 1, routeKeys.contains(TypeFactsGraph.cycleKey(of: nodes[node], at: node)) {
				if let closing = closingColumns[node] {
					lines.append(contentsOf: closing.forwarded.map { "    \(closing.node) -- \($0)" })
				}
				continue
			}
			guard let column = columns[node] else { continue }
			var childFrames = [Frame]()
			let fillsOfCall = column.items.compactMap { item -> Int? in
				guard case let .declaration(_, target, true) = item else { return nil }
				return target
			}
			for item in column.items {
				if case let .declaration(_, target, true) = item,
				   fills.contains(where: { $0.callScope == nodes[node].key.record }) || fillsOfCallsAbove.contains(target)
				{
					continue
				}
				lines.append("    \(column.node) -- \(item.node)")
				switch item {
				case let .declaration(_, target, isFill):
					if isFill {
						// The fill's route holds only the fills above it of the same call's holes: a fill of another call's hole
						// of the same property and type closes no cycle on it.
						let callScope = nodes[node].key.record
						let routeOfFills = fills.filter { $0.callScope == callScope }.map(\.target)
						childFrames.append(Frame(node: target, route: routeOfFills + [target], fills: fills + [FillEdge(callScope: callScope, target: target)], fillsOfCallsAbove: fillsOfCallsAbove + fillsOfCall))
					} else {
						childFrames.append(Frame(node: target, route: route + [target], fills: fills, fillsOfCallsAbove: fillsOfCallsAbove))
					}
				case .leaf:
					break
				}
			}
			lines.append(contentsOf: column.forwarded.map { "    \(column.node) -- \($0)" })
			frames.append(contentsOf: childFrames.reversed())
		}
		return lines.joined(separator: "\n")
	}
}

extension TypeFactsDOT.Item {
	var node: String {
		switch self {
		case let .declaration(node, _, _), let .leaf(node):
			node
		}
	}
}
