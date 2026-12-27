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

extension DependencyTreeGenerator {
	/// Whether the tree `rootScope` roots can hold a label no one parameter of a builder function a lazy cycle closes on
	/// can pass (`UnpassableCycleLabel`), read from the scopes alone, once per scope, whatever the number of paths
	/// through them.
	///
	/// `CycleParameter.property(passing:requiredForms:)` finds a label unpassable only among the labels a scope between the function and one
	/// of its cycle-closing scopes declares, and only where the function's body receives the label in two or more
	/// forms: one form is always the parameter's, or the form the parameter was made optional from. Both the declaring
	/// scope and every receiver are scopes of the tree, so a tree none of whose declared labels its scopes receive in
	/// two forms holds no such label, and its generators, which a tree with a dense lazy cycle builds once per path,
	/// need not be built to learn that. An alias receives the property it is fulfilled by, as `ScopeGenerator.receives`
	/// counts it. The answer may be `true` for a tree that holds none: where no cycle
	/// closes around the declaration, or the forms are received on different branches.
	static func canHoldUnpassableCycleLabel(inTreeRootedAt rootScope: Scope) -> Bool {
		!labelsThatMayBeUnpassable(inTreesRootedAt: [rootScope]).isEmpty
	}

	/// The labels that make `canHoldUnpassableCycleLabel(inTreeRootedAt:)` `true` of the trees of `rootScopes` taken as one: every
	/// label that a scope of one of them declares and scopes of them receive in two or more forms. Each tree's own labels are
	/// among them, so where there is none, no tree holds one, and one walk answers for all the trees.
	/// - Parameter candidateLabels: The only labels asked about, or `nil` for every one.
	/// - Parameter step: The step that each scope the walk visits counts as work of (`GenerationWork`), or `nil`.
	static func labelsThatMayBeUnpassable(inTreesRootedAt rootScopes: [Scope], among candidateLabels: Set<String>? = nil, countingWorkAs step: GenerationWork.Step? = nil) -> Set<String> {
		var declaredLabels = Set<String>()
		var receivedFormsByLabel = [String: Set<Property>]()
		var visitedScopes = Set(rootScopes)
		var scopesToVisit = rootScopes
		func insert(receivedForm form: Property) {
			if candidateLabels?.contains(form.label) != false {
				receivedFormsByLabel[form.label, default: []].insert(form)
			}
		}
		while let scope = scopesToVisit.popLast() {
			declaredLabels.formUnion(candidateLabels?.intersection(scope.declaredLabels) ?? scope.declaredLabels)
			for dependency in scope.instantiable.dependencies {
				switch dependency.source {
				case .received:
					insert(receivedForm: dependency.property)
				case let .aliased(fulfillingProperty, _, _):
					insert(receivedForm: fulfillingProperty)
				case .instantiated,
				     .forwarded:
					break
				}
			}
			for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) where visitedScopes.insert(builtScope).inserted {
				scopesToVisit.append(builtScope)
			}
		}
		GenerationWork.record(visitedScopes.count, by: step)
		return declaredLabels.filter { (receivedFormsByLabel[$0]?.count ?? 0) > 1 }
	}

	/// `canHoldUnpassableCycleLabel(inTreeRootedAt:)` of the tree a mock root's promotion plan builds, read
	/// from its own declarations and the subtrees of the children it builds, folded once per map
	/// (`MockRootCycleSubtrees.CycleLabelReach`): the mock root's own labels and forms are inserted into its children's
	/// largest sets; the records of a lazy cycle share one subtree, the union of theirs. Each child read and each insert
	/// counts as `.promotingMockRoot`'s work. Only the map's candidate labels are inserted
	/// (`MockRootCycleSubtrees.candidateLabels`), so a root whose module receives no label in two forms inserts nothing.
	static func canHoldUnpassableCycleLabel(inMockTreeOf plan: MockRootPromotionPlan, rows: some PromotionRows) -> Bool {
		let children = plan.rootChildren(rows: rows)
		var ownDeclaredLabels = plan.rootRecord.declaredLabels
		for promotedChild in plan.promoted {
			ownDeclaredLabels.insert(promotedChild.property.label)
		}
		let ownReceivedForms = MockRootCycleSubtrees.CycleLabelReach.receivedForms(of: plan.instantiable)
		// Every child is a record of the map, which folds every record's subtree, a cycle's included.
		let childReaches = children.compactMap { rows.cycleSubtrees.subtree(of: $0.record)?.reach }
		GenerationWork.record(children.count, by: .promotingMockRoot)
		var inserted = 0
		let reach = MockRootCycleSubtrees.CycleLabelReach(ownDeclaredLabels: ownDeclaredLabels.sorted(), ownReceivedForms: ownReceivedForms, children: childReaches, keepingLabelsIn: rows.cycleSubtrees.candidateLabels, inserted: &inserted)
		GenerationWork.record(inserted, by: .promotingMockRoot)
		return reach.holdsUnpassableCycleLabel
	}
}
