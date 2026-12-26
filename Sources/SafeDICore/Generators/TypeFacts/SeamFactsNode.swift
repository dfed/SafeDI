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

/// A scope of a seam's tree as the seam's facts give it, which the shaping of the seam's builders reads in place of the
/// tree's generator (`SeamShapingNode`), so the seam's signature is shaped without the tree.
///
/// The nodes are found per route key (`SeamRouteKey`), each key's children once: every route to a key builds the same
/// subtree, so the nodes of the steps to one key share its children, and the work is one visit of each key's edges. A
/// child the walk of places would not enter (`SeamRouteChild.leadsOn`) is a leaf: a place, an alias, a call that passes no
/// builder up and holds no place, a closing. Members the facts give no answer for yet are at their defaults, which the
/// composed gate of the tests counts as their own classes (`SeamComposedBuildersComparison`).
final class SeamFactsNode: SeamShapingNode {
	/// The node of the seam's root, its children found once per route key.
	/// - Parameter walk: The seam's walk, not yet stepped, where the caller made it for the seam's own sites too
	///   (`SeamSiteWalk.ownSites`): a copy shares its tables, so the seam makes them once.
	/// - Parameter cycleParameters: The cycle parameters of the seam's world, where the caller solved them already
	///   (`SeamAssembledPlaces.variantCycleParameters`).
	/// - Parameter placesLeftNil: The places the nodes hold as if nothing were asked for them.
	static func root(of view: SeamFactsView, walk: SeamSiteWalk? = nil, cycleParameters solvedCycleParameters: SeamPlacesCycleParameters? = nil, leavingOut placesLeftNil: Set<LeftOutPlace> = []) -> SeamFactsNode {
		// One cycle fold per world gives each place's function its parameters.
		let cycleParameters = solvedCycleParameters ?? SeamPlacesCycleParameters(world: view.world, solvesCycleFunctionParameters: true)
		var nodes = KeyedNodes(walk: walk ?? SeamSiteWalk(view: view), world: view.world, rootVariant: view.rootVariant, cycleParameters: cycleParameters, placesLeftNil: placesLeftNil)
		return nodes.node(of: nodes.walk.rootKey, step: nil)
	}

	/// A place of `ownerType`, or one that the call of the library type `ownerType` hands up from `site` in its tree.
	struct LeftOutPlace: Hashable {
		let ownerType: TypeDescription?
		let property: Property
		let site: SeamSignature.Hole.Site?
	}

	var children: [SeamFactsNode] {
		childrenSlot.value
	}

	let property: Property?
	let builtInstantiable: Instantiable?
	let holeSite: (property: Property, erasedToConcreteExistential: Bool)?
	let fillHole: SeamSignature.Hole?
	let fillEmitsCode: Bool
	let buildsInSendableFunction: Bool
	let passedUpHoles: [SeamSignature.Hole]
	let calledBuilders: CalledBuilders?
	let containsBuildSite: Bool
	let passesUpBuilder: Bool
	let holdsCallReenteringEnclosingFill: Bool
	let enclosingFillsPassed: [(key: String, calledHole: SeamSignature.Hole)]
	let closesPropertyCycle: Bool
	let levelCycleParameters: [DependencyTreeGenerator.LevelCycleParameter]
	let reboundProperties: [Property]
	/// The properties every receiver in the scope's tree, and in what fills a place in it, receives only if available,
	/// unwrapped, from the facts' receives (`TypeFactsGraph.receives`); empty for a scope whose builder function rebinds
	/// nothing (`DependencyTreeGenerator.reboundPropertiesOfAnyBuild(inTreeRootedAt:)` is the one reader).
	let onlyIfAvailableUnwrappedReceivedProperties: Set<Property>

	var fillKey: String? {
		fillHole.map(ScopeGenerator.fillKey(of:))
	}

	var declaresCycleParameters: Bool {
		!levelCycleParameters.isEmpty && !closesPropertyCycle
	}

	func shapingChildren(propertiesGeneratedLater _: Set<Property>) -> [SeamShapingChild<SeamFactsNode>] {
		// The facts' build order is the generated code's (`TypeFactsEdge.buildPosition`).
		childIndicesInBuildOrder.map { SeamShapingChild(node: children[$0], propertiesGeneratedLater: []) }
	}

	func buildsInSendableFunction(ofFill fill: SeamFactsNode) -> Bool {
		fill.opensSendableFunction
	}

	func areMembersOfOneLoop(childAt childIndex: Int, _ otherIndex: Int) -> Bool {
		loopByChild[childIndex] >= 0 && loopByChild[childIndex] == loopByChild[otherIndex]
	}

	// MARK: Private

	/// Never inlined: with the slot of `children`, inlining it into `KeyedNodes.node(of:step:children:)` ended Swift 6.2.3's
	/// optimized build ("Found a leaked owned value that was never consumed").
	@inline(never)
	private init(
		children: [SeamFactsNode],
		childIndicesInBuildOrder: [Int],
		loopByChild: [Int32],
		property: Property?,
		builtInstantiable: Instantiable?,
		holeSite: (property: Property, erasedToConcreteExistential: Bool)? = nil,
		fillHole: SeamSignature.Hole? = nil,
		fillEmitsCode: Bool = true,
		opensSendableFunction: Bool,
		passedUpHoles: [SeamSignature.Hole] = [],
		calledBuilders: CalledBuilders? = nil,
		enclosingFillsPassed: [(key: String, calledHole: SeamSignature.Hole)] = [],
		builderFunction: BuilderFunction = BuilderFunction(),
	) {
		childrenSlot = DeferredReleaseSlot(children)
		self.childIndicesInBuildOrder = childIndicesInBuildOrder
		self.loopByChild = loopByChild
		self.property = property
		self.builtInstantiable = builtInstantiable
		self.holeSite = holeSite
		self.fillHole = fillHole
		self.fillEmitsCode = fillEmitsCode
		self.opensSendableFunction = opensSendableFunction
		// A fill's own function is the call's to say (`buildsInSendableFunction(ofFill:)`).
		buildsInSendableFunction = fillHole == nil && opensSendableFunction
		self.passedUpHoles = passedUpHoles
		self.calledBuilders = calledBuilders
		self.enclosingFillsPassed = enclosingFillsPassed
		closesPropertyCycle = builderFunction.closesCycle
		levelCycleParameters = builderFunction.cycleParameters
		reboundProperties = builderFunction.reboundProperties
		onlyIfAvailableUnwrappedReceivedProperties = builderFunction.onlyIfAvailableUnwrappedReceivedProperties
		containsBuildSite = holeSite != nil || children.contains(where: \.containsBuildSite)
		passesUpBuilder = !passedUpHoles.isEmpty || children.contains(where: \.passesUpBuilder)
		holdsCallReenteringEnclosingFill = !enclosingFillsPassed.isEmpty || children.contains(where: \.holdsCallReenteringEnclosingFill)
	}

	/// The children, which are released one at a time: a node that released its own from within its release needed a frame per
	/// scope of a seam's tree.
	private let childrenSlot: DeferredReleaseSlot<[SeamFactsNode]>
	/// The indices of `children` in the order the generated code builds them.
	private let childIndicesInBuildOrder: [Int]
	/// The loop of builders each child is a member of (`TypeFactsEdge.loop`), -1 for none, by child index.
	private let loopByChild: [Int32]
	/// Whether the step to this scope opens a `@Sendable` function of its own.
	private let opensSendableFunction: Bool

	/// What the builder function of a property's scope binds at its top, or that the scope closes a cycle on an enclosing
	/// one and builds nothing: none of it for a root, a fill's own scope, a hole or an alias.
	private struct BuilderFunction {
		var closesCycle = false
		var cycleParameters = [DependencyTreeGenerator.LevelCycleParameter]()
		var reboundProperties = [Property]()
		var onlyIfAvailableUnwrappedReceivedProperties = Set<Property>()
	}

	/// The nodes of a seam's tree by route key, each key's children found once.
	private struct KeyedNodes {
		var walk: SeamSiteWalk
		let world: TypeFactsGraph
		let rootVariant: VariantID
		let cycleParameters: SeamPlacesCycleParameters
		let placesLeftNil: Set<LeftOutPlace>
		/// The declarations of the route to the scope whose children are being found, root first: what decides the place of
		/// a function a cycle closes on (`TypeFactsVariantCycleParameters.placeMembers(of:in:in:)`). A fill's own scope adds
		/// none, as what it builds is a callee of the call's declaration.
		var declarationsAbove = [DeclarationID]()
		/// Each key's children, by edge index for a scope of its own, or the one child a fill builds.
		var childrenByKey = [SeamRouteKey: [SeamFactsNode]]()
		/// What the calls beneath a key's scope close on above it, for the keys that `closings(of:)` was asked about.
		var closingsByKey = [SeamRouteKey: Closings]()

		/// The node of the scope `key`, reached by the step `step` from its parent, `nil` for the seam's root.
		mutating func node(of key: SeamRouteKey, step: SeamSiteWalkStep.OwnPart?) -> SeamFactsNode {
			node(of: key, step: step, children: children(of: key))
		}

		/// The node of the scope `key`, reached by the step `step` from its parent, whose children are `children`.
		private mutating func node(of key: SeamRouteKey, step: SeamSiteWalkStep.OwnPart?, children: [SeamFactsNode]) -> SeamFactsNode {
			if let step, case let .fill(_, emitsCode) = step.kind {
				return SeamFactsNode(
					children: children,
					childIndicesInBuildOrder: children.isEmpty ? [] : [0],
					loopByChild: [-1],
					property: nil,
					builtInstantiable: nil,
					fillHole: walk.filledHole(ofEdge: step.level),
					fillEmitsCode: emitsCode,
					opensSendableFunction: step.opensSendableFunction,
				)
			}
			let declaration = world.declaration(of: key.variant)
			let scope = world.graph.nodes[Int(declaration)].scope
			let edgeFacts = walk.tree.edgeFacts(from: declaration, in: world)
			let passedUpHoles = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
				switch argument {
				case let .passUp(hole):
					placesLeftNil.contains(LeftOutPlace(ownerType: scope.instantiable.concreteInstantiable, property: hole.property, site: hole.site)) ? nil : hole
				case .fill:
					nil
				}
			}
			let stepInRoute = step?.step(after: nil)
			return SeamFactsNode(
				children: children,
				childIndicesInBuildOrder: edgeFacts.indices.sorted { edgeFacts[$0].buildPosition < edgeFacts[$1].buildPosition }.map { $0 - edgeFacts.startIndex },
				loopByChild: edgeFacts.map(\.loop),
				property: stepInRoute.flatMap { walk.sitePathSegment(of: $0).last },
				builtInstantiable: scope.instantiable,
				opensSendableFunction: stepInRoute.map { opensSendableFunction(of: $0, building: key) } ?? false,
				passedUpHoles: passedUpHoles,
				calledBuilders: scope.calledBuilders,
				// The enclosing fill's own key, which names another seam's place where the enclosing call calls another seam.
				enclosingFillsPassed: walk.reenteredFills(of: key).compactMap { reentered in
					reentered.hole.map { (key: walk.keyOfFillPassed(for: reentered.reusedFill), calledHole: $0) }
				},
				builderFunction: step == nil ? BuilderFunction() : builderFunction(of: key.variant, closesCycle: false),
			)
		}

		/// What the builder function of a property's scope that builds `variant` beneath `declarationsAbove` binds at its top:
		/// the parameters its place's function takes where a lazy cycle closes on it, and the members of loops it makes
		/// again. A scope that closes a cycle declares no function.
		func builderFunction(of variant: VariantID, closesCycle: Bool) -> BuilderFunction {
			guard !closesCycle else { return BuilderFunction(closesCycle: true) }
			let declaration = world.declaration(of: variant)
			let parameters = cycleParameters.solved.map { solved in
				solved.parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: solved.placeMembers(of: declaration, in: declarationsAbove, in: world)))
			} ?? []
			let reboundProperties = cycleParameters.reboundProperties(atVariant: variant, in: walk.tree, rootVariant: rootVariant, takingCycleParameters: parameters, of: world).map(\.property)
			return BuilderFunction(
				cycleParameters: parameters.map { parameter in
					DependencyTreeGenerator.LevelCycleParameter(property: parameter.parameter.property, receivingType: parameter.receiver.type, declarationLocation: parameter.receiver.declarationLocation)
				},
				reboundProperties: reboundProperties,
				onlyIfAvailableUnwrappedReceivedProperties: reboundProperties.isEmpty ? [] : world.receives.onlyIfAvailableUnwrappedIncludingFills(inRow: Int(declaration), properties: world.propertyTable),
			)
		}

		/// The children of `key`'s scope, found once per key: by edge index, a node where the walk of places enters the edge
		/// and a leaf elsewhere; for a fill's own scope, what the fill builds where the walk enters it. A loop over a stack of
		/// the scopes whose children are being found, not a recursion: a seam's tree a few hundred scopes deep overflowed the
		/// stack of a test's thread with a frame per scope. Only the root's node asks, once, so the loop reads the found keys
		/// itself.
		private mutating func children(of key: SeamRouteKey) -> [SeamFactsNode] {
			var frames = [enterChildren(of: key)]
			// The keys of `frames`: asking each frame made a chain of scopes cost the square of its length.
			var openKeys: Set = [key]
			var children = [SeamFactsNode]()
			while let top = frames.indices.last {
				guard frames[top].nextChild < frames[top].routeChildren.count else {
					let frame = frames.removeLast()
					openKeys.remove(frame.key)
					if frame.key.fillEdge < 0 {
						declarationsAbove.removeLast()
					}
					children = frame.childByEdge.keys.sorted().compactMap { frame.childByEdge[$0] }
					childrenByKey[frame.key] = children
					continue
				}
				// A fill's own scope holds what the fill builds only where the walk enters it; any other scope one child per
				// edge, by edge index, though `children(of:)` hands them in build order.
				let child = frames[top].routeChildren[frames[top].nextChild]
				// Where the walk goes down only some routes, a scope no visit of it has the key of is read as another visit builds it,
				// and as closed where that leads back to a scope whose children are being found.
				if !child.isHole, child.leadsOn, let childKey = child.childKey.map(walk.keyVisited(for:)), childrenByKey[childKey] != nil || !openKeys.contains(childKey) {
					guard let childChildren = childrenByKey[childKey] else {
						// The child's children first; the child's node follows when its frame is done.
						frames.append(enterChildren(of: childKey))
						openKeys.insert(childKey)
						continue
					}
					frames[top].childByEdge[child.edgeIndex] = node(of: childKey, step: child.step, children: childChildren)
				} else if frames[top].key.fillEdge < 0 {
					frames[top].childByEdge[child.edgeIndex] = SeamFactsNode.leaf(atEdge: SeamPlacesLevelID(variant: frames[top].key.variant, edge: child.edgeIndex), builderFunction: builderFunction(of: child.step.callee, closesCycle: child.closesCycle || child.childKey != nil && child.leadsOn), in: world, walk: walk, leavingOut: placesLeftNil)
				}
				frames[top].nextChild += 1
			}
			// The last frame done is `key`'s own.
			return children
		}

		/// A scope whose children are being found: the walk's children of its key, the next to visit, and the nodes found so
		/// far by edge index.
		private struct ChildrenFrame {
			let key: SeamRouteKey
			let routeChildren: [SeamRouteChild]
			var nextChild = 0
			var childByEdge = [Int32: SeamFactsNode]()
		}

		/// The frame of `key`'s scope, its declaration on the route above the scopes beneath it.
		private mutating func enterChildren(of key: SeamRouteKey) -> ChildrenFrame {
			let routeChildren = walk.children(of: key)
			if key.fillEdge < 0 {
				declarationsAbove.append(world.declaration(of: key.variant))
			}
			return ChildrenFrame(key: key, routeChildren: routeChildren)
		}

		/// Whether the own builder function of the scope `key`, which `step` builds, is `@Sendable`. The fill's function is the
		/// call's to say, so what a fill builds has a `@Sendable` function of its own only where the filled property is a
		/// `Sendable` wrapper, or where a call inside a `@Sendable` function closes a loop on it: each later round then runs in
		/// that function, and reads the places beneath the fill there.
		private mutating func opensSendableFunction(of step: SeamSiteWalkStep, building key: SeamRouteKey) -> Bool {
			switch step.kind {
			case .property, .fill:
				step.opensSendableFunction
			case .filled:
				if walk.sitePathSegment(of: step).last?.propertyType.isSendable == true {
					true
				} else if walk.tree.isMadeSendableByClosingCall(step.callee, in: world) {
					// The world says it of the type wherever it is built. On this route the loop may lead through the library whose
					// place is filled: that calls the library again, and its new levels hold what that round binds.
					closings(of: key).insideSendableFunction.contains(world.cycle(of: world.declaration(of: step.callee)))
				} else {
					false
				}
			}
		}

		/// What the calls beneath the scope of `key` close on above it, found once per key. It goes down each child, also one
		/// that leads to no place, since that may close the loop. A loop over a stack, as in `children(of:)`.
		private mutating func closings(of key: SeamRouteKey) -> Closings {
			var frames = [ClosingsFrame(key: key, routeChildren: walk.children(of: key))]
			var openKeys: Set = [key]
			var closings = Closings()
			while let top = frames.indices.last {
				guard frames[top].nextChild < frames[top].routeChildren.count else {
					let frame = frames.removeLast()
					openKeys.remove(frame.key)
					closings = frame.closings
					closingsByKey[frame.key] = closings
					continue
				}
				let child = frames[top].routeChildren[frames[top].nextChild]
				let cycle = world.cycle(of: world.declaration(of: child.step.callee))
				let step = child.step.step(after: nil)
				let isSendableWrapper = !step.isFill && walk.sitePathSegment(of: step).last?.propertyType.isSendable == true
				let childKey = child.childKey.map(walk.keyVisited(for:))
				if let childKey, !openKeys.contains(childKey) {
					guard let closingsOfChild = closingsByKey[childKey] else {
						frames.append(ClosingsFrame(key: childKey, routeChildren: walk.children(of: childKey)))
						openKeys.insert(childKey)
						continue
					}
					frames[top].closings.add(closingsOfChild, ofScopeBuilding: step.isFill ? nil : cycle, inSendableFunction: isSendableWrapper)
				} else if child.closesCycle || childKey != nil, !step.isFill {
					frames[top].closings.close(cycle, inSendableFunction: isSendableWrapper)
				}
				frames[top].nextChild += 1
			}
			// The last frame done is `key`'s own.
			return closings
		}

		/// The cycle identities above a scope that calls beneath it close on.
		struct Closings {
			private(set) var all = Set<CycleID>()
			/// Those that a call inside a `@Sendable` function beneath the scope closes on.
			private(set) var insideSendableFunction = Set<CycleID>()

			mutating func close(_ cycle: CycleID, inSendableFunction: Bool) {
				all.insert(cycle)
				if inSendableFunction {
					insideSendableFunction.insert(cycle)
				}
			}

			/// Adds what the calls beneath a child close on. Loops on `builtCycle`, what the child builds, end there; `nil` for a
			/// fill, whose own child is what it builds.
			mutating func add(_ closings: Closings, ofScopeBuilding builtCycle: CycleID?, inSendableFunction isSendableWrapper: Bool) {
				GenerationWork.record(closings.all.count, by: .findingSeamRouteChildren)
				let opensSendableFunction = isSendableWrapper || builtCycle.map(closings.insideSendableFunction.contains) ?? false
				for cycle in closings.all where cycle != builtCycle {
					close(cycle, inSendableFunction: opensSendableFunction || closings.insideSendableFunction.contains(cycle))
				}
			}
		}

		/// A scope whose closings are being found: the walk's children of its key, the next to visit, and those found so far.
		private struct ClosingsFrame {
			let key: SeamRouteKey
			let routeChildren: [SeamRouteChild]
			var nextChild = 0
			var closings = Closings()
		}
	}

	/// The child at `level` the walk builds nothing beneath: a hole's site, an alias, a fill that leads to no place, or a
	/// build whose tree holds none.
	private static func leaf(atEdge level: SeamPlacesLevelID, builderFunction: BuilderFunction, in world: TypeFactsGraph, walk: SeamSiteWalk, leavingOut placesLeftNil: Set<LeftOutPlace>) -> SeamFactsNode {
		let declaration = Int(world.declaration(of: level.variant))
		let scope = world.graph.nodes[declaration].scope
		guard let entry = world.propertyEntry(ofEdge: world.graph.edgeOffset(of: declaration) + Int(level.edge)) else {
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: nil, builtInstantiable: nil, fillHole: walk.filledHole(ofEdge: level), fillEmitsCode: false, opensSendableFunction: false)
		}
		switch scope.propertiesToGenerate[entry] {
		case let .instantiated(property, builtScope, _, _):
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: builtScope.instantiable, opensSendableFunction: false, builderFunction: builderFunction)
		case let .hole(property, erasedToConcreteExistential):
			let isLeftOut = placesLeftNil.contains(LeftOutPlace(ownerType: scope.instantiable.concreteInstantiable, property: property, site: nil))
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: nil, holeSite: isLeftOut ? nil : (property, erasedToConcreteExistential), opensSendableFunction: false)
		case let .aliased(property, _, _, _, _):
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: nil, opensSendableFunction: false)
		}
	}
}

extension TypeFactsReceives {
	/// What every receiver in the subtree of `node` receives only if available, unwrapped, as `onlyIfAvailableUnwrapped` holds
	/// it, with the receives inside fills counted: a type that fills a place there can be the one receiver of a label.
	fileprivate func onlyIfAvailableUnwrappedIncludingFills(inRow node: Int, properties: TypeFactsSharedValues<Property>) -> Set<Property> {
		func unwrapped(_ rows: BitRows) -> Set<Property> {
			Set(rows.columns(inRow: node).map { properties[Int($0)].asUnwrappedProperty })
		}
		guard let fillRows else { return unwrapped(onlyIfAvailableUnwrapped) }
		return unwrapped(fillRows.onlyIfAvailableIncludingFills).subtracting(unwrapped(requiredIncludingFills))
	}
}
