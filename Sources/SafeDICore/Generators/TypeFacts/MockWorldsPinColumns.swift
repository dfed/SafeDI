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

	/// A label and the properties one required receive of it reads, which a pin's walk meets. A struct, never a tuple, in
	/// the arrays a mock world's top graph keeps for its frontiers (`TypeFactsGraph.FrontierOnlyIfAvailable` says why).
	struct RequiredSet: Sendable {
		let label: String
		let propertiesRead: Set<Property>
	}

	/// Each declaration's sets beneath it, as sorted keys.
	private let beneathByNode: [[Int64]]
	/// The labels by ID, in the order the fold interned them.
	private let labels: [String]
	/// The sets of properties read by ID, in the order the fold interned them.
	private let sets: [Set<Property>]

}
