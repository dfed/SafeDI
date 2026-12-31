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

/// Every declaration the production roots of a module reach, each once for the module, with the order each builds its
/// children in and the loops of builders among them. Read by the bodies of the module's types
/// (`TypeBodies`) and by the drawing of its graph; it holds no fact of what a declaration reads.
///
/// Built once, in the driver's serial phase, from every root at once, so its work and memory grow with the module's
/// declarations, never with its roots times them.
struct TypeFactsModuleDeclarations {
	/// - Parameters:
	///   - roots: The scopes of the module's production roots, or of its mock roots, all of one table.
	///   - forMockGeneration: Whether the roots are mock roots.
	///   - recordFacts: What each record gives its facts, and the module's tables (`TypeFactsModuleSet`).
	init(roots: [ConstructionScope], forMockGeneration: Bool, recordFacts recordFactsByRecord: inout TypeFactsRecordFacts.ByRecord) {
		self.forMockGeneration = forMockGeneration
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let walk = TypeFactsWalk(roots: rootDeclarations, callsDeclareEnclosingLevelsAgain: false, recordFacts: &recordFactsByRecord)
		graph = walk.graph
		fillJudgeWorld = ModuleFillJudgeWorld(walk: walk, forMockGeneration: forMockGeneration)
		GenerationWork.record(graph.nodes.count, by: .buildingTypeFactsGraphs)
		self.roots = rootDeclarations.compactMap(graph.index(of:))
		// A mock root's table holds a snapshot of its own of the module's ID space, taken once what its promotion respells was
		// interned, so only the snapshot taken last names what every root's records hold.
		let interner = roots.map(\.interner).max { $0.internedCount < $1.internedCount } ?? .empty
		var ids = TypeFactsWorldIDs(interner: interner, tables: recordFactsByRecord.tables)
		recordFactsByRecord.tables = .empty
		let nodeProperties = graph.nodes.map { ids.id(ofPropertyOf: $0) ?? -1 }
		let builtTypes = TypeFactsGraph.builtTypes(of: graph.nodes, ids: &ids)
		let receives = TypeFactsGraph.receiveColumns(
			of: walk,
			forMockGeneration: forMockGeneration,
			hasRoot: true,
			mockRootPins: nil,
			makesFillsAtEveryCall: true,
			nodeProperties: nodeProperties,
			builtTypes: builtTypes,
			sendableFunctions: TypeFactsGraph.sendableFunctionColumns(of: graph, fillHoles: walk.fillHoles),
			ids: &ids,
			recordFacts: &recordFactsByRecord,
		)
		let order = TypeFactsGraph.buildOrder(
			of: graph,
			edgeIsFill: walk.edgeIsFill,
			forMockGeneration: forMockGeneration,
			hasRoot: true,
			readsEveryRoot: true,
			nodeProperties: nodeProperties,
			builtTypes: builtTypes,
			childProperties: receives.childProperties,
			siblingOrderReceives: receives.siblingOrderReceives,
			rootLevelSiblingOrderReceives: nil,
			propertyFactsOfNodes: receives.propertyFactsOfNodes,
			ids: &ids,
		)
		positions = order.positions
		loops = order.loops
		filledHoleByEdge = walk.fillHoles.reduce(into: [:]) { $0[$1.edge] = $1.hole }
		recordFactsByRecord.tables = ids.returningTables()
		hasLibraryOrPublicMockRoot = roots.contains { $0.instantiable.generatesDependencyTree || forMockGeneration && $0.instantiable.generateMock == .public }
		orderColumns = OrderColumns(
			nodeProperties: nodeProperties,
			childProperties: receives.childProperties,
			receives: receives.siblingOrderReceives,
			facts: receives.propertyFactsOfNodes,
		)
	}

	/// A child of a declaration.
	struct Child {
		let declaration: Int
		/// The loop of builders the child is a member of, by the position of the loop's first member, or -1.
		let loop: Int32
		/// The place of a library call the child fills, `nil` for a child that is no fill.
		let filledHole: SeamSignature.Hole?
	}

	let graph: OrderedGraph<TypeFactsDeclaration>
	/// Whether the roots are mock roots.
	let forMockGeneration: Bool
	/// The declaration of each root, in the order given.
	let roots: [Int]
	/// The declarations as the fill judge reads them, made once from the same walk.
	let fillJudgeWorld: ModuleFillJudgeWorld

	/// The children of `declaration`, in the order it builds them.
	func children(of declaration: Int) -> [Child] {
		// The closure captures the positions alone: one that captured `self` would copy the whole table for each declaration.
		graph.edgeIndices(from: declaration)
			.sorted { [positions] in (positions[$0], $0) < (positions[$1], $1) }
			.map { Child(declaration: Int(graph.edgeTargets[$0]), loop: loops[$0], filledHole: filledHoleByEdge[Int32($0)]) }
	}

	/// The children of `declaration` in a library's own tree, in the order it builds them: those whose property `starts` names,
	/// which hold an open place of the library or lead to one, start after their siblings, in the order of their `Start`.
	func children(of declaration: Int, startingAfterSiblings starts: [Property: SiblingOrder.Start]) -> [Child] {
		let children = graph.edgeIndices(from: declaration).map { Child(declaration: Int(graph.edgeTargets[$0]), loop: -1, filledHole: filledHoleByEdge[Int32($0)]) }
		guard !starts.isEmpty else { return self.children(of: declaration) }
		let built = children.filter { $0.filledHole == nil }
		let order = SiblingOrder.order(
			of: siblings(of: built.map(\.declaration), startingAfterSiblings: starts),
			receives: orderColumns.receives.ofChildren(of: declaration),
			facts: orderColumns.facts,
		)
		var positionByChild = [Int](repeating: 0, count: built.count)
		for (position, child) in order.orderedIndices.enumerated() {
			positionByChild[child] = position
		}
		return order.orderedIndices.map { child in
			let loop = order.loopByChild[child]
			return Child(declaration: built[child].declaration, loop: loop < 0 ? -1 : Int32(positionByChild[loop]), filledHole: nil)
		} + children.filter { $0.filledHole != nil }
	}

	private func siblings(of declarations: [Int], startingAfterSiblings starts: [Property: SiblingOrder.Start]) -> [SiblingOrder.Child] {
		declarations.map { declaration in
			SiblingOrder.Child(
				of: declaration,
				in: graph,
				nodeProperties: orderColumns.nodeProperties,
				childProperties: orderColumns.childProperties,
				start: graph.nodes[declaration].property.flatMap { starts[$0] } ?? .withSiblings,
			)
		}
	}

	/// What decides the order in which a type binds its properties, whichever order it declares them in.
	struct OrderInEveryPropertyOrder {
		/// When a property starts, where it isn't with its siblings.
		var starts = [Property: SiblingOrder.Start]()
		/// The siblings that a property waits for.
		var waits = [Property: [Property]]()
		/// The siblings that a property receives only if available and never gets, since they need the property themselves.
		var leftNil = [Property: [Property]]()
	}

	/// The order of what `declaration` binds, as `children(of:startingAfterSiblings:)` sorts it, without what the declared order decides.
	func orderInEveryPropertyOrder(of declaration: Int, startingAfterSiblings starts: [Property: SiblingOrder.Start]) -> OrderInEveryPropertyOrder {
		let built = graph.edgeIndices(from: declaration).filter { filledHoleByEdge[Int32($0)] == nil }.map { Int(graph.edgeTargets[$0]) }
		let children = siblings(of: built, startingAfterSiblings: starts)
		let siblingGraph = SiblingOrder.siblingGraph(of: children, receives: orderColumns.receives.ofChildren(of: declaration), facts: orderColumns.facts)
		var order = OrderInEveryPropertyOrder(starts: starts)
		let leftNil = siblingGraph.receivesLeftNil.filter { $0.receiver != $0.sibling }
		// The builders of a loop are handed one another all the same.
		let handedInLoop = leftNil.isEmpty ? [] : SiblingOrder.loops(of: children, graph: siblingGraph, facts: orderColumns.facts).reboundByChild
		for pair in leftNil where !handedInLoop[pair.receiver].contains(pair.sibling) {
			if let receiver = graph.nodes[built[pair.receiver]].property, let sibling = graph.nodes[built[pair.sibling]].property {
				order.leftNil[receiver, default: []].append(sibling)
			}
		}
		// Which of the siblings that receive one another only if available gets `nil` can follow from the declared order. A sibling
		// never gets itself in any order.
		guard siblingGraph.receivesLeftNil.allSatisfy({ $0.receiver == $0.sibling }) else { return order }
		for (child, siblings) in zip(built, siblingGraph.dependencies) {
			if let property = graph.nodes[child].property {
				order.waits[property] = siblings.compactMap { graph.nodes[built[$0]].property }
			}
		}
		return order
	}

	/// For each declaration, the first that builds the same type for the same property, where a lazily instantiated property
	/// is the constant it stands for: a scope closes a cycle on either. Every other property stays a node for each of its
	/// declarations unless `joinsEveryBuild`.
	func declarationsByValue(joinsEveryBuild: Bool) -> [Int] {
		guard hasLibraryOrPublicMockRoot else { return Array(graph.nodes.indices) }
		return TypeFactsGraph.declarationsByValue(
			nodeProperties: orderColumns.nodeProperties,
			childProperties: orderColumns.childProperties,
			joinsEveryBuild: joinsEveryBuild,
			builtType: { graph.nodes[$0].scope.instantiable.concreteInstantiable },
		)
	}

	/// What the order of a declaration's children is made from, kept for the order a library's own tree builds them in.
	private struct OrderColumns {
		let nodeProperties: [Int32]
		let childProperties: [(instance: Int32, aliasFulfilling: Int32)]
		let receives: TypeFactsGraph.SiblingOrderReceives
		let facts: TypeFactsPropertyFacts
	}

	private let orderColumns: OrderColumns
	/// Whether a root is a library's or a public mock's.
	private let hasLibraryOrPublicMockRoot: Bool
	/// Each edge's position among its parent's, and its loop.
	private let positions: [Int32]
	private let loops: [Int32]
	/// The place each fill's edge fills, by the edge: asked by edge alone, never walked.
	private let filledHoleByEdge: [Int32: SeamSignature.Hole]
}
