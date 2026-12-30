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
// A loop through what fills another library's place hands on what an earlier round was built with, so the walk goes down
// again, too, on a way beneath a type that such a loop comes back to, where no way before stood beneath it.
//
// The fills around a scope tell it more, but each of them alone: which labels the scopes from the fill down declare. So the
// walk goes down again on a way that brings one fill with something no way before told of that fill. Library types that open
// each other through what an app fills can stand above a scope in every order, and a way for each set or order of the fills
// would double, or worse, with each such type.
//
// A way goes on through no fill that a call above it took already. So what it told counts for another way only as far as it
// goes on where that one does.

/// A scope the walk enters, whichever types of a loop stand above it (`SeamRouteKey.cyclesAbove`).
struct SeamRouteScope: Hashable, Sendable {
	let variant: VariantID
	let fillEdge: Int32
	/// The fills taken above that a call of the scope's own would take again.
	let fillsTakenAbove: [SeamRouteKey.FillTaken]
	/// Whether a call above took a fill that a call beneath the scope would take again. What a later round tells of a place isn’t
	/// what the first tells, and the library builds its places as the first does.
	let isInLaterRoundOfFill: Bool
	/// Whether a `@Sendable` function encloses the scope.
	let isInSendableFunction: Bool

	init(_ key: SeamRouteKey, isInSendableFunction: Bool, ownFills: Set<TypeFactsTakenFill>) {
		variant = key.variant
		fillEdge = key.fillEdge
		fillsTakenAbove = key.fillsTakenAbove.filter { ownFills.contains($0.identity) }
		isInLaterRoundOfFill = !key.fillsTakenAbove.isEmpty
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
		/// The form each label reaches the scope in, before the scope binds anything itself.
		let forms: FormsByLabel
		/// The fills the route enters that something beneath them tells of, by number, or what of them the scope's calls into fills
		/// again tell (`FillsOnRoute`).
		let fills: Int32
		/// Each of those fills with what the route beneath it tells of it, by number (`FillAround`), the outermost first.
		let fillsAround: [Int32]
		/// How many fills the route enters.
		let fillCount: Int
		/// The types on the route, the scope's own among them, that a loop through what fills another library type's place comes
		/// back to where it can hand on something of an earlier round: a label that it binds anew and the type doesn't, or, inside a
		/// `@Sendable` function, `nil` for a place beneath. Which of the types has no level of its own for the loop's step is
		/// known only once the levels are, so each of them can tell a place beneath of labels that the others don't. By number.
		var typesOfLoopsThroughFills = Set<Int32>()
		/// Whether the route builds no declaration of a loop beneath itself. A step round a loop has no level of its own in the
		/// seam's enums (`SeamDeclarationGraph`), so only such a route is sure to name a place that they hold.
		let goesRoundNoLoop: Bool
		/// The declarations of loops that the route builds, this visit's included.
		let builtLoopTypes: CyclesOnRoutes.Route
	}

	/// How a label reaches a scope: what it reaches the scope from, and what encloses the scope beneath that. A step into a
	/// `@Sendable` function changes the form of every label alike, so those parts stand beside the number of the rest, and no
	/// label is looked up for them.
	private struct Form: Hashable {
		/// The number of the `Origin`.
		var origin: Int32
		/// The innermost `@Sendable` function beneath the declaration, by number.
		var sendableFunction = SeamSiteWays.none
		/// Whether a `@Sendable` function encloses the scope beneath the function of the cycle that hands the label on.
		var isInFunctionBeneathReentry = false

		/// - Parameter origin: The number of the `Origin`.
		init(origin: Int32) {
			self.origin = origin
		}

		/// The form of a label from `origin` in the functions that enclose the scope beneath `other`, where that is a form.
		init(origin: Int32, ofSameFunctionsAs other: Form?) {
			self.origin = origin
			if let other {
				sendableFunction = other.sendableFunction
				isInFunctionBeneathReentry = other.isInFunctionBeneathReentry
			}
		}
	}

	/// What a label reaches a scope from: its nearest declaration, and what a cycle hands on. Each a number of something told
	/// apart by its content (`Numbered`), `none` where there is none.
	private struct Origin: Hashable {
		/// The nearest declaration, as far as a place beneath tells two apart: one bound before the next property is the same
		/// before every property, and one bound after it for the same reason is the same after every property. Which property
		/// that is, only an error's remedy names (`SeamSignature.Hole.joining(_:)`): told apart by it, each property of a type
		/// that leads to a shared scope would bring every label built after it in a form of its own.
		var declaration = SeamSiteWays.none
		/// The declaration that the nearest one, a fill’s field, hides: where the field is bound from a parameter of the filled
		/// library type, or where some way to the filled place lacks it (`labelsSomeWayLacks(toPlaceFilledBy:)`). On a way without
		/// the field, a place beneath is without the value that a type above makes, which only an error tells: two routes to it
		/// are two, though the field is the same, where such a type stands above one of them alone.
		var hiddenDeclaration = SeamSiteWays.none
		/// What the outermost cycle around the scope that hands the label on declares.
		var reentry = SeamSiteWays.none
		/// The type nearest to the root, beneath the declaration, that a loop through what fills another library type's place comes
		/// back to with the label bound anew.
		var reentryThroughFill = SeamSiteWays.none
	}

	/// The number that stands for nothing.
	private static let none: Int32 = -1

	/// The forms that the labels reach a scope in, by the labels' numbers, in blocks of equally many numbers. A scope binds few of
	/// the labels that reach it, so the visits beneath a visit share its blocks but for those that hold what lies between. Were
	/// each visit to hold a list of its own, screens that all lead back to the hub that opens them would keep a list of all the
	/// labels for each pair of screens.
	private struct FormsByLabel: Hashable {
		/// How many labels have a form.
		private(set) var count = 0

		/// The form of `label`, or `nil` where it doesn't reach the scope.
		subscript(label: Int32) -> Form? {
			get {
				let (block, position) = Int(label).quotientAndRemainder(dividingBy: Block.size)
				return block < blocks.count ? blocks[block][position] : nil
			}
			set {
				// A block is copied where another visit holds it, so one is written to only where the form changes.
				guard let newValue else { return }
				let form = self[label]
				guard form != newValue else { return }
				let (block, position) = Int(label).quotientAndRemainder(dividingBy: Block.size)
				while blocks.count <= block {
					blocks.append(Block())
				}
				if form == nil {
					count += 1
				}
				blocks[block][position] = newValue
			}
		}

		mutating func enterSendableFunction(_ function: Int32) {
			for block in blocks.indices {
				for position in blocks[block].positions {
					guard var form = blocks[block][position], form.sendableFunction != function || !form.isInFunctionBeneathReentry else { continue }
					form.sendableFunction = function
					form.isInFunctionBeneathReentry = true
					blocks[block][position] = form
				}
			}
		}

		/// Takes the blocks that differ from those of `others` from `known` where it has equal ones, and adds the rest to it. The
		/// visits of a scope beneath many others write the same blocks, each on its own route.
		mutating func shareBlocks(unlike others: Self, among known: inout Set<Block>) {
			for block in blocks.indices where block >= others.blocks.count || !blocks[block].sharesStorage(with: others.blocks[block]) {
				let (isNew, shared) = known.insert(blocks[block])
				if isNew {
					GenerationWork.record(blocks[block].formCount, by: .keepingFormsOfSeamWays)
				} else {
					blocks[block] = shared
				}
			}
		}

		/// Calls `body` with each label that has another form here than in `first`, or with each label here where
		/// `tellsEveryLabel`, and with `nil` for each label that only `first` holds, in the order of the labels.
		func forEachDifference(from first: Self, tellsEveryLabel: Bool, _ body: (Int32, Form?) -> Void) {
			let empty = Block()
			for index in 0..<max(blocks.count, first.blocks.count) {
				let block = index < blocks.count ? blocks[index] : empty
				let firstBlock = index < first.blocks.count ? first.blocks[index] : empty
				// Two that share the block are equal without a look at its labels.
				guard tellsEveryLabel || block != firstBlock else { continue }
				for position in 0..<Block.size {
					let form = block[position]
					if form != firstBlock[position] || tellsEveryLabel && form != nil {
						body(Int32(index * Block.size + position), form)
					}
				}
			}
		}

		/// The forms of as many labels as stand in a row.
		struct Block: Hashable {
			static let size = 32

			var positions: Range<Int> {
				forms.indices
			}

			/// How many of the labels have a form.
			var formCount: Int {
				forms.count { $0 != nil }
			}

			subscript(position: Int) -> Form? {
				get {
					forms.isEmpty ? nil : forms[position]
				}
				set {
					if forms.isEmpty {
						forms = Array(repeating: nil, count: Self.size)
					}
					digest ^= Self.digest(of: forms[position], at: position) ^ Self.digest(of: newValue, at: position)
					forms[position] = newValue
				}
			}

			/// Whether the block and `other` hold one buffer, so that neither has to be read to tell that they are equal.
			func sharesStorage(with other: Self) -> Bool {
				forms.withUnsafeBufferPointer { own in other.forms.withUnsafeBufferPointer { own.baseAddress == $0.baseAddress } }
			}

			static func == (first: Self, second: Self) -> Bool {
				first.digest == second.digest && first.forms == second.forms
			}

			func hash(into hasher: inout Hasher) {
				hasher.combine(digest)
			}

			/// Empty where none of the labels has a form.
			private var forms = [Form?]()
			/// What the forms make together, kept up with each that changes: a visit changes few of a block’s forms, and to hash them
			/// all for each visit would cost more than to find them.
			private var digest: UInt64 = 0

			private static func digest(of form: Form?, at position: Int) -> UInt64 {
				guard let form else { return 0 }
				let functions = UInt64(UInt32(bitPattern: form.sendableFunction)) << 1 | (form.isInFunctionBeneathReentry ? 1 : 0)
				let product = (UInt64(UInt32(bitPattern: form.origin)) << 6 | UInt64(position)).multipliedFullWidth(by: 0x9E3779B97F4A7C15)
				let other = (functions ^ product.high ^ product.low).multipliedFullWidth(by: 0xD6E8FEB86659FD93)
				return other.high ^ other.low
			}
		}

		/// By the labels' numbers.
		private var blocks = [Block]()
	}

	/// What of a declaration a scope's levels bind a label by, read off the scope's list once: a scope has a level for each
	/// property that leads on, each with the same list.
	private struct ListedDeclaration {
		init(_ declaration: SeamSignature.Places.Declaration, label: Int32) {
			self.label = label
			isBoundBeforeNextProperty = declaration.isBoundBeforeNextProperty
			positionOutsideLoops = declaration.child.flatMap { $0.loop == nil ? $0.position : nil }
			isForBuildingSite = declaration.reason == .instantiatorBuildingSite
			isCycleParameter = declaration.isCycleParameter
			hides = declaration.fillFieldHiding != nil
		}

		let label: Int32
		let isCycleParameter: Bool
		/// Whether it is a fill’s field, bound from a parameter of the filled library type, that hides a declaration.
		let hides: Bool

		/// How `level` binds it before its next property. `child` is the declaration's child, which few levels need: held here, it would
		/// be counted with each read of the list.
		func placement(in level: SeamSignature.Places.Level, child: @autoclosure () -> SeamSignature.Places.ChildFacts?) -> SeamSignature.Places.ChildFacts.Placement {
			// As the child places itself, told without a look at the child: most stand before the next property and in no loop.
			if let positionOutsideLoops, let next = level.nextPosition, positionOutsideLoops < next {
				return .bound
			}
			let placement = if let next = level.nextPosition, let child = child() {
				child.placement(before: next, of: level)
			} else {
				isBoundBeforeNextProperty ? SeamSignature.Places.ChildFacts.Placement.bound : .laterAsDeclared
			}
			return placement == .laterAsDeclared && isForBuildingSite ? .instantiatorBuildingSite : placement
		}

		private let isBoundBeforeNextProperty: Bool
		/// The child's position among its scope's children, where it is in no loop of builders.
		private let positionOutsideLoops: Int?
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
		/// The values in the order of their numbers.
		private(set) var values = [Value]()

		mutating func number(of value: Value) -> Int32 {
			if let number = numbers[value] {
				return number
			} else {
				let number = Int32(values.count)
				numbers[value] = number
				values.append(value)
				return number
			}
		}

		private(set) var numbers = [Value: Int32]()
	}

	/// The fills on a route, as far as the walk tells two routes to one scope apart by them.
	private enum FillsOnRoute: Hashable {
		/// The fills of the route above, and the last one. Only fills that a scope beneath them can tell of
		/// (`SeamSiteWalk.isToldOfBeneathItsCall(_:along:reachedByCaller:)`): told apart by all of them, there would be as many routes to a scope as
		/// orders in which library types that open each other can stand above it.
		case entered(above: Int32, last: Int32)
		/// Around a scope that only enters fills again (`SeamSiteWalk.fillsOnlyEnteredAgain(byScopeOf:)`): for each of them, the
		/// fill it enters. Where a fill's calls enter all the fills beside it, there are as many routes to such a scope as pairs
		/// of fills, and no more than one of the two is told of.
		case enteredAgain([FillEnteredAgain])
	}

	/// A fill around a scope, with what the route from the fill to the scope tells of it.
	private struct FillAround: Hashable {
		/// The fill, the last of these fills (`FillsOnRoute`).
		let fills: Int32
		/// The fills that the calls above the fill took, as far as a scope beneath it passes them (`takenAbove(_:)`). What the calls
		/// inside the fill hide follows those of them that they can still take.
		let takenAbove: Int32
		/// Which scopes beneath the fill, down to this one, declare the labels: a `[TypeDeclaringLabel]`, by number.
		var declaredBeneath: Int32
		/// Whether a `@Sendable` function stands between the fill and the scope.
		var isLeftThroughSendableFunction: Bool
	}

	/// The type whose scope is the outermost beneath a fill that declares a label.
	fileprivate struct TypeDeclaringLabel: Hashable {
		let label: Int32
		/// Whether a fill inside the other declares the label only as something that the path to its place does not carry
		/// (`SeamSignature.Hole.uncarriedDeclarations`). What a scope further in binds of the label counts beside it.
		let isUncarried: Bool
		/// The type, by number.
		let type: Int32

		func precedes(_ other: Self) -> Bool {
			(label, isUncarried ? 1 : 0) < (other.label, other.isUncarried ? 1 : 0)
		}
	}

	/// A step from a scope with a fill around it.
	private struct FillAroundLeft: Hashable {
		let fillAround: Int32
		/// The declaration that the scope builds, or, beneath zero, the fill whose own scope it is.
		let scope: Int32
		let opensSendableFunction: Bool
	}

	/// What a call that enters a fill again tells of the fills on its route.
	private struct FillEnteredAgain: Hashable {
		/// The innermost fill on the route that the call enters, or `none`.
		let fill: Int32
		/// Whether a `@Sendable` function encloses the call beneath what the fill builds.
		let isInFunctionBeneathFill: Bool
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

	/// A number for the scope of `visit` with the fills that the calls above it took. Visits of one scope that differ in those lead
	/// to other places beneath it, so what one tells of a place says nothing of what another does.
	func scopeAndFillsTaken(ofVisit visit: Int) -> Int {
		scopesAndFillsTaken[visit]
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
			GenerationWork.record(visit.forms.count + visit.typesOfLoopsThroughFills.count, by: .comparingFormsOfSeamWays)
			// Of two visits, no third asks what the second told.
			let isAskedAgain = ways.visitCountByScope[visit.scope] > 2
			var labels = Set<String>()
			visit.forms.forEachDifference(from: first.forms, tellsEveryLabel: false) { label, form in
				if !isAskedAgain || laterForms.insert(ToldForm(label: label, form: form)).inserted {
					labels.insert(ways.labels[Int(label)])
				}
			}
			for type in visit.typesOfLoopsThroughFills where !first.typesOfLoopsThroughFills.contains(type) && (!isAskedAgain || laterTypesOfLoopsThroughFills.insert(type).inserted) {
				labels.formUnion(GenerationWork.taking(ways.labelsBoundOnLoopsByType[type, default: []], by: .comparingFormsOfSeamWays))
			}
			return labels
		}

		private struct ToldForm: Hashable {
			let label: Int32
			let form: Form?
		}

		private var first: Visit?
		/// The forms other than the first visit's.
		private var laterForms = Set<ToldForm>()
		private var laterTypesOfLoopsThroughFills = Set<Int32>()
	}

	/// The key whose subtree stands for that of a scope the walk builds with `key`: `key` where some visit has it, and else
	/// that of the visit of the scope that builds most nearly what `key` does, or `nil` where the walk visits no such scope.
	/// Readers that ask per type, not per route, read each scope as its visits build it.
	func keyVisited(for key: SeamRouteKey) -> SeamRouteKey? {
		guard !keysVisited.contains(key) else { return key }
		let visited = [false, true].flatMap { visitedKeysByScope[SeamRouteScope(key, isInSendableFunction: $0, ownFills: ownFillsByVariant[key.variant] ?? [])] ?? [] }
		GenerationWork.record(visited.count, by: .comparingFillsOfSeamWays)
		var kept = NumberedLabels()
		for keptByKey in key.kept {
			// What no visit keeps is missing in each of them alike.
			if let number = numberByKept[keptByKey] {
				kept.insert(number)
			}
		}
		// A visit that closes no loop `key` does not builds all that `key` does. What `key` closes and a visit doesn't comes second.
		let distances = visited.map { (missingInKey: $0.kept.count(notIn: kept), missingInVisit: kept.count(notIn: $0.kept)) }
		return visited.indices.min { distances[$0] < distances[$1] }.map { visited[$0].key }
	}

	/// - Parameter walk: The seam's walk, whose graph `graph` is.
	/// - Parameter places: The seam's place graph, whose levels say what each scope binds.
	init(of graph: SeamRouteGraph, walk: inout SeamSiteWalk, in places: SeamAssembledPlaces) {
		var builder = Builder(graph: graph, places: places, typesOfLoops: walk.cyclesBuiltAgain(in: graph), holdsCallPassingPlacesUp: walk.holdsCallPassingPlacesUp, ownFillsByVariant: walk.ownFillsByVariant, variantsOfTree: Array(walk.tree.variants))
		builder.visitEachScope(of: &walk)
		walk.reentryMemo = builder.reentryMemo
		visits = builder.visits
		visitCountByScope = builder.visitsByScope.map(\.count)
		labels = builder.labels.values
		labelsBoundOnLoopsByType = builder.labelsBoundOnLoopsByType
		childVisits = builder.childVisits
		childrenByVisit = builder.childrenByVisit
		firstVisitByScope = builder.firstVisitByScope
		ownFillsByVariant = walk.ownFillsByVariant
		keysVisited = Set(builder.visits.map(\.key))
		var numbered = Numbered<SeamRouteKey.Kept>()
		visitedKeysByScope = builder.numberByScope.mapValues { scope in
			builder.visitsByScope[scope].map { visit in
				let key = builder.visits[visit].key
				var kept = NumberedLabels()
				for keptByKey in key.kept {
					kept.insert(Int(numbered.number(of: keptByKey)))
				}
				return VisitedKey(key: key, kept: kept)
			}
		}
		numberByKept = numbered.numbers.mapValues(Int.init)
		var numberedScopes = Numbered<ScopeAndFillsTaken>()
		scopesAndFillsTaken = builder.visits.map { Int(numberedScopes.number(of: ScopeAndFillsTaken(scope: $0.scope, fillsTaken: $0.key.fillsTakenAbove))) }
	}

	private let visits: [Visit]
	private let visitCountByScope: [Int]
	/// By visit, what `scopeAndFillsTaken(ofVisit:)` answers.
	private let scopesAndFillsTaken: [Int]
	/// The labels by number.
	private let labels: [String]
	/// The labels bound on the loops through a fill that come back to each type (`Visit.typesOfLoopsThroughFills`).
	private let labelsBoundOnLoopsByType: [Int32: Set<String>]
	/// By visit, the visit of each child the walk enters from it, by the child's index.
	private let childVisits: [[Int: Int]]
	/// By visit, the children that build a scope the walk visits.
	private let childrenByVisit: [[SeamRouteGraph.Child]]
	private let firstVisitByScope: [Int]
	private let keysVisited: Set<SeamRouteKey>
	private let ownFillsByVariant: [VariantID: Set<TypeFactsTakenFill>]
	/// By scope, the key of each of its visits, in their order.
	private let visitedKeysByScope: [SeamRouteScope: [VisitedKey]]
	/// What the visits' keys keep, by number.
	private let numberByKept: [SeamRouteKey.Kept: Int]

	private struct ScopeAndFillsTaken: Hashable {
		let scope: Int
		let fillsTaken: [SeamRouteKey.FillTaken]
	}

	/// The key of the scope of a visit.
	private struct VisitedKey {
		let key: SeamRouteKey
		/// What it keeps, by number.
		let kept: NumberedLabels
	}

	private struct Builder {
		private let graph: SeamRouteGraph
		private let places: SeamAssembledPlaces
		private(set) var visits = [Visit]()
		private(set) var childVisits = [[Int: Int]]()
		private(set) var childrenByVisit = [[SeamRouteGraph.Child]]()
		/// By scope of the graph, the nearest scopes beneath it that read what a route brings, itself where it does: those with a
		/// place or with a call that enters a fill again. `nil` where a call beneath it does without leading to a place, and
		/// where there are more than are told apart. Empty until a visit asks.
		private var readersBeneath = [Set<Int>?]()
		/// By scope, the children that `childrenThatOnlyPassOnWhatOthersDo(of:in:)` found, once asked.
		private var childrenOnlyPassingOnByScope = [Int: [SeamRouteGraph.Child]]()
		/// By scope, what `labelsBoundAnew(onTheWayTo:from:)` found for the children that only pass on what others do.
		private var labelsBoundAnewByScope = [Int: Set<Int32>]()
		private(set) var firstVisitByScope: [Int]
		/// The graph's scopes, then those only a later visit's route builds.
		private(set) var numberByScope: [SeamRouteScope: Int]
		private(set) var visitsByScope: [[Int]]
		/// By scope and by what a visit of it told (`thingsTold`), the fills that the calls above every visit that told it took, by
		/// the number of their set (`setsOfFillsTaken`). Kept so that routes met later compare no earlier visit again.
		private var takenByToldByScope = [Int: [Int32: Int32]]()
		private var fillsTaken = Numbered<TypeFactsTakenFill>()
		/// Sets of fills, each fill by its number in `fillsTaken`.
		private var setsOfFillsTaken = Numbered<NumberedLabels>()
		/// By two of those sets, the set of the fills in both, once asked.
		private var fillsTakenInBoth = [RowPair: Int32]()
		/// What visits tell. Routes that each bring every value above a scope bring routes times values, so each thing is hashed by
		/// its content once and compared by its number from there on.
		private var thingsTold = Numbered<Told>()
		/// What the scopes above a scope that only enters fills again tell it, and by visit its number there, where one was asked for.
		private var toldFromAbove = Numbered<ToldFromAbove>()
		private var numberToldFromAboveByVisit = [Int: Int32]()
		/// Whether what the walk reads of a call into a fill again is only what the labels' forms and the fill entered tell: no
		/// call presents a place to the fills around it, and no function takes what a loop hands on.
		private let readsOnlyFillsEnteredAgain: Bool
		/// Whether a call of the seam's tree passes a place up, and so reads more of a route than its places do.
		private let holdsCallPassingPlacesUp: Bool
		/// What tells apart each fill that a variant's own call passes.
		private let ownFillsByVariant: [VariantID: Set<TypeFactsTakenFill>]
		/// Whether several routes lead to a scope beneath each scope, itself included: only then are the forms its labels take
		/// on the way to it compared.
		private let leadsToSharedScope: [Bool]
		/// The identities of the declarations a route can meet again beneath themselves.
		private let typesOfLoops: Set<CycleID>
		private var cyclesOnRoutes: CyclesOnRoutes
		private var listedDeclarations = [Int: [ListedDeclaration]]()
		/// By list, the number of its first declaration among those of every list.
		private let firstDeclarationByList: [Int]
		private var sendableFunctions = Numbered<SeamSignature.Places.SendableFunctionOpened>()
		private var reentries = Numbered<Reentry>()
		private var fillsOnRoutes = Numbered<FillsOnRoute>()
		/// By fill and the variant that makes its call, whether a scope beneath it can tell of it, once asked.
		private var isToldOfByFillAndCaller = [RowPair: Bool]()
		/// What the calls of each variant reach, once a fill of its calls needed it.
		private var reachedByCaller = [VariantID: SeamSiteWalk.ReachedBeneathCalls]()
		private var typesComingBack = Numbered<TypeDescription>()
		private(set) var reentryMemo = SeamCycleReentryMemo()
		private var loopsComingBack = [DeclarationID: LoopsComingBack?]()
		/// By fill, what `labelsSomeWayLacks(toPlaceFilledBy:)` found, once asked.
		private var labelsSomeWayLacksByFillLevel = [SeamPlacesLevelID: NumberedLabels]()
		private var fillsAround = Numbered<FillAround>()
		/// What `fillAround(_:after:)` found, once asked.
		private var fillAroundByStep = [FillAroundLeft: Int32]()
		/// By fill around a scope, what it tells there, by number (`toldOfFill(around:)`).
		private var toldByFillAround = [Int32: [Int32]]()
		/// What a fill around a call tells of a fill that the call enters again (`toldOfFill(around:where:)`), once asked.
		private var toldByFillAroundEntering = [RowPair: [Int32]]()
		/// By the key of a scope, the fills that its call enters again, where the seam's tree holds a call that passes a place up.
		private var fillsEnteredAgainByKey = [SeamRouteKey: [Int32]]()
		/// By scope, the fills around the routes to it whose facts were told already.
		private var fillsAroundByScope = [Int: Set<FillAroundAndTaken>]()
		/// What the scopes beneath a fill declare (`FillAround.declaredBeneath`), each in the order of the labels' numbers.
		private var typesDeclaringLabels = Numbered<[TypeDeclaringLabel]>()
		private var typesDeclaring = Numbered<TypeDescription>()
		/// By what a scope builds, and by the fill whose own scope it is, what `labelsDeclared(by:)` found, once asked.
		private var labelsDeclaredByDeclaration = [DeclarationID: [TypeDeclaringLabel]]()
		private var labelsDeclaredByFillLevel = [SeamPlacesLevelID: [TypeDeclaringLabel]]()
		/// What `labelsDeclaredOrBound()` found, once asked.
		private var knownLabelsDeclaredOrBound: [Int32]?
		/// The variants of the types that the seam's tree builds.
		private let variantsOfTree: [VariantID]
		private var origins = Numbered<Origin>()
		/// The blocks that the visits' forms share, each content once.
		private var blocksOfForms = Set<FormsByLabel.Block>()
		/// The number of the origin of each declaration that hides none, by the number it has there (`Origin.declaration`).
		private var originByDeclaration: [Int32]
		private(set) var labels = Numbered<String>()
		private(set) var labelsBoundOnLoopsByType = [Int32: Set<String>]()

		/// The loops through a fill that come back to a type, as far as the forms of labels tell of them.
		private struct LoopsComingBack {
			/// The type, by number.
			let type: Int32
			/// The labels that they bind and the type doesn't, by number.
			let labelsBoundAnew: [Int32]
			let labelsBoundOnLoops: Set<String>
			/// Whether they can hand on something of an earlier round (`Visit.typesOfLoopsThroughFills`).
			let canHandOn: Bool
		}

		/// By visit, the labels the function of its scope takes as cycle parameters there, once asked.
		private var cycleParameterLabelsByVisit = [Int: Set<String>]()

		/// - Parameter typesOfLoops: The identities of the declarations a route can build again beneath themselves
		///   (`SeamSiteWalk.cyclesBuiltAgain(in:)`).
		/// - Parameter holdsCallPassingPlacesUp: Whether a call of the seam's tree passes a place up.
		init(graph: SeamRouteGraph, places: SeamAssembledPlaces, typesOfLoops: Set<CycleID>, holdsCallPassingPlacesUp: Bool, ownFillsByVariant: [VariantID: Set<TypeFactsTakenFill>], variantsOfTree: [VariantID]) {
			self.graph = graph
			self.places = places
			var declarationCount = 0
			firstDeclarationByList = places.places.declarationLists.map { list in
				defer { declarationCount += list.count }
				return declarationCount
			}
			self.holdsCallPassingPlacesUp = holdsCallPassingPlacesUp
			self.ownFillsByVariant = ownFillsByVariant
			self.variantsOfTree = variantsOfTree
			readsOnlyFillsEnteredAgain = places.variantCycleParameters == nil && !holdsCallPassingPlacesUp
			originByDeclaration = Array(repeating: SeamSiteWays.none, count: declarationCount * SeamSignature.Places.ChildFacts.Placement.allCases.count)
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
			// Each route to a scope through a visit of a scope that leads to it, by how many fills it enters and by the scope. A route
			// beneath which no fill is missing stands beside those of the scope that it comes from.
			var routesByScope = [[[Route]]]()
			// By that count, the scopes with such routes met since they were last visited so, in the order of those routes.
			var scopesReached = [[Int]]()
			func follow(_ builder: Self, _ visit: Int, passingBy indicesPassedBy: Set<Int>, fromFillCount earliestFillCount: Int) {
				let above = builder.visits[visit]
				for child in builder.childrenByVisit[visit] where !indicesPassedBy.contains(child.index) {
					let isFill = if case .fill = child.step.kind {
						true
					} else {
						false
					}
					let fillCount = child.key.fillsTakenAbove.isEmpty ? earliestFillCount : above.fillCount + (isFill ? 1 : 0)
					while routesByScope.count <= fillCount {
						routesByScope.append([])
						scopesReached.append([])
					}
					while routesByScope[fillCount].count <= child.scope {
						routesByScope[fillCount].append([])
					}
					if routesByScope[fillCount][child.scope].isEmpty {
						scopesReached[fillCount].append(child.scope)
					}
					routesByScope[fillCount][child.scope].append(Route(parent: visit, child: child))
				}
			}
			for scope in graph.fromTheRootDown {
				let firstNewVisit = visits.count
				if let firstReachedThrough = graph.firstReachedThrough[scope] {
					let firstParent = firstVisitByScope[firstReachedThrough.scope]
					let child = childrenByVisit[firstParent].first { $0.index == graph.scopes[firstReachedThrough.scope].children[firstReachedThrough.child].index }
					visit(scope, along: child.map { [Route(parent: firstParent, child: $0)] } ?? [], firstRoute: { _ in true }, of: &walk)
				} else {
					let root = graph.scopes[scope]
					let builtLoopTypes = cycleOfLoop(built: root.key).map { cyclesOnRoutes.adding($0, to: CyclesOnRoutes.none) } ?? CyclesOnRoutes.none
					_ = add(Visit(scope: scope, key: root.key, parent: -1, step: nil, forms: FormsByLabel(), fills: SeamSiteWays.none, fillsAround: [], fillCount: 0, goesRoundNoLoop: true, builtLoopTypes: builtLoopTypes), of: &walk)
				}
				for visit in visits.indices[firstNewVisit...] {
					follow(self, visit, passingBy: indicesOfChildrenThatOnlyPassOnWhatOthersDo(on: visit, in: &walk), fromFillCount: 0)
				}
			}
			// A route goes on through no fill that a call above it took, so the routes that enter the fewest go on the furthest: visited
			// first, they leave the least to the others. Where none is missing beneath them, a scope is visited once every scope that
			// leads to it has its visits, so that all its routes are compared together.
			var fillCount = 0
			while fillCount < scopesReached.count {
				func visitReached(_ scope: Int, _ builder: inout Self, _ walk: inout SeamSiteWalk) {
					// A scope’s first visit went down its first route already.
					let routes = routesByScope[fillCount][scope].filter { builder.childVisits[$0.parent][$0.child.index] == nil }
					routesByScope[fillCount][scope] = []
					let firstNewVisit = builder.visits.count
					let isNew = builder.firstVisitByScope[scope] < 0
					builder.visit(scope, along: routes, firstRoute: { _ in isNew }, of: &walk)
					for visit in builder.visits.indices[firstNewVisit...] {
						follow(builder, visit, passingBy: builder.indicesOfChildrenThatOnlyPassOnWhatOthersDo(on: visit, in: &walk), fromFillCount: fillCount)
					}
				}
				for scope in graph.fromTheRootDown where scope < routesByScope[fillCount].count && !routesByScope[fillCount][scope].isEmpty {
					visitReached(scope, &self, &walk)
				}
				var next = 0
				while next < scopesReached[fillCount].count {
					let scope = scopesReached[fillCount][next]
					next += 1
					if !routesByScope[fillCount][scope].isEmpty {
						visitReached(scope, &self, &walk)
					}
				}
				fillCount += 1
			}
		}

		/// What a visit tells a scope beneath it that only enters fills again, but for the fills.
		private struct ToldFromAbove: Hashable {
			let variant: VariantID
			let fillEdge: Int32
			let isInSendableFunction: Bool
			let forms: FormsByLabel
			let typesOfLoopsThroughFills: Set<Int32>
		}

		/// A route to a scope that only enters fills again, as far as its visit tells it from another.
		private struct RouteEnteringAgain: Hashable {
			let toldFromAbove: Int32
			let childIndex: Int
			/// The position of the scope's key among those that the routes bring.
			let key: Int
			let fills: Int32
		}

		private mutating func numberToldFromAbove(onVisit visit: Int) -> Int32 {
			if let known = numberToldFromAboveByVisit[visit] {
				return known
			} else {
				let above = visits[visit]
				let number = toldFromAbove.number(of: ToldFromAbove(variant: above.key.variant, fillEdge: above.key.fillEdge, isInSendableFunction: above.step?.isInSendableFunction ?? false, forms: above.forms, typesOfLoopsThroughFills: above.typesOfLoopsThroughFills))
				GenerationWork.record(above.forms.count, by: .comparingFormsOfSeamWays)
				numberToldFromAboveByVisit[visit] = number
				return number
			}
		}

		/// What the calls that enter `reusedFills` again at the end of `route` tell of the fills on it, by number.
		private mutating func fillsEnteredAgain(_ reusedFills: [Int32], along route: Route, firstFillBuildingTheSame: TypeFactsTreeColumn<Int32>) -> Int32 {
			var stepsRead = 0
			let entered = reusedFills.map { reusedFill in
				// From the call up. What the fill itself builds, one step beneath it, stands inside the function the fill opens.
				var isInFunction = false
				var opensFunctionOneStepBeneath = route.child.step.opensSendableFunction
				var visited = visits[route.parent]
				while let step = visited.step {
					stepsRead += 1
					if case let .fill(fill, _) = step.kind, fill >= 0, firstFillBuildingTheSame[Int(fill)] == firstFillBuildingTheSame[Int(reusedFill)] {
						return FillEnteredAgain(fill: fill, isInFunctionBeneathFill: isInFunction)
					}
					isInFunction = isInFunction || opensFunctionOneStepBeneath
					opensFunctionOneStepBeneath = step.opensSendableFunction
					visited = visits[visited.parent]
				}
				return FillEnteredAgain(fill: SeamSiteWays.none, isInFunctionBeneathFill: false)
			}
			GenerationWork.record(stepsRead, by: .comparingFormsOfSeamWays)
			return fillsOnRoutes.number(of: .enteredAgain(entered))
		}

		/// A route to the scope `child` builds, through the visit `parent`.
		private struct Route {
			let parent: Int
			let child: SeamRouteGraph.Child
		}

		/// Something a visit of a scope tells the places beneath it.
		private enum Told: Hashable {
			/// A label reaches the scope in a form.
			case label(Int32, form: Form?)
			/// A fill stands around the scope.
			case fill(Int32)
			/// The type of the outermost scope beneath a fill that declares a label.
			case labelDeclaredBeneath(TypeDeclaringLabel, fill: Int32)
			/// No scope beneath a fill declares a label.
			case labelNotDeclaredBeneath(Int32, fill: Int32, isLeftThroughSendableFunction: Bool)
			/// A call on the route enters a fill again.
			case enteredAgain(FillEnteredAgain)
			/// The scope's call enters a fill again beneath something else that a fill of the same call tells, by number.
			case toldToFillEnteredAgain(Int32, fill: Int32)
			/// No call above the scope took a fill that one above the scope's first visit took.
			case fillNotTaken(TypeFactsTakenFill)
			/// A call above the scope took a fill with another variant than on its first visit.
			case taken(SeamRouteKey.FillTaken)
			/// A type of a loop doesn't stand above the scope.
			case absent(CycleID)
			/// A type of a loop doesn't stand above the fills around the scope.
			case absentFromFills(CycleID)
			/// A loop through a fill comes back to a type above the scope.
			case beneathLoop(Int32)
			/// The route goes round no loop.
			case routeRoundNoLoop
		}

		/// Up to how many scopes beneath a scope that read a route are told apart.
		private static let mostReadersBeneath = 8

		/// Up to how many children that only pass on what others do each visit of a scope goes down to.
		private static let mostChildrenFollowedOnEachVisit = 4

		/// The indices of the children of the scope of `visit` that no route needs to go through on this visit. Many types that a
		/// loop through a fill comes back to each make a visit of a scope that opens all of them, so a route from each such visit
		/// to each such type would be one route for each pair. Where a visit differs from the scope's first only in the types that
		/// loops come back to, and in labels that the scope binds anew, a child without anything of its own that reads a route
		/// just passes those types on, and one child that leads to a reader tells it of them.
		private mutating func indicesOfChildrenThatOnlyPassOnWhatOthersDo(on visit: Int, in walk: inout SeamSiteWalk) -> Set<Int> {
			let later = visits[visit]
			let scope = later.scope
			let firstVisit = firstVisitByScope[scope]
			guard visit != firstVisit, !holdsCallPassingPlacesUp, !later.goesRoundNoLoop, graph.scopes.indices.contains(scope), graph.scopes[scope].key == later.key else { return [] }
			let first = visits[firstVisit]
			guard later.fills == first.fills else { return [] }
			let children = childrenThatOnlyPassOnWhatOthersDo(of: scope, in: &walk)
			guard !children.isEmpty else { return [] }
			var labelsUnlike = Set<Int32>()
			later.forms.forEachDifference(from: first.forms, tellsEveryLabel: false) { label, _ in labelsUnlike.insert(label) }
			GenerationWork.record(later.forms.count + children.count, by: .comparingFormsOfSeamWays)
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
					let labelsOfList = Set(declarations(ofList: list).filter { !$0.isCycleParameter && !$0.hides }.map(\.label))
					labelsBound = labelsBound?.intersection(labelsOfList) ?? labelsOfList
				}
				labelsBoundAnewByScope[visit.scope] = labelsBound
				return labelsBound ?? []
			}
		}

		/// Finds the scopes beneath each scope that read what a route brings (`readersBeneath`).
		private mutating func findReadersBeneath(in walk: inout SeamSiteWalk) {
			readersBeneath = Array(repeating: nil, count: graph.scopes.count)
			var leadsToPlace = [Bool](repeating: false, count: graph.scopes.count)
			var stepCount = 0
			for scope in graph.fromTheRootDown.reversed() {
				let key = graph.scopes[scope].key
				let children = graph.scopes[scope].children
				stepCount += 1 + children.count
				let holdsPlace = walk.children(of: key).contains(where: \.isHole)
				let entersFillAgain = !walk.reenteredFills(of: key).isEmpty
				leadsToPlace[scope] = holdsPlace || children.contains { leadsToPlace[$0.scope] }
				if !leadsToPlace[scope] {
					readersBeneath[scope] = !entersFillAgain && children.allSatisfy { readersBeneath[$0.scope]?.isEmpty == true } ? [] : nil
				} else if key.fillEdge >= 0 || entersFillAgain || holdsPlace {
					readersBeneath[scope] = [scope]
				} else {
					var readers: Set<Int>? = []
					for child in children {
						readers = readersBeneath[child.scope].flatMap { beneath in readers.map { $0.union(beneath) } }.flatMap { $0.count <= Self.mostReadersBeneath ? $0 : nil }
					}
					readersBeneath[scope] = readers
				}
			}
			GenerationWork.record(stepCount, by: .findingScopesOnSeveralRoutes)
		}

		/// What `visit` tells, by number: everything where `tellsAll`, else only what `first`, the scope's first visit, doesn't tell.
		/// Of a fill around the scope that `fillsAroundBefore` holds with the fills `taken` above, nothing. Beside each, the fills that
		/// it is told beneath: those above the scope, and of a fill around it, those above that fill too.
		private mutating func toldUnlike(_ first: Visit, by visit: Visit, tellsAll: Bool, unlessToldBy fillsAroundBefore: Set<FillAroundAndTaken>, taken: Int32) -> [ToldBeneath] {
			var toldOfFills = [ToldBeneath]()
			for around in fillsAroundTelling(on: visit, taken: taken) where !fillsAroundBefore.contains(around) {
				let takenAboveFill = takenByEither(taken, fillsAround.values[Int(around.fillAround)].takenAbove)
				let numbers = if let fillEnteredAgain = around.fillEnteredAgain {
					toldOfFill(around: around.fillAround, where: fillEnteredAgain)
				} else {
					toldOfFill(around: around.fillAround)
				}
				toldOfFills += numbers.map { ToldBeneath(told: $0, taken: takenAboveFill) }
			}
			var told = [Int32]()
			visit.forms.forEachDifference(from: first.forms, tellsEveryLabel: tellsAll) { label, form in
				told.append(thingsTold.number(of: .label(label, form: form)))
			}
			if visit.goesRoundNoLoop, tellsAll || !first.goesRoundNoLoop {
				told.append(thingsTold.number(of: .routeRoundNoLoop))
			}
			if visit.key != first.key {
				for cycle in first.key.cyclesAbove where !visit.key.cyclesAbove.contains(cycle) {
					told.append(thingsTold.number(of: .absent(cycle)))
				}
				for cycle in first.key.fillCyclesAbove where !visit.key.fillCyclesAbove.contains(cycle) {
					told.append(thingsTold.number(of: .absentFromFills(cycle)))
				}
				let identitiesTaken = Set(visit.key.fillsTakenAbove.map(\.identity))
				for taken in first.key.fillsTakenAbove where !identitiesTaken.contains(taken.identity) {
					told.append(thingsTold.number(of: .fillNotTaken(taken.identity)))
				}
				let takenFirst = Set(first.key.fillsTakenAbove)
				for taken in visit.key.fillsTakenAbove where !takenFirst.contains(taken) {
					told.append(thingsTold.number(of: .taken(taken)))
				}
			}
			for type in visit.typesOfLoopsThroughFills where tellsAll || !first.typesOfLoopsThroughFills.contains(type) {
				told.append(thingsTold.number(of: .beneathLoop(type)))
			}
			return toldOfFills + told.map { ToldBeneath(told: $0, taken: taken) }
		}

		/// Something a visit tells, by number, and the set of the fills that it is told beneath.
		private struct ToldBeneath {
			let told: Int32
			let taken: Int32
		}

		/// The fills that the calls above the scope of `key` took, as far as a scope beneath it passes them, as a set by number.
		private mutating func takenAbove(_ key: SeamRouteKey) -> Int32 {
			var taken = NumberedLabels()
			for fill in key.fillsTakenAbove {
				taken.insert(Int(fillsTaken.number(of: fill.identity)))
			}
			return setsOfFillsTaken.number(of: taken)
		}

		/// How many fills of the set `first` the set `second` lacks.
		private func countTaken(_ first: Int32, notIn second: Int32) -> Int {
			first == second ? 0 : setsOfFillsTaken.values[Int(first)].count(notIn: setsOfFillsTaken.values[Int(second)])
		}

		/// The set of the fills that either set holds.
		private mutating func takenByEither(_ first: Int32, _ second: Int32) -> Int32 {
			guard first != second else { return first }
			var either = setsOfFillsTaken.values[Int(first)]
			either.formUnion(setsOfFillsTaken.values[Int(second)])
			return setsOfFillsTaken.number(of: either)
		}

		/// The set of the fills that both sets hold.
		private mutating func takenBoth(_ first: Int32, _ second: Int32) -> Int32 {
			guard first != second else { return first }
			let asked = RowPair(first: min(first, second), second: max(first, second))
			if let known = fillsTakenInBoth[asked] {
				return known
			} else {
				let one = setsOfFillsTaken.values[Int(first)]
				let both = setsOfFillsTaken.number(of: one.subtracting(one.subtracting(setsOfFillsTaken.values[Int(second)])))
				fillsTakenInBoth[asked] = both
				return both
			}
		}

		/// A fill around a scope, and the set of the fills that the calls above the scope took.
		private struct FillAroundAndTaken: Hashable {
			let fillAround: Int32
			/// The fill that the scope's call enters again of the call that passes the fill around it, or `nil` for the fill alone.
			let fillEnteredAgain: Int32?
			let taken: Int32
		}

		/// The fills around the scope of `visit`, each alone, and, where its call enters a fill again, the last fill of that fill's
		/// call with it: the call hides from the fill it enters what the scopes beneath the last one declare.
		private func fillsAroundTelling(on visit: Visit, taken: Int32) -> [FillAroundAndTaken] {
			let entered = (fillsEnteredAgainByKey[visit.key] ?? []).compactMap { fill in
				fillsAround(ofCallsPassing: [FillEnteredAgain(fill: fill, isInFunctionBeneathFill: false)], among: visit.fillsAround).last.map { FillAroundAndTaken(fillAround: $0, fillEnteredAgain: fill, taken: taken) }
			}
			return visit.fillsAround.map { FillAroundAndTaken(fillAround: $0, fillEnteredAgain: nil, taken: taken) } + entered
		}

		/// What each fill around a visit tells there, of that fill alone, never of the fills of a route together, by number. Told once
		/// for each `FillAround`.
		private mutating func toldOfFill(around fillAround: Int32) -> [Int32] {
			if let known = toldByFillAround[fillAround] {
				return known
			} else {
				let around = fillsAround.values[Int(fillAround)]
				var told = [Told]()
				switch fillsOnRoutes.values[Int(around.fills)] {
				case let .entered(_, last):
					told.append(.fill(last))
					// Of a label that a scope beneath the fill declares, the fill hides what that scope declares. Of one that none does it
					// hides nothing, and what stands above the fill reaches the scope.
					let declared = typesDeclaringLabels.values[Int(around.declaredBeneath)]
					told += declared.map { .labelDeclaredBeneath($0, fill: last) }
					var position = 0
					for label in labelsDeclaredOrBound() {
						while position < declared.count, declared[position].label < label {
							position += 1
						}
						if position == declared.count || declared[position].label != label || declared[position].isUncarried {
							told.append(.labelNotDeclaredBeneath(label, fill: last, isLeftThroughSendableFunction: false))
							if around.isLeftThroughSendableFunction {
								told.append(.labelNotDeclaredBeneath(label, fill: last, isLeftThroughSendableFunction: true))
							}
						}
					}
				case let .enteredAgain(entered):
					told = entered.map(Told.enteredAgain)
				}
				GenerationWork.record(told.count, by: .comparingFillsOfSeamWays)
				let numbers = told.map { thingsTold.number(of: $0) }
				toldByFillAround[fillAround] = numbers
				return numbers
			}
		}

		/// What a fill around a visit tells of `fill`, which the visit's call enters again: which scope beneath the first declares each
		/// label, as the call hides those from `fill`.
		private mutating func toldOfFill(around fillAround: Int32, where fill: Int32) -> [Int32] {
			let asked = RowPair(first: fillAround, second: fill)
			if let known = toldByFillAroundEntering[asked] {
				return known
			} else {
				let around = fillsAround.values[Int(fillAround)]
				var numbers = [Int32]()
				if case let .entered(_, last) = fillsOnRoutes.values[Int(around.fills)] {
					let told = [Told.fill(last)] + typesDeclaringLabels.values[Int(around.declaredBeneath)].map { .labelDeclaredBeneath($0, fill: last) }
					GenerationWork.record(told.count, by: .comparingFillsOfSeamWays)
					for something in told {
						let number = thingsTold.number(of: something)
						numbers.append(thingsTold.number(of: .toldToFillEnteredAgain(number, fill: fill)))
					}
				}
				toldByFillAroundEntering[asked] = numbers
				return numbers
			}
		}

		/// The fills around the scope that `step` enters from the scope of `parent`, by number, on a route whose fills are `fills`.
		private mutating func fillsAround(after step: SeamSiteWalkStep, to key: SeamRouteKey, from parent: Visit, fills: Int32) -> [Int32] {
			guard fills >= 0 else { return [] }
			GenerationWork.record(parent.fillsAround.count + 1, by: .comparingFillsOfSeamWays)
			guard fills == parent.fills else {
				let around = switch fillsOnRoutes.values[Int(fills)] {
				case .entered:
					parent.fillsAround.map { fillAround($0, after: step) }
				case let .enteredAgain(entered):
					// The call hides from what it enters again what the scopes beneath the last fill of that fill's call declare.
					fillsAround(ofCallsPassing: entered, among: parent.fillsAround).map { fillAround($0, after: step) }
				}
				return around + [fillsAround.number(of: FillAround(
					fills: fills,
					takenAbove: takenAbove(key),
					declaredBeneath: typesDeclaringLabels.number(of: []),
					isLeftThroughSendableFunction: step.opensSendableFunction,
				))]
			}
			return parent.fillsAround.map { fillAround($0, after: step) }
		}

		/// Those of `fillsAround` that a call passes that also passes one of `entered`.
		private func fillsAround(ofCallsPassing entered: [FillEnteredAgain], among fillsAroundScope: [Int32]) -> [Int32] {
			func call(passing fill: Int32) -> DeclarationID {
				let world = places.drafts.world
				return DeclarationID(TypeFactsGraph.source(ofEdge: Int(world.fills[Int(fill)].edge), in: world.graph))
			}
			let calls = Set(entered.filter { $0.fill >= 0 }.map { call(passing: $0.fill) })
			return fillsAroundScope.filter { fillAround in
				if case let .entered(_, last) = fillsOnRoutes.values[Int(fillsAround.values[Int(fillAround)].fills)], last >= 0 {
					calls.contains(call(passing: last))
				} else {
					false
				}
			}
		}

		/// `fillAround`, a fill around a scope, as it stands around the scope that `step` enters from there.
		private mutating func fillAround(_ fillAround: Int32, after step: SeamSiteWalkStep) -> Int32 {
			let scope: Int32 = if case let .fill(fill, _) = step.kind {
				-1 - fill
			} else {
				Int32(places.drafts.world.declaration(of: step.callee))
			}
			let asked = FillAroundLeft(fillAround: fillAround, scope: scope, opensSendableFunction: step.opensSendableFunction)
			if let known = fillAroundByStep[asked] {
				return known
			} else {
				var around = fillsAround.values[Int(fillAround)]
				around.isLeftThroughSendableFunction = around.isLeftThroughSendableFunction || step.opensSendableFunction
				around.declaredBeneath = typesDeclaringLabels.number(of: typesDeclaringLabels.values[Int(around.declaredBeneath)].adding(labelsDeclared(by: step)))
				GenerationWork.record(typesDeclaringLabels.values[Int(around.declaredBeneath)].count, by: .comparingFillsOfSeamWays)
				let number = fillsAround.number(of: around)
				fillAroundByStep[asked] = number
				return number
			}
		}

		/// The labels that some scope of the seam's tree declares or some level binds, by number, in ascending order.
		private mutating func labelsDeclaredOrBound() -> [Int32] {
			if let knownLabelsDeclaredOrBound {
				return knownLabelsDeclaredOrBound
			} else {
				for list in places.places.declarationLists.indices {
					_ = declarations(ofList: list)
				}
				for variant in variantsOfTree {
					_ = labelsDeclared(byScopeOf: places.drafts.world.declaration(of: variant))
				}
				let found = labels.values.indices.map(Int32.init)
				knownLabelsDeclaredOrBound = found
				return found
			}
		}

		/// The labels that the scope which `step` enters declares, in the order of their numbers, with the type that declares each.
		private mutating func labelsDeclared(by step: SeamSiteWalkStep) -> [TypeDeclaringLabel] {
			let world = places.drafts.world
			switch step.kind {
			case .fill:
				if let known = labelsDeclaredByFillLevel[step.level] {
					return known
				} else {
					let declaration = world.declaration(of: step.level.variant)
					var typeByLabel = [Int32: Int32]()
					// What the path to the place doesn’t carry.
					var typeByLabelUncarried = [Int32: Int32]()
					if let hole = world.graph.nodes[Int(declaration)].scope.hole(ofFillBeforeLast: world.edges(from: declaration).count - 1 - Int(step.level.edge)) {
						for property in ScopeGenerator.propertiesBeingBuilt(byFillOf: hole) {
							typeByLabel[labels.number(of: property.label)] = typesDeclaring.number(of: hole.ownerType)
						}
						for field in hole.fields where !field.isDeferredParameter {
							typeByLabel[labels.number(of: field.property.label)] = typesDeclaring.number(of: field.declaringType)
						}
						for uncarried in hole.uncarriedDeclarations {
							let label = labels.number(of: uncarried.property.label)
							if typeByLabelUncarried[label] == nil {
								typeByLabelUncarried[label] = typesDeclaring.number(of: uncarried.declaringType)
							}
						}
					}
					let sorted = (typeByLabel.map { TypeDeclaringLabel(label: $0, isUncarried: false, type: $1) } + typeByLabelUncarried.map { TypeDeclaringLabel(label: $0, isUncarried: true, type: $1) }).sorted { $0.precedes($1) }
					labelsDeclaredByFillLevel[step.level] = sorted
					return sorted
				}
			case .property, .filled:
				return labelsDeclared(byScopeOf: world.declaration(of: step.callee))
			}
		}

		/// The labels that the scope of `declaration` declares, in the order of their numbers, with its type.
		private mutating func labelsDeclared(byScopeOf declaration: DeclarationID) -> [TypeDeclaringLabel] {
			if let known = labelsDeclaredByDeclaration[declaration] {
				return known
			} else {
				let world = places.drafts.world
				let type = typesDeclaring.number(of: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable)
				let declared = Set(world.worldBindings(of: Int(declaration)).map { labels.number(of: world.labelTexts[Int($0.label)]) }).sorted().map { TypeDeclaringLabel(label: $0, isUncarried: false, type: type) }
				labelsDeclaredByDeclaration[declaration] = declared
				return declared
			}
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
				let scope = SeamRouteScope(key, isInSendableFunction: isInSendableFunction || child.step.opensSendableFunction, ownFills: walk.ownFillsByVariant[key.variant] ?? [])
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
			// The keys the routes bring the scope with, mostly one, by number, each with the fills it only enters again.
			var numberByKey = [SeamRouteKey: Int]()
			var reusedFillsByKeyNumber = [[Int32]?]()
			var routesEnteringAgain = Set<RouteEnteringAgain>()
			let firstFillBuildingTheSame = walk.firstFillBuildingTheSame
			for route in routes {
				var fillsTold: Int32?
				if readsOnlyFillsEnteredAgain {
					let key = numberByKey[route.child.key] ?? reusedFillsByKeyNumber.count
					if key == reusedFillsByKeyNumber.count {
						numberByKey[route.child.key] = key
						reusedFillsByKeyNumber.append(walk.fillsOnlyEnteredAgain(byScopeOf: route.child.key))
					}
					if let reusedFills = reusedFillsByKeyNumber[key] {
						let fills = fillsEnteredAgain(reusedFills, along: route, firstFillBuildingTheSame: firstFillBuildingTheSame)
						let isNew = routesEnteringAgain.insert(RouteEnteringAgain(toldFromAbove: numberToldFromAbove(onVisit: route.parent), childIndex: route.child.index, key: key, fills: fills)).inserted
						guard isNew || first == nil && firstRoute(route) else { continue }
						fillsTold = fills
					}
				}
				let arriving = arrival(at: scope, along: route, fillsTold: fillsTold, in: walk)
				if first == nil, firstRoute(route) {
					first = arriving
				} else {
					candidates.append(arriving)
				}
			}
			if let first {
				enter(first, of: &walk)
			}
			guard !candidates.isEmpty else { return }
			let firstVisit = visits[firstVisitByScope[scope]]
			if holdsCallPassingPlacesUp {
				for key in [firstVisit.key] + candidates.map(\.visit.key) where fillsEnteredAgainByKey[key] == nil {
					fillsEnteredAgainByKey[key] = walk.reenteredFills(of: key).map(\.reusedFill)
				}
			}
			// By what a visit told, the fills taken above each visit that told it. A visit goes on through no fill taken above it, so
			// what it told counts for a route only as far as it goes on where the route does.
			let takenFirst = takenAbove(firstVisit.key)
			// Taken out while they grow, so that they are changed in place.
			var fillsAroundBefore = fillsAroundByScope.removeValue(forKey: scope) ?? []
			var takenByTold: [Int32: Int32]
			if let known = takenByToldByScope.removeValue(forKey: scope) {
				takenByTold = known
			} else {
				takenByTold = [:]
				GenerationWork.record(firstVisit.forms.count, by: .comparingFormsOfSeamWays)
				for told in toldUnlike(firstVisit, by: firstVisit, tellsAll: true, unlessToldBy: [], taken: takenFirst) {
					takenByTold[told.told] = takenByTold[told.told].map { takenBoth($0, told.taken) } ?? told.taken
				}
				fillsAroundBefore.formUnion(fillsAroundTelling(on: firstVisit, taken: takenFirst))
			}
			let taken = candidates.map { takenAbove($0.visit.key) }
			let told = zip(candidates, taken).map { toldUnlike(firstVisit, by: $0.visit, tellsAll: countTaken(takenFirst, notIn: $1) > 0, unlessToldBy: fillsAroundBefore, taken: $1) }
			for (candidate, taken) in zip(candidates, taken) {
				fillsAroundBefore.formUnion(fillsAroundTelling(on: candidate.visit, taken: taken))
			}
			GenerationWork.record(candidates.reduce(0) { $0 + $1.visit.forms.count }, by: .comparingFormsOfSeamWays)
			// How much `route` tells that no visit did: of each thing it tells, the fills it can go on through and no visit that told
			// the thing could, and one more where none told it.
			func countNew(_ route: Int, _ builder: Self) -> Int {
				var count = 0
				for something in told[route] {
					count += takenByTold[something.told].map { builder.countTaken($0, notIn: something.taken) }
						?? 1 + builder.fillsTaken.values.count - builder.setsOfFillsTaken.values[Int(something.taken)].count(notIn: NumberedLabels())
				}
				GenerationWork.record(told[route].count, by: .comparingFillsOfSeamWays)
				return count
			}
			// The route that tells the most is visited next: a static order visits several routes that each repeat most of another's
			// forms. A route that tells less that is new by the time it is met waits among the routes that tell as much.
			var routesByCount = [Int: [Int]]()
			for route in candidates.indices {
				routesByCount[countNew(route, self), default: []].append(route)
			}
			while let count = routesByCount.keys.max(), count > 0 {
				for route in (routesByCount.removeValue(forKey: count) ?? []).sorted() {
					let countNow = countNew(route, self)
					if countNow == count {
						enter(candidates[route], of: &walk)
						for something in told[route] {
							takenByTold[something.told] = takenByTold[something.told].map { takenBoth($0, something.taken) } ?? something.taken
						}
					} else {
						routesByCount[countNow, default: []].append(route)
					}
				}
			}
			if !fillsAroundBefore.isEmpty {
				fillsAroundByScope[scope] = fillsAroundBefore
			}
			takenByToldByScope[scope] = takenByTold
		}

		private mutating func enter(_ arriving: (visit: Visit, childIndex: Int), of walk: inout SeamSiteWalk) {
			childVisits[arriving.visit.parent][arriving.childIndex] = add(arriving.visit, of: &walk)
		}

		/// - Parameter fillsTold: What the scope's calls tell of the fills on the route, by number, where it only enters fills
		///   again. It holds no place, so which types of a loop the route builds tells nothing of it either.
		private mutating func arrival(at scope: Int, along route: Route, fillsTold: Int32?, in walk: SeamSiteWalk) -> (visit: Visit, childIndex: Int) {
			let parent = visits[route.parent]
			let child = route.child
			let step = child.step.step(after: parent.step)
			var fills = fillsTold ?? parent.fills
			if fillsTold == nil, case let .fill(fill, _) = step.kind, isToldOfBeneathItsCall(fill, along: child.step, in: walk) {
				fills = fillsOnRoutes.number(of: .entered(above: fills, last: fill))
			}
			let forms: FormsByLabel
			var typesOfLoopsThroughFills = parent.typesOfLoopsThroughFills
			if !leadsToSharedScope.indices.contains(scope) || leadsToSharedScope[scope] {
				let declarationsAbove = declarationsAbove(scopeOf: route.parent)
				forms = formsHandedOn(by: child.key.variant, after: step, fromScopeOf: route.parent, beneath: declarationsAbove)
				if let comingBack = loopsThroughFills(comingBackTo: child.key.variant), comingBack.canHandOn, typesOfLoopsThroughFills.insert(comingBack.type).inserted {
					labelsBoundOnLoopsByType[comingBack.type] = comingBack.labelsBoundOnLoops
				}
				GenerationWork.record(forms.count + 1 + declarationsAbove.count + typesOfLoopsThroughFills.count, by: .comparingFormsOfSeamWays)
			} else {
				forms = FormsByLabel()
			}
			let loopType = fillsTold == nil ? cycleOfLoop(built: child.key) : nil
			let goesRoundNoLoop = (parent.goesRoundNoLoop || fillsTold != nil) && !(loopType.map { cyclesOnRoutes.contains($0, on: parent.builtLoopTypes) } ?? false)
			// A route that goes round a loop is never asked again.
			let builtLoopTypes = if let loopType, goesRoundNoLoop {
				cyclesOnRoutes.adding(loopType, to: parent.builtLoopTypes)
			} else {
				parent.builtLoopTypes
			}
			let enteredFillCount = if case .fill = step.kind {
				1
			} else {
				0
			}
			return (Visit(scope: scope, key: child.key, parent: route.parent, step: step, forms: forms, fills: fills, fillsAround: fillsAround(after: step, to: child.key, from: parent, fills: fills), fillCount: parent.fillCount + enteredFillCount, typesOfLoopsThroughFills: typesOfLoopsThroughFills, goesRoundNoLoop: goesRoundNoLoop, builtLoopTypes: builtLoopTypes), child.index)
		}

		/// Whether a scope beneath `fill`, which `step` enters, can tell of it. Asked of the walk once for each
		/// variant that makes the fill’s call.
		private mutating func isToldOfBeneathItsCall(_ fill: Int32, along step: SeamSiteWalkStep.OwnPart, in walk: SeamSiteWalk) -> Bool {
			let asked = RowPair(first: fill, second: step.level.variant)
			if let known = isToldOfByFillAndCaller[asked] {
				return known
			} else {
				let isTold = walk.isToldOfBeneathItsCall(fill, along: step) {
					let reached = reachedByCaller[step.level.variant] ?? walk.reachedBeneathCalls(of: step.level.variant)
					reachedByCaller[step.level.variant] = reached
					return reached
				}
				isToldOfByFillAndCaller[asked] = isTold
				return isTold
			}
		}

		/// The identity of the declaration of a loop that the scope of `key` builds. A fill's own scope builds none.
		private func cycleOfLoop(built key: SeamRouteKey) -> CycleID? {
			guard key.fillEdge < 0, !typesOfLoops.isEmpty else { return nil }
			let world = places.drafts.world
			let cycle = world.cycle(of: world.declaration(of: key.variant))
			return typesOfLoops.contains(cycle) ? cycle : nil
		}

		/// The loops through what fills another library type's place that come back to the declaration of `variant`.
		private mutating func loopsThroughFills(comingBackTo variant: VariantID) -> LoopsComingBack? {
			let world = places.drafts.world
			let declaration = world.declaration(of: variant)
			if let known = loopsComingBack[declaration] {
				return known
			} else {
				let loops = reentryMemo.loopsThroughFills(comingBackTo: declaration, from: world.declaration(of: graph.scopes[0].key.variant), in: world).map { comingBack in
					let labelsBoundAnew = comingBack.labelsBoundOnLoops.subtracting(comingBack.labelsBoundByType).sorted()
					return LoopsComingBack(
						type: typesComingBack.number(of: comingBack.type),
						labelsBoundAnew: labelsBoundAnew.map { labels.number(of: $0) },
						labelsBoundOnLoops: comingBack.labelsBoundOnLoops,
						canHandOn: comingBack.isInSendableFunction || !labelsBoundAnew.isEmpty,
					)
				}
				loopsComingBack[declaration] = .some(loops)
				return loops
			}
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
			var forms = visits[visit].forms
			if let levels = places.levels(of: [step]) {
				let labelsTaken = cycleParameterLabelsTaken(byScopeOf: visit, beneath: declarationsAbove)
				let labelsSomeWayLacks = labelsSomeWayLacks(toPlaceFilledBy: step)
				for (position, level) in levels.enumerated() {
					let bindingLevel = places.places.levels[level]
					if let function = bindingLevel.opensSendableFunction {
						forms.enterSendableFunction(sendableFunctions.number(of: function))
					}
					let firstDeclaration = firstDeclarationByList[bindingLevel.declarationList]
					let listed = declarations(ofList: bindingLevel.declarationList)
					for index in listed.indices {
						let label = listed[index].label
						if listed[index].isCycleParameter, position == 0, !bindingLevel.isMadeSendableByClosingCall, let labelsTaken, !labelsTaken.contains(labels.values[Int(label)]) {
							continue
						}
						let declaration = (firstDeclaration + index) * SeamSignature.Places.ChildFacts.Placement.allCases.count + listed[index].placement(in: bindingLevel, child: places.places.declarationLists[bindingLevel.declarationList][index].child).rawValue
						// A fill's fields are bound by its own level, the last of the step.
						let isLackedBySomeWay = position == levels.count - 1 && labelsSomeWayLacks.contains(Int(label))
						if listed[index].hides || isLackedBySomeWay, let hidden = forms[label] {
							forms[label] = Form(origin: origins.number(of: Origin(declaration: Int32(declaration), hiddenDeclaration: origins.values[Int(hidden.origin)].declaration)))
						} else {
							if originByDeclaration[declaration] == SeamSiteWays.none {
								originByDeclaration[declaration] = origins.number(of: Origin(declaration: Int32(declaration)))
							}
							forms[label] = Form(origin: originByDeclaration[declaration])
						}
					}
				}
			}
			if let comingBack = loopsThroughFills(comingBackTo: variant) {
				for label in GenerationWork.taking(comingBack.labelsBoundAnew, by: .comparingFormsOfSeamWays) {
					let form = forms[label]
					var origin = form.map { origins.values[Int($0.origin)] } ?? Origin()
					if origin.reentryThroughFill == SeamSiteWays.none {
						origin.reentryThroughFill = comingBack.type
						forms[label] = Form(origin: origins.number(of: origin), ofSameFunctionsAs: form)
					}
				}
			}
			let declarationsBetween = places.declarationsBetween(closedOn: variant, beneath: declarationsAbove + [declarationBuilt(byScopeOf: visit)], memo: &reentryMemo)
			if !declarationsBetween.isEmpty {
				let world = places.drafts.world
				let closedOnType = world.graph.nodes[Int(world.declaration(of: variant))].scope.instantiable.concreteInstantiable
				for between in declarationsBetween {
					let label = labels.number(of: between.property.label)
					let earlierForm = forms[label]
					var origin = earlierForm.map { origins.values[Int($0.origin)] } ?? Origin()
					if origin.reentry == SeamSiteWays.none {
						origin.reentry = reentries.number(of: Reentry(closedOnType: closedOnType, closedOnDeclaringDeclaration: step.declaringDeclaration, property: between.property, declaringType: between.declaringType, declarationLocation: between.declarationLocation, parameterTakingType: between.parameterTakingType, reenteringType: between.reenteringType))
						var form = Form(origin: origins.number(of: origin), ofSameFunctionsAs: earlierForm)
						form.isInFunctionBeneathReentry = false
						forms[label] = form
					}
				}
			}
			forms.shareBlocks(unlike: visits[visit].forms, among: &blocksOfForms)
			return forms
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

		/// The labels, by number, that some way to the place which `step` fills hands on and another lacks, where `step` enters a
		/// fill inside a `@Sendable` function. A fill in plain code reads what the filling library type or a type beneath it makes
		/// itself, so its ways aren't told apart, though a library type above that one can make the label too: what a reader gets
		/// `nil` for there is not reported, as in 2.4.6. Read once for each fill.
		private mutating func labelsSomeWayLacks(toPlaceFilledBy step: SeamSiteWalkStep) -> NumberedLabels {
			guard case .fill = step.kind, step.isInSendableFunction else { return NumberedLabels() }
			if let known = labelsSomeWayLacksByFillLevel[step.level] {
				return known
			} else {
				let world = places.drafts.world
				let declaration = world.declaration(of: step.level.variant)
				var lacked = NumberedLabels()
				if let hole = world.graph.nodes[Int(declaration)].scope.hole(ofFillBeforeLast: world.edges(from: declaration).count - 1 - Int(step.level.edge)) {
					for label in GenerationWork.taking(reentryMemo.labelsTold(onWaysTo: hole).ofFieldsSomeWayLacks, by: .comparingFormsOfSeamWays) {
						lacked.insert(Int(labels.number(of: label)))
					}
				}
				labelsSomeWayLacksByFillLevel[step.level] = lacked
				return lacked
			}
		}

		private mutating func declarations(ofList list: Int) -> [ListedDeclaration] {
			if let listed = listedDeclarations[list] {
				return listed
			} else {
				let listed = places.places.declarationLists[list].map { ListedDeclaration($0, label: labels.number(of: $0.field.property.label)) }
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
			let labels = ways.isOnlyVisitOfItsScope(visit) ? nil : told[ways.scopeAndFillsTaken(ofVisit: visit), default: SeamSiteWays.FormsTold()].labelsToldAnew(on: visit, of: ways)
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

extension [SeamSiteWays.TypeDeclaringLabel] {
	/// The list, in its order, with those of `declared`, in the same order, that it holds no other type for.
	fileprivate func adding(_ declared: Self) -> Self {
		var added = Self()
		var rest = self[...]
		for declaration in declared {
			while let first = rest.first, first.precedes(declaration) {
				added.append(first)
				rest.removeFirst()
			}
			if rest.first.map(declaration.precedes) ?? true {
				added.append(declaration)
			}
		}
		return added + rest
	}
}
