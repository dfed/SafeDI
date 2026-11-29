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

// The walk of a seam's own tree read off its facts world alone: every route from the seam's root to a hole, to a call
// that passes builders up, or to a call that re-enters an enclosing fill, in the order the generated code reaches them
// (`ScopeGenerator.orderedChildrenComputedAfresh(propertiesGeneratedLater:)`), as `SeamBuilderParameters.buildSites(in:)`
// and `SeamBuilderFamilies.placesAndCalls(in:reenteredFillsByKey:)` walk the tree. One pass per seam, iterative, its
// stack as deep as the deepest route: what a reader keeps of a route it copies at the event that hands it.

/// One step of a route: the edge from the scope the route has reached to the next, as the tree takes it.
///
/// A fill takes two steps, as the tree's fill and what it builds are two generators of one facts edge: `.fill`, the
/// fill the call passes, whose site path segment is the filled hole's path before its property, then `.filled`, what
/// the fill builds, whose segment is the hole's property.
struct SeamSiteWalkStep: Equatable, Sendable {
	enum Kind: Equatable, Sendable {
		/// A property the scope's type instantiates, built in line.
		case property
		/// A fill of the call the scope is: `fill` is the world's fill (`TypeFactsGraph.fills`), by its index.
		/// `emitsCode` is `false` where another fill of the same call generates the case's code
		/// (`ScopeGenerator.fillEmitsCode`): the walk then steps no further.
		case fill(fill: Int32, emitsCode: Bool)
		/// What the fill of the step before builds: the fulfilling type, built as the hole's property.
		case filled
	}

	let kind: Kind
	/// The level before the edge: the variant the step leaves and the edge's index among its declaration's edges.
	let level: SeamPlacesLevelID
	/// The variant the edge calls, which the next step leaves.
	let callee: VariantID
	/// The declaration whose type declares the step's property, as `ReachedStep.type` takes it: the seam's root, the
	/// callee of a `.property` or `.filled` step before; -1 after a `.fill` step, whose children no case stands for.
	let declaringDeclaration: DeclarationID
	/// The world's ID of the property the step builds (`TypeFactsDeclaration.propertyID`); for `.fill`, the hole's.
	let property: Int32
	/// How many properties of the site path lead to and include this step's segment (`ReachedStep.pathLength`).
	let sitePathLength: Int32
	/// Whether the step opens a `@Sendable` function of its own (`ReachedStep.buildsInSendableFunction`): a `@Sendable`
	/// wrapper's or builder function, a builder function a cycle makes `@Sendable`, or a fill whose function is `@Sendable`.
	let opensSendableFunction: Bool
	/// Whether a `@Sendable` function, a fill's included, encloses the step's child: this step or one above opens one.
	let isInSendableFunction: Bool
}

/// One site of a seam's own tree, the key every per-site reader shares (the per-site hole contents, the shaped
/// builders, the per-path places): the site's position among the `.place` events of the seam's walk, so the walk's order.
struct SeamSiteID: Hashable, Comparable, Sendable {
	let ordinal: Int32

	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.ordinal < rhs.ordinal
	}
}

/// What the walk reaches, in the order the generated code reaches it.
enum SeamSiteWalkEvent: Equatable, Sendable {
	/// The route went down one step: `SeamSiteWalk.route.last`.
	case enter
	/// A hole beneath the route's last step, whose own edge is `hole`, not pushed: `hole.level` is the site's owner level.
	case place(site: SeamSiteID, hole: SeamSiteWalkStep)
	/// A call that passes builders up, the route's last step's callee, after its fills (post-order, as `placesAndCalls`).
	case call(DeclarationID)
	/// A seam's call inside a fill, the route's last step's callee, that re-enters the enclosing call's fill `reusedFill`
	/// (`TypeFactsGraph.fills`) by name, after the `.call` of the same call if any.
	case reenteringCall(call: DeclarationID, reusedFill: Int32)
	/// The route's last step is popped right after this event.
	case leave
}

/// The walk of one seam's tree from its facts: a cursor over `SeamSiteWalkEvent`s. `route` is the route to the scope
/// the last event is at, root first.
struct SeamSiteWalk {
	init(world: TypeFactsGraph) {
		self.world = world
		let (buildsInLine, _, _) = SeamPlacesDrafts.routeFold(of: world)
		self.buildsInLine = buildsInLine
		var fillByEdge = [Int32: Int32]()
		for (index, fill) in world.fills.enumerated() where fillByEdge[fill.edge] == nil {
			fillByEdge[fill.edge] = Int32(index)
		}
		self.fillByEdge = fillByEdge
		leadsOn = Self.variantsLeadingOn(world: world, buildsInLine: buildsInLine)
		let root = world.rootVariant(0)
		frames = [Frame(variant: root, edges: Self.edgesInBuildOrder(of: root, in: world), next: 0, filled: nil, stepCount: 0)]
	}

	/// The route to the scope the last event is at, root first.
	private(set) var route = [SeamSiteWalkStep]()

	/// The next event, or `nil` once the walk is done.
	mutating func next() -> SeamSiteWalkEvent? {
		if let pending = pendingEvents.popLast() {
			return pending
		}
		guard let frame = frames.last else { return nil }
		if let filled = frame.filled, frame.next == 0 {
			frames[frames.count - 1].next = 1
			route.append(filled)
			frames.append(Frame(variant: filled.callee, edges: Self.edgesInBuildOrder(of: filled.callee, in: world), next: 0, filled: nil, stepCount: route.count))
			return .enter
		}
		guard frame.next < frame.edges.count else {
			return leave()
		}
		frames[frames.count - 1].next += 1
		let edgeIndex = frame.edges[frame.next]
		return step(along: edgeIndex, from: frame) ?? next()
	}

	/// The site path to `hole`, a `.place` event's step, with the route the walk holds at that event: the properties from
	/// the seam's root to the hole's property, as `SeamSignature.Hole.Site.path` holds them.
	func sitePath(to hole: SeamSiteWalkStep) -> [Property] {
		route.flatMap(sitePathSegment(of:)) + sitePathSegment(of: hole)
	}

	/// The properties a step adds to the site path: its property, or for `.fill` the filled hole's path before its
	/// property in its fill (`SeamSignature.Hole.pathBeforePropertyInItsFill`).
	func sitePathSegment(of step: SeamSiteWalkStep) -> [Property] {
		let declaration = world.declaration(of: step.level.variant)
		let target = world.edges(from: declaration)[world.edges(from: declaration).startIndex + Int(step.level.edge)]
		switch step.kind {
		case .property, .filled:
			return world.graph.nodes[Int(target)].property.map { [$0] } ?? []
		case .fill:
			return filledHole(ofEdge: step.level).map(\.pathBeforePropertyInItsFill) ?? []
		}
	}

	/// The site paths of the seam's own holes, in the order the walk reaches them.
	static func ownSitePaths(world: TypeFactsGraph) -> [[Property]] {
		var walk = SeamSiteWalk(world: world)
		var paths = [[Property]]()
		while let event = walk.next() {
			if case let .place(_, hole) = event {
				paths.append(walk.sitePath(to: hole))
			}
		}
		return paths
	}

	// MARK: Private

	private struct Frame {
		let variant: VariantID
		/// The variant's edge indices in build order.
		let edges: [Int32]
		var next: Int
		/// For a fill's own frame, the `.filled` step of what it builds, its only child; `nil` for every other frame.
		let filled: SeamSiteWalkStep?
		/// How many steps of `route` lead to this frame.
		let stepCount: Int
	}

	private let world: TypeFactsGraph
	private let buildsInLine: [Bool]
	private let fillByEdge: [Int32: Int32]
	/// Whether the walk enters each variant: its tree leads to a place or to a call that passes builders up.
	private let leadsOn: [Bool]
	private var frames: [Frame]
	private var placeCount: Int32 = 0
	/// Events still to hand, last first.
	private var pendingEvents = [SeamSiteWalkEvent]()

	private mutating func leave() -> SeamSiteWalkEvent? {
		let frame = frames.removeLast()
		guard frame.stepCount > 0 else { return nil }
		var events = [SeamSiteWalkEvent]()
		let declaration = world.declaration(of: frame.variant)
		if frame.filled == nil, passesUpBuilders(declaration) {
			events.append(.call(declaration))
		}
		events.append(.leave)
		pendingEvents = events.reversed()
		route.removeLast()
		return pendingEvents.popLast()
	}

	/// The event of the edge `edgeIndex` from `frame`'s variant, pushing a frame where the walk goes down it; `nil` where
	/// the walk passes it by.
	private mutating func step(along edgeIndex: Int32, from frame: Frame) -> SeamSiteWalkEvent? {
		let declaration = world.declaration(of: frame.variant)
		let targets = world.edges(from: declaration)
		let facts = world.edgeFacts(from: declaration)
		let callees = world.calls(of: frame.variant)
		let callOffset = world.variants.callOffset(of: Int(frame.variant))
		let target = targets[targets.startIndex + Int(edgeIndex)]
		let edge = facts[facts.startIndex + Int(edgeIndex)]
		let callee = callees[callees.startIndex + Int(edgeIndex)]
		let level = SeamPlacesLevelID(variant: frame.variant, edge: edgeIndex)
		let parent = route.last
		let enclosed = parent?.isInSendableFunction ?? false
		let pathLength = parent?.sitePathLength ?? 0
		let declaringDeclaration: DeclarationID = switch parent?.kind {
		case .property, .filled, nil:
			declaration
		case .fill:
			-1
		}
		let node = world.graph.nodes[Int(target)]
		switch node.key.leaf {
		case .hole:
			let isSendableWrapper = node.property?.propertyType.isSendable ?? false
			placeCount += 1
			return .place(site: SeamSiteID(ordinal: placeCount - 1), hole: SeamSiteWalkStep(kind: .property, level: level, callee: callee, declaringDeclaration: declaringDeclaration, property: node.propertyID?.raw ?? -1, sitePathLength: pathLength + 1, opensSendableFunction: isSendableWrapper, isInSendableFunction: enclosed || isSendableWrapper))
		case .alias:
			return nil
		case .none:
			guard buildsInLine[callOffset + Int(edgeIndex)], leadsOn[Int(callee)] else { return nil }
			let step: SeamSiteWalkStep
			if edge.isFill {
				let fill = fillByEdge[Int32(world.graph.edgeOffset(of: Int(declaration))) + edgeIndex] ?? -1
				let fillIsSendable = fill >= 0 && world.fills[Int(fill)].buildsInSendableFunction
				let segment = Int32(filledHole(ofEdge: level)?.pathBeforePropertyInItsFill.count ?? 0)
				step = SeamSiteWalkStep(kind: .fill(fill: fill, emitsCode: true), level: level, callee: callee, declaringDeclaration: -1, property: node.propertyID?.raw ?? -1, sitePathLength: pathLength + segment, opensSendableFunction: fillIsSendable, isInSendableFunction: enclosed || fillIsSendable)
				route.append(step)
				// What the fill builds is the fill's one child, the same edge's callee, built as the hole's property: the
				// fill's frame steps to it first (`next()`).
				let opens = edge.opens.opensSendableFunction || world.isMadeSendableByClosingCall(callee)
				let filled = SeamSiteWalkStep(kind: .filled, level: level, callee: callee, declaringDeclaration: -1, property: step.property, sitePathLength: step.sitePathLength + 1, opensSendableFunction: opens, isInSendableFunction: step.isInSendableFunction || opens)
				frames.append(Frame(variant: frame.variant, edges: [], next: 0, filled: filled, stepCount: route.count))
				return .enter
			} else {
				let opens = edge.opens.opensSendableFunction || world.isMadeSendableByClosingCall(callee)
				step = SeamSiteWalkStep(kind: .property, level: level, callee: callee, declaringDeclaration: declaringDeclaration, property: node.propertyID?.raw ?? -1, sitePathLength: pathLength + 1, opensSendableFunction: opens, isInSendableFunction: enclosed || opens)
			}
			route.append(step)
			frames.append(Frame(variant: callee, edges: Self.edgesInBuildOrder(of: callee, in: world), next: 0, filled: nil, stepCount: route.count))
			return .enter
		}
	}

	/// Whether the call `declaration` is passes builders up for some hole of the seam it calls.
	private func passesUpBuilders(_ declaration: DeclarationID) -> Bool {
		world.graph.nodes[Int(declaration)].scope.holeArguments.contains { argument in
			switch argument {
			case .passUp:
				true
			case .fill:
				false
			}
		}
	}

	/// The hole the fill edge at `level` fills, read from the call's scope: only text reads it.
	private func filledHole(ofEdge level: SeamPlacesLevelID) -> SeamSignature.Hole? {
		let declaration = world.declaration(of: level.variant)
		let scope = world.graph.nodes[Int(declaration)].scope
		let propertyCount = scope.propertiesToGenerate.count
		let fills = scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
			switch argument {
			case let .fill(hole, _, _):
				hole
			case .passUp:
				nil
			}
		}
		let fillIndex = Int(level.edge) - propertyCount
		return fills.indices.contains(fillIndex) ? fills[fillIndex] : nil
	}

	private static func edgesInBuildOrder(of variant: VariantID, in world: TypeFactsGraph) -> [Int32] {
		let facts = world.edgeFacts(from: world.declaration(of: variant))
		return facts.indices.sorted { facts[$0].buildPosition < facts[$1].buildPosition }.map { Int32($0 - facts.startIndex) }
	}

	/// Whether each variant's tree holds a hole or a call that passes builders up on a route built in line: a fold up the
	/// calls that build in line.
	private static func variantsLeadingOn(world: TypeFactsGraph, buildsInLine: [Bool]) -> [Bool] {
		var leadsOn = [Bool](repeating: false, count: world.variantCount)
		var callers = [[VariantID]](repeating: [], count: world.variantCount)
		for variant in 0..<VariantID(world.variantCount) {
			let declaration = world.declaration(of: variant)
			let callOffset = world.variants.callOffset(of: Int(variant))
			if world.graph.nodes[Int(declaration)].scope.holeArguments.contains(where: {
				if case .passUp = $0 {
					true
				} else {
					false
				}
			}) {
				leadsOn[Int(variant)] = true
			}
			for (index, (target, callee)) in zip(world.edges(from: declaration), world.calls(of: variant)).enumerated() where buildsInLine[callOffset + index] {
				if world.graph.nodes[Int(target)].key.leaf == .hole {
					leadsOn[Int(variant)] = true
				}
				callers[Int(callee)].append(variant)
			}
		}
		var pending = (0..<VariantID(world.variantCount)).filter { leadsOn[Int($0)] }
		while let variant = pending.popLast() {
			for caller in callers[Int(variant)] where !leadsOn[Int(caller)] {
				leadsOn[Int(caller)] = true
				pending.append(caller)
			}
		}
		return leadsOn
	}
}
