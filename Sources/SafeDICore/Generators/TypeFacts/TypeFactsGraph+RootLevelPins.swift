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
	/// A receive only if available a node of the world declares itself, by the ID of its property. A struct, never a
	/// tuple, in every array `rootLevelReceives` takes: under Swift 6.2.1 on Linux, a debug build of a merge that held
	/// these arrays as arrays of labeled tuples crashed destroying a `TypeFactsReport` ("Bad pointer dereference"), which
	/// the same merge under Swift 6.2 did not.
	struct OwnOnlyIfAvailableReceive: Sendable {
		let property: Int32
		let dependency: Dependency
	}

	/// `pins` of only the labels the mock of the root binds in several forms: a label bound in one form hands every
	/// receive of it that one declaration, so nothing is passed `nil` for it, as promotion decides
	/// (`DependencyTreeGenerator.receivesPassedNil(inMockTreeOf:rows:)`). What binds a label is a receive that reaches the
	/// root or a child it builds, before a pin takes it away, and what the root declares itself. A receive a type beneath
	/// declares anew, as a rename that keeps its label does, reaches no root.
	///
	/// Its work is one pass over the rows of the root and of its children.
	static func pinningLabelsBoundInSeveralForms(
		_ pins: TypeFactsMockRootPins,
		of graph: OrderedGraph<TypeFactsDeclaration>,
		receives: TypeFactsReceives,
		onlyIfAvailable: BitRows,
		properties: [Property],
	) -> TypeFactsMockRootPins {
		guard pins.pinsAnyReceive else { return pins }
		var formsByLabel = [String: Set<Property>]()
		func bind(_ property: Property) {
			if pins.isPinnable(property.label) {
				formsByLabel[property.label, default: []].insert(property.asUnwrappedProperty)
			}
		}
		for node in [0] + graph.edges(from: 0).map(Int.init) {
			for row in [receives.required, onlyIfAvailable] {
				for property in row.columns(inRow: node) {
					bind(properties[Int(property)])
				}
			}
			if let property = graph.nodes[node].property {
				bind(property)
			}
		}
		for dependency in graph.nodes[0].scope.instantiable.dependencies where !dependency.source.isReceived {
			bind(dependency.property)
		}
		return pins.pinning(labels: Set(formsByLabel.lazy.filter { $0.value.count > 1 }.map(\.key)))
	}

	/// What the root of a mock root's world and each of its children receive from above, with the mock root's pins
	/// applied (`TypeFactsMockRootPins`): a receive only if available the mock passes `nil` because a required receive
	/// pins its label's declaration receives nothing, as `ScopeGenerator` counts it (`receivesPassedNil`), so it orders no
	/// sibling and the root neither binds nor offers it. `nil` where the world pins nothing, so the world's own rows
	/// answer. Only the rows of the root and of the children it builds are filled; the sibling order of the root's level
	/// and the root's inputs (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:at:declaring:)`) read them.
	///
	/// A pin is a fact of a place, never of a node (`TypeFactsMockRootPins.receivesPassedNil(alongPath:)`), but what
	/// reaches the root's level is not: a receive only if available reaches it only along a path on which no type declares
	/// its label in a form it reads, and a declaration of another form between is the hidden-label error, so wherever it
	/// reaches the root the mock root's declaration of its label is the nearest, and it is pinned exactly where its type
	/// is pinned wherever built or a required receive of a type above it pins it. So each receive of a label some required
	/// receive can pin is a column of one more fold of the rows the world already folds (`ReadsFromAbove`), in which a node
	/// also hides each such receive beneath it that its own required receives pin. The root's own required receives pin
	/// the receives of its own children's trees, but not of the trees of the children it promotes, which production builds
	/// above it, nor any receive of a label it declares itself.
	///
	/// A place beneath a node built as its label, in a form the place does not read, is the exception: no required receive
	/// pins it, and it is `nil` there because that node hides the mock root's value. The root still offers the value, as
	/// 2.4.6 does, and passes it to nothing (`TypeFactsReceives.offeredUnread`).
	///
	/// Its work is that of the world's receive folds over the pinnable receives' columns, four folds more, and one pass
	/// over the root's children, and, where the root offers a value nothing reads, one over the graph. Each mock root whose
	/// pins pin something does it, over the declarations its world holds, and it dies with the graph.
	static func rootLevelReceives(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		pins: TypeFactsMockRootPins,
		edgeIsFill: [Bool],
		isFrontier: (_ node: Int) -> Bool,
		receives: TypeFactsReceives,
		onlyIfAvailable: BitRows,
		onlyIfAvailableUnwrappedIncludingRequired: BitRows,
		ownOnlyIfAvailableReceives: [[OwnOnlyIfAvailableReceive]],
		properties: [Property],
		unwrapped: TypeFactsSharedValues<Int32>,
		hiddenExactly: (_ node: Int, _ insert: (Int32) -> Void) -> Void,
		hiddenUnwrapped: (_ node: Int, _ insert: (Int32) -> Void) -> Void,
	) -> TypeFactsReceives? {
		guard pins.pinsAnyReceive else { return nil }
		let nodes = graph.nodes
		func isPinnable(_ property: Int32) -> Bool {
			pins.isPinnable(properties[Int(property)].label)
		}

		// A column per receive of a pinnable label: its property, and whether an alias makes it, which decides the forms it
		// reads and so what pins it.
		struct Column: Hashable {
			let property: Int32
			let isAliased: Bool
		}
		var columnIndices = [Column: Int32]()
		var columns = [Column]()
		var dependencyByColumn = [Dependency]()
		var columnsByProperty = [Int32: [Int32]]()
		var columnsByUnwrapped = [Int32: [Int32]]()
		var columnsByLabel = [String: [Int32]]()
		var ownColumns = [[Int32]](repeating: [], count: nodes.count)
		for node in nodes.indices {
			for receive in ownOnlyIfAvailableReceives[node] where isPinnable(receive.property) {
				let isAliased = switch receive.dependency.source {
				case .aliased: true
				case .received, .instantiated, .forwarded: false
				}
				let key = Column(property: receive.property, isAliased: isAliased)
				let column: Int32
				if let index = columnIndices[key] {
					column = index
				} else {
					column = Int32(columns.count)
					columnIndices[key] = column
					columns.append(key)
					dependencyByColumn.append(receive.dependency)
					columnsByProperty[receive.property, default: []].append(column)
					columnsByUnwrapped[unwrapped[Int(receive.property)], default: []].append(column)
					columnsByLabel[properties[Int(receive.property)].label, default: []].append(column)
				}
				// A receive its type's own required receive, or one beneath it, pins is `nil` wherever the type is built.
				if !pins.isPinnedWhereverBuilt(properties[Int(receive.property)], declaredBy: nodes[node].scope.instantiable.concreteInstantiable) {
					ownColumns[node].append(column)
				}
			}
		}
		let columnCount = columns.count
		func followsEdge(_ edge: Int) -> Bool {
			!edgeIsFill[edge]
		}
		// What a node's own required receives pin of the receives beneath it.
		func pinnedBeneath(_ node: Int, _ insert: (Int32) -> Void) {
			for label in pins.pinnableLabelsRequired(by: node) {
				for column in columnsByLabel[label] ?? [] where pins.requiredReceive(of: node, pinsReceiveOf: dependencyByColumn[Int(column)], receiving: properties[Int(columns[Int(column)].property)]) {
					insert(column)
				}
			}
		}
		let own = BitRows(rowCount: nodes.count, columnCount: columnCount) { node, insert in ownColumns[node].forEach(insert) }
		let unpinnedExactly = ReadsFromAbove(
			graph: graph,
			own: own,
			hidden: BitRows(rowCount: nodes.count, columnCount: columnCount) { node, insert in
				var hiddenProperties = [Int32]()
				hiddenExactly(node) { hiddenProperties.append($0) }
				for property in hiddenProperties {
					columnsByProperty[property]?.forEach(insert)
				}
				pinnedBeneath(node, insert)
			},
			followsEdge: followsEdge,
		).rows
		let unpinnedUnwrapped = ReadsFromAbove(
			graph: graph,
			own: own,
			hidden: BitRows(rowCount: nodes.count, columnCount: columnCount) { node, insert in
				var hiddenUnwrappedProperties = [Int32]()
				hiddenUnwrapped(node) { hiddenUnwrappedProperties.append($0) }
				for property in hiddenUnwrappedProperties {
					columnsByUnwrapped[property]?.forEach(insert)
				}
				pinnedBeneath(node, insert)
			},
			followsEdge: followsEdge,
		).rows
		// What the subtree of a node built as a pinnable label receives of that label from above it, in every form.
		func beneathOwnLabel(base: BitRows, hidden: (_ node: Int, _ insert: (Int32) -> Void) -> Void) -> BitRows {
			var receivesByNode = [Int: [Int32]]()
			for node in nodes.indices.dropFirst() where nodes[node].key.leaf == .none {
				guard let label = nodes[node].property?.label, pins.isPinnable(label) else { continue }
				let receives = base.columns(inRow: node).filter { properties[Int($0)].label == label }
				if !receives.isEmpty {
					receivesByNode[node] = receives
				}
			}
			let own = BitRows(rowCount: nodes.count, columnsOf: base) { node, insert in receivesByNode[node]?.forEach(insert) }
			guard !receivesByNode.isEmpty else { return own }
			GenerationWork.record(nodes.count + receivesByNode.values.reduce(0) { $0 + $1.count }, by: .foldingReceivesBeneathOwnLabel)
			return ReadsFromAbove(
				graph: graph,
				own: own,
				hidden: BitRows(rowCount: nodes.count, columnsOf: base) { node, insert in
					var hiddenProperties = [Int32]()
					hidden(node) { hiddenProperties.append($0) }
					hiddenProperties.forEach(insert)
				},
				followsEdge: followsEdge,
			).rows
		}
		let exactBeneathOwnLabel = beneathOwnLabel(base: onlyIfAvailable, hidden: hiddenExactly)
		let unwrappedBeneathOwnLabel = beneathOwnLabel(base: onlyIfAvailableUnwrappedIncludingRequired, hidden: hiddenUnwrapped)
		// A frontier of a top graph receives nothing only if available of a label the world can pin: the mock worlds' table
		// shares no declaration whose subtree receives only if available a label some world requires
		// (`MockWorldsTable.init(worlds:)`'s `pinnableLabels`), and a world pins only labels it requires. So the base rows
		// hold all a frontier reads from above, and only the world's own nodes have pinnable columns.
		// The rows of the root's level: each child's, then the root's, which takes each child's less what the root hides.
		var pinnedByRoot = Set<Int32>()
		pinnedBeneath(0) { pinnedByRoot.insert($0) }
		func rootLevelRow(of child: Int, base: BitRows, unpinned: BitRows, columnProperty: (Int32) -> Int32) -> Set<Int32> {
			var row = Set<Int32>()
			for property in base.columns(inRow: child) {
				let label = properties[Int(property)].label
				// A receive of a label the root declares reads no declaration of the mock root's in its own children's trees.
				if !pins.isPinnable(label) || !pins.isPromotedChild(child) && nodes[child].key.leaf == .none && pins.declares(label, node: 0) {
					row.insert(property)
				}
			}
			// An alias the root declares is the root's own receive, which nothing is above.
			if nodes[child].key.leaf == .alias {
				for column in ownColumns[child] {
					row.insert(columnProperty(column))
				}
			} else {
				for column in unpinned.columns(inRow: child) {
					let label = properties[Int(columns[Int(column)].property)].label
					if pins.isPromotedChild(child) || !pins.declares(label, node: 0) && !pinnedByRoot.contains(column) {
						row.insert(columnProperty(column))
					}
				}
			}
			return row
		}
		let rootEdges = graph.edgeIndices(from: 0).filter(followsEdge)
		let children = rootEdges.map { Int(graph.edgeTargets[$0]) }
		var exactRows = [Int: Set<Int32>]()
		var unwrappedRows = [Int: Set<Int32>]()
		var readRows = [Int: Set<Int32>]()
		for child in children {
			exactRows[child] = rootLevelRow(of: child, base: onlyIfAvailable, unpinned: unpinnedExactly) { columns[Int($0)].property }.union(exactBeneathOwnLabel.columns(inRow: child))
			readRows[child] = rootLevelRow(of: child, base: onlyIfAvailableUnwrappedIncludingRequired, unpinned: unpinnedUnwrapped) { unwrapped[Int(columns[Int($0)].property)] }
			unwrappedRows[child] = readRows[child, default: []].union(unwrappedBeneathOwnLabel.columns(inRow: child))
		}
		func rootRow(base: BitRows, rows: [Int: Set<Int32>], hidden: (_ node: Int, _ insert: (Int32) -> Void) -> Void, columnProperty: (Int32) -> Int32) -> Set<Int32> {
			var row = Set(base.columns(inRow: 0).filter { !isPinnable($0) })
			for column in ownColumns[0] {
				row.insert(columnProperty(column))
			}
			var hiddenByRoot = Set<Int32>()
			hidden(0) { hiddenByRoot.insert($0) }
			for child in children {
				row.formUnion(rows[child, default: []].subtracting(hiddenByRoot))
			}
			return row
		}
		exactRows[0] = rootRow(base: onlyIfAvailable, rows: exactRows, hidden: hiddenExactly) { columns[Int($0)].property }
		unwrappedRows[0] = rootRow(base: onlyIfAvailableUnwrappedIncludingRequired, rows: unwrappedRows, hidden: hiddenUnwrapped) { unwrapped[Int(columns[Int($0)].property)] }

		let read = rootRow(base: onlyIfAvailableUnwrappedIncludingRequired, rows: readRows, hidden: hiddenUnwrapped) { unwrapped[Int(columns[Int($0)].property)] }
		let offeredUnread = unwrappedRows[0, default: []].subtracting(read).sorted()
		var labelsBesideLoop = Set<String>()
		if !offeredUnread.isEmpty {
			// A type is on a loop under one label and may be built under another, so the type is asked for, not its place.
			let typesOnLoops = Set(nodes.indices.lazy.filter(graph.isOnCycle).map { nodes[$0].scope.instantiable.concreteInstantiable })
			GenerationWork.record(2 * nodes.count + children.count, by: .foldingReceivesBeneathOwnLabel)
			for child in children {
				if let builder = nodes[child].property, TypeFactsReceives.offersUnreadBesideLoop(ofLabelOf: builder, isOnLoop: typesOnLoops.contains(nodes[child].scope.instantiable.concreteInstantiable), mockReachesLoop: !typesOnLoops.isEmpty) {
					labelsBesideLoop.insert(builder.label)
				}
			}
			if nodes.contains(where: \.callsPublicMockWithBuilders) || nodes[0].scope.instantiable.generatesDependencyTree && nodes.indices.contains(where: { !isFrontier($0) && graph.instantiatesWhatNothingBuilds(at: $0) }) {
				labelsBesideLoop.formUnion(offeredUnread.map { properties[Int($0)].label })
			}
		}
		return TypeFactsReceives(
			received: BitRows(rowCount: nodes.count, columnsOf: receives.received) { node, insert in
				guard let exact = exactRows[node] else { return }
				receives.required.columns(inRow: node).forEach(insert)
				exact.forEach(insert)
			},
			required: receives.required,
			requiredIncludingFills: receives.requiredIncludingFills,
			fillRows: receives.fillRows,
			onlyIfAvailableUnwrapped: BitRows(rowCount: nodes.count, columnsOf: receives.onlyIfAvailableUnwrapped) { node, insert in
				guard let unwrappedRow = unwrappedRows[node] else { return }
				let requiredUnwrapped = Set(receives.required.columns(inRow: node).map { unwrapped[Int($0)] })
				for property in unwrappedRow where !requiredUnwrapped.contains(property) {
					insert(property)
				}
			},
			requiredAliasFulfilling: receives.requiredAliasFulfilling,
			publicMockCallRows: receives.publicMockCallRows,
			offeredUnread: offeredUnread,
			offeredUnreadBesideLoop: offeredUnread.filter { labelsBesideLoop.contains(properties[Int($0)].label) },
		)
	}
}

extension TypeFactsReceives {
	/// Whether a mock that binds `builder` offers a value of its label that nothing reads, as 2.4.6 does: a `Sendable` builder
	/// where the mock's tree holds any loop, another where the type it builds is on a loop.
	static func offersUnreadBesideLoop(ofLabelOf builder: Property, isOnLoop: Bool, mockReachesLoop: Bool) -> Bool {
		builder.propertyType.isSendable ? mockReachesLoop : isOnLoop
	}
}

extension TypeFactsDeclaration {
	/// Whether the node calls another module’s public mock that takes a builder, whether the caller fills its places or not.
	/// Beside such a call a mock offers each value of its tree that nothing reads, as 2.4.6 does.
	var callsPublicMockWithBuilders: Bool {
		scope.publicMockCall.map { !$0.builders.isEmpty } ?? false
	}
}

extension OrderedGraph where Node == TypeFactsDeclaration {
	/// Whether the type `node` builds instantiates a dependency that no child of the node builds: an open place, for which
	/// the mock of a type that generates its dependency tree takes a builder. Linear in the type's dependencies and children.
	func instantiatesWhatNothingBuilds(at node: Int) -> Bool {
		let scope = nodes[node].scope
		guard nodes[node].key.leaf == .none, scope.publicMockCall == nil, scope.seamCall == nil else { return false }
		let labels = Set(edgeIndices(from: node).compactMap { nodes[Int(edgeTargets[$0])].property?.label })
		return scope.instantiable.dependencies.contains { $0.isInstantiated && !labels.contains($0.property.label) }
	}
}
