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

	/// The receives only if available a frontier of a top graph reads from above, as the rows of its shared subtree hold
	/// them, by property ID: exactly, and unwrapped. A struct for the reason `OwnOnlyIfAvailableReceive` gives.
	struct FrontierOnlyIfAvailable: Sendable {
		let exact: [Int32]
		let unwrapped: [Int32]
	}

	/// A frontier's rows of the pinnable receives, exactly and unwrapped. A struct for the reason
	/// `OwnOnlyIfAvailableReceive` gives.
	private struct FrontierPinnableRows {
		let exact: BitRows
		let unwrapped: BitRows
	}

	/// What the root of a mock root's world and each of its children receive from above, with the mock root's pins
	/// applied (`TypeFactsMockRootPins`): a receive only if available the mock passes `nil` because a required receive
	/// pins its label's declaration receives nothing, as `ScopeGenerator` counts it (`receivesPassedNil`), so it orders no
	/// sibling and the root neither binds nor offers it. `nil` where the world pins nothing, so the world's own rows
	/// answer. Only the rows of the root and of the children it builds are filled; the sibling order of the root's level
	/// and the root's inputs (`MockTreeNamesFromWorld.rootInputs(ofWorld:spelledAs:)`) read them.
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
	/// Its work is that of the world's receive folds over the pinnable receives' columns, two folds more, and one pass
	/// over the root's children; it is built only for a world whose pins pin something, and dies with the graph.
	static func rootLevelReceives(
		of graph: OrderedGraph<TypeFactsDeclaration>,
		edgeIsFill: [Bool],
		receives: TypeFactsReceives,
		onlyIfAvailable: BitRows,
		onlyIfAvailableUnwrappedIncludingRequired: BitRows,
		ownOnlyIfAvailableReceives: [[OwnOnlyIfAvailableReceive]],
		frontierOnlyIfAvailable: [FrontierOnlyIfAvailable?],
		properties: [Property],
		unwrapped: [Int32],
		requiredSetsBeneath: (Int) -> [MockWorldsPinColumns.RequiredSet],
		hiddenExactly: (_ node: Int, _ insert: (Int32) -> Void) -> Void,
		hiddenUnwrapped: (_ node: Int, _ insert: (Int32) -> Void) -> Void,
	) -> TypeFactsReceives? {
		let pins = TypeFactsMockRootPins(graph: graph, root: 0, edgeIsFill: edgeIsFill, requiredSetsBeneath: requiredSetsBeneath)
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
		// A frontier's rows are a shared subtree's, which no pin reaches: they stay as they are, hidden as the world hides them.
		let frontierRows: FrontierPinnableRows? = if frontierOnlyIfAvailable.contains(where: { $0 != nil }) {
			FrontierPinnableRows(
				exact: ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, columnCount: properties.count) { node, insert in
						for property in frontierOnlyIfAvailable[node]?.exact ?? [] where isPinnable(property) {
							insert(property)
						}
					},
					hidden: BitRows(rowCount: nodes.count, columnCount: properties.count, columnsOfRow: hiddenExactly),
					followsEdge: followsEdge,
				).rows,
				unwrapped: ReadsFromAbove(
					graph: graph,
					own: BitRows(rowCount: nodes.count, columnCount: properties.count) { node, insert in
						for property in frontierOnlyIfAvailable[node]?.unwrapped ?? [] where isPinnable(property) {
							insert(property)
						}
					},
					hidden: BitRows(rowCount: nodes.count, columnCount: properties.count, columnsOfRow: hiddenUnwrapped),
					followsEdge: followsEdge,
				).rows,
			)
		} else {
			nil
		}

		// The rows of the root's level: each child's, then the root's, which takes each child's less what the root hides.
		var pinnedByRoot = Set<Int32>()
		pinnedBeneath(0) { pinnedByRoot.insert($0) }
		func rootLevelRow(of child: Int, base: BitRows, unpinned: BitRows, frontier: BitRows?, columnProperty: (Int32) -> Int32) -> Set<Int32> {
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
			for property in frontier?.columns(inRow: child) ?? [] {
				row.insert(property)
			}
			return row
		}
		let rootEdges = graph.edgeIndices(from: 0).filter(followsEdge)
		let children = rootEdges.map { Int(graph.edgeTargets[$0]) }
		var exactRows = [Int: Set<Int32>]()
		var unwrappedRows = [Int: Set<Int32>]()
		for child in children {
			exactRows[child] = rootLevelRow(of: child, base: onlyIfAvailable, unpinned: unpinnedExactly, frontier: frontierRows?.exact) { columns[Int($0)].property }
			unwrappedRows[child] = rootLevelRow(of: child, base: onlyIfAvailableUnwrappedIncludingRequired, unpinned: unpinnedUnwrapped, frontier: frontierRows?.unwrapped) { unwrapped[Int(columns[Int($0)].property)] }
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

		return TypeFactsReceives(
			received: BitRows(rowCount: nodes.count, columnCount: properties.count) { node, insert in
				guard let exact = exactRows[node] else { return }
				receives.required.columns(inRow: node).forEach(insert)
				exact.forEach(insert)
			},
			required: receives.required,
			requiredIncludingFills: receives.requiredIncludingFills,
			fillStructRows: receives.fillStructRows,
			onlyIfAvailableUnwrapped: BitRows(rowCount: nodes.count, columnCount: properties.count) { node, insert in
				guard let unwrappedRow = unwrappedRows[node] else { return }
				let requiredUnwrapped = Set(receives.required.columns(inRow: node).map { unwrapped[Int($0)] })
				for property in unwrappedRow where !requiredUnwrapped.contains(property) {
					insert(property)
				}
			},
			requiredAliasFulfilling: receives.requiredAliasFulfilling,
		)
	}
}
