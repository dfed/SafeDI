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

/// The graph of the declarations a tree that holds places of holes builds – a seam's, or a public mock's – from which
/// the facts that hold for every build of a type are read, never from the tree's paths.
///
/// A node is a declaration: a property, as cycle validation sees it (`Property.asValidatedForDependencyCycles`), with the
/// concrete type it builds, which is what a scope closes a cycle on (`ScopeGeneratorUnderConstruction`). The tree's root
/// is the entry. There is an edge from a declaration to each child of the type it builds: to the child's declaration, and
/// from a site of a hole to the one node that stands for every place. Every path of the tree is a path of the graph that
/// repeats no declaration, and every such path is one of the tree's, since a scope closes a cycle exactly where its
/// declaration is already being built above it.
///
/// An edge whose target is above its source on every path from the entry – the target dominates the source – closes a
/// cycle on every build, so it is never built: such edges are removed. A type's property holds a place when it is a site
/// of a hole, or when its edge out of any declaration of the type is left and its declaration reaches a place in what is
/// left. That is a fact of the type, the same on every path, a path on which the property closes a cycle included. It
/// holds on every path where the property's subtree holds a site, since every edge of the tree's path to the site is
/// left. On a path where it holds none, the property closes a cycle or reaches a place only through a declaration above
/// it: in a tangle of cycles that no type of it always encloses, or in a type that one declaration builds outside a cycle
/// and another builds inside one, whose edge for the property is removed (`T`, built by `Hub`'s `tBuilder` and by the
/// `otherT` of a `U` that `T`'s `uBuilder` builds: the `T` that `otherT` builds always closes `uBuilder`).
///
/// A fill's tree is built with the stack of the seam whose hole it fills (`SeamSignature.Hole.fillPropertyStack`), not
/// with its path in this tree. The graph enters a fill whose tree holds a site as the declaration of the type it builds,
/// with an edge from the call, so a place inside the fill is a place of that type, and the scopes in a fill's tree start
/// their children in their types' order too.
///
/// A call of an inner seam that passes a place up is a place of the enums' graph (`PlacesOfEveryHoleType`), so the call
/// has a case, which holds the inner seam's enum and, in a seam's plain enum, what the calling type binds before the
/// call.
enum SeamDeclarationGraph {
	/// What the graph of one hole type's places says of the types of the tree it was read from, for both of its enums: the
	/// plain enum, whose places are built in plain code, and the `@Sendable` enum, whose places are built inside a `@Sendable`
	/// function, each nested by type.
	struct PlaceHolding<Node: SeamShapingNode> {
		/// The properties of each type that have a case in its plain enum: a place built in plain code, a call there of an inner
		/// seam that hands up its plain enum, or a property built in plain code whose type has a plain enum. A type none of whose
		/// properties has one is absent.
		let plainCasePropertiesByType: [TypeDescription: Set<Property>]
		/// The properties of each type that have a case of their own label in its `@Sendable` enum: a place held in a `Sendable`
		/// wrapper, a call of an inner seam made in a `@Sendable` function of its own that hands up its plain enum, or a property
		/// built in a `@Sendable` function of its own whose type has a plain enum, which the case holds.
		let sendableOwnCasePropertiesByType: [TypeDescription: Set<Property>]
		/// The properties of each type that have a `<label>_Sendable` case in its `@Sendable` enum: a call of an inner seam that
		/// hands up its `@Sendable` enum, or a property whose type has a `@Sendable` enum, which the case holds.
		let sendableBeneathCasePropertiesByType: [TypeDescription: Set<Property>]
		/// The hole type whose places the graph holds.
		let holeType: SeamSignature.HoleType
		/// The type each declaration of a type builds for a property, by the type and the property, for the properties that
		/// are no place.
		let builtTypeByTypeAndProperty: TableByKey<TypeAndProperty, TypeDescription>
		/// The calls of each type with a case per builder they fill in its plain enum: a fill built in plain code whose type has
		/// a plain enum.
		let plainFillCasesByType: [TypeDescription: Set<FillCase>]
		/// The calls of each type with such a case of its own label in its `@Sendable` enum: a fill built in a `@Sendable`
		/// function of its own whose type has a plain enum, which the case holds.
		let sendableOwnFillCasesByType: [TypeDescription: Set<FillCase>]
		/// The calls of each type with a `_Sendable` such case in its `@Sendable` enum: a fill whose type has a `@Sendable` enum.
		let sendableBeneathFillCasesByType: [TypeDescription: Set<FillCase>]
		/// The type each call's fill of a builder builds, by the type that makes the call and the case.
		let fulfillerTypeByTypeAndFillCase: TableByKey<TypeAndFillCase, TypeDescription>
		/// The builds the walk expanded of each type that has a declaration in the graph, up to the first that every hole type's
		/// graph reads (`PlacesOfEveryHoleType`).
		let firstBuildsByType: [TypeDescription: [FirstBuild<Node>]]
		/// The calls that fill a place, of the types of which one has a fill of its own that leads on, by the type each builds
		/// (`FulfillingCall`), in the order the walk first meets them.
		let fulfillingCallsByType: [TypeDescription: [FulfillingCall<Node>]]

		/// The first build the walk expanded of `type` that holds children and that the hole type's graph reads: every such build
		/// of a type that closes no cycle has the same children in the same order, since the order is the type's
		/// (`startsAsCarrier(_:)`).
		func firstBuild(of type: TypeDescription) -> Node? {
			firstBuildsByType[type]?.first { !$0.placeHoleTypes.contains(holeType) }?.generator
		}
	}

	/// One of an inner seam's builders that a call's fill is passed for, by the key of the inner seam's root enum the builder
	/// is handed, and whether a place inside the fill carries the scope value the fill was handed: not where the fill builds
	/// its type in a `@Sendable` builder function of the type's own – the place it fills is held in a `Sendable` wrapper –
	/// which binds nothing the fill was handed, a value bound outside the innermost `@Sendable` function. Fills that differ in
	/// it are cases of their own, so that each case's payload has one type on every route.
	struct FilledBuilder: Hashable {
		let innerKey: SeamSignature.ScopeEnum.Key
		let carriesInnerScope: Bool

		/// The builder as a case of the `@Sendable` family that holds the `@Sendable` enum of what a `@Sendable` function
		/// beneath it builds, which carries no value bound outside that function.
		var withoutInnerScope: FilledBuilder {
			FilledBuilder(innerKey: innerKey, carriesInnerScope: false)
		}
	}

	/// A call of an inner seam, by its property, and one of its builders that the tree fills with a type whose tree leads to
	/// a place: a case of the calling type's enum.
	struct FillCase: Hashable {
		let property: Property
		let filledBuilder: FilledBuilder
	}

	/// A fill case of a type.
	struct TypeAndFillCase: Hashable {
		let type: TypeDescription
		let fillCase: FillCase
	}

	/// An edge from a call's declaration to the declaration of the type a fill of the call builds, whose tree the graph reads
	/// as any other: the fill builds a type of the seam's tree, nested in the case of the call and the builder filled.
	struct FillEdge: Hashable {
		/// The key of the inner seam's root enum the builder the fill is passed for is handed.
		let innerKey: SeamSignature.ScopeEnum.Key
		/// Whether the fill builds its type in a `@Sendable` function of its own: the fill's, the call's builder function, or
		/// the type's own builder function (`fulfillerBuildsInSendableFunction`).
		let inSendableFunction: Bool
		/// Whether the type's own builder function is `@Sendable`: the place the fill fills is held in a `Sendable` wrapper, or a
		/// call inside a `@Sendable` function closes a loop on it that does not call the seam again.
		let fulfillerBuildsInSendableFunction: Bool
		/// Whether the edge is a call's reuse of an enclosing call's fill, which it passes by name: the edge leads to the node of
		/// the type that fill builds, which the enclosing call's own edge reads. The tree closes there by name, never by a
		/// cycle, so the edge is never removed, and takes no part in which declarations dominate others.
		var reusesEnclosingFill = false

		/// The builder the fill is passed for, as its case of the calling type's enum carries it.
		var filledBuilder: FilledBuilder {
			FilledBuilder(innerKey: innerKey, carriesInnerScope: !fulfillerBuildsInSendableFunction)
		}
	}

	/// A property of a type.
	struct TypeAndProperty: Hashable {
		let type: TypeDescription
		let property: Property
	}

	/// A place a child of a scope is to the graph of one hole type's places, an edge it gives its parent's declaration.
	enum PlaceKind: Hashable {
		/// A place built in plain code, or a call there of an inner seam that hands up its plain enum.
		case plainPlace
		/// A place held in a `Sendable` wrapper, or a call made in a `@Sendable` function of its own of an inner seam that hands
		/// up its plain enum.
		case sendablePlace
		/// A call of an inner seam that hands up its `@Sendable` enum.
		case sendableBeneathPlace
	}

	/// What a child of a scope is to the graph of every hole type's places (`PlacesOfEveryHoleType`).
	enum ChildPlaces {
		/// A site of a hole: a place of `holeType`, and no declaration.
		case site(holeType: SeamSignature.HoleType, kind: PlaceKind)
		/// A declaration whose children the graph reads, built in a `@Sendable` function of its own when `inSendableFunction`.
		/// A call of an inner seam that hands up an inner enum of a hole type is, in that hole type's graph, a place instead
		/// (`places`): its own declaration is a node with no edge out, since its children are its fills, which have no
		/// property, so the edge into it changes no other node's dominators and reaches no place. A site of a hole whose
		/// owner and property hold no hole type is a declaration that holds no place, and builds no type, so it adds no edge.
		case declaration(inSendableFunction: Bool, places: [(holeType: SeamSignature.HoleType, kind: PlaceKind)])

		/// The places the child holds: the site's own, or those the declaration's call hands up.
		var places: [(holeType: SeamSignature.HoleType, kind: PlaceKind)] {
			switch self {
			case let .site(holeType, kind):
				[(holeType, kind)]
			case let .declaration(_, places):
				places
			}
		}
	}

	/// An edge between declarations of the graph of every hole type's places: one a child gives its parent's declaration, or
	/// a call's fill. A place is no such edge: the places of each hole type are kept apart (`HeldPlace`).
	enum PlaceEdge: Hashable {
		/// A declaration whose children the graph reads, built in a `@Sendable` function of its own when `inSendableFunction`.
		case declaration(inSendableFunction: Bool)
		/// The same declaration in the plain copy of a function that only a cycle's closing call makes `@Sendable`: the code of a
		/// type that isn't in such a function itself builds the property there, with the plain builders. It counts only where it
		/// leads to a plain place through no `Sendable` wrapper: beneath one, the place takes the `Sendable` builder.
		case declarationInPlainCopyOfCycleFunction
		/// A call's fill of one of the inner seam's builders (`fillEdges`).
		case fill(FillEdge)

		/// Whether the edge, for `property`, builds its target behind a `Sendable` wrapper, or in a fill's `@Sendable` function.
		func crossesSendableWrapper(of property: Property) -> Bool {
			switch self {
			case .declaration, .declarationInPlainCopyOfCycleFunction:
				property.propertyType.isSendable
			case let .fill(fillEdge):
				fillEdge.inSendableFunction
			}
		}

		/// Whether the edge is a call's reuse of an enclosing call's fill (`FillEdge.reusesEnclosingFill`).
		var reusesEnclosingFill: Bool {
			if case let .fill(fillEdge) = self {
				fillEdge.reusesEnclosingFill
			} else {
				false
			}
		}
	}

	/// The graph of every hole type's places in one tree, read with one walk of the tree, from which each hole type's
	/// `PlaceHolding` is found apart. A hole type's graph is the declarations and fills every hole type's graph shares, which
	/// the walk reads once, and the places of that hole type alone: every build of a declaration is read, since whether a
	/// child's builder function is `@Sendable` can differ between them where a lazy cycle makes it so, and the edges of all
	/// of them are joined. An edge whose target dominates its source closes a cycle on every build and is removed, the same
	/// edges for every hole type, since a place's node has no edge out and dominates no other node. So a hole type's
	/// `PlaceHolding` costs the part of the graph that reaches its places, not the tree: read once per hole type, the tree's
	/// walk grew with the hole types times the tree.
	struct PlacesOfEveryHoleType<Node: SeamShapingNode> {
		private struct KindedEdge: Hashable {
			let property: Property
			let target: Int
			let kind: PlaceEdge

			var crossesSendableWrapper: Bool {
				kind.crossesSendableWrapper(of: property)
			}
		}

		/// A build the walk reads: the generator, the node of its declaration, and the hole types whose graph does not read it.
		private struct Visit: Hashable {
			let generator: ObjectIdentifier
			let node: Int
			let placeHoleTypes: Set<SeamSignature.HoleType>
		}

		private struct HoleTypePlace: Hashable {
			let holeType: SeamSignature.HoleType
			let place: HeldPlace
		}

		/// Reads the graph of the tree `root` roots, in which `childPlaces` says what each child of a scope is, and
		/// `fillEdges` says, for a call and whether it fills a place itself, which of its fills the graph enters: each an edge
		/// from the declaration of the type that makes the call, or for a call that fills a place from its own, to the
		/// declaration of the type the fill builds, read as any. `fulfillersHaveLevels` says whether the graph reads the fills of
		/// a call that fills a place, as a library type’s does and a public mock’s doesn’t.
		init(
			treeRootedAt root: Node,
			fulfillersHaveLevels: Bool,
			childPlaces: (_ parent: Node, _ child: Node) -> ChildPlaces,
			fillEdges: (_ call: Node, _ fillsPlace: Bool) -> [(edge: FillEdge, fulfiller: Node)],
		) {
			var nodeIndexByDeclaration = TableByKey<Declaration, Int>()
			var types: [TypeDescription?] = [root.builtInstantiable?.concreteInstantiable, nil, nil, nil]
			var successors: [[KindedEdge]] = [[], [], [], []]
			var seenEdges = Array(repeating: TableByKey<KindedEdge, Void>(), count: 4)
			var seenPlaces = TableByKey<HoleTypePlace, Void>()
			var placesByHoleType = [SeamSignature.HoleType: [HeldPlace]]()
			var firstBuildsByType = [TypeDescription: [FirstBuild<Node>]]()
			var builtTypeByTypeAndProperty = TableByKey<TypeAndProperty, TypeDescription>()
			var fulfillerTypeByTypeAndFillCase = TableByKey<TypeAndFillCase, TypeDescription>()
			var fulfillingCallsByType = [TypeDescription: [FulfillingCall<Node>]]()
			var fulfilledProperties = TableByKey<TypeAndProperty, Void>()
			// The types of those of these calls that have a fill of their own, and the fills of each call.
			var typesFilledAgain = Set<TypeDescription>()
			var fillsOfFulfillers = [(fills: [(edge: FillEdge, fulfiller: Node)], call: Node, property: Property, node: Int)]()
			// Each build with the hole types whose graph does not read it: a call's own, in the graphs where it is a place; and
			// whether a fill builds it.
			var generatorsToVisit = [(generator: root, node: SeamDeclarationGraph.entry, placeHoleTypes: Set<SeamSignature.HoleType>(), fillsPlace: false)]
			/// The node of `declaration`, created when it is new.
			func nodeIndex(of declaration: Declaration) -> Int {
				if let existingNode = nodeIndexByDeclaration[declaration] {
					return existingNode
				}
				let newNode = types.count
				nodeIndexByDeclaration.setValue(newNode, for: declaration)
				types.append(declaration.concreteType)
				successors.append([])
				seenEdges.append(TableByKey())
				return newNode
			}
			func addPlace(of holeType: SeamSignature.HoleType, from source: Int, property: Property, kind: PlaceKind) {
				let place = HoleTypePlace(holeType: holeType, place: HeldPlace(source: source, property: property, kind: kind))
				if seenPlaces.insert(place) {
					placesByHoleType[holeType, default: []].append(place.place)
				}
			}
			/// Adds the edges `fills` of the fills of `call`, which the declaration of `node` makes for `property`, or which is that
			/// declaration itself where it fills a place.
			func add(_ fills: [(edge: FillEdge, fulfiller: Node)], of call: Node, for property: Property, from node: Int) {
				// A fill builds its type with the stack of the seam whose hole it fills, so it never closes on this tree's path.
				for (fillEdge, fulfiller) in fills {
					guard let fulfillerProperty = fulfiller.property, let fulfillerType = fulfiller.builtInstantiable?.concreteInstantiable else { continue }
					let edge = KindedEdge(property: property, target: nodeIndex(of: Declaration(property: fulfillerProperty.asValidatedForDependencyCycles, concreteType: fulfillerType)), kind: .fill(fillEdge))
					let target = edge.target
					if let type = types[node] {
						// The `@Sendable` family's case that holds what a `@Sendable` function beneath the fill builds carries no inner
						// scope, whatever the fill's.
						for filledBuilder in [fillEdge.filledBuilder, fillEdge.filledBuilder.withoutInnerScope] {
							let typeAndFillCase = TypeAndFillCase(type: type, fillCase: FillCase(property: property, filledBuilder: filledBuilder))
							if fulfillerTypeByTypeAndFillCase[typeAndFillCase] == nil {
								fulfillerTypeByTypeAndFillCase.setValue(fulfillerType, for: typeAndFillCase)
							}
						}
					}
					if seenEdges[node].insert(edge) {
						successors[node].append(edge)
					}
					// The enclosing call's fill edge reads what a reused fill builds.
					guard !fillEdge.reusesEnclosingFill else { continue }
					generatorsToVisit.append((fulfiller, target, [], true))
					// A fulfiller that is itself a call handing up an enum of the hole type holds a place, as a child call does: the
					// fill's case then holds that call's enum, or that of the call's own level where its fills lead on too.
					for (holeType, kind) in childPlaces(call, fulfiller).places {
						// A call that hands up its plain enum from a `@Sendable` function is a plain place to the fill, whose edge says
						// it is built in that function (`FillEdge.inSendableFunction`): the fill's case is then of the `@Sendable`
						// family and holds the plain enum, as a child call's own case does. Counted here too, the function would put
						// the case where only a `@Sendable` enum is held, and the call's enum would have no case.
						addPlace(of: holeType, from: target, property: fulfillerProperty, kind: kind == .sendableBeneathPlace ? .sendableBeneathPlace : .plainPlace)
					}
				}
			}
			var closesCycle = false
			var buildsVisited = 0
			defer { GenerationWork.record(buildsVisited, by: .readingPlacesOfEveryHoleType) }
			// A build reads nothing a build of the same generator into the same node with the same hole types read before: a tree
			// read from facts shares one node per route key (`SeamFactsNode`), which every route to it reaches. The set holds one
			// entry per (generator, node, hole types) build this walk visits and dies when `init` returns: the "set of the nodes
			// one building walk has already seen" exception of "Share work by construction" (`.claude/rules/generator-design.md`).
			var visited = TableByKey<Visit, Void>()
			while let (generator, node, placeHoleTypes, fillsPlace) = generatorsToVisit.popLast() {
				guard visited.insert(Visit(generator: ObjectIdentifier(generator), node: node, placeHoleTypes: placeHoleTypes)) else { continue }
				buildsVisited += 1
				// A build beneath which nothing leads to a place holds no children (`SeamFactsNode`), so it has none of the cases' properties.
				if let type = types[node], !generator.children.isEmpty, firstBuildsByType[type]?.last?.placeHoleTypes.isEmpty != true {
					firstBuildsByType[type, default: []].append(FirstBuild(generator: generator, placeHoleTypes: placeHoleTypes))
				}
				// A call that fills a place is the declaration of its node, and its own fills are that declaration's.
				if fulfillersHaveLevels, fillsPlace, generator.calledBuilders != nil, let type = types[node], type != types[SeamDeclarationGraph.entry], let property = generator.property {
					let fills = fillEdges(generator, true)
					if fulfilledProperties.insert(TypeAndProperty(type: type, property: property)) {
						fulfillingCallsByType[type, default: []].append(FulfillingCall(property: property, call: generator))
					}
					if fills.contains(where: { !$0.edge.reusesEnclosingFill }) {
						typesFilledAgain.insert(type)
					}
					fillsOfFulfillers.append((fills, generator, property, node))
					add(fills.filter { !$0.edge.reusesEnclosingFill }, of: generator, for: property, from: node)
				}
				for child in generator.children {
					guard let property = child.property else { continue }
					add(fillEdges(child, false), of: child, for: property, from: node)
					let placesOfChild = childPlaces(generator, child)
					for (holeType, kind) in placesOfChild.places {
						addPlace(of: holeType, from: node, property: property, kind: kind)
					}
					guard case let .declaration(inSendableFunction, places) = placesOfChild, let builtType = child.builtInstantiable?.concreteInstantiable else { continue }
					if let type = types[node] {
						builtTypeByTypeAndProperty.setValue(builtType, for: TypeAndProperty(type: type, property: property))
					}
					let target = nodeIndex(of: Declaration(property: property.asValidatedForDependencyCycles, concreteType: builtType))
					// Only a cycle’s closing call makes the function of a property without a `Sendable` wrapper `@Sendable`.
					// A public mock (`fulfillersHaveLevels` is false) builds that function’s places with the `@Sendable` builder in
					// every round, as in SafeDI 2.4.6, so its plain builder takes no level for them. Item 132 of the 2.4.8 list gives
					// both this rule for libraries (see `TypeBodies.bind`).
					let kinds: [PlaceEdge] = if fulfillersHaveLevels, inSendableFunction, !property.propertyType.isSendable {
						[.declaration(inSendableFunction: true), .declarationInPlainCopyOfCycleFunction]
					} else {
						[.declaration(inSendableFunction: inSendableFunction)]
					}
					for kind in kinds {
						let edge = KindedEdge(property: property, target: target, kind: kind)
						if seenEdges[node].insert(edge) {
							successors[node].append(edge)
						}
					}
					if child.closesPropertyCycle {
						closesCycle = true
					} else {
						generatorsToVisit.append((child, target, Set(places.map(\.holeType)), false))
					}
				}
			}
			// A type whose fills all pass an enclosing call's by name needs a level too where a `@Sendable` function builds it and plain
			// code makes the enclosing call: the function can't read the level that the call was handed. Without one of its own, the
			// place would be `nil` from that round on, and whether a type has only such fills depends on nothing but what the
			// properties of the types around it are called.
			if fillsOfFulfillers.contains(where: { !$0.fills.isEmpty && !(types[$0.node].map(typesFilledAgain.contains) ?? true) }) {
				let isBuiltInPlainCode = Self.nodesBuilt(from: [entry], successors: successors) { !SeamDeclarationGraph.buildsInSendableFunction($0.kind) }
				let isBuiltInSendableFunction = Self.nodesBuilt(from: successors.flatMap { edges in
					edges.lazy.filter { SeamDeclarationGraph.buildsInSendableFunction($0.kind) }.map(\.target)
				}, successors: successors) { _ in true }
				for (fills, _, _, node) in fillsOfFulfillers where isBuiltInSendableFunction[node] {
					let passesFillOfPlainCode = fills.contains { _, fulfiller in
						guard
							let property = fulfiller.property,
							let type = fulfiller.builtInstantiable?.concreteInstantiable,
							let node = nodeIndexByDeclaration[Declaration(property: property.asValidatedForDependencyCycles, concreteType: type)]
						else { return false }
						return isBuiltInPlainCode[node]
					}
					if passesFillOfPlainCode, let type = types[node] {
						typesFilledAgain.insert(type)
					}
				}
			}
			// A reuse of an enclosing call's fill is an edge of a level that exists only where the type has a level for its fills.
			for (fills, call, property, node) in fillsOfFulfillers {
				guard let type = types[node], typesFilledAgain.contains(type) else { continue }
				add(fills.filter(\.edge.reusesEnclosingFill), of: call, for: property, from: node)
			}
			let immediateDominators = ImmediateDominators.find(from: entry, successors: successors.map { edges in
				edges.filter { !$0.kind.reusesEnclosingFill }.map { Edge(property: $0.property, target: $0.target) }
			}, target: \.target)
			// The declarations built outside every `Sendable` wrapper on some way from the entry: only the code of their types can
			// build a property in the plain copy of a cycle's function.
			var isBuiltOutsideSendable = Array(repeating: false, count: successors.count)
			var nodesOutsideSendable = [entry]
			while let node = nodesOutsideSendable.popLast() {
				guard !isBuiltOutsideSendable[node] else { continue }
				isBuiltOutsideSendable[node] = true
				for edge in successors[node] where !edge.crossesSendableWrapper {
					nodesOutsideSendable.append(edge.target)
				}
			}
			// An edge whose target dominates its source closes a cycle on every build: it is removed. A reuse of an enclosing
			// call's fill closes the tree by name, so it is left.
			var predecessorsByLeftEdges = Array(repeating: [PredecessorEdge](), count: successors.count)
			for (source, edges) in successors.enumerated() {
				for edge in edges where edge.kind.reusesEnclosingFill || !SeamDeclarationGraph.dominates(edge.target, source, immediateDominators: immediateDominators) {
					guard isBuiltOutsideSendable[source] || edge.kind != .declarationInPlainCopyOfCycleFunction else { continue }
					predecessorsByLeftEdges[edge.target].append(PredecessorEdge(source: source, property: edge.property, kind: edge.kind))
				}
			}
			self.types = types
			// Deliberate gap: a public mock’s levels keep the members they had, since a test can write such a level itself, and each
			// further member is a parameter that its initializer requires.
			declarationsReachedTogether = closesCycle && fulfillersHaveLevels ? Self.declarationsOfLoopsWithoutOneWayIn(types: types, successors: successors) : [:]
			// Deliberate gap: a public mock’s levels keep the members they had, for the reason above.
			sharesPlainLevels = fulfillersHaveLevels
			loopsThroughFills = fulfillersHaveLevels ? Self.loopsThroughFills(types: types, successors: successors) : LoopsThroughFills()
			self.predecessorsByLeftEdges = predecessorsByLeftEdges
			hasPlainCopyOfCycleFunction = predecessorsByLeftEdges.contains { $0.contains { $0.kind == .declarationInPlainCopyOfCycleFunction } }
			self.placesByHoleType = placesByHoleType
			self.firstBuildsByType = firstBuildsByType
			self.builtTypeByTypeAndProperty = builtTypeByTypeAndProperty
			self.fulfillerTypeByTypeAndFillCase = fulfillerTypeByTypeAndFillCase
			self.fulfillingCallsByType = fulfillingCallsByType.filter { typesFilledAgain.contains($0.key) }
		}

		/// What the graph of `holeType`'s places says of the types of the tree.
		func placeHolding(of holeType: SeamSignature.HoleType) -> PlaceHolding<Node> {
			let places = placesByHoleType[holeType] ?? []
			// The declarations that reach a place of the hole type, each once, in the order they are found.
			var reachedNodes = [Int]()
			// The nodes whose type has a plain enum: a left edge in plain code reaches a place built in plain code. An edge into
			// such a node is a plain place's, or a declaration's or a fill's, each in plain code where it builds its target in no
			// `@Sendable` function of its own; the places held in `Sendable` wrappers have no edges out.
			var reachesPlain = Array(repeating: false, count: types.count)
			// The nodes whose type has a `@Sendable` enum: a left edge reaches a place built in a `@Sendable` function.
			var reachesSendable = Array(repeating: false, count: types.count)
			var nodesToVisit = [(node: Int, isPlain: Bool)]()
			var declarationsRead = 0
			defer { GenerationWork.record(declarationsRead, by: .readingPlacesOfEveryHoleType) }
			// The declarations of a type that `declarationsReachedTogether` holds are reached with the first of them.
			func declarationsReached(with node: Int) -> [Int] {
				guard let declarations = declarationsReachedTogether[node] else { return [node] }
				declarationsRead += declarations.count
				return declarations
			}
			// The types with a plain enum, and until a type has one, its declarations that reach a place only in a `@Sendable`
			// function: they get a member for the plain enum with it (`sharesPlainLevels`).
			var typesWithPlainEnum = Set<TypeDescription>()
			var declarationsWithoutPlainEnumByType = [TypeDescription: [Int]]()
			func reachPlain(_ node: Int) {
				guard !reachesPlain[node] else { return }
				for node in declarationsReached(with: node) where !reachesPlain[node] {
					reachesPlain[node] = true
					if !reachesSendable[node] {
						reachedNodes.append(node)
					}
					nodesToVisit.append((node, true))
					guard sharesPlainLevels, let type = types[node], typesWithPlainEnum.insert(type).inserted else { continue }
					for declaration in declarationsWithoutPlainEnumByType.removeValue(forKey: type) ?? [] {
						declarationsRead += 1
						reachPlain(declaration)
					}
				}
			}
			func reachSendable(_ node: Int) {
				guard !reachesSendable[node] else { return }
				for node in declarationsReached(with: node) where !reachesSendable[node] {
					reachesSendable[node] = true
					if !reachesPlain[node] {
						reachedNodes.append(node)
					}
					nodesToVisit.append((node, false))
					guard sharesPlainLevels, let type = types[node], !reachesPlain[node] else { continue }
					if typesWithPlainEnum.contains(type) {
						reachPlain(node)
					} else {
						declarationsWithoutPlainEnumByType[type, default: []].append(node)
					}
				}
			}
			for place in places {
				if place.kind == .plainPlace {
					reachPlain(place.source)
				} else {
					reachSendable(place.source)
				}
			}
			func visitNodes() {
				while let (node, isPlain) = nodesToVisit.popLast() {
					for predecessor in predecessorsByLeftEdges[node] {
						if isPlain, predecessor.kind == .declarationInPlainCopyOfCycleFunction {
							// The `@Sendable` function that builds the property too has an edge of its own.
							continue
						} else if isPlain, !SeamDeclarationGraph.buildsInSendableFunction(predecessor.kind) {
							reachPlain(predecessor.source)
						} else {
							reachSendable(predecessor.source)
						}
					}
				}
			}
			visitNodes()
			// The nodes that lead to a plain place through no `Sendable` wrapper, the plain copies of a cycle's functions included. They
			// count only where the seam takes a plain builder without them: where it takes the `Sendable` one alone, that one is
			// every place's, and a second would be a parameter more that code people write has to pass.
			var reachesPlainOutsideSendable = Array(repeating: false, count: types.count)
			if hasPlainCopyOfCycleFunction, reachesPlain[SeamDeclarationGraph.entry] {
				var nodesOutsideSendable = [Int]()
				func reachPlainOutsideSendable(_ node: Int) {
					guard !reachesPlainOutsideSendable[node] else { return }
					for node in declarationsReached(with: node) {
						reachesPlainOutsideSendable[node] = true
						nodesOutsideSendable.append(node)
					}
				}
				for place in places where place.kind == .plainPlace {
					reachPlainOutsideSendable(place.source)
				}
				while let node = nodesOutsideSendable.popLast() {
					declarationsRead += 1 + predecessorsByLeftEdges[node].count
					reachPlain(node)
					// A `@Sendable` function of a cycle that code outside every wrapper builds too has an edge for its plain copy.
					for predecessor in predecessorsByLeftEdges[node] where !predecessor.crossesSendableWrapper && !SeamDeclarationGraph.buildsInSendableFunction(predecessor.kind) {
						reachPlainOutsideSendable(predecessor.source)
					}
				}
				visitNodes()
			}
			// The loops with a plain level that no `Sendable` level of the loop leads to: whoever opens such a loop, or a type of it on
			// the way to the one read, hands on the plain level from a `Sendable` one too, also where the loop builds that type again
			// only through a function that a library’s call stores. Which loops they are is known only once every way to a place is.
			let typesHandedFromSendableLevels = typesHandedFromSendableLevels(reachedNodes: reachedNodes, reachesPlain: reachesPlain, declarationsRead: &declarationsRead)
			/// Whether `source`, which builds the declaration at `node` of a loop, hands it the plain level from a `Sendable` one.
			func isHandedFromSendableLevel(_ node: Int, by source: Int) -> Bool {
				guard let loop = loopsThroughFills.loops[node], let type = types[node], let handed = typesHandedFromSendableLevels[loop] else { return false }
				return (loopsThroughFills.loops[source] == loop ? handed.typesHandedInsideLoop : handed.typesHandedByOpeners).contains(type)
			}
			if !typesHandedFromSendableLevels.isEmpty {
				for node in reachedNodes where reachesPlain[node] {
					for predecessor in predecessorsByLeftEdges[node] where isHandedFromSendableLevel(node, by: predecessor.source) {
						reachSendable(predecessor.source)
					}
				}
				visitNodes()
			}
			var plainCasePropertiesByType = [TypeDescription: Set<Property>]()
			var sendableOwnCasePropertiesByType = [TypeDescription: Set<Property>]()
			var sendableBeneathCasePropertiesByType = [TypeDescription: Set<Property>]()
			var plainFillCasesByType = [TypeDescription: Set<FillCase>]()
			var sendableOwnFillCasesByType = [TypeDescription: Set<FillCase>]()
			var sendableBeneathFillCasesByType = [TypeDescription: Set<FillCase>]()
			for place in places {
				guard let type = types[place.source] else { continue }
				switch place.kind {
				case .plainPlace:
					plainCasePropertiesByType[type, default: []].insert(place.property)
				case .sendablePlace:
					sendableOwnCasePropertiesByType[type, default: []].insert(place.property)
				case .sendableBeneathPlace:
					sendableBeneathCasePropertiesByType[type, default: []].insert(place.property)
				}
			}
			for target in reachedNodes {
				for edge in predecessorsByLeftEdges[target] {
					guard let type = types[edge.source] else { continue }
					switch edge.kind {
					case let .fill(fillEdge):
						let fillCase = FillCase(property: edge.property, filledBuilder: fillEdge.filledBuilder)
						if reachesPlain[target] {
							if fillEdge.inSendableFunction {
								sendableOwnFillCasesByType[type, default: []].insert(fillCase)
							} else {
								plainFillCasesByType[type, default: []].insert(fillCase)
								if isHandedFromSendableLevel(target, by: edge.source) {
									sendableOwnFillCasesByType[type, default: []].insert(fillCase)
								}
							}
						}
						if reachesSendable[target] {
							sendableBeneathFillCasesByType[type, default: []].insert(FillCase(property: edge.property, filledBuilder: fillEdge.filledBuilder.withoutInnerScope))
						}
					case let .declaration(inSendableFunction):
						if reachesPlain[target] {
							if inSendableFunction {
								sendableOwnCasePropertiesByType[type, default: []].insert(edge.property)
							} else {
								plainCasePropertiesByType[type, default: []].insert(edge.property)
								if isHandedFromSendableLevel(target, by: edge.source) {
									sendableOwnCasePropertiesByType[type, default: []].insert(edge.property)
								}
							}
						}
						if reachesSendable[target] {
							sendableBeneathCasePropertiesByType[type, default: []].insert(edge.property)
						}
					case .declarationInPlainCopyOfCycleFunction:
						if reachesPlainOutsideSendable[target] {
							plainCasePropertiesByType[type, default: []].insert(edge.property)
						}
					}
				}
			}
			return PlaceHolding(
				plainCasePropertiesByType: plainCasePropertiesByType,
				sendableOwnCasePropertiesByType: sendableOwnCasePropertiesByType,
				sendableBeneathCasePropertiesByType: sendableBeneathCasePropertiesByType,
				holeType: holeType,
				builtTypeByTypeAndProperty: builtTypeByTypeAndProperty,
				plainFillCasesByType: plainFillCasesByType,
				sendableOwnFillCasesByType: sendableOwnFillCasesByType,
				sendableBeneathFillCasesByType: sendableBeneathFillCasesByType,
				fulfillerTypeByTypeAndFillCase: fulfillerTypeByTypeAndFillCase,
				firstBuildsByType: firstBuildsByType,
				fulfillingCallsByType: fulfillingCallsByType,
			)
		}

		/// The loops with a type that they build again in plain code, where no `Sendable` level of the loop has a way to the type’s
		/// plain one: the edges left from the loop’s `@Sendable` functions reach none of its declarations. A type’s level has the
		/// members of all of its declarations, so such a way goes on from each of them. With them the loops whose `@Sendable`
		/// functions read such a level that nothing they run binds (`readsLevelBoundOutside`). Each with the types whose
		/// plain level is handed on from a `Sendable` one. Where the loop is opened at each type that its `@Sendable` functions
		/// read, whoever opens it there hands those on. Otherwise the loop’s types hand them on, also through what fills a
		/// library’s place, so that what a type on the way makes reaches the places of the next round. A type that itself fills a
		/// library’s place gets its case beside the fill’s. No type of the loop has a member for the step back to a type that the
		/// loop is opened at under the same declaration, so whoever opens the loop hands on that type’s level too. Where no way in
		/// plain code leads from the types it is opened at to one of the types read, only whoever opens the loop hands levels on,
		/// and the library writes the ones between out.
		private func typesHandedFromSendableLevels(reachedNodes: [Int], reachesPlain: [Bool], declarationsRead: inout Int) -> [Int: TypesHandedOn] {
			guard !loopsThroughFills.loops.isEmpty else { return [:] }
			declarationsRead += reachedNodes.count
			var plainTargets = [TypeDescription: Set<TypeDescription>]()
			var typesBehindSendableFunctions = [TypeDescription]()
			var typesWithSendableLevel = Set<TypeDescription>()
			var typesOpenedByLoop = [Int: Set<TypeDescription>]()
			var typesBuiltInPlainCodeByLoop = [Int: [TypeDescription: Set<TypeDescription>]]()
			var typesBuiltAgainByLoop = [Int: Set<TypeDescription>]()
			for target in reachedNodes where reachesPlain[target] {
				guard let loop = loopsThroughFills.loops[target], let builtType = types[target] else { continue }
				declarationsRead += predecessorsByLeftEdges[target].count
				for edge in predecessorsByLeftEdges[target] {
					if loopsThroughFills.loops[edge.source] != loop {
						if case .declaration(inSendableFunction: false) = edge.kind {
							typesOpenedByLoop[loop, default: []].insert(builtType)
						}
					} else if SeamDeclarationGraph.buildsInSendableFunction(edge.kind) {
						if typesWithSendableLevel.insert(builtType).inserted {
							typesBehindSendableFunctions.append(builtType)
						}
					} else if let type = types[edge.source] {
						plainTargets[type, default: []].insert(builtType)
						typesBuiltInPlainCodeByLoop[loop, default: [:]][type, default: []].insert(builtType)
						typesBuiltAgainByLoop[loop, default: []].insert(builtType)
					}
				}
			}
			while let type = typesBehindSendableFunctions.popLast() {
				for target in plainTargets[type] ?? [] where typesWithSendableLevel.insert(target).inserted {
					typesBehindSendableFunctions.append(target)
				}
			}
			let loopsWithoutSendableWay = Set(loopsThroughFills.loops.lazy.filter { node, _ in
				reachesPlain[node] && loopsThroughFills.isBuiltInPlainCode.contains(node) && types[node].map { !typesWithSendableLevel.contains($0) } ?? false
			}.map(\.value))
			let typesWithPlainLevel = Set(reachedNodes.lazy.filter { reachesPlain[$0] }.compactMap { types[$0] })
			var typesHandedByLoop = [Int: TypesHandedOn]()
			for (loop, typesOpened) in typesOpenedByLoop {
				guard loopsWithoutSendableWay.contains(loop)
					|| readsLevelBoundOutside(loop: loop, plainTargets: plainTargets, typesWithPlainLevel: typesWithPlainLevel, declarationsRead: &declarationsRead)
				else { continue }
				let typesRead = typesReadInSendableFunctions(of: loop, typesWithPlainLevel: typesWithPlainLevel, declarationsRead: &declarationsRead)
				var typesReached = typesOpened
				var typesToVisit = typesOpened.isSuperset(of: typesRead) ? [] : Array(typesOpened)
				while let type = typesToVisit.popLast() {
					let builtTypes = typesBuiltInPlainCodeByLoop[loop, default: [:]][type, default: []]
					declarationsRead += 1 + builtTypes.count
					typesToVisit += builtTypes.filter { typesReached.insert($0).inserted }
				}
				typesHandedByLoop[loop] = if typesRead.isEmpty || !typesReached.isSuperset(of: typesRead) {
					TypesHandedOn(typesHandedByOpeners: typesOpened, typesHandedInsideLoop: [])
				} else if typesOpened.isSuperset(of: typesRead) {
					TypesHandedOn(typesHandedByOpeners: typesRead, typesHandedInsideLoop: [])
				} else {
					TypesHandedOn(typesHandedByOpeners: typesRead.union(typesOpened.subtracting(typesBuiltAgainByLoop[loop] ?? [])), typesHandedInsideLoop: typesRead)
				}
			}
			return typesHandedByLoop
		}

		/// Whether a `@Sendable` function of `loop` reads the plain level of a type that nothing it runs binds: something that it
		/// builds takes a step back to the type, no declaration of what it builds has that step among the edges left, and not every
		/// way there from what the function itself builds passes the type. The ways lead through types without a plain level too, which
		/// hand on the level of what they build. A type that a `@Sendable` function of the loop builds itself is no such type: whoever
		/// opens that function reads the type’s plain level from a `Sendable` one.
		private func readsLevelBoundOutside(
			loop: Int,
			plainTargets: [TypeDescription: Set<TypeDescription>],
			typesWithPlainLevel: Set<TypeDescription>,
			declarationsRead: inout Int,
		) -> Bool {
			// What the loop’s `@Sendable` functions build themselves, and then what plain code beneath them builds. The functions are
			// the first node of the graph, before all of these.
			var nodes = loopsThroughFills.targetsInSendableFunctions[loop, default: []].sorted()
			var stepsLeft = [nodes.indices.map { $0 + 1 }]
			let typeInSendableFunctionCount = nodes.count
			var indices = [Int: Int]()
			for (index, node) in nodes.enumerated() {
				indices[node] = index + 1
			}
			var stepsBack = [(source: Int, target: Int)]()
			while stepsLeft.count <= nodes.count {
				let source = stepsLeft.count
				let node = nodes[source - 1]
				let targets = loopsThroughFills.targetsInPlainCode[node, default: []]
				let targetsLeft = types[node].flatMap { plainTargets[$0] } ?? []
				declarationsRead += 1 + targets.count
				var steps = [Int]()
				for target in targets {
					if let type = types[target], typesWithPlainLevel.contains(type), !targetsLeft.contains(type) {
						stepsBack.append((source, target))
					} else if let index = indices[target] {
						steps.append(index)
					} else {
						nodes.append(target)
						indices[target] = nodes.count
						steps.append(nodes.count)
					}
				}
				stepsLeft.append(steps)
			}
			let dominatorTree = DominatorTree(immediateDominators: ImmediateDominators.find(from: 0, successors: stepsLeft, target: \.self), root: 0)
			return stepsBack.contains { source, target in
				guard let index = indices[target] else { return true }
				return index > typeInSendableFunctionCount && !dominatorTree.dominates(index, source)
			}
		}

		/// The types of a loop whose plain level is handed on from a `Sendable` one.
		private struct TypesHandedOn {
			/// The types whose plain level whoever opens the loop hands on.
			let typesHandedByOpeners: Set<TypeDescription>
			/// The types whose plain level the types of the loop that build them hand on.
			let typesHandedInsideLoop: Set<TypeDescription>
		}

		/// The types whose plain level the `@Sendable` functions of `loop` read: those that they build, or that a type without a
		/// plain level builds, which hands on the level of the type beneath it.
		private func typesReadInSendableFunctions(of loop: Int, typesWithPlainLevel: Set<TypeDescription>, declarationsRead: inout Int) -> Set<TypeDescription> {
			var toVisit = Array(loopsThroughFills.targetsInSendableFunctions[loop, default: []])
			var visited = Set(toVisit)
			var typesRead = Set<TypeDescription>()
			while let node = toVisit.popLast() {
				declarationsRead += 1
				if let type = types[node], typesWithPlainLevel.contains(type) {
					typesRead.insert(type)
				} else {
					let targets = loopsThroughFills.targetsInPlainCode[node, default: []]
					declarationsRead += targets.count
					toVisit += targets.filter { visited.insert($0).inserted }
				}
			}
			return typesRead
		}

		/// By node, whether some way from one of `nodes` leads to it along the edges that `follows` says to go down.
		private static func nodesBuilt(from nodes: [Int], successors: [[KindedEdge]], follows: (KindedEdge) -> Bool) -> [Bool] {
			var isBuilt = Array(repeating: false, count: successors.count)
			var toVisit = nodes
			var steps = successors.count
			while let node = toVisit.popLast() {
				guard !isBuilt[node] else { continue }
				isBuilt[node] = true
				steps += successors[node].count
				toVisit += successors[node].lazy.filter(follows).map(\.target)
			}
			GenerationWork.record(steps, by: .readingPlacesOfEveryHoleType)
			return isBuilt
		}

		/// The declarations of each type that stands in a loop which no single type leads into, by each of them.
		///
		/// A type has one enum for all its declarations. Where one type leads into a loop, the level that a way round comes back
		/// to is that type’s, which holds nothing made on the way, so the round before’s serves again. Where a loop is opened at
		/// two of its types, the way round to one of them passes the other, which can make a value anew. The edges left then lead
		/// one declaration of a type to the place and another only back into the loop, and the level that the other makes needs
		/// a member as well: without it, the next round is handed the level of the round before with that round’s values.
		private static func declarationsOfLoopsWithoutOneWayIn(types: [TypeDescription?], successors: [[KindedEdge]]) -> [Int: [Int]] {
			var declarationsByType = [TypeDescription: [Int]]()
			var firstDeclarations = Array(types.indices)
			for (node, type) in types.enumerated() {
				guard let type else { continue }
				declarationsByType[type, default: []].append(node)
				firstDeclarations[node] = declarationsByType[type]?.first ?? node
			}
			let declarationsOfRepeatedTypes = declarationsByType.values.filter { $0.count > 1 }
			guard !declarationsOfRepeatedTypes.isEmpty else { return [:] }
			// The graph of the types, each at its first declaration. It reads each edge once more, which the walk that found it
			// counted.
			var successorsOfTypes = Array(repeating: Set<Int>(), count: types.count)
			for (source, edges) in successors.enumerated() {
				for edge in edges where !edge.kind.reusesEnclosingFill {
					successorsOfTypes[firstDeclarations[source]].insert(firstDeclarations[edge.target])
				}
			}
			let dominatorTree = DominatorTree(immediateDominators: ImmediateDominators.find(from: entry, successors: successorsOfTypes.map { $0.sorted() }, target: \.self), root: entry)
			let components = ScopeGenerator.stronglyConnectedComponents(of: successorsOfTypes.enumerated().map { source, targets in
				targets.filter { !dominatorTree.dominates($0, source) }
			})
			var typeCounts = [Int: Int]()
			for (node, component) in components.enumerated() where firstDeclarations[node] == node {
				typeCounts[component, default: 0] += 1
			}
			var declarationsReachedTogether = [Int: [Int]]()
			for declarations in declarationsOfRepeatedTypes where typeCounts[components[declarations[0]], default: 0] > 1 {
				for declaration in declarations {
					declarationsReachedTogether[declaration] = declarations
				}
			}
			return declarationsReachedTogether
		}

		/// The loops that lead through what fills a library type’s place and through a `@Sendable` function.
		///
		/// Such a loop hands on the plain level of a type that it builds again in plain code, through a function that the library’s
		/// call stores and a `@Sendable` function has to read. The plain level that the first round is built with can’t be read
		/// there, so whoever builds the type from outside the loop needs a `Sendable` level with a case that holds the plain one.
		private static func loopsThroughFills(types: [TypeDescription?], successors: [[KindedEdge]]) -> LoopsThroughFills {
			guard successors.contains(where: { $0.contains { SeamDeclarationGraph.buildsInSendableFunction($0.kind) } }) else { return LoopsThroughFills() }
			// One node stands for all declarations of a type, which has one level for all of them.
			var firstDeclarationByType = [TypeDescription: Int]()
			var firstDeclarations = Array(types.indices)
			for (node, type) in types.enumerated() {
				guard let type else { continue }
				if let firstDeclaration = firstDeclarationByType[type] {
					firstDeclarations[node] = firstDeclaration
				} else {
					firstDeclarationByType[type] = node
				}
			}
			var successorsOfTypes = Array(repeating: Set<Int>(), count: types.count)
			var steps = types.count
			for (source, edges) in successors.enumerated() {
				steps += 2 * edges.count
				for edge in edges where !edge.kind.reusesEnclosingFill {
					successorsOfTypes[firstDeclarations[source]].insert(firstDeclarations[edge.target])
				}
			}
			GenerationWork.record(steps, by: .readingPlacesOfEveryHoleType)
			let components = ScopeGenerator.stronglyConnectedComponents(of: successorsOfTypes)
			var loopsWithFills = Set<Int>()
			var loopsThroughSendableFunctions = Set<Int>()
			var typesBuiltInPlainCode = Set<Int>()
			var targetsInSendableFunctions = [Int: Set<Int>]()
			var targetsInPlainCode = [Int: Set<Int>]()
			for (source, edges) in successors.enumerated() {
				let loop = components[firstDeclarations[source]]
				for edge in edges where !edge.kind.reusesEnclosingFill && components[firstDeclarations[edge.target]] == loop {
					if case .fill = edge.kind {
						loopsWithFills.insert(loop)
					}
					if SeamDeclarationGraph.buildsInSendableFunction(edge.kind) {
						loopsThroughSendableFunctions.insert(loop)
						targetsInSendableFunctions[loop, default: []].insert(firstDeclarations[edge.target])
					} else {
						typesBuiltInPlainCode.insert(firstDeclarations[edge.target])
						targetsInPlainCode[firstDeclarations[source], default: []].insert(firstDeclarations[edge.target])
					}
				}
			}
			var loopsThroughFills = LoopsThroughFills()
			for (loop, targets) in targetsInSendableFunctions where loopsWithFills.contains(loop) {
				loopsThroughFills.targetsInSendableFunctions[loop] = targets
			}
			loopsThroughFills.targetsInPlainCode = targetsInPlainCode
			for (node, firstDeclaration) in firstDeclarations.enumerated() {
				let loop = components[firstDeclaration]
				guard loopsWithFills.contains(loop), loopsThroughSendableFunctions.contains(loop) else { continue }
				loopsThroughFills.loops[node] = loop
				if typesBuiltInPlainCode.contains(firstDeclaration) {
					loopsThroughFills.isBuiltInPlainCode.insert(node)
				}
			}
			return loopsThroughFills
		}

		/// The loops that `loopsThroughFills(types:successors:)` finds.
		private struct LoopsThroughFills {
			/// By declaration on such a loop, the loop as a number.
			var loops = [Int: Int]()
			/// Those of the declarations whose type the loop builds in plain code.
			var isBuiltInPlainCode = Set<Int>()
			/// By loop, what its `@Sendable` functions build of it. Here the first declaration of a type stands for all of them.
			var targetsInSendableFunctions = [Int: Set<Int>]()
			/// What each type builds of its loop in plain code, by the first declarations too.
			var targetsInPlainCode = [Int: Set<Int>]()
		}

		private let loopsThroughFills: LoopsThroughFills
		/// By declaration of a type in a loop that no single type leads into, all declarations of that type.
		private let declarationsReachedTogether: [Int: [Int]]
		/// Whether every declaration that reaches a place has a member for its type’s plain level once the type has one.
		///
		/// Where a call closes a loop from inside a `@Sendable` function, one declaration of a type can reach a place only through
		/// that function and another in plain code. The generated code builds the type with one function for both, which takes
		/// the plain level, so whoever builds the first declaration needs a member for that level as well: without it, the first
		/// round on that way was handed a level that gives `nil`, and its place stayed empty.
		private let sharesPlainLevels: Bool
		/// The type each node's declaration builds, by node, `nil` for the nodes of the places.
		private let types: [TypeDescription?]
		/// The left edges into each node from a declaration, the places' aside.
		private let predecessorsByLeftEdges: [[PredecessorEdge]]
		/// Whether an edge leads into the plain copy of a cycle's function (`PlaceEdge.declarationInPlainCopyOfCycleFunction`).
		private let hasPlainCopyOfCycleFunction: Bool
		/// The edges into the places of each hole type, each once.
		private let placesByHoleType: [SeamSignature.HoleType: [HeldPlace]]
		private let firstBuildsByType: [TypeDescription: [FirstBuild<Node>]]
		private let builtTypeByTypeAndProperty: TableByKey<TypeAndProperty, TypeDescription>
		private let fulfillerTypeByTypeAndFillCase: TableByKey<TypeAndFillCase, TypeDescription>
		private let fulfillingCallsByType: [TypeDescription: [FulfillingCall<Node>]]
	}

	/// An edge as its target reads it: the declaration it comes from, the child's property, and what the child is.
	struct PredecessorEdge: Hashable {
		let source: Int
		let property: Property
		let kind: PlaceEdge

		var crossesSendableWrapper: Bool {
			kind.crossesSendableWrapper(of: property)
		}
	}

	/// A place of one hole type as the graph reads it: the declaration that holds it, the child's property, and its kind.
	struct HeldPlace: Hashable {
		let source: Int
		let property: Property
		let kind: PlaceKind
	}

	/// A build of a type the walk expanded and that holds children, with the hole types whose graphs do not read it: a call's own build, in the graphs
	/// of the hole types it hands up an inner enum of, where it is a place. A type's builds are kept up to the first that
	/// every graph reads.
	struct FirstBuild<Node: SeamShapingNode> {
		let generator: Node
		let placeHoleTypes: Set<SeamSignature.HoleType>
	}

	/// A call that fills a place of an enclosing call, for `property`. Where one of a type's has a fill of its own that leads on
	/// to a place, the type has a level, with a case for what each call hands up and one for each builder it fills, as the
	/// level of a type that makes a call has. Every fill of one property's place in a tree fills the same builders of the call.
	struct FulfillingCall<Node: SeamShapingNode> {
		let property: Property
		let call: Node
	}

	/// Whether an edge of `kind` builds its target in a `@Sendable` function of its own.
	fileprivate static func buildsInSendableFunction(_ kind: PlaceEdge) -> Bool {
		switch kind {
		case let .declaration(inSendableFunction):
			inSendableFunction
		case .declarationInPlainCopyOfCycleFunction:
			false
		case let .fill(fillEdge):
			fillEdge.inSendableFunction
		}
	}

	// MARK: Private

	/// A node of the graph: a property, as cycle validation sees it, with the concrete type it builds.
	private struct Declaration: Hashable {
		let property: Property
		let concreteType: TypeDescription
	}

	/// An edge of the graph, from a declaration to a child of the type it builds.
	private struct Edge {
		/// The child's property: `nil` for the edge from a call to the place its fill's tree holds.
		let property: Property?
		/// The child's node.
		let target: Int
	}

	/// The node of the tree's root.
	private static let entry = 0

	/// Whether `dominator` is on every path from the entry to `node`, `node` itself included, `node` being reached from the
	/// entry.
	private static func dominates(_ dominator: Int, _ node: Int, immediateDominators: [Int]) -> Bool {
		var current = node
		while current != dominator {
			guard current != entry else { return false }
			current = immediateDominators[current]
		}
		return true
	}
}
