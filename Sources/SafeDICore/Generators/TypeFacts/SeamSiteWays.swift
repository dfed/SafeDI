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

/// The scopes a walk of a seam's tree enters, each once however many routes lead to it: a route key, and whether a
/// `@Sendable` function encloses the scope. No scope is beneath itself, as the walk ends.
struct SeamRouteGraph {
	struct Scope {
		let key: SeamRouteKey
		let isInSendableFunction: Bool
		/// The edges to the scopes beneath it that the walk enters, in build order.
		var children = [Child]()
	}

	struct Child {
		/// The child's index among the key's children (`SeamSiteWalk.children(of:)`).
		let index: Int
		let step: SeamSiteWalkStep.OwnPart
		let scope: Int
	}

	/// In the order a walk that enters each scope once first reaches them, the root first.
	let scopes: [Scope]
	/// Each scope but the root by the scope and the child it is first reached through: the first of all its routes in the
	/// walk's order leads through them.
	let firstReachedThrough: [(scope: Int, child: Int)?]
	/// The scopes, each after every scope that leads to it.
	let fromTheRootDown: [Int]
	/// How many edges lead to each scope.
	let callerCounts: [Int]
}

/// The visits a walk makes of the scopes of a seam's tree: one for each scope on its first route, and one more on each route
/// that brings some label in a form no visit before it did.
struct SeamSiteWays {
	/// A visit of a scope, beneath the visit of the scope the route comes from.
	private struct Visit {
		let scope: Int
		let parent: Int
		let step: SeamSiteWalkStep?
		/// The form each label reaches the scope in, before the scope binds anything itself.
		let forms: [String: Form]
		/// The fills the route enters, by number.
		let fills: Int
	}

	/// How a label reaches a scope: its nearest declaration, what encloses the scope beneath it, and what a cycle hands on.
	/// Each a number of something told apart by its content (`Numbered`), `none` where there is none.
	private struct Form: Hashable {
		static let none = -1

		var declaration = none
		/// The innermost `@Sendable` function beneath the declaration.
		var sendableFunction = none
		/// The declaration the nearest one, a fill's field, hides.
		var hiddenDeclaration = none
		/// What the outermost cycle around the scope that hands the label on declares.
		var reentry = none
		/// Whether a `@Sendable` function encloses the scope beneath that cycle's function.
		var isInFunctionBeneathReentry = false
	}

	/// The declaration a level binds a label by, as far as a place beneath tells two apart: one bound before the next
	/// property is the same before every property, and one bound after it for the same reason is the same after every
	/// property. Which property that is, only an error's remedy names (`SeamSignature.Hole.joining(_:)`): told apart by it,
	/// each property of a type that leads to a shared scope would bring every label built after it in a form of its own.
	private struct BoundDeclaration: Hashable {
		let list: Int
		let declaration: Int
		/// Why the declaration is bound after the level's next property, or `nil` where it's bound before it.
		let reasonBoundLater: SeamSignature.Hole.UncarriedDeclaration.Reason?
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

		mutating func number(of value: Value) -> Int {
			if let number = numbers[value] {
				return number
			} else {
				numbers[value] = numbers.count
				return numbers.count - 1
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
			graph.scopes[scopeByVisit[visit]].children.first { $0.index == index }.map { .visitedBefore(firstVisit: firstVisitByScope[$0.scope]) }
		}
	}

	/// The scope `visit` visits, by its number in the graph.
	func scope(ofVisit visit: Int) -> Int {
		scopeByVisit[visit]
	}

	/// - Parameter places: The seam's place graph, whose levels say what each scope binds.
	init(of graph: SeamRouteGraph, in places: SeamAssembledPlaces) {
		self.graph = graph
		var builder = Builder(graph: graph, places: places)
		builder.visitEachScope()
		scopeByVisit = builder.visits.map(\.scope)
		childVisits = builder.childVisits
		firstVisitByScope = builder.firstVisitByScope
	}

	private let graph: SeamRouteGraph
	private let scopeByVisit: [Int]
	/// By visit, the visit of each child the walk enters from it, by the child's index.
	private let childVisits: [[Int: Int]]
	private let firstVisitByScope: [Int]

	private struct Builder {
		let graph: SeamRouteGraph
		let places: SeamAssembledPlaces
		var visits = [Visit]()
		var childVisits = [[Int: Int]]()
		var firstVisitByScope: [Int]
		private var visitsByScope: [[Int]]
		/// Whether several routes lead to a scope beneath each scope, itself included: only then are the forms its labels take
		/// on the way to it compared.
		private let leadsToSharedScope: [Bool]
		/// Whether several routes lead to each scope.
		private let isShared: [Bool]
		private var boundDeclarations = Numbered<BoundDeclaration>()
		private var sendableFunctions = Numbered<SeamSignature.Places.SendableFunctionOpened>()
		private var reentries = Numbered<Reentry>()
		private var fillsOnRoutes = Numbered<FillsOnRoute>()
		private var reentryMemo = SeamCycleReentryMemo()
		/// By level, what it binds: each label, its declaration's number and whether it is a cycle parameter or a fill's field
		/// that hides a declaration.
		private var boundByLevel = [Int: [(label: String, declaration: Int, isCycleParameter: Bool, hides: Bool)]]()

		init(graph: SeamRouteGraph, places: SeamAssembledPlaces) {
			self.graph = graph
			self.places = places
			firstVisitByScope = Array(repeating: -1, count: graph.scopes.count)
			visitsByScope = Array(repeating: [], count: graph.scopes.count)
			var isShared = graph.callerCounts.map { $0 > 1 }
			for scope in graph.fromTheRootDown where isShared[scope] {
				for child in graph.scopes[scope].children {
					isShared[child.scope] = true
				}
			}
			self.isShared = isShared
			var leadsToSharedScope = isShared
			for scope in graph.fromTheRootDown.reversed() where graph.scopes[scope].children.contains(where: { leadsToSharedScope[$0.scope] }) {
				leadsToSharedScope[scope] = true
			}
			self.leadsToSharedScope = leadsToSharedScope
		}

		/// Visits each scope once every scope that leads to it has its visits.
		mutating func visitEachScope() {
			// Each route to a scope through a visit of a scope that leads to it, by the scope it leads to.
			var routesByScope = [[(parent: Int, child: Int)]](repeating: [], count: graph.scopes.count)
			for scope in graph.fromTheRootDown {
				if let firstReachedThrough = graph.firstReachedThrough[scope] {
					visit(scope, along: routesByScope[scope], firstReachedThrough: firstReachedThrough)
				} else {
					firstVisitByScope[scope] = add(Visit(scope: scope, parent: -1, step: nil, forms: leadsToSharedScope[scope] ? formsHandedOn(by: scope, on: [], from: [:]) : [:], fills: Form.none))
				}
				for visit in visitsByScope[scope] {
					for (position, child) in graph.scopes[scope].children.enumerated() {
						routesByScope[child.scope].append((visit, position))
					}
				}
			}
		}

		private mutating func add(_ visit: Visit) -> Int {
			visits.append(visit)
			childVisits.append([:])
			visitsByScope[visit.scope].append(visits.count - 1)
			return visits.count - 1
		}

		/// Visits `scope` on its first route and on routes of `routes` that each bring labels in forms no visit before did,
		/// whichever brings the most such labels next, so that few visits bring every form.
		private mutating func visit(_ scope: Int, along routes: [(parent: Int, child: Int)], firstReachedThrough: (scope: Int, child: Int)) {
			GenerationWork.record(routes.count, by: .findingSeamWays)
			let firstParent = firstVisitByScope[firstReachedThrough.scope]
			var candidates = [(visit: Visit, childIndex: Int)]()
			var first: (visit: Visit, childIndex: Int)?
			for route in routes {
				let arriving = arrival(at: scope, along: route)
				if route.parent == firstParent, route.child == firstReachedThrough.child {
					first = arriving
				} else {
					candidates.append(arriving)
				}
			}
			guard let first else { return }
			firstVisitByScope[scope] = enter(first)
			guard !candidates.isEmpty else { return }
			struct BroughtForm: Hashable {
				let label: String
				let form: Form?
				let fills: Int
			}
			/// What `visit` brings that the first does not: with other fills around the scope, every label.
			func formsUnlikeTheFirst(of visit: Visit) -> [BroughtForm] {
				var brought = [BroughtForm]()
				let hasOtherFills = visit.fills != first.visit.fills
				if hasOtherFills {
					brought.append(BroughtForm(label: "", form: nil, fills: visit.fills))
				}
				for (label, form) in visit.forms where hasOtherFills || first.visit.forms[label] != form {
					brought.append(BroughtForm(label: label, form: form, fills: visit.fills))
				}
				for label in first.visit.forms.keys where visit.forms[label] == nil {
					brought.append(BroughtForm(label: label, form: nil, fills: visit.fills))
				}
				return brought
			}
			// What each route not yet visited brings that no visit did, the route that brings the most visited next: a static order
			// visits several routes that each repeat most of another's forms.
			var remaining = candidates.map { (candidate: $0, brings: Set(formsUnlikeTheFirst(of: $0.visit))) }
			remaining.removeAll { $0.brings.isEmpty }
			while let count = remaining.map(\.brings.count).max(), let next = remaining.firstIndex(where: { $0.brings.count == count }) {
				let (candidate, brought) = remaining.remove(at: next)
				_ = enter(candidate)
				for index in remaining.indices {
					remaining[index].brings.subtract(brought)
				}
				remaining.removeAll { $0.brings.isEmpty }
			}
		}

		private mutating func enter(_ arriving: (visit: Visit, childIndex: Int)) -> Int {
			let visit = add(arriving.visit)
			childVisits[arriving.visit.parent][arriving.childIndex] = visit
			return visit
		}

		private mutating func arrival(at scope: Int, along route: (parent: Int, child: Int)) -> (visit: Visit, childIndex: Int) {
			let parent = visits[route.parent]
			let child = graph.scopes[parent.scope].children[route.child]
			let step = child.step.step(after: parent.step)
			var fills = parent.fills
			if case let .fill(fill, _) = step.kind {
				fills = fillsOnRoutes.number(of: FillsOnRoute(above: fills, fill: fill))
			}
			let forms: [String: Form]
			if leadsToSharedScope[scope] {
				let route = steps(to: route.parent) + [step]
				forms = formsHandedOn(by: scope, on: route, from: parent.forms)
			} else {
				forms = [:]
			}
			return (Visit(scope: scope, parent: route.parent, step: step, forms: forms, fills: fills), child.index)
		}

		private func steps(to visit: Int) -> [SeamSiteWalkStep] {
			// Only a cycle's parameters and what it hands on read the route above.
			guard places.variantCycleParameters != nil else { return [] }
			var steps = [SeamSiteWalkStep]()
			var visited = visits[visit]
			while let step = visited.step {
				steps.append(step)
				visited = visits[visited.parent]
			}
			return steps.reversed()
		}

		/// The forms the labels reach `scope` in at the end of `route`, given those they reach the scope its last step leaves in:
		/// what that scope binds, then what a cycle that closes on `scope` hands on.
		private mutating func formsHandedOn(by scope: Int, on route: [SeamSiteWalkStep], from above: [String: Form]) -> [String: Form] {
			var forms = above
			if let step = route.last, let levels = places.levels(of: [step]) {
				let labelsTaken = cycleParameterLabelsTaken(atEndOf: route)
				for (position, level) in levels.enumerated() {
					if let function = places.places.levels[level].opensSendableFunction {
						let number = sendableFunctions.number(of: function)
						for label in forms.keys {
							forms[label]?.sendableFunction = number
							forms[label]?.isInFunctionBeneathReentry = true
						}
					}
					for bound in declarationsBound(byLevel: level) {
						if bound.isCycleParameter, position == 0, let labelsTaken, !labelsTaken.contains(bound.label) {
							continue
						}
						forms[bound.label] = Form(declaration: bound.declaration, hiddenDeclaration: bound.hides ? forms[bound.label]?.declaration ?? Form.none : Form.none)
					}
				}
			}
			guard places.variantCycleParameters != nil else { return forms }
			for closedOn in places.scopesClosedOn(along: route, endingAt: graph.scopes[scope].key.variant, memo: &reentryMemo) where closedOn.frame == route.count {
				for between in closedOn.declarationsBetween where forms[between.property.label, default: Form()].reentry == Form.none {
					forms[between.property.label, default: Form()].reentry = reentries.number(of: Reentry(closedOnType: closedOn.builtType, closedOnDeclaringDeclaration: closedOn.declaringDeclaration, property: between.property, declaringType: between.declaringType, declarationLocation: between.declarationLocation, parameterTakingType: between.parameterTakingType, reenteringType: between.reenteringType))
					forms[between.property.label]?.isInFunctionBeneathReentry = false
				}
			}
			return forms
		}

		/// The labels the function the last step of `route` leaves takes as cycle parameters at its place on the route, or `nil`
		/// where no function takes one.
		private func cycleParameterLabelsTaken(atEndOf route: [SeamSiteWalkStep]) -> Set<String>? {
			guard let variantCycleParameters = places.variantCycleParameters, !variantCycleParameters.parametersByVariant.isEmpty else { return nil }
			let world = places.drafts.world
			let declarations = route.compactMap { step -> DeclarationID? in
				if case .filled = step.kind {
					nil
				} else {
					world.declaration(of: step.level.variant)
				}
			}
			return Set(variantCycleParameters.parameterLabelsAtEachPlace(along: declarations, in: world).last ?? [])
		}

		private mutating func declarationsBound(byLevel level: Int) -> [(label: String, declaration: Int, isCycleParameter: Bool, hides: Bool)] {
			if let bound = boundByLevel[level] {
				return bound
			} else {
				let list = places.places.levels[level].declarationList
				let bound = places.places.declarations(ofLevel: level).enumerated().map { index, declaration in
					(
						label: declaration.field.property.label,
						declaration: boundDeclarations.number(of: BoundDeclaration(list: list, declaration: index, reasonBoundLater: declaration.isBoundBeforeNextProperty ? nil : declaration.reason)),
						isCycleParameter: declaration.isCycleParameter,
						hides: declaration.fillFieldHiding != nil,
					)
				}
				boundByLevel[level] = bound
				return bound
			}
		}
	}
}
