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

/// The declarations of several mock roots' own walks, numbered so that one graph holds each once: two declarations beneath
/// which every root builds alike have one form, and a declaration that two roots build unlike has a form for each way.
///
/// A form is what a declaration builds: its key, and for each of its edges the form it leads to, whether the edge is a
/// fill an enclosing call builds again (`OrderedGraph.isReentered(_:)`) and whether the child starts after its siblings
/// that hold no place (`TypeFactsGraph.carrierEdges(of:forMockGeneration:edgeIsFill:builtTypes:nodeProperties:childProperties:)`), the two
/// facts of an edge that follow from the root whose tree it is in. The members of a cycle have one form together, which
/// holds where a walk enters the cycle too, since the order its members build their children in follows from that. So a
/// chain of mocks that build one another holds each type once, and a loop its members once for each way into it.
///
/// `TypeFactsWalk.init(joining:recordFacts:)` walks the forms as one graph, whose declarations are numbered by them
/// (`TypeFactsDeclaration.Key.tree`).
struct TypeFactsForms {
	/// Numbers the forms of the declarations each of `roots` builds, each in a walk of its own.
	init(roots: [ConstructionScope], recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		var walks = [TypeFactsWalk]()
		walks.reserveCapacity(roots.count)
		for root in roots {
			walks.append(TypeFactsWalk(root: root, recordFacts: &recordFacts))
		}
		// The snapshot of the module's IDs taken last names what every root's records hold.
		let interner = roots.map(\.interner).max { $0.internedCount < $1.internedCount } ?? .empty
		var ids = TypeFactsWorldIDs(interner: interner, tables: recordFacts.tables)
		recordFacts.tables = .empty
		var keys = TypeFactsInterner<TypeFactsDeclaration.Key>()
		var shapes = TypeFactsInterner<[Int32]>()
		var formsByRoot = [[Int32]]()
		var carrierEdgesByRoot = [[Int: SiblingOrder.Start]]()
		var rootByForm = [Int]()
		for (root, walk) in walks.enumerated() {
			let nodes = walk.graph.nodes
			// A mock keeps the order declared: only a library type’s own tree builds a property first (`settle(_:context:baseFrozenScopeMap:)`).
			let carrierEdges = TypeFactsGraph.carrierEdges(
				of: walk.graph,
				propertiesBuiltFirst: PropertiesBuiltFirst(),
				forMockGeneration: true,
				edgeIsFill: walk.edgeIsFill,
				builtTypes: TypeFactsGraph.builtTypes(of: nodes, ids: &ids),
				nodeProperties: nodes.map { ids.id(ofPropertyOf: $0) ?? -1 },
				childProperties: TypeFactsGraph.childProperties(of: nodes, ids: &ids),
			)
			formsByRoot.append(Self.forms(of: walk.graph, carrierEdges: carrierEdges, keys: &keys, shapes: &shapes))
			carrierEdgesByRoot.append(carrierEdges)
			rootByForm.append(contentsOf: repeatElement(root, count: shapes.values.count - rootByForm.count))
		}
		recordFacts.tables = ids.returningTables()
		self.walks = walks
		self.formsByRoot = formsByRoot
		self.carrierEdgesByRoot = carrierEdgesByRoot
		self.rootByForm = rootByForm
	}

	/// The mocked type of each root, as the joined graph holds it.
	var roots: [TypeFactsDeclaration] {
		zip(walks, formsByRoot).map { $0.graph.nodes[0].inTree($1[0]) }
	}

	/// The declarations the root at `index` builds, as the joined graph holds them, in the order its own walk finds them.
	func declarations(ofRoot index: Int) -> [TypeFactsDeclaration] {
		zip(walks[index].graph.nodes, formsByRoot[index]).map { $0.inTree($1) }
	}

	/// The edges of `declaration`, one of the joined graph's: those of the first root's declaration of its form.
	func edges(of declaration: TypeFactsDeclaration) -> [TypeFactsDeclaration.Edge] {
		let (root, node) = source(of: declaration)
		let graph = walks[root].graph
		return zip(graph.nodes[node].edges, graph.edges(from: node)).map { edge, target in
			TypeFactsDeclaration.Edge(target: edge.target.inTree(formsByRoot[root][Int(target)]), entry: edge.entry, filledHole: edge.filledHole)
		}
	}

	/// By root, when the child each edge of the mocked type leads to starts among its siblings.
	var startsAtRoots: [[SiblingOrder.Start]] {
		zip(walks, carrierEdgesByRoot).map { walk, carrierEdges in walk.graph.edgeIndices(from: 0).map { carrierEdges[$0] ?? .withSiblings } }
	}

	/// The edges of `graph`, the joined one, whose children start after their siblings that hold no place, and when.
	func carrierEdges(in graph: OrderedGraph<TypeFactsDeclaration>) -> [Int: SiblingOrder.Start] {
		var carrierEdges = [Int: SiblingOrder.Start]()
		for (index, declaration) in graph.nodes.enumerated() where declaration.key.leaf == .none {
			let (root, node) = source(of: declaration)
			for (edge, sourceEdge) in zip(graph.edgeIndices(from: index), walks[root].graph.edgeIndices(from: node)) {
				carrierEdges[edge] = carrierEdgesByRoot[root][sourceEdge]
			}
		}
		return carrierEdges
	}

	/// The first root that builds the form of `declaration`, one of the joined graph's, and its node in that root's walk.
	private func source(of declaration: TypeFactsDeclaration) -> (root: Int, node: Int) {
		let root = rootByForm[Int(declaration.key.tree)]
		return (root, walks[root].graph.index(of: declaration.inTree(0)) ?? 0)
	}

	/// The form of each node of `graph`, one root's own walk.
	private static func forms(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		carrierEdges: [Int: SiblingOrder.Start],
		keys: inout TypeFactsInterner<TypeFactsDeclaration.Key>,
		shapes: inout TypeFactsInterner<[Int32]>,
	) -> [Int32] {
		let nodes = graph.nodes
		let keyIDs = nodes.map { keys.id(of: $0.key) }
		let componentByNode = components(of: graph)
		var membersByComponent = [[Int]](repeating: [], count: Int(componentByNode.max() ?? -1) + 1)
		for (node, component) in componentByNode.enumerated() {
			membersByComponent[Int(component)].append(node)
		}
		// The members of each cycle a walk enters it at, in the order this walk does, and then any other an edge from outside
		// leads to.
		var entriesByComponent = [[Int]](repeating: [], count: membersByComponent.count)
		var isEntry = [Bool](repeating: false, count: nodes.count)
		for node in nodes.indices where graph.firstParent(of: node).map({ componentByNode[$0] != componentByNode[node] }) ?? true {
			isEntry[node] = true
			entriesByComponent[Int(componentByNode[node])].append(node)
		}
		for source in nodes.indices {
			for target in graph.targets(from: source) where componentByNode[source] != componentByNode[target] && !isEntry[target] {
				isEntry[target] = true
				entriesByComponent[Int(componentByNode[target])].append(target)
			}
		}
		var formByComponent = [Int32]()
		formByComponent.reserveCapacity(membersByComponent.count)
		var positionByNode = [Int32](repeating: 0, count: nodes.count)
		// Each component after every one it leads to, whose forms its own names.
		for (component, unsortedMembers) in membersByComponent.enumerated() {
			// Whichever member a root's walk meets first, a cycle lists them alike.
			let members = unsortedMembers.sorted { keyIDs[$0] < keyIDs[$1] }
			for (position, member) in members.enumerated() {
				positionByNode[member] = Int32(position)
			}
			var shape = [Int32(members.count)]
			for member in members {
				let edges = graph.edgeIndices(from: member)
				GenerationWork.record(1 + edges.count, by: .numberingFormsOfPublicMocks)
				shape.append(keyIDs[member])
				shape.append(Int32(edges.count))
				for edge in edges {
					let target = Int(graph.edgeTargets[edge])
					let targetComponent = Int(componentByNode[target])
					shape.append(targetComponent == component ? -1 - positionByNode[target] : formByComponent[targetComponent])
					shape.append(keyIDs[target])
					shape.append((graph.isReentered(edge) ? 1 : 0) + 2 * Int32((carrierEdges[edge] ?? .withSiblings).rawValue))
				}
			}
			if members.count > 1 {
				shape.append(contentsOf: entriesByComponent[component].map { positionByNode[$0] })
			}
			formByComponent.append(shapes.id(of: shape))
		}
		return componentByNode.map { formByComponent[Int($0)] }
	}

	/// The component of each node of `graph`, each numbered after every one it leads to: the nodes of a cycle together, a
	/// cycle a re-entered fill closes too, and with them two declarations a cycle takes for one where either leads to the
	/// other (`TypeFactsGraph.cycleIdentitiesAndTwins(count:declaration:)`), since what closes on the one closes on the
	/// other.
	private static func components(of graph: OrderedGraph<TypeFactsDeclaration>) -> [Int32] {
		let nodes = graph.nodes
		var nodesByIdentity = [CycleID: [Int]]()
		for (node, identity) in TypeFactsGraph.cycleIdentitiesAndTwins(count: nodes.count, declaration: { nodes[$0] }).cycleIDs.enumerated() {
			nodesByIdentity[identity, default: []].append(node)
		}
		// In node order, so that no dictionary's order reaches the numbers.
		let groups = nodesByIdentity.values.filter { $0.count > 1 }.sorted { $0[0] < $1[0] }
		guard !groups.isEmpty || graph.holdsReenteredFill else { return graph.componentByNode }
		let componentByNode = ScopeGenerator.stronglyConnectedComponents(of: nodes.indices.map { Set(graph.targets(from: $0)) })
		// Which of the nodes that share an identity each component reaches, itself included.
		var columnByNode = [Int: Int]()
		for node in groups.joined() {
			columnByNode[node] = columnByNode.count
		}
		let wordCount = (columnByNode.count + 63) / 64
		var nodesByComponent = [[Int]](repeating: [], count: (componentByNode.max() ?? -1) + 1)
		for (node, component) in componentByNode.enumerated() {
			nodesByComponent[component].append(node)
		}
		var reached = [UInt64](repeating: 0, count: nodesByComponent.count * wordCount)
		for (component, members) in nodesByComponent.enumerated() {
			for member in members {
				if let column = columnByNode[member] {
					reached[component * wordCount + column / 64] |= 1 << UInt64(column % 64)
				}
				for target in graph.targets(from: member) where componentByNode[target] != component {
					GenerationWork.record(wordCount, by: .numberingFormsOfPublicMocks)
					for word in 0..<wordCount {
						reached[component * wordCount + word] |= reached[componentByNode[target] * wordCount + word]
					}
				}
			}
		}
		func reaches(_ source: Int, _ target: Int) -> Bool {
			columnByNode[target].map { reached[componentByNode[source] * wordCount + $0 / 64] & 1 << UInt64($0 % 64) != 0 } ?? false
		}
		var arrows = nodes.indices.map { Set(graph.targets(from: $0)) }
		for group in groups {
			for source in group {
				for target in group where source != target && reaches(source, target) {
					arrows[target].insert(source)
				}
			}
		}
		return ScopeGenerator.stronglyConnectedComponents(of: arrows).map(Int32.init)
	}

	/// Each root's own walk.
	private let walks: [TypeFactsWalk]
	/// By root, the form of each node of its walk.
	private let formsByRoot: [[Int32]]
	/// By root, the edges of its walk whose children start after their siblings that hold no place, and when.
	private let carrierEdgesByRoot: [[Int: SiblingOrder.Start]]
	/// By form, the first root that builds it.
	private let rootByForm: [Int]
}
