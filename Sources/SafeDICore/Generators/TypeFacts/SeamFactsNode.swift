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
	static func root(of view: SeamFactsView) -> SeamFactsNode {
		var nodes = KeyedNodes(walk: SeamSiteWalk(view: view), world: view.world)
		return nodes.node(of: nodes.walk.rootKey, step: nil)
	}

	let children: [SeamFactsNode]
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
	// OWED (C2, by 2026-11-30): cycle closing, cycle parameters, rebinding and the only-if-available receives, from C3's
	// route keys and C1's per-route levels. At their defaults until then, which the composed gate counts apart.
	var closesPropertyCycle: Bool {
		false
	}

	var cycleParameters: [CycleParameter] {
		[]
	}

	var reboundProperties: [Property] {
		[]
	}

	let onlyIfAvailableUnwrappedReceivedProperties = Set<Property>()

	var fillKey: String? {
		fillHole.map(ScopeGenerator.fillKey(of:))
	}

	var declaresCycleParameters: Bool {
		!cycleParameters.isEmpty && !closesPropertyCycle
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
	) {
		self.children = children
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
		containsBuildSite = holeSite != nil || children.contains(where: \.containsBuildSite)
		passesUpBuilder = !passedUpHoles.isEmpty || children.contains(where: \.passesUpBuilder)
		holdsCallReenteringEnclosingFill = !enclosingFillsPassed.isEmpty || children.contains(where: \.holdsCallReenteringEnclosingFill)
	}

	/// The indices of `children` in the order the generated code builds them.
	private let childIndicesInBuildOrder: [Int]
	/// The loop of builders each child is a member of (`TypeFactsEdge.loop`), -1 for none, by child index.
	private let loopByChild: [Int32]
	/// Whether the step to this scope opens a `@Sendable` function of its own.
	private let opensSendableFunction: Bool

	/// The nodes of a seam's tree by route key, each key's children found once.
	private struct KeyedNodes {
		var walk: SeamSiteWalk
		let world: TypeFactsGraph
		/// Each key's children, by edge index for a scope of its own, or the one child a fill builds.
		var childrenByKey = [SeamRouteKey: [SeamFactsNode]]()

		/// The node of the scope `key`, reached by the step `step` from its parent, `nil` for the seam's root.
		mutating func node(of key: SeamRouteKey, step: SeamSiteWalkStep.OwnPart?) -> SeamFactsNode {
			let children = children(of: key)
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
			let edgeFacts = world.edgeFacts(from: Int(declaration))
			let passedUpHoles = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
				switch argument {
				case let .passUp(hole):
					hole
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
				opensSendableFunction: stepInRoute.map(opensSendableFunction(of:)) ?? false,
				passedUpHoles: passedUpHoles,
				calledBuilders: scope.calledBuilders,
				// The call passes the enclosing fill under the key of the called seam's hole it passes it for, as a call names a fill.
				enclosingFillsPassed: walk.reenteredFills(of: key).compactMap { reentered in
					reentered.hole.map { (key: ScopeGenerator.fillKey(of: $0), calledHole: $0) }
				},
			)
		}

		/// The children of `key`'s scope, found once per key: by edge index, a node where the walk of places enters the edge
		/// and a leaf elsewhere; for a fill's own scope, what the fill builds where the walk enters it.
		private mutating func children(of key: SeamRouteKey) -> [SeamFactsNode] {
			if let known = childrenByKey[key] {
				return known
			}
			let routeChildren = walk.children(of: key)
			// A fill's own scope holds what the fill builds only where the walk enters it; any other scope one child per edge,
			// by edge index, though `children(of:)` hands them in build order.
			var childByEdge = [Int32: SeamFactsNode]()
			for child in routeChildren {
				if !child.isHole, child.leadsOn, let childKey = child.childKey {
					childByEdge[child.edgeIndex] = node(of: childKey, step: child.step)
				} else if key.fillEdge < 0 {
					childByEdge[child.edgeIndex] = SeamFactsNode.leaf(atEdge: SeamPlacesLevelID(variant: key.variant, edge: child.edgeIndex), in: world, walk: walk)
				}
			}
			let children = childByEdge.keys.sorted().compactMap { childByEdge[$0] }
			childrenByKey[key] = children
			return children
		}

		/// Whether the scope's own builder function is `@Sendable`, as the tree's generator says: what a fill builds is built in a
		/// function of its own only where the filled property is a `Sendable` wrapper, since the fill's function is the call's
		/// to say.
		private func opensSendableFunction(of step: SeamSiteWalkStep) -> Bool {
			switch step.kind {
			case .property, .fill:
				step.opensSendableFunction
			case .filled:
				walk.sitePathSegment(of: step).last?.propertyType.isSendable ?? false
			}
		}
	}

	/// The child at `level` the walk builds nothing beneath: a hole's site, an alias, a fill that leads to no place, or a
	/// build whose tree holds none.
	private static func leaf(atEdge level: SeamPlacesLevelID, in world: TypeFactsGraph, walk: SeamSiteWalk) -> SeamFactsNode {
		let scope = world.graph.nodes[Int(world.declaration(of: level.variant))].scope
		guard scope.propertiesToGenerate.indices.contains(Int(level.edge)) else {
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: nil, builtInstantiable: nil, fillHole: walk.filledHole(ofEdge: level), fillEmitsCode: false, opensSendableFunction: false)
		}
		switch scope.propertiesToGenerate[Int(level.edge)] {
		case let .instantiated(property, builtScope, _, _):
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: builtScope.instantiable, opensSendableFunction: false)
		case let .hole(property, erasedToConcreteExistential):
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: nil, holeSite: (property, erasedToConcreteExistential), opensSendableFunction: false)
		case let .aliased(property, _, _, _, _):
			return SeamFactsNode(children: [], childIndicesInBuildOrder: [], loopByChild: [], property: property, builtInstantiable: nil, opensSendableFunction: false)
		}
	}
}
