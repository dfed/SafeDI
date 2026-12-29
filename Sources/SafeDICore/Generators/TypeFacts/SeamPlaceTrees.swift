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

/// The scopes that a library type's walk made (`SeamSiteWalk.ownSites(of:view:walk:seamType:seamModule:)`), each with the
/// places it holds itself and the scopes it builds, and from them the places in each scope's tree.
struct SeamPlaceTrees {
	struct Scope {
		var own = [SeamSignature.Hole.Site]()
		var children = [(edge: Int32, scope: Int)]()
	}

	/// What a scope's list is joined from.
	private struct Parts: Hashable {
		/// The numbers of the scope's own places.
		let own: [Int]
		/// The lists of the scopes it builds, each once.
		let listsBuilt: [Int]
	}

	/// The scopes in the order the walk entered them, the root first.
	var scopes = [Scope()]

	/// The places in the trees of scopes, each list held once.
	struct PlacesByScope {
		/// The list of a scope that wasn't asked for, or whose tree holds no place.
		static let emptyList = 0

		/// Each list, the empty one first.
		let lists: [[SeamSignature.Hole.Site]]
		/// The list of each scope, by its position among `lists`.
		let listByScope: [Int]
	}

	/// The places in the tree of each of `scopesAskedFor` and of the scopes in their trees, by scope, each once: the scope's own,
	/// then those of what it builds, the last edge first. Scopes that build one another in a loop hold the same places, which
	/// they list by scope. The list of any other scope is empty.
	///
	/// Each tree's list is joined from the lists of the scopes it builds, never by a walk through its tree. Trees with the same
	/// places in one order share one list, which the ways to a place are compared by (`Hole.joining(telling:)`) without a look
	/// at its places.
	func placesByScope(of scopesAskedFor: [Int]) -> PlacesByScope {
		var isInTreeAskedFor = [Bool](repeating: false, count: scopes.count)
		var scopesToFollow = scopesAskedFor
		while let scope = scopesToFollow.popLast() {
			guard !isInTreeAskedFor[scope] else { continue }
			isInTreeAskedFor[scope] = true
			scopesToFollow += scopes[scope].children.map(\.scope)
		}
		var places = [SeamSignature.Hole.Site]()
		var numberByPlace = [SeamSignature.Hole.Site: Int]()
		// Each place is hashed once, then told apart by its number.
		let ownNumbers = scopes.enumerated().map { index, scope -> [Int] in
			guard isInTreeAskedFor[index] else { return [] }
			return scope.own.map { place in
				if let number = numberByPlace[place] {
					return number
				} else {
					numberByPlace[place] = places.count
					places.append(place)
					return places.count - 1
				}
			}
		}
		let loopByScope = ScopeGenerator.stronglyConnectedComponents(of: scopes.enumerated().map { index, scope in isInTreeAskedFor[index] ? Set(scope.children.map(\.scope)) : [] })
		var scopesByLoop = [[Int]](repeating: [], count: scopes.count)
		for (scope, loop) in loopByScope.enumerated() {
			scopesByLoop[loop].append(scope)
		}
		var lists = [[Int]()]
		var listByNumbers = [[Int](): 0]
		var listByParts = [Parts: Int]()
		var listByLoop = [Int](repeating: 0, count: scopes.count)
		// A loop comes after all that it builds.
		for (loop, scopesOfLoop) in scopesByLoop.enumerated() where scopesOfLoop.allSatisfy({ isInTreeAskedFor[$0] }) {
			let own = scopesOfLoop.flatMap { ownNumbers[$0] }
			var foundLists = Set([0])
			let listsBuilt = scopesOfLoop.flatMap { scope in
				GenerationWork.taking(scopes[scope].children, by: .listingPlacesInTrees).sorted { $0.edge < $1.edge }.reversed().compactMap { child in
					let loopBuilt = loopByScope[child.scope]
					return loopBuilt != loop && foundLists.insert(listByLoop[loopBuilt]).inserted ? listByLoop[loopBuilt] : nil
				}
			}
			let parts = Parts(own: own, listsBuilt: listsBuilt)
			if own.isEmpty, listsBuilt.count < 2 {
				listByLoop[loop] = listsBuilt.first ?? 0
			} else if let list = listByParts[parts] {
				listByLoop[loop] = list
			} else {
				let numbers = GenerationWork.taking(own + listsBuilt.flatMap { lists[$0] }, by: .listingPlacesInTrees).uniqued()
				if let list = listByNumbers[numbers] {
					listByLoop[loop] = list
				} else {
					listByNumbers[numbers] = lists.count
					listByLoop[loop] = lists.count
					lists.append(numbers)
				}
				listByParts[parts] = listByLoop[loop]
			}
		}
		return PlacesByScope(lists: lists.map { $0.map { places[$0] } }, listByScope: loopByScope.map { listByLoop[$0] })
	}
}
