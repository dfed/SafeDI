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
	///   - startsByRoot: For each root that is a public mock's with places of its own, by its position, when each child of the
	///     mocked type, in edge order, starts among its siblings: a fact of the mock's own tree, which these facts, of every
	///     root at once, do not find (`PublicMockPlacesWorld`).
	///   - recordFacts: What each record gives its facts, and the module's tables.
	init(roots: [ConstructionScope], startsByRoot: [Int: [SiblingOrder.Start]] = [:], recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord) {
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let walk = TypeFactsWalk(roots: rootDeclarations, callsDeclareEnclosingLevelsAgain: false, recordFacts: &recordFactsByRecord)
		let graph = walk.graph
		self.graph = graph
		self.roots = rootDeclarations.map { graph.index(of: $0) ?? 0 }
		fillJudgeWorld = walk.fillHoles.isEmpty ? nil : ModuleFillJudgeWorld(walk: walk, forMockGeneration: true)
		// The snapshot of the module's IDs taken last names what every root's records hold.
		let interner = roots.map(\.interner).max { $0.internedCount < $1.internedCount } ?? .empty
		var ids = TypeFactsWorldIDs(interner: interner, tables: recordFactsByRecord.tables)
		recordFactsByRecord.tables = .empty
		let nodeProperties = graph.nodes.map { ids.id(ofPropertyOf: $0) ?? -1 }
		let builtTypes = TypeFactsGraph.builtTypes(of: graph.nodes, ids: &ids)
		let receiveColumns = TypeFactsGraph.receiveColumns(
			of: walk,
			forMockGeneration: true,
			hasRoot: true,
			mockRootPins: nil,
			makesFillsAtEveryCall: false,
			nodeProperties: nodeProperties,
			builtTypes: builtTypes,
			sendableFunctions: TypeFactsGraph.sendableFunctionColumns(of: graph, fillHoles: walk.fillHoles),
			ids: &ids,
			recordFacts: &recordFactsByRecord,
		)
		let buildOrder = TypeFactsGraph.buildOrder(
			of: graph,
			edgeIsFill: walk.edgeIsFill,
			forMockGeneration: true,
			hasRoot: true,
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
		var loops = buildOrder.loops
		var inlinePositions = buildOrder.inlinePositions
		for (position, root) in self.roots.enumerated() {
			let passedNilByChild = pins.rootLevels[root]?.passedNilByChild ?? [:]
			let starts = startsByRoot[position]
			guard !passedNilByChild.isEmpty || starts != nil else { continue }
			func order(carrierEdges: [Int: SiblingOrder.Start]) -> [(edge: Int, loop: Int32)] {
				Self.childrenInBuildOrder(of: root, in: graph, edgeIsFill: edgeIsFill, carrierEdges: carrierEdges, passedNil: passedNilByChild, nodeProperties: nodeProperties, receiveColumns: receiveColumns)
			}
			let carrierEdges = starts.map { starts in
				zip(graph.edgeIndices(from: root), starts).reduce(into: [Int: SiblingOrder.Start]()) { carrierEdges, edgeAndStart in
					carrierEdges[edgeAndStart.0] = edgeAndStart.1 == .withSiblings ? nil : edgeAndStart.1
				}
			}
			for (position, child) in order(carrierEdges: carrierEdges ?? buildOrder.carrierEdges).enumerated() {
				positions[child.edge] = Int32(position)
				inlinePositions[child.edge] = Int32(position)
				loops[child.edge] = child.loop
			}
			if carrierEdges?.isEmpty == false {
				for (position, child) in order(carrierEdges: [:]).enumerated() {
					inlinePositions[child.edge] = Int32(position)
				}
			}
		}
		let children = graph.nodes.indices.map { Children(of: $0, in: graph, edgeIsFill: edgeIsFill, positions: positions) }
		self.children = children
		rootLevelNodes = self.roots.map { Self.levelNodes(of: $0, in: graph, edgeIsFill: edgeIsFill, positions: positions) }
		rootChildren = self.roots.map { Self.rootChildren(of: $0, in: graph, edgeIsFill: edgeIsFill, positions: positions, inlinePositions: inlinePositions, loops: loops) }
		reach = MockParameterReach(graph: graph, children: children)
		fills = MockParameterFills(walk: walk)

		// What the calls of other modules' public mocks beneath each declaration omit, and what any other reader reads of it.
		var omittedProperties = TypeFactsInterner<Property>()
		let omittedByCall = graph.nodes.map { node -> [Int32] in
			var omitted = [Int32]()
			// Only a value that the tree receives can be one that a call omits.
			for case let .received(property, _) in (node.scope.publicMockCall?.omittedParameters ?? []).lazy.map(\.role) {
				omitted.append(omittedProperties.id(of: property.asUnwrappedProperty))
			}
			return omitted
		}
		var idByOmittedProperty = [Property: Int32]()
		for (id, property) in omittedProperties.values.enumerated() {
			idByOmittedProperty[property] = Int32(id)
		}
		func ownPropertiesRead(of node: Int) -> [Int32] {
			let scope = graph.nodes[node].scope
			var read = scope.fillReceivedProperties.values.flatMap(\.self).compactMap { idByOmittedProperty[$0.asUnwrappedProperty] }
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					break
				case .received:
					if let id = idByOmittedProperty[dependency.property.asUnwrappedProperty], !omittedByCall[node].contains(id) {
						read.append(id)
					}
				case let .aliased(fulfillingProperty, _, _):
					if let id = idByOmittedProperty[fulfillingProperty.asUnwrappedProperty] {
						read.append(id)
					}
				}
			}
			return read
		}
		func foldedOverEveryEdge(_ own: (Int) -> [Int32]) -> BitRows {
			ReadsFromAbove(
				graph: graph,
				own: BitRows(rowCount: graph.nodes.count, columnCount: omittedProperties.values.count) { node, insert in own(node).forEach(insert) },
				hidden: BitRows(rowCount: graph.nodes.count, columnCount: omittedProperties.values.count) { _, _ in },
			).rowsCountedForMockParameters
		}
		omittedReads = OmittedReads(
			properties: omittedProperties.values,
			columns: idByOmittedProperty,
			rows: foldedOverEveryEdge { omittedByCall[$0] },
			own: BitRows(rowCount: graph.nodes.count, columnCount: omittedProperties.values.count) { node, insert in omittedByCall[node].forEach(insert) },
		)
		readPropertyRows = foldedOverEveryEdge(ownPropertiesRead(of:))
		rootsThatMayOmitProvidedValues = Self.rootsThatMayOmitProvidedValues(self.roots, in: graph, edgeIsFill: edgeIsFill, fillHoles: walk.fillHoles, omittedReads: omittedReads, positions: positions, loops: loops)

		// The names each declaration's tree declares `@escaping`, in its fills too.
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
		).rowsCountedForMockParameters
	}

	/// The edges from the root at `root` to its children, no fills, in the order the root builds them, where the tree of
	/// each child waits on no sibling for what it is passed `nil` for (`passedNil`, by child), each with the position of the
	/// first member of the loop of builders it is on, or -1. Reads the rows of the root's children alone.
	private static func childrenInBuildOrder(of root: Int, in graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], carrierEdges: [Int: SiblingOrder.Start], passedNil: [Int: Set<Int32>], nodeProperties: [Int32], receiveColumns: TypeFactsGraph.ReceiveColumns) -> [(edge: Int, loop: Int32)] {
		let edges = graph.edgeIndices(from: root).filter { !edgeIsFill[$0] }
		let targets = edges.map { Int(graph.edgeTargets[$0]) }
		let facts = receiveColumns.propertyFactsOfNodes
		let receives = receiveColumns.siblingOrderReceives.ofChildren(of: root)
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
			onlyIfAvailableUnwrappedAsWritten: receives.onlyIfAvailableUnwrappedAsWritten.map { asWritten in rows { asWritten.columns(inRow: $0) } },
			requiredAliasFulfilling: rows { receives.requiredAliasFulfilling.columns(inRow: $0) },
		)
		let order = SiblingOrder.order(
			of: zip(edges, targets).enumerated().map { row, child in
				let (edge, target) = child
				return SiblingOrder.Child(of: target, atRow: Int32(row), in: graph, nodeProperties: nodeProperties, childProperties: receiveColumns.childProperties, start: carrierEdges[edge] ?? .withSiblings)
			},
			receives: childReceives,
			facts: facts,
		)
		var positionByChild = [Int32](repeating: -1, count: edges.count)
		for (position, child) in order.orderedIndices.enumerated() {
			positionByChild[child] = Int32(position)
		}
		// A child that lists a property a sibling before it lists is never built: it follows the children built.
		return (order.orderedIndices + edges.indices.filter { positionByChild[$0] < 0 }).map { child in
			let firstMember = order.loopByChild[child]
			return (edge: edges[child], loop: firstMember < 0 ? -1 : positionByChild[firstMember])
		}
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

	/// What the mocked type of each root builds or renames itself, in the order it does, each with the loop of builders it is
	/// on, or -1.
	let rootChildren: [[RootChild]]

	/// What a mocked type builds or renames itself.
	struct RootChild {
		let property: Property
		/// The loop of builders it is on, or -1.
		let loop: Int32
		/// Its position among the mocked type's children in a tree without places (`TypeFactsEdge.inlinePosition`).
		let inlinePosition: Int32
	}

	/// What the mocked type of the root at `node` builds or renames itself.
	private static func rootChildren(of node: Int, in graph: OrderedGraph<TypeFactsDeclaration>, edgeIsFill: [Bool], positions: [Int32], inlinePositions: [Int32], loops: [Int32]) -> [RootChild] {
		// A child that lists a property a sibling before it lists is never built.
		var listed = Set<Property>()
		return graph.edgeIndices(from: node).filter { !edgeIsFill[$0] }.sorted { (positions[$0], $0) < (positions[$1], $1) }.compactMap { edge in
			guard let property = graph.nodes[Int(graph.edgeTargets[edge])].property, listed.insert(property).inserted else { return nil }
			return RootChild(property: property, loop: loops[edge], inlinePosition: inlinePositions[edge])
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
	/// The declarations as the fill judge reads them, `nil` where no call among them fills a place.
	let fillJudgeWorld: ModuleFillJudgeWorld?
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
	/// The positions of the roots that may leave out of a call a value their trees provide.
	let rootsThatMayOmitProvidedValues: Set<Int>
	private let omittedReads: OmittedReads
	private let readPropertyRows: BitRows
	private let typesDeclaredEscaping: [TypeDescription]
	private let typesDeclaredEscapingRows: BitRows

	/// The names the tree of `node` declares `@escaping`.
	func typesDeclaredEscaping(beneath node: Int) -> Set<TypeDescription> {
		Set(typesDeclaredEscapingRows.columns(inRow: node).map { typesDeclaredEscaping[Int($0)] })
	}

	/// What only calls of other modules' public mocks receive beneath `node`, each of which omits it, unwrapped. A type of
	/// the module may read another value of the same label there.
	func propertiesOmittedByEveryPublicMockCall(beneath node: Int) -> Set<Property> {
		Set(omittedReads.rows.columns(inRow: node)).subtracting(readPropertyRows.columns(inRow: node)).reduce(into: []) { $0.insert(omittedReads.properties[Int($1)]) }
	}
}
