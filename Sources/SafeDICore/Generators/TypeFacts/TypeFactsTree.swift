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
/// (`TypeFactsDeclaration.Key.tree`), or of one.
///
/// A reader of one tree walks these IDs and never every ID of the graph, so that reading each tree of a graph once costs
/// what the graph holds. The IDs are the graph's own, which its facts are read by.
struct TypeFactsTree: Sendable {
	/// The variant of the tree's root.
	let rootVariant: VariantID
	let declarations: TypeFactsTreeIDs
	let variants: TypeFactsTreeIDs
	/// The calls of the tree's variants, by their position among every variant's calls (`TypeFactsVariants.callOffset(of:)`).
	let calls: TypeFactsTreeIDs
	/// The fills of the tree's calls, as indices into `TypeFactsGraph.fills`.
	let fills: TypeFactsTreeIDs

	/// The facts of the edges from `declaration`, one of the tree's, as the tree's root builds its children: their order
	/// and their loops (`TypeFactsEdge.buildPosition`, `TypeFactsEdge.loop`) follow from where a root enters a cycle, so
	/// what reads either for one root asks its tree. A root's declarations are its own, so these are `world`'s.
	func edgeFacts(from declaration: DeclarationID, in world: TypeFactsGraph) -> TypeFactsNodeEdges {
		world.edgeFacts(from: declaration)
	}
}

/// The IDs of one kind a tree holds, ascending.
struct TypeFactsTreeIDs: Sendable {
	/// The IDs, in order.
	let ids: Range<Int32>

	init(_ ids: Range<Int>) {
		self.ids = Int32(ids.lowerBound)..<Int32(ids.upperBound)
	}

	var count: Int {
		ids.count
	}

	/// The position of `id`, one of the tree's, among them.
	func position(of id: Int) -> Int {
		id - Int(ids.lowerBound)
	}

	/// The ID at `position`.
	func id(at position: Int) -> Int32 {
		ids.lowerBound + Int32(position)
	}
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
		let seedVariants = variants.seedVariants
		let isLast = index + 1 == roots.count
		let declarations = roots[index]..<(isLast ? graph.nodes.count : roots[index + 1])
		let variantIDs = Int(seedVariants[index])..<(isLast ? variantCount : Int(seedVariants[index + 1]))
		return TypeFactsTree(
			rootVariant: seedVariants[index],
			declarations: TypeFactsTreeIDs(declarations),
			variants: TypeFactsTreeIDs(variantIDs),
			calls: TypeFactsTreeIDs(variants.callOffset(of: variantIDs.lowerBound)..<variants.callOffset(of: variantIDs.upperBound)),
			fills: TypeFactsTreeIDs(fillIndices(ofEdgesIn: graph.edgeOffset(of: declarations.lowerBound)..<graph.edgeOffset(of: declarations.upperBound))),
		)
	}
}
