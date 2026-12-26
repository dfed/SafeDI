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

	/// A declaration on a route that such a loop comes back to, by its position among the route's frames, with what is bound on
	/// the way round: the first declaration of each label, but those that the types built there bind themselves.
	struct Loop {
		let frame: Int
		let declaration: DeclarationID
		let declarationsBetween: [SeamCycleReentryBetween]
		fileprivate let way: PartInNest
	}

	/// Whether some loop of the tree comes back through what fills a place.
	mutating func holdLoop(in world: TypeFactsGraph, from root: DeclarationID) -> Bool {
		guard !world.fills.isEmpty else { return false }
		if nests.isEmpty {
			readTree(from: root, in: world)
		}
		return nests[0].nodes.contains { part in
			parts[part].isPlace && nests[0].index(of: part).map(nests[0].isOnCycle) == true
		}
	}

	/// The loops that come back to a declaration below the root on the route `frames`, outermost first: the declaration that each
	/// frame builds, the seam's root first, or `nil` for a frame that builds nothing of the seam's. A loop comes back to whatever
	/// declares the same property of the same type, as the walk of the seam's sites does (`SeamRouteChild.closesCycle`): beneath
	/// a property of another label the walk goes on, and the seam publishes the places there apart. A type that fills a place
	/// has no property, and the seam publishes nothing beneath it apart from what it publishes beneath the type elsewhere, so a
	/// loop through it comes back to whatever declaration builds the type. What the route holds above a
	/// declaration is taken out of the declaration's loops, as they come back to it first.
	///
	/// The tree is read once, on the first call, and for a plain level without what a `@Sendable` function builds. A declaration
	/// is then taken out of a loop once for each loop around it, and what its way round binds is found once, so the work grows
	/// with the tree times how deep its loops are nested.
	mutating func loops(along frames: [DeclarationID?], in world: TypeFactsGraph) -> [Loop] {
		guard !world.fills.isEmpty, let root = frames.first.flatMap(\.self) else { return [] }
		if nests.isEmpty {
			readTree(from: root, in: world)
		}
		var loops = [Loop]()
		var nestsAround = [0]
		for (frame, declaration) in frames.enumerated() {
			guard let declaration, let ownPart = partByDeclaration[declaration] else { continue }
			// What fills a place with the frame's type takes the level that the frame's own function takes.
			let fillingPart = frame > 0 ? partByFillingType[world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable] : nil
			for part in [ownPart, fillingPart].compactMap(\.self) {
				guard let nest = nestsAround.last(where: { nests[$0].index(of: part) != nil }), let node = nests[nest].index(of: part), nests[nest].isOnCycle(node) else { continue }
				if frame > 0, let property = world.graph.nodes[Int(declaration)].property {
					let declarationsBetween = declarationsBetween(comingBackTo: part, in: nest).compactMap { between in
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
						loops.append(Loop(frame: frame, declaration: declaration, declarationsBetween: declarationsBetween, way: PartInNest(part: part, nest: nest)))
					}
				}
				nestsAround.append(self.nest(leavingOut: part, of: nest))
			}
		}
		return loops
	}

	/// Whether `loop` hands a level that leads to `place` on from an earlier round: some step on the way round is taken by a type
	/// that has no level of its own for it.
	mutating func handsOnLevel(_ loop: Loop, of place: SeamLevelsOfSteps.Place, levels: SeamLevelsOfSteps) -> Bool {
		let key = WayToPlace(way: loop.way, place: place)
		if let known = handsOnLevelByWay[key] {
			return known
		} else {
			let stepsWithLevel = levels.steps(leadingTo: place)
			let parts = partsOfLoop(through: loop.way.part, in: loop.way.nest)
			let isOnLoop = Set(parts)
			var steps = 0
			let handsOnLevel = parts.contains { source in
				self.parts[source].beneath.contains { target in
					steps += 1
					return isOnLoop.contains(target) && levelsByStep[Step(source: source, target: target)]?.isSubset(of: stepsWithLevel) == false
				}
			}
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			handsOnLevelByWay[key] = handsOnLevel
			return handsOnLevel
		}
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

	fileprivate struct PartInNest: Hashable {
		let part: Int
		let nest: Int
	}

	private struct WayToPlace: Hashable {
		let way: PartInNest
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
	/// The part of each type of the seam's own code that fills a place.
	private var partByFillingType = [TypeDescription: Int]()
	/// The tree's parts, first, and then those of a loop without one of them.
	private var nests = [OrderedGraph<Int>]()
	private var nestByPartLeftOut = [PartInNest: Int]()
	/// What the types of a part build on each step to another. A step that has none is from a library type to its own place, or
	/// to a call of one, whose fills' steps say it.
	private var levelsByStep = [Step: Set<SeamLevelsOfSteps.Step>]()
	private var handsOnLevelByWay = [WayToPlace: Bool]()
	private var declarationsBetweenByPart = [PartInNest: [Bound]]()
	private var boundByPart = [Int: [Bound]]()

	private mutating func readTree(from root: DeclarationID, in world: TypeFactsGraph) {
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
					partByFillingType[type] = filling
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
		nests.append(OrderedGraph(root: 0) { [parts] in parts[$0].beneath })
	}

	/// The parts of the loop that `part` is on in `nest`, without `part`.
	private mutating func nest(leavingOut part: Int, of nest: Int) -> Int {
		let key = PartInNest(part: part, nest: nest)
		if let known = nestByPartLeftOut[key] {
			return known
		} else {
			let loop = Array(partsOfLoop(through: part, in: nest).dropFirst())
			let isOnLoop = Set(loop)
			nestByPartLeftOut[key] = nests.count
			nests.append(OrderedGraph(roots: loop) { [parts] in parts[$0].beneath.filter(isOnLoop.contains) })
			return nests.count - 1
		}
	}

	/// The parts of the loop that `part` is on in `nest`, itself first, each as a walk around by the nearest first meets it.
	private func partsOfLoop(through part: Int, in nest: Int) -> [Int] {
		let graph = nests[nest]
		guard let start = graph.index(of: part) else { return [] }
		let component = graph.component(of: start)
		var nodes = [start]
		var visited: Set<Int> = [start]
		var position = 0
		var steps = 0
		while position < nodes.count {
			for target in graph.targets(from: nodes[position]) {
				steps += 1
				if graph.component(of: target) == component, visited.insert(target).inserted {
					nodes.append(target)
				}
			}
			position += 1
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return nodes.map { graph.nodes[$0] }
	}

	/// What the parts of the loop that `part` is on bind, the first of each label, but the labels that `part` binds itself; none
	/// where the loop goes through no fill.
	private mutating func declarationsBetween(comingBackTo part: Int, in nest: Int) -> [Bound] {
		let key = PartInNest(part: part, nest: nest)
		if let known = declarationsBetweenByPart[key] {
			return known
		} else {
			let loop = partsOfLoop(through: part, in: nest)
			var declarationsBetween = [Bound]()
			if loop.contains(where: { parts[$0].isPlace }), let reentering = loop.first(where: { parts[$0].beneath.contains(part) }) {
				var labels = Set(bound(byPart: part).map(\.property.label))
				// What the seam's own code binds is nearer to where the loop comes back than what another library's does above a place.
				for binding in loop.filter({ !parts[$0].isPlace }) + loop.filter({ parts[$0].isPlace }) {
					let allBound = bound(byPart: binding)
					GenerationWork.record(allBound.count, by: .findingValuesMadeAnew)
					for var bound in allBound where labels.insert(bound.property.label).inserted {
						bound.reenteringType = parts[reentering].type
						declarationsBetween.append(bound)
					}
				}
			}
			declarationsBetweenByPart[key] = declarationsBetween
			return declarationsBetween
		}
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
