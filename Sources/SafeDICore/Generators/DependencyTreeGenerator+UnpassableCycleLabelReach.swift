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
	/// `CycleParameter.parameters` finds a label unpassable only among the labels a scope between the function and one
	/// of its cycle-closing scopes declares, and only where the function's body receives the label in two or more
	/// forms: one form is always the parameter's, or the form the parameter was made optional from. Both the declaring
	/// scope and every receiver are scopes of the tree, so a tree none of whose declared labels its scopes receive in
	/// two forms holds no such label, and its generators, which a tree with a dense lazy cycle builds once per path,
	/// need not be built to learn that. An alias receives the property it is fulfilled by, as `ScopeGenerator.receives`
	/// counts it. The answer may be `true` for a tree that holds none: where no cycle
	/// closes around the declaration, or the forms are received on different branches.
	/// A walk that already visits each scope of the tree once reads them into an `UnpassableCycleLabelReach` instead
	/// (`MockRootTreeChecks`), so no tree is walked twice for it.
	static func canHoldUnpassableCycleLabel(inTreeRootedAt rootScope: Scope) -> Bool {
		var reach = UnpassableCycleLabelReach()
		var visitedScopes: Set<Scope> = [rootScope]
		var scopesToVisit = [rootScope]
		while let scope = scopesToVisit.popLast() {
			reach.read(scope)
			for builtScope in scope.propertiesToGenerate.compactMap(\.builtScope) where visitedScopes.insert(builtScope).inserted {
				scopesToVisit.append(builtScope)
			}
		}
		return reach.canHoldUnpassableCycleLabel
	}
}

/// What `DependencyTreeGenerator.canHoldUnpassableCycleLabel(inTreeRootedAt:)` reads of a tree's scopes: the labels they
/// declare and the forms they receive each label in, read once per scope by the walk that visits it.
///
/// Memory: the labels and received forms of one tree, while its walk runs; in `MockTreeCheckFacts`, only those of the
/// candidate labels, for as long as those facts live.
struct UnpassableCycleLabelReach {
	/// Reads one scope of the tree. The walk reads each scope once; reading one again changes nothing.
	/// - Parameters:
	///   - scope: The scope.
	///   - candidateLabels: The only labels to keep, where a fold keeps no other (`MockTreeCheckFacts.candidateLabels`);
	///     `nil` keeps every label.
	mutating func read(_ scope: Scope, keepingLabelsIn candidateLabels: Set<String>? = nil) {
		for label in scope.declaredLabels where candidateLabels?.contains(label) ?? true {
			declaredLabels.insert(label)
		}
		for (label, form) in Self.receivedForms(of: scope.instantiable) where candidateLabels?.contains(label) ?? true {
			receivedFormsByLabel[label, default: []].insert(form)
		}
	}

	/// Reads what `other` read.
	mutating func formUnion(_ other: UnpassableCycleLabelReach) {
		declaredLabels.formUnion(other.declaredLabels)
		receivedFormsByLabel.merge(other.receivedFormsByLabel) { $0.union($1) }
	}

	/// Each label `instantiable` receives with the form it receives it in: a receive's own property, and the property an
	/// alias is fulfilled by, as `ScopeGenerator.receives` counts it.
	static func receivedForms(of instantiable: Instantiable) -> [(label: String, form: Property)] {
		instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .received:
				(label: dependency.property.label, form: dependency.property)
			case let .aliased(fulfillingProperty, _, _):
				(label: fulfillingProperty.label, form: fulfillingProperty)
			case .instantiated,
			     .forwarded:
				nil
			}
		}
	}

	/// Whether a label some scope read declares is received in two or more forms by the scopes read.
	var canHoldUnpassableCycleLabel: Bool {
		declaredLabels.contains { (receivedFormsByLabel[$0]?.count ?? 0) > 1 }
	}

	private var declaredLabels = Set<String>()
	private var receivedFormsByLabel = [String: Set<Property>]()
}
