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

// The ways a library's walk goes down to a scope it already reached. Every route to a scope builds the same subtree, so one
// way tells everything of its places but what the scopes above hand down, and that is a fact of each label alone: which
// declaration of the label is nearest, and what lies between it and the scope. The walk goes down again only on a way that
// brings some label in a form no way before it brought, so the facts of every label are met on a real route, and layers of
// types that multiply the ways to a place do not multiply the visits.
//
// In a loop, what a scope builds differs with the loop's types above it: a call of one of them closes the loop. The sets of
// such types double with each layer of a loop, so a scope is one however many of them stand above it, and the walk goes down
// again on a way that lacks a type every way before had above: that way builds what the others closed.
//
// A scope that leads to no place is read only by the calls beneath it that enter a fill of the route again. Those ask which
// labels are bound outside a `@Sendable` function around them, and of which declaration, whatever other fills are around. A
// library whose types are each entered beneath the fill of each other has as many routes to such scopes as triples of types,
// so a visit goes down to them only where it tells those calls something new.
//
// A loop through what fills another library's place hands on what an earlier round was built with, so the walk goes down
// again, too, on a way beneath a type that such a loop comes back to, where no way before stood beneath it.

/// A scope the walk enters, whichever types of a loop stand above it (`SeamRouteKey.cyclesAbove`).
struct SeamRouteScope: Hashable, Sendable {
	let variant: VariantID
	let fillEdge: Int32
	let fillsTakenAbove: [SeamRouteKey.FillTaken]
	/// Whether a `@Sendable` function encloses the scope.
	let isInSendableFunction: Bool

	init(_ key: SeamRouteKey, isInSendableFunction: Bool) {
		variant = key.variant
		fillEdge = key.fillEdge
		fillsTakenAbove = key.fillsTakenAbove
		self.isInSendableFunction = isInSendableFunction
	}
}

/// The scopes a walk of a seam's tree enters, each once however many routes lead to it, as its first route builds it. No
/// scope is beneath itself on a route, as the walk ends.
struct SeamRouteGraph {
	struct Scope {
		/// The key of the scope on its first route.
		let key: SeamRouteKey
		let isInSendableFunction: Bool
		/// The edges to the scopes beneath it that the walk enters on its first route, in build order.
		var children = [Child]()
		/// Whether the scope or one beneath it holds a place, as its first route builds it.
		var leadsToPlace = false
	}

	struct Child {
		/// The child's index among the key's children (`SeamSiteWalk.children(of:)`).
		let index: Int
		let step: SeamSiteWalkStep.OwnPart
		/// The key of the scope the child builds, on the route to the child.
		let key: SeamRouteKey
		let scope: Int
	}

	/// In the order a walk that enters each scope once first reaches them, the root first.
	let scopes: [Scope]
	let numberByScope: [SeamRouteScope: Int]
	/// Each scope but the root by the scope and the child it is first reached through: the first of all its routes in the
	/// walk's order leads through them.
	let firstReachedThrough: [(scope: Int, child: Int)?]
	/// The scopes, each after every scope that leads to it.
	let fromTheRootDown: [Int]
	/// How many edges lead to each scope.
	let callerCounts: [Int]
	/// Whether a call in any of the scopes passes builders up, whose readers ask for the whole route of each call that enters a
	/// fill again (`SeamSiteWalk.callsPassingUpPlaces(of:view:walk:seamType:fulfillersHaveLevels:)`).
	let passesUpBuilders: Bool
}

/// The visits a walk makes of the scopes of a seam's tree: one for each scope on its first route, and one more on each route
/// that brings some label in a form no visit before it did.
struct SeamSiteWays {
	/// A visit of a scope, beneath the visit of the scope the route comes from.
	private struct Visit {
		let scope: Int
		/// The key of the scope on the visit's route.
		let key: SeamRouteKey
		let parent: Int
		let step: SeamSiteWalkStep?
		/// The form each label reaches the scope in, before the scope binds anything itself, both by number: where a loop is
		/// entered at each of its types, there are as many visits as pairs of types, each with every label above.
		let forms: FormsByLabel
		/// The fills the route enters, by number.
		let fills: Int
		/// The types on the route, the scope's own among them, that a loop through what fills another library type's place comes
		/// back to where it can hand on something of an earlier round: a label that it binds anew and the type doesn't, or, inside a
		/// `@Sendable` function, `nil` for a place beneath. Which of the types has no level of its own for the loop's step is
		/// known only once the levels are, so each of them can tell a place beneath of labels that the others don't.
		var typesOfLoopsThroughFills = Set<TypeDescription>()
		/// Whether the route builds no declaration of a loop beneath itself. A step round a loop has no level of its own in the
		/// seam's enums (`SeamDeclarationGraph`), so only such a route is sure to name a place that they hold.
		let goesRoundNoLoop: Bool
		/// The declarations of loops that the route builds, this visit's included.
		let builtLoopTypes: CyclesOnRoutes.Route
	}

	/// How a label reaches a scope: its nearest declaration, what encloses the scope beneath it, and what a cycle hands on.
	/// Each a number of something told apart by its content (`Numbered`), `none` where there is none.
	private struct Form: Hashable {
		static let none = -1

		/// The nearest declaration, as far as a place beneath tells two apart: one bound before the next property is the same
		/// before every property, and one bound after it for the same reason is the same after every property. Which property
		/// that is, only an error's remedy names (`SeamSignature.Hole.joining(_:)`): told apart by it, each property of a type
		/// that leads to a shared scope would bring every label built after it in a form of its own.
		var declaration = none
		/// The innermost `@Sendable` function beneath the declaration.
		var sendableFunction = none
		/// The declaration the nearest one, a fill's field, hides.
		var hiddenDeclaration = none
		/// What the outermost cycle around the scope that hands the label on declares.
		var reentry = none
		/// Whether a `@Sendable` function encloses the scope beneath that cycle's function.
		var isInFunctionBeneathReentry = false
		/// The type nearest to the root, beneath the declaration, that a loop through what fills another library type's place comes
		/// back to with the label bound anew.
		var reentryThroughFill = none
	}

	/// The forms of the labels that reach a scope, both by number, in the order of the labels. A loop is entered at each of its
	/// types, so there are as many visits as pairs of types, each with every label above: such a list is copied as a whole, and
	/// two are compared from their starts.
	private struct FormsByLabel {
		struct Row {
			let label: Int32
			var form: Int32
		}

		private(set) var rows = [Row]()

		subscript(label: Int32) -> Int32? {
			let position = position(of: label)
			return rows.indices.contains(position) && rows[position].label == label ? rows[position].form : nil
		}

		mutating func set(_ form: Int32, for label: Int32) {
			let position = position(of: label)
			if rows.indices.contains(position), rows[position].label == label {
				rows[position].form = form
			} else {
				rows.insert(Row(label: label, form: form), at: position)
			}
		}

		mutating func mapForms(_ transform: (Int32) -> Int32) {
			for position in rows.indices {
				rows[position].form = transform(rows[position].form)
			}
		}

		/// Sets the forms of `others`, which stand in the order of their labels, each label once.
		mutating func merge(_ others: [Row]) {
			var merged = [Row]()
			merged.reserveCapacity(rows.count + others.count)
			var position = 0
			for other in others {
				while position < rows.count, rows[position].label < other.label {
					merged.append(rows[position])
					position += 1
				}
				if position < rows.count, rows[position].label == other.label {
					position += 1
				}
				merged.append(other)
			}
			merged.append(contentsOf: rows[position...])
			rows = merged
		}

		/// Calls `body` with each label that reaches the scope in another form here than in `other`, or in one of them only.
		func forEachDifference(from other: FormsByLabel, _ body: (_ label: Int32, _ form: Int32?) -> Void) {
			var position = 0
			for row in rows {
				while position < other.rows.count, other.rows[position].label < row.label {
					body(other.rows[position].label, nil)
					position += 1
				}
				if position < other.rows.count, other.rows[position].label == row.label {
					if other.rows[position].form != row.form {
						body(row.label, row.form)
					}
					position += 1
				} else {
					body(row.label, row.form)
				}
			}
			for row in other.rows[position...] {
				body(row.label, nil)
			}
		}

		/// How many labels reach either scope.
		func labelCount(with other: FormsByLabel) -> Int {
			var count = rows.count
			var position = 0
			for row in other.rows {
				while position < rows.count, rows[position].label < row.label {
					position += 1
				}
				if position == rows.count || rows[position].label != row.label {
					count += 1
				}
			}
			return count
		}

		/// Where the row of `label` stands, or would.
		private func position(of label: Int32) -> Int {
			var candidates = rows.startIndex..<rows.endIndex
			while !candidates.isEmpty {
				let middle = candidates.lowerBound + candidates.count / 2
				candidates = rows[middle].label < label ? middle + 1..<candidates.upperBound : candidates.lowerBound..<middle
			}
			return candidates.lowerBound
		}
	}

	/// What of a declaration a scope's levels bind a label by, read off the scope's list once: a scope has a level for each
	/// property that leads on, each with the same list.
	private struct ListedDeclaration {
		init(_ declaration: SeamSignature.Places.Declaration) {
			label = declaration.field.property.label
			isBoundBeforeNextProperty = declaration.isBoundBeforeNextProperty
			child = declaration.child
			isForBuildingSite = declaration.reason == .instantiatorBuildingSite
			isCycleParameter = declaration.isCycleParameter
			hides = declaration.fillFieldHiding != nil
		}

		let label: String
		let isCycleParameter: Bool
		/// Whether it is a fill's field that hides a declaration.
		let hides: Bool

		/// How `level` binds it before its next property.
		func placement(in level: SeamSignature.Places.Level) -> SeamSignature.Places.ChildFacts.Placement {
			let placement = if let child, let next = level.nextPosition {
				child.placement(before: next, of: level)
			} else {
				isBoundBeforeNextProperty ? SeamSignature.Places.ChildFacts.Placement.bound : .laterAsDeclared
			}
			return placement == .laterAsDeclared && isForBuildingSite ? .instantiatorBuildingSite : placement
		}

		private let isBoundBeforeNextProperty: Bool
		private let child: SeamSignature.Places.ChildFacts?
		private let isForBuildingSite: Bool
	}

	/// What a cycle that closes on a scope declares of one label.
	private struct Reentry: Hashable {
		let closedOnType: TypeDescription
		let closedOnDeclaringDeclaration: DeclarationID
		let property: Property
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		let parameterTakingType: TypeDescription?
		let reenteringType: TypeDescription
	}

	/// Distinct values, each numbered by the order it is first asked for.
	private struct Numbered<Value: Hashable> {
		private var numbers = [Value: Int]()
		/// The values by their numbers.
		private(set) var values = [Value]()

		mutating func number(of value: Value) -> Int {
			if let number = numbers[value] {
				return number
			} else {
				numbers[value] = values.count
				values.append(value)
				return values.count - 1
			}
		}
	}

	/// A route the walk enters fills on: the fills of the route above, and the last one.
	private struct FillsOnRoute: Hashable {
		let above: Int
		let fill: Int32
	}

	/// What the walk does at the scope a child builds.
	enum Arrival {
		/// The walk enters the scope, on `visit`.
		case entering(visit: Int)
		/// The walk passes the scope by, whose first visit is `firstVisit`: every label reaches it in a form some visit brings.
		case visitedBefore(firstVisit: Int)
	}

	/// What the walk does at the scope the child at `index` of the scope `visit` visits builds, or `nil` where that child
	/// builds none the walk enters.
	func arrival(atChild index: Int, beneath visit: Int) -> Arrival? {
		if let childVisit = childVisits[visit][index] {
			.entering(visit: childVisit)
		} else {
			child(at: index, in: childrenByVisit[visit]).map { .visitedBefore(firstVisit: firstVisitByScope[$0.scope]) }
		}
	}

	/// The one of `children` at `index`, or `nil` where the walk enters none there. They stand in the order of their indices,
	/// so a search in halves finds it.
	private func child(at index: Int, in children: [SeamRouteGraph.Child]) -> SeamRouteGraph.Child? {
		var candidates = children[...]
		while candidates.count > 1 {
			let middle = candidates.startIndex + candidates.count / 2
			candidates = children[middle].index <= index ? candidates[middle...] : candidates[..<middle]
		}
		return candidates.first { $0.index == index }
	}

	/// The indices of the children that the walk meets on `visit`, or `nil` for every child: a visit that tells the calls
	/// beneath the scope nothing new passes by each child that leads to no place.
	func childrenMet(onVisit visit: Int) -> [Int]? {
		childrenMetByVisit[visit]
	}

	/// The scope `visit` visits, by its number in the graph.
	func scope(ofVisit visit: Int) -> Int {
		visits[visit].scope
	}

	/// Whether the route to `visit` builds no declaration of a loop beneath itself (`Visit.goesRoundNoLoop`).
	func goesRoundNoLoop(onVisit visit: Int) -> Bool {
		visits[visit].goesRoundNoLoop
	}

	/// Whether the walk visits the scope of `visit` on no other route.
	func isOnlyVisitOfItsScope(_ visit: Int) -> Bool {
		visitCountByScope[visits[visit].scope] == 1
	}

	/// The forms the labels reach one scope in on the visits looked at so far.
	struct FormsTold {
		/// The labels that reach the scope on `visit` in a form not looked at yet, and those bound on a loop through a fill that comes
		/// back to a type above it for the first time, or `nil` where it is the first visit, or
		/// enters other fills than that.
		mutating func labelsToldAnew(on visit: Int, of ways: SeamSiteWays) -> Set<String>? {
			let visit = ways.visits[visit]
			guard let first else {
				first = visit
				return nil
			}
			guard visit.fills == first.fills else { return nil }
			GenerationWork.record(visit.forms.rows.count + visit.typesOfLoopsThroughFills.count, by: .comparingFormsOfSeamWays)
			// Of two visits, no third asks what the second told.
			let isAskedAgain = ways.visitCountByScope[visit.scope] > 2
			var labels = Set<String>()
			visit.forms.forEachDifference(from: first.forms) { label, form in
				if !isAskedAgain || laterForms.insert(ToldForm(label: label, form: form)).inserted {
					labels.insert(ways.labels[Int(label)])
				}
			}
			for type in visit.typesOfLoopsThroughFills where !first.typesOfLoopsThroughFills.contains(type) && (!isAskedAgain || laterTypesOfLoopsThroughFills.insert(type).inserted) {
				labels.formUnion(ways.labelsBoundOnLoopsByType[type, default: []])
			}
			return labels
		}

		private struct ToldForm: Hashable {
			let label: Int32
			let form: Int32?
		}

		private var first: Visit?
		/// The forms other than the first visit's.
		private var laterForms = Set<ToldForm>()
		private var laterTypesOfLoopsThroughFills = Set<TypeDescription>()
	}

	/// The key whose subtree stands for that of a scope the walk builds with `key`: `key` where some visit has it, and else
	/// that of the visit of the scope that builds most nearly what `key` does, or `nil` where the walk visits no such scope.
	/// Readers that ask per type, not per route, read each scope as its visits build it.
	func keyVisited(for key: SeamRouteKey) -> SeamRouteKey? {
		guard !keysVisited.contains(key) else { return key }
		// A visit that closes no loop `key` does not builds all that `key` does.
		func distance(_ visited: SeamRouteKey) -> (Int, Int) {
			(visited.cyclesAbove.count { !key.cyclesAbove.contains($0) }, key.cyclesAbove.count { !visited.cyclesAbove.contains($0) })
		}
		let visited = [false, true].flatMap { keysByScope[SeamRouteScope(key, isInSendableFunction: $0)] ?? [] }
		return visited.min { distance($0) < distance($1) }
	}

	/// - Parameter walk: The seam's walk, whose graph `graph` is.
	/// - Parameter places: The seam's place graph, whose levels say what each scope binds.
	init(of graph: SeamRouteGraph, walk: inout SeamSiteWalk, in places: SeamAssembledPlaces) {
		var builder = Builder(graph: graph, places: places, typesOfLoops: walk.cyclesBuiltAgain(in: graph))
		builder.visitEachScope(of: &walk)
		walk.reentryMemo = builder.reentryMemo
		visits = builder.visits
		visitCountByScope = builder.visitsByScope.map(\.count)
		labelsBoundOnLoopsByType = builder.labelsBoundOnLoopsByType
		labels = builder.labels.values
		childVisits = builder.childVisits
		childrenByVisit = builder.childrenByVisit
		childrenMetByVisit = builder.childrenMetByVisit
		firstVisitByScope = builder.firstVisitByScope
		keysVisited = Set(builder.visits.map(\.key))
		keysByScope = builder.numberByScope.mapValues { builder.visitsByScope[$0].map { builder.visits[$0].key } }
	}

	private let visits: [Visit]
	private let visitCountByScope: [Int]
	/// The labels bound on the loops through a fill that come back to each type (`Visit.typesOfLoopsThroughFills`).
	private let labelsBoundOnLoopsByType: [TypeDescription: Set<String>]
	/// The labels that reach the scopes, by the numbers that the visits' forms know them by.
	private let labels: [String]
	/// By visit, the visit of each child the walk enters from it, by the child's index.
	private let childVisits: [[Int: Int]]
	/// By visit, the children that build a scope the walk visits.
	private let childrenByVisit: [[SeamRouteGraph.Child]]
	private let childrenMetByVisit: [Int: [Int]]
	private let firstVisitByScope: [Int]
	private let keysVisited: Set<SeamRouteKey>
	/// By scope, the key of each of its visits, in their order.
	private let keysByScope: [SeamRouteScope: [SeamRouteKey]]

	private struct Builder {
		private let graph: SeamRouteGraph
		private let places: SeamAssembledPlaces
		private(set) var visits = [Visit]()
		private(set) var childVisits = [[Int: Int]]()
		private(set) var childrenByVisit = [[SeamRouteGraph.Child]]()
		/// By visit that passes by the children that lead to no place, the indices of the others.
		private(set) var childrenMetByVisit = [Int: [Int]]()
		/// By scope of the graph that leads to no place, the fills that the calls in it and beneath it enter again, each as the
		/// first of its call that builds the same (`SeamSiteWalk.firstFill(buildingTheSameAs:)`), in order; `nil` for a scope
		/// that leads to a place, and where there are more than a route is asked for.
		private var fillsReentered = [[Int32]?]()
		/// What a visit of a scope does for its children that lead to no place.
		private struct ChildrenWithoutPlace {
			/// The fills that the calls beneath them enter again.
			let fillsReentered: [Int32]
			/// The other children.
			let childrenWithPlace: [SeamRouteGraph.Child]
			/// The indices of the scope's own places and of `childrenWithPlace`, in build order.
			let indicesWithPlace: [Int]
			/// What the visits that went down to them brought and the first did not.
			var brought = Set<Int>()
		}

		/// By scope of the graph, the nearest scopes beneath it that read what a route brings, itself where it does: those with a
		/// place or with a call that enters a fill again. `nil` where a call beneath it does without leading to a place, and
		/// where there are more than are told apart. Empty until a visit asks.
		private var readersBeneath = [Set<Int>?]()
		/// By scope, the children that `childrenThatOnlyPassOnWhatOthersDo(of:in:)` found, once asked.
		private var childrenOnlyPassingOnByScope = [Int: [SeamRouteGraph.Child]]()
		/// By scope, what `labelsBoundAnew(onTheWayTo:from:)` found for the children that only pass on what others do.
		private var labelsBoundAnewByScope = [Int: Set<Int32>]()
		private var childrenWithoutPlaceByScope = [Int: ChildrenWithoutPlace?]()
		/// The scopes of the fills that the calls beneath a scope enter again, on one route each.
		private var routesToFillsReentered = Numbered<[Int]>()
		/// By form, the form as a call that enters a fill again tells it (`formTold(toCallsOf:)`).
		private var formsToldToCalls = [Int32: Int32]()
		private(set) var firstVisitByScope: [Int]
		/// The graph's scopes, then those only a later visit's route builds.
		private(set) var numberByScope: [SeamRouteScope: Int]
		private(set) var visitsByScope: [[Int]]
		/// By scope, what its visits after the first bring that the first does not, kept so that routes met later compare no
		/// earlier visit again.
		private var broughtByScope = [Int: Set<Int>]()
		/// By scope and by the fills around it, the visit whose labels `broughtByScope` leaves out, since no other route has
		/// entered those fills so far.
		private var visitsByFillsEnteredOnce = [Int: [Int: Int]]()
		/// By level, the forms it binds its labels in, where they depend on nothing above.
		private var formsBoundByLevel = [Int: [FormsByLabel.Row]]()
		/// What visits bring. Routes that each bring every value above a scope bring routes times values, so each thing is
		/// hashed by its content once and compared by its number from there on.
		private var thingsBrought = Numbered<Brought>()
		/// Whether several routes lead to a scope beneath each scope, itself included: only then are the forms its labels take
		/// on the way to it compared.
		private let leadsToSharedScope: [Bool]
		/// The identities of the declarations a route can meet again beneath themselves.
		private let typesOfLoops: Set<CycleID>
		private var cyclesOnRoutes: CyclesOnRoutes
		private var listedDeclarations = [Int: [ListedDeclaration]]()
		/// By list, the number of its first declaration among those of every list.
		private let firstDeclarationByList: [Int]
		private(set) var labels = Numbered<String>()
		private var forms = Numbered<Form>()
		private var sendableFunctions = Numbered<SeamSignature.Places.SendableFunctionOpened>()
		private var reentries = Numbered<Reentry>()
		private var fillsOnRoutes = Numbered<FillsOnRoute>()
		private var typesComingBack = Numbered<TypeDescription>()
		private(set) var reentryMemo = SeamCycleReentryMemo()
		private(set) var labelsBoundOnLoopsByType = [TypeDescription: Set<String>]()
		/// By visit, the labels the function of its scope takes as cycle parameters there, once asked.
		private var cycleParameterLabelsByVisit = [Int: Set<String>]()
		/// - Parameter typesOfLoops: The identities of the declarations a route can build again beneath themselves
		///   (`SeamSiteWalk.cyclesBuiltAgain(in:)`).
		init(graph: SeamRouteGraph, places: SeamAssembledPlaces, typesOfLoops: Set<CycleID>) {
			self.graph = graph
			self.places = places
			var declarationCount = 0
			firstDeclarationByList = places.places.declarationLists.map { list in
				defer { declarationCount += list.count }
				return declarationCount
			}
			numberByScope = graph.numberByScope
			firstVisitByScope = Array(repeating: -1, count: graph.scopes.count)
			visitsByScope = Array(repeating: [], count: graph.scopes.count)
			// A later visit of a scope in a loop can lead to any type of the loop, and so to what is beneath it, though one edge
			// leads there on the first routes: the loop's scopes are those with a type of a loop above them that they build
			// again, and those of such types (`typesOfLoops`). A chain beside the loop is met on its one route.
			let world = places.drafts.world
			// The later visit can build a type in a scope that no first route leads there through: a first route closes the loop
			// before it, and meets the scope beneath a type beside the loop. So what is beneath is told by declaration.
			let declarations = graph.scopes.map { world.declaration(of: $0.key.variant) }
			var scopesByDeclaration = [DeclarationID: [Int]]()
			for (scope, declaration) in declarations.enumerated() {
				scopesByDeclaration[declaration, default: []].append(scope)
			}
			var sharedDeclarations = Set<DeclarationID>()
			var declarationsToFollow = [DeclarationID]()
			for (scope, declaration) in declarations.enumerated() {
				let key = graph.scopes[scope].key
				let isScopeShared = graph.callerCounts[scope] > 1 || !key.cyclesAbove.isEmpty || !key.fillCyclesAbove.isEmpty
				if isScopeShared || typesOfLoops.contains(world.cycle(of: declaration)), sharedDeclarations.insert(declaration).inserted {
					declarationsToFollow.append(declaration)
				}
			}
			var stepCount = 0
			while let declaration = declarationsToFollow.popLast() {
				for scope in scopesByDeclaration[declaration, default: []] {
					stepCount += 1 + graph.scopes[scope].children.count
					for child in graph.scopes[scope].children where sharedDeclarations.insert(declarations[child.scope]).inserted {
						declarationsToFollow.append(declarations[child.scope])
					}
				}
			}
			GenerationWork.record(stepCount, by: .findingScopesOnSeveralRoutes)
			var leadsToSharedScope = declarations.map(sharedDeclarations.contains)
			for scope in graph.fromTheRootDown.reversed() where graph.scopes[scope].children.contains(where: { leadsToSharedScope[$0.scope] }) {
				leadsToSharedScope[scope] = true
			}
			self.leadsToSharedScope = leadsToSharedScope
			self.typesOfLoops = typesOfLoops
			cyclesOnRoutes = CyclesOnRoutes(largest: typesOfLoops.max() ?? 0)
		}

		/// Visits each scope once every scope that leads to it on its first route has its visits; then the scopes that later
		/// visits lead to after theirs, for as long as one brings something new.
		mutating func visitEachScope(of walk: inout SeamSiteWalk) {
			// Each route to a scope through a visit of a scope that leads to it, by the scope it leads to.
			var routesByScope = [[Route]](repeating: [], count: graph.scopes.count)
			var isVisited = [Bool](repeating: false, count: graph.scopes.count)
			// The scopes with routes met after their visits, in the order of those routes.
			var scopesReachedLate = [Int]()
			func follow(_ builder: inout Self, visitsFrom firstNewVisit: Int) {
				for visit in builder.visits.indices[firstNewVisit...] {
					builder.passByChildrenWithoutPlaceToldBefore(on: visit, in: &walk)
					let indicesPassedBy = builder.indicesOfChildrenThatOnlyPassOnWhatOthersDo(on: visit, in: &walk)
					for child in builder.childrenByVisit[visit] where !indicesPassedBy.contains(child.index) {
						while routesByScope.count <= child.scope {
							routesByScope.append([])
							isVisited.append(true)
						}
						if isVisited[child.scope], routesByScope[child.scope].isEmpty {
							scopesReachedLate.append(child.scope)
						}
						routesByScope[child.scope].append(Route(parent: visit, child: child))
					}
				}
			}
			findFillsReentered(in: &walk)
			for scope in graph.fromTheRootDown {
				let firstNewVisit = visits.count
				if let firstReachedThrough = graph.firstReachedThrough[scope] {
					let firstParent = firstVisitByScope[firstReachedThrough.scope]
					let firstIndex = graph.scopes[firstReachedThrough.scope].children[firstReachedThrough.child].index
					visit(scope, along: routesByScope[scope], firstRoute: { $0.parent == firstParent && $0.child.index == firstIndex }, of: &walk)
				} else {
					let root = graph.scopes[scope]
					let builtLoopTypes = cycleOfLoop(built: root.key).map { cyclesOnRoutes.adding($0, to: CyclesOnRoutes.none) } ?? CyclesOnRoutes.none
					_ = add(Visit(scope: scope, key: root.key, parent: -1, step: nil, forms: FormsByLabel(), fills: Form.none, goesRoundNoLoop: true, builtLoopTypes: builtLoopTypes), of: &walk)
				}
				routesByScope[scope] = []
				isVisited[scope] = true
				follow(&self, visitsFrom: firstNewVisit)
			}
			var next = 0
			while next < scopesReachedLate.count {
				let scope = scopesReachedLate[next]
				next += 1
				let routes = routesByScope[scope]
				routesByScope[scope] = []
				let firstNewVisit = visits.count
				let isNew = firstVisitByScope[scope] < 0
				visit(scope, along: routes, firstRoute: { _ in isNew }, of: &walk)
				follow(&self, visitsFrom: firstNewVisit)
			}
		}

		/// A route to the scope `child` builds, through the visit `parent`.
		private struct Route {
			let parent: Int
			let child: SeamRouteGraph.Child
		}

		/// Something a visit of a scope brings: a label in a form, a type of a loop that does not stand above it, a route
		/// that goes round no loop, or a type above it that a loop through a fill comes back to.
		private enum Brought: Hashable {
			case label(Int32, form: Int32?, fills: Int)
			case fills(Int)
			case absent(CycleID)
			case absentFromFills(CycleID)
			case beneathLoop(TypeDescription)
			case routeRoundNoLoop
			/// A label as a call beneath the scope that enters a fill again tells it, by the scopes of those fills on the route.
			case labelToldToCalls(Int32, form: Int32, scopesReentered: Int)
		}

		/// Up to how many scopes beneath a scope that read a route are told apart.
		private static let mostReadersBeneath = 8

		/// Up to how many children that only pass on what others do each visit of a scope goes down to.
		private static let mostChildrenFollowedOnEachVisit = 4

		/// How many fills entered again beneath one scope a route is asked for.
		private static let mostFillsReentered = 8

		private mutating func findFillsReentered(in walk: inout SeamSiteWalk) {
			fillsReentered = Array(repeating: nil, count: graph.scopes.count)
			guard !graph.passesUpBuilders else { return }
			for scope in graph.fromTheRootDown.reversed() where !graph.scopes[scope].leadsToPlace {
				fillsReentered[scope] = joined([walk.reenteredFills(of: graph.scopes[scope].key).map { walk.firstFill(buildingTheSameAs: $0.reusedFill) }] + graph.scopes[scope].children.map { fillsReentered[$0.scope] })
			}
		}

		/// The fills of all of `lists`, or `nil` where one is `nil` or they are more than a route is asked for.
		private func joined(_ lists: [[Int32]?]) -> [Int32]? {
			var fills = Set<Int32>()
			for list in lists {
				guard let list else { return nil }
				fills.formUnion(list)
				guard fills.count <= Self.mostFillsReentered else { return nil }
			}
			return fills.sorted()
		}

		/// The fills that the calls beneath the scope of `visit` enter again, where nothing else beneath it reads the route: on a
		/// route with another key than the first, the scope can build what the first route closed, and so a place.
		private func fillsReenteredAlone(beneath visit: Visit) -> [Int32]? {
			fillsReentered.indices.contains(visit.scope) && graph.scopes[visit.scope].key == visit.key ? fillsReentered[visit.scope] : nil
		}

		/// The scopes in which the route to `visit` enters the innermost of each of `fills`, by number.
		private mutating func scopesReentered(on visit: Visit, of fills: [Int32], in walk: SeamSiteWalk) -> Int {
			var scopes = [Int](repeating: Form.none, count: fills.count)
			var next: Visit? = visit
			var stepCount = 0
			while let visit = next, scopes.contains(Form.none) {
				stepCount += 1
				if case let .fill(fill, _) = visit.step?.kind, fill >= 0, let position = fills.firstIndex(of: walk.firstFill(buildingTheSameAs: fill)), scopes[position] == Form.none {
					scopes[position] = visit.scope
				}
				next = visit.parent < 0 ? nil : visits[visit.parent]
			}
			GenerationWork.record(stepCount, by: .comparingFormsOfSeamWays)
			return routesToFillsReentered.number(of: scopes)
		}

		/// `form` up to what a call that enters a fill again tells of its label: the declaration, and whether a `@Sendable`
		/// function is beneath it. What a loop hands on, only a place reads.
		private mutating func formTold(toCallsOf form: Int32) -> Int32 {
			if let known = formsToldToCalls[form] {
				return known
			} else {
				let whole = forms.values[Int(form)]
				let told = Int32(forms.number(of: Form(declaration: whole.declaration, sendableFunction: min(whole.sendableFunction, 0), hiddenDeclaration: whole.hiddenDeclaration)))
				formsToldToCalls[form] = told
				return told
			}
		}

		/// What `visit` tells the calls beneath its scope that enter one of `fills` again and neither `first`, the scope's first
		/// visit, nor `broughtBefore` does, by number.
		private mutating func broughtToCalls(entering fills: [Int32], unlike first: Visit, by visit: Visit, notIn broughtBefore: Set<Int>, in walk: SeamSiteWalk) -> [Int] {
			guard !fills.isEmpty else { return [] }
			let numberOfScopes = scopesReentered(on: visit, of: fills, in: walk)
			let entersOthers = numberOfScopes != scopesReentered(on: first, of: fills, in: walk)
			var brought = [Int]()
			for row in visit.forms.rows {
				let told = formTold(toCallsOf: row.form)
				guard entersOthers || first.forms[row.label].map({ formTold(toCallsOf: $0) }) != told else { continue }
				let number = thingsBrought.number(of: .labelToldToCalls(row.label, form: told, scopesReentered: numberOfScopes))
				if !broughtBefore.contains(number) {
					brought.append(number)
				}
			}
			return brought
		}

		/// Leaves out the children of the scope of `visit` that lead to no place, where the calls beneath them hear nothing new
		/// on this visit.
		private mutating func passByChildrenWithoutPlaceToldBefore(on visit: Int, in walk: inout SeamSiteWalk) {
			let scope = visits[visit].scope
			let firstVisit = firstVisitByScope[scope]
			guard visit != firstVisit, graph.scopes.indices.contains(scope), graph.scopes[scope].key == visits[visit].key, graph.scopes[scope].leadsToPlace else { return }
			if childrenWithoutPlaceByScope[scope] == nil {
				childrenWithoutPlaceByScope[scope] = .some(childrenWithoutPlace(of: scope, in: &walk))
			}
			guard var children = childrenWithoutPlaceByScope[scope] ?? nil,
			      cycleParameterLabelsTaken(byScopeOf: visit, beneath: declarationsAbove(scopeOf: visit)) == cycleParameterLabelsTaken(byScopeOf: firstVisit, beneath: declarationsAbove(scopeOf: firstVisit))
			else { return }
			let brought = broughtToCalls(entering: children.fillsReentered, unlike: visits[firstVisit], by: visits[visit], notIn: children.brought, in: walk)
			if brought.isEmpty {
				childrenByVisit[visit] = children.childrenWithPlace
				childrenMetByVisit[visit] = children.indicesWithPlace
			} else {
				children.brought.formUnion(brought)
				childrenWithoutPlaceByScope[scope] = .some(children)
			}
		}

		/// The indices of the children of the scope of `visit` that no route needs to go through on this visit. Many types that a
		/// loop through a fill comes back to each make a visit of a scope that opens all of them, so a route from each such visit
		/// to each such type would be one route for each pair. Where a visit differs from the scope's first only in the types that
		/// loops come back to, and in labels that the scope binds anew, a child without anything of its own that reads a route
		/// just passes those types on, and one child that leads to a reader tells it of them.
		private mutating func indicesOfChildrenThatOnlyPassOnWhatOthersDo(on visit: Int, in walk: inout SeamSiteWalk) -> Set<Int> {
			let later = visits[visit]
			let scope = later.scope
			let firstVisit = firstVisitByScope[scope]
			guard visit != firstVisit, !graph.passesUpBuilders, !later.goesRoundNoLoop, graph.scopes.indices.contains(scope), graph.scopes[scope].key == later.key else { return [] }
			let first = visits[firstVisit]
			guard later.fills == first.fills else { return [] }
			let children = childrenThatOnlyPassOnWhatOthersDo(of: scope, in: &walk)
			guard !children.isEmpty else { return [] }
			var labelsUnlike = Set<Int32>()
			later.forms.forEachDifference(from: first.forms) { label, _ in labelsUnlike.insert(label) }
			GenerationWork.record(later.forms.rows.count + children.count, by: .comparingFormsOfSeamWays)
			guard labelsUnlike.isSubset(of: labelsBoundAnew(onTheWayTo: children, from: later)),
			      cycleParameterLabelsTaken(byScopeOf: visit, beneath: declarationsAbove(scopeOf: visit)) == cycleParameterLabelsTaken(byScopeOf: firstVisit, beneath: declarationsAbove(scopeOf: firstVisit))
			else { return [] }
			return Set(children.map(\.index))
		}

		/// The children of `scope` that read nothing of a route themselves and lead to no reader that none of its other children
		/// leads to; none where they are so few that each visit may as well go down to all of them.
		private mutating func childrenThatOnlyPassOnWhatOthersDo(of scope: Int, in walk: inout SeamSiteWalk) -> [SeamRouteGraph.Child] {
			if let known = childrenOnlyPassingOnByScope[scope] {
				return known
			} else {
				if readersBeneath.isEmpty {
					findReadersBeneath(in: &walk)
				}
				let children = graph.scopes[scope].children
				var readersTold = Set<Int>()
				var childrenPassingOn = [SeamRouteGraph.Child]()
				for child in children {
					if let readers = readersBeneath[child.scope], !readers.isEmpty, !readers.contains(child.scope) {
						childrenPassingOn.append(child)
					} else {
						readersTold.formUnion(readersBeneath[child.scope] ?? [])
					}
				}
				childrenPassingOn.removeAll { child in
					let readers = readersBeneath[child.scope] ?? []
					defer { readersTold.formUnion(readers) }
					return !readers.isSubset(of: readersTold)
				}
				if childrenPassingOn.count <= Self.mostChildrenFollowedOnEachVisit {
					childrenPassingOn = []
				}
				GenerationWork.record(children.count, by: .findingScopesOnSeveralRoutes)
				childrenOnlyPassingOnByScope[scope] = childrenPassingOn
				return childrenPassingOn
			}
		}

		/// The labels that each level which `visit` steps to one of `children` from binds anew, in a form that nothing above the
		/// scope changes. The same on every visit of the scope.
		private mutating func labelsBoundAnew(onTheWayTo children: [SeamRouteGraph.Child], from visit: Visit) -> Set<Int32> {
			if let known = labelsBoundAnewByScope[visit.scope] {
				return known
			} else {
				var lists = Set<Int>()
				var labelsBound: Set<Int32>?
				for child in children {
					guard let level = places.levels(of: [child.step.step(after: visit.step)])?.first else {
						labelsBound = []
						break
					}
					let list = places.places.levels[level].declarationList
					guard lists.insert(list).inserted else { continue }
					let labelsOfList = Set(declarations(ofList: list).filter { !$0.isCycleParameter && !$0.hides }.map { Int32(labels.number(of: $0.label)) })
					labelsBound = labelsBound?.intersection(labelsOfList) ?? labelsOfList
				}
				labelsBoundAnewByScope[visit.scope] = labelsBound
				return labelsBound ?? []
			}
		}

		/// Finds the scopes beneath each scope that read what a route brings (`readersBeneath`).
		private mutating func findReadersBeneath(in walk: inout SeamSiteWalk) {
			readersBeneath = Array(repeating: nil, count: graph.scopes.count)
			var stepCount = 0
			for scope in graph.fromTheRootDown.reversed() {
				let key = graph.scopes[scope].key
				stepCount += 1 + graph.scopes[scope].children.count
				if !graph.scopes[scope].leadsToPlace {
					readersBeneath[scope] = fillsReentered[scope].flatMap { $0.isEmpty ? [] : nil }
				} else if key.fillEdge >= 0 || !walk.reenteredFills(of: key).isEmpty || walk.children(of: key).contains(where: \.isHole) {
					readersBeneath[scope] = [scope]
				} else {
					var readers: Set<Int>? = []
					for child in graph.scopes[scope].children {
						readers = readersBeneath[child.scope].flatMap { beneath in readers.map { $0.union(beneath) } }.flatMap { $0.count <= Self.mostReadersBeneath ? $0 : nil }
					}
					readersBeneath[scope] = readers
				}
			}
			GenerationWork.record(stepCount, by: .findingScopesOnSeveralRoutes)
		}

		/// The children of `scope` that lead to no place, or `nil` where there is none, or where more is asked of a route to them
		/// than which fills their calls enter again.
		private func childrenWithoutPlace(of scope: Int, in walk: inout SeamSiteWalk) -> ChildrenWithoutPlace? {
			let children = graph.scopes[scope].children
			let childrenWithPlace = children.filter { graph.scopes[$0.scope].leadsToPlace }
			guard childrenWithPlace.count < children.count, let fills = joined(children.lazy.filter { !graph.scopes[$0.scope].leadsToPlace }.map { fillsReentered[$0.scope] }) else { return nil }
			let indicesOfPlaces = walk.children(of: graph.scopes[scope].key).enumerated().filter(\.element.isHole).map(\.offset)
			return ChildrenWithoutPlace(fillsReentered: fills, childrenWithPlace: childrenWithPlace, indicesWithPlace: (indicesOfPlaces + childrenWithPlace.map(\.index)).sorted())
		}

		/// What `visit` brings that neither `first`, the scope's first visit, nor `broughtBefore` does, each once, by number: with
		/// other fills around the scope, every label.
		private mutating func broughtUnlike(_ first: Visit, by visit: Visit, notIn broughtBefore: Set<Int>, listsLabels: Bool = true) -> [Int] {
			var brought = [Int]()
			func bring(_ something: Brought, _ builder: inout Self) {
				let number = builder.thingsBrought.number(of: something)
				if !broughtBefore.contains(number) {
					brought.append(number)
				}
			}
			let hasOtherFills = visit.fills != first.fills
			if hasOtherFills {
				bring(.fills(visit.fills), &self)
			}
			if listsLabels {
				if hasOtherFills {
					for row in visit.forms.rows {
						bring(.label(row.label, form: row.form, fills: visit.fills), &self)
					}
				}
				visit.forms.forEachDifference(from: first.forms) { label, form in
					if form == nil || !hasOtherFills {
						bring(.label(label, form: form, fills: visit.fills), &self)
					}
				}
			}
			if visit.goesRoundNoLoop, !first.goesRoundNoLoop {
				bring(.routeRoundNoLoop, &self)
			}
			if visit.key != first.key {
				for cycle in first.key.cyclesAbove where !visit.key.cyclesAbove.contains(cycle) {
					bring(.absent(cycle), &self)
				}
				for cycle in first.key.fillCyclesAbove where !visit.key.fillCyclesAbove.contains(cycle) {
					bring(.absentFromFills(cycle), &self)
				}
			}
			for type in visit.typesOfLoopsThroughFills where !first.typesOfLoopsThroughFills.contains(type) {
				bring(.beneathLoop(type), &self)
			}
			return brought
		}

		private mutating func add(_ visit: Visit, of walk: inout SeamSiteWalk) -> Int {
			visits.append(visit)
			childVisits.append([:])
			let isInGraph = graph.scopes.indices.contains(visit.scope) && graph.scopes[visit.scope].key == visit.key
			childrenByVisit.append(isInGraph ? graph.scopes[visit.scope].children : children(of: visit, in: &walk))
			visitsByScope[visit.scope].append(visits.count - 1)
			if firstVisitByScope[visit.scope] < 0 {
				firstVisitByScope[visit.scope] = visits.count - 1
			}
			return visits.count - 1
		}

		/// The children of the scope `visit` visits that build a scope on its route, which a scope's first route may close.
		private mutating func children(of visit: Visit, in walk: inout SeamSiteWalk) -> [SeamRouteGraph.Child] {
			let isInSendableFunction = visit.step?.isInSendableFunction ?? false
			var children = [SeamRouteGraph.Child]()
			for (index, child) in walk.children(of: visit.key).enumerated() {
				guard let key = walk.keyEntered(by: child) else { continue }
				let scope = SeamRouteScope(key, isInSendableFunction: isInSendableFunction || child.step.opensSendableFunction)
				let number = numberByScope[scope] ?? firstVisitByScope.count
				if number == firstVisitByScope.count {
					numberByScope[scope] = number
					firstVisitByScope.append(-1)
					visitsByScope.append([])
				}
				children.append(SeamRouteGraph.Child(index: index, step: child.step, key: key, scope: number))
			}
			return children
		}

		/// Visits `scope` on its first route, where it has no visit yet, and on routes of `routes` that each bring what no visit
		/// before did, whichever brings the most such next, so that few visits bring everything.
		private mutating func visit(_ scope: Int, along routes: [Route], firstRoute: (Route) -> Bool, of walk: inout SeamSiteWalk) {
			GenerationWork.record(routes.count, by: .findingSeamWays)
			var candidates = [(visit: Visit, childIndex: Int)]()
			var first: (visit: Visit, childIndex: Int)?
			for route in routes {
				let arriving = arrival(at: scope, along: route)
				if first == nil, firstRoute(route) {
					first = arriving
				} else {
					candidates.append(arriving)
				}
			}
			if let first {
				_ = enter(first, of: &walk)
			}
			guard !candidates.isEmpty else { return }
			let firstVisit = visits[firstVisitByScope[scope]]
			// Taken out while it grows, so that it is changed in place.
			var broughtBefore = broughtByScope.removeValue(forKey: scope) ?? []
			// What each route not yet visited brings that no visit did, the route that brings the most visited next: a static order
			// visits several routes that each repeat most of another's forms.
			var brought = [[Int]]()
			// The labels beneath fills that no other route enters are this route's alone: they are only counted, and listed once
			// another route enters the same fills.
			var countsOfOwnLabels = [Int]()
			let routeCountsByFills = Dictionary(candidates.map { ($0.visit.fills, 1) }, uniquingKeysWith: +)
			for candidate in candidates {
				if let fillsReentered = fillsReenteredAlone(beneath: candidate.visit) {
					brought.append(broughtToCalls(entering: fillsReentered, unlike: firstVisit, by: candidate.visit, notIn: broughtBefore, in: walk))
					countsOfOwnLabels.append(0)
					continue
				}
				let fills = candidate.visit.fills
				if let earlier = visitsByFillsEnteredOnce[scope]?.removeValue(forKey: fills) {
					broughtBefore.formUnion(broughtUnlike(firstVisit, by: visits[earlier], notIn: []))
				}
				let isAlone = fills != firstVisit.fills && routeCountsByFills[fills] == 1 && !broughtBefore.contains(thingsBrought.number(of: .fills(fills)))
				brought.append(broughtUnlike(firstVisit, by: candidate.visit, notIn: broughtBefore, listsLabels: !isAlone))
				countsOfOwnLabels.append(isAlone ? candidate.visit.forms.labelCount(with: firstVisit.forms) : 0)
			}
			GenerationWork.record(candidates.reduce(firstVisit.forms.rows.count) { $0 + $1.visit.forms.rows.count }, by: .comparingFormsOfSeamWays)
			var routesByBrought = [Int: [Int]]()
			for (route, brought) in brought.enumerated() {
				for something in brought {
					routesByBrought[something, default: []].append(route)
				}
			}
			var newCounts = zip(brought, countsOfOwnLabels).map { $0.count + $1 }
			var routesByCount = [[Int]](repeating: [], count: (newCounts.max() ?? 0) + 1)
			for (route, count) in newCounts.enumerated() {
				routesByCount[count].append(route)
			}
			// Each thing brought is taken off the routes that bring it once, so the work follows what the routes bring. A route
			// that brings fewer new things by the time it is met waits among the routes that bring as many.
			for count in routesByCount.indices.reversed() where count > 0 {
				for route in routesByCount[count].sorted() {
					if newCounts[route] == count {
						let visit = enter(candidates[route], of: &walk)
						if countsOfOwnLabels[route] > 0 {
							visitsByFillsEnteredOnce[scope, default: [:]][candidates[route].visit.fills] = visit
						}
						for something in brought[route] {
							broughtBefore.insert(something)
							for other in routesByBrought.removeValue(forKey: something) ?? [] {
								newCounts[other] -= 1
							}
						}
					} else {
						routesByCount[newCounts[route]].append(route)
					}
				}
			}
			if !broughtBefore.isEmpty {
				broughtByScope[scope] = broughtBefore
			}
		}

		private mutating func enter(_ arriving: (visit: Visit, childIndex: Int), of walk: inout SeamSiteWalk) -> Int {
			let visit = add(arriving.visit, of: &walk)
			childVisits[arriving.visit.parent][arriving.childIndex] = visit
			return visit
		}

		private mutating func arrival(at scope: Int, along route: Route) -> (visit: Visit, childIndex: Int) {
			let parent = visits[route.parent]
			let child = route.child
			let step = child.step.step(after: parent.step)
			var fills = parent.fills
			if case let .fill(fill, _) = step.kind {
				fills = fillsOnRoutes.number(of: FillsOnRoute(above: fills, fill: fill))
			}
			let forms: FormsByLabel
			var typesOfLoopsThroughFills = parent.typesOfLoopsThroughFills
			if !leadsToSharedScope.indices.contains(scope) || leadsToSharedScope[scope] {
				let declarationsAbove = declarationsAbove(scopeOf: route.parent)
				forms = formsHandedOn(by: child.key.variant, after: step, fromScopeOf: route.parent, beneath: declarationsAbove)
				if let comingBack = loopsThroughFills(comingBackTo: child.key.variant), comingBack.isInSendableFunction || !comingBack.labelsBoundOnLoops.isSubset(of: comingBack.labelsBoundByType), typesOfLoopsThroughFills.insert(comingBack.type).inserted {
					labelsBoundOnLoopsByType[comingBack.type] = comingBack.labelsBoundOnLoops
				}
				GenerationWork.record(forms.rows.count + 1 + declarationsAbove.count + typesOfLoopsThroughFills.count, by: .comparingFormsOfSeamWays)
			} else {
				forms = FormsByLabel()
			}
			let loopType = cycleOfLoop(built: child.key)
			let goesRoundNoLoop = parent.goesRoundNoLoop && !(loopType.map { cyclesOnRoutes.contains($0, on: parent.builtLoopTypes) } ?? false)
			// A route that goes round a loop is never asked again.
			let builtLoopTypes = if let loopType, goesRoundNoLoop {
				cyclesOnRoutes.adding(loopType, to: parent.builtLoopTypes)
			} else {
				parent.builtLoopTypes
			}
			return (Visit(scope: scope, key: child.key, parent: route.parent, step: step, forms: forms, fills: fills, typesOfLoopsThroughFills: typesOfLoopsThroughFills, goesRoundNoLoop: goesRoundNoLoop, builtLoopTypes: builtLoopTypes), child.index)
		}

		/// The identity of the declaration of a loop that the scope of `key` builds. A fill's own scope builds none.
		private func cycleOfLoop(built key: SeamRouteKey) -> CycleID? {
			guard key.fillEdge < 0, !typesOfLoops.isEmpty else { return nil }
			let world = places.drafts.world
			let cycle = world.cycle(of: world.declaration(of: key.variant))
			return typesOfLoops.contains(cycle) ? cycle : nil
		}

		/// The loops through what fills another library type's place that come back to the declaration of `variant`.
		private mutating func loopsThroughFills(comingBackTo variant: VariantID) -> SeamLoopsThroughFills.ComingBack? {
			let world = places.drafts.world
			return reentryMemo.loopsThroughFills(comingBackTo: world.declaration(of: variant), from: world.declaration(of: graph.scopes[0].key.variant), in: world)
		}

		/// What the scope of `visit` builds, or `nil` for a fill's own scope, which builds nothing of the library's.
		private func declarationBuilt(byScopeOf visit: Int) -> DeclarationID? {
			let key = visits[visit].key
			return key.fillEdge < 0 ? places.drafts.world.declaration(of: key.variant) : nil
		}

		/// What the scopes above that of `visit` build on its route, outermost first, `nil` for a fill's own scope; empty in a
		/// tree no call closes a cycle in, since only a cycle's parameters and what it hands on read the route above.
		private func declarationsAbove(scopeOf visit: Int) -> [DeclarationID?] {
			guard places.variantCycleParameters != nil else { return [] }
			var declarations = [DeclarationID?]()
			var parent = visits[visit].parent
			while parent >= 0 {
				declarations.append(declarationBuilt(byScopeOf: parent))
				parent = visits[parent].parent
			}
			return declarations.reversed()
		}

		/// The forms the labels reach the scope of `variant` in after `step`, given those they reach the scope of `visit` in, which
		/// the step leaves: what that scope binds, then what a cycle that closes on the scope of `variant` hands on.
		/// `declarationsAbove` are those above the scope of `visit` (`declarationsAbove(scopeOf:)`).
		private mutating func formsHandedOn(by variant: VariantID, after step: SeamSiteWalkStep, fromScopeOf visit: Int, beneath declarationsAbove: [DeclarationID?]) -> FormsByLabel {
			var numbers = visits[visit].forms
			if let levels = places.levels(of: [step]) {
				let labelsTaken = cycleParameterLabelsTaken(byScopeOf: visit, beneath: declarationsAbove)
				for (position, level) in levels.enumerated() {
					if let function = places.places.levels[level].opensSendableFunction {
						let number = sendableFunctions.number(of: function)
						numbers.mapForms {
							var form = forms.values[Int($0)]
							form.sendableFunction = number
							form.isInFunctionBeneathReentry = true
							return Int32(forms.number(of: form))
						}
					}
					numbers.merge(formsBound(by: level, isFirst: position == 0, labelsTaken: labelsTaken, beneath: numbers))
				}
			}
			if let comingBack = loopsThroughFills(comingBackTo: variant), !comingBack.labelsBoundOnLoops.isEmpty {
				let type = typesComingBack.number(of: comingBack.type)
				for bound in comingBack.labelsBoundOnLoops where !comingBack.labelsBoundByType.contains(bound) {
					let label = Int32(labels.number(of: bound))
					var form = form(of: label, in: numbers)
					if form.reentryThroughFill == Form.none {
						form.reentryThroughFill = type
						numbers.set(Int32(forms.number(of: form)), for: label)
					}
				}
			}
			let declarationsBetween = places.declarationsBetween(closedOn: variant, beneath: declarationsAbove + [declarationBuilt(byScopeOf: visit)], memo: &reentryMemo)
			if !declarationsBetween.isEmpty {
				let world = places.drafts.world
				let closedOnType = world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable.concreteInstantiable
				for between in declarationsBetween {
					let label = Int32(labels.number(of: between.property.label))
					var form = form(of: label, in: numbers)
					if form.reentry == Form.none {
						form.reentry = reentries.number(of: Reentry(closedOnType: closedOnType, closedOnDeclaringDeclaration: step.declaringDeclaration, property: between.property, declaringType: between.declaringType, declarationLocation: between.declarationLocation, parameterTakingType: between.parameterTakingType, reenteringType: between.reenteringType))
						form.isInFunctionBeneathReentry = false
						numbers.set(Int32(forms.number(of: form)), for: label)
					}
				}
			}
			return numbers
		}

		/// The forms that `level` binds its labels in beneath `numbers`, in the order of the labels.
		private mutating func formsBound(by level: Int, isFirst: Bool, labelsTaken: Set<String>?, beneath numbers: FormsByLabel) -> [FormsByLabel.Row] {
			if let known = formsBoundByLevel[level] {
				return known
			}
			let bindingLevel = places.places.levels[level]
			let firstDeclaration = firstDeclarationByList[bindingLevel.declarationList]
			var dependsOnRoute = false
			var formsByLabel = [Int32: Int32]()
			for (index, bound) in declarations(ofList: bindingLevel.declarationList).enumerated() {
				dependsOnRoute = dependsOnRoute || bound.isCycleParameter || bound.hides
				if bound.isCycleParameter, isFirst, !bindingLevel.isMadeSendableByClosingCall, let labelsTaken, !labelsTaken.contains(bound.label) {
					continue
				}
				let label = Int32(labels.number(of: bound.label))
				let hidden = bound.hides ? formsByLabel[label].map { forms.values[Int($0)] } ?? form(of: label, in: numbers) : nil
				formsByLabel[label] = Int32(forms.number(of: Form(
					declaration: (firstDeclaration + index) * SeamSignature.Places.ChildFacts.Placement.allCases.count + bound.placement(in: bindingLevel).rawValue,
					hiddenDeclaration: hidden?.declaration ?? Form.none,
				)))
			}
			let bound = formsByLabel.map { FormsByLabel.Row(label: $0.key, form: $0.value) }.sorted { $0.label < $1.label }
			if !dependsOnRoute {
				formsBoundByLevel[level] = bound
			}
			return bound
		}

		/// The form that `numbers` holds for `label`, or that of a label nothing above declares.
		private func form(of label: Int32, in numbers: FormsByLabel) -> Form {
			numbers[label].map { forms.values[Int($0)] } ?? Form()
		}

		/// The labels the function of the scope of `visit` takes as cycle parameters at its place beneath `declarationsAbove`, or
		/// `nil` where no function takes one. A fill's own scope is told of the function that makes its call.
		private mutating func cycleParameterLabelsTaken(byScopeOf visit: Int, beneath declarationsAbove: [DeclarationID?]) -> Set<String>? {
			guard let variantCycleParameters = places.variantCycleParameters, !variantCycleParameters.parametersByVariant.isEmpty else { return nil }
			if let known = cycleParameterLabelsByVisit[visit] {
				return known
			} else {
				let route = (declarationsAbove + [declarationBuilt(byScopeOf: visit)]).compactMap(\.self)
				let labels = Set(variantCycleParameters.parameterLabels(atEndOf: route, in: places.drafts.world))
				cycleParameterLabelsByVisit[visit] = labels
				return labels
			}
		}

		private mutating func declarations(ofList list: Int) -> [ListedDeclaration] {
			if let listed = listedDeclarations[list] {
				return listed
			} else {
				let listed = places.places.declarationLists[list].map(ListedDeclaration.init)
				listedDeclarations[list] = listed
				return listed
			}
		}
	}
}

/// The labels that reach each scope on a visit in a form they reach it in on no visit before, in the order a walk makes the
/// visits: what a place in the scope holds of any other label, an earlier visit told.
struct SeamLabelsToldAnew {
	init(on ways: SeamSiteWays) {
		self.ways = ways
	}

	/// The labels told anew on `visit`, or `nil` for every label: on the first visit of the scope the walk makes, and where
	/// the route enters other fills than the first, which bind labels of their own around the place.
	mutating func labels(onVisit visit: Int) -> Set<String>? {
		if let known = labelsByVisit[visit] {
			return known
		} else {
			let labels = ways.isOnlyVisitOfItsScope(visit) ? nil : told[ways.scope(ofVisit: visit), default: SeamSiteWays.FormsTold()].labelsToldAnew(on: visit, of: ways)
			labelsByVisit[visit] = .some(labels)
			return labels
		}
	}

	private let ways: SeamSiteWays
	private var labelsByVisit = [Int: Set<String>?]()
	private var told = [Int: SeamSiteWays.FormsTold]()
}

/// The sets of cycle identities that the routes of one walk build. A longer route shares its set with the route it goes on
/// from but for one node per binary digit of an identity, so neither a look-up nor an addition follows the route's length:
/// each is a part of the walk's step down an edge (`GenerationWork.Step.findingSeamWays`).
private struct CyclesOnRoutes {
	/// A route's set: its topmost node, or `none`.
	typealias Route = Int32

	/// The route that builds none of them.
	static let none: Route = -1

	init(largest: CycleID) {
		digits = CycleID.bitWidth - largest.leadingZeroBitCount
	}

	func contains(_ cycle: CycleID, on route: Route) -> Bool {
		var node = route
		for digit in 0..<digits where node != Self.none {
			node = cycle >> digit & 1 == 0 ? nodes[Int(node)].zero : nodes[Int(node)].one
		}
		return node != Self.none
	}

	/// The set of `route` with `cycle` added.
	mutating func adding(_ cycle: CycleID, to route: Route) -> Route {
		let added = Route(nodes.count)
		var node = route
		for digit in 0..<digits {
			var copy = node == Self.none ? Node() : nodes[Int(node)]
			let next = Route(nodes.count + 1)
			if cycle >> digit & 1 == 0 {
				node = copy.zero
				copy.zero = next
			} else {
				node = copy.one
				copy.one = next
			}
			nodes.append(copy)
		}
		nodes.append(Node())
		return added
	}

	/// The identities whose next binary digit is 0, and those where it is 1.
	private struct Node {
		var zero = CyclesOnRoutes.none
		var one = CyclesOnRoutes.none
	}

	private var nodes = [Node]()
	/// How many binary digits, from the lowest, tell the identities apart.
	private let digits: Int
}
