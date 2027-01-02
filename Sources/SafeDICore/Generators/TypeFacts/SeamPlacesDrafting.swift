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

// The drafts a seam's place graph (`SeamSignature.Places`) is assembled from, read off the seam's facts world alone: one
// level per (variant, edge) on a route to a hole or to a call that presents places, a site per hole edge, and a case per
// owner level and family. Nothing here reads the seam's generator tree.

/// A level: the body of one variant before one of its edges.
struct SeamPlacesLevelID: Hashable, Sendable {
	let variant: VariantID
	/// The edge's index in `edgeFacts(from: declaration(of: variant))`, or -1 for the root's.
	let edge: Int32
}

/// The fill an edge passes, where the edge is a fill's: the hole of the called signature it fills.
struct SeamPlacesFillDraft: Equatable, Sendable {
	/// The world's ID of the seam or public mock called.
	let calledType: Int32
	let isPublicMock: Bool
	/// The hole's position among the called signature's holes.
	let holeIndex: Int32
	/// Whether the fill builds its tree in a `@Sendable` function of its own (`TypeFactsFill.buildsInSendableFunction`).
	let buildsInSendableFunction: Bool
}

/// The body of one variant before one of its edges, with what a place beneath reads of it.
struct SeamPlacesLevelDraft: Equatable, Sendable {
	let id: SeamPlacesLevelID
	/// Every level whose edge calls this level's variant, in facts order: the levels a route can come down from. Empty
	/// for the seam's root.
	let parents: [SeamPlacesLevelID]
	/// How many of the variant's bindings (`TypeFactsGraph.worldBindings(of:)`) are bound before the edge. Later bindings
	/// hide farther declarations of their label but hold no value there.
	let bindingsBefore: Int32
	/// The edge's position in the order the body builds its children, and the loop of builders it is a member of (-1).
	let nextPosition: Int32
	let nextLoop: Int32
	/// The function the edge opens around its child.
	let opens: TypeFactsFunctionOpened
	/// For a fill's edge, what it fills.
	let fill: SeamPlacesFillDraft?
	/// For a call that closes a cycle, the level of the build it closes on.
	let closesOn: SeamPlacesLevelID?
}

extension TypeFactsFunctionOpened {
	/// Whether the function is `@Sendable`, which makes everything beneath it be built in the `@Sendable` family.
	var opensSendableFunction: Bool {
		switch self {
		case .none, .instantiatorBuilder:
			false
		case .sendableInstantiatorBuilder, .sendableLazyWrapper, .otherSendableFunction:
			true
		}
	}
}

/// A seam's drafts, read off the facts world of its own tree: every level on a route from the seam's root to a hole, or
/// to a call that presents places of the seam it calls, and a site per hole edge.
///
/// A route goes down an edge that builds its child in line, never a call that closes a cycle: what is beneath the closed-on
/// build is built in its own function. The levels of the routes to those calls are `closingLevels`, which the re-entries
/// read (`closesOn`).
struct SeamPlacesDrafts: Sendable {
	/// What a seam's drafts lead to: the edges whose routes they draft levels for.
	enum Targets: Sendable {
		/// The seam's own places: its holes, and the calls that pass places up.
		case places
		/// The calls of other modules' public mocks whose tier omits a parameter, which `PublicMockTierOmissionsFromPlaces`
		/// judges. Their drafts hold no site and no case.
		case publicMockCallsOmittingParameters
	}

	/// - Parameters:
	///   - tree: The tree of `world` the drafts are of.
	///   - targets: What the drafts lead to; a target is drafted as a place is, its level being the one before its edge.
	init(world: TypeFactsGraph, tree: TypeFactsTree, targets: Targets = .places) {
		var fillByEdge = [Int: TypeFactsFill]()
		for index in tree.fills {
			let fill = world.fills[Int(index)]
			guard fillByEdge[Int(fill.edge)] == nil else { continue }
			fillByEdge[Int(fill.edge)] = fill
		}
		/// Whether the edge's child is a target: for places, a hole or a call that passes places up.
		func isPlaceEdge(target: DeclarationID) -> Bool {
			let node = world.graph.nodes[Int(target)]
			switch (targets, node.key.leaf) {
			case (.places, .hole):
				return true
			case (.places, .alias), (.publicMockCallsOmittingParameters, .hole), (.publicMockCallsOmittingParameters, .alias):
				return false
			case (.places, .none):
				return node.scope.holeArguments.contains { argument in
					switch argument {
					case .passUp:
						true
					case .fill:
						false
					}
				}
			case (.publicMockCallsOmittingParameters, .none):
				return node.scope.publicMockCall.map { !$0.omittedParameters.isEmpty } ?? false
			}
		}
		let rootVariant = tree.rootVariant
		let (buildsInLine, closesCycle, arrivals, identities) = Self.routeFold(of: tree, in: world)
		// Which variants hold a place beneath them on a route, and which a call that closes a cycle: a fold up the calls
		// that build in line, from the variants whose own edges hold one.
		var holdsPlace = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		var holdsClosingCall = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		var callers = TypeFactsTreeColumn<[VariantID]>(repeating: [], for: tree.variants)
		for variant in tree.variants {
			let declaration = world.declaration(of: variant)
			let targets = world.edges(from: declaration)
			let callOffset = world.variants.callOffset(of: Int(variant))
			for (index, (target, callee)) in zip(targets, world.calls(of: variant)).enumerated() {
				if closesCycle[callOffset + index] {
					holdsClosingCall[Int(variant)] = true
				}
				if buildsInLine[callOffset + index] {
					if isPlaceEdge(target: target) {
						holdsPlace[Int(variant)] = true
					}
					callers[Int(callee)].append(variant)
				}
			}
		}
		for column in [0, 1] {
			var pending = tree.variants.filter { column == 0 ? holdsPlace[Int($0)] : holdsClosingCall[Int($0)] }
			while let variant = pending.popLast() {
				for caller in callers[Int(variant)] where !(column == 0 ? holdsPlace[Int(caller)] : holdsClosingCall[Int(caller)]) {
					if column == 0 {
						holdsPlace[Int(caller)] = true
					} else {
						holdsClosingCall[Int(caller)] = true
					}
					pending.append(caller)
				}
			}
		}
		// The levels, in the order a walk from the seam's root in build order first reaches them.
		var levels = [SeamPlacesLevelDraft]()
		var closingLevels = [SeamPlacesLevelDraft]()
		var parentsByVariant = TypeFactsTreeColumn<[SeamPlacesLevelID]>(repeating: [], for: tree.variants)
		var visited = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		var pending = [rootVariant]
		visited[Int(rootVariant)] = true
		while let variant = pending.popLast() {
			let declaration = world.declaration(of: variant)
			let targets = world.edges(from: declaration)
			let facts = tree.edgeFacts(from: declaration, in: world)
			let callees = world.calls(of: variant)
			let callOffset = world.variants.callOffset(of: Int(variant))
			let edgeIndices = facts.indices.sorted { facts[$0].buildPosition < facts[$1].buildPosition }
			var children = [VariantID]()
			for edgeIndex in edgeIndices {
				let edge = facts[edgeIndex]
				let callee = callees[callees.startIndex + edgeIndex - facts.startIndex]
				let target = targets[targets.startIndex + edgeIndex - facts.startIndex]
				let isInLine = buildsInLine[callOffset + edgeIndex - facts.startIndex]
				let isPlace = isInLine && isPlaceEdge(target: target)
				let leadsToPlace = isInLine && holdsPlace[Int(callee)]
				let leadsToClosingCall = closesCycle[callOffset + edgeIndex - facts.startIndex] || isInLine && holdsClosingCall[Int(callee)]
				guard isPlace || leadsToPlace || leadsToClosingCall else { continue }
				let id = SeamPlacesLevelID(variant: variant, edge: Int32(edgeIndex - facts.startIndex))
				let level = SeamPlacesLevelDraft(
					id: id,
					parents: [],
					bindingsBefore: edge.bindingsBefore,
					nextPosition: edge.buildPosition,
					nextLoop: edge.loop,
					opens: edge.opens,
					fill: edge.isFill ? fillByEdge[world.graph.edgeOffset(of: Int(declaration)) + edgeIndex - facts.startIndex].map {
						SeamPlacesFillDraft(calledType: $0.calledType, isPublicMock: $0.isPublicMock, holeIndex: $0.holeIndex, buildsInSendableFunction: $0.buildsInSendableFunction)
					} : nil,
					closesOn: nil,
				)
				if isPlace || leadsToPlace {
					levels.append(level)
				} else {
					closingLevels.append(level)
				}
				if isInLine {
					parentsByVariant[Int(callee)].append(id)
					if !visited[Int(callee)] {
						visited[Int(callee)] = true
						children.append(callee)
					}
				}
			}
			pending.append(contentsOf: children.reversed())
		}
		func withParents(_ level: SeamPlacesLevelDraft) -> SeamPlacesLevelDraft {
			SeamPlacesLevelDraft(
				id: level.id,
				parents: parentsByVariant[Int(level.id.variant)],
				bindingsBefore: level.bindingsBefore,
				nextPosition: level.nextPosition,
				nextLoop: level.nextLoop,
				opens: level.opens,
				fill: level.fill,
				closesOn: level.closesOn,
			)
		}
		self.buildsInLine = buildsInLine
		self.closesCycle = closesCycle
		self.arrivals = arrivals
		self.identities = identities
		self.levels = levels.map(withParents)
		self.closingLevels = closingLevels.map(withParents)
		self.world = world
		self.tree = tree
	}

	/// The levels on routes to places, in the order a walk from the seam's root in build order first reaches them.
	let levels: [SeamPlacesLevelDraft]
	/// The levels on routes only to calls that close cycles.
	let closingLevels: [SeamPlacesLevelDraft]
	let world: TypeFactsGraph
	/// The tree of `world` the drafts are of.
	let tree: TypeFactsTree
	/// For each call of each variant, by its position among every variant's calls (`TypeFactsVariants.callOffset(of:)`):
	/// whether some route builds the callee in line there, and whether some route closes a cycle there (`routeFold(of:in:)`).
	/// A call can do both, where routes with and without the callee's cycle identity above reach it.
	let buildsInLine: TypeFactsTreeColumn<Bool>
	let closesCycle: TypeFactsTreeColumn<Bool>
	/// For each call that builds its callee in line, by the same position, the identities the routes through it have above
	/// the callee (`routeFold(of:in:)`); `nil` for a call that builds nothing in line.
	let arrivals: TypeFactsTreeColumn<SeamPlacesRouteArrival?>
	/// The identities that `arrivals` tell of.
	private let identities: SeamPlacesCycleIdentities

	/// Whether some route builds the level's edge in line, and whether some route closes a cycle at it.
	func buildsInLine(_ level: SeamPlacesLevelID) -> Bool {
		buildsInLine[world.variants.callOffset(of: Int(level.variant)) + Int(level.edge)]
	}

	func closesCycle(_ level: SeamPlacesLevelID) -> Bool {
		closesCycle[world.variants.callOffset(of: Int(level.variant)) + Int(level.edge)]
	}

	/// Whether the routes through `parent`, a call that builds `level`'s variant, build the level's edge in line, and
	/// whether they close a cycle at it: what `buildsInLine(_:)` and `closesCycle(_:)` say over every route, said over
	/// those through one parent, so that a level a cycle splits keeps the parents of each way it is entered. `nil` where
	/// `parent` builds nothing in line, as a call has an arrival exactly where it builds in line (`routeFold(of:in:)`).
	func entries(of level: SeamPlacesLevelID, through parent: SeamPlacesLevelID) -> (buildsInLine: Bool, closesCycle: Bool)? {
		arrivals[world.variants.callOffset(of: Int(parent.variant)) + Int(parent.edge)].map { arrival in
			let declaration = world.declaration(of: level.variant)
			let edges = world.edgeFacts(from: declaration)
			let calls = world.calls(of: level.variant)
			let edge = edges[edges.startIndex + Int(level.edge)]
			let identity = world.cycle(of: world.declaration(of: calls[calls.startIndex + Int(level.edge)]))
			let (some, every) = edge.isFill ? (arrival.someFills, arrival.everyFill) : (arrival.some, arrival.every)
			let position = identities.position(of: identity)
			let isOwn = !edge.isFill && identity == world.cycle(of: declaration)
			return (!edge.isCallEdge || !(isOwn || every.contains(position)), edge.isCallEdge && (isOwn || some.contains(position)))
		}
	}

	/// Whether the level's edge is a fill whose function is `@Sendable` (`TypeFactsFill.buildsInSendableFunction`), which
	/// builds what the fill holds in the `@Sendable` family alone, as an edge that opens a `@Sendable` function does.
	static func edgeFillsInSendableFunction(_ level: SeamPlacesLevelID, in world: TypeFactsGraph) -> Bool {
		let declaration = world.declaration(of: level.variant)
		let edges = world.edgeFacts(from: declaration)
		guard edges[edges.startIndex + Int(level.edge)].isFill else { return false }
		let edge = Int32(world.graph.edgeOffset(of: Int(declaration)) + Int(level.edge))
		// The fills are in edge order, so the edge's fill is found by halving.
		var low = 0
		var high = world.fills.count
		while low < high {
			let middle = (low + high) / 2
			if world.fills[middle].edge < edge {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return low < world.fills.count && world.fills[low].edge == edge && world.fills[low].buildsInSendableFunction
	}

	/// Where each call builds its callee in line and where it closes a cycle, as the tree unfolds it
	/// (`TypeFactsGraph.unfolded`): a call closes where its callee's cycle identity is on the route above it, the route
	/// beneath a fill starting again from the fills above it. An edge off every cycle (`isCallEdge` false) only builds in
	/// line. Routes are folded down the calls that build in line, keeping for each variant the identities some route has
	/// above it and those every route has. Each variant is read after the callers that lead to it, so that it's read once
	/// where no cycle leads back above it, and a cycle's variants again only until what is above them stays the same: a walk
	/// that followed each call at once read all the variants beneath again for each further call that adds an identity. So the fold
	/// grows with the calls, each with a bit for each identity a cycle's calls ask for, never with the routes.
	static func routeFold(of tree: TypeFactsTree, in world: TypeFactsGraph) -> (buildsInLine: TypeFactsTreeColumn<Bool>, closesCycle: TypeFactsTreeColumn<Bool>, arrivals: TypeFactsTreeColumn<SeamPlacesRouteArrival?>, identities: SeamPlacesCycleIdentities) {
		struct Above {
			/// The identities on some route above, and on every route above (`nil` before any route arrives).
			var some: SeamPlacesIdentitySet
			var every: SeamPlacesIdentitySet?
			/// The same, of the fills above alone, which the route beneath a fill starts again from.
			var someFills: SeamPlacesIdentitySet
			var everyFill: SeamPlacesIdentitySet?
			/// The fills that a call above every route takes beneath one of its fills: a call there that takes one of them
			/// takes the fill the call above built, which it enters again, never builds (`nil` before any route arrives).
			var fillsTakenAbove: Set<TypeFactsTakenFill>?

			/// Whether `arrival` changes what is above.
			mutating func meet(_ arrival: SeamPlacesRouteArrival, fillsTakenAbove: Set<TypeFactsTakenFill>) -> Bool {
				var isChanged = some.formUnion(arrival.some)
				isChanged = someFills.formUnion(arrival.someFills) || isChanged
				isChanged = Self.intersect(&every, with: arrival.every) || isChanged
				isChanged = Self.intersect(&everyFill, with: arrival.everyFill) || isChanged
				let fillsOnEveryRoute = self.fillsTakenAbove.map { $0.intersection(fillsTakenAbove) } ?? fillsTakenAbove
				isChanged = fillsOnEveryRoute.count != self.fillsTakenAbove?.count || isChanged
				self.fillsTakenAbove = fillsOnEveryRoute
				return isChanged
			}

			private static func intersect(_ identities: inout SeamPlacesIdentitySet?, with others: SeamPlacesIdentitySet) -> Bool {
				guard var remaining = identities else {
					identities = others
					return true
				}
				let isChanged = remaining.formIntersection(others)
				identities = remaining
				return isChanged
			}
		}
		let identities = SeamPlacesCycleIdentities(askedForIn: tree, of: world)
		// Indexed by a call's position among every variant's calls, made-again calls included (`callOffset(of:)`).
		var buildsInLine = TypeFactsTreeColumn(repeating: false, for: tree.calls)
		var closesCycle = TypeFactsTreeColumn(repeating: false, for: tree.calls)
		var arrivals = TypeFactsTreeColumn<SeamPlacesRouteArrival?>(repeating: nil, for: tree.calls)
		var above = TypeFactsTreeColumn(repeating: Above(some: identities.none, someFills: identities.none), for: tree.variants)
		let takenFillByEdge = Dictionary(tree.fills.map { index in
			let fill = world.fills[Int(index)]
			return (Int(fill.edge), world.takenFill(fill))
		}, uniquingKeysWith: { first, _ in first })
		let nothingAbove = SeamPlacesRouteArrival(some: identities.none, every: identities.none, someFills: identities.none, everyFill: identities.none)
		_ = above[Int(tree.rootVariant)].meet(nothingAbove, fillsTakenAbove: [])
		var isPending = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		isPending[Int(tree.rootVariant)] = true
		let variants = variantsAfterTheirCallers(of: tree, in: world)
		while variants.contains(where: { isPending[Int($0)] }) {
			for variant in variants where isPending[Int(variant)] {
				isPending[Int(variant)] = false
				let declaration = world.declaration(of: variant)
				let own = identities.position(of: world.cycle(of: declaration))
				let state = above[Int(variant)]
				let everyAbove = state.every ?? identities.none
				let everyFillAbove = state.everyFill ?? identities.none
				let callOffset = world.variants.callOffset(of: Int(variant))
				let fillsTakenAbove = state.fillsTakenAbove ?? []
				// The fills this variant takes, which the routes beneath any of them take above.
				var fillsTakenBeneathFills = fillsTakenAbove
				let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
				let edges = world.edgeFacts(from: declaration)
				for edge in edges.startIndex..<edges.endIndex where edges[edge].isFill {
					if let fill = takenFillByEdge[edgeOffset + edge - edges.startIndex] {
						fillsTakenBeneathFills.insert(fill)
					}
				}
				// What the callee of each call that is no fill has above it.
				let beneathOwn = SeamPlacesRouteArrival(some: state.some.inserting(own), every: everyAbove.inserting(own), someFills: state.someFills, everyFill: everyFillAbove)
				let callees = world.calls(of: variant)
				for index in 0..<edges.countBeside(callees) {
					let (edge, callee) = (edges.edge(at: index), callees[callees.startIndex + index])
					guard !(edge.isFill && takenFillByEdge[edgeOffset + index].map(fillsTakenAbove.contains) == true) else { continue }
					let identity = identities.position(of: world.cycle(of: world.declaration(of: callee)))
					// What the callee has above it on the routes through this call.
					let arrival = edge.isFill
						? SeamPlacesRouteArrival(some: state.someFills, every: everyFillAbove, someFills: state.someFills.inserting(identity), everyFill: everyFillAbove.inserting(identity))
						: beneathOwn
					GenerationWork.record(1 + arrival.wordCount, by: .foldingRoutesOfSeamTrees)
					if edge.isCallEdge, arrival.some.contains(identity) {
						closesCycle[callOffset + index] = true
					}
					guard !edge.isCallEdge || !arrival.every.contains(identity) else { continue }
					buildsInLine[callOffset + index] = true
					// A variant is folded again whenever what is above it changes, so the last arrival a call writes is its final one.
					arrivals[callOffset + index] = arrival
					if above[Int(callee)].meet(arrival, fillsTakenAbove: edge.isFill ? fillsTakenBeneathFills : fillsTakenAbove) {
						isPending[Int(callee)] = true
					}
				}
			}
		}
		return (buildsInLine, closesCycle, arrivals, identities)
	}

	/// The variants the root's calls reach, each after every caller of it but those that a cycle leads back from.
	private static func variantsAfterTheirCallers(of tree: TypeFactsTree, in world: TypeFactsGraph) -> [VariantID] {
		var calleesFirst = [VariantID]()
		var isFound = TypeFactsTreeColumn(repeating: false, for: tree.variants)
		isFound[Int(tree.rootVariant)] = true
		var pending = [(variant: tree.rootVariant, callees: world.calls(of: tree.rootVariant))]
		while var next = pending.popLast() {
			if let callee = next.callees.popFirst() {
				pending.append(next)
				if !isFound[Int(callee)] {
					isFound[Int(callee)] = true
					pending.append((callee, world.calls(of: callee)))
				}
			} else {
				calleesFirst.append(next.variant)
			}
		}
		return calleesFirst.reversed()
	}
}

/// The identities of cycles that some call of a tree asks for above it: those of the callees of the calls of a cycle. No other
/// identity decides whether a call builds in line, so a tree without a cycle has none, whatever its types are.
struct SeamPlacesCycleIdentities: Sendable {
	init(askedForIn tree: TypeFactsTree, of world: TypeFactsGraph) {
		for variant in tree.variants {
			let edges = world.edgeFacts(from: world.declaration(of: variant))
			let callees = world.calls(of: variant)
			for index in 0..<edges.countBeside(callees) where edges.edge(at: index).isCallEdge {
				let identity = world.cycle(of: world.declaration(of: callees[callees.startIndex + index]))
				if positions[identity] == nil {
					positions[identity] = positions.count
				}
			}
		}
		none = SeamPlacesIdentitySet(capacity: positions.count)
	}

	/// The set of none of them.
	let none: SeamPlacesIdentitySet

	/// The position of `identity` in the sets, `nil` where no call asks for it.
	func position(of identity: CycleID) -> Int? {
		positions[identity]
	}

	private var positions = [CycleID: Int]()
}

/// Some of the identities of a tree (`SeamPlacesCycleIdentities`), a bit for each: each type of a cycle has most of the cycle's
/// types above it, so sets of the identities themselves took most of the time of a large cycle.
struct SeamPlacesIdentitySet: Sendable {
	init(capacity: Int) {
		words = [UInt64](repeating: 0, count: (capacity + UInt64.bitWidth - 1) / UInt64.bitWidth)
	}

	private(set) var words: [UInt64]

	/// Whether the identity at `position` is in the set; one that no call asks for never is.
	func contains(_ position: Int?) -> Bool {
		position.map { words[$0 / UInt64.bitWidth] & (1 << UInt64($0 % UInt64.bitWidth)) != 0 } ?? false
	}

	/// The set with the identity at `position`, where some call asks for it.
	func inserting(_ position: Int?) -> Self {
		var inserted = self
		if let position {
			inserted.words[position / UInt64.bitWidth] |= 1 << UInt64(position % UInt64.bitWidth)
		}
		return inserted
	}

	/// Whether `others` add an identity to the set.
	mutating func formUnion(_ others: Self) -> Bool {
		var isChanged = false
		for index in words.indices where others.words[index] & ~words[index] != 0 {
			words[index] |= others.words[index]
			isChanged = true
		}
		return isChanged
	}

	/// Whether `others` lack an identity of the set.
	mutating func formIntersection(_ others: Self) -> Bool {
		var isChanged = false
		for index in words.indices where words[index] & ~others.words[index] != 0 {
			words[index] &= others.words[index]
			isChanged = true
		}
		return isChanged
	}
}

/// The identities of cycles the routes through one call have above its callee, and those of the fills above alone, on
/// some route and on every route (`SeamPlacesDrafts.routeFold(of:in:)`).
struct SeamPlacesRouteArrival: Sendable {
	let some: SeamPlacesIdentitySet
	let every: SeamPlacesIdentitySet
	let someFills: SeamPlacesIdentitySet
	let everyFill: SeamPlacesIdentitySet

	/// How many words its sets hold.
	var wordCount: Int {
		some.words.count + every.words.count + someFills.words.count + everyFill.words.count
	}
}
