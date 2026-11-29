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

/// The facts a seam's walks read: the world, and the seam's declaration in it, where the seam's tree starts. Every walk
/// of a seam's own tree (`SeamSiteWalk`, the builders shaped from facts) takes its facts through this view, built once
/// where the seam's pass builds its world, so that a world shared by the module's seams replaces the seam's own at that
/// one site.
struct SeamFactsView: Sendable {
	let world: TypeFactsGraph
	let seam: DeclarationID

	/// The view of the world built from the seam's own tree, whose first root is the seam.
	init(ofSeamWorld world: TypeFactsGraph) {
		self.world = world
		seam = world.declaration(of: world.rootVariant(0))
	}

	/// The variant the seam's tree starts at.
	var rootVariant: VariantID {
		world.rootVariant(0)
	}
}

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
	init(view: SeamFactsView) {
		let world = view.world
		self.world = world
		let (buildsInLine, _, _) = SeamPlacesDrafts.routeFold(of: world)
		self.buildsInLine = buildsInLine
		var fillByEdge = [Int32: Int32]()
		for (index, fill) in world.fills.enumerated() where fillByEdge[fill.edge] == nil {
			fillByEdge[fill.edge] = Int32(index)
		}
		self.fillByEdge = fillByEdge
		leadsOn = Self.variantsLeadingOn(world: world, buildsInLine: buildsInLine)
		let root = view.rootVariant
		frames = [Frame(variant: root, edges: Self.edgesInBuildOrder(of: root, in: world), next: 0, filled: nil, stepCount: 0, above: RouteAbove())]
	}

	/// The route to the scope the last event is at, root first.
	private(set) var route = [SeamSiteWalkStep]()
	/// For a `.reenteringCall`, the hole of the called seam its call passes the reused fill for: what the copy of the place
	/// inside the call leaves uncarried hides it from the fill; `nil` at every other event.
	private(set) var reenteredHole: SeamSignature.Hole?

	/// The next event, or `nil` once the walk is done.
	mutating func next() -> SeamSiteWalkEvent? {
		if popsBeforeNext {
			popsBeforeNext = false
			route.removeLast()
		}
		if let pending = pendingEvents.popLast() {
			popsBeforeNext = pending == .leave
			reenteredHole = pendingReenteredHoles.popLast() ?? nil
			return pending
		}
		reenteredHole = nil
		guard let frame = frames.last else { return nil }
		if let filled = frame.filled, frame.next == 0 {
			frames[frames.count - 1].next = 1
			route.append(filled)
			frames.append(Frame(variant: filled.callee, edges: Self.edgesInBuildOrder(of: filled.callee, in: world), next: 0, filled: nil, stepCount: route.count, above: frame.above))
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

	/// One of the seam's own sites as the walk reaches it, placed in the graph its facts assemble.
	struct PlacedSite {
		let site: SeamSiteID
		let path: [Property]
		/// Its route in the graph, `nil` where a level was not assembled.
		let route: SeamSignature.Places.Route?
		/// Whether the hole is held in a `Sendable` wrapper, which opens its function.
		let opensSendableFunction: Bool
		/// Its own case in the graph, `nil` where none was assembled.
		let caseIndex: Int?
		/// The labels each level of its route takes as cycle parameters at its place
		/// (`SeamAssembledPlaces.cycleParameterLabelsAtPosition(of:to:)`).
		let cycleParameterLabelsAtPosition: [[String]]?
		/// What its hole holds, read off the graph along its route; `nil` where the route or the case was not assembled.
		let contents: HoleContents?
	}

	/// What a hole of the seam's own tree holds, read off the graph its facts assemble along the site's route: what of
	/// `SeamSignature.Hole` a site decides, but the presentation additions of the calls that present it (the called
	/// copies, the declarations replaced on paths to calls).
	struct HoleContents {
		let declaredPathToOwner: [SeamSignature.Hole.DeclaredProperty]
		let typesToOwner: [SeamSignature.Hole.PathType]
		let stack: [SeamSignature.Places.StackEntry]
		let fields: [SeamSignature.Hole.Field]
		/// The site's own uncarried declarations, in binding order.
		let uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		let declarationsHiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField]
		/// What the copies of the site's place inside the fills on its route leave uncarried, which the hole holds after its
		/// own (`SeamBuilderParameters.unreadableInsideFills`): of a label no scope from the fill's root down reads, nor the
		/// filled hole carries.
		let calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		/// What the cycles of the seam's tree hand the site's owner when they build it again
		/// (`SeamAssembledPlaces.cycleReentries(of:to:answers:memo:)`).
		let cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration]
	}

	/// The seam's own sites, in the order the walk reaches them, placed in `places`, each with its hole's contents: one
	/// query over the graph per seam, one pass up each site's route.
	/// - Parameters:
	///   - view: The seam's facts, which `places` is assembled from.
	///   - seamType: The seam whose tree the world is, which a call that presents one of its own places back names in what
	///     the path to the call binds (`Hole.UncarriedDeclaration.Reason.boundByPassingUpSeam`).
	///   - seamModule: The seam's module.
	static func ownSites(of places: SeamAssembledPlaces, view: SeamFactsView, seamType: TypeDescription, seamModule: ModuleIdentity) -> [PlacedSite] {
		let world = view.world
		let query = SeamSignature.Places.Query(of: places.places)
		var walk = SeamSiteWalk(view: view)
		/// A fill of a call on a site's route: the hole it fills, and the labels the scopes from its root down to the site's
		/// owner declare.
		struct FillContext {
			let fill: Int32
			let hole: SeamSignature.Hole?
			let declaredLabels: Set<String>
		}
		var sites = [(placed: PlacedSite, contents: HoleContents?, fillContexts: [FillContext])]()
		// What the calls inside each fill that pass an enclosing call's fill again leave uncarried in their copies of its
		// place, by the reused fill and label, in the order the walk reaches the calls.
		var hiddenCopiesByFill = [Int32: [String: [SeamSignature.Hole.UncarriedDeclaration]]]()
		/// A call that presents one of the seam's own places back: the place's copy it presents, what the path to it binds and
		/// the fills around it, with its position in the order the tree's walk of calls reaches it (`holesPassedUp`), which
		/// visits each scope's children in the order the scope lists them, a call before what its fills build.
		struct PresentingCall {
			let order: [Int32]
			let hole: SeamSignature.Hole
			let boundOnPath: [SeamSignature.Hole.UncarriedDeclaration]
			let fillContexts: [FillContext]
		}
		var presentingCalls = [PresentingCall]()
		var reentryMemo = SeamCycleReentryMemo()
		func fillContexts(along route: [SeamSiteWalkStep]) -> [FillContext] {
			var contexts = [FillContext]()
			var declaredBeneath = Set<String>()
			for step in route.reversed() {
				switch step.kind {
				case let .fill(fill, _):
					contexts.append(FillContext(fill: fill, hole: walk.filledHole(ofEdge: step.level), declaredLabels: declaredBeneath))
					// A fill declares for the scopes beneath it the property it builds and the fields of its hole it binds
					// (`ScopeGenerator.fieldForms(of:boundLabels:)`): a field passed by value. A deferred field it binds from the
					// site's struct only where a pass before found it read so, which the facts do not hold yet.
					if let filledHole = walk.filledHole(ofEdge: step.level) {
						for property in ScopeGenerator.propertiesBeingBuilt(byFillOf: filledHole) {
							declaredBeneath.insert(property.label)
						}
						for field in filledHole.fields where !field.isDeferredParameter {
							declaredBeneath.insert(field.property.label)
						}
					}
				case .property, .filled:
					for binding in world.worldBindings(of: Int(world.declaration(of: step.callee))) {
						declaredBeneath.insert(world.labelTexts[Int(binding.label)])
					}
				}
			}
			return contexts.reversed()
		}
		while let event = walk.next() {
			switch event {
			case let .call(call):
				let ownCopies = world.graph.nodes[Int(call)].scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
					switch argument {
					case let .passUp(hole):
						hole.site.seamType == seamType ? hole : nil
					case .fill:
						nil
					}
				}
				guard !ownCopies.isEmpty, let levels = places.levels(of: walk.route) else { break }
				for hole in ownCopies {
					let reason = SeamSignature.Hole.UncarriedDeclaration.Reason.boundByPassingUpSeam(seam: seamType, module: seamModule, place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(hole))
					var boundOnPath = [SeamSignature.Hole.UncarriedDeclaration]()
					for (position, level) in levels.enumerated() {
						// The seam's own forwarded properties come from its caller, which fills the builder.
						for declaration in places.places.declarationsBeforeAnyNextProperty(ofLevel: level) where !(position == 0 && declaration.isSeamParameter) {
							boundOnPath.append(SeamSignature.Hole.UncarriedDeclaration(
								property: declaration.field.property,
								declaringType: declaration.field.declaringType,
								declarationLocation: declaration.field.declarationLocation,
								parameterTakingType: declaration.field.parameterTakingType,
								builtAfter: nil,
								reason: reason,
							))
						}
					}
					presentingCalls.append(PresentingCall(order: walk.route.map(\.level.edge), hole: hole, boundOnPath: boundOnPath, fillContexts: fillContexts(along: walk.route)))
				}
			case let .reenteringCall(_, reusedFill):
				for declaration in walk.reenteredHole?.uncarriedDeclarations ?? [] {
					hiddenCopiesByFill[reusedFill, default: [:]][declaration.property.label, default: []].append(declaration)
				}
			case let .place(site, hole):
				let key = SeamPlacesCaseAssembly.OwnKey(declaration: world.declaration(of: hole.level.variant), edge: hole.level.edge, isSendable: hole.isInSendableFunction)
				let route = places.route(of: walk, to: hole)
				let caseIndex = places.ownCaseByKey[key]
				let cycleParameterLabelsAtPosition = places.cycleParameterLabelsAtPosition(of: walk, to: hole)
				let contents = route.flatMap { route in
					caseIndex.map { caseIndex in
						let answers = SeamSignature.Places.RouteAnswers(route: route, siteOpensSendableFunction: hole.opensSendableFunction, places: places.places, cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition)
						return HoleContents(
							declaredPathToOwner: query.declaredPathToOwner(along: route),
							typesToOwner: query.typesToOwner(along: route),
							stack: query.stack(along: route),
							fields: answers.fields,
							uncarriedDeclarations: answers.uncarried.compactMap { query.uncarriedDeclaration(of: $0, at: caseIndex) },
							declarationsHiddenByFields: answers.hiddenByFields,
							calledCopyDeclarations: [],
							cycleReentryDeclarations: places.cycleReentries(of: walk, to: hole, answers: answers, memo: &reentryMemo),
						)
					}
				}
				let placed = PlacedSite(site: site, path: walk.sitePath(to: hole), route: route, opensSendableFunction: hole.opensSendableFunction, caseIndex: caseIndex, cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition, contents: contents)
				sites.append((placed, contents, fillContexts(along: walk.route)))
			case .enter, .leave:
				break
			}
		}
		// `SeamBuilderParameters.unreadableInsideFills`: of each fill around a place, outermost first, the declarations the
		// copies inside it leave uncarried of a label nothing on the way reads, nor `placeFields`, by label in order.
		func copiesInsideFills(_ contexts: [FillContext], placeFields: [SeamSignature.Hole.Field]) -> [SeamSignature.Hole.UncarriedDeclaration] {
			var copies = [SeamSignature.Hole.UncarriedDeclaration]()
			for context in contexts {
				guard let hidden = hiddenCopiesByFill[context.fill] else { continue }
				var labelsReadElsewhere = context.declaredLabels.union(placeFields.map(\.property.label))
				if let hole = context.hole {
					labelsReadElsewhere.formUnion(hole.fields.map(\.property.label))
					labelsReadElsewhere.formUnion(hole.cycleReentryDeclarations.map(\.property.label))
					labelsReadElsewhere.formUnion(hole.uncarriedDeclarations.map(\.property.label))
				}
				for label in hidden.keys.sorted() where !labelsReadElsewhere.contains(label) {
					copies += hidden[label] ?? []
				}
			}
			return copies
		}
		// What the calls that present each own place back add (`SiteAdditions`): the first declaration of each label, in the
		// order the tree's walk of calls reaches them.
		var presentedBySitePath = [[Property]: [SeamSignature.Hole.UncarriedDeclaration]]()
		for call in presentingCalls.sorted(by: { $0.order.lexicographicallyPrecedes($1.order) }) {
			let insideFills = copiesInsideFills(call.fillContexts, placeFields: call.hole.fields)
			var added = presentedBySitePath[call.hole.site.path, default: []]
			for declaration in call.boundOnPath + call.hole.uncarriedDeclarations + insideFills where !added.contains(where: { $0.property.label == declaration.property.label }) {
				added.append(declaration)
			}
			presentedBySitePath[call.hole.site.path] = added
		}
		return sites.map { placed, contents, fillContexts in
			guard let contents else { return placed }
			let ownLabels = Set(contents.uncarriedDeclarations.map(\.property.label))
			var calledCopies = (presentedBySitePath[placed.path] ?? []).filter { !ownLabels.contains($0.property.label) }
			let presentedLabels = ownLabels.union(calledCopies.map(\.property.label))
			calledCopies += copiesInsideFills(fillContexts, placeFields: []).filter { !presentedLabels.contains($0.property.label) }
			return PlacedSite(
				site: placed.site,
				path: placed.path,
				route: placed.route,
				opensSendableFunction: placed.opensSendableFunction,
				caseIndex: placed.caseIndex,
				cycleParameterLabelsAtPosition: placed.cycleParameterLabelsAtPosition,
				contents: HoleContents(
					declaredPathToOwner: contents.declaredPathToOwner,
					typesToOwner: contents.typesToOwner,
					stack: contents.stack,
					fields: contents.fields,
					uncarriedDeclarations: contents.uncarriedDeclarations,
					declarationsHiddenByFields: contents.declarationsHiddenByFields,
					calledCopyDeclarations: calledCopies,
					cycleReentryDeclarations: contents.cycleReentryDeclarations,
				),
			)
		}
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
		/// What the route above the frame's scope holds, as `SeamPlacesDrafts.routeFold(of:)` folds it over every route;
		/// for a fill's own frame, what the route above what it builds holds.
		let above: RouteAbove
	}

	/// The cycle identities on the route above a scope, which decide whether a call on it closes a cycle or builds in
	/// line: the route's own, the fills' alone (the route beneath a fill starts again from them), and the fills that a
	/// call above takes beneath one of its fills, which a call beneath that takes one of enters again, never builds.
	private struct RouteAbove {
		var some = Set<CycleID>()
		var someFills = Set<CycleID>()
		/// By the fill's declaration, the fill the call above built (`TypeFactsGraph.fills`) and the variant it built.
		var fillsTakenAbove = [DeclarationID: (fill: Int32, variant: VariantID)]()
	}

	private let world: TypeFactsGraph
	private let buildsInLine: [Bool]
	private let fillByEdge: [Int32: Int32]
	/// Whether the walk enters each variant: its tree leads to a place or to a call that passes builders up.
	private let leadsOn: [Bool]
	private var frames: [Frame]
	private var placeCount: Int32 = 0
	/// Beside each of `pendingEvents`, the hole of a `.reenteringCall`'s.
	private var pendingReenteredHoles = [SeamSignature.Hole?]()
	/// Whether the last event handed was `.leave`, whose step the next call pops.
	private var popsBeforeNext = false
	/// By call declaration, each of its fills' hole, in edge order, read once per call.
	private var fillHolesByCall = [DeclarationID: [SeamSignature.Hole]]()
	/// Events still to hand, last first.
	private var pendingEvents = [SeamSiteWalkEvent]()

	private mutating func leave() -> SeamSiteWalkEvent? {
		let frame = frames.removeLast()
		guard frame.stepCount > 0 else { return nil }
		var events = [SeamSiteWalkEvent]()
		var reenteredHoles = [(event: Int, hole: SeamSignature.Hole?)]()
		let declaration = world.declaration(of: frame.variant)
		if frame.filled == nil, passesUpBuilders(declaration) {
			events.append(.call(declaration))
		}
		// A call inside a fill that passes a fill an enclosing call built enters that fill again by name, after the call's own
		// entry, in the order the call takes its builders; only a fill whose tree leads on counts
		// (`SeamBuilderFamilies.emittingFillsByKey(inTreeRootedAt:)`).
		if frame.filled == nil {
			for (index, (edge, callee)) in zip(world.edgeFacts(from: declaration), world.calls(of: frame.variant)).enumerated() where edge.isFill {
				guard let reused = frame.above.fillsTakenAbove[world.declaration(of: callee)], reused.fill >= 0, leadsOn[Int(reused.variant)] else { continue }
				events.append(.reenteringCall(call: declaration, reusedFill: reused.fill))
				reenteredHoles.append((events.count - 1, filledHole(ofEdge: SeamPlacesLevelID(variant: frame.variant, edge: Int32(index)))))
			}
		}
		events.append(.leave)
		var holes = [SeamSignature.Hole?](repeating: nil, count: events.count)
		for (event, hole) in reenteredHoles {
			holes[event] = hole
		}
		pendingEvents = events.reversed()
		pendingReenteredHoles = holes.reversed()
		let event = pendingEvents.popLast()
		reenteredHole = pendingReenteredHoles.popLast() ?? nil
		popsBeforeNext = event == .leave
		return event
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
			// On this route: a fill a call above took beneath one of its fills is entered again, never built; a call whose
			// callee's cycle identity is on the route above closes the cycle.
			let calleeDeclaration = world.declaration(of: callee)
			guard !(edge.isFill && frame.above.fillsTakenAbove[calleeDeclaration] != nil) else { return nil }
			// A fill of a place nested by type whose case an earlier fill of the same call generates emits no code of its own,
			// and the walk passes it by, as the tree's does (`ScopeGenerator.fillEmitsCode`).
			guard !edge.isFill || fillEmitsCode(atEdge: edgeIndex, of: declaration, above: frame.above) else { return nil }
			var above = frame.above
			if edge.isFill {
				above.some = frame.above.someFills
				above.someFills.insert(world.cycle(of: calleeDeclaration))
				let edgeOffset = Int32(world.graph.edgeOffset(of: Int(declaration)))
				for (index, (fillEdge, fillCallee)) in zip(facts, callees).enumerated() where fillEdge.isFill {
					let takenDeclaration = world.declaration(of: fillCallee)
					guard frame.above.fillsTakenAbove[takenDeclaration] == nil else { continue }
					above.fillsTakenAbove[takenDeclaration] = (fillByEdge[edgeOffset + Int32(index)] ?? -1, fillCallee)
				}
			} else {
				above.some.insert(world.cycle(of: declaration))
			}
			guard !edge.isCallEdge || !above.some.contains(world.cycle(of: calleeDeclaration)) else { return nil }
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
				frames.append(Frame(variant: frame.variant, edges: [], next: 0, filled: filled, stepCount: route.count, above: above))
				return .enter
			} else {
				let opens = edge.opens.opensSendableFunction || world.isMadeSendableByClosingCall(callee)
				step = SeamSiteWalkStep(kind: .property, level: level, callee: callee, declaringDeclaration: declaringDeclaration, property: node.propertyID?.raw ?? -1, sitePathLength: pathLength + 1, opensSendableFunction: opens, isInSendableFunction: enclosed || opens)
			}
			route.append(step)
			frames.append(Frame(variant: callee, edges: Self.edgesInBuildOrder(of: callee, in: world), next: 0, filled: nil, stepCount: route.count, above: above))
			return .enter
		}
	}

	/// Whether the fill at `edgeIndex` of the call `declaration` emits its code on a route whose fills taken above are
	/// `above`'s: no earlier fill of the call that route builds holds a place nested by type of the same case
	/// (`ScopeGenerator.fillCaseKey(of:)`), as `Scope` names a call's fills.
	private mutating func fillEmitsCode(atEdge edgeIndex: Int32, of declaration: DeclarationID, above: RouteAbove) -> Bool {
		let holes = fillHoles(ofCall: declaration)
		let scope = world.graph.nodes[Int(declaration)].scope
		let fillOrdinal = Int(edgeIndex) - scope.propertiesToGenerate.count
		guard holes.indices.contains(fillOrdinal) else { return true }
		let caseKey = ScopeGenerator.fillCaseKey(of: holes[fillOrdinal])
		let targets = world.edges(from: declaration)
		for earlier in 0..<fillOrdinal where holes[earlier].enumPlace != nil {
			let earlierTarget = targets[targets.startIndex + scope.propertiesToGenerate.count + earlier]
			guard above.fillsTakenAbove[earlierTarget] == nil, ScopeGenerator.fillCaseKey(of: holes[earlier]) == caseKey else { continue }
			return false
		}
		return true
	}

	private mutating func fillHoles(ofCall declaration: DeclarationID) -> [SeamSignature.Hole] {
		if let known = fillHolesByCall[declaration] {
			return known
		}
		let holes = world.graph.nodes[Int(declaration)].scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
			switch argument {
			case let .fill(hole, _, _):
				hole
			case .passUp:
				nil
			}
		}
		fillHolesByCall[declaration] = holes
		return holes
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
	func filledHole(ofEdge level: SeamPlacesLevelID) -> SeamSignature.Hole? {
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
		// A fill edge reaches a variant of the fill's declaration that no route may build, where the call passes a fill an
		// enclosing call built by name: the call re-enters the variant the enclosing call built, so it leads on where any
		// variant of the declaration does (`ScopeGenerator.holdsCallReenteringEnclosingFill`).
		var fillCallersByDeclaration = [DeclarationID: [VariantID]]()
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
			// A fill edge links even where no route builds it in line: a call that passes a fill an enclosing call built enters
			// that fill again, and leads on where it does.
			let facts = world.edgeFacts(from: declaration)
			for (index, (target, callee)) in zip(world.edges(from: declaration), world.calls(of: variant)).enumerated() where buildsInLine[callOffset + index] || facts[facts.startIndex + index].isFill {
				if world.graph.nodes[Int(target)].key.leaf == .hole {
					leadsOn[Int(variant)] = true
				}
				callers[Int(callee)].append(variant)
				if facts[facts.startIndex + index].isFill {
					fillCallersByDeclaration[target, default: []].append(variant)
				}
			}
		}
		var pending = (0..<VariantID(world.variantCount)).filter { leadsOn[Int($0)] }
		while let variant = pending.popLast() {
			// Each declaration's fill callers are marked once, by the first of its variants found to lead on.
			for caller in callers[Int(variant)] + (fillCallersByDeclaration.removeValue(forKey: world.declaration(of: variant)) ?? []) where !leadsOn[Int(caller)] {
				leadsOn[Int(caller)] = true
				pending.append(caller)
			}
		}
		return leadsOn
	}
}
