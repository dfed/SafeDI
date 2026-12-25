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

		/// The edge to the scope the key's child at `index` builds, or `nil` where the walk enters none. The edges stand in the
		/// order of the key's children, so a search in halves finds it.
		func child(at index: Int) -> Child? {
			var candidates = children[...]
			while candidates.count > 1 {
				let middle = candidates.startIndex + candidates.count / 2
				candidates = children[middle].index <= index ? candidates[middle...] : candidates[..<middle]
			}
			return candidates.first { $0.index == index }
		}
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
			graph.scopes[visits[visit].scope].child(at: index).map { .visitedBefore(firstVisit: firstVisitByScope[$0.scope]) }
		}
	}

	/// The scope `visit` visits, by its number in the graph.
	func scope(ofVisit visit: Int) -> Int {
		visits[visit].scope
	}

	/// Whether the walk visits the scope of `visit` on no other route.
	func isOnlyVisitOfItsScope(_ visit: Int) -> Bool {
		visitCountByScope[visits[visit].scope] == 1
	}

	/// The forms the labels reach one scope in on the visits looked at so far.
	struct FormsTold {
		/// The labels that reach the scope on `visit` in a form not looked at yet, or `nil` where it is the first visit, or
		/// enters other fills than that.
		mutating func labelsToldAnew(on visit: Int, of ways: SeamSiteWays) -> Set<String>? {
			let visit = ways.visits[visit]
			GenerationWork.record(visit.forms.count, by: .comparingFormsOfSeamWays)
			guard let first else {
				first = visit
				return nil
			}
			guard visit.fills == first.fills else { return nil }
			// Of two visits, no third asks what the second told.
			let isAskedAgain = ways.visitCountByScope[visit.scope] > 2
			var labels = Set<String>()
			for (label, form) in visit.forms where form != first.forms[label] && (!isAskedAgain || laterForms.insert(ToldForm(label: label, form: form)).inserted) {
				labels.insert(label)
			}
			for label in first.forms.keys where visit.forms[label] == nil && (!isAskedAgain || laterForms.insert(ToldForm(label: label, form: nil)).inserted) {
				labels.insert(label)
			}
			return labels
		}

		private struct ToldForm: Hashable {
			let label: String
			let form: Form?
		}

		private var first: Visit?
		/// The forms other than the first visit's.
		private var laterForms = Set<ToldForm>()
	}

	/// - Parameter places: The seam's place graph, whose levels say what each scope binds.
	init(of graph: SeamRouteGraph, in places: SeamAssembledPlaces) {
		self.graph = graph
		var builder = Builder(graph: graph, places: places)
		builder.visitEachScope()
		visits = builder.visits
		visitCountByScope = builder.visitsByScope.map(\.count)
		childVisits = builder.childVisits
		firstVisitByScope = builder.firstVisitByScope
	}

	private let graph: SeamRouteGraph
	private let visits: [Visit]
	private let visitCountByScope: [Int]
	/// By visit, the visit of each child the walk enters from it, by the child's index.
	private let childVisits: [[Int: Int]]
	private let firstVisitByScope: [Int]

	private struct Builder {
		let graph: SeamRouteGraph
		let places: SeamAssembledPlaces
		var visits = [Visit]()
		var childVisits = [[Int: Int]]()
		var firstVisitByScope: [Int]
		private(set) var visitsByScope: [[Int]]
		/// Whether several routes lead to a scope beneath each scope, itself included: only then are the forms its labels take
		/// on the way to it compared.
		private let leadsToSharedScope: [Bool]
		/// Whether several routes lead to each scope.
		private let isShared: [Bool]
		private var listedDeclarations = [Int: [ListedDeclaration]]()
		/// By list, the number of its first declaration among those of every list.
		private let firstDeclarationByList: [Int]
		private var sendableFunctions = Numbered<SeamSignature.Places.SendableFunctionOpened>()
		private var reentries = Numbered<Reentry>()
		private var fillsOnRoutes = Numbered<FillsOnRoute>()
		private var reentryMemo = SeamCycleReentryMemo()
		init(graph: SeamRouteGraph, places: SeamAssembledPlaces) {
			self.graph = graph
			self.places = places
			var declarationCount = 0
			firstDeclarationByList = places.places.declarationLists.map { list in
				defer { declarationCount += list.count }
				return declarationCount
			}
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
			let forms = candidates.map { formsUnlikeTheFirst(of: $0.visit) }
			GenerationWork.record(candidates.reduce(first.visit.forms.count) { $0 + $1.visit.forms.count }, by: .comparingFormsOfSeamWays)
			var routesByForm = [BroughtForm: [Int]]()
			for (route, forms) in forms.enumerated() {
				for form in forms {
					routesByForm[form, default: []].append(route)
				}
			}
			var newFormCounts = forms.map(\.count)
			var routesByCount = [[Int]](repeating: [], count: (newFormCounts.max() ?? 0) + 1)
			for (route, count) in newFormCounts.enumerated() {
				routesByCount[count].append(route)
			}
			// Each form is taken off the routes that bring it once, so the work follows the forms the routes bring. A route that
			// brings fewer new forms by the time it is met waits among the routes that bring as many.
			for count in routesByCount.indices.reversed() where count > 0 {
				for route in routesByCount[count].sorted() {
					if newFormCounts[route] == count {
						_ = enter(candidates[route])
						for form in forms[route] {
							for other in routesByForm.removeValue(forKey: form) ?? [] {
								newFormCounts[other] -= 1
							}
						}
					} else {
						routesByCount[newFormCounts[route]].append(route)
					}
				}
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
				GenerationWork.record(forms.count + route.count, by: .comparingFormsOfSeamWays)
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
					let bindingLevel = places.places.levels[level]
					let firstDeclaration = firstDeclarationByList[bindingLevel.declarationList]
					for (index, bound) in declarations(ofList: bindingLevel.declarationList).enumerated() {
						if bound.isCycleParameter, position == 0, let labelsTaken, !labelsTaken.contains(bound.label) {
							continue
						}
						forms[bound.label] = Form(
							declaration: (firstDeclaration + index) * SeamSignature.Places.ChildFacts.Placement.allCases.count + bound.placement(in: bindingLevel).rawValue,
							hiddenDeclaration: bound.hides ? forms[bound.label]?.declaration ?? Form.none : Form.none,
						)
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
