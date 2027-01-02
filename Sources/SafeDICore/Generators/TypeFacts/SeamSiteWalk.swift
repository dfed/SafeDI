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
/// of a seam's own tree (`SeamSiteWalk`, the builders shaped from facts) takes its facts through this view: one world
/// holds the trees of every seam a pass reads, side by side.
struct SeamFactsView: Sendable {
	let world: TypeFactsGraph
	/// The seam's tree in `world`.
	let tree: TypeFactsTree

	/// The seam, where its tree starts.
	var seam: DeclarationID {
		world.declaration(of: rootVariant)
	}

	/// The variant the seam's tree starts at.
	var rootVariant: VariantID {
		tree.rootVariant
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
	/// How many properties of the site path lead to and include this step's segment.
	let sitePathLength: Int32
	/// Whether the step opens a `@Sendable` function of its own (`ReachedStep.buildsInSendableFunction`): a `@Sendable`
	/// wrapper's or builder function, a builder function a cycle makes `@Sendable`, or a fill whose function is `@Sendable`.
	let opensSendableFunction: Bool
	/// How many `@Sendable` functions, a fill's included, enclose the step's child: this step's own and those that the steps above
	/// open.
	let sendableFunctionCount: Int32

	/// Whether a `@Sendable` function encloses the step's child.
	var isInSendableFunction: Bool {
		sendableFunctionCount > 0
	}

	/// How many levels the step adds to those of its route (`SeamAssembledPlaces.levels(of:)`): a fill adds the call's and its
	/// own entry level, and what it builds adds none.
	var levelCount: Int {
		switch kind {
		case .property:
			1
		case .fill:
			2
		case .filled:
			0
		}
	}

	/// Whether the step is a fill the call passes.
	var isFill: Bool {
		switch kind {
		case .fill:
			true
		case .property, .filled:
			false
		}
	}
}

extension SeamSiteWalkStep {
	/// What a step is of itself, without the route above it: what `SeamSiteWalk.children(of:)` hands for an edge, which
	/// `step(after:)` joins to the route's last step.
	struct OwnPart: Equatable, Sendable {
		let kind: Kind
		let level: SeamPlacesLevelID
		let callee: VariantID
		let declaringDeclaration: DeclarationID
		let property: Int32
		/// How many properties the step adds to the site path (`SeamSiteWalk.sitePathSegment(of:)`).
		let sitePathSegmentLength: Int32
		let opensSendableFunction: Bool

		/// The step this part takes beneath `parent`, the route's last step, or at the seam's root where `parent` is `nil`.
		func step(after parent: SeamSiteWalkStep?) -> SeamSiteWalkStep {
			SeamSiteWalkStep(
				kind: kind,
				level: level,
				callee: callee,
				declaringDeclaration: declaringDeclaration,
				property: property,
				sitePathLength: (parent?.sitePathLength ?? 0) + sitePathSegmentLength,
				opensSendableFunction: opensSendableFunction,
				sendableFunctionCount: (parent?.sendableFunctionCount ?? 0) + (opensSendableFunction ? 1 : 0),
			)
		}
	}
}

/// A scope of a seam's tree up to what its subtree tells apart: the variant, whether it is the scope of one of the
/// variant's fills, and what of the route above it the subtree reads (`SeamSiteWalk.children(of:)`). Every route to one
/// key builds the same subtree, so a walk that reads per type or per declaration visits each key once; off cycles, a key
/// is its variant alone.
struct SeamRouteKey: Hashable, Sendable {
	let variant: VariantID
	/// For a fill's own scope, the fill's edge index among the call's edges, whose one child is what the fill builds; -1
	/// for the variant's own scope.
	let fillEdge: Int32
	/// The cycle identities on the route above that recur beneath the scope, outside the fills beneath it, along calls some
	/// route builds in line, sorted: the closings the subtree can meet. A call no route builds in line closes on every route
	/// whatever the key keeps, and a call beneath a fill closes on nothing above the fill but another one.
	let cyclesAbove: [CycleID]
	/// The cycle identities of the fills above that recur beneath the scope, sorted: a fill's route starts again from them.
	let fillCyclesAbove: [CycleID]
	/// The fills calls above took beneath one of their fills, of those a fill edge beneath the scope passes, sorted: what a
	/// call beneath enters again, never builds.
	let fillsTakenAbove: [FillTaken]

	/// A fill a call above took: what tells it from another, the world's fill (`TypeFactsGraph.fills`), and the variant
	/// built.
	struct FillTaken: Hashable, Sendable {
		let identity: TypeFactsTakenFill
		let fill: Int32
		let variant: VariantID
	}
}

extension SeamRouteKey {
	/// The fill of `fillsTakenAbove` that `identity` tells from the others.
	func fillTaken(_ identity: TypeFactsTakenFill) -> FillTaken? {
		let index = fillsTakenAbove.firstIndex(notBefore: identity, by: \.identity)
		return index < fillsTakenAbove.endIndex && fillsTakenAbove[index].identity == identity ? fillsTakenAbove[index] : nil
	}

	/// Whether a fill above builds `cycle`, of the identities that recur beneath the scope.
	func isBuiltByFillAbove(_ cycle: CycleID) -> Bool {
		let index = fillCyclesAbove.firstIndex(notBefore: cycle, by: \.self)
		return index < fillCyclesAbove.endIndex && fillCyclesAbove[index] == cycle
	}
}

extension Array {
	/// The index of the first element whose `key` isn't ordered before `value`, in an array sorted by it.
	fileprivate func firstIndex<Key: Comparable>(notBefore value: Key, by key: (Element) -> Key) -> Int {
		var range = indices
		while !range.isEmpty {
			let middle = range.lowerBound + range.count / 2
			if key(self[middle]) < value {
				range = (middle + 1)..<range.upperBound
			} else {
				range = range.lowerBound..<middle
			}
		}
		return range.lowerBound
	}
}

/// One edge of a key's scope as the seam's tree takes it, in build order (`SeamSiteWalk.children(of:)`).
struct SeamRouteChild: Sendable {
	/// The edge's index among the scope's declaration's edges.
	let edgeIndex: Int32
	/// The step down the edge, without the route above.
	let step: SeamSiteWalkStep.OwnPart
	/// Whether the edge's target is a hole of the seam: a place, which builds nothing beneath.
	let isHole: Bool
	/// Whether some route builds the edge in line (`SeamPlacesDrafts.routeFold(of:in:)`).
	let isBuiltInLine: Bool
	/// Whether the edge calls a type whose cycle identity is on the route above, which closes the cycle there.
	let closesCycle: Bool
	/// The scope the step builds, or `nil` where the tree builds nothing beneath the edge: a hole, an alias, an edge no
	/// route builds in line, a closing, a fill another fill of the call emits the code of, or a fill a call above took.
	let childKey: SeamRouteKey?
	/// Whether the child's tree leads to a place, a call that passes builders up, or a call that re-enters a fill whose
	/// tree does: the walk of places goes down only such a child.
	let leadsOn: Bool
}

/// One site of a seam's own tree, the key every per-site reader shares (the per-site hole contents, the shaped
/// builders, the per-path places): the site's position among the `.place` events of the seam's walk, so the walk's order.
struct SeamSiteID: Hashable, Sendable {
	let ordinal: Int32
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
	/// A scope beneath the route's last step that the walk does not enter again, as every label reaches it in a form an entry
	/// before brought (`SeamSiteWalk.init(view:foldedBuildsInLine:enteringScopesAgainOnlyWhereALabelDiffersIn:)`): the step to it, not pushed, and its first
	/// visit (`SeamSiteWalk.visit`).
	case visitedBefore(step: SeamSiteWalkStep, firstVisit: Int)
}

/// The walk of one seam's tree from its facts: a cursor over `SeamSiteWalkEvent`s. `route` is the route to the scope
/// the last event is at, root first.
struct SeamSiteWalk {
	/// - Parameter foldedBuildsInLine: Whether some route builds each call in line, where the seam's drafts folded it already
	///   (`SeamPlacesDrafts.buildsInLine`): the fold is one per seam.
	/// - Parameter places: The seam's place graph, where the walk is to enter each scope on its first route, and again only on a
	///   route that brings some label in a form no visit before did, as `places` binds the labels, or lacks a type of a loop
	///   that stands above the scope on every route before: the walk then meets each place a few times, however many routes lead
	///   to it. `nil` for a walk down every route.
	init(view: SeamFactsView, foldedBuildsInLine: TypeFactsTreeColumn<Bool>? = nil, enteringScopesAgainOnlyWhereALabelDiffersIn places: SeamAssembledPlaces? = nil) {
		let world = view.world
		tree = view.tree
		self.world = world
		let buildsInLine = foldedBuildsInLine ?? SeamPlacesDrafts.routeFold(of: view.tree, in: world).buildsInLine
		self.buildsInLine = buildsInLine
		var fillByEdge = [Int32: Int32]()
		var firstFillBuildingTheSame = TypeFactsTreeColumn<Int32>(repeating: -1, for: view.tree.fills)
		// The world holds the fills of one call beside each other, in the order of its edges. The table has a row for each fill of
		// the tree, and the one by target an entry for each fill of the call at hand.
		var call = -1
		var firstFillByTarget = [DeclarationID: Int32]()
		var fillsBuildingTheSame = [Int32: [Int32]]()
		for index in view.tree.fills {
			let edge = world.fills[Int(index)].edge
			fillByEdge[edge] = fillByEdge[edge] ?? index
			let callOfFill = world.graph.source(ofEdge: Int(edge))
			if callOfFill != call {
				call = callOfFill
				firstFillByTarget = [:]
			}
			let targets = world.edges(from: DeclarationID(call))
			let target = targets[targets.startIndex + Int(edge) - world.graph.edgeOffset(of: call)]
			let first = firstFillByTarget[target] ?? index
			firstFillByTarget[target] = first
			firstFillBuildingTheSame[Int(index)] = first
			fillsBuildingTheSame[first, default: []].append(index)
		}
		self.fillByEdge = fillByEdge
		self.firstFillBuildingTheSame = firstFillBuildingTheSame
		self.fillsBuildingTheSame = fillsBuildingTheSame
		(leadsOn, holdsCallPassingPlacesUp) = Self.variantsLeadingOn(in: view.tree, of: world, buildsInLine: buildsInLine)
		reach = Self.reachSets(of: view.tree, in: world, buildsInLine: buildsInLine, fillByEdge: fillByEdge)
		rootKey = SeamRouteKey(variant: view.rootVariant, fillEdge: -1, cyclesAbove: [], fillCyclesAbove: [], fillsTakenAbove: [])
		frames = []
		fillKeySets = FillKeySets(fillCount: world.fills.count)
		if let places {
			let graph = routeGraph()
			if graph.callerCounts.contains(where: { $0 > 1 }) {
				ways = SeamSiteWays(of: graph, walk: &self, in: places)
			}
		} else {
			findRoutesFromRoot()
		}
		frames = [Frame(key: rootKey, children: children(of: rootKey), next: 0)]
	}

	/// The key of the seam's root scope.
	let rootKey: SeamRouteKey

	/// The sets of fills’ keys that the seam's own sites name (`FillAroundSite.enclosingKeys`).
	private(set) var fillKeySets: FillKeySets

	/// The route to the scope the last event is at, root first.
	private(set) var route = [SeamSiteWalkStep]()
	/// For a `.reenteringCall`, the hole of the called seam its call passes the reused fill for: what the copy of the place
	/// inside the call leaves uncarried hides it from the fill; `nil` at every other event.
	var reenteredHole: SeamSignature.Hole? {
		reenteredPlace?.hole
	}

	/// A place a call passes a fill built above for: the hole of the called seam, and the call's scope at the fill's edge.
	struct ReenteredPlace {
		let hole: SeamSignature.Hole?
		let level: SeamPlacesLevelID
	}

	/// For a `.reenteringCall`, the place its call passes the reused fill for; `nil` at every other event.
	private(set) var reenteredPlace: ReenteredPlace?

	/// What finding `ways` read of the seam's loops, empty where there are none: the readers of the walk's sites and calls go on
	/// from it, so that no loop is read again for them.
	var reentryMemo = SeamCycleReentryMemo()

	/// What the readings of the sites keep for the next one. A seam with a loop through a fill reads its sites again once the
	/// levels of its steps are known, which tell a site only of its loops: what is bound on its route stays.
	var sitesRead = SitesRead.readOnce

	enum SitesRead {
		/// No reading follows the first.
		case readOnce
		case keepsFirstReading
		/// What the first reading found, in the order in which the walk reaches the sites.
		case read([SiteRead?])
	}

	/// What a site’s route tells of it, whichever levels the seam's types have.
	struct SiteRead {
		/// The labels that the walk told the site of when it was read, or `nil` for every label.
		fileprivate let labelsTold: Set<String>?
		fileprivate let bound: SeamSignature.Places.BoundOnRoute
		/// The contents but what the loops hand the site.
		fileprivate var contents: HoleContents
		/// Of each uncarried declaration a type above the seam could build, by its position, the scope that declares it, whose
		/// child it is built in; none once the places in those children's trees are among the contents.
		fileprivate var buildableTrees: [(declaration: Int32, scope: Int32)]
	}

	/// Which `@Sendable` function a declaration bound outside it is told with, beside the answer
	/// (`SeamSignature.Places.Query.uncarriedDeclarationAndLevel(of:among:)`): the graph's levels say the rest.
	private struct UncarriedAnswer: Hashable {
		let answer: SeamSignature.Places.Answer
		let levelOfOwner: Int?
		let levelOfFillOpened: Int?
	}

	/// A declaration told of without the places in the tree it is built in, by its identity, and the list of those places
	/// (`SeamPlaceTrees.PlacesByScope`).
	private struct DeclarationInTree: Hashable {
		let declaration: ObjectIdentifier
		let list: Int
	}

	/// The child of a scope that the walk enters.
	fileprivate struct ChildOfScope: Hashable {
		/// The node of the scope, by the order the walk enters it, the root 0.
		let scope: Int
		let property: Property
	}

	/// What the calls inside each call's fills hide from them (`TypeFactsGraph.fillReentryHidings`), folded once per call and
	/// the fills enclosing it, however often the seam's places are read: by the call, and the set of the keys of those fills, one
	/// of `fillKeySets`.
	var hidingsByCall = [NumberPair: TypeFactsGraph.ReentryHidingsFold]()

	/// Whether a call in a `@Sendable` function closes a loop on a key's scope, for each scope a fill builds that
	/// `isMadeSendableByClosingCall(_:building:)` was asked about.
	var isClosedOnInSendableFunctionByKey = [SeamRouteKey: Bool]()

	/// Which routes the walk goes down, or `nil` where it goes down each.
	private(set) var ways: SeamSiteWays?
	/// The visit of the scope at the end of `route`, where the walk goes down only the routes of `ways`.
	private(set) var visit = 0

	/// The cycle identities of the declarations that a route of `graph` can build again beneath themselves, also where a fill
	/// leads back to them, which a scope's key doesn't say (`SeamRouteKey.cyclesAbove`).
	func cyclesBuiltAgain(in graph: SeamRouteGraph) -> Set<CycleID> {
		var cyclesBuiltAgain = Set<CycleID>()
		for scope in graph.scopes {
			let cycle = world.cycle(of: world.declaration(of: scope.key.variant))
			guard let bit = reach.bitByCycle[cycle], !cyclesBuiltAgain.contains(cycle) else { continue }
			GenerationWork.record(scope.children.count, by: .findingScopesOnSeveralRoutes)
			if scope.children.contains(where: { reach.contains(bit, beneath: $0.key.variant) }) {
				cyclesBuiltAgain.insert(cycle)
			}
		}
		return cyclesBuiltAgain
	}

	/// The scopes the walk enters, each once, as its first route builds it.
	private mutating func routeGraph() -> SeamRouteGraph {
		struct Entered {
			let scope: Int
			let children: [SeamRouteChild]
			var next = 0
		}
		var scopes = [SeamRouteGraph.Scope]()
		var firstReachedThrough = [(scope: Int, child: Int)?]()
		var callerCounts = [Int]()
		var numberByScope = TableByKey<SeamRouteScope, Int>()
		var fromTheLeavesUp = [Int]()
		func add(_ key: SeamRouteKey, as scope: SeamRouteScope, reachedThrough: (scope: Int, child: Int)?) -> Int {
			numberByScope.setValue(scopes.count, for: scope)
			scopes.append(SeamRouteGraph.Scope(key: key, isInSendableFunction: scope.isInSendableFunction))
			firstReachedThrough.append(reachedThrough)
			callerCounts.append(0)
			return scopes.count - 1
		}
		var entered = [Entered(scope: add(rootKey, as: SeamRouteScope(rootKey, isInSendableFunction: false), reachedThrough: nil), children: children(of: rootKey))]
		while let top = entered.last {
			guard top.next < top.children.count else {
				fromTheLeavesUp.append(top.scope)
				entered.removeLast()
				continue
			}
			entered[entered.count - 1].next += 1
			let child = top.children[top.next]
			guard let childKey = keyEntered(by: child) else { continue }
			let scope = SeamRouteScope(childKey, isInSendableFunction: scopes[top.scope].isInSendableFunction || child.step.opensSendableFunction)
			let known = numberByScope[scope]
			let number = known ?? add(childKey, as: scope, reachedThrough: (top.scope, scopes[top.scope].children.count))
			scopes[top.scope].children.append(SeamRouteGraph.Child(index: top.next, step: child.step, key: childKey, scope: number))
			callerCounts[number] += 1
			if known == nil {
				entered.append(Entered(scope: number, children: children(of: childKey)))
			}
		}
		return SeamRouteGraph(scopes: scopes, numberByScope: numberByScope, firstReachedThrough: firstReachedThrough, fromTheRootDown: fromTheLeavesUp.reversed(), callerCounts: callerCounts)
	}

	/// The key of the scope the walk enters through `child`, or `nil` where it enters none: it leads to nothing a reader of
	/// the walk keeps.
	func keyEntered(by child: SeamRouteChild) -> SeamRouteKey? {
		guard !child.isHole, let childKey = child.childKey, child.leadsOn, isSilentByKey[childKey] != true else { return nil }
		return childKey
	}

	/// What the walk does at the child at `index` of the scope it is in, which it enters where one route leads to each scope.
	private func arrival(atChild index: Int) -> SeamSiteWays.Arrival? {
		if let ways {
			ways.arrival(atChild: index, beneath: visit)
		} else {
			.entering(visit: 0)
		}
	}

	/// The next event, or `nil` once the walk is done.
	mutating func next() -> SeamSiteWalkEvent? {
		if popsBeforeNext {
			popsBeforeNext = false
			route.removeLast()
			visit = frames.last?.visit ?? 0
		}
		if let pending = pendingEvents.popLast() {
			popsBeforeNext = pending == .leave
			reenteredPlace = pendingReenteredPlaces.popLast() ?? nil
			return pending
		}
		reenteredPlace = nil
		// Each child the walk passes by is skipped in this loop, never by calling `next()` again. The root's frame stays: the
		// walk is done once its children are.
		while let frame = frames.last, frame.next < frame.children.count || frames.count > 1 {
			guard frame.next < frame.children.count else {
				return leave()
			}
			frames[frames.count - 1].next += 1
			let child = frame.children[frame.next]
			if child.isHole {
				placeCount += 1
				return .place(site: SeamSiteID(ordinal: placeCount - 1), hole: child.step.step(after: route.last))
			}
			guard let childKey = keyEntered(by: child), let arrival = arrival(atChild: frame.next) else { continue }
			switch arrival {
			case let .visitedBefore(firstVisit):
				return .visitedBefore(step: child.step.step(after: route.last), firstVisit: firstVisit)
			case let .entering(childVisit):
				route.append(child.step.step(after: route.last))
				frames.append(Frame(key: childKey, children: children(of: childKey), next: 0, visit: childVisit))
				visit = childVisit
				return .enter
			}
		}
		return nil
	}

	/// Whether the scope the walk is at is what a fill builds, in a `@Sendable` function, as a closing call makes it one: no
	/// level says so, since the levels of one fill are the same on each route.
	mutating func isAtFillOpenedByClosingCall() -> Bool {
		if let step = route.last, step.kind == .filled, let frame = frames.last {
			isMadeSendableByClosingCall(step.callee, building: keyVisited(for: frame.key))
		} else {
			false
		}
	}

	/// Finds, for a walk down every route, the route keys it can reach from the root, and whether the walk beneath each is
	/// silent: it meets no place, no call that passes builders up and no call that enters a fill again, only scopes, which no
	/// reader of the walk keeps anything of, so the walk passes it by. Done once per seam, before the walk, in one pass
	/// over the keys; every route to a key builds the same subtree, so a walk through layers of builders that lead on only
	/// to the call that closes their cycle enters none of their routes.
	private mutating func findRoutesFromRoot() {
		// Each key's silence is found once every key beneath it has its own, deepest first: no key is beneath itself, as the
		// walk ends.
		var pending = [(key: rootKey, isExpanded: false)]
		var expanded = Set<SeamRouteKey>()
		while let (top, isExpanded) = pending.popLast() {
			let children = children(of: top)
			if isExpanded {
				isSilentByKey[top] = !children.contains(where: \.isHole)
					&& !(top.fillEdge < 0 && passesUpBuilders(world.declaration(of: top.variant)))
					&& reenteredFills(of: top).isEmpty
					&& children.allSatisfy { child in !child.leadsOn || child.childKey.map { isSilentByKey[$0] == true } ?? true }
			} else if expanded.insert(top).inserted {
				pending.append((top, true))
				for child in children where child.leadsOn {
					if let childKey = child.childKey, !expanded.contains(childKey) {
						pending.append((childKey, false))
					}
				}
			}
		}
	}

	/// Each edge of `key`'s scope in build order, as the seam's tree takes it: the step down it, and the key of the scope
	/// it builds where it builds one. A fill's own scope has one child, what the fill builds. A walk that reads only per type
	/// or per declaration can visit each key once, as every route to a key builds the same subtree.
	mutating func children(of key: SeamRouteKey) -> [SeamRouteChild] {
		if let known = childrenByKey[key] {
			return known
		} else {
			let children = childrenAfresh(of: key)
			childrenByKey[key] = children
			return children
		}
	}

	/// The key whose children a reader that asks per type reads for the scope a child with `key` builds
	/// (`SeamSiteWays.keyVisited(for:)`): `key` itself where the walk goes down each route.
	func keyVisited(for key: SeamRouteKey) -> SeamRouteKey {
		ways?.keyVisited(for: key) ?? key
	}

	private mutating func childrenAfresh(of key: SeamRouteKey) -> [SeamRouteChild] {
		let declaration = world.declaration(of: key.variant)
		let targets = world.edges(from: declaration)
		let facts = tree.edgeFacts(from: declaration, in: world)
		let callees = world.calls(of: key.variant)
		let callOffset = world.variants.callOffset(of: Int(key.variant))
		let above = RouteAbove(key)
		guard key.fillEdge < 0 else {
			// What the fill builds: the fill's one child, the same edge's callee, built as the hole's property.
			let edgeIndex = key.fillEdge
			let edge = facts[facts.startIndex + Int(edgeIndex)]
			let callee = callees[callees.startIndex + Int(edgeIndex)]
			let node = world.graph.nodes[Int(targets[targets.startIndex + Int(edgeIndex)])]
			let opens = edge.opens.opensSendableFunction || tree.isMadeSendableByClosingCall(callee, in: world)
			return [SeamRouteChild(
				edgeIndex: edgeIndex,
				step: SeamSiteWalkStep.OwnPart(kind: .filled, level: SeamPlacesLevelID(variant: key.variant, edge: edgeIndex), callee: callee, declaringDeclaration: -1, property: node.propertyID?.raw ?? -1, sitePathSegmentLength: 1, opensSendableFunction: opens),
				isHole: false,
				isBuiltInLine: true,
				closesCycle: false,
				childKey: self.key(of: callee, fillEdge: -1, above: above),
				leadsOn: leadsOn[Int(callee)],
			)]
		}
		var children = [SeamRouteChild]()
		for edgeIndex in edgesInBuildOrder(of: key.variant) {
			let callee = callees[callees.startIndex + Int(edgeIndex)]
			let node = world.graph.nodes[Int(targets[targets.startIndex + Int(edgeIndex)])]
			let level = SeamPlacesLevelID(variant: key.variant, edge: edgeIndex)
			let isBuiltInLine = buildsInLine[callOffset + Int(edgeIndex)]
			switch node.key.leaf {
			case .hole:
				let isSendableWrapper = node.property?.propertyType.isSendable ?? false
				children.append(SeamRouteChild(edgeIndex: edgeIndex, step: SeamSiteWalkStep.OwnPart(kind: .property, level: level, callee: callee, declaringDeclaration: declaration, property: node.propertyID?.raw ?? -1, sitePathSegmentLength: 1, opensSendableFunction: isSendableWrapper), isHole: true, isBuiltInLine: isBuiltInLine, closesCycle: false, childKey: nil, leadsOn: false))
			case .alias:
				children.append(SeamRouteChild(edgeIndex: edgeIndex, step: SeamSiteWalkStep.OwnPart(kind: .property, level: level, callee: callee, declaringDeclaration: declaration, property: node.propertyID?.raw ?? -1, sitePathSegmentLength: 1, opensSendableFunction: false), isHole: false, isBuiltInLine: isBuiltInLine, closesCycle: false, childKey: nil, leadsOn: false))
			case .none:
				children.append(child(along: edgeIndex, of: key, above: above, isBuiltInLine: isBuiltInLine))
			}
		}
		return GenerationWork.taking(children, by: .findingSeamRouteChildren)
	}

	/// The fills the call at `key`'s scope passes by name that a call above built, in edge order, each with the hole of the
	/// called seam the call passes it for: the call enters them again where their trees lead on. None for a fill's scope.
	mutating func reenteredFills(of key: SeamRouteKey) -> [(reusedFill: Int32, place: ReenteredPlace)] {
		guard key.fillEdge < 0 else { return [] }
		let declaration = world.declaration(of: key.variant)
		var reentered = [(reusedFill: Int32, place: ReenteredPlace)]()
		let edges = world.edgeFacts(from: declaration)
		let callees = world.calls(of: key.variant)
		for index in 0..<edges.countBeside(callees) where edges.edge(at: index).isFill {
			let edge = edges.edge(at: index)
			let callee = callees[callees.startIndex + index]
			guard let reused = takenAbove(key, fillAtEdge: Int32(index), of: declaration) ?? fillClosedOn(byEdge: Int32(index), of: key.variant, callee: callee, isCallEdge: edge.isCallEdge, above: key), leadsOn[Int(reused.variant)] else { continue }
			let level = SeamPlacesLevelID(variant: key.variant, edge: Int32(index))
			reentered.append((reused.fill, ReenteredPlace(hole: filledHole(ofEdge: level), level: level)))
		}
		return reentered
	}

	/// The fills that the call at `key`'s scope enters again, where the walk finds nothing else of the scope: no place, no call
	/// that passes builders up, and no scope beneath it. `nil` where it finds something else, or nothing.
	mutating func fillsOnlyEnteredAgain(byScopeOf key: SeamRouteKey) -> [Int32]? {
		guard key.fillEdge < 0,
		      !passesUpBuilders(world.declaration(of: key.variant)),
		      children(of: key).allSatisfy({ !$0.isHole && keyEntered(by: $0) == nil })
		else { return nil }
		let reused = reenteredFills(of: key).map(\.reusedFill)
		return reused.isEmpty ? nil : reused
	}

	/// Whether anything beneath `fill`, which `step` enters, differs for being beneath it, besides the labels that reach it: a call
	/// that enters it again, beneath it or beneath another fill of its call. What that other fill declares hides labels from this
	/// one's places in the round it opens, so an error about them names this fill's place too. `reachedByCaller` gives what the
	/// calls of the step's caller reach (`reachedBeneathCalls(of:)`), and is asked only where nothing beneath the fill itself tells.
	func isToldOfBeneathItsCall(_ fill: Int32, along step: SeamSiteWalkStep.OwnPart, reachedByCaller: () -> ReachedBeneathCalls) -> Bool {
		// The world holds no fill for the step, so nothing says what enters it again. Every fill of the tree has a bit.
		guard fill >= 0, let fillBit = reach.bitByFill[world.takenFill(world.fills[Int(fill)])] else { return true }
		if reach.contains(fillBit, beneath: step.callee) {
			return true
		} else if let bit = reach.bitByCycle[world.cycle(of: world.declaration(of: step.callee))],
		          world.calls(of: step.callee).contains(where: { $0 >= 0 && tree.variants.holds($0) && reach.contains(bit, beneath: $0) })
		{
			return true
		} else {
			return reachedByCaller().contains(fillBit)
		}
	}

	/// What the calls of `variant` reach, its fills' among them.
	func reachedBeneathCalls(of variant: VariantID) -> ReachedBeneathCalls {
		ReachedBeneathCalls(callees: world.calls(of: variant).filter { $0 >= 0 && tree.variants.holds($0) }, in: reach)
	}

	/// The innermost fill on `route` that builds the same as `fill`, one of the world's fills, with its position.
	private static func lastFill(on route: [SeamSiteWalkStep], buildingTheSameAs fill: Int32, firstFillBuildingTheSame: TypeFactsTreeColumn<Int32>) -> (position: Int, fill: Int32)? {
		for (position, step) in route.enumerated().reversed() {
			if case let .fill(routeFill, _) = step.kind, routeFill >= 0, firstFillBuildingTheSame[Int(routeFill)] == firstFillBuildingTheSame[Int(fill)] {
				return (position, routeFill)
			}
		}
		return nil
	}

	/// The labels that the places of a call’s fills carry, read once for all the fills of the call that build the same. One function
	/// builds them, and which of the places comes first follows from the order the called type’s tree declares them in: none is
	/// read alone.
	struct LabelsCarriedByFills {
		struct Labels {
			/// Those that each of the places carries on each way to it.
			var onEveryWay: Set<String>
			/// Those that some place carries on some way.
			var onSomeWay: Set<String>

			init(of hole: SeamSignature.Hole) {
				onEveryWay = hole.labelsCarriedOnEveryWay
				onSomeWay = Set(hole.fieldsOfEveryWay.map(\.property.label))
			}
		}

		/// - Parameters:
		///   - fill: The fill on a step of the walk’s route, -1 where the world holds none for the step.
		///   - hole: The place it fills.
		mutating func labels(ofFillsBuildingTheSameAs fill: Int32, filling hole: SeamSignature.Hole, on walk: SeamSiteWalk) -> Labels {
			guard fill >= 0 else { return Labels(of: hole) }
			let first = walk.firstFillBuildingTheSame[Int(fill)]
			if let known = labelsByFirstFill[first] {
				return known
			} else {
				let labels = walk.places(filledLike: first).reduce(into: Labels(of: hole)) { labels, hole in
					let ofHole = Labels(of: hole)
					labels.onEveryWay.formIntersection(ofHole.onEveryWay)
					labels.onSomeWay.formUnion(ofHole.onSomeWay)
				}
				labelsByFirstFill[first] = labels
				return labels
			}
		}

		private var labelsByFirstFill = [Int32: Labels]()
	}

	/// The places of the fills that build the same as `first`, the first of them.
	private func places(filledLike first: Int32) -> [SeamSignature.Hole] {
		fillsBuildingTheSame[first, default: []].compactMap(place(ofFill:))
	}

	/// The place that `fill` fills.
	func place(ofFill fill: Int32) -> SeamSignature.Hole? {
		let edge = Int(world.fills[Int(fill)].edge)
		let call = world.graph.source(ofEdge: edge)
		let edgeCount = world.edges(from: DeclarationID(call)).count
		return world.graph.nodes[call].scope.hole(ofFillBeforeLast: edgeCount - 1 - (edge - world.graph.edgeOffset(of: call)))
	}

	/// The key (`ScopeGenerator.fillKey(of:)`) of the fill whose code a call that re-enters `reusedFill`
	/// (`reenteredFills(of:)`) passes by name.
	func keyOfFillPassed(for reusedFill: Int32) -> String {
		world.fillKeyTexts[Int(world.fills[Int(firstFillBuildingTheSame[Int(reusedFill)])].key)]
	}

	/// The site path to `hole`, a `.place` event's step, with the route the walk holds at that event: the properties from
	/// the seam's root to the hole's property, as `SeamSignature.Hole.Site.path` holds them. Asked of the route alone, since a
	/// closure that captures a walk copies it for each method it calls on it.
	static func sitePath(along route: [SeamSiteWalkStep], to hole: SeamSiteWalkStep, in world: TypeFactsGraph) -> [Property] {
		route.flatMap { sitePathSegment(of: $0, in: world) } + sitePathSegment(of: hole, in: world)
	}

	/// The properties a step adds to the site path: its property, or for `.fill` the filled hole's path before its
	/// property in its fill (`SeamSignature.Hole.pathBeforePropertyInItsFill`).
	func sitePathSegment(of step: SeamSiteWalkStep) -> [Property] {
		Self.sitePathSegment(of: step, in: world)
	}

	private static func sitePathSegment(of step: SeamSiteWalkStep, in world: TypeFactsGraph) -> [Property] {
		switch step.kind {
		case .property, .filled:
			propertyBuilt(by: step, in: world).map { [$0] } ?? []
		case .fill:
			filledHole(ofEdge: step.level, in: world).map(\.pathBeforePropertyInItsFill) ?? []
		}
	}

	/// The property that `step`, which goes down no `.fill`, builds.
	private static func propertyBuilt(by step: SeamSiteWalkStep, in world: TypeFactsGraph) -> Property? {
		let targets = world.edges(from: world.declaration(of: step.level.variant))
		return world.graph.nodes[Int(targets[targets.startIndex + Int(step.level.edge)])].property
	}

	/// One of the seam's own sites as the walk reaches it, placed in the graph its facts assemble.
	struct PlacedSite {
		let site: SeamSiteID
		let path: [Property]
		/// Its route in the graph, `nil` where a level was not assembled.
		let route: SeamSignature.Places.Route?
		/// Whether the hole is held in a `Sendable` wrapper, which opens its function.
		let opensSendableFunction: Bool
		/// The labels each level of its route takes as cycle parameters at its place
		/// (`SeamAssembledPlaces.cycleParametersAtPosition(along:to:)`).
		let cycleParameterLabelsAtPosition: [[String]]?
		/// What its hole holds, read off the graph along its route; `nil` where the route was not assembled.
		var contents: HoleContents?
		/// Its owner's visit on the walk, by a number of its own: sites with one owner visit stand inside the same fills.
		let ownerVisit: Int
		/// The fills of calls on its route, outermost first.
		var fillsAround = [FillAroundSite]()
		/// Where the walk met the place before on another route, that first site's index among the sites: this one is the same
		/// place, named by the first's path, with what its own route binds.
		var firstSite: Int?
		/// Whether the route goes round no loop, where that of the first site does: the place is named by this route then, whose
		/// every step has a level in the seam's enums (`SeamSiteWays.goesRoundNoLoop(onVisit:)`).
		var namesPlace = false
		/// The labels `contents` tells of, where another route to the place told every other label before
		/// (`SeamLabelsToldAnew`), or `nil` for every label.
		var labelsToldAnew: Set<String>?
		/// The labels that the route leaves out since a way before told the place the same of them, or `nil` for every label that it
		/// doesn’t tell of: it enters other fills than the first site’s, which bind labels of their own around the place.
		var labelsLeftOut: Set<String>? = []

		/// What each label names in a round that enters one of the fills around the place again in a `@Sendable` function, where
		/// that is bound outside the function (`outsideReenteredFills`): for the first of the fills that has it so and whose
		/// scopes don't declare the label beneath it. The same for every site of one `ownerVisit`.
		func declarationsOutside(outsideReenteredFills: [Int32: [String: SeamSignature.Hole.UncarriedDeclaration]]) -> [String: SeamSignature.Hole.UncarriedDeclaration] {
			var declarationsOutside = [String: SeamSignature.Hole.UncarriedDeclaration]()
			for fillAround in GenerationWork.taking(fillsAround, by: .findingValuesOfLaterRounds) {
				for (label, declaration) in GenerationWork.taking(outsideReenteredFills[fillAround.fill] ?? [:], by: .findingValuesOfLaterRounds) where declarationsOutside[label] == nil && !fillAround.declaredLabels.contains(label) {
					declarationsOutside[label] = declaration
				}
			}
			return declarationsOutside
		}

		/// The way to the place in a round that enters one of the fills around it again in a `@Sendable` function, where the
		/// place reads a label this way's fields hold and `declarationsOutside` says is bound outside that function
		/// (`declarationsOutside(outsideReenteredFills:)`), or one that `declarationsOutsideLevelsMadeAnew` names, which this way
		/// binds; `nil` where there is none but `labelsRefused`, which is asked only where there is one. `firstSite` is the index
		/// of the place's first site.
		func inLaterRound(declarationsOutside: [String: SeamSignature.Hole.UncarriedDeclaration], declarationsOutsideLevelsMadeAnew: [String: SeamSignature.Hole.UncarriedDeclaration], labelsRefused: () -> Set<String>, firstSite: Int) -> PlacedSite? {
			guard let contents, !declarationsOutside.isEmpty || !declarationsOutsideLevelsMadeAnew.isEmpty else { return nil }
			let outsideOnThisWay = GenerationWork.taking(contents.fields, by: .findingValuesOfLaterRounds).compactMap { field in
				declarationsOutsideLevelsMadeAnew[field.property.label] != nil ? nil : declarationsOutside[field.property.label]
			} + GenerationWork.taking(declarationsOutsideLevelsMadeAnew, by: .findingValuesOfLaterRounds).sorted { $0.key < $1.key }.map(\.value)
			guard !outsideOnThisWay.isEmpty else { return nil }
			let labelsRefused = labelsRefused()
			let outside = outsideOnThisWay.filter { !labelsRefused.contains($0.property.label) }
			guard !outside.isEmpty else { return nil }
			return PlacedSite(
				site: site,
				path: path,
				route: route,
				opensSendableFunction: opensSendableFunction,
				cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition,
				contents: HoleContents(
					declaredPathToOwner: contents.declaredPathToOwner,
					typesToOwner: contents.typesToOwner,
					stack: contents.stack,
					fields: [],
					uncarriedDeclarations: outside,
					declarationsHiddenByFields: [],
					calledCopyDeclarations: [],
					cycleReentryDeclarations: [],
				),
				ownerVisit: ownerVisit,
				fillsAround: fillsAround,
				firstSite: firstSite,
				labelsToldAnew: Set(outside.map(\.property.label)),
			)
		}

		/// The way to the place in a round where the ways to the places filled around it hand none of the labels that
		/// `labelsSomeWayLacksByFill` names for their fills: a caller that binds one above has to know that this way is without it.
		func onWaysWithoutValues(labelsSomeWayLacksByFill: [Int32: Set<String>], labelsBoundOutside: Set<String>, labelsRefused: () -> Set<String>, firstSite: Int) -> PlacedSite? {
			guard let contents else { return nil }
			var labels = Set<String>()
			for fillAround in GenerationWork.taking(fillsAround, by: .findingValuesOfLaterRounds) {
				labels.formUnion((labelsSomeWayLacksByFill[fillAround.fill] ?? []).subtracting(fillAround.declaredLabels))
			}
			labels.subtract(labelsBoundOutside)
			guard !labels.isEmpty else { return nil }
			labels.subtract(labelsRefused())
			guard !labels.isEmpty else { return nil }
			return PlacedSite(
				site: site,
				path: path,
				route: route,
				opensSendableFunction: opensSendableFunction,
				cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition,
				contents: HoleContents(
					declaredPathToOwner: contents.declaredPathToOwner,
					typesToOwner: contents.typesToOwner,
					stack: contents.stack,
					fields: [],
					uncarriedDeclarations: [],
					declarationsHiddenByFields: [],
					calledCopyDeclarations: [],
					cycleReentryDeclarations: [],
				),
				ownerVisit: ownerVisit,
				fillsAround: fillsAround,
				firstSite: firstSite,
				labelsToldAnew: labels,
			)
		}
	}

	/// A fill of a call on a site's route: the world's fill, by its index; the call, with the keys of the fills of the calls
	/// enclosing it, a set of `fillKeySets` (`TypeFactsGraph.fillReentryHidings(ofFillsOf:enclosingKeys:pathLabels:work:)`); the
	/// key of the fill and the hole it fills; and the labels the scopes from its root down to the site's owner declare.
	struct FillAroundSite {
		let fill: Int32
		let call: DeclarationID
		/// Shared by the sites inside the same calls.
		let enclosingKeys: KeySets.ID
		let hole: SeamSignature.Hole?
		let declaredLabels: Set<String>
		/// The number of `declaredLabels` among the sets that the sites of the walk are told of.
		let numberOfDeclaredLabels: Int
		/// Whether a `@Sendable` function stands on the way from the filled place down to the site's owner, that place's own
		/// builder included. Such a function takes no level, so nothing that a round makes above it reaches the site.
		let isLeftThroughSendableFunction: Bool
	}

	/// The labels that the scopes of routes declare between a fill’s root and a place, each set once, by a number. Many routes
	/// lead from one fill through the same scopes: a set for each would grow with the routes times the labels.
	private struct DeclaredLabels {
		static let none = 0

		private(set) var sets: [Set<String>] = [[]]

		/// The number of the set `number` with what the scope of `declaration` binds.
		mutating func adding(bindingsOf declaration: DeclarationID, to number: Int, in world: TypeFactsGraph) -> Int {
			let step = NumberPair(number, Int(declaration))
			if let known = numberByScopeBeneath[step] {
				return known
			} else {
				let made = self.number(of: sets[number].union(world.worldBindings(of: Int(declaration)).lazy.map { world.labelTexts[Int($0.label)] }))
				numberByScopeBeneath[step] = made
				return made
			}
		}

		/// The number of the set `number` with what a fill of `hole` declares for the scopes beneath it: the property it builds and
		/// the fields of its hole it binds (`ScopeGenerator.fieldForms(of:boundLabels:)`), those passed by value. A deferred field it
		/// binds from the site's struct only where a pass before found it read so, which the facts do not hold yet.
		mutating func adding(boundByFillOf hole: SeamSignature.Hole, to number: Int) -> Int {
			if let known = numberByFillBeneath[number]?[hole.identity] {
				return known
			} else {
				let made = self.number(of: sets[number]
					.union(ScopeGenerator.propertiesBeingBuilt(byFillOf: hole).map(\.label))
					.union(hole.fields.lazy.filter { !$0.isDeferredParameter }.map(\.property.label)))
				numberByFillBeneath[number, default: [:]][hole.identity] = made
				return made
			}
		}

		private mutating func number(of labels: Set<String>) -> Int {
			if let known = numberBySet[labels] {
				return known
			} else {
				numberBySet[labels] = sets.count
				sets.append(labels)
				return sets.count - 1
			}
		}

		private var numberBySet: [Set<String>: Int] = [[]: DeclaredLabels.none]
		private var numberByScopeBeneath = [NumberPair: Int]()
		private var numberByFillBeneath = [Int: [ObjectIdentifier: Int]]()
	}

	/// The labels that a way to a place leaves out, though it loops back to other types or enters other fills than the ways before.
	enum LabelsLeftOut {
		/// Those that it would tell the place the same of as a way before, but for those given by site.
		case toldBefore(except: [Int: Set<String>])
		/// None.
		case none
	}

	/// What a hole of the seam's own tree holds, read off the graph its facts assemble along the site's route: what of
	/// `SeamSignature.Hole` a site decides, but the presentation additions of the calls that present it (the called
	/// copies, the declarations replaced on paths to calls).
	struct HoleContents {
		/// Empty, as `stack`, on a way that names no place (`PlacedSite.namesPlace`).
		let declaredPathToOwner: [SeamSignature.Hole.DeclaredProperty]
		let typesToOwner: [SeamSignature.Hole.PathType]
		let stack: [SeamSignature.Places.StackEntry]
		let fields: [SeamSignature.Hole.Field]
		/// The site's own uncarried declarations, in binding order.
		var uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		let declarationsHiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField]
		/// What the copies of the site's place inside the fills on its route leave uncarried, which the hole holds after its
		/// own (`DependencyTreeGenerator.UnreadableInsideFills`): of a label no scope from the fill's root down reads, nor the
		/// filled hole carries.
		let calledCopyDeclarations: [SeamSignature.Hole.UncarriedDeclaration]
		/// What the cycles of the seam's tree hand the site's owner when they build it again
		/// (`SeamAssembledPlaces.cycleReentries(along:to:answers:labelsLostByLevelsMadeAnew:memo:)`).
		var cycleReentryDeclarations: [SeamSignature.Hole.CycleReentryDeclaration]
		/// The labels of those of `cycleReentryDeclarations` that only a level made anew loses.
		var labelsLostByLevelsMadeAnew = Set<String>()
	}

	/// The seam's own sites, in the order the walk reaches them, placed in `places`, each with its hole's contents: one
	/// query over the graph per seam, one pass up each site's route.
	/// - Parameters:
	///   - view: The seam's facts, which `places` is assembled from.
	///   - seamType: The seam whose tree the world is, which a call that presents one of its own places back names in what
	///     the path to the call binds (`Hole.UncarriedDeclaration.Reason.boundByPassingUpSeam`).
	///   - seamModule: The seam's module.
	/// - Parameter walk: The seam's walk, not yet stepped (`SeamSiteWalk(view:foldedBuildsInLine:)`). It stays so, and takes on
	///   the closings found here, so that what reads it next doesn't find them again.
	/// - Parameter hidden: What the calls inside fills hide, which can tell two ways to a place apart.
	/// - Parameter labelsLeftOut: Which labels a way may leave out, wherever nothing but its loops, fills and builds tells it apart from
	///   the ways before.
	static func ownSites(of places: SeamAssembledPlaces, view: SeamFactsView, walk givenWalk: inout SeamSiteWalk, hidden: inout DependencyTreeGenerator.HiddenInsideFills, seamType: TypeDescription, seamModule: ModuleIdentity, labelsLeftOut: LabelsLeftOut = .toldBefore(except: [:])) -> [PlacedSite] {
		let world = view.world
		let query = SeamSignature.Places.Query(of: places.places)
		// What the first reading found. Its lists are handed to the sites as they are reached, so that no site holds two of them.
		var firstReading = [SiteRead?]()
		if case let .read(sitesRead) = givenWalk.sitesRead {
			firstReading = sitesRead
			givenWalk.sitesRead = .readOnce
		}
		var walk = givenWalk
		typealias FillContext = FillAroundSite
		var sites = [(placed: PlacedSite, contents: HoleContents?, fillContexts: [FillContext])]()
		// What the calls inside each fill that pass an enclosing call's fill again leave uncarried in their copies of its
		// place, by the reused fill and label, in the order the walk reaches the calls.
		var hiddenCopiesByFill = [Int32: [String: [SeamSignature.Hole.UncarriedDeclaration]]]()
		// The holes those were read from: many routes lead to calls that pass a fill for one hole.
		var holesReadByFill = [Int32: Set<ObjectIdentifier>]()
		// By fill and label, what the seam's tree declares outside the `@Sendable` function in which a call beneath the fill enters
		// it again, through a seam that doesn't pass the label: the first round reads it, and no later one can. Where several
		// routes enter the fill again beneath different declarations of the label, this is the one on the first route walked.
		var outsideReenteredFills = [Int32: [String: SeamSignature.Hole.UncarriedDeclaration]]()
		/// Of those a type above the seam could build, the child of a scope whose tree each is built in.
		var buildableTreesOutsideReenteredFills = [(fill: Int32, label: String, child: ChildOfScope)]()
		/// A fill that calls enter again, with what decides which labels of the levels above such a call it can tell.
		struct ReenteredFill: Hashable {
			let fill: Int32
			/// The call's place for the fill, whose fields the call passes; `nil` where the call need pass none.
			let place: SeamPlacesLevelID?
		}
		var numberByReenteredFill = TableByKey<ReenteredFill, Int>()
		/// By the number of the reentered fill, the levels whose every label `outsideReenteredFills` has or the call passes. Where
		/// a fill's own calls enter all the fills beside it, as many routes as triples of fills end in such a call, nearly all of
		/// them through these levels only.
		var levelsTold = [Set<Int>]()
		/// By the same number, the scopes of the walk’s route whose own levels, and those of every scope above them, are all told: a
		/// call beneath such a scope looks at the levels below it alone.
		var scopesTold = [Set<Int>]()
		func number(ofReenteredFill fill: ReenteredFill) -> Int {
			if let number = numberByReenteredFill[fill] {
				return number
			} else {
				numberByReenteredFill.setValue(levelsTold.count, for: fill)
				levelsTold.append([])
				scopesTold.append([])
				return levelsTold.count - 1
			}
		}
		var labelNumbers = SeamSignature.Places.RouteAnswers.LabelNumbers()
		/// The labels of the fields of each hole that a call enters a fill again for.
		var labelsPassedByHole = [ObjectIdentifier: Set<String>]()
		func labelsPassed(for hole: SeamSignature.Hole) -> Set<String> {
			if let known = labelsPassedByHole[hole.identity] {
				return known
			} else {
				let labels = Set(hole.fields.map(\.property.label))
				labelsPassedByHole[hole.identity] = labels
				return labels
			}
		}
		/// The levels of the walk's route (`SeamAssembledPlaces.levels(of:)`), kept as the walk goes down and up, with how many
		/// each step added, or `nil` for a step without a level.
		var levelsOnRoute = [Int]()
		var levelCountsOnRoute = [Int?]()
		var stepCountWithoutLevel = 0
		let firstFillBuildingTheSame = walk.firstFillBuildingTheSame
		/// The labels that a level binds before its next property, read once for each level.
		struct LabelsOfLevel {
			/// What a call beneath the level can tell of. A parameter of the seam is the caller's own, and what the level builds
			/// after its next property isn't bound yet: `RouteAnswers` leaves neither outside a function.
			var toTell = [String]()
			/// The labels whose declarations above the level it hides from a call beneath it, also where it binds its own only
			/// after its next property. A cycle parameter isn't among them: not every call hands one.
			var hidden = Set<String>()
		}
		// Dies with this walk: no other seam reads it.
		var labelsByLevel = [LabelsOfLevel?](repeating: nil, count: places.places.levels.count)
		func labels(ofLevel level: Int) -> LabelsOfLevel {
			if let known = labelsByLevel[level] {
				return known
			} else {
				var labels = LabelsOfLevel()
				for (index, declaration) in GenerationWork.taking(places.places.declarationsBeforeAnyNextProperty(ofLevel: level), by: .findingValuesOfLaterRounds).enumerated() {
					if !declaration.isSeamParameter, places.places.isBoundBeforeNextProperty(level: level, declaration: index) {
						labels.toTell.append(declaration.field.property.label)
					}
					if !declaration.isCycleParameter {
						labels.hidden.insert(declaration.field.property.label)
					}
				}
				labelsByLevel[level] = labels
				return labels
			}
		}
		/// What a level on the path to a call declares, by its list of declarations, ordered for the scope's variant, `nil` for a
		/// fill's own scope, which keeps the list's order. The calls beneath one scope each leave it by a level of its own with
		/// the one list.
		struct LevelOnPath: Hashable {
			let declarationList: Int
			let variant: VariantID?
			/// The library type whose place is filled, where the level is the one that a fill opens.
			let variantFilled: VariantID?
			let isRoot: Bool
		}
		/// A call that presents one of the seam's own places back: the place's copy it presents, what the path to it binds and
		/// the fills around it, with its position in the order the tree's walk of calls reaches it (`holesPassedUp`), which
		/// visits each scope's children in the order the scope lists them, a call before what its fills build.
		struct PresentingCall {
			let order: [Int32]
			let hole: SeamSignature.Hole
			let levelsOnPath: [LevelOnPath]
			let fillContexts: [FillContext]
		}
		var presentingCalls = [PresentingCall]()
		var reentryMemo = givenWalk.reentryMemo
		// The places in the tree of each child of a scope on a route (`UncarriedDeclaration.placesInTree`), as the tree's walk
		// lists them (`SeamBuilderParameters.places(inTreeOf:building:declaredAt:seamType:)`): a scope's own place or the
		// places its call passes up, then its children's, the last edge first. The walk enters the scopes in build order, so
		// each scope it enters, and each place, is kept as a node with its children by edge, and the lists are read off
		// the nodes only when a declaration asks for one.
		var placeTrees = SeamPlaceTrees()
		var nodeByChild = TableByKey<ChildOfScope, Int>()
		var scopesOnRoute = [0]
		// The positions, among the levels of the route (`SeamAssembledPlaces.levels(of:)`), of the fills' entry levels whose fill
		// a closing call opens a `@Sendable` function for, each with the labels the calls of its loop hand that function, kept as
		// the walk goes down and up. The builders of the fill's own places are handed no other label from outside the function,
		// though the function may take one that what it builds requires.
		var fillEntriesOpened = [Int: Set<String>]()
		var levelCountOnRoute = 0
		/// The labels that the calls of a loop hand the function building each of its members. A type has one function, whichever
		/// way leads to it, and the places a variant is met at tell only of the first.
		lazy var labelsHandedInCycle = {
			var labels = [CycleID: Set<String>]()
			for (variant, parameters) in places.variantCycleParameters?.parametersByVariant ?? [:] {
				labels[world.cycle(of: world.declaration(of: variant)), default: []].formUnion(GenerationWork.taking(parameters, by: .findingValuesOfLaterRounds).lazy.map(\.parameter.property.label))
			}
			return labels
		}()
		/// The node of each visit of a scope, where the walk goes down only some routes (`SeamSiteWalk.ways`).
		var nodeByVisit = [0: 0]
		/// Links the node of the scope the walk is at to `node`, the scope `step` builds.
		func addChild(_ node: Int, builtBy step: SeamSiteWalkStep) {
			let parent = scopesOnRoute[scopesOnRoute.count - 1]
			placeTrees.scopes[parent].children.append((edge: step.level.edge, scope: node))
			guard step.kind == .property, let property = propertyBuilt(by: step, in: world) else { return }
			nodeByChild.setValue(node, for: ChildOfScope(scope: parent, property: property))
			// A public mock's root declares what it promotes as the non-optional value it builds
			// (`mockRootBinding(ofChild:of:)`), which a declaration asks for the child's tree by.
			if parent == 0, nodeByChild[ChildOfScope(scope: parent, property: property.asUnwrappedProperty)] == nil {
				nodeByChild.setValue(node, for: ChildOfScope(scope: parent, property: property.asUnwrappedProperty))
			}
		}
		/// By the scope that holds a place, however many routes lead there, and the edge that builds it.
		var siteByPlace = [NumberPair: Int]()
		/// The visit of each of `sites`.
		var visitBySite = [Int]()
		/// The path of each place that a later route than the first names (`PlacedSite.namesPlace`), by the path of the first.
		var namingPathByFirstPath = [[Property]: [Property]]()
		/// For each site, by its position in `sites`, its `SiteRead.buildableTrees`.
		var buildableTreesBySite = [Int: [(declaration: Int32, scope: Int32)]]()
		/// By the scope that holds places, what the route to it alone decides of them, which its places share.
		var typesToOwnerByScope = [Int: [SeamSignature.Hole.PathType]]()
		var boundOnRouteByScope = [Int: SeamSignature.Places.BoundOnRoute]()
		// Read off the walk once, since each reading of it there copies it.
		let ways = walk.ways
		// What callers could build in place of the library type.
		var treesOnWays = SeamTreesOnWays()
		// Without a `@Sendable` function, a loop hands a place nothing by the type it comes back to until the levels are known.
		let readsPlainWays = ways != nil && givenWalk.reentryMemo.levelsOfSteps == nil && !walk.holdsCallPassingPlacesUp && walk.buildsEverythingInPlainFunctions
		var labelsToldAnew = ways.map(SeamLabelsToldAnew.init(on:))
		let labelsToldBesides: [Int: Set<String>]? = switch labelsLeftOut {
		case let .toldBefore(labelsBySite): labelsBySite
		case .none: nil
		}
		let tellsOnlyWhatIsNew = labelsToldBesides != nil && readsPlainWays && ways?.someLoopClosesOnFilledPlace == false && walk.fillsNoPlaceThatCyclesBindFor
		/// What the ways to a place told of the labels, by the place’s first site.
		var contentsToldBySite = [Int: SeamSiteWays.ContentsTold]()
		// The keys of the fills each call passes, read once per call.
		var fillKeysByCall = [DeclarationID: KeySets.ID]()
		var declaredLabels = DeclaredLabels()
		func fillContexts(along route: [SeamSiteWalkStep]) -> [FillContext] {
			// The keys of the fills of the calls enclosing each step's, as the tree's walk of a call's fills reaches them
			// (`TypeFactsGraph.reentryCalls()`): a fill's tree is inside every fill of its call.
			let innermostFill = route.lastIndex(where: \.isFill) ?? route.endIndex
			var enclosingKeysByStep = [KeySets.ID]()
			var enclosingKeys = KeySets.empty
			for (position, step) in route.enumerated() {
				enclosingKeysByStep.append(enclosingKeys)
				// Only a fill farther down reads the keys.
				if step.isFill, position < innermostFill {
					let call = world.declaration(of: step.level.variant)
					let keys = fillKeysByCall[call] ?? hidden.fillKeySets.set(ofFills: world.reentryFillEdges(of: call), of: call)
					fillKeysByCall[call] = keys
					enclosingKeys = hidden.fillKeySets.union(enclosingKeys, keys)
				}
			}
			var contexts = [FillContext]()
			var declaredBeneath = DeclaredLabels.none
			var isSendableFunctionBeneath = false
			// What the scopes above the outermost fill declare is beneath no fill.
			let outermostFill = route.firstIndex(where: \.isFill) ?? route.endIndex
			for (position, step) in route.enumerated().dropFirst(outermostFill).reversed() {
				switch step.kind {
				case let .fill(fill, _):
					let filledHole = filledHole(ofEdge: step.level, in: world)
					if let filledHole, filledHole.property.propertyType.isSendable {
						isSendableFunctionBeneath = true
					}
					contexts.append(FillContext(fill: fill, call: world.declaration(of: step.level.variant), enclosingKeys: enclosingKeysByStep[position], hole: filledHole, declaredLabels: declaredLabels.sets[declaredBeneath], numberOfDeclaredLabels: declaredBeneath, isLeftThroughSendableFunction: isSendableFunctionBeneath))
					if let filledHole {
						declaredBeneath = declaredLabels.adding(boundByFillOf: filledHole, to: declaredBeneath)
					}
				case .property, .filled:
					// The step into a fill tells of the way through the called library too, whose own types hand their levels on.
					if step.kind == .property, step.opensSendableFunction {
						isSendableFunctionBeneath = true
					}
					declaredBeneath = declaredLabels.adding(bindingsOf: world.declaration(of: step.callee), to: declaredBeneath, in: world)
				}
			}
			return contexts.reversed()
		}
		// The fills around each visited scope that holds a place, read once for all places the scope holds.
		var fillContextsByScope = [Int: [FillContext]]()
		/// By the position of a site in `sites`, what is bound outside the `@Sendable` function in which a loop makes the level anew
		/// that leads to the site (`SeamAssembledPlaces.loopsMakingLevelsAnew(on:to:memo:)`), by label.
		var outsideLevelsMadeAnew = [Int: [String: SeamSignature.Hole.UncarriedDeclaration]]()
		/// Of those a type above the seam could build, the child of a scope whose tree each is built in.
		var buildableTreesOutsideLevelsMadeAnew = [(site: Int, label: String, child: ChildOfScope)]()
		/// The declarations of each level on the path to a call: a cycle's calls present places at many routes through the same
		/// levels, which the walk would otherwise order again at each.
		var boundInDeclarationOrder = TableByKey<LevelOnPath, [SeamSignature.Places.Declaration]>()
		/// `level` on the walk's route. A route holds one level per scope it reaches, and the scope at `position` past the root is
		/// the one its step before enters.
		func levelOnPath(_ level: Int, ofScopeAt position: Int, filling variantFilled: VariantID?) -> LevelOnPath {
			let variant: VariantID?
			if position == 0 {
				variant = view.rootVariant
			} else {
				let step = walk.route[position - 1]
				variant = step.kind == .property || step.kind == .filled ? step.callee : nil
			}
			return LevelOnPath(declarationList: places.places.levels[level].declarationList, variant: variant, variantFilled: variantFilled, isRoot: position == 0)
		}
		/// The declarations of `level` bound before any next property, in the order the tree's walk of calls binds them on the
		/// path to a call (`DependencyTreeGenerator.declarationsBound(by:includingForwardedProperties:reason:)`): a type's own in
		/// the order it declares its dependencies, then the rest as the level lists them. The seam's own forwarded properties come
		/// from its caller, which fills the builder.
		///
		/// Where a fill opens the level, what the library type hands its place of a value that it receives itself is left out:
		/// the value comes from above the type's call, so the level that makes it, or the seam's own parameter, tells of it. A
		/// value that the type is forwarded is its call's own (`isReceiveBoundAgain`, where a call presents another seam's place).
		func boundDeclarationsInDeclarationOrder(of level: LevelOnPath) -> [SeamSignature.Places.Declaration] {
			if let ordered = boundInDeclarationOrder[level] {
				return ordered
			} else {
				let dependenciesOfTypeFilled = level.variantFilled.map { world.graph.nodes[Int(world.declaration(of: $0))].scope.instantiable.dependencies }
				let declarations = places.places.declarationLists[level.declarationList].filter { declaration in
					let isReceivedByTypeFilled = declaration.isFieldOfSeamParameter && dependenciesOfTypeFilled?.contains { $0.isForwarded && $0.property.label == declaration.field.property.label } == false
					return !(level.isRoot && declaration.isSeamParameter) && !isReceivedByTypeFilled
				}
				let dependencies = level.variant.map { world.graph.nodes[Int(world.declaration(of: $0))].scope.instantiable.dependencies } ?? []
				var rankByLabel = [String: Int]()
				for (rank, dependency) in dependencies.enumerated() where rankByLabel[dependency.property.label] == nil {
					rankByLabel[dependency.property.label] = rank
				}
				let ordered = declarations.enumerated().sorted { first, second in
					let firstRank = rankByLabel[first.element.field.property.label] ?? dependencies.count
					let secondRank = rankByLabel[second.element.field.property.label] ?? dependencies.count
					return firstRank != secondRank ? firstRank < secondRank : first.offset < second.offset
				}.map(\.element)
				boundInDeclarationOrder.setValue(ordered, for: level)
				return ordered
			}
		}
		// What this reading keeps where it is the first of two.
		var sitesReadNow = [SiteRead?]()
		// The declaration each answer is, made once: every way through a level tells of the same ones. The graph's declaration
		// isn't kept beside it: a copy for each answer was nearly half of a wide library's memory.
		var uncarriedByAnswer = TableByKey<UncarriedAnswer, (uncarried: SeamSignature.Hole.UncarriedDeclaration, level: Int)>()
		/// What is bound above a scope that a loop comes back to in a `@Sendable` function, for the sites beneath it.
		struct AboveLoop {
			let route: SeamSignature.Places.Route
			/// What no field of a place in the function carries (`RouteAnswers.uncarried`).
			let uncarried: [SeamSignature.Places.Answer]
			let labelsBoundOutside: Set<String>
			/// Of the labels bound outside that function, those that a level made anew loses, by the place the level leads to.
			var answersLost = [SeamSignature.HoleType: [SeamSignature.Places.Answer]]()
		}
		/// By the node of the scope: every site beneath it has the same route down to it.
		var aboveLoops = [Int: AboveLoop]()
		/// By a scope of the route that is a call, and a fill of that call: the labels that each such fill, and those further out in
		/// the same `@Sendable` function, were asked for. What isn’t bound outside the function for the outer one isn’t for the
		/// inner one.
		var labelsAskedByFill = [NumberPair: Set<String>]()
		/// The labels that only some of the ways to the place of each such fill hand it.
		var labelsSomeWayLacksByFill = [Int32: Set<String>]()
		/// The fills that build their type outside a `@Sendable` function of their own, each by the scope of its call, as in
		/// `labelsAskedByFill`: another way to the same call can bind other labels above it.
		var plainFillsAsked = Set<NumberPair>()
		/// Notes the labels that some way to `filledHole`, which `fill` fills at `call`, lacks and no level above binds either: there,
		/// what fills a place beneath reads them of the seam’s caller, though another way hands them.
		/// - Parameter position: The step of the walk’s route that the call is.
		func noteLabelsSomeWayLacks(toPlace filledHole: SeamSignature.Hole, filledBy fill: Int32, at call: SeamPlacesLevelID, above position: Int) {
			var labelsLacked = reentryMemo.labelsTold(onWaysTo: filledHole).ofFieldsSomeWayLacks
			guard !labelsLacked.isEmpty, let levels = places.levels(of: Array(walk.route.prefix(position))) else { return }
			GenerationWork.record(levels.count, by: .findingValuesOfLaterRounds)
			for level in (levels + [places.inLineLevelByDraft[call]].compactMap(\.self)).reversed() where !labelsLacked.isEmpty {
				labelsLacked.subtract(labels(ofLevel: level).hidden)
			}
			if !labelsLacked.isEmpty {
				labelsSomeWayLacksByFill[fill, default: []].formUnion(labelsLacked)
			}
		}
		/// Notes, for each fill on the route that builds its type inside a `@Sendable` function, its own or one that encloses the
		/// call, what the function's outside binds of the labels that only some of the ways to the filled place hand the fill: on the
		/// others the place beneath is without it.
		func noteLabelsOnlySomeWaysToFillsHold() {
			var levelCount = 0
			var fillFurtherOut: NumberPair?
			for (position, step) in walk.route.enumerated() {
				defer { levelCount += step.levelCount }
				if step.opensSendableFunction {
					fillFurtherOut = nil
				}
				guard case let .fill(fill, _) = step.kind else { continue }
				let fillInScope = NumberPair(scopesOnRoute[levelCount], fill)
				if !step.opensSendableFunction, plainFillsAsked.insert(fillInScope).inserted, let filledHole = filledHole(ofEdge: step.level, in: world) {
					noteLabelsSomeWayLacks(toPlace: filledHole, filledBy: fill, at: step.level, above: position)
				}
				guard step.opensSendableFunction || step.isInSendableFunction else { continue }
				let labelsAskedFurtherOut = fillFurtherOut.flatMap { labelsAskedByFill[$0] } ?? []
				fillFurtherOut = fillInScope
				guard labelsAskedByFill[fillInScope] == nil, let filledHole = filledHole(ofEdge: step.level, in: world) else { continue }
				let labelsSomeWayLacks = reentryMemo.labelsTold(onWaysTo: filledHole).ofFieldsSomeWayLacks
				labelsAskedByFill[fillInScope] = labelsAskedFurtherOut.union(labelsSomeWayLacks)
				if step.opensSendableFunction, !labelsSomeWayLacks.isEmpty {
					labelsSomeWayLacksByFill[fill, default: []].formUnion(labelsSomeWayLacks)
				}
				guard !labelsSomeWayLacks.isSubset(of: labelsAskedFurtherOut),
				      let levels = places.levels(of: Array(walk.route.prefix(position))),
				      let levelOfCall = places.inLineLevelByDraft[step.level]
				else { continue }
				let route = SeamSignature.Places.Route(levels: levels + [levelOfCall])
				GenerationWork.record(route.levels.count, by: .findingValuesOfLaterRounds)
				let answers = SeamSignature.Places.RouteAnswers(
					route: route,
					siteOpensSendableFunction: step.opensSendableFunction,
					places: places.places,
					labels: &labelNumbers,
					cycleParameterLabelsAtPosition: places.cycleParametersAtPosition(along: walk.route, to: step.level).map { Array($0.map(\.labels).prefix(route.levels.count)) },
					fillEntriesOpenedByClosingCalls: fillEntriesOpened,
				)
				noteOutsideReenteredFills(answers, of: fill, holding: labelsSomeWayLacks.contains, openedFor: step.opensSendableFunction ? filledHole.property : nil)
			}
		}
		/// Notes what `answers` bind outside the `@Sendable` function that a place of `property` opens, of the labels `holding` picks,
		/// as bound outside the function of `fill`, or for no property the one that encloses the call.
		func noteOutsideReenteredFills(_ answers: SeamSignature.Places.RouteAnswers, of fill: Int32, holding: (String) -> Bool, openedFor property: Property?) {
			lazy var positionByLevel = answers.route.lastPositionByLevel
			for answer in answers.uncarried {
				let label = places.places.label(of: answer)
				guard answers.labelsBoundOutsideSendableFunction.contains(label), holding(label), outsideReenteredFills[fill]?[label] == nil else { continue }
				// No value forwarded into the function reaches what the fill above builds.
				let (uncarried, level) = if let property {
					query.uncarriedDeclarationAndLevel(of: answer) { _ in
						SeamSignature.Places.SendableFunctionOpened(property: property, function: .other)
					}
				} else {
					query.uncarriedDeclarationAndLevel(of: answer, among: answers)
				}
				outsideReenteredFills[fill, default: [:]][label] = uncarried
				if uncarried.isBuildableAboveSeam, let position = positionByLevel[level], scopesOnRoute.indices.contains(position) {
					buildableTreesOutsideReenteredFills.append((fill, label, ChildOfScope(scope: scopesOnRoute[position], property: uncarried.property)))
				}
			}
		}
		/// Those labels that `answers` leaves to the seam’s caller though a loop through a library type’s place binds them anew. The
		/// loop comes back to a type on the walk’s route above the value, or to the one right beneath it, which fills that place.
		/// A position counts levels and the walk’s route counts steps, but both lead to the same type: a fill’s step stands for two
		/// levels, and the step of what it builds, which always follows, for none.
		func labelsReboundByLoops(of answers: SeamSignature.Places.RouteAnswers, reentryMemo: inout SeamCycleReentryMemo) -> Set<String> {
			guard let lastPosition = answers.positionsHandedOnByCalls.values.max(), let root = walk.route.first else { return [] }
			GenerationWork.record(lastPosition, by: .findingValuesOfLaterRounds)
			return walk.route.prefix(lastPosition + 2).dropFirst().reduce(into: []) { labels, step in
				let loops = reentryMemo.loopsThroughFills(comingBackTo: world.declaration(of: step.level.variant), from: world.declaration(of: root.level.variant), in: world)
				labels.formUnion(loops?.labelsBoundOnLoops.intersection(answers.positionsHandedOnByCalls.keys) ?? [])
			}
		}
		while let event = walk.next() {
			switch event {
			case let .call(call):
				for argument in world.graph.nodes[Int(call)].scope.holeArguments {
					switch argument {
					case let .passUp(hole):
						placeTrees.scopes[scopesOnRoute[scopesOnRoute.count - 1]].own.append(hole.site)
					case .fill:
						break
					}
				}
				let ownCopies = world.graph.nodes[Int(call)].scope.holeArguments.compactMap { argument -> SeamSignature.Hole? in
					switch argument {
					case let .passUp(hole):
						hole.site.seamType == seamType ? hole : nil
					case .fill:
						nil
					}
				}
				guard !ownCopies.isEmpty, let levels = places.levels(of: walk.route) else { break }
				// Of each fill on the path, the library type whose place it fills, by the position of the level that the fill opens: a
				// fill's step stands for two levels, and the step of what it builds, which always follows, for none.
				let variantFilledByPosition = {
					var variantFilledByPosition = [Int: VariantID]()
					var levelCount = 0
					for step in walk.route {
						switch step.kind {
						case .property:
							levelCount += 1
						case .fill:
							variantFilledByPosition[levelCount + 1] = step.level.variant
							levelCount += 2
						case .filled:
							break
						}
					}
					return variantFilledByPosition
				}()
				let levelsOnPath = levels.enumerated().map { position, level in levelOnPath(level, ofScopeAt: position, filling: variantFilledByPosition[position]) }
				let fillContextsOfCall = fillContexts(along: walk.route)
				for hole in ownCopies {
					presentingCalls.append(PresentingCall(order: walk.route.map(\.level.edge), hole: hole, levelsOnPath: levelsOnPath, fillContexts: fillContextsOfCall))
				}
			case let .reenteringCall(_, reusedFill):
				if let hole = walk.reenteredHole, holesReadByFill[reusedFill, default: []].insert(hole.identity).inserted {
					for declaration in hole.uncarriedDeclarations {
						hiddenCopiesByFill[reusedFill, default: [:]][declaration.property.label, default: []].append(declaration)
					}
				}
				guard let reentered = walk.reenteredPlace, let reenteredHole = reentered.hole, let (entry, fillEntered) = Self.lastFill(on: walk.route, buildingTheSameAs: reusedFill, firstFillBuildingTheSame: firstFillBuildingTheSame) else { break }
				// What the entry's own fill builds stands inside the function the fill opens.
				let sendableFunctionCount = walk.route.last?.sendableFunctionCount ?? 0
				guard reenteredHole.isSendable || sendableFunctionCount > walk.route.prefix(entry + 2).last?.sendableFunctionCount ?? 0, stepCountWithoutLevel == 0 else { break }
				// The scope of a call that builds nothing of the seam's own beneath it has no level: the function its step opens is
				// then the place's.
				let levelOfCall = places.inLineLevelByDraft[reentered.level]
				let atAnyPlace = number(ofReenteredFill: ReenteredFill(fill: fillEntered, place: nil))
				let atPlace = number(ofReenteredFill: ReenteredFill(fill: fillEntered, place: reentered.level))
				var scopesToTell = [(scope: Int, levelCount: Int)]()
				var toldLevelCount = levelsOnRoute.count
				for (scope, levelCount) in zip(scopesOnRoute.reversed(), levelCountsOnRoute.reversed()) {
					guard !scopesTold[atAnyPlace].contains(scope), !scopesTold[atPlace].contains(scope) else { break }
					scopesToTell.append((scope, levelCount ?? 0))
					toldLevelCount -= levelCount ?? 0
				}
				let levelsToTell = levelsOnRoute.dropFirst(toldLevelCount) + [levelOfCall].compactMap(\.self)
				GenerationWork.record(levelsToTell.count, by: .findingValuesOfLaterRounds)
				let hasLevelToTell = levelsToTell.enumerated().contains { position, level in
					guard !levelsTold[atAnyPlace].contains(level), !levelsTold[atPlace].contains(level) else { return false }
					let labelsFound = outsideReenteredFills[fillEntered] ?? [:]
					let labelsNotFound = GenerationWork.taking(labels(ofLevel: level).toTell, by: .findingValuesOfLaterRounds).filter { labelsFound[$0] == nil }
					let labelsPassed = labelsPassed(for: reenteredHole)
					guard labelsPassed.isSuperset(of: labelsNotFound) else {
						// A level beneath may declare the label again, which this call then can't tell of: the next route may.
						return labelsNotFound.contains { label in
							!labelsPassed.contains(label) && !levelsToTell.dropFirst(position + 1).contains { levelBeneath in
								GenerationWork.record(1, by: .findingValuesOfLaterRounds)
								return labels(ofLevel: levelBeneath).hidden.contains(label)
							}
						}
					}
					levelsTold[labelsNotFound.isEmpty ? atAnyPlace : atPlace].insert(level)
					return false
				}
				guard hasLevelToTell else {
					// Which place calls matters only from the first level on that is told there alone.
					var number = toldLevelCount == 0 || scopesTold[atAnyPlace].contains(scopesOnRoute[scopesOnRoute.count - scopesToTell.count - 1]) ? atAnyPlace : atPlace
					var levels = levelsToTell[...]
					for (scope, levelCount) in scopesToTell.reversed() {
						if !levels.prefix(levelCount).allSatisfy(levelsTold[atAnyPlace].contains) {
							number = atPlace
						}
						levels = levels.dropFirst(levelCount)
						scopesTold[number].insert(scope)
					}
					break
				}
				let labelsPassed = labelsPassed(for: reenteredHole)
				let route = SeamSignature.Places.Route(levels: levelsOnRoute + [levelOfCall].compactMap(\.self))
				GenerationWork.record(route.levels.reduce(toldLevelCount) { $0 + places.places.declarationsBeforeAnyNextProperty(ofLevel: $1).count }, by: .findingValuesOfLaterRounds)
				let answers = SeamSignature.Places.RouteAnswers(
					route: route,
					siteOpensSendableFunction: reenteredHole.isSendable || levelOfCall == nil && walk.route.last?.opensSendableFunction == true,
					places: places.places,
					labels: &labelNumbers,
					cycleParameterLabelsAtPosition: places.cycleParametersAtPosition(along: walk.route, to: reentered.level)?.map(\.labels),
					fillEntriesOpenedByClosingCalls: fillEntriesOpened,
				)
				noteOutsideReenteredFills(answers, of: fillEntered, holding: { !labelsPassed.contains($0) }, openedFor: reenteredHole.property)
			case let .place(site, hole):
				noteLabelsOnlySomeWaysToFillsHold()
				let route = places.route(along: walk.route, to: hole)
				let cycleParametersAtPosition = places.cycleParametersAtPosition(along: walk.route, to: hole.level)
				let cycleParameterLabelsAtPosition = cycleParametersAtPosition?.map(\.labels)
				let positionsOfLaterRounds = Set((cycleParametersAtPosition ?? []).indices.filter { cycleParametersAtPosition?[$0].isOfLaterRound == true })
				let pathOnRoute = sitePath(along: walk.route, to: hole, in: world)
				let firstSite = ways.flatMap { siteByPlace[NumberPair($0.scope(ofVisit: walk.visit), hole.level.edge)] }
				let sitePath = firstSite.map { sites[$0].placed.path } ?? pathOnRoute
				if firstSite == nil, let ways {
					siteByPlace[NumberPair(ways.scope(ofVisit: walk.visit), hole.level.edge)] = sites.count
				}
				let owner = scopesOnRoute[scopesOnRoute.count - 1]
				let fillContextsOfOwner = fillContextsByScope[owner] ?? fillContexts(along: walk.route)
				fillContextsByScope[owner] = fillContextsOfOwner
				var labelsTold = labelsToldAnew?.labels(onVisit: walk.visit)
				var labelsLeftOut: Set<String>? = []
				if tellsOnlyWhatIsNew, let ways, let route {
					var parameters = [String: SeamSiteWays.ContentsTold.CycleParameter]()
					for (position, parametersAtPosition) in (cycleParametersAtPosition ?? []).enumerated() {
						for label in parametersAtPosition.labels {
							parameters[label] = SeamSiteWays.ContentsTold.CycleParameter(level: route.levels[position], isOfLaterRound: parametersAtPosition.isOfLaterRound)
						}
					}
					treesOnWays.enter(scopesOnRoute, ofLevels: route.levels)
					if let firstSite {
						// Of a way through the same fills, the forms told already what is new, but for the type that a loop through a fill comes
						// back to.
						if labelsTold == nil || ways.hasLoopThroughFill(onVisit: walk.visit),
						   let hidden = hidden.hidden(insideFills: fillContextsOfOwner, comparedWithInside: sites[firstSite].fillContexts, on: &givenWalk),
						   let labelsUnlikeBefore = contentsToldBySite[firstSite]?.labelsUnlikeBefore(on: walk.visit, of: ways, among: labelsTold, hidden: hidden, parameters: parameters)
						{
							let labels = labelsUnlikeBefore.union(labelsToldBesides?[sites.count] ?? [])
							labelsLeftOut = labelsTold?.subtracting(labels)
							labelsTold = labels
						}
					} else {
						contentsToldBySite[sites.count] = SeamSiteWays.ContentsTold(firstVisit: walk.visit, parameters: parameters)
					}
				}
				let namesPlace = if let firstSite, let ways, namingPathByFirstPath[sitePath] == nil {
					ways.goesRoundNoLoop(onVisit: walk.visit) && !ways.goesRoundNoLoop(onVisit: visitBySite[firstSite])
				} else {
					false
				}
				// The walk reaches the sites in one order both times.
				let siteReadBefore = (firstReading.indices.contains(sites.count) ? firstReading[sites.count].take() : nil).flatMap { siteRead in
					siteRead.labelsTold == labelsTold ? siteRead : nil
				}
				let siteRead = siteReadBefore ?? route.map { (route: SeamSignature.Places.Route) in
					var buildableTrees = [(declaration: Int32, scope: Int32)]()
					func readAnswers(withLabelsReboundByLoops labels: Set<String>) -> SeamSignature.Places.RouteAnswers {
						SeamSignature.Places.RouteAnswers(route: route, siteOpensSendableFunction: hole.opensSendableFunction, places: places.places, labels: &labelNumbers, cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition, positionsOfLaterRounds: positionsOfLaterRounds, fillEntriesOpenedByClosingCalls: fillEntriesOpened, labelsReboundByLoops: labels, labelsTold: labelsTold)
					}
					var answers = readAnswers(withLabelsReboundByLoops: [])
					let labelsRebound = labelsReboundByLoops(of: answers, reentryMemo: &reentryMemo)
					if !labelsRebound.isEmpty {
						answers = readAnswers(withLabelsReboundByLoops: labelsRebound)
					}
					lazy var positionByLevel: [Int: Int] = route.lastPositionByLevel
					let answersTold = answers.uncarried.filter { labelsTold?.contains(places.places.label(of: $0)) != false }
					var uncarriedDeclarations = [SeamSignature.Hole.UncarriedDeclaration]()
					uncarriedDeclarations.reserveCapacity(answersTold.count)
					for answer in answersTold {
						let key = switch answer {
						case .uncarried:
							UncarriedAnswer(answer: answer, levelOfOwner: nil, levelOfFillOpened: nil)
						case .boundOutsideSendableFunction:
							UncarriedAnswer(answer: answer, levelOfOwner: route.levels.last, levelOfFillOpened: answers.levelOfLastFillOpened)
						}
						let uncarried: SeamSignature.Hole.UncarriedDeclaration
						let level: Int
						if let known = uncarriedByAnswer[key] {
							(uncarried, level) = known
						} else {
							(uncarried, level) = query.uncarriedDeclarationAndLevel(of: answer, among: answers)
							uncarriedByAnswer.setValue((uncarried, level), for: key)
						}
						// The route holds one level per scope on it, root first, as `scopesOnRoute` holds the scopes: the nearest
						// scope of the answer's level declares it.
						if uncarried.isBuildableAboveSeam, let position = positionByLevel[level], scopesOnRoute.indices.contains(position) {
							buildableTrees.append((Int32(uncarriedDeclarations.count), Int32(scopesOnRoute[position])))
						}
						uncarriedDeclarations.append(uncarried)
					}
					let typesToOwner = typesToOwnerByScope[owner] ?? query.typesToOwner(along: route)
					typesToOwnerByScope[owner] = typesToOwner
					let bound = SeamSignature.Places.BoundOnRoute(answers, sharing: boundOnRouteByScope[owner])
					boundOnRouteByScope[owner] = bound
					return SiteRead(labelsTold: labelsTold, bound: bound, contents: HoleContents(
						// Only the way that names the place is asked for these, and a list for each way grew with the ways times their
						// length.
						declaredPathToOwner: firstSite == nil || namesPlace ? query.declaredPathToOwner(along: route) : [],
						typesToOwner: typesToOwner,
						stack: firstSite == nil || namesPlace ? query.stack(along: route) : [],
						fields: labelsTold.map { labels in answers.fields.filter { labels.contains($0.property.label) } } ?? answers.fields,
						uncarriedDeclarations: uncarriedDeclarations,
						declarationsHiddenByFields: answers.hiddenByFields,
						calledCopyDeclarations: [],
						cycleReentryDeclarations: [],
					), buildableTrees: buildableTrees)
				}
				if case .keepsFirstReading = givenWalk.sitesRead {
					sitesReadNow.append(siteRead)
				}
				var contents = siteRead?.contents
				if let siteRead {
					var labelsLostByLevelsMadeAnew = Set<String>()
					contents?.cycleReentryDeclarations = places.cycleReentries(along: walk.route, to: hole, answers: siteRead.bound, labels: &labelNumbers, labelsLostByLevelsMadeAnew: &labelsLostByLevelsMadeAnew, memo: &reentryMemo)
					contents?.labelsLostByLevelsMadeAnew = labelsLostByLevelsMadeAnew
					if !siteRead.buildableTrees.isEmpty {
						buildableTreesBySite[sites.count] = siteRead.buildableTrees
						if tellsOnlyWhatIsNew {
							for (declaration, _) in siteRead.buildableTrees {
								treesOnWays.tell(of: siteRead.contents.uncarriedDeclarations[Int(declaration)].property, atPlace: firstSite ?? sites.count)
							}
						}
					}
				}
				for (route, loop) in route.map({ route in places.loopsMakingLevelsAnew(on: walk.route, to: hole, memo: &reentryMemo).map { (route, $0) } }) ?? [] {
					// A frame of the route is a level of it: a fill's two are its call's and its entry's.
					guard scopesOnRoute.indices.contains(loop.frame) else { continue }
					let scopeOfLoop = scopesOnRoute[loop.frame]
					// Taken out and put back, so that its table is changed in place.
					var aboveLoop: AboveLoop
					if let known = aboveLoops.removeValue(forKey: scopeOfLoop) {
						aboveLoop = known
					} else {
						let routeToLoop = SeamSignature.Places.Route(levels: Array(route.levels.prefix(loop.frame)))
						let answers = SeamSignature.Places.RouteAnswers(route: routeToLoop, siteOpensSendableFunction: true, places: places.places, labels: &labelNumbers, cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition.map { Array($0.prefix(loop.frame)) })
						aboveLoop = AboveLoop(route: routeToLoop, uncarried: answers.uncarried, labelsBoundOutside: answers.labelsBoundOutsideSendableFunction)
					}
					let place = reentryMemo.firstPlace(withSameWaysAs: loop.holeType)
					let answersLost: [SeamSignature.Places.Answer]
					if let known = aboveLoop.answersLost[place] {
						answersLost = known
					} else {
						let labelsBoundOutside = aboveLoop.labelsBoundOutside
						let labelsLost = reentryMemo.labelsLostByLevelsMadeAnew(among: labelsBoundOutside, before: loop.type, leadingTo: place)
						answersLost = labelsLost.isDisjoint(with: labelsBoundOutside) ? [] : GenerationWork.taking(aboveLoop.uncarried, by: .findingValuesOfLaterRounds).filter { answer in
							let label = places.places.label(of: answer)
							return labelsBoundOutside.contains(label) && labelsLost.contains(label)
						}
						aboveLoop.answersLost[place] = answersLost
					}
					aboveLoops[scopeOfLoop] = aboveLoop
					guard !answersLost.isEmpty else { continue }
					let labelsBoundInLoop = Set(GenerationWork.taking(route.levels.dropFirst(loop.frame), by: .findingValuesOfLaterRounds).flatMap { level in
						places.places.declarationsBeforeAnyNextProperty(ofLevel: level).lazy.map(\.field.property.label)
					})
					for answer in GenerationWork.taking(answersLost, by: .findingValuesOfLaterRounds) {
						let label = places.places.label(of: answer)
						guard !labelsBoundInLoop.contains(label) else { continue }
						let (uncarried, level) = query.uncarriedDeclarationAndLevel(of: answer) { _ in
							SeamSignature.Places.SendableFunctionOpened(property: loop.property, function: .other)
						}
						outsideLevelsMadeAnew[sites.count, default: [:]][label] = uncarried
						if uncarried.isBuildableAboveSeam, let position = aboveLoop.route.levels.lastIndex(of: level) {
							buildableTreesOutsideLevelsMadeAnew.append((sites.count, label, ChildOfScope(scope: scopesOnRoute[position], property: uncarried.property)))
						}
					}
				}
				placeTrees.scopes[owner].children.append((edge: hole.level.edge, scope: placeTrees.scopes.count))
				if let property = sitePath.last {
					nodeByChild.setValue(placeTrees.scopes.count, for: ChildOfScope(scope: owner, property: property))
				}
				placeTrees.scopes.append(SeamPlaceTrees.Scope(own: [SeamSignature.Hole.Site(seamType: seamType, path: sitePath)]))
				if namesPlace {
					namingPathByFirstPath[sitePath] = pathOnRoute
				}
				visitBySite.append(walk.visit)
				let placed = PlacedSite(site: site, path: sitePath, route: route, opensSendableFunction: hole.opensSendableFunction, cycleParameterLabelsAtPosition: cycleParameterLabelsAtPosition, contents: nil, ownerVisit: owner, firstSite: firstSite, namesPlace: namesPlace, labelsToldAnew: labelsTold, labelsLeftOut: labelsLeftOut)
				sites.append((placed, contents, fillContextsOfOwner))
			case .enter:
				if let step = walk.route.last {
					let levels = places.levels(of: [step])
					levelsOnRoute += levels ?? []
					levelCountsOnRoute.append(levels?.count)
					stepCountWithoutLevel += levels == nil ? 1 : 0
					addChild(placeTrees.scopes.count, builtBy: step)
					levelCountOnRoute += step.levelCount
					if walk.isAtFillOpenedByClosingCall() {
						fillEntriesOpened[levelCountOnRoute - 1] = labelsHandedInCycle[world.cycle(of: world.declaration(of: step.callee)), default: []]
					}
				}
				if ways != nil {
					nodeByVisit[walk.visit] = placeTrees.scopes.count
				}
				scopesOnRoute.append(placeTrees.scopes.count)
				placeTrees.scopes.append(SeamPlaceTrees.Scope())
			case let .visitedBefore(step, firstVisit):
				if let node = nodeByVisit[firstVisit] {
					addChild(node, builtBy: step)
				}
			case .leave:
				if let levelCount = levelCountsOnRoute.popLast() {
					levelsOnRoute.removeLast(levelCount ?? 0)
					stepCountWithoutLevel -= levelCount == nil ? 1 : 0
				}
				scopesOnRoute.removeLast()
				if let step = walk.route.last {
					if step.kind == .filled {
						fillEntriesOpened[levelCountOnRoute - 1] = nil
					}
					levelCountOnRoute -= step.levelCount
				}
			}
		}
		if !namingPathByFirstPath.isEmpty {
			for node in placeTrees.scopes.indices {
				placeTrees.scopes[node].own = placeTrees.scopes[node].own.map { site in
					SeamSignature.Hole.Site(seamType: site.seamType, path: site.seamType == seamType ? namingPathByFirstPath[site.path] ?? site.path : site.path)
				}
			}
		}
		givenWalk.fillKeySets = hidden.fillKeySets
		givenWalk.isClosedOnInSendableFunctionByKey = walk.isClosedOnInSendableFunctionByKey
		// The node of the child that each of the buildable trees builds, looked up once, since it takes hashing a property.
		let nodesOfBuildableTreesBySite = buildableTreesBySite.reduce(into: [Int: [Int32?]]()) { nodesBySite, treesOfSite in
			let (site, trees) = treesOfSite
			// Read once for the site: each read of its contents copies them.
			nodesBySite[site] = (sites[site].contents?.uncarriedDeclarations).map { uncarriedDeclarations in
				trees.map { declaration, scope in
					nodeByChild[ChildOfScope(scope: Int(scope), property: uncarriedDeclarations[Int(declaration)].property)].map(Int32.init)
				}
			}
		}
		lazy var placesByNode = {
			// Which scopes are asked for says only which lists are made, so their order tells of nothing.
			var scopesAskedFor = Set((buildableTreesOutsideReenteredFills.map(\.child) + buildableTreesOutsideLevelsMadeAnew.map(\.child)).compactMap { nodeByChild[$0] })
			for node in nodesOfBuildableTreesBySite.values.joined() {
				if let node {
					scopesAskedFor.insert(Int(node))
				}
			}
			return placeTrees.placesByScope(of: Array(scopesAskedFor))
		}()
		func listOfPlaces(inTreeOf child: ChildOfScope) -> Int {
			nodeByChild[child].map { placesByNode.listByScope[$0] } ?? SeamPlaceTrees.PlacesByScope.emptyList
		}
		func placesInTree(of child: ChildOfScope) -> [SeamSignature.Hole.Site] {
			placesByNode.lists[listOfPlaces(inTreeOf: child)]
		}
		// `DependencyTreeGenerator.UnreadableInsideFills`: of each fill around a place, outermost first, the declarations the
		// copies inside it leave uncarried of a label nothing on the way reads, nor `placeFields`, by label in order.
		func copiesInsideFills(_ contexts: [FillContext], placeFields: [SeamSignature.Hole.Field]) -> [SeamSignature.Hole.UncarriedDeclaration] {
			var copies = [SeamSignature.Hole.UncarriedDeclaration]()
			let labelsOfPlaceFields = Set(placeFields.map(\.property.label))
			for context in contexts {
				guard let hidden = hiddenCopiesByFill[context.fill] else { continue }
				// Asked of each set in turn: a union made for each fill around each place took longer than all else here.
				let labelsTold = context.hole.map { reentryMemo.labelsTold(onWaysTo: $0).onEveryWay } ?? []
				for (label, declarations) in hidden.sorted(by: { $0.key < $1.key }) where !context.declaredLabels.contains(label) && !labelsTold.contains(label) && !labelsOfPlaceFields.contains(label) {
					copies += declarations
				}
			}
			return copies
		}
		var copiesInsideFillsByScope = [Int: [SeamSignature.Hole.UncarriedDeclaration]]()
		func copiesInsideFills(around index: Int) -> [SeamSignature.Hole.UncarriedDeclaration] {
			let owner = sites[index].placed.ownerVisit
			let copies = copiesInsideFillsByScope[owner] ?? copiesInsideFills(sites[index].fillContexts, placeFields: [])
			copiesInsideFillsByScope[owner] = copies
			return copies
		}
		// The copies are known only once every call was met. Where a way that leaves labels out lacks others than the first, each such
		// way has to tell of them.
		let lacksOtherCopies = !hiddenCopiesByFill.isEmpty && sites.indices.contains { index in
			guard sites[index].placed.labelsLeftOut?.isEmpty != true, let firstSite = sites[index].placed.firstSite else { return false }
			return copiesInsideFills(around: index) != copiesInsideFills(around: firstSite)
		}
		guard !lacksOtherCopies else {
			return ownSites(of: places, view: view, walk: &givenWalk, hidden: &hidden, seamType: seamType, seamModule: seamModule, labelsLeftOut: .none)
		}
		// Which places stand beneath a scope is known only now too: the walk ends its tree elsewhere on each way.
		if labelsToldBesides?.isEmpty == true, sites.contains(where: { $0.placed.labelsLeftOut?.isEmpty != true }) {
			let labelsBySite = treesOnWays.labelsOfOtherTrees(
				on: sites.indices.lazy.map { index in
					let placed = sites[index].placed
					return SeamTreesOnWays.Way(scope: placed.ownerVisit, place: placed.firstSite ?? index, labelsTold: placed.labelsToldAnew, labelsLeftOut: placed.labelsLeftOut)
				},
				in: placeTrees,
				declarations: { places.places.declarationsBeforeAnyNextProperty(ofLevel: $0) },
			) { nodeByChild[ChildOfScope(scope: $0, property: $1)] }
			guard labelsBySite.isEmpty else {
				return ownSites(of: places, view: view, walk: &givenWalk, hidden: &hidden, seamType: seamType, seamModule: seamModule, labelsLeftOut: .toldBefore(except: labelsBySite))
			}
		}
		// What the calls that present each own place back add (`SiteAdditions`): the first declaration of each property, in the
		// order the tree's walk of calls reaches them.
		struct PresentedDeclarations {
			var declarations = [SeamSignature.Hole.UncarriedDeclaration]()
			var properties = PropertiesByLabel()
			/// The levels and the place's copies whose declarations are among `properties`: the paths to many calls lead through one.
			var levels = TableByKey<LevelOnPath, Void>()
			var copies = Set<ObjectIdentifier>()
		}
		var presentedBySitePath = [[Property]: PresentedDeclarations]()
		for call in presentingCalls.sorted(by: { $0.order.lexicographicallyPrecedes($1.order) }) {
			var added = presentedBySitePath.removeValue(forKey: call.hole.site.path) ?? PresentedDeclarations()
			let reason = SeamSignature.Hole.UncarriedDeclaration.Reason.boundByPassingUpSeam(seam: seamType, module: seamModule, place: SeamSignature.Hole.UncarriedDeclaration.PresentedPlace(call.hole))
			for level in call.levelsOnPath where added.levels.insert(level) {
				for declaration in boundDeclarationsInDeclarationOrder(of: level) where added.properties.insert(declaration.field.property) {
					added.declarations.append(SeamSignature.Hole.UncarriedDeclaration(
						property: declaration.field.property,
						declaringType: declaration.field.declaringType,
						declarationLocation: declaration.field.declarationLocation,
						parameterTakingType: declaration.field.parameterTakingType,
						builtAfter: nil,
						reason: reason,
					))
				}
			}
			let declarationsOfCopy = added.copies.insert(call.hole.identity).inserted ? call.hole.uncarriedDeclarations : []
			for declarations in [declarationsOfCopy, copiesInsideFills(call.fillContexts, placeFields: call.hole.fields)] {
				for declaration in declarations where added.properties.insert(declaration.property) {
					added.declarations.append(declaration)
				}
			}
			presentedBySitePath[call.hole.site.path] = added
		}
		GenerationWork.record(presentedBySitePath.values.reduce(0) { $0 + $1.properties.lookCount }, by: .comparingDeclarationsOfPresentingCalls)
		for (fill, label, child) in buildableTreesOutsideReenteredFills {
			outsideReenteredFills[fill]?[label]?.placesInTree = placesInTree(of: child)
		}
		for (site, label, child) in buildableTreesOutsideLevelsMadeAnew {
			outsideLevelsMadeAnew[site]?[label]?.placesInTree = placesInTree(of: child)
		}
		var declarationsInTrees = TableByKey<DeclarationInTree, SeamSignature.Hole.UncarriedDeclaration>()
		/// `declaration` with the places of `list`, those in the tree that it builds, made once for all ways that tell of it with
		/// the same places.
		func declaration(_ declaration: SeamSignature.Hole.UncarriedDeclaration, holdingPlacesOf list: Int) -> SeamSignature.Hole.UncarriedDeclaration {
			let key = DeclarationInTree(declaration: declaration.identity, list: list)
			if let known = declarationsInTrees[key] {
				return known
			}
			var declarationInTree = declaration
			declarationInTree.placesInTree = placesByNode.lists[list]
			declarationsInTrees.setValue(declarationInTree, for: key)
			return declarationInTree
		}
		/// The declarations of `lists` of properties that none of `existing` has. One list may tell of a property more than once.
		func declarations(_ lists: [[SeamSignature.Hole.UncarriedDeclaration]], besides existing: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
			guard lists.contains(where: { !$0.isEmpty }) else { return [] }
			var properties = PropertiesByLabel(existing.lazy.map(\.property))
			return lists.flatMap { list in
				let declarationsNotTold = list.filter { !properties.contains($0.property) }
				for declaration in declarationsNotTold {
					properties.insert(declaration.property)
				}
				return declarationsNotTold
			}
		}
		let keepsFirstReading = if case .keepsFirstReading = givenWalk.sitesRead {
			true
		} else {
			false
		}
		let placedSites = sites.indices.map { index in
			let placed = sites[index].placed
			let copiesInsideFillsOfOwner = copiesInsideFills(around: index)
			let path = namingPathByFirstPath[placed.path] ?? placed.path
			// Taken out of `sites`, the lists of declarations have one holder, so the writes below copy none of them.
			guard var contents = sites[index].contents.take() else { return placed }
			for ((position, _), node) in zip(buildableTreesBySite[index] ?? [], nodesOfBuildableTreesBySite[index] ?? []) {
				let list = node.map { placesByNode.listByScope[Int($0)] } ?? SeamPlaceTrees.PlacesByScope.emptyList
				contents.uncarriedDeclarations[Int(position)] = declaration(contents.uncarriedDeclarations[Int(position)], holdingPlacesOf: list)
			}
			// The second reading takes the list as it stands here.
			if keepsFirstReading {
				sitesReadNow[index]?.contents.uncarriedDeclarations = contents.uncarriedDeclarations
				sitesReadNow[index]?.buildableTrees = []
			}
			let calledCopies = declarations([presentedBySitePath[path]?.declarations ?? [], copiesInsideFillsOfOwner], besides: contents.uncarriedDeclarations)
			return PlacedSite(
				site: placed.site,
				path: path,
				route: placed.route,
				opensSendableFunction: placed.opensSendableFunction,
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
					labelsLostByLevelsMadeAnew: contents.labelsLostByLevelsMadeAnew,
				),
				ownerVisit: placed.ownerVisit,
				fillsAround: sites[index].fillContexts,
				firstSite: placed.firstSite,
				namesPlace: placed.namesPlace,
				labelsToldAnew: placed.labelsToldAnew,
				labelsLeftOut: placed.labelsLeftOut,
			)
		}
		GenerationWork.record(uncarriedByAnswer.keys.count + declarationsInTrees.keys.count, by: .makingDeclarationsPlacesLack)
		givenWalk.sitesRead = keepsFirstReading ? .read(sitesReadNow) : .readOnce
		guard !outsideReenteredFills.isEmpty || !outsideLevelsMadeAnew.isEmpty || !labelsSomeWayLacksByFill.isEmpty || sites.contains(where: { $0.contents?.labelsLostByLevelsMadeAnew.isEmpty == false }) else { return placedSites }
		let waysByFirstSite = Dictionary(grouping: placedSites.indices) { placedSites[$0].firstSite ?? $0 }
		var labelsRefusedByFirstSite = [Int: Set<String>]()
		/// The labels that some way to the place refuses already: a read of one needs no second error.
		func labelsRefused(onWaysTo firstSite: Int) -> Set<String> {
			if let known = labelsRefusedByFirstSite[firstSite] {
				return known
			} else {
				let labels = Set((waysByFirstSite[firstSite] ?? []).flatMap { way in
					GenerationWork.taking(placedSites[way].contents?.uncarriedDeclarations ?? [], by: .findingValuesOfLaterRounds).lazy.map(\.property.label)
				})
				labelsRefusedByFirstSite[firstSite] = labels
				return labels
			}
		}
		// A round that enters a fill again in a `@Sendable` function is another way to the places beneath the fill.
		var declarationsOutsideByOwnerVisit = [Int: [String: SeamSignature.Hole.UncarriedDeclaration]]()
		let sitesInLaterRounds = placedSites.enumerated().compactMap { index, placed in
			let firstSite = placed.firstSite ?? index
			let declarationsOutside = declarationsOutsideByOwnerVisit[placed.ownerVisit] ?? placed.declarationsOutside(outsideReenteredFills: outsideReenteredFills)
			declarationsOutsideByOwnerVisit[placed.ownerVisit] = declarationsOutside
			return placed.inLaterRound(declarationsOutside: declarationsOutside, declarationsOutsideLevelsMadeAnew: outsideLevelsMadeAnew[index] ?? [:], labelsRefused: { labelsRefused(onWaysTo: firstSite) }, firstSite: firstSite)
		}
		let sitesWithoutValues: [PlacedSite] = labelsSomeWayLacksByFill.isEmpty ? [] : placedSites.enumerated().compactMap { index, placed in
			let firstSite = placed.firstSite ?? index
			return placed.onWaysWithoutValues(labelsSomeWayLacksByFill: labelsSomeWayLacksByFill, labelsBoundOutside: Set((declarationsOutsideByOwnerVisit[placed.ownerVisit] ?? [:]).keys), labelsRefused: { labelsRefused(onWaysTo: firstSite) }, firstSite: firstSite)
		}
		// What a level made anew loses needs no word where some way to the place leaves the value out: that error names where it’s
		// bound.
		var labelsOutsideByFirstSite = [Int: Set<String>]()
		for placed in sitesInLaterRounds {
			if let firstSite = placed.firstSite, let labels = placed.labelsToldAnew {
				labelsOutsideByFirstSite[firstSite, default: []].formUnion(labels)
			}
		}
		return placedSites.enumerated().map { index, placed in
			guard let labelsLost = placed.contents?.labelsLostByLevelsMadeAnew, !labelsLost.isEmpty else { return placed }
			let firstSite = placed.firstSite ?? index
			let labelsNotOutside = labelsLost.subtracting(labelsOutsideByFirstSite[firstSite] ?? [])
			let labelsLeft = labelsNotOutside.isEmpty ? [] : labelsNotOutside.subtracting(labelsRefused(onWaysTo: firstSite))
			var placed = placed
			placed.contents?.cycleReentryDeclarations.removeAll { labelsLost.contains($0.property.label) && !labelsLeft.contains($0.property.label) }
			return placed
		} + sitesInLaterRounds + sitesWithoutValues
	}

	// MARK: Private

	private struct Frame {
		let key: SeamRouteKey
		/// The key's children in build order (`children(of:)`).
		let children: [SeamRouteChild]
		var next: Int
		/// The visit of the scope, where the walk goes down only the routes of `ways`.
		var visit = 0
	}

	/// The cycle identities on the route above a scope, which decide whether a call on it closes a cycle or builds in
	/// line: the route's own, the fills' alone (the route beneath a fill starts again from them), and the fills that a
	/// call above takes beneath one of its fills, which a call beneath that takes one of enters again, never builds.
	private struct RouteAbove {
		var some = Set<CycleID>()
		var someFills = Set<CycleID>()
		/// By what tells the fill from another, the fill the call above built (`TypeFactsGraph.fills`) and the variant it built.
		var fillsTakenAbove = [TypeFactsTakenFill: (fill: Int32, variant: VariantID)]()

		init(_ key: SeamRouteKey) {
			some = Set(key.cyclesAbove)
			someFills = Set(key.fillCyclesAbove)
			for taken in key.fillsTakenAbove {
				fillsTakenAbove[taken.identity] = (taken.fill, taken.variant)
			}
		}
	}

	/// Of each variant, by bit, the cycle identities that recur in the world (held by two nodes, or by a node on a cycle)
	/// and the fills its fill edges pass, of every declaration its subtree reaches: what a key keeps of the route
	/// above (`key(of:fillEdge:above:)`). One fold per world over the edges some route builds in line and the fill edges.
	fileprivate struct ReachSets {
		/// Each recurring cycle identity's bit.
		let bitByCycle: [CycleID: Int]
		/// Each passed fill's bit, after the cycles'.
		let bitByFill: [TypeFactsTakenFill: Int]
		let wordCount: Int
		/// `wordCount` words per variant of `variants`.
		let words: [UInt64]
		/// As `words`, of what each variant's subtree reaches along calls that pass no fill.
		let wordsOutsideFills: [UInt64]
		let variants: TypeFactsTreeIDs
		/// By the cycle identity of what a fill builds, the first fill some route builds in line: a call beneath it that fills
		/// another place with the same type leads back into it. It may stand for the fill on the route, since every fill of one
		/// identity builds the same type with the same places beneath it. It has at most one entry for each fill of the tree.
		let firstFillBuiltInLineByCycle: [CycleID: Int32]

		func contains(_ bit: Int, beneath variant: VariantID) -> Bool {
			Self.contains(bit, at: variants.position(of: Int(variant)) * wordCount, of: words)
		}

		func containsOutsideFills(_ bit: Int, beneath variant: VariantID) -> Bool {
			Self.contains(bit, at: variants.position(of: Int(variant)) * wordCount, of: wordsOutsideFills)
		}

		fileprivate static func contains(_ bit: Int, at firstWord: Int, of words: [UInt64]) -> Bool {
			words[firstWord + bit / 64] & (1 << UInt64(bit % 64)) != 0
		}
	}

	/// The loops and fills that come again beneath any of the calls one variant makes (`ReachSets`).
	struct ReachedBeneathCalls {
		fileprivate init(callees: [VariantID], in reach: ReachSets) {
			words = callees.reduce(into: [UInt64](repeating: 0, count: reach.wordCount)) { words, callee in
				let firstWord = reach.variants.position(of: Int(callee)) * reach.wordCount
				for word in words.indices {
					words[word] |= reach.words[firstWord + word]
				}
			}
			GenerationWork.record(callees.count * reach.wordCount, by: .joiningWhatSeamSitesReach)
		}

		fileprivate func contains(_ bit: Int) -> Bool {
			ReachSets.contains(bit, at: 0, of: words)
		}

		private let words: [UInt64]
	}

	let world: TypeFactsGraph
	/// The tree the walk goes through, one of `world`'s.
	let tree: TypeFactsTree
	private let buildsInLine: TypeFactsTreeColumn<Bool>
	private let fillByEdge: [Int32: Int32]
	/// By fill of the tree (`TypeFactsGraph.fills`), the first fill of its call that builds the same declaration: of fills that share a
	/// case of a place nested by type, the first alone emits code.
	let firstFillBuildingTheSame: TypeFactsTreeColumn<Int32>
	/// The fills of one call that build the same, by the first of them.
	private let fillsBuildingTheSame: [Int32: [Int32]]
	/// Whether the walk enters each variant: its tree leads to a place or to a call that passes builders up.
	private let leadsOn: TypeFactsTreeColumn<Bool>
	/// Whether a call of the seam's tree passes a place up.
	let holdsCallPassingPlacesUp: Bool
	private let reach: ReachSets
	private var frames: [Frame]
	private var placeCount: Int32 = 0
	/// Beside each of `pendingEvents`, the place of a `.reenteringCall`'s.
	private var pendingReenteredPlaces = [ReenteredPlace?]()
	/// Whether the last event handed was `.leave`, whose step the next call pops.
	private var popsBeforeNext = false
	/// By call declaration, each of its fills' hole, in edge order, read once per call.
	private var fillHolesByCall = [DeclarationID: [SeamSignature.Hole]]()
	/// Events still to hand, last first.
	private var pendingEvents = [SeamSiteWalkEvent]()
	/// The children found so far of each route key (`children(of:)`): one entry per key the walk or a reader of its copy goes
	/// through, freed with the walk.
	private var childrenByKey = [SeamRouteKey: [SeamRouteChild]]()
	/// Whether the walk beneath each key is silent, where it goes down every route (`findRoutesFromRoot()`).
	private var isSilentByKey = [SeamRouteKey: Bool]()

	private mutating func leave() -> SeamSiteWalkEvent? {
		let frame = frames.removeLast()
		var events = [SeamSiteWalkEvent]()
		var reenteredPlaces = [(event: Int, place: ReenteredPlace)]()
		let declaration = world.declaration(of: frame.key.variant)
		if frame.key.fillEdge < 0, passesUpBuilders(declaration) {
			events.append(.call(declaration))
		}
		// A call inside a fill that passes a fill an enclosing call built enters that fill again by name, after the call's own
		// entry, in the order the call takes its builders; only a fill whose tree leads on counts
		// (`SeamBuilderFamilies.emittingFillsByKey(inTreeRootedAt:)`).
		for (reusedFill, place) in reenteredFills(of: frame.key) {
			events.append(.reenteringCall(call: declaration, reusedFill: reusedFill))
			reenteredPlaces.append((events.count - 1, place))
		}
		events.append(.leave)
		var places = [ReenteredPlace?](repeating: nil, count: events.count)
		for (event, place) in reenteredPlaces {
			places[event] = place
		}
		pendingEvents = events.reversed()
		pendingReenteredPlaces = places.reversed()
		let event = pendingEvents.popLast()
		reenteredPlace = pendingReenteredPlaces.popLast() ?? nil
		popsBeforeNext = event == .leave
		return event
	}

	/// The child of `key`'s variant's scope along the edge `edgeIndex`, whose target builds a scope, on a route whose
	/// above is `above`.
	private mutating func child(along edgeIndex: Int32, of key: SeamRouteKey, above: RouteAbove, isBuiltInLine: Bool) -> SeamRouteChild {
		let declaration = world.declaration(of: key.variant)
		let facts = tree.edgeFacts(from: declaration, in: world)
		let callees = world.calls(of: key.variant)
		let targets = world.edges(from: declaration)
		let edge = facts[facts.startIndex + Int(edgeIndex)]
		let callee = callees[callees.startIndex + Int(edgeIndex)]
		let node = world.graph.nodes[Int(targets[targets.startIndex + Int(edgeIndex)])]
		let level = SeamPlacesLevelID(variant: key.variant, edge: edgeIndex)
		let calleeDeclaration = world.declaration(of: callee)
		let fill = edge.isFill ? fill(atEdge: edgeIndex, of: declaration) ?? -1 : -1
		// On this route: a fill a call above took beneath one of its fills is entered again, never built; a fill of a place
		// nested by type whose case an earlier fill of the same call generates emits no code of its own, as the tree's does
		// (`ScopeGenerator.fillEmitsCode`); a call whose callee's cycle identity is on the route above closes the cycle.
		let isTakenAbove = edge.isFill && takenAbove(above, fillAtEdge: edgeIndex, of: declaration) != nil
		let emitsCode = !edge.isFill || isTakenAbove || fillEmitsCode(atEdge: edgeIndex, of: declaration, above: above)
		var childAbove = above
		if edge.isFill {
			childAbove.some = above.someFills
			childAbove.someFills.insert(world.cycle(of: calleeDeclaration))
			for index in 0..<facts.countBeside(callees) where facts.edge(at: index).isFill {
				guard let taken = self.fill(atEdge: Int32(index), of: declaration) else { continue }
				let identity = world.takenFill(world.fills[Int(taken)])
				guard above.fillsTakenAbove[identity] == nil else { continue }
				childAbove.fillsTakenAbove[identity] = (taken, callees[callees.startIndex + index])
			}
		} else {
			childAbove.some.insert(world.cycle(of: declaration))
		}
		// A call no route builds in line closes on every route (`SeamPlacesDrafts.routeFold(of:in:)`), where the key keeps none
		// of the identities above it, as nothing beneath reads them.
		let closesCycle = edge.isCallEdge && (childAbove.some.contains(world.cycle(of: calleeDeclaration)) || !isBuiltInLine && !isTakenAbove)
		let buildsBeneath = isBuiltInLine && !isTakenAbove && emitsCode && !closesCycle
		let step: SeamSiteWalkStep.OwnPart
		let childKey: SeamRouteKey?
		if edge.isFill {
			let fillIsSendable = fill >= 0 && world.fills[Int(fill)].buildsInSendableFunction
			let segment = Int32(filledHole(ofEdge: level)?.pathBeforePropertyInItsFill.count ?? 0)
			step = SeamSiteWalkStep.OwnPart(kind: .fill(fill: fill, emitsCode: emitsCode), level: level, callee: callee, declaringDeclaration: -1, property: node.propertyID?.raw ?? -1, sitePathSegmentLength: segment, opensSendableFunction: fillIsSendable)
			childKey = buildsBeneath ? self.key(of: callee, fillEdge: edgeIndex, onVariant: key.variant, above: childAbove) : nil
		} else {
			let opens = edge.opens.opensSendableFunction || tree.isMadeSendableByClosingCall(callee, in: world)
			step = SeamSiteWalkStep.OwnPart(kind: .property, level: level, callee: callee, declaringDeclaration: declaration, property: node.propertyID?.raw ?? -1, sitePathSegmentLength: 1, opensSendableFunction: opens)
			childKey = buildsBeneath ? self.key(of: callee, fillEdge: -1, above: childAbove) : nil
		}
		return SeamRouteChild(edgeIndex: edgeIndex, step: step, isHole: false, isBuiltInLine: isBuiltInLine, closesCycle: closesCycle, childKey: childKey, leadsOn: leadsOn[Int(callee)])
	}

	/// The key of the scope of `variant`, or with `fillEdge` of the fill of the call `onVariant` along that edge, whose one
	/// child builds `variant`, on a route whose above is `above`: of it, what recurs beneath `variant`.
	private func key(of variant: VariantID, fillEdge: Int32, onVariant call: VariantID? = nil, above: RouteAbove) -> SeamRouteKey {
		func recursBeneath(_ cycle: CycleID) -> Bool {
			reach.bitByCycle[cycle].map { reach.contains($0, beneath: variant) } ?? false
		}
		func recursBeneathOutsideFills(_ cycle: CycleID) -> Bool {
			reach.bitByCycle[cycle].map { reach.containsOutsideFills($0, beneath: variant) } ?? false
		}
		let fillsTaken = above.fillsTakenAbove.compactMap { identity, taken -> SeamRouteKey.FillTaken? in
			guard let bit = reach.bitByFill[identity], reach.contains(bit, beneath: variant) else { return nil }
			return SeamRouteKey.FillTaken(identity: identity, fill: taken.fill, variant: taken.variant)
		}
		return SeamRouteKey(
			variant: call ?? variant,
			fillEdge: fillEdge,
			// A route beneath a fill starts again from the fills' own identities, so nothing beneath one reads the route's.
			cyclesAbove: above.some.filter(recursBeneathOutsideFills).sorted(),
			fillCyclesAbove: above.someFills.filter(recursBeneath).sorted(),
			fillsTakenAbove: fillsTaken.sorted { $0.identity < $1.identity },
		)
	}

	/// Whether the fill at `edgeIndex` of the call `declaration` emits its code on a route whose fills taken above are
	/// `above`'s: no earlier fill of the call that route builds holds a place nested by type of the same case
	/// (`ScopeGenerator.fillCaseKey(of:)`), as `Scope` names a call's fills.
	private mutating func fillEmitsCode(atEdge edgeIndex: Int32, of declaration: DeclarationID, above: RouteAbove) -> Bool {
		let holes = fillHoles(ofCall: declaration)
		// A call's fill edges follow its property edges, which hold each property once (`TypeFactsDeclaration.edges`).
		let propertyEdgeCount = world.edges(from: declaration).count - holes.count
		let fillOrdinal = Int(edgeIndex) - propertyEdgeCount
		guard holes.indices.contains(fillOrdinal) else { return true }
		let caseKey = ScopeGenerator.fillCaseKey(of: holes[fillOrdinal])
		for earlier in 0..<fillOrdinal where holes[earlier].enumPlace != nil {
			guard takenAbove(above, fillAtEdge: Int32(propertyEdgeCount + earlier), of: declaration) == nil, ScopeGenerator.fillCaseKey(of: holes[earlier]) == caseKey else { continue }
			return false
		}
		return true
	}

	/// The fill (`TypeFactsGraph.fills`) at `edgeIndex` of the call `declaration`.
	private func fill(atEdge edgeIndex: Int32, of declaration: DeclarationID) -> Int32? {
		fillByEdge[Int32(world.graph.edgeOffset(of: Int(declaration))) + edgeIndex]
	}

	/// The fill a call above took that is the same as the one at `edgeIndex` of the call `declaration`, which that call then
	/// passes by name.
	private func takenAbove(_ above: RouteAbove, fillAtEdge edgeIndex: Int32, of declaration: DeclarationID) -> (fill: Int32, variant: VariantID)? {
		fill(atEdge: edgeIndex, of: declaration).flatMap { above.fillsTakenAbove[world.takenFill(world.fills[Int($0)])] }
	}

	/// The same above the scope of `key`, whose fills are looked up in their order: a table of them, made for each scope the walk
	/// enters, took longer than all the scope's look-ups.
	private func takenAbove(_ key: SeamRouteKey, fillAtEdge edgeIndex: Int32, of declaration: DeclarationID) -> (fill: Int32, variant: VariantID)? {
		fill(atEdge: edgeIndex, of: declaration).flatMap { fill in
			key.fillTaken(world.takenFill(world.fills[Int(fill)])).map { ($0.fill, $0.variant) }
		}
	}

	/// The fill whose function the fill at `edgeIndex` of the call `variant` leads back into, where it builds a type that a
	/// fill above builds already for another place: `nil` where it builds the type itself.
	private func fillClosedOn(byEdge edgeIndex: Int32, of variant: VariantID, callee: VariantID, isCallEdge: Bool, above: SeamRouteKey) -> (fill: Int32, variant: VariantID)? {
		let cycle = world.cycle(of: world.declaration(of: callee))
		guard isCallEdge, above.isBuiltByFillAbove(cycle) || !buildsInLine[world.variants.callOffset(of: Int(variant)) + Int(edgeIndex)] else { return nil }
		return reach.firstFillBuiltInLineByCycle[cycle].map { ($0, callee) }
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

	/// Whether no type of the seam’s tree is built, and no place filled, in a `@Sendable` function.
	private var buildsEverythingInPlainFunctions: Bool {
		tree.declarations.allSatisfy { world.graph.nodes[Int($0)].property?.propertyType.isSendable != true }
			&& tree.fills.allSatisfy { place(ofFill: $0)?.isSendable != true }
	}

	/// Whether no cycle of a library type hands a place that the seam’s tree fills something anew. What it does is told by the fill,
	/// also where the way there binds the same.
	private var fillsNoPlaceThatCyclesBindFor: Bool {
		tree.fills.allSatisfy { fill in
			place(ofFill: fill).map { $0.cycleReentryDeclarations.isEmpty && $0.factsOfOtherWays.allSatisfy(\.cycleReentryDeclarations.isEmpty) } != false
		}
	}

	/// The hole the fill edge at `level` fills, read from the call's scope: only text reads it.
	func filledHole(ofEdge level: SeamPlacesLevelID) -> SeamSignature.Hole? {
		Self.filledHole(ofEdge: level, in: world)
	}

	static func filledHole(ofEdge level: SeamPlacesLevelID, in world: TypeFactsGraph) -> SeamSignature.Hole? {
		let declaration = world.declaration(of: level.variant)
		// The scope's fill edges follow its property edges, which hold each property once (`TypeFactsDeclaration.edges`).
		return world.graph.nodes[Int(declaration)].scope.hole(ofFillBeforeLast: world.edges(from: declaration).count - 1 - Int(level.edge))
	}

	private func edgesInBuildOrder(of variant: VariantID) -> [Int32] {
		let facts = tree.edgeFacts(from: world.declaration(of: variant), in: world)
		return facts.indices.sorted { facts[$0].buildPosition < facts[$1].buildPosition }.map { Int32($0 - facts.startIndex) }
	}

	/// `ReachSets` of `tree`: each variant's own bits, joined into every variant that reaches it along a call some route
	/// builds in line (`buildsInLine`), until nothing changes: the walk goes beneath no other call, and a call no route
	/// builds in line closes on every route, so no identity above it need be kept for it. Each variant changes at most once per bit, so the fold is linear in the edges for a bounded count
	/// of recurring identities and fills.
	private static func reachSets(of tree: TypeFactsTree, in world: TypeFactsGraph, buildsInLine: TypeFactsTreeColumn<Bool>, fillByEdge: [Int32: Int32]) -> ReachSets {
		var nodeCountByCycle = [CycleID: Int]()
		var cycleIsOnCycle = Set<CycleID>()
		for declaration in tree.declarations {
			let cycle = world.cycle(of: declaration)
			nodeCountByCycle[cycle, default: 0] += 1
			if world.isOnCycle(declaration) {
				cycleIsOnCycle.insert(cycle)
			}
		}
		var bitByCycle = [CycleID: Int]()
		for declaration in tree.declarations {
			let cycle = world.cycle(of: declaration)
			guard bitByCycle[cycle] == nil, (nodeCountByCycle[cycle] ?? 0) > 1 || cycleIsOnCycle.contains(cycle) else { continue }
			bitByCycle[cycle] = bitByCycle.count
		}
		var bitByFill = [TypeFactsTakenFill: Int]()
		var fillsByDeclaration = [DeclarationID: [TypeFactsTakenFill]]()
		for index in tree.fills {
			let fill = world.fills[Int(index)]
			let identity = world.takenFill(fill)
			fillsByDeclaration[DeclarationID(TypeFactsGraph.source(ofEdge: Int(fill.edge), in: world.graph)), default: []].append(identity)
			if bitByFill[identity] == nil {
				bitByFill[identity] = bitByCycle.count + bitByFill.count
			}
		}
		let wordCount = max(1, (bitByCycle.count + bitByFill.count + 63) / 64)
		var words = [UInt64](repeating: 0, count: tree.variants.count * wordCount)
		var callers = TypeFactsTreeColumn<[VariantID]>(repeating: [], for: tree.variants)
		var callersOutsideFills = TypeFactsTreeColumn<[VariantID]>(repeating: [], for: tree.variants)
		var firstFillBuiltInLineByCycle = [CycleID: Int32]()
		func set(_ bit: Int, of variant: Int) {
			words[tree.variants.position(of: variant) * wordCount + bit / 64] |= 1 << UInt64(bit % 64)
		}
		for variant in tree.variants {
			let declaration = world.declaration(of: variant)
			if let bit = bitByCycle[world.cycle(of: declaration)] {
				set(bit, of: Int(variant))
			}
			for fill in fillsByDeclaration[declaration] ?? [] {
				if let bit = bitByFill[fill] {
					set(bit, of: Int(variant))
				}
			}
			// Only the calls some route builds in line: the walk goes beneath no other.
			let callOffset = world.variants.callOffset(of: Int(variant))
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			let edges = world.edgeFacts(from: declaration)
			let callees = world.calls(of: variant)
			for index in 0..<edges.countBeside(callees) where callees[callees.startIndex + index] >= 0 && buildsInLine[callOffset + index] {
				let callee = callees[callees.startIndex + index]
				callers[Int(callee)].append(variant)
				if !edges.edge(at: index).isFill {
					callersOutsideFills[Int(callee)].append(variant)
				}
				if let fill = fillByEdge[Int32(edgeOffset + index)] {
					let cycle = world.cycle(of: world.declaration(of: callee))
					firstFillBuiltInLineByCycle[cycle] = min(fill, firstFillBuiltInLineByCycle[cycle] ?? fill)
				}
			}
		}
		return ReachSets(
			bitByCycle: bitByCycle,
			bitByFill: bitByFill,
			wordCount: wordCount,
			words: joiningIntoCallers(words, wordCount: wordCount, of: tree, callers: callers),
			wordsOutsideFills: joiningIntoCallers(words, wordCount: wordCount, of: tree, callers: callersOutsideFills),
			variants: tree.variants,
			firstFillBuiltInLineByCycle: firstFillBuiltInLineByCycle,
		)
	}

	/// `ownWords`, `wordCount` for each variant of `tree`, with those of every variant a variant reaches joined into its own,
	/// up `callers`. The variants of a loop reach one another, so they have the same words, which are joined once for the loop:
	/// joining them variant by variant went round the loop again for each word that another of its variants brought.
	private static func joiningIntoCallers(_ ownWords: [UInt64], wordCount: Int, of tree: TypeFactsTree, callers: TypeFactsTreeColumn<[VariantID]>) -> [UInt64] {
		let callersByPosition = tree.variants.map { variant in
			Set(callers[Int(variant)].map { tree.variants.position(of: Int($0)) })
		}
		let loopByPosition = ScopeGenerator.stronglyConnectedComponents(of: callersByPosition)
		var positionsByLoop = [[Int]](repeating: [], count: (loopByPosition.max() ?? -1) + 1)
		for (position, loop) in loopByPosition.enumerated() {
			positionsByLoop[loop].append(position)
		}
		var wordsByLoop = [UInt64](repeating: 0, count: positionsByLoop.count * wordCount)
		// A loop is numbered after every loop that calls it, so the last one has all its words before they go to its callers.
		for (loop, positions) in positionsByLoop.enumerated().reversed() {
			for position in positions {
				for word in 0..<wordCount {
					wordsByLoop[loop * wordCount + word] |= ownWords[position * wordCount + word]
				}
			}
			let loopsCalling = Set(positions.flatMap { callersByPosition[$0].map { loopByPosition[$0] } }).subtracting([loop])
			for loopCalling in loopsCalling {
				for word in 0..<wordCount {
					wordsByLoop[loopCalling * wordCount + word] |= wordsByLoop[loop * wordCount + word]
				}
			}
		}
		GenerationWork.record(tree.variants.reduce(0) { $0 + callers[Int($1)].count } * wordCount, by: .joiningWhatSeamSitesReach)
		return loopByPosition.flatMap { wordsByLoop[($0 * wordCount)..<(($0 + 1) * wordCount)] }
	}

	/// Whether each variant's tree holds a hole or a call that passes builders up: a fold up every call. With it, whether the
	/// seam's tree holds such a call.
	private static func variantsLeadingOn(in tree: TypeFactsTree, of world: TypeFactsGraph, buildsInLine: TypeFactsTreeColumn<Bool>) -> (leadsOn: TypeFactsTreeColumn<Bool>, holdsCallPassingPlacesUp: Bool) {
		var holdsCallPassingPlacesUp = false
		var leadsOn = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		var callers = TypeFactsTreeColumn<[VariantID]>(repeating: [], for: tree.variants)
		// A fill edge reaches a variant of the fill's declaration that no route may build, where the call passes a fill an
		// enclosing call built by name: the call re-enters the variant the enclosing call built, so it leads on where any
		// variant of the declaration does (`ScopeGenerator.holdsCallReenteringEnclosingFill`).
		var fillCallersByDeclaration = [DeclarationID: [VariantID]]()
		// A call that closes a cycle on every route reaches a variant of its own, which no route builds: it enters the scope
		// above that it closes on again, so it leads on where a variant of the cycle identity does.
		var closingCallersByCycle = [CycleID: [VariantID]]()
		for variant in tree.variants {
			let declaration = world.declaration(of: variant)
			let callOffset = world.variants.callOffset(of: Int(variant))
			if world.graph.nodes[Int(declaration)].scope.holeArguments.contains(where: {
				if case .passUp = $0 {
					true
				} else {
					false
				}
			}) {
				holdsCallPassingPlacesUp = true
				leadsOn[Int(variant)] = true
			}
			// Every edge links, also where no route builds it in line: a call that passes a fill an enclosing call built enters
			// that fill again, and leads on where it does. So does a call that closes a cycle: the builders that lead to it carry
			// the place it re-enters, as the tree's do through its cycle-closing scope (`SeamDeclarationGraph`'s plain edge into
			// the scope a cycle closes on). The variant such a call names may be one that no route builds, so its own places and
			// values count like a built variant's.
			let facts = world.edgeFacts(from: declaration)
			for (index, (target, callee)) in zip(world.edges(from: declaration), world.calls(of: variant)).enumerated() {
				if world.graph.nodes[Int(target)].key.leaf == .hole {
					leadsOn[Int(variant)] = true
				}
				callers[Int(callee)].append(variant)
				if facts[facts.startIndex + index].isFill {
					fillCallersByDeclaration[target, default: []].append(variant)
				} else if !buildsInLine[callOffset + index] {
					closingCallersByCycle[world.cycle(of: target), default: []].append(variant)
				}
			}
		}
		var pending = tree.variants.filter { leadsOn[Int($0)] }
		while let variant = pending.popLast() {
			// Each declaration's fill callers are marked once, by the first of its variants found to lead on.
			let declaration = world.declaration(of: variant)
			for caller in callers[Int(variant)] + (fillCallersByDeclaration.removeValue(forKey: declaration) ?? []) + (closingCallersByCycle.removeValue(forKey: world.cycle(of: declaration)) ?? []) where !leadsOn[Int(caller)] {
				leadsOn[Int(caller)] = true
				pending.append(caller)
			}
		}
		return (leadsOn, holdsCallPassingPlacesUp)
	}
}
