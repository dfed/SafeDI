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

/// What the parameters of `mock()` need of each declaration the mock roots of a module reach, worked out once for the
/// module: the values no declaration builds, what is instantiated only if available that nothing fulfills, the values a
/// subtree receives from above it, and the names it binds. `MockParameterFacts.names(ofRoot:)` joins them for one root.
///
/// Every row is keyed by a declaration (a record built as one property) and whether it is built inside a `@Sendable`
/// function, never by a root. A row holds what its subtree cannot build or reads from above it, so the work and the memory
/// here grow with the module's declarations times the values a declaration's subtree leaves to `mock()`, and with no
/// number of roots.
struct MockParameterFacts {
	/// - Parameters:
	///   - roots: The scopes of the module's mock roots.
	///   - recordFacts: What each record gives its facts, and the module's tables.
	init(roots: [ConstructionScope], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord) {
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let walk = TypeFactsWalk(roots: rootDeclarations, frontierRows: { _ in nil }, recordFacts: &recordFactsByRecord)
		let graph = walk.graph
		self.graph = graph
		self.roots = rootDeclarations.map { graph.index(of: $0) ?? 0 }
		// The snapshot of the module's IDs taken last names what every root's records hold.
		let interner = roots.map(\.interner).max { $0.internedCount < $1.internedCount } ?? .empty
		var ids = TypeFactsWorldIDs(interner: interner, tables: recordFactsByRecord.tables)
		recordFactsByRecord.tables = .empty
		let nodeProperties = graph.nodes.map { ids.id(ofPropertyOf: $0) ?? -1 }
		let builtTypes = TypeFactsGraph.builtTypes(of: graph.nodes, ids: &ids)
		let receiveColumns = TypeFactsGraph.receiveColumns(
			of: walk,
			forMockGeneration: true,
			seeds: nil,
			mockRootPins: nil,
			makesFillsAtEveryCall: false,
			nodeProperties: nodeProperties,
			builtTypes: builtTypes,
			buildsInsideSendableFunction: TypeFactsGraph.sendableFunctionColumns(of: graph, fillHoles: walk.fillHoles).buildsInsideSendableFunction,
			ids: &ids,
			recordFacts: &recordFactsByRecord,
		)
		let buildOrder = TypeFactsGraph.buildOrder(
			of: graph,
			edgeIsFill: walk.edgeIsFill,
			forMockGeneration: true,
			seeds: nil,
			nodeProperties: nodeProperties,
			builtTypes: builtTypes,
			childProperties: receiveColumns.childProperties,
			siblingOrderReceives: receiveColumns.siblingOrderReceives,
			rootLevelSiblingOrderReceives: nil,
			propertyFactsOfNodes: receiveColumns.propertyFactsOfNodes,
			ids: &ids,
		)
		receives = receiveColumns.receives
		properties = ids.propertyValues
		recordFactsByRecord.tables = ids.returningTables()

		let edgeIsFill = walk.edgeIsFill
		pins = MockParameterPins(graph: graph, roots: self.roots, edgeIsFill: edgeIsFill, receives: receives, properties: properties) { node in
			let recordFacts = recordFactsByRecord.facts(of: node.scope)
			return node.property == nil ? recordFacts.declaredAtRoot : recordFacts.declaredBeneathRoot
		}
		var positions = buildOrder.positions
		for (root, level) in pins.rootLevels where !level.passedNilByChild.isEmpty {
			let order = Self.childrenInBuildOrder(of: root, in: graph, edgeIsFill: edgeIsFill, carrierEdges: buildOrder.carrierEdges, passedNil: level.passedNilByChild, nodeProperties: nodeProperties, receiveColumns: receiveColumns)
			for (position, edge) in order.enumerated() {
				positions[edge] = Int32(position)
			}
		}
		let children = graph.nodes.indices.map { Children(of: $0, in: graph, edgeIsFill: edgeIsFill, positions: positions) }
		self.children = children
		rootLevelNodes = self.roots.map { Self.levelNodes(of: $0, in: graph, edgeIsFill: edgeIsFill, positions: positions) }
		reach = MockParameterReach(graph: graph, children: children)
		fills = MockParameterFills(walk: walk)

		// What the calls of other modules' public mocks beneath each declaration omit, and what any other reader reads of it.
		var omittedLabels = TypeFactsInterner<String>()
		let omittedByCall = graph.nodes.map { node -> [Int32] in
			(node.scope.publicMockCall?.omittedParameters ?? []).compactMap { parameter in
				switch parameter.role {
				case let .received(property, _):
					omittedLabels.id(of: property.label)
				case .forwarded, .constructionDefault, .overrides, .optionalBuilder:
					nil
				}
			}
		}
		var idByOmittedLabel = [String: Int32]()
		for (id, label) in omittedLabels.values.enumerated() {
			idByOmittedLabel[label] = Int32(id)
		}
		func ownLabelsRead(of node: Int) -> [Int32] {
			let scope = graph.nodes[node].scope
			var labels = scope.fillReceivedProperties.values.flatMap { $0.map(\.label) }
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					break
				case .received:
					if !omittedByCall[node].contains(where: { omittedLabels.values[Int($0)] == dependency.property.label }) {
						labels.append(dependency.property.label)
					}
				case let .aliased(fulfillingProperty, _, _):
					labels.append(fulfillingProperty.label)
				}
			}
			return labels.compactMap { idByOmittedLabel[$0] }
		}
		func foldedOverEveryEdge(_ own: (Int) -> [Int32]) -> BitRows {
			ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: graph.nodes.count, columnCount: omittedLabels.values.count) { node, insert in own(node).forEach(insert) },
				hidden: BitRows(rowCount: graph.nodes.count, columnCount: omittedLabels.values.count) { _, _ in },
			).rowsCountedForMockParameters
		}
		self.omittedLabels = omittedLabels.values
		omittedLabelRows = foldedOverEveryEdge { omittedByCall[$0] }
		readLabelRows = foldedOverEveryEdge(ownLabelsRead(of:))

		// The names each declaration's tree declares `@escaping`, through no fill.
		var typeIndices = TypeFactsInterner<TypeDescription>()
		var ownTypesDeclaredEscaping = [[Int32]]()
		for node in graph.nodes {
			ownTypesDeclaredEscaping.append(node.key.leaf == .none ? recordFactsByRecord.facts(of: node.scope).ownTypesDeclaredEscaping.map { typeIndices.id(of: $0) } : [])
		}
		typesDeclaredEscaping = typeIndices.values
		let columnCount = typeIndices.values.count
		typesDeclaredEscapingRows = ReadsFromAbove(
			graph: graph,
			own: BitRows(rowCount: graph.nodes.count, columnCount: columnCount) { node, insert in ownTypesDeclaredEscaping[node].forEach(insert) },
			hidden: BitRows(rowCount: graph.nodes.count, columnCount: columnCount) { _, _ in },
			followsEdge: { !edgeIsFill[$0] },
		).rowsCountedForMockParameters
	}

	/// The edges from the root at `root` to its children, no fills, in the order the root builds them, where the tree of
	/// each child waits on no sibling for what it is passed `nil` for (`passedNil`, by child). Reads the rows of the
	/// root's children alone.
	private static func childrenInBuildOrder(of root: Int, in graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], carrierEdges: Set<Int>, passedNil: [Int: Set<Int32>], nodeProperties: [Int32], receiveColumns: TypeFactsGraph.ReceiveColumns) -> [Int] {
		let edges = graph.edgeIndices(from: root).filter { !edgeIsFill[$0] }
		let targets = edges.map { Int(graph.edgeTargets[$0]) }
		let facts = receiveColumns.propertyFactsOfNodes
		let receives = receiveColumns.siblingOrderReceives
		/// The rows of the children alone.
		func rows(_ columns: (_ child: Int) -> [Int32]) -> BitRows {
			let columnsByChild = targets.map(columns)
			return BitRows(rowCount: targets.count, space: BitColumnSpace(ids: Set(columnsByChild.joined()).sorted())) { row, insert in columnsByChild[row].forEach(insert) }
		}
		let required = rows { receives.required.columns(inRow: $0) }
		let received = rows { child in receives.received.columns(inRow: child).filter { passedNil[child]?.contains($0) != true } }
		let childReceives = TypeFactsReceives(
			received: received,
			required: required,
			requiredIncludingFills: required,
			fillRows: nil,
			onlyIfAvailableUnwrapped: rows { child in
				let unwrappedPassedNil = Set((passedNil[child] ?? []).map { facts.unwrapped[Int($0)] })
				let read = Set(receives.received.columns(inRow: child).lazy.filter { passedNil[child]?.contains($0) != true }.map { facts.unwrapped[Int($0)] })
				return receives.onlyIfAvailableUnwrapped.columns(inRow: child).filter { !unwrappedPassedNil.contains($0) || read.contains($0) }
			},
			requiredAliasFulfilling: rows { receives.requiredAliasFulfilling.columns(inRow: $0) },
		)
		let order = SiblingOrder.order(
			of: zip(edges, targets).enumerated().map { row, child in
				let (edge, target) = child
				return SiblingOrder.Child(
					property: nodeProperties[target],
					instance: receiveColumns.childProperties[target].instance,
					node: Int32(row),
					isAlias: graph.nodes[target].key.leaf == .alias,
					isErasedAlias: graph.nodes[target].key.leaf == .alias && graph.nodes[target].key.erasedToConcreteExistential,
					onlyIfAvailableAliasFulfilling: receiveColumns.childProperties[target].aliasFulfilling,
					isCarrier: carrierEdges.contains(edge),
				)
			},
			receives: childReceives,
			facts: facts,
		).orderedIndices
		// A child that lists a property a sibling before it lists is never built: it follows the children built.
		return order.map { edges[$0] } + edges.indices.filter(Set(edges.indices).subtracting(order).contains).map { edges[$0] }
	}

	/// What the mocked type of each root builds or renames itself, in the order it does.
	let rootLevelNodes: [[MockLowering.LevelNode]]

	/// What the mocked type of the root at `node` builds or renames itself, as `MockLowering.rootLevelNodes(ofWorld:at:)`
	/// lists it.
	private static func levelNodes(of node: Int, in graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], positions: [Int32]) -> [MockLowering.LevelNode] {
		var listed = Set<Property>()
		return graph.edgeIndices(from: node).sorted { (positions[$0], $0) < (positions[$1], $1) }.map { edge in
			let child = graph.nodes[Int(graph.edgeTargets[edge])]
			guard !edgeIsFill[edge], let property = child.property, listed.insert(property).inserted else { return .other }
			return switch child.key.leaf {
			case .hole: .other
			case .alias: .alias(property)
			case .none: .property(property, isUnavailableDependency: child.scope.isUnavailableDependency)
			}
		}
	}

	/// The children of one declaration, in the order it builds them, as `mock()`'s names read them.
	struct Children {
		init(of node: Int, in graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], positions: [Int32]) {
			// A child that lists a property a sibling before it lists is never built.
			var listed = Set<Property>()
			for edge in graph.edgeIndices(from: node).sorted(by: { (positions[$0], $0) < (positions[$1], $1) }) where !edgeIsFill[edge] {
				let target = Int(graph.edgeTargets[edge])
				let child = graph.nodes[target]
				guard child.key.leaf != .alias, let property = child.property, listed.insert(property).inserted else { continue }
				labels.insert(property.label)
				if child.key.leaf == .hole {
					sites.append(property)
				} else if child.scope.isUnavailableDependency {
					unavailable.append(property)
					sites.append(property)
				} else {
					built.append((target, property))
				}
			}
		}

		/// The children the declaration builds.
		private(set) var built = [(node: Int, property: Property)]()
		/// What the declaration instantiates only if available that nothing fulfills.
		private(set) var unavailable = [Property]()
		/// The places the declaration holds and what is in `unavailable`.
		private(set) var sites = [Property]()
		/// The labels of every child.
		private(set) var labels = Set<String>()
	}

	let graph: OrderedGraph<TypeFactsDeclaration>
	/// The declaration of each root, in the order given.
	let roots: [Int]
	let children: [Children]
	/// What each declaration's subtree receives from above it.
	let receives: TypeFactsReceives
	/// Each property by the ID the rows of `receives` hold.
	let properties: [Property]
	/// What each declaration's subtree leaves to `mock()`.
	let reach: MockParameterReach
	/// What the fills of the module's calls leave to it.
	let fills: MockParameterFills
	/// What a mock passes `nil` because a required receive of the same label needs another form.
	let pins: MockParameterPins
	private let omittedLabels: [String]
	private let omittedLabelRows: BitRows
	private let readLabelRows: BitRows
	private let typesDeclaredEscaping: [TypeDescription]
	private let typesDeclaredEscapingRows: BitRows

	/// The names the tree of `node` declares `@escaping`.
	func typesDeclaredEscaping(beneath node: Int) -> Set<TypeDescription> {
		Set(typesDeclaredEscapingRows.columns(inRow: node).map { typesDeclaredEscaping[Int($0)] })
	}

	/// The labels only calls of other modules' public mocks receive beneath `node`, each of which omits the label.
	func labelsOmittedByEveryPublicMockCall(beneath node: Int) -> Set<String> {
		Set(omittedLabelRows.columns(inRow: node)).subtracting(readLabelRows.columns(inRow: node)).reduce(into: []) { $0.insert(omittedLabels[Int($1)]) }
	}
}
