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

/// What `MockRootTreeChecks` reads of the tree each scope of a mock scope map builds, folded once for the map, when the
/// map is made (`DependencyTreeGenerator.MockScopes`), so that a mock root reads the facts of the scopes it builds rather
/// than walking each one's tree again: the trees of a module's mock roots share their scopes, and walking each root's
/// whole tree cost the sum of the trees' sizes, which grows faster than the roots do.
///
/// The scopes a map's scopes build, and the scopes their calls fill, are folded too, so every scope a mock root builds
/// beside the ones it makes itself has its facts here: its own children, built by the map's scope of its type, and the dependencies it promotes, which are
/// the map's scopes. A scope the fold did not meet is read and walked by the checks themselves, as the root is.
///
/// The scopes form cycles, so the facts are folded over their strongly connected components, each after the components
/// its scopes build: a component's facts are its scopes' own and every component they reach. Whether a call needs the
/// tree is read inside the fills of the calls too (`MockRootTreeChecks.callsThatNeedTree`), so it is folded a second time,
/// over the components the scopes form along the edges to what they build and to what their calls fill.
///
/// A label's received forms are kept only for the labels that can be unpassable at all: those received in two or more
/// forms across the map's scopes and the module's declarations, which every mock root's own dependencies are among
/// (`candidateLabels`). Of any other label every scope and every root receives one form, so no tree holds it in two.
///
/// Memory: one `MockRootTreeChecks.SubtreeFacts` and one flag per scope folded, the facts six flags and the candidate
/// labels its tree declares and receives, for as long as the mock scopes live: one module's mock generation. It may move
/// into the type facts (`TypeFactsGraph`) once their content split is done.
struct MockTreeCheckFacts {
	/// Folds the trees of `scopes`. A map whose mock roots read no scopes (`MockRootTreeChecks`' `readsScopes`) folds
	/// none, so that it costs nothing.
	/// - Parameters:
	///   - scopes: The map's scopes.
	///   - declarations: The module's declarations, whose dependencies a mock root's own are among.
	init(folding scopes: some Sequence<Scope>, declarations: some Sequence<Instantiable>) {
		// Every scope the map's scopes build or fill, what each builds, and the fills of its calls.
		var builtScopesByScope = [Scope: [Scope]]()
		var fillScopesByScope = [Scope: [Scope]]()
		var scopesToVisit = Array(Set(scopes))
		var foldedScopes = Set(scopesToVisit)
		while let scope = scopesToVisit.popLast() {
			let builtScopes = scope.propertiesToGenerate.compactMap(\.builtScope)
			builtScopesByScope[scope] = builtScopes
			for builtScope in builtScopes where foldedScopes.insert(builtScope).inserted {
				scopesToVisit.append(builtScope)
			}
			for case let .fill(_, fillScope) in scope.holeArguments {
				fillScopesByScope[scope, default: []].append(fillScope)
				if foldedScopes.insert(fillScope).inserted {
					scopesToVisit.append(fillScope)
				}
			}
		}
		GenerationWork.record(foldedScopes.count, by: .foldingMockTreeCheckFacts)

		var formsByLabel = [String: Set<Property>]()
		var instantiablesRead = foldedScopes.map(\.instantiable)
		instantiablesRead.append(contentsOf: declarations)
		for instantiable in instantiablesRead {
			for (label, form) in UnpassableCycleLabelReach.receivedForms(of: instantiable) {
				formsByLabel[label, default: []].insert(form)
			}
		}
		let candidateLabels = Set(formsByLabel.compactMap { label, forms in forms.count > 1 ? label : nil })

		var subtreeFactsByScope = [Scope: MockRootTreeChecks.SubtreeFacts]()
		// Each component after every component its scopes build.
		for component in DependencyTreeGenerator.stronglyConnectedComponents(of: Array(foldedScopes), edges: { builtScopesByScope[$0, default: []] }) {
			var facts = MockRootTreeChecks.SubtreeFacts()
			for scope in component {
				facts.formUnion(MockRootTreeChecks.SubtreeFacts(ownFactsOf: scope, keepingLabelsIn: candidateLabels))
				for builtScope in builtScopesByScope[scope, default: []] where !component.contains(builtScope) {
					facts.formUnion(subtreeFactsByScope[builtScope, default: MockRootTreeChecks.SubtreeFacts()])
				}
			}
			for scope in component {
				subtreeFactsByScope[scope] = facts
			}
		}
		// Whether a call needs the tree is read inside the fills too, so it is folded again along both edges: each
		// component after every component its scopes build or fill.
		var reachesCallNeedingTreeByScope = [Scope: Bool]()
		for component in DependencyTreeGenerator.stronglyConnectedComponents(of: Array(foldedScopes), edges: { builtScopesByScope[$0, default: []] + fillScopesByScope[$0, default: []] }) {
			var reachesCallNeedingTree = false
			for scope in component {
				reachesCallNeedingTree = reachesCallNeedingTree || MockRootTreeChecks.callNeedsTree(scope)
				for reachedScope in builtScopesByScope[scope, default: []] + fillScopesByScope[scope, default: []] where !component.contains(reachedScope) {
					reachesCallNeedingTree = reachesCallNeedingTree || reachesCallNeedingTreeByScope[reachedScope, default: false]
				}
			}
			for scope in component {
				reachesCallNeedingTreeByScope[scope] = reachesCallNeedingTree
				subtreeFactsByScope[scope]?.formUnion(callsThatNeedTree: reachesCallNeedingTree)
			}
		}
		self.candidateLabels = candidateLabels
		self.subtreeFactsByScope = subtreeFactsByScope
		self.reachesCallNeedingTreeByScope = reachesCallNeedingTreeByScope
	}

	/// The facts of the tree `scope` builds, `nil` for a scope the fold did not meet.
	func subtreeFacts(of scope: Scope) -> MockRootTreeChecks.SubtreeFacts? {
		subtreeFactsByScope[scope]
	}

	/// Whether a call of another module's public mock in the tree `scope` builds, or inside the fills of its calls, needs
	/// the tree (`MockRootTreeChecks.callNeedsTree(_:)`); `nil` for a scope the fold did not meet.
	func reachesCallNeedingTree(from scope: Scope) -> Bool? {
		reachesCallNeedingTreeByScope[scope]
	}

	/// The labels some scope or declaration receives in two or more forms, whose forms the folded facts keep.
	let candidateLabels: Set<String>

	private let subtreeFactsByScope: [Scope: MockRootTreeChecks.SubtreeFacts]

	private let reachesCallNeedingTreeByScope: [Scope: Bool]
}
