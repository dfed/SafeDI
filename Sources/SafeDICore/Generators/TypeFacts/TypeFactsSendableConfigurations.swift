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
/// construction, or a cycle it closes). Read from the declarations of the root's world, never from a generator tree, for a
/// mock root its node records lay out or that has no tree (`MockRootTreeFacts`).
///
/// A place's answer follows from what it is built as, the two bits of context it is built in (inside a `Sendable` scope,
/// inside an actor's argument), and its subtree as the tree builds it, which differs between places only where a scope of
/// the subtree closes a cycle on a declaration above it. The tree closes a cycle where a place repeats a declaration on its
/// path by its cycle key, the property as cycle validation sees it and the concrete type, each by its class
/// (`ContextStack.entryClosedOn`). So the keys form a graph of their own, the image of the declarations' graph, and a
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
	/// The fold over the whole world of the mock root `root` builds.
	init(root: ConstructionScope, mockedTypeIsActor: Bool) {
		var folding = Folding()
		// With no frontier, no declaration reaches one.
		let work = folding.foldWorld(rootedAt: root, mockedTypeIsActor: mockedTypeIsActor, frontier: []) { _, _, _ in }
		typeNames = folding.typeNames
		GenerationWork.record(work, by: .foldingMockSendableConfigurations)
	}

	/// The module's union over every world of the mock worlds' pre-pass (`MockWorldsSharing`): each world folds its own
	/// declarations and stops at its frontier, handing each frontier declaration the contexts it is built in, and the
	/// shared declarations are folded once per module for each context any world builds them in, each place on its own,
	/// since nothing a shareable declaration reaches lies on a cycle of the union of worlds (`MockWorldsTable`).
	///
	/// A shared declaration's key is on no cycle of keys in any world, so each world's fold, which lays a declaration on a
	/// cycle of keys out per path, folds it once per context, as this fold does: a cycle of keys through a declaration
	/// puts on a cycle of declarations every declaration of a key on it but the first, since the mock scope map holds one
	/// scope per concrete type, whose children every declaration of the type shares, so a declaration with that key
	/// reaches a cycle and is not shareable. The truncated world's cycles of keys are the whole world's among its own
	/// declarations, and a frontier, never on one, is always a declaration of another component of keys there.
	///
	/// - Parameter worlds: Each world's root, whether its mocked type is an actor, and the keys of its frontier
	///   declarations (`MockWorldsSharedGraph.World.frontierNodes`), in the order the module lowers its mock roots.
	init(worlds: [(root: ConstructionScope, mockedTypeIsActor: Bool, frontier: Set<TypeFactsDeclaration.Key>)]) {
		var folding = Folding()
		var work = 0
		var sharedStates = [(declaration: TypeFactsDeclaration, property: Property, parentContext: Context)]()
		for world in worlds {
			work += folding.foldWorld(rootedAt: world.root, mockedTypeIsActor: world.mockedTypeIsActor, frontier: world.frontier) { declaration, property, context in
				sharedStates.append((declaration, property, context))
			}
		}
		// The contexts each shared declaration was folded in, a bit each, by its key; read only by lookup, so no order of
		// the dictionary reaches the result.
		var foldedContexts = [TypeFactsDeclaration.Key: UInt8]()
		while let (declaration, property, parentContext) = sharedStates.popLast() {
			guard foldedContexts[declaration.key, default: 0] & parentContext.bit == 0 else { continue }
			foldedContexts[declaration.key, default: 0] |= parentContext.bit
			work += 1
			let children = Self.children(of: declaration)
			let context = folding.fold(declaration, builtFor: property, hasChildren: !children.isEmpty, parentContext: parentContext, buildsInSendableFunction: property.propertyType.isSendable, closesCycle: false)
			sharedStates += children.map { (declaration: $0.declaration, property: $0.property, parentContext: context) }
		}
		typeNames = folding.typeNames
		GenerationWork.record(work, by: .foldingMockSendableConfigurations)
	}

	/// The concrete types, as spelled, whose configuration takes the `Sendable` form.
	let typeNames: Set<String>

	/// The declarations `declaration`'s scope builds as its children, in its order, each with the property it is built for.
	/// A fill is no child.
	private static func children(of declaration: TypeFactsDeclaration) -> [(declaration: TypeFactsDeclaration, property: Property)] {
		var targets = [(declaration: TypeFactsDeclaration, property: Property)]()
		for case let .instantiated(property, child, erasedToConcreteExistential, propertyID) in declaration.scope.propertiesToGenerate {
			targets.append((TypeFactsDeclaration(scope: child, property: property, propertyID: propertyID, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false), property))
		}
		return targets
	}

	/// A declaration's key in the tree's cycle lookup.
	private struct CycleKey: Hashable {
		let property: PropertyClassID
		let concreteType: TypeClassID
	}

	/// What a scope hands the scopes it builds.
	private struct Context {
		let isInsideSendableScope: Bool
		let isInsideActorArgument: Bool

		var bit: UInt8 {
			1 << ((isInsideSendableScope ? 2 : 0) + (isInsideActorArgument ? 1 : 0))
		}
	}

	/// The fold's state across the worlds it folds: the constructions asked of so far, and the names found.
	private struct Folding {
		var constructions = ScopeGenerator.MockConstructions()
		var typeNames = Set<String>()

		/// Folds the world of the mock root `root` builds, up to the declarations whose keys are in `frontier`, each of
		/// which it hands `reachesFrontier` with the property it is built for and every context it is built in, once each,
		/// and returns its work: each declaration of the world up to the frontier, and each (declaration, context) state
		/// folded.
		mutating func foldWorld(
			rootedAt root: ConstructionScope,
			mockedTypeIsActor: Bool,
			frontier: Set<TypeFactsDeclaration.Key>,
			reachesFrontier: (TypeFactsDeclaration, Property, Context) -> Void,
		) -> Int {
			let graph = OrderedGraph(root: TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)) { declaration in
				frontier.contains(declaration.key) ? [] : TypeFactsSendableConfigurations.children(of: declaration).map(\.declaration)
			}
			// Each declaration's cycle key, numbered in first-reach order; the root, built as no property, has none (-1).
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
			// The keys' graph: an edge from a key to each key a declaration of it builds as a child.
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
			let keyGraph = OrderedGraph(root: Int32(-1)) { keyTargets[Int($0) + 1] }
			var componentByKey = [Int32](repeating: -1, count: cycleKeyIndices.count)
			var keyIsOnCycle = [Bool](repeating: false, count: cycleKeyIndices.count)
			for (index, key) in keyGraph.nodes.enumerated() where key >= 0 {
				componentByKey[Int(key)] = keyGraph.componentByNode[index]
				keyIsOnCycle[Int(key)] = keyGraph.isOnCycle(index)
			}

			// The root is built as no property and is never folded, so each other declaration's property is at its index less one.
			let world = World(graph: graph, builtProperties: graph.nodes.compactMap(\.property), cycleKeyByNode: cycleKeyByNode)
			let rootContext = Context(isInsideSendableScope: false, isInsideActorArgument: mockedTypeIsActor)
			var declarationsToFold = graph.edges(from: 0).map { (node: Int($0), parentContext: rootContext) }
			// The contexts each declaration was folded in, a bit each.
			var foldedContexts = [UInt8](repeating: 0, count: graph.nodes.count)
			// The (declaration, context) states folded, which `GenerationWork` counts with the declarations.
			var statesFolded = 0
			while let (node, parentContext) = declarationsToFold.popLast() {
				guard foldedContexts[node] & parentContext.bit == 0 else { continue }
				foldedContexts[node] |= parentContext.bit
				let declaration = graph.nodes[node]
				let property = world.builtProperties[node - 1]
				if frontier.contains(declaration.key) {
					// The module folds the shared declarations, once per context any world builds them in.
					reachesFrontier(declaration, property, parentContext)
				} else if keyIsOnCycle[Int(cycleKeyByNode[node])] {
					statesFolded += 1
					declarationsToFold += foldPaths(from: node, of: world, parentContext: parentContext, componentByKey: componentByKey)
				} else {
					statesFolded += 1
					// No closer beneath closes on it, so its builder function is `@Sendable` only for its own wrapper.
					let context = fold(declaration, builtFor: property, hasChildren: !graph.edges(from: node).isEmpty, parentContext: parentContext, buildsInSendableFunction: property.propertyType.isSendable, closesCycle: false)
					declarationsToFold += graph.edges(from: node).map { (node: Int($0), parentContext: context) }
				}
			}
			return graph.nodes.count + statesFolded
		}

		/// Folds one place of `declaration`, built for `property` in `parentContext`, which builds children where
		/// `hasChildren`, and returns the context it hands its children, as
		/// `ScopeGenerator.sendableConfigurationTypeNames(ofMockRootOf:)` treats a child.
		mutating func fold(_ declaration: TypeFactsDeclaration, builtFor property: Property, hasChildren: Bool, parentContext: Context, buildsInSendableFunction: Bool, closesCycle: Bool) -> Context {
			let instantiable = declaration.scope.instantiable
			let usesMockInitializer = instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)
			let isInsideSendableScope = parentContext.isInsideSendableScope || buildsInSendableFunction || parentContext.isInsideActorArgument
			if isInsideSendableScope {
				let needsConfigurationStruct = closesCycle
					|| hasChildren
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
				isInsideActorArgument: (instantiable.declarationType == .actorType && !usesMockInitializer) || (parentContext.isInsideActorArgument && property.propertyType.isConstant),
			)
		}

		/// One world's declarations up to its frontier, and their cycle keys.
		struct World {
			let graph: OrderedGraph<TypeFactsDeclaration>
			/// The property each declaration but the root is built for, at the declaration's index less one.
			let builtProperties: [Property]
			let cycleKeyByNode: [Int32]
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
		/// the context it is built in.
		mutating func foldPaths(from start: Int, of world: World, parentContext: Context, componentByKey: [Int32]) -> [(node: Int, parentContext: Context)] {
			let graph = world.graph
			let cycleKeyByNode = world.cycleKeyByNode
			func isSendableWrapper(_ node: Int) -> Bool {
				world.builtProperties[node - 1].propertyType.isSendable
			}
			let component = componentByKey[Int(cycleKeyByNode[start])]
			var places = [PathPlace(node: start, parent: -1, closedOn: -1)]
			// The declarations of other components each place builds, in edge order.
			var exits = [[Int]()]
			// Places are laid out parents first, so a place's children follow it.
			var next = 0
			while next < places.count {
				let place = places[next]
				if place.closedOn < 0 {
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
					graph.nodes[place.node],
					builtFor: world.builtProperties[place.node - 1],
					hasChildren: !graph.edges(from: place.node).isEmpty,
					parentContext: place.parent >= 0 ? contexts[Int(place.parent)] : parentContext,
					buildsInSendableFunction: buildsInSendableFunction[index],
					closesCycle: place.closedOn >= 0,
				)
				contexts.append(context)
				declarationsOfOtherComponents += exits[index].map { (node: $0, parentContext: context) }
			}
			return declarationsOfOtherComponents
		}
	}
}

/// The `Sendable` configurations of each mock root the fold finds beside those the walk of its generator tree finds
/// (`ScopeGenerator.sendableConfigurationTypeNames(ofMockRootOf:)`), handed to `comparesWalk`, which the tests set, never
/// the tool: the two must be equal on every test and fuzzer graph. Whichever of the two mock generation does not read
/// (`MockRootTreeFacts`) runs only where it is set.
public enum TypeFactsSendableConfigurationsObservation {
	@TaskLocal public static var comparesWalk: TaskLocalFunction<@Sendable (TypeFactsSendableConfigurationsComparison) -> Void>?
}

/// One mock root's `Sendable` configurations, from the fold and from the walk.
public struct TypeFactsSendableConfigurationsComparison: Sendable {
	/// The mocked type.
	public let root: String
	/// What mock generation reads: the fold's.
	public let foldedTypeNames: Set<String>
	/// What the walk of the root's generator tree finds.
	public let walkedTypeNames: Set<String>
}
