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
	/// Whether the tree of the world's root may hold a label no one parameter of a builder function a cycle closes on can
	/// pass (`UnpassableCycleLabel`), decided from the world alone, as
	/// `DependencyTreeGenerator.mayHaveUnpassableCycleLabel(inTreeOf:cache:)` decides it from a root's scopes.
	///
	/// Today's tree reports a label only at a function a cycle closes on: the label is declared by a declaration between
	/// the function and a declaration that calls it again, and the function's body receives it from above in two forms or
	/// more, since one form is always carried by a parameter of that form. A call that closes a cycle on a declaration of
	/// the same property is an edge of the world to a declaration on a cycle with it, so the function, the declaration
	/// between and the caller are in one strongly connected component of the world. So a world none of whose declarations
	/// on a cycle receives from above, in two forms, a label its component declares holds no such label, and the tree's
	/// walk can find nothing. Its answer may be `true` where the tree holds none: counting forms, rather than judging them
	/// as `CycleParameter.parameters` does, keeps it right where more forms make a label passable.
	///
	/// - A cycle the tree closes through twins, a value and a lazy wrapper of one label that cycle validation sees as one
	///   property (`twins`), has no edge back in the world, so the declarations between the two are on no cycle of it. A
	///   world with a twin answers `true`.
	/// - A loop of builders (`madeAgain`) closes no cycle in the tree: a scope closes one only where it repeats a
	///   declaration on its path of instantiations, while a loop member rebinds the builders it receives at the top of its
	///   function, which declares nothing between a function and a call of it. A member's body passes its mates' functions
	///   what they receive from its own scope, which no edge leads to, so a member counts the forms its mates' subtrees
	///   receive with its own.
	/// - What the world's received rows leave out of a fill, which no edge but a fill's reaches, is not judged here: a root
	///   whose tree holds a fill keeps its tree for its other checks (`MockRootTreeChecks.holdsCall`).
	///
	/// Linear in the world's declarations, their received rows and the members their loops make again.
	var mayHoldUnpassableCycleLabel: Bool {
		guard !twins.contains(where: { $0 >= 0 }) else { return true }
		let nodes = graph.nodes
		// The labels the declarations of each component on a cycle declare or forward.
		var declaredLabelsByComponent = [Int: Set<String>]()
		for index in nodes.indices where nodes[index].key.leaf == .none && graph.isOnCycle(index) {
			declaredLabelsByComponent[graph.component(of: index), default: []].formUnion(nodes[index].scope.declaredLabels)
		}
		for index in nodes.indices where nodes[index].key.leaf == .none && graph.isOnCycle(index) {
			let declaredLabels = declaredLabelsByComponent[graph.component(of: index), default: []]
			var receivedForms = Set(receives.received.columns(inRow: index))
			for mate in madeAgain?.targets(of: index) ?? [] {
				receivedForms.formUnion(receives.received.columns(inRow: Int(mate)))
			}
			var receivedLabels = Set<String>()
			for property in receivedForms where declaredLabels.contains(propertyTable[Int(property)].label) {
				guard receivedLabels.insert(propertyTable[Int(property)].label).inserted else { return true }
			}
		}
		return false
	}
}
