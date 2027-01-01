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

		/// Gives the labels of `bound`, all of one block, the forms it has for them. Nearly every visit brings a level a block that
		/// another did, and is handed the one that came of it.
		mutating func bind(_ bound: BoundByLevel, knownBlocks: inout [BlockBound: (block: Block, labelCount: Int)]) {
			while blocks.count <= bound.block {
				blocks.append(Block())
			}
			let key = BlockBound(level: bound.level, number: bound.block, block: blocks[bound.block])
			if let known = knownBlocks[key] {
				blocks[bound.block] = known.block
				count += known.labelCount
			} else {
				let earlierCount = count
				for (label, form) in bound.forms {
					self[label] = form
				}
				knownBlocks[key] = (blocks[bound.block], count - earlierCount)
			}
		}

		/// The forms that a level gives labels of one block, whatever reaches it.
		struct BoundByLevel {
			let level: Int
			let block: Int
			var forms: [(label: Int32, form: Form)]
		}

		/// The block of `number` that a level is brought.
		struct BlockBound: Hashable {
			let level: Int
			let number: Int
			let block: Block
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

		private var numbers = [Value: Int32]()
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

	/// Whether a loop through a fill comes back to a type above the scope on `visit`.
	func hasLoopThroughFill(onVisit visit: Int) -> Bool {
		!visits[visit].typesOfLoopsThroughFills.isEmpty
	}

	/// `form` as it is where a loop through a fill binds the label anew, whichever type it comes back to.
	private func withoutTypeOfLoopThroughFill(_ form: Form?) -> Form? {
		guard var form, origins[Int(form.origin)].reentryThroughFill != Self.none else { return form }
		form.origin = originWithoutTypeOfLoop[Int(form.origin)]
		return form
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

	/// The contents that the ways to one place told of the labels so far, where a loop through a fill hands the place nothing by the
	/// type it comes back to: how a label reaches the place’s scope, what the fills around the place hide of it, and which round of a
	/// loop hands it on. Two ways that tell a label alike in all of them tell the place the same of it, whichever fills they enter.
	struct ContentsTold {
		/// The type whose function hands a label on as a parameter, nearest to the place.
		struct CycleParameter: Hashable {
			let level: Int
			let isOfLaterRound: Bool
		}

		/// - Parameters:
		///   - firstVisit: The visit of the first way to the place.
		///   - parameters: The parameters of loops’ functions on that way, by label.
		init(firstVisit: Int, parameters: [String: CycleParameter]) {
			self.firstVisit = firstVisit
			firstParameters = parameters
		}

		/// Those of `labels`, or of every label where that is `nil`, that the way of `visit` tells unlike every way before.
		/// - Parameter hidden: What the fills around the place hide from it, compared with what those on the first way do.
		mutating func labelsUnlikeBefore(on visit: Int, of ways: SeamSiteWays, among labels: Set<String>?, hidden: DependencyTreeGenerator.HiddenInsideFills.Compared, parameters: [String: CycleParameter]) -> Set<String> {
			let first = ways.visits[firstVisit]
			let visit = ways.visits[visit]
			var labelsUnlikeBefore = Set<String>()
			func compare(_ label: Int32, _ form: Form?) {
				let name = ways.labels[Int(label)]
				let form = ways.withoutTypeOfLoopThroughFill(form)
				let isUnlikeFirst = form != ways.withoutTypeOfLoopThroughFill(first.forms[label])
					|| hidden.labelsHiddenUnlikeFirst.contains(name)
					|| parameters[name] != firstParameters[name]
				if hidden.labelsNotCompared.contains(name) {
					labelsUnlikeBefore.insert(name)
				} else if isUnlikeFirst, laterContents.insert(Contents(label: label, form: form, hidden: hidden.contents.numberByLabel[name], parameter: parameters[name])).inserted {
					labelsUnlikeBefore.insert(name)
				}
			}
			// The order decides nothing, since each label is compared on its own.
			func compare(_ names: some Sequence<String>) {
				for name in names {
					if let label = ways.numberByLabel[name] {
						compare(label, visit.forms[label])
					} else {
						labelsUnlikeBefore.insert(name)
					}
				}
			}
			if let labels {
				GenerationWork.record(labels.count, by: .comparingFormsOfSeamWays)
				compare(labels)
			} else {
				GenerationWork.record(visit.forms.count + hidden.labelsHiddenUnlikeFirst.count + parameters.count + firstParameters.count, by: .comparingFormsOfSeamWays)
				visit.forms.forEachDifference(from: first.forms, tellsEveryLabel: false, compare)
				compare(hidden.labelsHiddenUnlikeFirst)
				compare(hidden.labelsNotCompared)
				compare(parameters.keys)
				compare(firstParameters.keys)
			}
			return labelsUnlikeBefore
		}

		private struct Contents: Hashable {
			let label: Int32
			let form: Form?
			let hidden: Int?
			let parameter: CycleParameter?
		}

		private let firstVisit: Int
		private let firstParameters: [String: CycleParameter]
		/// What ways other than the first told of a label unlike it.
		private var laterContents = Set<Contents>()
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
		var builder = Builder(graph: graph, places: places, typesOfLoops: walk.cyclesBuiltAgain(in: graph), holdsCallPassingPlacesUp: walk.holdsCallPassingPlacesUp)
		builder.visitEachScope(of: &walk)
		walk.reentryMemo = builder.reentryMemo
		visits = builder.visits
		visitCountByScope = builder.visitsByScope.map(\.count)
		labels = builder.labels.values
		numberByLabel = Dictionary(uniqueKeysWithValues: zip(labels, 0...))
		origins = builder.origins.values
		var firstByOrigin = [Origin: Int32]()
		originWithoutTypeOfLoop = origins.enumerated().map { number, origin in
			guard origin.reentryThroughFill != Self.none else { return Int32(number) }
			var origin = origin
			origin.reentryThroughFill = 0
			let first = firstByOrigin[origin] ?? Int32(number)
			firstByOrigin[origin] = first
			return first
		}
		someLoopClosesOnFilledPlace = builder.reentries.values.contains { $0.closedOnDeclaringDeclaration < 0 }
		labelsBoundOnLoopsByType = builder.labelsBoundOnLoopsByType
		childVisits = builder.childVisits
		childrenByVisit = builder.childrenByVisit
		firstVisitByScope = builder.firstVisitByScope
		keysVisited = Set(builder.visits.map(\.key))
		keysByScope = builder.numberByScope.mapValues { builder.visitsByScope[$0].map { builder.visits[$0].key } }
	}

	private let visits: [Visit]
	private let visitCountByScope: [Int]
	/// The labels by number.
	private let labels: [String]
	private let numberByLabel: [String: Int32]
	/// The origins by number (`Form.origin`).
	private let origins: [Origin]
	/// By each origin’s number, that of the first which differs from it at most in the type that a loop through a fill comes back to.
	private let originWithoutTypeOfLoop: [Int32]
	/// Whether a loop comes back to what fills another library type’s place. An error names the type that declares the place, which
	/// no form tells apart.
	let someLoopClosesOnFilledPlace: Bool
	/// The labels bound on the loops through a fill that come back to each type (`Visit.typesOfLoopsThroughFills`).
	private let labelsBoundOnLoopsByType: [Int32: Set<String>]
	/// By visit, the visit of each child the walk enters from it, by the child's index.
	private let childVisits: [[Int: Int]]
	/// By visit, the children that build a scope the walk visits.
	private let childrenByVisit: [[SeamRouteGraph.Child]]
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
		/// By scope, what its visits after the first bring that the first does not, kept so that routes met later compare no
		/// earlier visit again.
		private var broughtByScope = [Int: Set<Int32>]()
		/// By scope and by the fills around it, the visit that alone entered it inside those fills, which differ from the first
		/// visit's: no other route brought its labels inside them, so they have no number yet (`broughtByScope`).
		private var visitsAloneInFills = [Int: [Int32: Int]]()
		/// What visits bring. Routes that each bring every value above a scope bring routes times values, so each thing is
		/// hashed by its content once and compared by its number from there on.
		private var thingsBrought = Numbered<Brought>()
		/// What the scopes above a scope that only enters fills again tell it, and by visit its number there, where one was asked for.
		private var toldFromAbove = Numbered<ToldFromAbove>()
		private var numberToldFromAboveByVisit = [Int: Int32]()
		/// Whether what the walk reads of a call into a fill again is only what the labels' forms and the fill entered tell: no
		/// call presents a place to the fills around it, and no function takes what a loop hands on.
		private let readsOnlyFillsEnteredAgain: Bool
		/// Whether a call of the seam's tree passes a place up, and so reads more of a route than its places do.
		private let holdsCallPassingPlacesUp: Bool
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
		private(set) var reentries = Numbered<Reentry>()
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
		private(set) var origins = Numbered<Origin>()
		/// The blocks that the visits' forms share, each content once.
		private var blocksOfForms = Set<FormsByLabel.Block>()
		private var formsBoundByLevel = [Int: [FormsByLabel.BoundByLevel]?]()
		private var knownBlocks = [FormsByLabel.BlockBound: (block: FormsByLabel.Block, labelCount: Int)]()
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
		init(graph: SeamRouteGraph, places: SeamAssembledPlaces, typesOfLoops: Set<CycleID>, holdsCallPassingPlacesUp: Bool) {
			self.graph = graph
			self.places = places
			var declarationCount = 0
			firstDeclarationByList = places.places.declarationLists.map { list in
				defer { declarationCount += list.count }
				return declarationCount
			}
			self.holdsCallPassingPlacesUp = holdsCallPassingPlacesUp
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
			// Each route to a scope through a visit of a scope that leads to it, by the scope it leads to.
			var routesByScope = [[Route]](repeating: [], count: graph.scopes.count)
			var isVisited = [Bool](repeating: false, count: graph.scopes.count)
			// The scopes with routes met after their visits, in the order of those routes.
			var scopesReachedLate = [Int]()
			func follow(_ builder: inout Self, visitsFrom firstNewVisit: Int) {
				for visit in builder.visits.indices[firstNewVisit...] {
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
			for scope in graph.fromTheRootDown {
				let firstNewVisit = visits.count
				if let firstReachedThrough = graph.firstReachedThrough[scope] {
					let firstParent = firstVisitByScope[firstReachedThrough.scope]
					let firstIndex = graph.scopes[firstReachedThrough.scope].children[firstReachedThrough.child].index
					visit(scope, along: routesByScope[scope], firstRoute: { $0.parent == firstParent && $0.child.index == firstIndex }, of: &walk)
				} else {
					let root = graph.scopes[scope]
					let builtLoopTypes = cycleOfLoop(built: root.key).map { cyclesOnRoutes.adding($0, to: CyclesOnRoutes.none) } ?? CyclesOnRoutes.none
					_ = add(Visit(scope: scope, key: root.key, parent: -1, step: nil, forms: FormsByLabel(), fills: SeamSiteWays.none, goesRoundNoLoop: true, builtLoopTypes: builtLoopTypes), of: &walk)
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

		/// Something a visit of a scope brings: a label in a form, a type of a loop that does not stand above it, a route
		/// that goes round no loop, or a type above it that a loop through a fill comes back to.
		private enum Brought: Hashable {
			case label(Int32, form: Form?, fills: Int32)
			case fills(Int32)
			case absent(CycleID)
			case absentFromFills(CycleID)
			case beneathLoop(Int32)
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
				// Each step enters a type that is built in line and leads to a place, so each has one level: a fill reads a route
				// itself, and what a fill builds is the only child of its scope.
				for level in places.levels(of: children.map { $0.step.step(after: visit.step) }) ?? [] {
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

		/// What `visit` brings that neither `first`, the scope's first visit, nor `broughtBefore` does, each once, by number: with
		/// other fills around the scope, every label, but none where `isAloneInFills`: what only one route brings needs no number.
		private mutating func broughtUnlike(_ first: Visit, by visit: Visit, isAloneInFills: Bool, notIn broughtBefore: Set<Int32>) -> [Int32] {
			var brought = [Int32]()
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
			if !isAloneInFills {
				visit.forms.forEachDifference(from: first.forms, tellsEveryLabel: hasOtherFills) { label, form in
					bring(.label(label, form: form, fills: visit.fills), &self)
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
				_ = enter(first, of: &walk)
			}
			guard !candidates.isEmpty else { return }
			let firstVisit = visits[firstVisitByScope[scope]]
			// Taken out while it grows, so that it is changed in place.
			var broughtBefore = broughtByScope.removeValue(forKey: scope) ?? []
			// What each route not yet visited brings that no visit did, the route that brings the most visited next: a static order
			// visits several routes that each repeat most of another's forms.
			var brought = [[Int32]]()
			// How many labels each route brings beside those: the ones that no other route brings.
			var countsBroughtAlone = [Int]()
			var visitsAlone = visitsAloneInFills.removeValue(forKey: scope) ?? [:]
			var routeCountByFills = [Int32: Int]()
			for candidate in candidates {
				routeCountByFills[candidate.visit.fills, default: 0] += 1
			}
			for candidate in candidates {
				let fills = candidate.visit.fills
				if let visitAlone = visitsAlone.removeValue(forKey: fills) {
					broughtBefore.formUnion(broughtUnlike(firstVisit, by: visits[visitAlone], isAloneInFills: false, notIn: broughtBefore))
				}
				let isAloneInFills = fills != firstVisit.fills && routeCountByFills[fills] == 1 && !broughtBefore.contains(thingsBrought.number(of: .fills(fills)))
				brought.append(broughtUnlike(firstVisit, by: candidate.visit, isAloneInFills: isAloneInFills, notIn: broughtBefore))
				var countAlone = 0
				if isAloneInFills {
					candidate.visit.forms.forEachDifference(from: firstVisit.forms, tellsEveryLabel: true) { _, _ in countAlone += 1 }
				}
				countsBroughtAlone.append(countAlone)
			}
			GenerationWork.record(candidates.reduce(firstVisit.forms.count) { $0 + $1.visit.forms.count }, by: .comparingFormsOfSeamWays)
			var routesByBrought = [Int32: [Int]]()
			for (route, brought) in brought.enumerated() {
				for something in brought {
					routesByBrought[something, default: []].append(route)
				}
			}
			var newCounts = zip(brought, countsBroughtAlone).map { $0.count + $1 }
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
						if countsBroughtAlone[route] > 0 {
							visitsAlone[visits[visit].fills] = visit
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
			if !visitsAlone.isEmpty {
				visitsAloneInFills[scope] = visitsAlone
			}
		}

		private mutating func enter(_ arriving: (visit: Visit, childIndex: Int), of walk: inout SeamSiteWalk) -> Int {
			let visit = add(arriving.visit, of: &walk)
			childVisits[arriving.visit.parent][arriving.childIndex] = visit
			return visit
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
			return (Visit(scope: scope, key: child.key, parent: route.parent, step: step, forms: forms, fills: fills, typesOfLoopsThroughFills: typesOfLoopsThroughFills, goesRoundNoLoop: goesRoundNoLoop, builtLoopTypes: builtLoopTypes), child.index)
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
					let bindsEveryLabel = position > 0 || bindingLevel.isMadeSendableByClosingCall || labelsTaken == nil
					if bindsEveryLabel, position < levels.count - 1 || labelsSomeWayLacks.isEmpty, let bound = formsBound(byLevel: level) {
						for boundOfBlock in bound {
							forms.bind(boundOfBlock, knownBlocks: &knownBlocks)
						}
						continue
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

		/// The forms that `level` gives the labels it binds, by block, where it gives them whatever reaches it, or `nil` where it
		/// hides what it is brought. Read once for each level.
		private mutating func formsBound(byLevel level: Int) -> [FormsByLabel.BoundByLevel]? {
			if let known = formsBoundByLevel[level] {
				return known
			} else {
				let bindingLevel = places.places.levels[level]
				let listed = declarations(ofList: bindingLevel.declarationList)
				var bound: [FormsByLabel.BoundByLevel]?
				if !listed.contains(where: \.hides) {
					var indexByBlock = [Int: Int]()
					var boundByBlock = [FormsByLabel.BoundByLevel]()
					for index in listed.indices {
						let declaration = (firstDeclarationByList[bindingLevel.declarationList] + index) * SeamSignature.Places.ChildFacts.Placement.allCases.count + listed[index].placement(in: bindingLevel, child: places.places.declarationLists[bindingLevel.declarationList][index].child).rawValue
						if originByDeclaration[declaration] == SeamSiteWays.none {
							originByDeclaration[declaration] = origins.number(of: Origin(declaration: Int32(declaration)))
						}
						let block = Int(listed[index].label) / FormsByLabel.Block.size
						let form = (listed[index].label, Form(origin: originByDeclaration[declaration]))
						if let index = indexByBlock[block] {
							boundByBlock[index].forms.append(form)
						} else {
							indexByBlock[block] = boundByBlock.count
							boundByBlock.append(FormsByLabel.BoundByLevel(level: level, block: block, forms: [form]))
						}
					}
					bound = boundByBlock
				}
				formsBoundByLevel[level] = .some(bound)
				return bound
			}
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
