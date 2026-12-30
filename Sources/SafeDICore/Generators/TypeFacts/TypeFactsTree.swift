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

/// The part of a graph that one of its roots reaches, for a graph that holds the trees of several roots side by side
/// (`TypeFactsDeclaration.Key.tree`), or of one, or of several roots that share what they build alike (`TypeFactsForms`).
///
/// A reader of one tree walks these IDs and never every ID of the graph, so that reading each tree of a graph once costs
/// what the trees hold. The IDs are the graph's own, which its facts are read by.
struct TypeFactsTree: Sendable {
	/// The variant of the tree's root.
	let rootVariant: VariantID
	let declarations: TypeFactsTreeIDs
	let variants: TypeFactsTreeIDs
	/// The calls of the tree's variants, by their position among every variant's calls (`TypeFactsVariants.callOffset(of:)`).
	let calls: TypeFactsTreeIDs
	/// The fills of the tree's calls, as indices into `TypeFactsGraph.fills`.
	let fills: TypeFactsTreeIDs
	/// What follows from the way this root's tree reaches its variants, `nil` where no other root's tree holds them, so
	/// that the world's facts are this tree's.
	fileprivate let ofSharedVariants: FactsOfSharedVariants?

	/// The facts of the edges from `declaration`, one of the tree's, as the tree's root builds its children: their order
	/// and their loops (`TypeFactsEdge.buildPosition`, `TypeFactsEdge.loop`) follow from where a root enters a cycle, so
	/// what reads either for one root asks its tree. Roots that build a declaration's children in two orders share no
	/// declaration of it (`TypeFactsForms`), so these are `world`'s.
	func edgeFacts(from declaration: DeclarationID, in world: TypeFactsGraph) -> TypeFactsNodeEdges {
		world.edgeFacts(from: declaration)
	}

	/// Whether a call of this tree that closes a cycle on `variant`, one of the tree's, makes its function `@Sendable`
	/// (`TypeFactsGraph.closingCallSendableMarks(of:rootVariants:)`).
	func isMadeSendableByClosingCall(_ variant: VariantID, in world: TypeFactsGraph) -> Bool {
		if let ofSharedVariants {
			ofSharedVariants.madeSendableByClosingCall.map { $0[variants.position(of: Int(variant))] } ?? false
		} else {
			world.isMadeSendableByClosingCall(variant)
		}
	}

	/// The set of members `variant`, one of the tree's, makes again (`TypeFactsVariants.madeAgainSet(of:)`): that of the
	/// edge that first called it in this tree.
	func madeAgainSet(of variant: VariantID, in world: TypeFactsGraph) -> Int32 {
		ofSharedVariants?.madeAgainSets[variants.position(of: Int(variant))] ?? world.variants.madeAgainSet(of: Int(variant))
	}

	/// By position among the tree's variants.
	fileprivate struct FactsOfSharedVariants {
		/// `nil` where the tree opens no `@Sendable` function, so that no call makes one.
		let madeSendableByClosingCall: [Bool]?
		let madeAgainSets: [Int32]
	}
}

/// The IDs of one kind a tree holds, each once, in the order the tree's walk finds them.
struct TypeFactsTreeIDs: Sendable, RandomAccessCollection {
	/// Consecutive IDs.
	init(_ ids: Range<Int>) {
		self.ids = .consecutive(ids)
	}

	/// The IDs `ids` lists, each once.
	init(listing ids: [Int32]) {
		var positions = [Int32: Int32](minimumCapacity: ids.count)
		for (position, id) in ids.enumerated() {
			positions[id] = Int32(position)
		}
		self.ids = .listed(ids, positions: positions)
	}

	var startIndex: Int {
		0
	}

	var endIndex: Int {
		switch ids {
		case let .consecutive(ids):
			ids.count
		case let .listed(ids, _):
			ids.count
		}
	}

	/// The ID at `position`.
	subscript(position: Int) -> Int32 {
		switch ids {
		case let .consecutive(ids):
			Int32(ids.lowerBound + position)
		case let .listed(ids, _):
			ids[position]
		}
	}

	/// Whether `id` is one of the tree's, without a walk over them. Its name isn't `contains`, which a sequence has already: a
	/// caller would compile without this function too, and then walk every ID of the tree.
	func holds(_ id: Int32) -> Bool {
		switch ids {
		case let .consecutive(ids):
			ids.contains(Int(id))
		case let .listed(_, positions):
			positions[id] != nil
		}
	}

	/// The position of `id`, one of the tree's, among them.
	func position(of id: Int) -> Int {
		switch ids {
		case let .consecutive(ids):
			id - ids.lowerBound
		case let .listed(ids, positions):
			Int(positions[Int32(id)] ?? Int32(ids.count))
		}
	}

	private enum IDs {
		case consecutive(Range<Int>)
		case listed([Int32], positions: [Int32: Int32])
	}

	private let ids: IDs
}

/// A value for each ID of one kind a tree holds, read by the ID.
struct TypeFactsTreeColumn<Element> {
	init(repeating element: Element, for ids: TypeFactsTreeIDs) {
		self.ids = ids
		elements = Array(repeating: element, count: ids.count)
	}

	private let ids: TypeFactsTreeIDs
	private var elements: [Element]

	subscript(id: Int) -> Element {
		get { elements[ids.position(of: id)] }
		_modify { yield &elements[ids.position(of: id)] }
	}
}

extension TypeFactsTreeColumn: Sendable where Element: Sendable {}

extension TypeFactsGraph {
	/// The tree of the root at `index` among the roots the graph was built from its walk of. Each root's walk finds its
	/// declarations, and its worklist its variants, before the next root's, so a tree's IDs of each kind are consecutive.
	func tree(ofRoot index: Int) -> TypeFactsTree {
		let roots = graph.rootNodes
		let rootVariants = variants.rootVariants
		let isLast = index + 1 == roots.count
		let declarations = roots[index]..<(isLast ? graph.nodes.count : roots[index + 1])
		let variantIDs = Int(rootVariants[index])..<(isLast ? variantCount : Int(rootVariants[index + 1]))
		return TypeFactsTree(
			rootVariant: rootVariants[index],
			declarations: TypeFactsTreeIDs(declarations),
			variants: TypeFactsTreeIDs(variantIDs),
			calls: TypeFactsTreeIDs(variants.callOffset(of: variantIDs.lowerBound)..<variants.callOffset(of: variantIDs.upperBound)),
			fills: TypeFactsTreeIDs(fillIndices(ofEdgesIn: graph.edgeOffset(of: declarations.lowerBound)..<graph.edgeOffset(of: declarations.upperBound))),
			ofSharedVariants: nil,
		)
	}

	/// The tree of each root of `forms`, whose joined walk the graph was built from: the declarations the root's own walk
	/// finds, and the variants its calls reach. Each costs what it holds, never what the graph does.
	func trees(ofRootsOf forms: TypeFactsForms) -> [TypeFactsTree] {
		var oneFunctionGroupByVariant = [VariantID: Int]()
		for (group, members) in oneFunctionGroups.enumerated() {
			for member in members {
				oneFunctionGroupByVariant[VariantID(member)] = group
			}
		}
		// Found once for all the trees, which share the loops, where some tree has a mark to find.
		let edgeOpens = edgeFacts.map(\.opens)
		let closingCalls = !edgeOpens.contains(where: \.isSendable) ? nil : ClosingCalls(of: variants, in: graph, edgeOpens: edgeOpens, cycleIDs: cycleIDs, oneFunctionGroups: [])
		let loopEntries = closingCalls.map { (calls: $0, entersLoopWithSendableWay: Self.callsEnteringLoops(of: $0)) }
		return variants.rootVariants.enumerated().map { index, rootVariant in
			tree(
				from: rootVariant,
				declarations: forms.declarations(ofRoot: index).map { Int32(graph.index(of: $0) ?? 0) },
				oneFunctionGroupByVariant: oneFunctionGroupByVariant,
				loopEntries: loopEntries,
			)
		}
	}

	/// - Parameter loopEntries: The calls of the world, and by call `callsEnteringLoops(of:)`; `nil` where no call opens a
	///   `@Sendable` function.
	private func tree(from rootVariant: VariantID, declarations: [Int32], oneFunctionGroupByVariant: [VariantID: Int], loopEntries: (calls: ClosingCalls, entersLoopWithSendableWay: [Bool])?) -> TypeFactsTree {
		// The variants in the order a walk level by level first calls them, each with the set of the edge that calls it.
		var variantIDs = [rootVariant]
		var madeAgainSets: [Int32] = [0]
		var isFound: Set = [rootVariant]
		var calls = [Int32]()
		func find(_ variant: VariantID, makingAgain set: Int32) {
			guard isFound.insert(variant).inserted else { return }
			variantIDs.append(variant)
			madeAgainSets.append(set)
		}
		var position = 0
		while position < variantIDs.count {
			let variant = Int(variantIDs[position])
			let ownSet = madeAgainSets[position]
			position += 1
			calls.append(contentsOf: (variants.callOffset(of: variant)..<variants.callOffset(of: variant + 1)).map(Int32.init))
			let edgeOffset = graph.edgeOffset(of: Int(variants.node(of: variant)))
			for (index, callee) in variants.callees(of: variant).enumerated() {
				find(callee, makingAgain: madeAgain?.set(ofEdge: edgeOffset + index) ?? 0)
			}
			if let madeAgain {
				for (parentEdge, callee) in zip(madeAgain.parentEdges(ofSet: ownSet), variants.madeAgainCallees(of: variant)) {
					find(callee, makingAgain: madeAgain.set(ofEdge: Int(parentEdge)))
				}
			}
		}
		GenerationWork.record(declarations.count + calls.count, by: .listingTreesOfPublicMocks)
		func tree(_ madeSendableByClosingCall: [Bool]?) -> TypeFactsTree {
			TypeFactsTree(
				rootVariant: rootVariant,
				declarations: TypeFactsTreeIDs(listing: declarations),
				variants: TypeFactsTreeIDs(listing: variantIDs),
				calls: TypeFactsTreeIDs(listing: calls),
				fills: TypeFactsTreeIDs(listing: declarations.flatMap { fillIndices(ofEdgesIn: graph.edgeIndices(from: Int($0))).map(Int32.init) }),
				ofSharedVariants: TypeFactsTree.FactsOfSharedVariants(madeSendableByClosingCall: madeSendableByClosingCall, madeAgainSets: madeAgainSets),
			)
		}
		let unmarked = tree(nil)
		guard let loopEntries, declarations.contains(where: { edgeFacts(from: $0).contains(where: \.opens.isSendable) }) else { return unmarked }
		let closingCalls = ClosingCalls(of: unmarked, in: self, oneFunctionGroupByVariant: oneFunctionGroupByVariant)
		return tree(Self.closingCallSendableMarks(
			of: closingCalls,
			rootVariants: [0],
			entersLoopWithSendableWay: variantIDs.flatMap { loopEntries.entersLoopWithSendableWay[loopEntries.calls.positions(ofCallsBy: Int($0))] },
		).marks)
	}
}
