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
		var listByParts = TableByKey<Parts, Int>()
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
				listByParts.setValue(listByLoop[loop], for: parts)
			}
		}
		return PlacesByScope(lists: lists.map { $0.map { places[$0] } }, listByScope: loopByScope.map { listByLoop[$0] })
	}
}

/// What callers could build in place of a library type, on the ways to the type’s places: a way that leaves such a label out tells
/// the place of the tree that a way before told, which holds the same places only where the walk ended both trees alike.
struct SeamTreesOnWays {
	/// A way to a place, in the order the walk makes them.
	struct Way {
		/// The scope that holds the place.
		let scope: Int
		/// The first site of the place.
		let place: Int
		/// The labels the way tells of, or `nil` for every label.
		let labelsTold: Set<String>?
		/// The labels that it leaves out, or `nil` for all that it doesn’t tell of.
		let labelsLeftOut: Set<String>?
	}

	/// Notes the scopes on a route, root first, each with its level.
	mutating func enter(_ scopes: [Int], ofLevels levels: [Int]) {
		// The walk noted the scopes above one that it noted.
		var beneath: Int?
		for (scope, level) in zip(scopes, levels).reversed() {
			if let beneath {
				enteredByScope[beneath]?.parent = scope
			}
			guard enteredByScope[scope] == nil else { break }
			enteredByScope[scope] = Entered(level: level, parent: nil)
			beneath = scope
		}
	}

	/// Notes that some way to `place` lacks `property`, and that a caller could build it.
	mutating func tell(of property: Property, atPlace place: Int) {
		let label: Int
		if let known = numberByLabel[property.label] {
			label = known
		} else {
			label = labels.count
			numberByLabel[property.label] = label
			labels.append(property.label)
		}
		treesToldByPlace[place, default: [:]][label] = []
	}

	/// By the index of each of `ways` that leaves labels out, those of which it would name other places than the ways that tell of
	/// them.
	/// - Parameters:
	///   - declarations: What a level declares.
	///   - scopeBuilt: The scope that a property builds in a scope.
	func labelsOfOtherTrees(on ways: some Collection<Way>, in trees: SeamPlaceTrees, declarations: (Int) -> [SeamSignature.Places.Declaration], scopeBuilt: (Int, Property) -> Int?) -> [Int: Set<String>] {
		var numberByDeclaration = [Declared: Int]()
		var declaredByLevel = [Int: [(label: Int, property: Property, declaration: Int)]]()
		var builtByScope = [Int: [(label: Int, declaration: Int, scope: Int?)]]()
		// Two scopes of one declaration have one number, whichever is numbered first.
		for (scope, entered) in enteredByScope {
			let declared: [(label: Int, property: Property, declaration: Int)]
			if let known = declaredByLevel[entered.level] {
				declared = known
			} else {
				// Whether a place is handed a loop’s parameter is told by the way, so it hides nothing here.
				declared = GenerationWork.taking(declarations(entered.level), by: .listingPlacesInTrees).filter { !$0.isCycleParameter }.compactMap { declaration in
					guard let label = numberByLabel[declaration.field.property.label] else { return nil }
					let key = Declared(property: declaration.field.property, declaringType: declaration.field.declaringType)
					let number = numberByDeclaration[key] ?? numberByDeclaration.count
					numberByDeclaration[key] = number
					return (label, declaration.field.property, number)
				}
				declaredByLevel[entered.level] = declared
			}
			GenerationWork.record(declared.count, by: .listingPlacesInTrees)
			builtByScope[scope] = declared.map { ($0.label, $0.declaration, scopeBuilt(scope, $0.property)) }
		}
		// Which scopes are asked for, and in which order, says nothing of what their trees hold.
		let placesByScope = trees.placesByScope(of: Array(Set(builtByScope.values.joined().lazy.compactMap(\.scope))))
		var labelsBySite = [Int: Set<String>]()
		var treesToldByPlace = treesToldByPlace
		var route = Route()
		var treesByLabel = [[Tree]](repeating: [], count: labels.count)
		// The ways that tell of a label first, since one that leaves it out can come before another that tells it.
		for tells in [true, false] {
			for (index, way) in ways.enumerated() where tells || way.labelsLeftOut?.isEmpty != true {
				guard let treesTold = treesToldByPlace[way.place] else { continue }
				follow(&route, to: way.scope) { scope in
					for (label, _, _) in builtByScope[scope] ?? [] {
						treesByLabel[label].removeLast()
					}
				} entering: { scope in
					for (label, declaration, built) in builtByScope[scope] ?? [] {
						treesByLabel[label].append(Tree(declaration: declaration, list: built.map { placesByScope.listByScope[$0] } ?? SeamPlaceTrees.PlacesByScope.emptyList))
					}
				}
				if tells {
					let labelsTold = way.labelsTold.map { $0.compactMap { numberByLabel[$0] } } ?? Array(treesTold.keys)
					GenerationWork.record(labelsTold.count, by: .listingPlacesInTrees)
					for label in labelsTold {
						if let tree = treesByLabel[label].last, treesTold[label]?.contains(tree) == false {
							treesToldByPlace[way.place]?[label]?.append(tree)
						}
					}
				} else {
					GenerationWork.record(treesTold.count, by: .listingPlacesInTrees)
					for (label, treesOfLabel) in treesTold {
						guard let tree = treesByLabel[label].last,
						      treesOfLabel.contains(where: { $0.declaration == tree.declaration && $0.list != tree.list }) || !treesOfLabel.contains(tree),
						      way.labelsTold?.contains(labels[label]) != true,
						      way.labelsLeftOut?.contains(labels[label]) != false
						else { continue }
						labelsBySite[index, default: []].insert(labels[label])
					}
				}
			}
		}
		return labelsBySite
	}

	/// Leaves the scopes of `route` that aren’t on the way to `scope`, the last first, and enters the others.
	private func follow(_ route: inout Route, to scope: Int, leaving: (Int) -> Void, entering: (Int) -> Void) {
		var scopesEntered = [Int]()
		var above: Int? = scope
		while let next = above, !route.isOnRoute.contains(next) {
			scopesEntered.append(next)
			above = enteredByScope[next]?.parent
		}
		while let last = route.scopes.last, last != above {
			leaving(last)
			route.scopes.removeLast()
			route.isOnRoute.remove(last)
		}
		for scope in scopesEntered.reversed() {
			entering(scope)
			route.scopes.append(scope)
			route.isOnRoute.insert(scope)
		}
	}

	private struct Route {
		var scopes = [Int]()
		var isOnRoute = Set<Int>()
	}

	private struct Entered {
		let level: Int
		var parent: Int?
	}

	private struct Declared: Hashable {
		let property: Property
		let declaringType: TypeDescription
	}

	/// What a label builds in the nearest scope that declares it.
	private struct Tree: Equatable {
		let declaration: Int
		/// The list of the places beneath (`SeamPlaceTrees.PlacesByScope`).
		let list: Int
	}

	private var enteredByScope = [Int: Entered]()
	private var labels = [String]()
	private var numberByLabel = [String: Int]()
	/// By place, the labels, by number, of what some way to it lacks and a caller could build, each with no tree yet.
	private var treesToldByPlace = [Int: [Int: [Tree]]]()
}
