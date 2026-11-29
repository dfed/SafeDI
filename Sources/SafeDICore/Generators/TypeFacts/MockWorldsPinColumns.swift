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

/// The mock worlds' pin columns: what a world's pins (`TypeFactsMockRootPins`) would meet beneath each declaration of
/// the mock worlds' shared graph (`MockWorldsSharedGraph`), folded once per module rather than walked again by every
/// world that reaches the declaration. A world's top graph holds each shared declaration it reaches as a leaf, its
/// frontier, so the walk that finds a receive pinned wherever its type is built, which looks beneath the receiving type
/// down to a declaration of the label, stops there; the column hands it the sets it would have met.
///
/// No declaration of the shared graph receives only if available a label some world may pin (`MockWorldsTable`), so
/// every receive a pin judges is a top declaration's, and the shared graph adds only required receives that judge them.
/// For a declaration `n` and a label `L`, the sets within `n`'s subtree are those of `n`'s own required receives of
/// `L`, and, where `n` declares no `L`, those within each child's subtree; the sets beneath `n` are those within its
/// children's subtrees, which the walk takes at a frontier it enters. A declaration's sets are folded after its
/// children's: a component's number is lower than that of every other component that reaches it, and the shared graph
/// lies on no cycle (`MockWorldsTable`), so each component is one declaration.
///
/// Each set is a pair of a label and a set of properties read, each interned in fold order, the pair kept as one key
/// in a sorted array, so no order of a `Set` or a `Dictionary` reaches what a world reads. Built once per module, on one
/// task, over the build of the shared graph for its rows (`MockWorldsSharedGraph`), which it reads alone, and handed to
/// each top graph with a frontier's rows (`MockWorldsSharedGraph.FrontierRows.requiredSetsBeneath`). It holds two sorted
/// arrays per shared declaration and the interned labels and sets, and dies with the shared graph's initializer; each top
/// graph keeps the sets of its own frontiers.
struct MockWorldsPinColumns: Sendable {
	/// - Parameter shared: The mock worlds' shared graph.
	init(shared: TypeFactsGraph) {
		let graph = shared.graph
		let nodes = graph.nodes
		var labels = TypeFactsInterner<String>()
		var sets = TypeFactsInterner<Set<Property>>()
		// Each declaration's own required receives as keys, by ID, in node order; then the labels each declares, of those
		// some required receive names, since a key of no other label meets the declaration.
		let ownByNode = nodes.map { node in
			let required = node.key.leaf == .none ? DependencyTreeGenerator.propertiesReadByRequiredReceivesFromAbove(of: node.scope.instantiable, publicMockCall: node.scope.publicMockCall) : []
			return Self.sortedUnique(required.map { Self.key(label: labels.id(of: $0.label), set: sets.id(of: $0.propertiesRead)) })
		}
		let declaredByNode = nodes.map { node in
			node.key.leaf == .none ? DependencyTreeGenerator.labelsDeclared(by: node.scope).compactMap(labels.existingID(of:)).sorted() : []
		}

		var nodesByComponent = [[Int]](repeating: [], count: graph.componentCount)
		for node in nodes.indices {
			nodesByComponent[graph.component(of: node)].append(node)
		}
		var withinByNode = [[Int64]](repeating: [], count: nodes.count)
		var beneathByNode = [[Int64]](repeating: [], count: nodes.count)
		var entriesWritten = 0
		for node in nodesByComponent.joined() {
			// The children a pin's walk enters: no fill and no leaf, as `TypeFactsMockRootPins` enters them.
			let offset = graph.edgeOffset(of: node)
			var beneath = [Int64]()
			for (index, target) in graph.edges(from: node).enumerated() where !shared.edgeFacts[offset + index].isFill && nodes[Int(target)].key.leaf == .none {
				beneath.append(contentsOf: withinByNode[Int(target)])
			}
			beneath = Self.sortedUnique(beneath)
			let declared = declaredByNode[node]
			var within = ownByNode[node]
			for key in beneath where !declared.contains(Self.label(of: key)) {
				within.append(key)
			}
			within = Self.sortedUnique(within)
			entriesWritten += beneath.count + within.count
			beneathByNode[node] = beneath
			withinByNode[node] = within
		}
		GenerationWork.record(entriesWritten, by: .foldingMockRootPinColumns)
		self.beneathByNode = beneathByNode
		self.labels = labels.values
		self.sets = sets.values
	}

	/// A label and the properties one required receive of it reads, which a pin's walk meets. A struct, never a tuple, in
	/// the arrays a mock world's top graph keeps for its frontiers (`TypeFactsGraph.FrontierOnlyIfAvailable` says why).
	struct RequiredSet: Sendable {
		let label: String
		let propertiesRead: Set<Property>
	}

	/// The labels and read sets of the required receives beneath the shared graph's declaration at `sharedNode`, in key
	/// order: what a pin's walk meets beneath that declaration, down to a declaration of each label.
	func requiredSetsBeneath(sharedNode: Int) -> [RequiredSet] {
		beneathByNode[sharedNode].map { key in
			RequiredSet(label: labels[Int(Self.label(of: key))], propertiesRead: sets[Int(key & 0xFFFFFFFF)])
		}
	}

	/// Each declaration's sets beneath it, as sorted keys.
	private let beneathByNode: [[Int64]]
	/// The labels by ID, in the order the fold interned them.
	private let labels: [String]
	/// The sets of properties read by ID, in the order the fold interned them.
	private let sets: [Set<Property>]

	private static func key(label: Int32, set: Int32) -> Int64 {
		Int64(label) << 32 | Int64(set)
	}

	private static func label(of key: Int64) -> Int32 {
		Int32(key >> 32)
	}

	private static func sortedUnique(_ keys: [Int64]) -> [Int64] {
		var unique = [Int64]()
		for key in keys.sorted() where unique.last != key {
			unique.append(key)
		}
		return unique
	}
}
