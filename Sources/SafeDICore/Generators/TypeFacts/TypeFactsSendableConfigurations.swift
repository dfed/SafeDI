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

/// The concrete types whose `SafeDIMockConfiguration` a mock root's tree reads inside a `Sendable` scope, which takes the
/// `Sendable` form: a type built for a property beneath a `@Sendable` builder function, or beneath what an actor's
/// initializer is handed, whose configuration has a field (a child built for a property, a default-valued parameter of its
/// construction, or a cycle it closes). Read from the declarations of the root's world, never from a generator tree, for
/// every mock root (`MockRootTreeFacts`).
///
/// A place's answer follows from what it is built as, the two bits of context it is built in (inside a `Sendable` scope,
/// inside an actor's argument), and its subtree as the tree builds it, which differs between places only where a scope of
/// the subtree closes a cycle on a declaration above it. The tree closes a cycle where a place repeats a declaration on its
/// path by its cycle key, the property as cycle validation sees it and the concrete type, each by its class.
/// So the keys form a graph of their own, the image of the declarations' graph, and a
/// declaration whose key is in another component than its parent's is a place whose subtree closes on nothing above it: every
/// path to a key above it and back would put the two keys in one component. Such a declaration is folded once per context.
/// A declaration whose key is in its parent's component is laid out per path, as the tree builds it, up to the closers on
/// the path and the declarations of other components, and its sendability is the one cycle closings give it
/// (`ScopeGenerator.cycleClosings`): a closer of a `Sendable` wrapper, or a scope between it and the declaration it closes
/// on that builds in a `@Sendable` function, makes that declaration's builder function `@Sendable`. A component of keys holds
/// a cycle of types, so the paths laid out grow only with the paths through cycles, as the tree's do.
///
/// A fill is no child: the tree's walk leaves them out. It holds the names, for as long as its owner keeps it.
struct TypeFactsSendableConfigurations: Sendable {
	init(root: ConstructionScope, mockedTypeIsActor: Bool) {
		typeNames = Self.fold(root: TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false), mockedTypeIsActor: mockedTypeIsActor)
	}

	/// The declarations `declaration` builds as instantiated children, the edges the fold follows: no fill, alias or
	/// received value, which the tree's walk leaves out.
	private static func instantiatedChildren(of declaration: TypeFactsDeclaration) -> [TypeFactsDeclaration] {
		var targets = [TypeFactsDeclaration]()
		for case let .instantiated(property, child, erasedToConcreteExistential, propertyID) in declaration.scope.propertiesToGenerate {
			targets.append(TypeFactsDeclaration(scope: child, property: property, propertyID: propertyID, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false))
		}
		return targets
	}

	/// The concrete types, as spelled, whose configuration takes the `Sendable` form.
	let typeNames: Set<String>

	/// Folds the declarations `root` reaches as `init(root:mockedTypeIsActor:)` does: each declaration whose key is on no
	/// cycle of keys once per context it is built in, and the others per path.
	private static func fold(root: TypeFactsDeclaration, mockedTypeIsActor: Bool) -> Set<String> {
		let graph = OrderedGraph(root: root, edges: instantiatedChildren(of:))
		let keys = CycleKeys(graph: graph)
		var folding = Folding(graph: graph, cycleKeyByNode: keys.cycleKeyByNode)
		let components = KeyComponents(graph: graph, keys: keys, folding: folding)
		let rootContext = Context(isInsideSendableScope: false, isInsideActorArgument: mockedTypeIsActor)
		var declarationsToFold = graph.edges(from: 0).map { (node: Int($0), parentContext: rootContext) }
		// The contexts each declaration was folded in, a bit each.
		var foldedContexts = [UInt8](repeating: 0, count: graph.nodes.count)
		// The (declaration, context) states folded, which `GenerationWork` counts with the declarations.
		var statesFolded = 0
		while let (node, parentContext) = declarationsToFold.popLast() {
			guard foldedContexts[node] & parentContext.bit == 0 else { continue }
			foldedContexts[node] |= parentContext.bit
			statesFolded += 1
			if keys.keyIsOnCycle[Int(keys.cycleKeyByNode[node])] {
				declarationsToFold += folding.foldPaths(from: node, parentContext: parentContext, componentByKey: keys.componentByKey, foldsBeneathSendableWrappersByKey: components.summaries[Int(keys.componentByKey[Int(keys.cycleKeyByNode[node])])].keysBuildAlike)
			} else {
				// No closer beneath closes on it, so its builder function is `@Sendable` only for its own wrapper.
				let buildsInSendableFunction = folding.isSendableWrapper(node)
				let context = folding.fold(node, parentContext: parentContext, buildsInSendableFunction: buildsInSendableFunction, closesCycle: false)
				declarationsToFold += graph.edges(from: node).map { (node: Int($0), parentContext: context) }
			}
		}
		GenerationWork.record(graph.nodes.count + statesFolded, by: .foldingMockSendableConfigurations)
		GenerationWork.record(folding.placesLaidOut, by: .layingOutMockRootSendableNamesPerPath)
		return folding.typeNames
	}

	/// A declaration's key in the tree's cycle lookup.
	private struct CycleKey: Hashable {
		let property: PropertyClassID
		let concreteType: TypeClassID
	}

	/// The cycle keys of a graph's declarations and the graph of the keys: an edge from a key to each key a declaration of
	/// it builds as a child.
	private struct CycleKeys {
		init(graph: OrderedGraph<TypeFactsDeclaration>) {
			// Each declaration's cycle key, numbered in first-reach order; a world's root, built as no property, has none (-1).
			var cycleKeyIndices = [CycleKey: Int32]()
			var cycleKeyByNode = [Int32](repeating: -1, count: graph.nodes.count)
			for (index, declaration) in graph.nodes.enumerated() {
				guard let propertyID = declaration.propertyID else { continue }
				let interner = declaration.scope.interner
				let cycleKey = CycleKey(
					property: interner.classID(of: interner.asValidatedForDependencyCycles(propertyID)),
					concreteType: interner.classID(of: declaration.scope.concreteTypeID),
				)
				if let existing = cycleKeyIndices[cycleKey] {
					cycleKeyByNode[index] = existing
				} else {
					let new = Int32(cycleKeyIndices.count)
					cycleKeyIndices[cycleKey] = new
					cycleKeyByNode[index] = new
				}
			}
			var keyTargets = [[Int32]](repeating: [], count: cycleKeyIndices.count + 1)
			var keyEdges = Set<Int64>()
			for index in graph.nodes.indices {
				let source = cycleKeyByNode[index]
				for target in graph.edges(from: index) {
					let targetKey = cycleKeyByNode[Int(target)]
					guard keyEdges.insert(Int64(source) << 32 | Int64(UInt32(bitPattern: targetKey))).inserted else { continue }
					keyTargets[Int(source) + 1].append(targetKey)
				}
			}
			// Every root is built as no property, so the keys' graph has one root, -1, for all of them.
			let keyGraph = OrderedGraph(root: Int32(-1)) { keyTargets[Int($0) + 1] }
			var componentByKey = [Int32](repeating: -1, count: cycleKeyIndices.count)
			var keyIsOnCycle = [Bool](repeating: false, count: cycleKeyIndices.count)
			for (index, key) in keyGraph.nodes.enumerated() where key >= 0 {
				componentByKey[Int(key)] = keyGraph.componentByNode[index]
				keyIsOnCycle[Int(key)] = keyGraph.isOnCycle(index)
			}
			self.cycleKeyByNode = cycleKeyByNode
			self.componentByKey = componentByKey
			self.keyIsOnCycle = keyIsOnCycle
			componentCount = keyGraph.componentCount
		}

		let cycleKeyByNode: [Int32]
		let componentByKey: [Int32]
		let keyIsOnCycle: [Bool]
		/// How many components the keys' graph has, the root's -1 among them.
		let componentCount: Int
	}

	/// What a scope hands the scopes it builds.
	fileprivate struct Context {
		let isInsideSendableScope: Bool
		let isInsideActorArgument: Bool

		var bit: UInt8 {
			1 << ((isInsideSendableScope ? 2 : 0) + (isInsideActorArgument ? 1 : 0))
		}
	}

	/// The fold's state: the declarations, the constructions asked of so far, and the names found.
	private struct Folding {
		init(graph: OrderedGraph<TypeFactsDeclaration>, cycleKeyByNode: [Int32]) {
			self.graph = graph
			self.cycleKeyByNode = cycleKeyByNode
			var builtProperties = [Property]()
			var propertyIndexByNode = [Int32](repeating: -1, count: graph.nodes.count)
			for (node, declaration) in graph.nodes.enumerated() {
				guard let property = declaration.property else { continue }
				propertyIndexByNode[node] = Int32(builtProperties.count)
				builtProperties.append(property)
			}
			self.builtProperties = builtProperties
			self.propertyIndexByNode = propertyIndexByNode
		}

		let graph: OrderedGraph<TypeFactsDeclaration>
		/// The property each declaration but a world's root is built for, at the declaration's `propertyIndexByNode`: a
		/// world's root is never folded, and no edge reaches it.
		let builtProperties: [Property]
		let propertyIndexByNode: [Int32]
		let cycleKeyByNode: [Int32]
		var constructions = ScopeGenerator.MockConstructions()
		var typeNames = Set<String>()
		/// The places `foldPaths(from:parentContext:componentByKey:foldsBeneathSendableWrappersByKey:)` laid out, and the
		/// keys its folds by key reached, which `GenerationWork` counts.
		var placesLaidOut = 0

		func isSendableWrapper(_ node: Int) -> Bool {
			builtProperty(of: node).propertyType.isSendable
		}

		func builtProperty(of node: Int) -> Property {
			builtProperties[Int(propertyIndexByNode[node])]
		}

		/// Whether `node` is an actor the mock builds with its initializer, whose children are built inside what its
		/// initializer is handed.
		func isActorHandedItsChildren(_ node: Int) -> Bool {
			let instantiable = graph.nodes[node].scope.instantiable
			return instantiable.declarationType == .actorType && !instantiable.mockReturnTypeIsCompatible(withPropertyType: builtProperty(of: node).typeDescription.asInstantiatedType)
		}

		/// Folds one place of `node`, built in `parentContext`, and returns the context it hands its children.
		mutating func fold(_ node: Int, parentContext: Context, buildsInSendableFunction: Bool, closesCycle: Bool) -> Context {
			let declaration = graph.nodes[node]
			let property = builtProperty(of: node)
			let instantiable = declaration.scope.instantiable
			let usesMockInitializer = instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
			let isInsideSendableScope = parentContext.isInsideSendableScope || buildsInSendableFunction || parentContext.isInsideActorArgument
			if isInsideSendableScope {
				let needsConfigurationStruct = closesCycle
					|| !graph.edges(from: node).isEmpty
					|| !constructions.construction(
						of: instantiable,
						useMockInitializer: usesMockInitializer,
						builderTypesDeclaredEscaping: declaration.scope.publicMockCall?.typesDeclaredEscaping ?? [],
					).defaultParameters.isEmpty
				if needsConfigurationStruct {
					typeNames.insert(instantiable.concreteInstantiable.asSource)
				}
			}
			return Context(
				isInsideSendableScope: isInsideSendableScope,
				isInsideActorArgument: isActorHandedItsChildren(node) || (parentContext.isInsideActorArgument && property.propertyType.isConstant),
			)
		}

		/// One place of a declaration on the tree's path through a cycle.
		private struct PathPlace {
			let node: Int
			/// The place of the scope that builds it, or -1 for the place folding starts at.
			let parent: Int32
			/// The place on its path it closes a cycle on, or -1.
			let closedOn: Int32
		}

		/// Folds `start`, which is on a cycle of keys, in `parentContext`, laying its places out per path up to the places
		/// that close a cycle and the declarations of another component of keys, and returns those declarations, each with
		/// the context it is built in. Where `foldsBeneathSendableWrappersByKey`, which holds only where each key's
		/// declarations build the same children, a place built for a `Sendable` wrapper is folded by key
		/// (`foldByKey(beneath:of:component:componentByKey:)`) instead of laying out the paths beneath it: everything beneath it is
		/// built inside a `Sendable` scope, which every later context keeps, so a declaration of another component it reaches
		/// names the same types whatever the rest of the context it is handed.
		mutating func foldPaths(from start: Int, parentContext: Context, componentByKey: [Int32], foldsBeneathSendableWrappersByKey: Bool) -> [(node: Int, parentContext: Context)] {
			let component = componentByKey[Int(cycleKeyByNode[start])]
			var places = [PathPlace(node: start, parent: -1, closedOn: -1)]
			// The declarations of other components each place builds, in edge order.
			var exits = [[Int]()]
			// The folds by key of the places built for a `Sendable` wrapper, by place.
			var foldsByKey = [Int: FoldByKey]()
			// Places are laid out parents first, so a place's children follow it.
			var next = 0
			while next < places.count {
				let place = places[next]
				if place.closedOn < 0, foldsBeneathSendableWrappersByKey, isSendableWrapper(place.node) {
					foldsByKey[next] = foldByKey(beneath: next, of: places, component: component, componentByKey: componentByKey)
				} else if place.closedOn < 0 {
					for target in graph.edges(from: place.node) {
						let targetKey = cycleKeyByNode[Int(target)]
						var ancestor = Int32(next)
						while ancestor >= 0, cycleKeyByNode[places[Int(ancestor)].node] != targetKey {
							ancestor = places[Int(ancestor)].parent
						}
						if ancestor >= 0 || componentByKey[Int(targetKey)] == component {
							places.append(PathPlace(node: Int(target), parent: Int32(next), closedOn: ancestor))
							exits.append([])
						} else {
							exits[next].append(Int(target))
						}
					}
				}
				next += 1
			}
			placesLaidOut += places.count + foldsByKey.values.reduce(0) { $0 + $1.keysReached }
			// What cycle closings give each place, children first: the places above it closed on beneath it, and those referred
			// to from a `@Sendable` builder function beneath it (`ScopeGenerator.cycleClosings`). A declaration of another
			// component closes on nothing above it, so it adds nothing.
			var closedOnBeneath = [Set<Int32>](repeating: [], count: places.count)
			var referencedFromSendableFunction = [Set<Int32>](repeating: [], count: places.count)
			var buildsInSendableFunction = [Bool](repeating: false, count: places.count)
			for index in places.indices.reversed() {
				let place = places[index]
				if place.closedOn >= 0 {
					closedOnBeneath[index] = [place.closedOn]
					if isSendableWrapper(place.node) {
						referencedFromSendableFunction[index] = [place.closedOn]
					}
				} else if let foldByKey = foldsByKey[index] {
					// It builds in a `@Sendable` function, its own wrapper's, so every place it closes on is referred to from it.
					buildsInSendableFunction[index] = true
					closedOnBeneath[index] = foldByKey.closedOn
					referencedFromSendableFunction[index] = foldByKey.closedOn
				} else {
					let builds = isSendableWrapper(place.node) || referencedFromSendableFunction[index].contains(Int32(index))
					buildsInSendableFunction[index] = builds
					if builds {
						referencedFromSendableFunction[index].formUnion(closedOnBeneath[index])
					}
					referencedFromSendableFunction[index].remove(Int32(index))
					closedOnBeneath[index].remove(Int32(index))
				}
				if place.parent >= 0 {
					closedOnBeneath[Int(place.parent)].formUnion(closedOnBeneath[index])
					referencedFromSendableFunction[Int(place.parent)].formUnion(referencedFromSendableFunction[index])
				}
			}
			// Each place's context, parents first.
			var contexts = [Context]()
			contexts.reserveCapacity(places.count)
			var declarationsOfOtherComponents = [(node: Int, parentContext: Context)]()
			for (index, place) in places.enumerated() {
				let context = fold(
					place.node,
					parentContext: place.parent >= 0 ? contexts[Int(place.parent)] : parentContext,
					buildsInSendableFunction: buildsInSendableFunction[index],
					closesCycle: place.closedOn >= 0,
				)
				contexts.append(context)
				declarationsOfOtherComponents += exits[index].map { (node: $0, parentContext: context) }
				if let foldByKey = foldsByKey[index] {
					typeNames.formUnion(foldByKey.typeNames)
					declarationsOfOtherComponents += foldByKey.exits.map { (node: $0, parentContext: context) }
				}
			}
			return declarationsOfOtherComponents
		}

		/// What the places beneath a place built inside a `Sendable` scope give the fold (`foldByKey(beneath:of:component:componentByKey:)`).
		private struct FoldByKey {
			/// The places above it that a place beneath it closes a cycle on.
			var closedOn = Set<Int32>()
			/// The concrete types of the places beneath it, each inside a `Sendable` scope and needing its configuration.
			var typeNames = Set<String>()
			/// The declarations of other components the places beneath it build, each inside a `Sendable` scope.
			var exits = [Int]()
			/// The keys of the places beneath it that close on nothing, it included.
			var keysReached = 0
		}

		/// Folds the places beneath `index` of `places`, a place of `component` built for a `Sendable` wrapper whose keys'
		/// declarations each build the same children, without laying them out: every place beneath it is inside a
		/// `Sendable` scope, so each place's configuration is read in the `Sendable` form wherever it needs one, and only
		/// which declarations the paths beneath it reach matters, not which paths reach them.
		///
		/// A path beneath it repeats no key and closes a cycle where it reaches a key on it. The declarations of a key build
		/// the same children, so the keys of the places that close on nothing are those reachable from its key in the
		/// keys' graph of `component` without the keys of the places above it: a shortest path to one repeats no key. Each
		/// such place builds a child, a declaration of its component, so it needs its configuration; a place that closes a
		/// cycle needs its configuration too, and one that closes on a place beneath `index` has a type already reached.
		/// The places above it closed on are those whose keys an edge from a reached key leads to, and the declarations of
		/// other components those the reached keys build.
		private func foldByKey(beneath index: Int, of places: [PathPlace], component: Int32, componentByKey: [Int32]) -> FoldByKey {
			var placeByKeyAbove = [Int32: Int32]()
			var ancestor = places[index].parent
			while ancestor >= 0 {
				placeByKeyAbove[cycleKeyByNode[places[Int(ancestor)].node]] = ancestor
				ancestor = places[Int(ancestor)].parent
			}
			var fold = FoldByKey()
			var reachedKeys: Set<Int32> = [cycleKeyByNode[places[index].node]]
			var nodesToVisit = [places[index].node]
			while let node = nodesToVisit.popLast() {
				fold.typeNames.insert(graph.nodes[node].scope.instantiable.concreteInstantiable.asSource)
				for target in graph.edges(from: node) {
					let targetKey = cycleKeyByNode[Int(target)]
					if let above = placeByKeyAbove[targetKey] {
						fold.closedOn.insert(above)
						fold.typeNames.insert(graph.nodes[Int(target)].scope.instantiable.concreteInstantiable.asSource)
					} else if componentByKey[Int(targetKey)] != component {
						fold.exits.append(Int(target))
					} else if reachedKeys.insert(targetKey).inserted {
						nodesToVisit.append(Int(target))
					}
				}
			}
			fold.keysReached = reachedKeys.count
			return fold
		}
	}
}

extension TypeFactsSendableConfigurations {
	/// How the module's fold of its worlds' `Sendable` configuration names went
	/// (`typeNames(ofWorldsRootedAt:folds:)`).
	struct ModuleFolds: Sendable {
		/// The folds of a declaration on no cycle of keys: each at most once inside a `Sendable` scope and once outside one,
		/// however many worlds reach it.
		var declarations = 0
		/// The folds of a component of keys as one: each at most once with every place inside a `Sendable` scope and once
		/// with none.
		var components = 0
		/// The components of keys laid out per path from where a world enters them, as each world's fold lays them out,
		/// since the rule for folding one as one does not decide it: one whose keys' declarations build different children,
		/// or one entered outside a `Sendable` scope, at a declaration not built for a `Sendable` wrapper, that builds a
		/// `Sendable` wrapper or an actor built with its initializer.
		var componentsLaidOutPerPath = 0
	}

	/// The concrete types whose configuration the mocks of the worlds rooted at `roots` read in a `Sendable` scope, each
	/// root with whether its mocked type is an actor: the union of their folds whole (`init(root:mockedTypeIsActor:)`),
	/// folded once for the module over the declarations they reach, with no top graph and no world folded whole.
	///
	/// A place is inside a `Sendable` scope where the scope that builds it is, where it builds in a `@Sendable` function,
	/// or where it is built for what an actor's initializer is handed; once one is, every place beneath it is, so the
	/// context a declaration is built in is one bit, and a declaration on no cycle of keys is folded once per bit.
	///
	/// A component of keys is folded as one where each key's declarations build the same children, since the tree then lays
	/// out every key of the component beneath wherever a world enters it, each declaration of a key building what the other
	/// declarations of it build. Entered inside a `Sendable` scope, or at a declaration built for a `Sendable` wrapper, every
	/// place of it is inside: the entry builds in a `@Sendable` function, whatever wrapper the component builds the entry's
	/// key for, since a key leaves out which of the lazy wrappers a property is. Entered outside one, where
	/// the component builds neither a `Sendable` wrapper nor an actor built with its initializer, no place of it is inside:
	/// nothing in it builds in a `@Sendable` function or hands its children an actor's argument. In each case every place
	/// of a key is inside or none is, and the component's types and the declarations of other components it builds follow
	/// from the case alone. Entered outside one where it builds either, which places are inside follows from the paths
	/// (the cycles closed beneath a `Sendable` wrapper, `ScopeGenerator.cycleClosings`, and what an actor is handed), so it
	/// is laid out per path from where the world enters it, as each world's fold lays it out, and so is a component whose
	/// keys' declarations build different children. `folds` counts each.
	static func typeNames(ofWorldsRootedAt roots: [(root: ConstructionScope, mockedTypeIsActor: Bool)], folds: inout ModuleFolds) -> Set<String> {
		let rootDeclarations = roots.map { TypeFactsDeclaration(scope: $0.root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false) }
		let graph = OrderedGraph(roots: rootDeclarations, edges: instantiatedChildren(of:))
		let keys = CycleKeys(graph: graph)
		var folding = Folding(graph: graph, cycleKeyByNode: keys.cycleKeyByNode)
		let components = KeyComponents(graph: graph, keys: keys, folding: folding)
		var typeNames = Set<String>()
		// Each place hands its children whether they are built inside a `Sendable` scope: where it is inside one, or is an
		// actor built with its initializer. A root's children are inside one where it is an actor.
		var declarationsToFold = [(node: Int, isInside: Bool)]()
		for (declaration, root) in zip(rootDeclarations, roots) {
			declarationsToFold += graph.index(of: declaration).map { node in graph.edges(from: node).map { (node: Int($0), isInside: root.mockedTypeIsActor) } } ?? []
		}
		// The bits each declaration and each component of keys was folded with: 1 outside a `Sendable` scope, 2 inside.
		var foldedBits = [UInt8](repeating: 0, count: graph.nodes.count)
		var foldedComponentBits = [UInt8](repeating: 0, count: keys.componentCount)
		var foldCount = 0
		defer {
			GenerationWork.record(foldCount, by: .foldingMockWorldsSendableNames)
			GenerationWork.record(folding.placesLaidOut, by: .layingOutMockWorldsSendableNamesPerPath)
		}
		while let (node, isInside) = declarationsToFold.popLast() {
			guard foldedBits[node] & (isInside ? 2 : 1) == 0 else { continue }
			foldedBits[node] |= isInside ? 2 : 1
			let key = Int(keys.cycleKeyByNode[node])
			if keys.keyIsOnCycle[key] {
				let component = Int(keys.componentByKey[key])
				let summary = components.summaries[component]
				let everyPlaceIsInside = isInside || folding.isSendableWrapper(node)
				if summary.keysBuildAlike, everyPlaceIsInside || !(summary.buildsSendableWrapper || summary.buildsActorHandedItsChildren || folding.isActorHandedItsChildren(node)) {
					let bit: UInt8 = everyPlaceIsInside ? 2 : 1
					guard foldedComponentBits[component] & bit == 0 else { continue }
					foldedComponentBits[component] |= bit
					folds.components += 1
					foldCount += 1
					if everyPlaceIsInside {
						typeNames.formUnion(summary.typeNames)
					}
					declarationsToFold += summary.declarationsOfOtherComponents.map { (node: $0, isInside: everyPlaceIsInside) }
				} else {
					folds.componentsLaidOutPerPath += 1
					foldCount += 1
					declarationsToFold += folding.foldPaths(from: node, parentContext: Context(isInsideSendableScope: isInside, isInsideActorArgument: false), componentByKey: keys.componentByKey, foldsBeneathSendableWrappersByKey: summary.keysBuildAlike).map { exit in
						(node: exit.node, isInside: exit.parentContext.isInsideSendableScope || exit.parentContext.isInsideActorArgument)
					}
				}
			} else {
				folds.declarations += 1
				foldCount += 1
				let context = folding.fold(node, parentContext: Context(isInsideSendableScope: isInside, isInsideActorArgument: false), buildsInSendableFunction: folding.isSendableWrapper(node), closesCycle: false)
				declarationsToFold += graph.edges(from: node).map { (node: Int($0), isInside: context.isInsideSendableScope || context.isInsideActorArgument) }
			}
		}
		return typeNames.union(folding.typeNames)
	}

	/// What each component of keys holds that its fold as one reads: by the component's number in the keys' graph.
	private struct KeyComponents {
		struct Summary {
			/// Whether each key's declarations build the same children.
			var keysBuildAlike = true
			/// Whether a declaration of the component that one of it builds is built for a `Sendable` wrapper.
			var buildsSendableWrapper = false
			/// Whether a declaration of the component that one of it builds is an actor built with its initializer.
			var buildsActorHandedItsChildren = false
			/// The types of the component's keys.
			var typeNames = Set<String>()
			/// The declarations of other components the component's declarations build, in node order.
			var declarationsOfOtherComponents = [Int]()
		}

		init(graph: OrderedGraph<TypeFactsDeclaration>, keys: CycleKeys, folding: Folding) {
			var summaries = [Summary](repeating: Summary(), count: keys.componentCount)
			// The children of the first declaration of each key on a cycle, which each other declaration of it must build.
			var childrenByKey = [Int32: ArraySlice<Int32>]()
			for node in graph.nodes.indices {
				let key = keys.cycleKeyByNode[node]
				guard key >= 0, keys.keyIsOnCycle[Int(key)] else { continue }
				let component = Int(keys.componentByKey[Int(key)])
				let children = graph.edges(from: node)
				if let first = childrenByKey[key] {
					summaries[component].keysBuildAlike = summaries[component].keysBuildAlike && first.elementsEqual(children)
				} else {
					childrenByKey[key] = children
					summaries[component].typeNames.insert(graph.nodes[node].scope.instantiable.concreteInstantiable.asSource)
					for target in children.map(Int.init) {
						if keys.componentByKey[Int(keys.cycleKeyByNode[target])] == Int32(component) {
							summaries[component].buildsSendableWrapper = summaries[component].buildsSendableWrapper || folding.isSendableWrapper(target)
							summaries[component].buildsActorHandedItsChildren = summaries[component].buildsActorHandedItsChildren || folding.isActorHandedItsChildren(target)
						} else {
							summaries[component].declarationsOfOtherComponents.append(target)
						}
					}
				}
			}
			self.summaries = summaries
		}

		let summaries: [Summary]
	}
}
