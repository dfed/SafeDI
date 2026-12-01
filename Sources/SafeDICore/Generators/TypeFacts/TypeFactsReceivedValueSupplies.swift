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

/// The value each receive in a root's tree is handed, and the types the tree constructs, read from the root's per-type
/// graph (`TypeFactsGraph`) rather than from a walk of its generator tree, which entered every path to a type.
///
/// A node stands for every place of its declaration, and an edge for every build of its target there, a call of the
/// function a cycle closes on included. So the declarations a receive of a label can read at a node are, over each edge
/// into it, the edge itself where its source binds the label, or else what its source can read: a union over the
/// graph's paths, solved as a fixed point per label over the components, which are numbered so that every component a
/// node reaches comes before it (`OrderedGraph.componentByNode`). The value an edge hands is then judged by its source's
/// bindings in order (`TypeFactsGraph.worldBindings(of:)`): the first binding of the label that provides the form the
/// receive reads, available where it is bound before the edge's child (`TypeFactsEdge.bindingsBefore`) or the two are
/// members of one loop of builders, whose function binds it again (`TypeFactsEdge.loop`).
///
/// In trees built around received dependencies nothing provides (`unfulfilledReceives`), a receive of a label one of
/// them receives reads what its path leaves in scope, which a set of edges cannot say: those labels' receives are read
/// by the walk of states (`unfulfilledReceiveSupplies`), and the fold reads every other label.
///
/// Production trees only, and no fill: a fill's tree reads the fields of the case it fills, which the walk does not
/// enter either. It holds the supplies and the types, for as long as its owner keeps it; the graph dies with `init`.
struct TypeFactsReceivedValueSupplies: Sendable {
	init(root: ConstructionScope, unfulfilledReceives: ScopeGenerator.UnfulfilledReceives? = nil) {
		let facts = TypeFactsGraph(root: root, forMockGeneration: false)
		let graph = facts.graph
		let nodes = graph.nodes
		let edgeFacts = facts.edgeFacts

		// The nodes the tree builds outside every fill, each edge's source, and each node's edges in from those nodes.
		var isBuiltOutsideFills = [Bool](repeating: false, count: nodes.count)
		isBuiltOutsideFills[0] = true
		var nodesToReach = [0]
		while let index = nodesToReach.popLast() {
			for edge in graph.edgeIndices(from: index) where !edgeFacts[edge].isFill && !isBuiltOutsideFills[Int(graph.edgeTargets[edge])] {
				isBuiltOutsideFills[Int(graph.edgeTargets[edge])] = true
				nodesToReach.append(Int(graph.edgeTargets[edge]))
			}
		}
		var sourceByEdge = [Int32](repeating: 0, count: graph.edgeCount)
		var edgesInto = [[Int32]](repeating: [], count: nodes.count)
		for index in nodes.indices {
			for edge in graph.edgeIndices(from: index) {
				sourceByEdge[edge] = Int32(index)
			}
			for edge in graph.edgeIndices(from: index) where isBuiltOutsideFills[index] && !edgeFacts[edge].isFill {
				edgesInto[Int(graph.edgeTargets[edge])].append(Int32(edge))
			}
		}

		// Each node's first binding, numbered here, and each binding's edge, -1 for a forwarded property, which no edge
		// builds.
		var bindingOffsets: [Int32] = [0]
		bindingOffsets.reserveCapacity(nodes.count + 1)
		for index in nodes.indices {
			bindingOffsets.append(bindingOffsets[index] + Int32(facts.worldBindings(of: index).count))
		}
		var edgeByBinding = [Int32](repeating: -1, count: Int(bindingOffsets[nodes.count]))
		for index in nodes.indices {
			let offset = Int(bindingOffsets[index])
			for edge in graph.edgeIndices(from: index) where !edgeFacts[edge].isFill {
				edgeByBinding[offset + Int(edgeFacts[edge].bindingsBefore)] = Int32(edge)
			}
		}
		let bindings = Bindings(facts: facts, sourceByEdge: sourceByEdge, bindingOffsets: bindingOffsets, edgeByBinding: edgeByBinding)

		// The label IDs the graph names, and one no binding names for any other label.
		var labelIDByText = [String: Int32]()
		for id in facts.labelIDs {
			labelIDByText[facts.labelTexts[Int(id)]] = id
		}
		func labelID(of text: String) -> Int32 {
			labelIDByText[text] ?? -1
		}

		// The label each node is built as, and whether each edge closes a cycle wherever it is built: its target dominates
		// its source, so every path to the edge holds a build of the target already.
		let labelByNode = nodes.map { node in node.property.map { labelID(of: $0.label) } ?? -1 }
		let dominators = TypeFactsGraph.immediateDominators(of: graph, followsEdge: { !edgeFacts[$0].isFill })
		func dominates(_ dominator: Int, _ node: Int) -> Bool {
			var current = node
			while current != dominator {
				let next = dominators[current]
				guard next >= 0, next != current else { return false }
				current = next
			}
			return true
		}
		func alwaysClosesCycle(_ edge: Int32) -> Bool {
			let target = Int(graph.edgeTargets[Int(edge)])
			let source = Int(sourceByEdge[Int(edge)])
			return graph.componentByNode[target] == graph.componentByNode[source] && dominates(target, source)
		}

		// The nodes of each component, the root's last.
		var nodesByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for index in nodes.indices {
			nodesByComponent[Int(graph.componentByNode[index])].append(index)
		}

		var work = 0
		var contextsByLabel = [Int32: [Set<Int32>]]()
		/// The edges whose source's binding of `label` a receive of it reads at each node, `noDeclaration` where it reads
		/// none: the edge into the node where its source binds the label, else what the source reads.
		func contexts(ofLabel label: Int32) -> [Set<Int32>] {
			if let contexts = contextsByLabel[label] {
				return contexts
			}
			func binds(_ node: Int) -> Bool {
				facts.worldBindings(of: node).contains { $0.label == label }
			}
			let bindsLabel = nodes.indices.map(binds)
			var contexts = [Set<Int32>](repeating: [], count: nodes.count)
			contexts[0] = [Self.noDeclaration]
			// A node no edge has handed anything yet takes its source's set itself, which the two then share until either
			// changes, so a chain beneath the declarations of a label copies none of them. A change of a shared set copies it,
			// which counts as the elements it moves.
			var sharesSourcesSet = [Bool](repeating: false, count: nodes.count)
			for component in nodesByComponent.reversed() {
				// A component of one node that no edge of its own enters takes one pass; any other, passes until none changes.
				let isCycle = component.count > 1 || edgesInto[component[0]].contains { sourceByEdge[Int($0)] == Int32(component[0]) }
				var changed = true
				while changed {
					changed = false
					for node in component {
						for edge in edgesInto[node] {
							work += 1
							let source = Int(sourceByEdge[Int(edge)])
							let before = contexts[node].count
							if bindsLabel[source] {
								// A call of the function a cycle closes on passes no value of the label the function builds: inside
								// it, the label reads what it reads where the function is declared, which an edge before this one
								// hands (`CycleParameter`).
								if labelByNode[node] != label || !alwaysClosesCycle(edge), !contexts[node].contains(edge) {
									if sharesSourcesSet[node] {
										work += contexts[node].count
										sharesSourcesSet[node] = false
									}
									contexts[node].insert(edge)
								}
							} else if contexts[node].isEmpty {
								contexts[node] = contexts[source]
								sharesSourcesSet[node] = true
							} else {
								work += contexts[source].count
								if !contexts[source].isSubset(of: contexts[node]) {
									if sharesSourcesSet[node] {
										work += contexts[node].count
										sharesSourcesSet[node] = false
									}
									contexts[node].formUnion(contexts[source])
								}
							}
							if isCycle, contexts[node].count != before {
								changed = true
							}
						}
					}
				}
			}
			contextsByLabel[label] = contexts
			return contexts
		}

		/// The value the declaration `edge`'s source binds as `label` hands a receive of `receivedProperty`.
		func value(handedBy edge: Int32, label: Int32, receiving receivedProperty: Property) -> ReceivedValueSupply.Value {
			work += 1
			guard edge != Self.noDeclaration, let binding = bindings.first(ofLabel: label, boundBy: edge, where: { $0.provides(receivedProperty.asUnwrappedProperty) }) else {
				return .passedNil(.noProvidingDeclaration)
			}
			return bindings.value(of: binding, handedBy: edge)
		}

		var supplies = [ReceivedValueSupply]()
		var seenSupplies = Set<ReceivedValueSupply>()
		func record(_ supply: ReceivedValueSupply) {
			if seenSupplies.insert(supply).inserted {
				supplies.append(supply)
			}
		}
		/// Records what each declaration among `edges` hands `receivingType`'s receive of `receivedProperty` under `label`.
		func recordSupplies(handedBy edges: Set<Int32>, label: Int32, receivingType: TypeDescription, receivedProperty: Property, labelText: String) {
			for edge in edges.sorted() {
				record(ReceivedValueSupply(receivingType: receivingType, label: labelText, value: value(handedBy: edge, label: label, receiving: receivedProperty)))
			}
		}
		let unfulfilledLabels = unfulfilledReceives?.labels ?? []
		for (index, node) in nodes.enumerated() where isBuiltOutsideFills[index] {
			let receivingType = facts.typeTable[Int(facts.builtTypes[index])]
			if let alias = node.alias {
				// The alias is bound in its declaring scope, where its fulfilling property is read: the scope's own binding
				// of that label, then what the scope reads. One that keeps its label is not in scope where it is read.
				let label = labelID(of: alias.fulfillingProperty.label)
				for edge in edgesInto[index] where !unfulfilledLabels.contains(alias.fulfillingProperty.label) {
					let source = Int(sourceByEdge[Int(edge)])
					let declaringType = facts.typeTable[Int(facts.builtTypes[source])]
					let edges: Set<Int32> = if alias.fulfillingProperty.label != alias.property.label, facts.worldBindings(of: source).contains(where: { $0.label == label }) {
						[edge]
					} else {
						contexts(ofLabel: label)[source]
					}
					recordSupplies(handedBy: edges, label: label, receivingType: declaringType, receivedProperty: alias.fulfillingProperty, labelText: alias.property.label)
				}
			} else if node.key.leaf == .none {
				for dependency in node.scope.instantiable.dependencies where dependency.source.isReceived && !unfulfilledLabels.contains(dependency.property.label) {
					let label = labelID(of: dependency.property.label)
					recordSupplies(handedBy: contexts(ofLabel: label)[index], label: label, receivingType: receivingType, receivedProperty: dependency.property, labelText: dependency.property.label)
				}
			}
		}

		// The types the tree constructs, as a walk of it meets them: depth first, each scope's children as it builds them.
		var constructedTypes = [TypeDescription]()
		var seenTypes = Set<Int32>()
		var visited = [Bool](repeating: false, count: nodes.count)
		var nodesToVisit = [0]
		while let index = nodesToVisit.popLast() {
			guard !visited[index] else { continue }
			visited[index] = true
			guard nodes[index].key.leaf == .none else { continue }
			if seenTypes.insert(facts.builtTypes[index]).inserted {
				constructedTypes.append(facts.typeTable[Int(facts.builtTypes[index])])
			}
			let childEdges = graph.edgeIndices(from: index).filter { !edgeFacts[$0].isFill }.sorted { edgeFacts[$0].buildPosition < edgeFacts[$1].buildPosition }
			nodesToVisit.append(contentsOf: childEdges.reversed().map { Int(graph.edgeTargets[$0]) })
		}

		var isJudged = true
		if let unfulfilledReceives, !unfulfilledLabels.isEmpty {
			let unfulfilled = Self.unfulfilledReceiveSupplies(of: unfulfilledReceives, in: facts, bindings: bindings, work: &work)
			unfulfilled.supplies.forEach(record)
			isJudged = unfulfilled.isJudged
		}

		self.supplies = supplies
		self.constructedTypes = constructedTypes
		self.isJudged = isJudged
		GenerationWork.record(work, by: .findingReceivedValueSupplies)
	}

	/// The value each receive is handed in each place the tree builds its type, each listed once.
	let supplies: [ReceivedValueSupply]
	/// The concrete type of each declaration the tree constructs, each listed once.
	let constructedTypes: [TypeDescription]
	/// Whether every receive is judged: in a tree built around received dependencies nothing provides, none is where one
	/// of them, or the absent declaration beneath one, meets a parameter of a builder function a lazy cycle closes on
	/// (`unfulfilledReceiveSupplies`).
	let isJudged: Bool

	/// The element of a node's contexts that stands for no declaration of the label above it.
	private static let noDeclaration: Int32 = -1

	/// Whether the trees a call builds read their roots' supplies where each is built, set by
	/// `DependencyTreeGenerator.receivedValueSupplies()` around the trees it reads.
	@TaskLocal static var readsWhereTreesAreBuilt = false

	/// The received dependencies the trees a call builds are built around although nothing provides them, set by
	/// `DependencyTreeGenerator.receivedValueSupplies()` around the trees it reads; `nil` for trees built around none.
	@TaskLocal static var unfulfilledReceives: ScopeGenerator.UnfulfilledReceives?

	/// The supplies of the tree `root` roots, read where the tree is built, so that the table its scope is frozen into is
	/// freed with the build rather than kept for every root at once; `nil` where nothing reads them, and where a tree built
	/// around received dependencies nothing provides is not judged (`isJudged`), which only the first reader builds. Two
	/// readers do:
	/// `DependencyTreeGenerator.receivedValueSupplies()` (`readsWhereTreesAreBuilt`), and the tests' comparison with the
	/// walk (`TypeFactsReceivedValueSuppliesObservation.comparesWalk`), which `GenerationWork` does not count.
	static func whereRead(root: ConstructionScope) -> ReceivedValueSupplies? {
		guard readsWhereTreesAreBuilt || TypeFactsReceivedValueSuppliesObservation.comparesWalk != nil else { return nil }
		let tree = GenerationWork.$observer.withValue(readsWhereTreesAreBuilt ? GenerationWork.observer : nil) {
			TypeFactsReceivedValueSupplies(root: root, unfulfilledReceives: unfulfilledReceives)
		}
		guard tree.isJudged else { return nil }
		return ReceivedValueSupplies(supplies: tree.supplies, constructedTypes: tree.constructedTypes)
	}
}

extension TypeFactsReceivedValueSupplies {
	/// The bindings a graph's declarations make, read by edge: the fold's and the walk of states'
	/// (`unfulfilledReceiveSupplies`).
	struct Bindings {
		/// One binding of a label a declaration makes: its position among the declaration's bindings, the property it binds,
		/// the by-value property with which receivers read its instance, and the edge that builds it, -1 for a forwarded
		/// property, which no edge builds.
		struct Binding {
			let index: Int
			let property: Property
			let instanceProperty: Property?
			let edge: Int32

			/// Whether a receive of `unwrappedProperty`, or of its optional form, reads this binding.
			func provides(_ unwrappedProperty: Property) -> Bool {
				property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
			}

			/// Whether the binding declares `property` itself, or its instance.
			func declares(_ property: Property) -> Bool {
				self.property == property || instanceProperty == property
			}
		}

		let facts: TypeFactsGraph
		let sourceByEdge: [Int32]
		/// Each node's first binding in `edgeByBinding`, and one past the last.
		let bindingOffsets: [Int32]
		let edgeByBinding: [Int32]

		/// The first binding of `label` that `edge`'s source makes and `isRead` accepts, in the order the source binds them.
		func first(ofLabel label: Int32, boundBy edge: Int32, where isRead: (Binding) -> Bool) -> Binding? {
			let source = Int(sourceByEdge[Int(edge)])
			let offset = Int(bindingOffsets[source])
			for (index, worldBinding) in facts.worldBindings(of: source).enumerated() where worldBinding.label == label {
				let property = facts.propertyTable[Int(worldBinding.property)]
				let bindingEdge = edgeByBinding[offset + index]
				let instanceProperty = if bindingEdge >= 0, facts.graph.nodes[Int(facts.graph.edgeTargets[Int(bindingEdge)])].key.leaf != .alias {
					property.asLazilyInstantiatedInstanceProperty
				} else {
					property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
				}
				let binding = Binding(index: index, property: property, instanceProperty: instanceProperty, edge: bindingEdge)
				if isRead(binding) {
					return binding
				}
			}
			return nil
		}

		/// The properties of every binding of `label` that `source` makes, with their instances.
		func boundProperties(ofLabel label: Int32, madeBy source: Int) -> [Property] {
			let offset = Int(bindingOffsets[source])
			var properties = [Property]()
			for (index, worldBinding) in facts.worldBindings(of: source).enumerated() where worldBinding.label == label {
				let property = facts.propertyTable[Int(worldBinding.property)]
				properties.append(property)
				let bindingEdge = edgeByBinding[offset + index]
				if let instanceProperty = bindingEdge >= 0 && facts.graph.nodes[Int(facts.graph.edgeTargets[Int(bindingEdge)])].key.leaf != .alias ? property.asLazilyInstantiatedInstanceProperty : property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding {
					properties.append(instanceProperty)
				}
			}
			return properties
		}

		/// The value `binding`, one `edge`'s source makes, hands a receive beneath the edge: its declaration's where it is
		/// bound before the edge's child or the two are members of one loop of builders, whose function binds it again, and
		/// otherwise `nil`, since it is not built yet.
		func value(of binding: Binding, handedBy edge: Int32) -> ReceivedValueSupply.Value {
			let edgeFact = facts.edgeFacts[Int(edge)]
			let isRebound = edgeFact.loop >= 0 && binding.edge >= 0 && facts.edgeFacts[Int(binding.edge)].loop == edgeFact.loop
			guard binding.index < Int(edgeFact.bindingsBefore) || isRebound else {
				return .passedNil(.providerNotYetBuilt)
			}
			let source = Int(sourceByEdge[Int(edge)])
			return .declaration(ReceivedValueSupply.Supplier(declaringType: facts.typeTable[Int(facts.builtTypes[source])], label: binding.property.label))
		}
	}
}

/// The supplies of each root the fold finds beside those the walk of its generator tree finds
/// (`ScopeGenerator.receivedValueSupplies(ofTreeRootedAt:)`), handed to `comparesWalk`, which the tests set, never the
/// tool: the two must be equal, as sets, on every test and fuzzer graph, and judge the same trees. The fold and the walk
/// run only where it is set, uncounted by `GenerationWork`, while `generate` plans each root's code, and the walk runs
/// beside the fold of each tree `query` builds around received dependencies nothing provides.
public enum TypeFactsReceivedValueSuppliesObservation {
	@TaskLocal public static var comparesWalk: TaskLocalFunction<@Sendable (TypeFactsReceivedValueSuppliesComparison) -> Void>?
}

/// One root's supplies and constructed types, from the fold and from the walk.
public struct TypeFactsReceivedValueSuppliesComparison: Sendable {
	/// The root's type.
	public let root: String
	/// What the fold finds, or `nil` where it judges none of the tree (`TypeFactsReceivedValueSupplies.isJudged`).
	public let folded: ReceivedValueSupplies?
	/// What the walk of the root's generator tree finds, or `nil` where it judges none of the tree.
	public let walked: ReceivedValueSupplies?
}
