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

/// The loops of a seam's tree that come back to a declaration through what fills another library type's place, read off the
/// seam's facts world. No function of the seam's takes what such a loop binds. Where a type on it has no level of its own for
/// the next step (`SeamLevelsOfSteps`), it hands on the one that it was handed for its own round, so the caller is refused a
/// fill that reads what the loop binds. Held by the reader of the seam's sites (`SeamCycleReentryMemo`), empty to start.
struct SeamLoopsThroughFills {
	/// Which loops a site's level is handed on around.
	enum Handing: CaseIterable {
		/// The level of a site that a `@Sendable` function encloses is `Sendable`, so every function on a way round can read it.
		case sendableLevel
		/// No `@Sendable` function can read any other level, so a loop with one hands none on: from the second round on, a place
		/// built only if available is `nil`, and a required one is an error of the library's own.
		case plainLevel
	}

	init(_ handing: Handing) {
		self.handing = handing
	}

	/// A declaration on a route that such a loop comes back to with a level of an earlier round, by its position among the route's
	/// frames, with what is bound on the way round: the first declaration of each label, but those that the types built there
	/// bind themselves.
	struct Loop {
		let frame: Int
		let declaration: DeclarationID
		let declarationsBetween: [SeamCycleReentryBetween]
		/// The place that the level leads to.
		let place: SeamLevelsOfSteps.Place
	}

	/// Whether some loop of the tree comes back through what fills a place.
	mutating func holdLoop(in world: TypeFactsGraph, from root: DeclarationID) -> Bool {
		guard !world.fills.isEmpty else { return false }
		let tree = tree(from: root, in: world)
		return tree.nodes.contains { part in
			parts[part].isPlace && tree.index(of: part).map(tree.isOnCycle) == true
		}
	}

	/// The loops that come back to a declaration below the root on the route `frames`, outermost first, with a level of an earlier
	/// round that leads to one of `holeTypes`, or to any place where that is `nil`. `frames` are the declarations that each frame
	/// builds, the seam's root first, or `nil` for a frame that builds nothing of the seam's. A loop comes back to whatever
	/// builds the same type, for whichever property and for a place too, since a type has one level for a place.
	///
	/// The type that builds the declaration again hands on the level that it was handed itself where it has none of its own for
	/// that step. Only what is bound on a way to such a step, from the declaration's round before and past no other round of it,
	/// is newer than the level.
	///
	/// The tree is read once, on the first call, and for a plain level without what a `@Sendable` function builds. The ways round
	/// to a declaration are walked once for each place that a level of its type leads to, and only where some step comes back
	/// without a level, so the work grows with the steps of the loops times how many of them share such a step.
	mutating func loops(along frames: [DeclarationID?], toPlacesOf holeTypes: [SeamSignature.HoleType]?, levels: SeamLevelsOfSteps, in world: TypeFactsGraph) -> [Loop] {
		guard !world.fills.isEmpty, let root = frames.first.flatMap(\.self) else { return [] }
		_ = tree(from: root, in: world)
		var loops = [Loop]()
		for (frame, declaration) in frames.enumerated().dropFirst() {
			guard let declaration, let property = world.graph.nodes[Int(declaration)].property else { continue }
			let type = world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
			let holeTypesOfLevels = levels.holeTypes(ofLevelsOf: type)
			for holeType in holeTypes?.filter(holeTypesOfLevels.contains) ?? holeTypesOfLevels {
				let place = SeamLevelsOfSteps.Place(holeType: holeType, handing: handing)
				let key = TypeAndPlace(type: type, place: place)
				let bound: [Bound]
				if let known = boundOnWaysRound[key] {
					bound = known
				} else {
					bound = boundOnWaysRound(to: Set(partsByType[type, default: []]), stepsWithLevel: levels.steps(to: type, leadingTo: place))
					boundOnWaysRound[key] = bound
				}
				let declarationsBetween = bound.compactMap { between in
					between.property.label == property.label ? nil : SeamCycleReentryBetween(
						property: between.property,
						declaringType: between.declaringType,
						declarationLocation: between.declarationLocation,
						parameterTakingType: nil,
						closedOnProperty: property,
						reenteringType: between.reenteringType,
					)
				}
				if !declarationsBetween.isEmpty {
					loops.append(Loop(frame: frame, declaration: declaration, declarationsBetween: declarationsBetween, place: place))
				}
			}
		}
		return loops
	}

	/// The labels that some loop binds and a level of an earlier round is handed on past, one that leads to `place`: the loops
	/// through a fill and those of the seam's own functions alike. Every step with a level of its own opens the round's, which
	/// holds what the round binds. Where a step comes back to a type without one, whatever else is bound in the same loops
	/// counts, but not what that type binds itself.
	///
	/// The tree is read once, on the first call, and each step of its loops once for each place.
	mutating func labelsBoundPastLevelOfEarlierRound(leadingTo place: SeamLevelsOfSteps.Place, root: DeclarationID, levels: SeamLevelsOfSteps, in world: TypeFactsGraph) -> Set<String> {
		_ = tree(from: root, in: world)
		let loopByPart = loopByPart ?? ScopeGenerator.stronglyConnectedComponents(of: parts.map { Set($0.beneath) })
		self.loopByPart = loopByPart
		var steps = 0
		var typesComingBackByLoop = [Int: Set<TypeDescription>]()
		for (part, sources) in partsAbove.enumerated() where !parts[part].isPlace {
			let sourcesInLoop = sources.filter { loopByPart[$0] == loopByPart[part] }
			steps += sources.count
			guard !sourcesInLoop.isEmpty else { continue }
			for case let .type(instantiable) in parts[part].binders.prefix(1) {
				let type = instantiable.concreteInstantiable
				let stepsWithLevel = levels.steps(to: type, leadingTo: place)
				if sourcesInLoop.contains(where: { comesBackWithoutLevel(from: $0, to: part, stepsWithLevel: stepsWithLevel) }) {
					typesComingBackByLoop[loopByPart[part], default: []].insert(type)
				}
			}
		}
		var labels = Set<String>()
		if !typesComingBackByLoop.isEmpty {
			var bindingTypesByLabelByLoop = [Int: [String: Set<TypeDescription>]]()
			for part in parts.indices where typesComingBackByLoop[loopByPart[part]] != nil {
				for bound in bound(byPart: part) {
					bindingTypesByLabelByLoop[loopByPart[part], default: [:]][bound.property.label, default: []].insert(bound.declaringType)
					steps += 1
				}
			}
			for (loop, bindingTypesByLabel) in bindingTypesByLabelByLoop {
				let typesComingBack = typesComingBackByLoop[loop, default: []]
				for (label, bindingTypes) in bindingTypesByLabel where bindingTypes.lazy.filter(typesComingBack.contains).count < typesComingBack.count {
					labels.insert(label)
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return labels
	}

	/// What a loop comes back to as one: the declarations of one property of one type, or a type wherever it fills a place. The
	/// place itself is a part of its own, told apart by the call that it is of.
	private enum PartID: Hashable {
		case declared(CycleID)
		case filling(TypeDescription)
		case place(DeclarationID)
	}

	private struct Part {
		/// The type that the part's first declaration builds, for a place and what fills it the library type whose place it is.
		let type: TypeDescription
		let isPlace: Bool
		/// What binds values for the parts beneath it, in the order that the tree is read in.
		var binders = [Binder]()
		/// The parts that it leads to, in the order of its declarations' edges.
		var beneath = [Int]()
	}

	/// What binds values on a way round. The values are listed only for a loop through a fill (`bound(byPart:)`), so that a
	/// tree without one costs no more than its declarations.
	private enum Binder {
		/// What a type that the seam's own code builds binds, a fill among them.
		case type(Instantiable)
		/// A call of another library type binds what it forwards.
		case callOfSeam(Instantiable)
		/// That library type's signature tells what its tree binds above its place, which `reenteringType` fills.
		case place(SeamSignature.Hole, reenteringType: TypeDescription)

		var bound: [Bound] {
			switch self {
			case let .type(instantiable):
				Self.bound(instantiable.dependencies.filter(SeamAssembledPlaces.isBoundByItsScope), by: instantiable)
			case let .callOfSeam(instantiable):
				Self.bound(instantiable.dependencies.filter { $0.source == .forwarded }, by: instantiable)
			case let .place(hole, reenteringType):
				hole.declarationsBoundByItsSeam.map { bound in
					Bound(property: bound.property, declaringType: bound.declaringType, declarationLocation: bound.declarationLocation, reenteringType: reenteringType)
				}
			}
		}

		private static func bound(_ dependencies: [Dependency], by instantiable: Instantiable) -> [Bound] {
			let type = instantiable.concreteInstantiable
			return dependencies.map { Bound(property: $0.property, declaringType: type, declarationLocation: $0.declarationLocation, reenteringType: type) }
		}
	}

	/// A declaration on a way round.
	private struct Bound {
		let property: Property
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		var reenteringType: TypeDescription
	}

	private let handing: Handing

	private struct TypeAndPlace: Hashable {
		let type: TypeDescription
		let place: SeamLevelsOfSteps.Place
	}

	/// The property that a call is made for, and the type that declares it.
	private struct CallingProperty: Hashable {
		let type: TypeDescription
		let property: Property
	}

	private struct Step: Hashable {
		let source: Int
		let target: Int
	}

	private var parts = [Part]()
	private var partByDeclaration = [DeclarationID: Int]()
	/// The parts that build each type, whichever property it is built for. They all take the one level of the type.
	private var partsByType = [TypeDescription: [Int]]()
	/// The tree's parts, once it is read, and for each those that lead to it.
	private var knownTree: OrderedGraph<Int>?
	private var partsAbove = [[Int]]()
	/// What the types of a part build on each step to another. A step that has none is from a library type to its own place, or
	/// to a call of one, whose fills' steps say it.
	private var levelsByStep = [Step: Set<SeamLevelsOfSteps.Step>]()
	private var boundOnWaysRound = [TypeAndPlace: [Bound]]()
	/// The loop that each part is on, by the parts' numbers: parts on one lead to each other.
	private var loopByPart: [Int]?
	private var boundByPart = [Int: [Bound]]()

	private mutating func tree(from root: DeclarationID, in world: TypeFactsGraph) -> OrderedGraph<Int> {
		if let knownTree {
			return knownTree
		} else {
			let tree = readTree(from: root, in: world)
			partsAbove = Array(repeating: [], count: parts.count)
			for (source, part) in parts.enumerated() {
				for target in part.beneath {
					partsAbove[target].append(source)
				}
			}
			knownTree = tree
			return tree
		}
	}

	private mutating func readTree(from root: DeclarationID, in world: TypeFactsGraph) -> OrderedGraph<Int> {
		var numberByPartID = [PartID: Int]()
		var toVisit = [DeclarationID]()
		var steps = 0
		var callingProperties = [DeclarationID: Set<CallingProperty>]()
		var filledPlaces = [(step: Step, call: DeclarationID, hole: SeamSignature.Hole, filled: DeclarationID)]()
		var placeByDeclaration = [DeclarationID: Int]()
		/// The number of the part `id`, for which `binders` bind too.
		func part(_ id: PartID, of type: TypeDescription, isPlace: Bool, boundBy binders: [Binder]) -> Int {
			let part = numberByPartID[id] ?? parts.count
			if part == parts.count {
				parts.append(Part(type: type, isPlace: isPlace))
				numberByPartID[id] = part
				if case let .type(instantiable) = binders.first {
					partsByType[instantiable.concreteInstantiable, default: []].append(part)
				}
			}
			parts[part].binders += binders
			steps += 1
			return part
		}
		/// The number of the part that leads to `declaration`, which notes on the declaration's first read what it binds.
		func part(of declaration: DeclarationID, filling hole: SeamSignature.Hole?) -> Int {
			if let known = placeByDeclaration[declaration] ?? partByDeclaration[declaration] {
				return known
			} else {
				let scope = world.graph.nodes[Int(declaration)].scope
				let type = scope.instantiable.concreteInstantiable
				let isAnotherSeam = declaration != root && (scope.seamCall != nil || scope.publicMockCall != nil)
				let binder: Binder = isAnotherSeam ? .callOfSeam(scope.instantiable) : .type(scope.instantiable)
				toVisit.append(declaration)
				guard let hole else {
					let declared = part(.declared(world.cycle(of: declaration)), of: type, isPlace: false, boundBy: [binder])
					partByDeclaration[declaration] = declared
					return declared
				}
				let binderAbovePlace = Binder.place(hole, reenteringType: type)
				let place = part(.place(declaration), of: hole.scopeSeamType, isPlace: true, boundBy: isAnotherSeam ? [binder, binderAbovePlace] : [binderAbovePlace])
				placeByDeclaration[declaration] = place
				if isAnotherSeam {
					partByDeclaration[declaration] = place
				} else {
					let filling = part(.filling(type), of: hole.scopeSeamType, isPlace: false, boundBy: [binder])
					partByDeclaration[declaration] = filling
					parts[place].beneath.append(filling)
				}
				return place
			}
		}
		_ = part(of: root, filling: nil)
		let edgesOfSendableFills: Set<Int> = switch handing {
		case .sendableLevel: []
		case .plainLevel: Set(world.fills.filter(\.buildsInSendableFunction).map { Int($0.edge) })
		}
		while let declaration = toVisit.popLast() {
			guard let source = partByDeclaration[declaration] else { continue }
			let targets = world.edges(from: declaration)
			let edgeOffset = world.graph.edgeOffset(of: Int(declaration))
			steps += targets.count
			for (index, (target, edge)) in zip(targets, world.edgeFacts(from: declaration)).enumerated() {
				if case .plainLevel = handing, edge.opens.opensSendableFunction || edgesOfSendableFills.contains(edgeOffset + index) {
					continue
				}
				let node = world.graph.nodes[Int(target)]
				guard node.key.leaf == .none, !world.isReenteredFill(from: declaration, edgeIndex: index) else { continue }
				// The scope's fill edges follow its property edges (`SeamSiteWalk.filledHole(ofEdge:)`).
				let hole = node.key.isFill ? world.graph.nodes[Int(declaration)].scope.hole(ofFillBeforeLast: targets.count - 1 - index) : nil
				let beneath = part(of: target, filling: hole)
				parts[source].beneath.append(beneath)
				if let hole {
					filledPlaces.append((Step(source: source, target: beneath), call: declaration, hole: hole, filled: target))
				}
				if node.scope.seamCall != nil {
					// A library type that fills a place has a level of its own for what its places are filled with.
					let callingType = (hole == nil ? world.graph.nodes[Int(declaration)] : node).scope.instantiable.concreteInstantiable
					if let property = hole?.property ?? node.property {
						callingProperties[target, default: []].insert(CallingProperty(type: callingType, property: property))
					}
				} else if hole == nil, let property = node.property {
					levelsByStep[Step(source: source, target: beneath), default: []].insert(SeamLevelsOfSteps.Step(
						type: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable,
						property: property,
						fill: nil,
					))
				}
			}
		}
		for place in filledPlaces {
			for calling in callingProperties[place.call, default: []] {
				levelsByStep[place.step, default: []].insert(SeamLevelsOfSteps.Step(
					type: calling.type,
					property: calling.property,
					fill: SeamLevelsOfSteps.Fill(
						calledType: world.graph.nodes[Int(place.call)].scope.instantiable.concreteInstantiable,
						holeType: place.hole.holeType,
						filledType: world.graph.nodes[Int(place.filled)].scope.instantiable.concreteInstantiable,
					),
				))
				steps += 1
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return OrderedGraph(root: 0) { [parts] in parts[$0].beneath }
	}

	/// What is bound on the ways round from the parts `comingBackTo`, which build one type, to the steps that come back to them
	/// without one of `stepsWithLevel`: the first declaration of each label, as a walk around by the nearest first meets it, but
	/// the labels that the type binds itself. None where no way goes through a fill, as the seam's own functions take what such
	/// a loop binds.
	private mutating func boundOnWaysRound(to comingBackTo: Set<Int>, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> [Bound] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		// The last parts of the ways round.
		var comingBack = [Int]()
		for part in comingBackTo.sorted() {
			for source in partsAbove[part] {
				steps += 1
				if comesBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel) {
					comingBack.append(source)
				}
			}
		}
		guard !comingBack.isEmpty else { return [] }
		// Each part that leads to such a step, with the nearest one’s part.
		var lastPartByPart = [Int: Int]()
		var toVisit = [Int]()
		for part in comingBack where !comingBackTo.contains(part) && lastPartByPart.updateValue(part, forKey: part) == nil {
			toVisit.append(part)
		}
		var position = 0
		while position < toVisit.count {
			let part = toVisit[position]
			for source in partsAbove[part] {
				steps += 1
				if !comingBackTo.contains(source), lastPartByPart[source] == nil {
					lastPartByPart[source] = lastPartByPart[part]
					toVisit.append(source)
				}
			}
			position += 1
		}
		var waysRound = comingBackTo.sorted()
		var visited = comingBackTo
		position = 0
		while position < waysRound.count {
			for target in parts[waysRound[position]].beneath {
				steps += 1
				if lastPartByPart[target] != nil, visited.insert(target).inserted {
					waysRound.append(target)
				}
			}
			position += 1
		}
		waysRound.removeFirst(comingBackTo.count)
		guard waysRound.contains(where: { parts[$0].isPlace }) else { return [] }
		var labels = Set(comingBackTo.sorted().flatMap { bound(byPart: $0) }.map(\.property.label))
		var boundOnWaysRound = [Bound]()
		// What the seam's own code binds is nearer to where the loop comes back than what another library's does above a place.
		for binding in waysRound.filter({ !parts[$0].isPlace }) + waysRound.filter({ parts[$0].isPlace }) {
			guard let lastPart = lastPartByPart[binding] else { continue }
			let allBound = bound(byPart: binding)
			steps += allBound.count
			for var bound in allBound where labels.insert(bound.property.label).inserted {
				bound.reenteringType = parts[lastPart].type
				boundOnWaysRound.append(bound)
			}
		}
		return boundOnWaysRound
	}

	/// Whether the step from `source` to `target` hands on the level that `source` was handed, having none of `stepsWithLevel`. A
	/// step to what fills a place is taken by the call whose place it is.
	private func comesBackWithoutLevel(from source: Int, to target: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> Bool {
		func lacksLevel(from source: Int, to target: Int) -> Bool {
			levelsByStep[Step(source: source, target: target)]?.isSubset(of: stepsWithLevel) == false
		}
		return lacksLevel(from: source, to: target) || parts[source].isPlace && partsAbove[source].contains { lacksLevel(from: $0, to: source) }
	}

	/// What a part of a loop binds for the parts beneath it, listed once.
	private mutating func bound(byPart part: Int) -> [Bound] {
		if let known = boundByPart[part] {
			return known
		} else {
			let bound = parts[part].binders.flatMap(\.bound)
			boundByPart[part] = bound
			return bound
		}
	}
}

extension SeamSignature.Hole {
	/// A declaration that the tree of a place's own seam binds above the place.
	struct DeclarationBoundByItsSeam {
		let property: Property
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
	}

	/// What the tree of the place's own seam binds above the place, whether the place's builder is handed it or not, on every
	/// way to the place: what one module's code would hand the types that fill the place. A value that the seam takes itself
	/// is bound by none, and what is still being built at the place, itself included, is a value for nobody there.
	var declarationsBoundByItsSeam: [DeclarationBoundByItsSeam] {
		let beingBuilt = Set(sitePath)
		func bound(_ fields: [Field], _ uncarriedDeclarations: [UncarriedDeclaration], _ cycleReentryDeclarations: [CycleReentryDeclaration]) -> [DeclarationBoundByItsSeam] {
			fields.filter { !$0.isSeamParameter }.map { DeclarationBoundByItsSeam(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation) }
				+ uncarriedDeclarations.filter { !beingBuilt.contains($0.property) }.map { DeclarationBoundByItsSeam(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation) }
				+ cycleReentryDeclarations.map { DeclarationBoundByItsSeam(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation) }
		}
		return bound(fields, uncarriedDeclarations, cycleReentryDeclarations) + factsOfOtherWays.flatMap { bound($0.fields, $0.uncarriedDeclarations, $0.cycleReentryDeclarations) }
	}
}
