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
/// Today one node stands for each step of the seam's facts walk (`SeamSiteWalk`), and for each edge of an entered step's
/// scope that the walk does not enter, a leaf: the routes the walk enters lead to places, calls that pass builders up and
/// calls that re-enter a fill. Members the facts give no answer for yet are at their defaults, which the composed gate of
/// the tests counts as their own classes (`SeamComposedBuildersComparison`).
final class SeamFactsNode: SeamShapingNode {
	/// The node of the seam's root, built from one walk of the seam's facts.
	static func root(of view: SeamFactsView) -> SeamFactsNode {
		var walk = SeamSiteWalk(view: view)
		let world = view.world
		var drafts = [Draft(step: nil, variant: view.rootVariant)]
		while let event = walk.next() {
			switch event {
			case .enter:
				guard let step = walk.route.last else { continue }
				drafts.append(Draft(step: step, variant: step.callee))
			case let .place(_, hole):
				drafts[drafts.count - 1].childByEdge[hole.level.edge] = leaf(atEdge: hole.level, in: world, walk: walk)
			case .call:
				continue
			case .reenteringCall:
				drafts[drafts.count - 1].reenteredFills.append(walk.reenteredHole)
			case .leave:
				guard drafts.count > 1, let step = drafts.last?.step else { continue }
				let node = drafts.removeLast().node(in: world, walk: walk)
				// What a fill builds is the fill's only child.
				drafts[drafts.count - 1].childByEdge[step.kind == .filled ? -1 : step.level.edge] = node
			}
		}
		return drafts[0].node(in: world, walk: walk)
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

	var onlyIfAvailableUnwrappedReceivedProperties: Set<Property> {
		[]
	}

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

	/// A scope the walk entered, while its children are found.
	private struct Draft {
		/// The step that entered the scope, `nil` for the seam's root.
		let step: SeamSiteWalkStep?
		/// The variant whose edges are the scope's children.
		let variant: VariantID
		/// The children the walk reached, by edge index; `-1` holds what a fill builds.
		var childByEdge = [Int32: SeamFactsNode]()
		/// For each fill of an enclosing call the scope's call re-enters, the called seam's hole it is passed for.
		var reenteredFills = [SeamSignature.Hole?]()

		/// Whether the scope's own builder function is `@Sendable`, as the tree's generator says: what a fill builds is built in a
		/// function of its own only where the filled property is a `Sendable` wrapper, since the fill's function is the call's
		/// to say.
		func opensSendableFunction(in walk: SeamSiteWalk) -> Bool {
			guard let step else { return false }
			switch step.kind {
			case .property, .fill:
				return step.opensSendableFunction
			case .filled:
				return walk.sitePathSegment(of: step).last?.propertyType.isSendable ?? false
			}
		}

		func node(in world: TypeFactsGraph, walk: SeamSiteWalk) -> SeamFactsNode {
			let declaration = world.declaration(of: variant)
			let scope = world.graph.nodes[Int(declaration)].scope
			if let step, case let .fill(_, emitsCode) = step.kind {
				return SeamFactsNode(
					children: childByEdge[-1].map { [$0] } ?? [],
					childIndicesInBuildOrder: childByEdge[-1] == nil ? [] : [0],
					loopByChild: [-1],
					property: nil,
					builtInstantiable: nil,
					fillHole: walk.filledHole(ofEdge: step.level),
					fillEmitsCode: emitsCode,
					opensSendableFunction: step.opensSendableFunction,
				)
			}
			let edgeFacts = world.edgeFacts(from: Int(declaration))
			var children = [SeamFactsNode]()
			for edge in 0..<Int32(edgeFacts.count) {
				let level = SeamPlacesLevelID(variant: variant, edge: edge)
				children.append(childByEdge[edge] ?? leaf(atEdge: level, in: world, walk: walk))
			}
			let passedUpHoles = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
				switch argument {
				case let .passUp(hole):
					hole
				case .fill:
					nil
				}
			}
			return SeamFactsNode(
				children: children,
				childIndicesInBuildOrder: edgeFacts.indices.sorted { edgeFacts[$0].buildPosition < edgeFacts[$1].buildPosition }.map { $0 - edgeFacts.startIndex },
				loopByChild: edgeFacts.map(\.loop),
				property: step.flatMap { walk.sitePathSegment(of: $0).last },
				builtInstantiable: scope.instantiable,
				opensSendableFunction: opensSendableFunction(in: walk),
				passedUpHoles: passedUpHoles,
				calledBuilders: scope.calledBuilders,
				// The call passes the enclosing fill under the key of the called seam's hole it passes it for, as a call names a fill.
				enclosingFillsPassed: reenteredFills.compactMap { reentered in
					reentered.map { (key: ScopeGenerator.fillKey(of: $0), calledHole: $0) }
				},
			)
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
