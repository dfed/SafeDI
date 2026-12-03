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

/// What the walks of a seam's signature read of its tree beside the declarations themselves
/// (`DependencyTreeGenerator.FactsReceiversWalk`, `DependencyTreeGenerator.ParameterReads.init(facts:)`): the facts of
/// the edges, the cycle identities, what each fill binds from its site's struct, and what each node binds. A world of the
/// seam's root answers them from its columns (`TypeFactsGraph`), and so do the folds a signature pass makes without one
/// (`SeamSignatureFolds`).
protocol SeamTreeFoldInputs {
	/// The declarations the seam's root reaches, the root first.
	var graph: OrderedGraph<TypeFactsDeclaration> { get }
	/// Each node's cycle identity (`TypeFactsGraph.cycleIdentitiesAndTwins(count:declaration:)`).
	var cycleIDs: [CycleID] { get }
	/// Whether each node's builder function is `@Sendable` where a cycle closed beneath it from inside a `@Sendable`
	/// function that does not enclose it refers to it (`TypeFactsFillSendability`).
	var buildsInSendableFunction: [Bool] { get }
	/// Whether the edge, by its position among the graph's edges, is a fill a call passes.
	func isFillEdge(_ edge: Int) -> Bool
	/// The function the edge opens (`TypeFactsEdge.opens`).
	func functionOpened(atEdge edge: Int) -> TypeFactsFunctionOpened
	/// What the fill along `edge` binds from its site's struct that hides its reads from the caller
	/// (`TypeFactsReceives.hiddenFromCaller(atEdge:)`), empty for an edge that is no fill.
	func propertiesHiddenFromCaller(atEdge edge: Int) -> [Property]
	/// What the fill along `edge` binds from its site's struct (`TypeFactsReceives.boundFromScopeStruct(atEdge:)`), empty
	/// for an edge that is no fill.
	func propertiesBoundFromScopeStruct(atEdge edge: Int) -> [Property]
	/// The labels the node's own declaration binds (`TypeFactsGraph.worldBindings(of:)`).
	func boundLabels(ofNode node: Int) -> [String]
	/// Whether a hole is beneath the root along the edges that are no fills.
	var holdsHoleBeneathRoot: Bool { get }
	/// The fill edges whose fill builds in a `@Sendable` function (`TypeFactsFill.buildsInSendableFunction`).
	var fillEdgesBuiltInSendableFunction: Set<Int32> { get }
	/// The memo each fill takes of each label some route hands it one of, by the fill's edge (`TypeFactsFill.handedMemoStart`).
	var handedMemoByLabelByFillEdge: [Int: [String: ScopeGenerator.FillDispatcher.HandedMemo]] { get }
}

extension TypeFactsGraph: SeamTreeFoldInputs {
	func isFillEdge(_ edge: Int) -> Bool {
		edgeFacts[edge].isFill
	}

	func functionOpened(atEdge edge: Int) -> TypeFactsFunctionOpened {
		edgeFacts[edge].opens
	}

	func propertiesHiddenFromCaller(atEdge edge: Int) -> [Property] {
		receives.hiddenFromCaller(atEdge: edge).map { propertyTable[Int($0)] }
	}

	func propertiesBoundFromScopeStruct(atEdge edge: Int) -> [Property] {
		receives.boundFromScopeStruct(atEdge: edge).map { propertyTable[Int($0)] }
	}

	func boundLabels(ofNode node: Int) -> [String] {
		worldBindings(of: node).map { labelTexts[Int($0.label)] }
	}

	var holdsHoleBeneathRoot: Bool {
		unionFacts().holesBeneath.contains(0, inRow: 0)
	}

	var fillEdgesBuiltInSendableFunction: Set<Int32> {
		Set(fills.lazy.filter(\.buildsInSendableFunction).map(\.edge))
	}

	var handedMemoByLabelByFillEdge: [Int: [String: ScopeGenerator.FillDispatcher.HandedMemo]] {
		var handedMemoByLabelByFillEdge = [Int: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
		for fill in fills where fill.handedMemoCount > 0 {
			var handedMemoByLabel = [String: ScopeGenerator.FillDispatcher.HandedMemo]()
			for memo in fillHandedMemos[Int(fill.handedMemoStart)..<Int(fill.handedMemoStart + fill.handedMemoCount)] {
				handedMemoByLabel[labelTexts[Int(memo.label)]] = ScopeGenerator.FillDispatcher.HandedMemo(property: propertyTable[Int(memo.property)], deferral: memo.deferral)
			}
			handedMemoByLabelByFillEdge[Int(fill.edge)] = handedMemoByLabel
		}
		return handedMemoByLabelByFillEdge
	}
}

/// What a seam's signature reads of the receives of its tree, folded over the walk of its root (`TypeFactsWalk`) as a
/// world folds them (`TypeFactsGraph.receiveColumns(of:…)`), with no world: each node's receives and declarations are read
/// from its record's facts (`TypeFactsRecordFacts`), made once per record, and each fold keeps a set of properties per
/// node, which a seam's tree, a few declarations, folds in far less than a world's columns cost to make. It answers the
/// walks of the receivers and the parameter reads (`SeamTreeFoldInputs`), and the two receive sets a signature reads at
/// the root. Held while a signature pass reads one seam, and no longer.
struct SeamSignatureFolds: SeamTreeFoldInputs {
	init(walk: TypeFactsWalk, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		let graph = walk.graph
		let nodes = graph.nodes
		let edgeIsFill = walk.edgeIsFill
		self.graph = graph
		self.edgeIsFill = edgeIsFill

		// Each node's own receives and declarations, as `receiveColumns` reads them. A seam's own walk has no frontier
		// (`TypeFactsWalk.init(root:recordFacts:)`).
		var ownRequired = [[Property]]()
		var ownOnlyIfAvailable = [[Property]]()
		var declared = [Set<Property>]()
		ownRequired.reserveCapacity(nodes.count)
		ownOnlyIfAvailable.reserveCapacity(nodes.count)
		declared.reserveCapacity(nodes.count)
		for node in nodes {
			var required = [Property]()
			var onlyIfAvailable = [Property]()
			var declaredByNode = Set<Property>()
			switch node.key.leaf {
			case .alias:
				if let fulfillingProperty = node.aliasFulfillingProperty {
					if node.isOnlyIfAvailableAlias {
						onlyIfAvailable.append(fulfillingProperty)
					} else {
						required.append(fulfillingProperty)
					}
				}
			case .hole:
				break
			case .none:
				let facts = recordFacts.facts(of: node.scope)
				// A world's root is handed its forwarded properties by no scope above it, so they hide nothing its tree receives
				// but the instances of the wrappers among them.
				let isRoot = node.property == nil
				declaredByNode = Set(isRoot ? facts.declaredAtRoot : facts.declaredBeneathRoot)
				let aliasIsDeclared = isRoot ? facts.aliasIsDeclaredAtRoot : facts.aliasIsDeclaredBeneathRoot
				for (dependencyIndex, dependency) in node.scope.instantiable.dependencies.enumerated() {
					switch dependency.source {
					case .instantiated, .forwarded:
						continue
					case let .received(isOnlyIfAvailable):
						if isOnlyIfAvailable {
							onlyIfAvailable.append(dependency.property)
						} else {
							required.append(dependency.property)
						}
					case let .aliased(fulfillingProperty, _, isOnlyIfAvailable):
						guard !aliasIsDeclared[dependencyIndex] else { continue }
						if isOnlyIfAvailable {
							onlyIfAvailable.append(fulfillingProperty)
						} else {
							required.append(fulfillingProperty)
						}
					}
				}
			}
			ownRequired.append(required)
			ownOnlyIfAvailable.append(onlyIfAvailable)
			declared.append(declaredByNode)
		}
		// The forms a property provides and those a receive only if available of it reads are compared where a world
		// compares them (`receiveColumns`): a production world with none of these compares none.
		let comparesForms = ownOnlyIfAvailable.contains { !$0.isEmpty }
			|| nodes.contains { node in
				node.key.leaf == .alias || node.key.isFill || !node.scope.holeArguments.isEmpty || node.scope.seamCall != nil || node.scope.publicMockCall != nil
			}

		// A declaration hides a receive of its property and of the property's optional form, and, from a receive only if
		// available, of each form that receive reads.
		func isHidden(_ property: Property, by declarations: Set<Property>) -> Bool {
			declarations.contains(property) || declarations.contains(property.asUnwrappedProperty)
		}
		func isHiddenFromOnlyIfAvailableReceive(_ property: Property, by declarations: Set<Property>) -> Bool {
			isHidden(property, by: declarations) || (comparesForms && property.formsReadByOnlyIfAvailableReceive.contains(where: declarations.contains))
		}
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}
		let requiredRows = Self.readsFromAbove(
			of: graph,
			own: { ownRequired[$0] },
			isHidden: { property, node in isHidden(property, by: declared[node]) },
			followsEdge: followsEdge,
		)
		let onlyIfAvailableRows = Self.readsFromAbove(
			of: graph,
			own: { ownOnlyIfAvailable[$0] },
			isHidden: { property, node in isHiddenFromOnlyIfAvailableReceive(property, by: declared[node]) },
			followsEdge: followsEdge,
		)

		// What a fill binds from its site's struct, by the fill's edge, and what of that hides its reads from the caller, as
		// a world finds them (`FillsOfCall.structBindings(receivedByFillTarget:)`), kept as the world keeps them: the
		// properties the world names, and the world's own properties whose unwrapped form is one of them.
		var hiddenFromCallerByEdge = [Int: Set<Property>]()
		var boundByEdge = [Int: Set<Property>]()
		var handedMemoByLabelByFillEdge = [Int: [String: ScopeGenerator.FillDispatcher.HandedMemo]]()
		let requiredIncludingFillsRows: [Set<Property>]
		if walk.fillHoles.isEmpty {
			requiredIncludingFillsRows = requiredRows
		} else {
			let interner = nodes.first?.scope.interner
			for fillsOfCall in walk.fillsOfCalls {
				if fillsOfCall.isPublicMockCall {
					for (edge, bindingIDs) in fillsOfCall.publicMockCallBindingIDsByEdge() {
						boundByEdge[Int(edge)] = Set(bindingIDs.bound.compactMap { interner?.property($0) })
						hiddenFromCallerByEdge[Int(edge)] = Set(bindingIDs.hiddenFromCaller.compactMap { interner?.property($0) })
					}
				} else {
					let (bindingsByEdge, memoByLabelByEdge) = fillsOfCall.structBindings(receivedByFillTarget: { edge in
						let target = Int(graph.edgeTargets[Int(edge)])
						return requiredRows[target].union(onlyIfAvailableRows[target])
					})
					for (edge, bindings) in bindingsByEdge where boundByEdge[Int(edge)] == nil {
						boundByEdge[Int(edge)] = bindings.bound
						hiddenFromCallerByEdge[Int(edge)] = bindings.hiddenFromCaller
					}
					for (edge, memoByLabel) in memoByLabelByEdge where !memoByLabel.isEmpty && handedMemoByLabelByFillEdge[Int(edge)] == nil {
						handedMemoByLabelByFillEdge[Int(edge)] = memoByLabel
					}
				}
			}
			requiredIncludingFillsRows = Self.readsFromAbove(
				of: graph,
				own: { ownRequired[$0] },
				isHidden: { property, node in isHidden(property, by: declared[node]) },
				isHiddenAtEdge: { property, edge in hiddenFromCallerByEdge[edge].map { isHidden(property, by: $0) } ?? false },
			)
		}
		let worldProperties = boundByEdge.isEmpty ? [] : Self.propertiesNamed(byNodes: nodes, ownReceives: [ownRequired, ownOnlyIfAvailable], declared: declared, comparesForms: comparesForms)
		/// The world's properties `properties` names, as a world's row of them holds them (`fillStructBindingWorldIDs`).
		func worldRow(of properties: Set<Property>) -> [Property] {
			let named = properties.intersection(worldProperties)
			return worldProperties.filter { isHidden($0, by: named) }.sorted()
		}
		self.hiddenFromCallerByEdge = hiddenFromCallerByEdge.mapValues(worldRow(of:))
		boundFromScopeStructByEdge = boundByEdge.mapValues(worldRow(of:))
		self.handedMemoByLabelByFillEdge = handedMemoByLabelByFillEdge

		requiredReceivedPropertiesOfRoot = requiredIncludingFillsRows.first ?? []
		requiredAliasFulfillingPropertiesOfRoot = Self.requiredAliasFulfillingRows(
			of: graph,
			declared: declared,
			requiredRows: requiredRows,
			comparesForms: comparesForms,
			followsEdge: followsEdge,
		).first ?? []

		// The facts of the edges and nodes the walks read beside the receives.
		cycleIDs = TypeFactsGraph.cycleIdentitiesAndTwins(count: nodes.count) { nodes[$0] }.cycleIDs
		var fillIsSendableByEdge = [Int32: Bool]()
		for (edge, hole) in walk.fillHoles {
			fillIsSendableByEdge[edge] = hole.isSendable
		}
		functionOpenedByEdge = (0..<graph.edgeCount).map { edge in
			// A fill opens what its fulfiller's wrapper opens, or, where the place is built in another `@Sendable` function,
			// that function, as a world's edge does (`TypeFactsGraph.edgeColumns`).
			let targetOpens = TypeFactsGraph.opens(nodes[Int(graph.edgeTargets[edge])])
			guard let isSendable = fillIsSendableByEdge[Int32(edge)] else { return targetOpens }
			return isSendable && targetOpens != .sendableInstantiatorBuilder && targetOpens != .sendableLazyWrapper ? .otherSendableFunction : targetOpens
		}
		let sendability = TypeFactsFillSendability.buildsInSendableFunction(
			in: graph,
			edgeIsFill: edgeIsFill,
			opensSendableFunction: nodes.map { node in
				switch TypeFactsGraph.opens(node) {
				case .sendableInstantiatorBuilder, .sendableLazyWrapper:
					true
				case .none, .instantiatorBuilder, .otherSendableFunction:
					false
				}
			},
			calls: walk.sendabilityCalls,
			keyCount: walk.fillKeys.values.count,
		)
		fillSendability = sendability
		buildsInSendableFunction = sendability.nodeBuildsInSendableFunction
		fillEdgesBuiltInSendableFunction = Set(walk.fillHoles.lazy.map(\.edge).filter { sendability.fillBuildsInSendableFunction[Int($0)] })
		boundLabelsByNode = nodes.indices.map { index in
			Self.boundLabels(of: index, in: graph, followsEdge: followsEdge)
		}
		var holdsHoleBeneathRoot = false
		var visited = Set([0])
		var nodesToVisit = nodes.isEmpty ? [] : [0]
		while !holdsHoleBeneathRoot, let node = nodesToVisit.popLast() {
			for edge in graph.edgeIndices(from: node) where followsEdge(edge) {
				let target = Int(graph.edgeTargets[edge])
				if nodes[target].key.leaf == .hole {
					holdsHoleBeneathRoot = true
				} else if visited.insert(target).inserted {
					nodesToVisit.append(target)
				}
			}
		}
		self.holdsHoleBeneathRoot = holdsHoleBeneathRoot
	}

	let graph: OrderedGraph<TypeFactsDeclaration>
	/// Whether each fill and node of the walk builds in a `@Sendable` function, which a world built from the same walk reads
	/// rather than folding it again (`TypeFactsGraph.init(walk:…fillSendability:)`).
	let fillSendability: TypeFactsFillSendability.Columns
	let cycleIDs: [CycleID]
	let buildsInSendableFunction: [Bool]
	let holdsHoleBeneathRoot: Bool
	let fillEdgesBuiltInSendableFunction: Set<Int32>
	let handedMemoByLabelByFillEdge: [Int: [String: ScopeGenerator.FillDispatcher.HandedMemo]]
	/// The properties the tree requires of the seam's caller, the receives inside the fills of its seam calls among them.
	let requiredReceivedPropertiesOfRoot: Set<Property>
	/// The properties the tree requires through `onlyIfAvailable` aliases.
	let requiredAliasFulfillingPropertiesOfRoot: Set<Property>

	func isFillEdge(_ edge: Int) -> Bool {
		edgeIsFill[edge]
	}

	func functionOpened(atEdge edge: Int) -> TypeFactsFunctionOpened {
		functionOpenedByEdge[edge]
	}

	func propertiesHiddenFromCaller(atEdge edge: Int) -> [Property] {
		hiddenFromCallerByEdge[edge] ?? []
	}

	func propertiesBoundFromScopeStruct(atEdge edge: Int) -> [Property] {
		boundFromScopeStructByEdge[edge] ?? []
	}

	func boundLabels(ofNode node: Int) -> [String] {
		boundLabelsByNode[node]
	}

	private let edgeIsFill: [Bool]
	private let functionOpenedByEdge: [TypeFactsFunctionOpened]
	private let hiddenFromCallerByEdge: [Int: [Property]]
	private let boundFromScopeStructByEdge: [Int: [Property]]
	private let boundLabelsByNode: [[String]]

	/// What each node's subtree reads from above it, as `ReadsFromAbove` folds it, over sets: a node's own reads, and what
	/// each edge it follows leads to that neither the node nor the edge hides. The graph numbers its components so that
	/// every component an edge leaves a component for is finished first; a component on a cycle is folded until no member
	/// gains a read.
	private static func readsFromAbove(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		own: (_ node: Int) -> [Property],
		isHidden: (_ property: Property, _ node: Int) -> Bool,
		followsEdge: (_ edge: Int) -> Bool = { _ in true },
		isHiddenAtEdge: ((_ property: Property, _ edge: Int) -> Bool)? = nil,
	) -> [Set<Property>] {
		let nodeCount = graph.nodes.count
		var rows = [Set<Property>](repeating: [], count: nodeCount)
		var membersByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in 0..<nodeCount {
			membersByComponent[Int(graph.componentByNode[node])].append(node)
		}
		/// Adds to `row` what the edges `node` follows lead to, and returns whether that added a read.
		func addReadsBeneath(_ node: Int, to row: inout Set<Property>) -> Bool {
			var added = false
			for edge in graph.edgeIndices(from: node) where followsEdge(edge) {
				for property in rows[Int(graph.edgeTargets[edge])] where !row.contains(property) && !isHidden(property, node) && isHiddenAtEdge?(property, edge) != true {
					row.insert(property)
					added = true
				}
			}
			return added
		}
		for members in membersByComponent {
			for node in members {
				rows[node] = Set(own(node))
			}
			if members.count == 1, let node = members.first, !graph.isOnCycle(node) {
				var row = rows[node]
				_ = addReadsBeneath(node, to: &row)
				rows[node] = row
			} else {
				var changed = true
				while changed {
					changed = false
					for node in members {
						var row = rows[node]
						if addReadsBeneath(node, to: &row) {
							rows[node] = row
							changed = true
						}
					}
				}
			}
		}
		return rows
	}

	/// What each node's subtree requires through an alias received only if available that a scope in it declares, as
	/// `receiveColumns` finds it: a seam call's own, and the alias's fulfilling property where a child's tree requires the
	/// alias, or requires through an alias a property of the alias's label that the alias provides a form of, carried up
	/// until a scope declares its label. The rows are found again until no alias joins them.
	private static func requiredAliasFulfillingRows(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		declared: [Set<Property>],
		requiredRows: [Set<Property>],
		comparesForms: Bool,
		followsEdge: (_ edge: Int) -> Bool,
	) -> [Set<Property>] {
		let nodes = graph.nodes
		var ownRequiredThroughAlias = nodes.map { node -> [Property] in
			guard node.key.leaf == .none, let seamCall = node.scope.seamCall else { return [] }
			return Array(seamCall.requiredThroughAliasProperties)
		}
		let declaredLabels = declared.map { Set($0.map(\.label)) }
		func rows() -> [Set<Property>] {
			readsFromAbove(
				of: graph,
				// A requirement stops at the nearest declaration of its label, the scope's own included.
				own: { node in ownRequiredThroughAlias[node].filter { !declaredLabels[node].contains($0.label) } },
				isHidden: { property, node in declaredLabels[node].contains(property.label) },
				followsEdge: followsEdge,
			)
		}
		// By edge: one alias leaf is shared by every declaration of its scope, each of which requires it on its own.
		var aliasEdgesRequired = Set<Int>()
		var requiredAliasFulfilling = rows()
		var aliasJoined = true
		while aliasJoined {
			aliasJoined = false
			for (index, node) in nodes.enumerated() where node.key.leaf == .none {
				let childEdges = graph.edgeIndices(from: index).filter(followsEdge)
				let children = childEdges.map { Int(graph.edgeTargets[$0]) }
				for (aliasEdge, alias) in zip(childEdges, children) where !aliasEdgesRequired.contains(aliasEdge) {
					let aliasNode = nodes[alias]
					guard aliasNode.key.leaf == .alias, aliasNode.isOnlyIfAvailableAlias, let fulfillingProperty = aliasNode.aliasFulfillingProperty, let aliasProperty = aliasNode.property else { continue }
					let formsProvided = comparesForms ? CycleParameter.forms(providedBy: aliasProperty) : []
					let isRequired = children.contains { child in
						requiredRows[child].contains(aliasProperty)
							|| requiredAliasFulfilling[child].contains { property in
								property.label == aliasProperty.label && property.formsReadByOnlyIfAvailableReceive.contains(where: formsProvided.contains)
							}
					}
					if isRequired {
						aliasEdgesRequired.insert(aliasEdge)
						ownRequiredThroughAlias[index].append(fulfillingProperty)
						aliasJoined = true
					}
				}
			}
			if aliasJoined {
				requiredAliasFulfilling = rows()
			}
		}
		return requiredAliasFulfilling
	}

	/// The properties a world of these nodes gives IDs to before it reads what its fills bind (`TypeFactsWorldIDs`): each
	/// node's property and its instance, each receive and declaration, each alias's fulfilling property, and each seam
	/// call's requirements through aliases, closed under the facts the world reads of each (its unwrapped form, its
	/// instance and, where it compares forms, the forms it reads and provides). A fill's binding of a property no node
	/// names hides nothing in a world, so it hides nothing here.
	private static func propertiesNamed(byNodes nodes: [TypeFactsDeclaration], ownReceives: [[[Property]]], declared: [Set<Property>], comparesForms: Bool) -> [Property] {
		var named = Set<Property>()
		var pending = [Property]()
		func name(_ property: Property) {
			if named.insert(property).inserted {
				pending.append(property)
			}
		}
		for node in nodes {
			if let property = node.property {
				name(property)
			}
			if let fulfillingProperty = node.aliasFulfillingProperty {
				name(fulfillingProperty)
			}
			if node.key.leaf == .none, let seamCall = node.scope.seamCall {
				seamCall.requiredThroughAliasProperties.forEach(name)
			}
		}
		for rows in ownReceives {
			rows.joined().forEach(name)
		}
		declared.joined().forEach(name)
		while let property = pending.popLast() {
			name(property.asUnwrappedProperty)
			if let instance = property.asLazilyInstantiatedInstanceProperty {
				name(instance)
			}
			if comparesForms {
				property.formsReadByOnlyIfAvailableReceive.forEach(name)
				CycleParameter.forms(providedBy: property).forEach(name)
			}
		}
		return named.sorted()
	}

	/// The labels `node`'s own declaration binds, as a world's bindings of it hold them (`TypeFactsGraph.worldBindings`):
	/// its forwarded properties, the dependencies it does not build, and each child it builds, along every edge that is
	/// no fill.
	private static func boundLabels(of node: Int, in graph: OrderedGraph<TypeFactsDeclaration>, followsEdge: (_ edge: Int) -> Bool) -> [String] {
		let declaration = graph.nodes[node]
		guard declaration.key.leaf == .none else { return [] }
		var labels = [String]()
		for dependency in declaration.scope.instantiable.dependencies where dependency.source == .forwarded {
			labels.append(dependency.property.label)
		}
		for dependency in declaration.scope.instantiatedDependenciesNotGenerated {
			labels.append(dependency.property.label)
		}
		for edge in graph.edgeIndices(from: node) where followsEdge(edge) {
			if let property = graph.nodes[Int(graph.edgeTargets[edge])].property {
				labels.append(property.label)
			}
		}
		return labels
	}
}
