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

/// The names `mock()`'s parameters are chosen from (`ScopeGenerator.treeNames(of:readsFills:)`, read without fills), read
/// from the per-type world of a mock root (`TypeFactsGraph`) rather than from its generator tree: each declaration is
/// visited at most once per inside-`@Sendable` state, never once per path. Only a test compares it with the tree's names
/// (`MockTreeNamesObservation`); `mock()` still reads the tree's.
///
/// The world's sibling order (`TypeFactsEdge.buildPosition`) is the order the tree generates each declaration's children
/// in. The tree is the world unfolded along its built edges from the root, each path cut where it would repeat a
/// declaration on it: a node whose declaration is an ancestor's closes a cycle (`isPropertyCycle`), refers to that
/// ancestor's builder function, and builds nothing. So every path of the tree is a path of the world that repeats no
/// declaration, and every such path is a path of the tree. A declaration whose cycle identity another shares (`twins`)
/// is closed on by the tree where the world holds no edge back, so beneath it the tree builds less than the world: the
/// labels and builder function names it leaves out are its twin's type's, which the tree builds beneath the other twin,
/// and a root that holds one is refused where a name reads beneath it (`Refusal.twin`). Field by field:
/// - Which declarations the tree builds: those the root reaches, since the shortest path to one repeats nothing.
///   `builderFunctionNames` and `namesDeclaredInBuilderFunctions` are what the built declarations and the closers
///   declare, and a closer repeats a built declaration, so each is one visit per reached declaration.
/// - "First met in a walk of the tree in generation order" (the uncovered dependencies, and the `nil`-bound ones outside
///   every `@Sendable` function) is the order a depth-first walk in generation order with a visited set first visits each
///   declaration: the tree's walk meets a declaration again either as a closer, which the walk skips as visited, or
///   beneath a declaration already visited, whose subtree's first meetings are behind it.
/// - Inside a `@Sendable` builder function: a walk of (declaration, inside-`@Sendable`) states gives the states some
///   path of the world reaches. Where no `Sendable` wrapper is on a cycle, a path that reaches a state reaches it
///   without repeating a declaration (cutting a repeated stretch removes no `Sendable` edge, which would be on a cycle),
///   and a builder function is `@Sendable` exactly where its wrapper is (a closer can make one `@Sendable` only from
///   inside a `@Sendable` function on its cycle). A component every cycle of which passes a `Sendable` wrapper is
///   `@Sendable` from the first of its declarations a path builds on: the path holds no other declaration of the
///   component, so the tree builds a cycle from that declaration back to it, which passes a `Sendable` wrapper, and the
///   closer that ends it makes that declaration's builder function `@Sendable` (`ScopeGenerator.buildsInSendableFunction`).
///   So every declaration of such a component is reached inside a `@Sendable` function, on every path. On a component that
///   holds a `Sendable` wrapper and also a cycle that passes none, whether the first of its declarations a path builds is
///   `@Sendable` depends on that path, and a closer can only add `@Sendable` functions, so a state the walk reaches inside
///   one is inside on the tree too. Only a state outside one on such a component, or beneath one, is uncertain, and the
///   root is refused (`sendableCycle`) where such a state's declaration reads whether it is inside one.
/// - Hidden by a builder function around its creator: whether a path from the root through a declaration of the label
///   to the creator repeats nothing. Through a declaration on no cycle every path does, so a fold over the components
///   in topological order hands each such declaration's labels to every declaration it reaches. Through one on a
///   cycle the world bounds it: from above, the declaration reaches the creator without passing a declaration that
///   dominates it (every path from the root to it passes those); from below, a path shown to repeat nothing (the walk's
///   first path to the declaration, then any path on from it that avoids that path; or the path on to the creator, and a
///   path from the root to the declaration that avoids it). The bounds differing is refused (`hiddenOnCycle`).
/// - The types that create a dependency, in the order of their creators' paths sorted by declaration index, then
///   generation index, are the order a depth-first walk in that order with a visited set first visits each creator, by
///   the argument for first meetings.
///
/// Each walk visits a declaration a bounded number of times, but the bounds for a declaration on a cycle, which walk
/// the declarations once for each declaration of an uncovered label on a cycle and each creator it reaches.
///
/// It refuses a root it cannot answer exactly (`Refusal`).
enum MockTreeNamesFromWorld {

	/// The children a declaration's type builds, in generation order: those that build a type, each property once, and
	/// those instantiated only if available that nothing fulfills, which bind `nil`.
	private struct Children {
		/// Each built child's declaration, its property, and its position among its parent's children: its declaration
		/// index in the parent's dependencies (`Int.max` for one the mock promotes), then its generation index.
		var built = [(declaration: DeclarationID, property: Property, declarationIndex: Int, generationIndex: Int32)]()
		var unavailable = [Property]()
		/// The sites: the properties of holes, which a builder `mock()` takes binds, and of the children bound to `nil`, in
		/// generation order (`MockTreeNames.rootHoleSiteProperties` at the root). Nothing beneath a hole is built.
		var sites = [Property]()
		/// The labels of every child property, built, a hole's site, or bound to `nil`.
		var labels = Set<String>()
	}

	/// The children `declaration`, whose type declares `dependencies`, builds in `world`, as the tree generates them.
	private static func children(of declaration: DeclarationID, declaredBy dependencies: [Dependency], in world: TypeFactsGraph) -> Children {
		var candidates = [(declaration: DeclarationID, property: Property, generationIndex: Int32, isUnavailable: Bool, isHole: Bool)]()
		// A fill is no child of the call that passes it: the call is a leaf of the tree's names, and its fills' trees are
		// read apart (`fillTreeNames(of:in:visits:declarationVisits:)`).
		for edge in world.edgeFacts(from: declaration) where !edge.isFill {
			guard world.kind(of: edge.child) != .alias, let property = world.property(of: edge.child) else { continue }
			candidates.append((edge.child, property, edge.buildPosition, world.scope(of: edge.child).isUnavailableDependency, world.kind(of: edge.child) == .hole))
		}
		candidates.sort { $0.generationIndex < $1.generationIndex }
		var result = Children()
		var listed = Set<Property>()
		// A child that lists a property a sibling before it lists is never built (`orderedPropertiesToGenerate`).
		for candidate in candidates where listed.insert(candidate.property).inserted {
			result.labels.insert(candidate.property.label)
			if candidate.isHole {
				result.sites.append(candidate.property)
			} else if candidate.isUnavailable {
				result.unavailable.append(candidate.property)
				result.sites.append(candidate.property)
			} else {
				result.built.append((
					declaration: candidate.declaration,
					property: candidate.property,
					declarationIndex: dependencies.firstIndex { $0.property.label == candidate.property.label } ?? Int.max,
					generationIndex: candidate.generationIndex,
				))
			}
		}
		return result
	}

	/// The immediate dominator of each node of a graph given by `successors` from `root`, -1 for one `root` does not reach
	/// (`root`'s is itself).
	static func immediateDominators(count: Int, root: Int, successors: [[Int]]) -> [Int] {
		var postorderNumber = [Int](repeating: -1, count: count)
		var postorder = [Int]()
		var isVisited = [Bool](repeating: false, count: count)
		var predecessors = [[Int]](repeating: [], count: count)
		var frames = [(node: root, next: 0)]
		isVisited[root] = true
		while var frame = frames.popLast() {
			if frame.next < successors[frame.node].count {
				let target = successors[frame.node][frame.next]
				frame.next += 1
				frames.append(frame)
				predecessors[target].append(frame.node)
				if !isVisited[target] {
					isVisited[target] = true
					frames.append((target, 0))
				}
			} else {
				postorderNumber[frame.node] = postorder.count
				postorder.append(frame.node)
			}
		}
		var dominators = [Int](repeating: -1, count: count)
		dominators[root] = root
		func intersect(_ first: Int, _ second: Int) -> Int {
			var first = first
			var second = second
			while first != second {
				while postorderNumber[first] < postorderNumber[second] {
					first = dominators[first]
				}
				while postorderNumber[second] < postorderNumber[first] {
					second = dominators[second]
				}
			}
			return first
		}
		var changed = true
		while changed {
			changed = false
			for node in postorder.reversed() where node != root {
				var newDominator = -1
				for predecessor in predecessors[node] where dominators[predecessor] >= 0 {
					newDominator = newDominator < 0 ? predecessor : intersect(predecessor, newDominator)
				}
				if newDominator != dominators[node] {
					dominators[node] = newDominator
					changed = true
				}
			}
		}
		return dominators
	}

}

extension MockTreeNamesFromWorld {

	/// Of `unread`, the values of the tree of `instantiable`'s mock that nothing reads (`TypeFactsReceives.offeredUnread`),
	/// those `mock()` doesn’t offer. 2.4.6 offers such a value, so a test may set it, in a public mock; where the mock itself
	/// builds two or more values under the label; where the value is read lazily while a `Sendable` builder has the label; and
	/// where a loop, or a call of another module’s public mock that takes a builder, stands beside it
	/// (`TypeFactsReceives.offeredUnreadBesideLoop`), whose values `unread` leaves out. It offers no other.
	static func unreadAndNotOffered(_ unread: Set<Property>, by instantiable: Instantiable, receivedProperties: Set<Property>, childProperties: [Property]) -> Set<Property> {
		guard !unread.isEmpty, instantiable.generateMock != .public else { return [] }
		var childrenByLabel = [String: [Property]]()
		for property in childProperties {
			childrenByLabel[property.label, default: []].append(property)
		}
		let readLazily = Set(receivedProperties.lazy.filter(\.propertyType.isLazilyInstantiated).map(\.asUnwrappedProperty))
		return unread.filter { value in
			let children = childrenByLabel[value.label, default: []]
			return children.count < 2 && !(readLazily.contains(value) && children.contains(where: \.propertyType.isSendable))
		}
	}

	/// The declaration of each type the root of `tree`, one of the trees of `world`, builds, as
	/// `builtInstantiables(ofWorld:)` lists those of a world's one root.
	static func builtInstantiables(ofTree tree: TypeFactsTree, of world: TypeFactsGraph) -> [Instantiable] {
		let root = tree.declarations[0]
		var instantiables = [Instantiable]()
		var isVisited = TypeFactsTreeColumn(repeating: false, for: tree.declarations)
		isVisited[Int(root)] = true
		func builtChildren(of declaration: DeclarationID) -> [DeclarationID] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map(\.declaration)
		}
		// Each child before the next, so the last pushed is visited first.
		var pending = Array(builtChildren(of: root).reversed())
		while let declaration = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			instantiables.append(world.scope(of: declaration).instantiable)
			pending.append(contentsOf: builtChildren(of: declaration).reversed())
		}
		return instantiables
	}

	/// A receive in a mock root's tree: the type that declares it, the property it receives from the types above it (the
	/// fulfilling property of an alias), and where it is declared.
	struct Receive {
		let receivingType: TypeDescription
		let receivedProperty: Property
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// The first receive of `holeProperty`'s label in the tree of the mock root whose world is `world` that a declaration of
	/// `holeProperty` does not provide, in the order the tree's property nodes first meet the types it builds (each type
	/// before its children, depth first in generation order, as `builtInstantiables(ofWorld:)` meets them), every type's
	/// dependencies in declaration order, beneath no type that declares the label itself; `nil` where none does. A public
	/// mock's finding of a hole bound apart names it (`PublicMockFinding.holeSiteBoundApart(_:receive:of:)`).
	static func firstReceive(ofLabelOf holeProperty: Property, inTree tree: TypeFactsTree, of world: TypeFactsGraph) -> Receive? {
		let declaredProperties: Set<Property> = [holeProperty, holeProperty.asValidatedForDependencyCycles]
		/// The property a dependency receives from the types above it: the fulfilling property of an alias, the declared
		/// property of a receive, and `nil` for a property the type declares.
		func receivedProperty(of dependency: Dependency) -> Property? {
			switch dependency.source {
			case .received:
				dependency.property
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty
			case .instantiated, .forwarded:
				nil
			}
		}
		func builtChildren(of declaration: DeclarationID) -> [DeclarationID] {
			children(of: declaration, declaredBy: world.scope(of: declaration).instantiable.dependencies, in: world).built.map(\.declaration)
		}
		let root = tree.declarations[0]
		var isVisited = TypeFactsTreeColumn(repeating: false, for: tree.declarations)
		isVisited[Int(root)] = true
		// Each child before the next, so the last pushed is visited first.
		var pending = Array(builtChildren(of: root).reversed())
		while let declaration = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			let instantiable = world.scope(of: declaration).instantiable
			for dependency in instantiable.dependencies {
				guard let property = receivedProperty(of: dependency), property.label == holeProperty.label, !ScopeGenerator.provides(property, declaredProperties: declaredProperties, forwardedProperties: []) else { continue }
				return Receive(receivingType: instantiable.concreteInstantiable, receivedProperty: property, declarationLocation: dependency.declarationLocation)
			}
			// A type that declares the label itself is what the types it builds receive under it.
			guard !instantiable.dependencies.contains(where: { !$0.source.isReceived && $0.property.label == holeProperty.label }) else { continue }
			pending.append(contentsOf: builtChildren(of: declaration).reversed())
		}
		return nil
	}

}

