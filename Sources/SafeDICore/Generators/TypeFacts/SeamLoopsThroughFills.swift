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
		fileprivate init(frame: Int, declaration: DeclarationID, closedOnProperty: Property, bound: [Bound], numberedLabels: NumberedLabels, place: SeamLevelsOfSteps.Place) {
			self.frame = frame
			self.declaration = declaration
			self.closedOnProperty = closedOnProperty
			self.bound = bound
			self.numberedLabels = numberedLabels
			self.place = place
		}

		let frame: Int
		let declaration: DeclarationID
		/// The place that the level leads to.
		let place: SeamLevelsOfSteps.Place

		/// What is bound on the way round, but the label that the loop comes back for.
		func declarationsBetween() -> [SeamCycleReentryBetween] {
			bound.compactMap { between in
				between.property.label == closedOnProperty.label ? nil : SeamCycleReentryBetween(
					property: between.property,
					declaringType: between.declaringType,
					declarationLocation: between.declarationLocation,
					parameterTakingType: nil,
					closedOnProperty: closedOnProperty,
					reenteringType: between.reenteringType,
				)
			}
		}

		/// Tells the loop’s declarations apart from those of loops with another list, while the list is held. Many routes come back
		/// round one loop with one list. `nil` where it binds nothing.
		var identityOfDeclarations: IdentityOfDeclarations? {
			bound.addressOfElements.map { IdentityOfDeclarations(address: $0, declaration: declaration) }
		}

		struct IdentityOfDeclarations: Hashable {
			fileprivate let address: UnsafeRawPointer
			fileprivate let declaration: DeclarationID
		}

		private let closedOnProperty: Property
		private let bound: [Bound]

		/// The numbers of `labels`.
		let numberedLabels: NumberedLabels

		/// The labels of what is bound on the way round, but the one that the loop comes back for.
		var labels: [String] {
			bound.lazy.map(\.property.label).filter { $0 != closedOnProperty.label }
		}
	}

	/// The loop through a fill that `loop` is, with those of `labels` that it binds between two rounds, whichever steps have a
	/// level of their own. Asked only once the tree is read.
	mutating func loop(of loop: LoopInSendableFunction, ofLabels labels: Set<String>, leadingTo holeType: SeamSignature.HoleType, in world: TypeFactsGraph) -> Loop {
		Loop(frame: loop.frame, declaration: loop.declaration, closedOnProperty: loop.property, bound: boundOnWaysRound(to: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable, ofLabels: labels), numberedLabels: NumberedLabels(), place: SeamLevelsOfSteps.Place(holeType: holeType, handing: handing))
	}

	/// The labels that something on the loops of `loop` binds, on whichever of them, in the order that the tree is read in.
	mutating func labelsBound(onLoopsOf loop: LoopInSendableFunction, in world: TypeFactsGraph) -> [String] {
		findLoopsByType()[world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable]?.comingBack.labelsBoundOnLoopsInOrder ?? []
	}

	/// What `boundOnWaysRound(to:stepsWithLevel:)` finds of `labels` where no step has a level. The ways are followed from `type` up,
	/// as far as the nearest declaration of each label.
	private mutating func boundOnWaysRound(to type: TypeDescription, ofLabels labels: Set<String>) -> [Bound] {
		if let known = boundOnWaysRoundByType[type]?[labels] {
			return known
		} else {
			let bound = nearestBoundOnWaysRound(to: Set(partsByType[type, default: []]), ofLabels: labels)
			boundOnWaysRoundByType[type, default: [:]][labels] = bound
			return bound
		}
	}

	private mutating func nearestBoundOnWaysRound(to comingBackTo: Set<Int>, ofLabels labels: Set<String>) -> [Bound] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		guard let (way, loop) = wayRound(to: comingBackTo, stepsWithLevel: [], steps: &steps) else { return [] }
		var labelsSought = labels.subtracting(way.labelsHanded)
		for part in comingBackTo {
			labelsSought.subtract(labelsBound(byPart: part).labels)
		}
		guard !labelsSought.isEmpty else { return [] }
		let loopByPart = findLoopsOfTypes().loopByPart
		var toVisit = way.comingBack.filter { !comingBackTo.contains($0) }
		var lastPartByPart = Dictionary(toVisit.map { ($0, $0) }, uniquingKeysWith: { first, _ in first })
		var places = [Int]()
		var nearest = [Bound]()
		func take(_ allBound: [Bound], ofPart part: Int) {
			steps += allBound.count
			for var bound in allBound where labelsSought.remove(bound.property.label) != nil {
				let lastPart = lastPartByPart[part] ?? part
				bound.reenteringType = typeByPart[lastPart] ?? parts[lastPart].type
				nearest.append(bound)
			}
		}
		// Parts that lead to each other are on a way round. Only another part of the type can lead to the rest.
		let partsLeadingToEachOther = knownTree.map { tree in Set(comingBackTo.compactMap { tree.index(of: $0).map { tree.component(of: $0) } }) } ?? []
		lazy var partsBeneath = {
			var beneath = comingBackTo
			var toVisit = comingBackTo.sorted()
			while let source = toVisit.popLast() {
				steps += parts[source].beneath.count
				for target in parts[source].beneath where loopByPart[target] == loop && beneath.insert(target).inserted {
					toVisit.append(target)
				}
			}
			return beneath
		}()
		func isLedTo(_ part: Int) -> Bool {
			if let component = knownTree.flatMap({ tree in tree.index(of: part).map { tree.component(of: $0) } }), partsLeadingToEachOther.contains(component) {
				true
			} else {
				partsBeneath.contains(part)
			}
		}
		var position = 0
		while position < toVisit.count, places.isEmpty || !labelsSought.isEmpty {
			let part = toVisit[position]
			if isLedTo(part) {
				if parts[part].isPlace {
					places.append(part)
				} else if !labelsBound(byPart: part).labels.isDisjoint(with: labelsSought) {
					take(bound(byPart: part), ofPart: part)
				}
			}
			for source in partsAbove[part] {
				steps += 1
				if loopByPart[source] == loop, !comingBackTo.contains(source), lastPartByPart[source] == nil {
					lastPartByPart[source] = lastPartByPart[part]
					toVisit.append(source)
				}
			}
			position += 1
		}
		// The seam's own functions take what a loop through no place binds. What another library binds above a place is further away
		// than what the seam's own code binds.
		guard !places.isEmpty else { return [] }
		for place in places where !labelsSought.isEmpty {
			take(bound(byPart: place), ofPart: place)
		}
		return nearest
	}

	private var boundOnWaysRoundByType = [TypeDescription: [Set<String>: [Bound]]]()

	/// Whether some loop of the tree comes back through what fills a place.
	mutating func holdLoop(in world: TypeFactsGraph, from root: DeclarationID) -> Bool {
		guard mayHoldLoop(in: world) else { return false }
		let tree = tree(from: root, in: world)
		return tree.nodes.contains { part in
			parts[part].isPlace && tree.index(of: part).map(tree.isOnCycle) == true
		}
	}

	/// Whether some loop can hand a place a level of an earlier round, or one that is made anew, given the levels that the seam's
	/// types have: without one, every round opens its own, and no place is told of any loop. Asked only once the tree is read.
	///
	/// A loop with a step into a `@Sendable` function counts whatever its levels, as such a step can make them anew, and so does
	/// each level that a `@Sendable` function reads. Else each step of the loops that lead to a place is looked at, once for each
	/// group of places that the same steps lead to. Every type of such a loop has a level for the place, so the work grows with the
	/// levels that the seam publishes.
	mutating func canHandOnEarlierLevel(levels: SeamLevelsOfSteps) -> Bool {
		let loopsByType = findLoopsByType()
		guard !levels.hasLevelReadInSendableFunction, !loopsByType.values.contains(where: \.comingBack.isInSendableFunction) else { return true }
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		/// Whether a type of a loop, which `part` builds, is built again by a step of the loop without a level for `holeType`.
		func comesBackWithoutLevel(to part: Int, building type: TypeDescription, from sources: [Int], leadingTo holeType: SeamSignature.HoleType) -> Bool {
			steps += sources.count
			return [Handing.plainLevel, .sendableLevel].contains { handing in
				let stepsWithLevel = levels.steps(to: type, leadingTo: .init(holeType: holeType, handing: handing))
				return sources.contains { self.comesBackWithoutLevel(from: $0, to: part, stepsWithLevel: stepsWithLevel) }
			}
		}
		// Most loops with such a step show it for the first of the places already, among the types of the loops through a fill.
		if let holeType = levels.firstPlaces.first {
			for part in parts.indices {
				guard let type = typeByPart[part], let loop = loopsByType[type]?.component, levels.hasLevel(type, leadingTo: holeType) else { continue }
				let sources = partsAbove[part].filter { typeByPart[$0].flatMap { loopsByType[$0]?.component } == loop }
				if comesBackWithoutLevel(to: part, building: type, from: sources, leadingTo: holeType) {
					return true
				}
			}
		}
		let loopByPart = loopByPart ?? ScopeGenerator.stronglyConnectedComponents(of: parts.map { Set($0.beneath) })
		self.loopByPart = loopByPart
		steps += parts.reduce(parts.count) { $0 + $1.beneath.count }
		var sourcesByPartByLoop = [Int: [(part: Int, sources: [Int])]]()
		for part in parts.indices where typeByPart[part] != nil {
			let sources = partsAbove[part].filter { loopByPart[$0] == loopByPart[part] }
			if !sources.isEmpty {
				sourcesByPartByLoop[loopByPart[part], default: []].append((part, sources))
			}
		}
		for holeType in levels.firstPlaces {
			let typesHoldingLevel = levels.typesHoldingLevel(leadingTo: holeType)
			let loops = Set(typesHoldingLevel.flatMap { partsByType[$0, default: []] }.map { loopByPart[$0] })
			steps += typesHoldingLevel.count
			for (part, sources) in loops.sorted().flatMap({ sourcesByPartByLoop[$0, default: []] }) {
				// Only a place built only if available is told of the loops of the seam's own functions too.
				guard let type = typeByPart[part], holeType.builtType.isOptional || loopsByType[type] != nil && typesHoldingLevel.contains(type) else { continue }
				if comesBackWithoutLevel(to: part, building: type, from: sources, leadingTo: holeType) {
					return true
				}
			}
		}
		return false
	}

	/// The loops that come back to a declaration below the root on the route `frames`, outermost first, with a level of an earlier
	/// round that leads to one of `holeTypes`. `frames` are the declarations that each frame
	/// builds, the seam's root first, or `nil` for a frame that builds nothing of the seam's. A loop comes back to whatever
	/// builds the same type, for whichever property and for a place too, since a type has one level for a place. `leavingThrough`
	/// is what the route builds beneath each frame, as far as that is known.
	///
	/// The type that builds the declaration again hands on the level that it was handed itself where it has none of its own for
	/// that step. Only what is bound on a way to such a step, from the declaration's round before and past no other round of it,
	/// is newer than the level. A step counts as having a level of its own only where the type taking it can have one: the route
	/// leads through it, a type above it hands it one that takes no value, or the loop comes back to it with one each round.
	/// Else the root alone could make that level, and would leave out what the step needs.
	///
	/// The tree is read once, on the first call, and for a plain level without what a `@Sendable` function builds. The ways round
	/// to a declaration are walked once for all places that the same steps lead to and each set of steps whose types a route
	/// leaves without a level, and only where some step comes back without one, so the work grows with the steps of the loops times
	/// how many of them share such a step. What a frame says is kept, so a route looks each of its frames up, and reads what a
	/// frame hands back only where it holds a label that no frame before did.
	mutating func loops(along frames: [DeclarationID?], leavingThrough declarationsBeneath: [DeclarationID?], toPlacesOf holeTypes: [SeamSignature.HoleType], levels: SeamLevelsOfSteps, numbers: inout LabelNumbers, in world: TypeFactsGraph) -> [Loop] {
		guard mayHoldLoop(in: world), let root = frames.first.flatMap(\.self) else { return [] }
		_ = tree(from: root, in: world)
		// Where each loop has a step into a `@Sendable` function, plain levels alone lead round none.
		guard !findLoopsByType().isEmpty else { return [] }
		let holeTypes = holeTypes.filter { !handsNothingAround(leadingTo: $0, beforeReading: frames.count, levels: levels) }
		guard !holeTypes.isEmpty else { return [] }
		// No loop comes back to the root.
		var steps = frames.count - 1
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		var loops = [Loop]()
		// Only a loop that a type off it leads back into asks which types the route goes through.
		lazy var types = frames.map { $0.map { world.graph.nodes[Int($0)].scope.instantiable.concreteInstantiable } }
		lazy var firstFrameByType = Dictionary(types.enumerated().compactMap { frame, type in type.map { ($0, frame) } }, uniquingKeysWith: { first, _ in first })
		var searchesForLevel = [TypeAndHoleType: SeamTypesWithLevel.Search]()
		var framesHandedBack = [(frame: Int, declaration: DeclarationID, holeType: SeamSignature.HoleType, property: Property, handed: HandedAround)]()
		for (frame, declaration) in frames.enumerated().dropFirst() {
			guard let declaration, let property = world.graph.nodes[Int(declaration)].property else { continue }
			for holeType in holeTypes {
				guard let stepsBack = stepsBack(to: declaration, buildingBeneath: declarationsBeneath[frame], leadingTo: holeType, levels: levels, in: world) else { continue }
				var stepsWithoutLevel = Set<SeamLevelsOfSteps.Step>()
				steps += stepsBack.stepsFromOutsideLoop.count
				for step in stepsBack.stepsFromOutsideLoop where firstFrameByType[step.type, default: types.count] > frame {
					if typesWithLevelByHoleType[holeType]?.isLevel(of: step.type, handedOnBy: types[...frame], continuing: &searchesForLevel[TypeAndHoleType(type: step.type, holeType: holeType), default: SeamTypesWithLevel.Search()]) != true {
						// The type opens its level in neither function of a library type that it calls.
						stepsWithoutLevel.formUnion([step, step.inOtherFunction])
					}
				}
				let handed = handedAround(on: property, by: stepsBack, stepsWithoutLevel: stepsWithoutLevel, levels: levels, numbers: &numbers)
				if !handed.bound.isEmpty {
					handsNothingAroundByHoleType[holeType] = false
					loops.append(Loop(frame: frame, declaration: declaration, closedOnProperty: property, bound: handed.bound, numberedLabels: handed.labelsBound, place: SeamLevelsOfSteps.Place(holeType: holeType, handing: handing)))
				}
				if !handed.handedBack.isEmpty {
					framesHandedBack.append((frame, declaration, holeType, property, handed))
				}
			}
		}
		// What a type beneath the route hands back up to it is told once, by the first type it comes back to, and not where the
		// route itself leads through such a type.
		var labelsByHoleType = [SeamSignature.HoleType: NumberedLabels]()
		if !framesHandedBack.isEmpty {
			for loop in loops {
				labelsByHoleType[loop.place.holeType, default: NumberedLabels()].formUnion(loop.numberedLabels)
			}
		}
		for (frame, declaration, holeType, property, handed) in framesHandedBack {
			let labelsTold = labelsByHoleType[holeType] ?? NumberedLabels()
			// Most types of a loop hand back what the first of them does.
			if !handed.labelsHandedBack.isSubset(of: labelsTold) {
				steps += handed.handedBack.count
				var labels = labelsTold
				var numberedLabels = NumberedLabels()
				let bound = zip(handed.handedBack, handed.numbersHandedBack).compactMap { bound, number -> Bound? in
					guard labels.insert(number) else { return nil }
					numberedLabels.insert(number)
					return bound
				}
				labelsByHoleType[holeType] = labels
				loops.append(Loop(frame: frame, declaration: declaration, closedOnProperty: property, bound: bound, numberedLabels: numberedLabels, place: SeamLevelsOfSteps.Place(holeType: holeType, handing: handing)))
			}
		}
		return loops
	}

	/// Whether no loop can hand a level of an earlier round that leads to places of `holeType`, whatever route it is on. Asked for
	/// each route, which has `frameCount` frames. Once the routes have twice as many as the tree has parts and steps, every type of
	/// the loops is looked at, so that the routes that follow read no frame for nothing. A route that is handed something
	/// answers it too.
	private mutating func handsNothingAround(leadingTo holeType: SeamSignature.HoleType, beforeReading frameCount: Int, levels: SeamLevelsOfSteps) -> Bool {
		if let known = handsNothingAroundByHoleType[holeType] {
			return known
		} else {
			framesReadByHoleType[holeType, default: 0] += frameCount
			guard framesReadByHoleType[holeType, default: 0] > 2 * sizeOfTree else { return false }
			var steps = 0
			let place = SeamLevelsOfSteps.Place(holeType: holeType, handing: handing)
			let typesWithLevel = levels.typesWithLevel(leadingTo: holeType)
			let loopsByType = findLoopsByType()
			let loopByPart = findLoopsOfTypes().loopByPart
			let handsNothing = parts.indices.allSatisfy { firstPart in
				guard let type = typeByPart[firstPart], partsByType[type]?.first == firstPart, loopsByType[type] != nil, levels.hasLevel(type, leadingTo: holeType) else { return true }
				let stepsBuildingAgain = stepsBuildingAgain(type)
				return ([levels.steps(to: type, leadingTo: self.place(place, asReadInLoopsOf: type))] + (levels.stepsToPlainLevelsInSendableFunctions(to: type, leadingTo: holeType).map { [$0] } ?? [])).allSatisfy { stepsWithLevel in
					partsByType[type, default: []].allSatisfy { part in
						steps += partsAbove[part].count
						return !partsAbove[part].contains { loopByPart[$0] == loopByPart[part] && comesBackWithoutLevel(from: $0, to: part, stepsWithLevel: stepsWithLevel) }
					} && stepsBuildingAgain.allSatisfy { !(stepsWithLevel.contains($0) || stepsWithLevel.contains($0.inOtherFunction)) || typesWithLevel.isOnLoop($0.type, with: type) }
				}
			}
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			let handsNothingLeftOut = handsNothing && boundLeftOutOfMadeLevels(of: place, levels: levels).isEmpty
			handsNothingAroundByHoleType[holeType] = handsNothingLeftOut
			return handsNothingLeftOut
		}
	}

	private var framesReadByHoleType = [SeamSignature.HoleType: Int]()
	private var handsNothingAroundByHoleType = [SeamSignature.HoleType: Bool]()

	/// The steps that come back to `declaration` with a level for places of `holeType`, where the route goes on to
	/// `declarationBeneath`, or `nil` where no level of its type leads to one.
	private mutating func stepsBack(to declaration: DeclarationID, buildingBeneath declarationBeneath: DeclarationID?, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps, in world: TypeFactsGraph) -> StepsBack? {
		let key = FrameAndPlace(declaration: declaration, declarationBeneath: declarationBeneath, holeType: holeType)
		if let known = stepsBackByFrame[key] {
			return known
		} else {
			let type = world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
			guard levels.hasLevel(type, leadingTo: holeType) else {
				stepsBackByFrame.setValue(nil, for: key)
				return nil
			}
			let place = SeamLevelsOfSteps.Place(holeType: levels.firstPlace(withSameWaysAs: holeType), handing: handing)
			// A site inside a `@Sendable` function can hang on a level that isn’t `Sendable`, which its round makes anew.
			let stepsToPlainLevels: Set<SeamLevelsOfSteps.Step>? = switch handing {
			case .sendableLevel:
				declarationBeneath.flatMap { world.graph.nodes[Int($0)].property }.flatMap { levels.stepsToPlainLevelsInSendableFunctions(to: type, leadingTo: holeType, through: $0) }
			case .plainLevel: nil
			}
			let typesWithLevel = typesWithLevelByHoleType.removeValue(forKey: holeType) ?? levels.typesWithLevel(leadingTo: holeType)
			let placeOfLevels = stepsToPlainLevels == nil ? self.place(place, asReadInLoopsOf: type) : SeamLevelsOfSteps.Place(holeType: place.holeType, handing: .plainLevel)
			let steps = stepsToPlainLevels ?? levels.steps(to: type, leadingTo: placeOfLevels)
			// Whether any other type has a level says nothing about the ways round to `type`.
			let stepsFromOutsideLoop = stepsBuildingAgain(type).filter { (steps.contains($0) || steps.contains($0.inOtherFunction)) && !typesWithLevel.isOnLoop($0.type, with: type) }
			typesWithLevelByHoleType[holeType] = typesWithLevel
			let stepsBack = StepsBack(
				type: type,
				place: placeOfLevels,
				stepsWithLevel: steps,
				stepsFromOutsideLoop: stepsFromOutsideLoop,
				number: numberOfStepsBack,
			)
			numberOfStepsBack += 1
			stepsBackByFrame.setValue(stepsBack, for: key)
			return stepsBack
		}
	}

	/// `place` with the family of the levels that the types of the loops through `type` read for it. Where no type of the loops
	/// holds a `Sendable` builder itself, only fills open `@Sendable` functions, and each opens the level of its round. So the
	/// types read their plain levels there too (`WaysToPlaces.isInLoopWithSendableWay(from:to:)`).
	private mutating func place(_ place: SeamLevelsOfSteps.Place, asReadInLoopsOf type: TypeDescription) -> SeamLevelsOfSteps.Place {
		if findLoopsByType()[type]?.holdsSendableBuilder == false {
			SeamLevelsOfSteps.Place(holeType: place.holeType, handing: .plainLevel)
		} else {
			place
		}
	}

	/// The steps by which a loop builds `type` again, the ones that `comesBackWithoutLevel(from:to:stepsWithLevel:)` asks about on
	/// a way round. They are found once for each type, in proportion to the steps that build it.
	private mutating func stepsBuildingAgain(_ type: TypeDescription) -> Set<SeamLevelsOfSteps.Step> {
		if let known = stepsBuildingAgainByType[type] {
			return known
		} else {
			let loopByPart = findLoopsOfTypes().loopByPart
			var steps = 0
			var stepsBuildingAgain = Set<SeamLevelsOfSteps.Step>()
			for part in partsByType[type, default: []] {
				steps += partsAbove[part].count
				for source in partsAbove[part] where loopByPart[source] == loopByPart[part] {
					stepsBuildingAgain.formUnion(levelsByStep[NumberPair(source, part), default: []])
					if parts[source].isPlace {
						steps += partsAbove[source].count
						for call in partsAbove[source] {
							stepsBuildingAgain.formUnion(levelsByStep[NumberPair(call, source), default: []])
						}
					}
				}
			}
			GenerationWork.record(steps, by: .findingTypesWithLevel)
			stepsBuildingAgainByType[type] = stepsBuildingAgain
			return stepsBuildingAgain
		}
	}

	/// What the loops that close on `property` by `stepsBack` hand the type they come back to from an earlier round, where
	/// the route leaves the types of `stepsWithoutLevel` without a level.
	private mutating func handedAround(on property: Property, by stepsBack: StepsBack, stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>, levels: SeamLevelsOfSteps, numbers: inout LabelNumbers) -> HandedAround {
		let key = StepsBackOnRoute(number: stepsBack.number, stepsWithoutLevel: stepsWithoutLevel)
		if let known = handedAroundByStepsBack[key] {
			return known
		} else {
			let boundKey = TypeAndPlace(type: stepsBack.type, place: stepsBack.place, stepsWithoutLevel: stepsWithoutLevel)
			let bound: [Bound]
			if let known = boundOnWaysRound[boundKey] {
				bound = known
			} else {
				bound = boundOnWaysRound(to: Set(partsByType[stepsBack.type, default: []]), stepsWithLevel: stepsWithoutLevel.isEmpty ? stepsBack.stepsWithLevel : stepsBack.stepsWithLevel.subtracting(stepsWithoutLevel))
				boundOnWaysRound.setValue(bound, for: boundKey)
			}
			let handed = HandedAround(
				bound: bound.contains { $0.property.label != property.label } ? bound : [],
				handedBack: (boundBeforeEarlierLevels(of: SeamLevelsOfSteps.Place(holeType: stepsBack.place.holeType, handing: handing), levels: levels)[stepsBack.type, default: []] + boundLeftOutOfMadeLevels(of: SeamLevelsOfSteps.Place(holeType: stepsBack.place.holeType, handing: handing), levels: levels)[stepsBack.type, default: []]).filter { $0.property.label != property.label },
				comingBackFor: property.label,
				numbers: &numbers,
			)
			GenerationWork.record(handed.bound.count + handed.handedBack.count, by: .findingValuesMadeAnew)
			handedAroundByStepsBack.setValue(handed, for: key)
			return handed
		}
	}

	/// The steps of the seam's levels that a loop can come back to a frame of a route by.
	private struct StepsBack {
		let type: TypeDescription
		let place: SeamLevelsOfSteps.Place
		/// Those that lead to a level of `type`, as the type taking each has a level of its own.
		let stepsWithLevel: Set<SeamLevelsOfSteps.Step>
		/// Those of `stepsWithLevel` whose own type the loop builds but hands no new level, so that only the route can.
		let stepsFromOutsideLoop: Set<SeamLevelsOfSteps.Step>
		/// Its number among all that were found.
		let number: Int
	}

	private struct StepsBackOnRoute: Hashable {
		let number: Int
		let stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>
	}

	private struct TypeAndHoleType: Hashable {
		let type: TypeDescription
		let holeType: SeamSignature.HoleType
	}

	/// What one frame of a route is handed from an earlier round.
	private struct HandedAround {
		init(bound: [Bound], handedBack: [Bound], comingBackFor label: String, numbers: inout LabelNumbers) {
			self.bound = bound
			self.handedBack = handedBack
			for bound in bound where bound.property.label != label {
				labelsBound.insert(numbers.number(of: bound.property.label))
			}
			for bound in handedBack {
				let number = numbers.number(of: bound.property.label)
				numbersHandedBack.append(number)
				labelsHandedBack.insert(number)
			}
		}

		/// By a step that comes back without a level.
		let bound: [Bound]
		/// By a type beneath it that was handed the level of an earlier round.
		let handedBack: [Bound]
		/// The labels of `bound`, but the one that the frame is built for.
		private(set) var labelsBound = NumberedLabels()
		/// The number of each label of `handedBack`, in its order.
		private(set) var numbersHandedBack = [Int]()
		private(set) var labelsHandedBack = NumberedLabels()
	}

	private struct FrameAndPlace: Hashable {
		let declaration: DeclarationID
		let declarationBeneath: DeclarationID?
		let holeType: SeamSignature.HoleType
	}

	private var stepsBackByFrame = TableByKey<FrameAndPlace, StepsBack?>()
	private var numberOfStepsBack = 0
	private var handedAroundByStepsBack = TableByKey<StepsBackOnRoute, HandedAround>()
	private var typesWithLevelByHoleType = [SeamSignature.HoleType: SeamTypesWithLevel]()
	private var stepsBuildingAgainByType = [TypeDescription: Set<SeamLevelsOfSteps.Step>]()

	/// What the loops through a fill that come back to `declaration` can hand it from an earlier round, whichever steps have a level
	/// of their own: what `loops(along:toPlacesOf:levels:in:)` tells of a route is among it. A walk that goes down only some
	/// routes to a place asks it before the seam’s levels are known, so that one of them passes each such loop.
	///
	/// The loops are found once for the tree, in proportion to its steps.
	mutating func loops(comingBackTo declaration: DeclarationID, from root: DeclarationID, in world: TypeFactsGraph) -> ComingBack? {
		guard mayHoldLoop(in: world) else { return nil }
		_ = tree(from: root, in: world)
		return findLoopsByType()[world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable]?.comingBack
	}

	/// The loops through a fill that come back to a type.
	struct ComingBack {
		let type: TypeDescription
		/// The labels that something on the loops binds. The types of one loop share the set.
		let labelsBoundOnLoops: Set<String>
		/// Those labels in the order that the tree is read in.
		let labelsBoundOnLoopsInOrder: [String]
		/// The labels that the type binds itself, in each round anew.
		let labelsBoundByType: Set<String>
		/// Whether some step on them stands in a `@Sendable` function, which can leave a place `nil` that has no level there.
		let isInSendableFunction: Bool
	}

	/// A declaration on a route whose type a loop through a fill builds again inside a `@Sendable` function, by its position among
	/// the route’s frames, with the type that builds it there and every step of such loops that does.
	struct LoopInSendableFunction {
		fileprivate(set) var frame: Int
		let declaration: DeclarationID
		let property: Property
		let reenteringType: TypeDescription
		let reenteringSteps: Set<SeamLevelsOfSteps.Step>
		/// The loops that share a type, as one number.
		let component: Int32
	}

	/// What the loops through a fill do to a type that they come back to.
	private struct LoopsOfType {
		let comingBack: ComingBack
		/// The loops that share a type, as one number.
		let component: Int32
		/// The first type that builds the type again on such a loop with a step into a `@Sendable` function.
		var reenteringType: TypeDescription?
		/// Every step that builds it again on one.
		var reenteringSteps = Set<SeamLevelsOfSteps.Step>()
		/// Those of `reenteringSteps` that build it in a `@Sendable` function, which captures no plain level.
		var stepsInSendableFunctions = Set<SeamLevelsOfSteps.Step>()
		/// Whether some type of the loops holds a `Sendable` builder that leads on around them.
		let holdsSendableBuilder: Bool
	}

	/// The loops through a fill that come back to a declaration below the root on the route `frames` inside a `@Sendable`
	/// function, outermost first. `frames` are as for `loops(along:toPlacesOf:levels:in:)`, and the loops have to be those that
	/// hand on a `Sendable` level, as only their tree holds what `@Sendable` functions build.
	///
	/// The loops are found once for the tree, in proportion to its steps.
	mutating func loopsInSendableFunctions(along frames: [DeclarationID?], in world: TypeFactsGraph) -> [LoopInSendableFunction] {
		guard mayHoldLoop(in: world), let root = frames.first.flatMap(\.self) else { return [] }
		_ = tree(from: root, in: world)
		guard !stepsIntoSendableFunctions.isEmpty else { return [] }
		return frames.enumerated().dropFirst().compactMap { frame, declaration in
			guard let declaration, var loop = loopInSendableFunction(comingBackTo: declaration, in: world) else { return nil }
			loop.frame = frame
			return loop
		}
	}

	/// The loops that come back to `declaration` inside a `@Sendable` function, looked up once for it, at no frame yet.
	private mutating func loopInSendableFunction(comingBackTo declaration: DeclarationID, in world: TypeFactsGraph) -> LoopInSendableFunction? {
		if let known = loopInSendableFunctionByDeclaration[declaration] {
			return known
		} else {
			let node = world.graph.nodes[Int(declaration)]
			let loop: LoopInSendableFunction? = if let property = node.property, let loops = findLoopsByType()[node.scope.instantiable.concreteInstantiable], let reenteringType = loops.reenteringType {
				LoopInSendableFunction(frame: 0, declaration: declaration, property: property, reenteringType: reenteringType, reenteringSteps: loops.reenteringSteps, component: loops.component)
			} else {
				nil
			}
			loopInSendableFunctionByDeclaration[declaration] = .some(loop)
			return loop
		}
	}

	private var loopInSendableFunctionByDeclaration = [DeclarationID: LoopInSendableFunction?]()

	/// The loop that each part is on, where the parts that build one type are one, since they lead to the same: the first part of
	/// each type stands for all of them. Found once, in proportion to the steps of the tree.
	private mutating func findLoopsOfTypes() -> LoopsOfTypes {
		if let knownLoopsOfTypes {
			return knownLoopsOfTypes
		} else {
			var firstPart = Array(parts.indices)
			var typeByFirstPart = [Int: TypeDescription]()
			for (type, sameType) in partsByType {
				guard let first = sameType.min() else { continue }
				typeByFirstPart[first] = type
				for part in sameType {
					firstPart[part] = first
				}
			}
			var beneath = [[Int]](repeating: [], count: parts.count)
			for (part, first) in firstPart.enumerated() {
				beneath[first] += parts[part].beneath.map { firstPart[$0] }
			}
			GenerationWork.record(parts.reduce(parts.count) { $0 + $1.beneath.count }, by: .findingValuesMadeAnew)
			let loops = OrderedGraph(root: 0) { beneath[$0] }
			let loopsOfTypes = LoopsOfTypes(
				firstPart: firstPart,
				typeByFirstPart: typeByFirstPart,
				loopByPart: firstPart.map { first in loops.index(of: first).map { loops.componentByNode[$0] } },
			)
			knownLoopsOfTypes = loopsOfTypes
			return loopsOfTypes
		}
	}

	/// The declarations on the loops of the seam’s tree, and where each loop stands (`SeamValuesLeftOutOfLevels`).
	struct DeclarationsOnLoops {
		/// A declaration on a loop: of each label and type that declares it, the first in the order that the tree is read in.
		struct Declaration {
			let property: Property
			let declaringType: TypeDescription
			let declarationLocation: Dependency.DeclarationLocation?
			/// The loop that comes round past it, or `nil` where no step into it from outside names a property.
			let loop: Loop?
		}

		/// Where a loop comes back to a type or a filled place that the tree leads to from outside the loop.
		struct Loop {
			let closedOnProperty: Property
			let closedOnBuiltType: TypeDescription
			let closedOnDeclaringType: TypeDescription
			let reenteringType: TypeDescription
		}

		/// A place of a library type that a fill fills.
		struct FilledPlace {
			let hole: SeamSignature.Hole
			/// Whether the place is one of a further library type, for which the called one’s builders also lead to a level for what is
			/// built in `@Sendable` functions. Such a function builds the further type again, and its place with it.
			let isOnSendableLevelToo: Bool
		}

		fileprivate(set) var declarations = [Declaration]()
		/// The labels that each type of the seam’s own tree binds, with the types that declare them.
		fileprivate(set) var boundByType = [TypeDescription: [(label: String, declaringType: TypeDescription)]]()
		/// The places of a library type that each fill fills.
		let placesByFillStep: [SeamLevelsOfSteps.Step: [FilledPlace]]
		/// The steps by which the loops build each type of the seam’s own tree again, once `addStepsBuildingAgain(to:)` has found them.
		fileprivate(set) var stepsBuildingAgainByType = [TypeDescription: Set<SeamLevelsOfSteps.Step>]()
	}

	/// The declarations on the loops of the tree, or `nil` where no loop can come back through a fill. The tree is read once, and
	/// each loop’s steps once.
	mutating func declarationsOnLoops(from root: DeclarationID, in world: TypeFactsGraph) -> DeclarationsOnLoops? {
		guard mayHoldLoop(in: world) else { return nil }
		_ = tree(from: root, in: world)
		let loops = findLoopsOfTypes()
		func loop(of step: NumberPair) -> Int32? {
			loops.loopByPart[step.first].flatMap { $0 == loops.loopByPart[step.second] ? $0 : nil }
		}
		var steps = sizeOfTree
		// The step by which the tree first leads into each loop, and whether something on it leads back at all.
		var entryByLoop = [Int32: NumberPair]()
		var loopsComingBack = Set<Int32>()
		var visited: Set = [0]
		var toVisit = [0]
		var position = 0
		while position < toVisit.count {
			let source = toVisit[position]
			for target in parts[source].beneath {
				let step = NumberPair(source, target)
				if let loop = loop(of: step) {
					loopsComingBack.insert(loop)
				} else if let loop = loops.loopByPart[target], entryByLoop[loop] == nil, calledForByStep[step] != nil {
					entryByLoop[loop] = step
				}
				if visited.insert(target).inserted {
					toVisit.append(target)
				}
			}
			position += 1
		}
		guard !loopsComingBack.isEmpty else { return nil }
		var partsByLoop = [Int32: [Int]]()
		for part in parts.indices {
			if let loop = loops.loopByPart[part], loopsComingBack.contains(loop) {
				partsByLoop[loop, default: []].append(part)
			}
		}
		// The step by which each part of a loop first leads back to where the tree enters the loop.
		var stepBackByPart = [Int: NumberPair]()
		for (loop, partsOfLoop) in partsByLoop {
			guard let entry = entryByLoop[loop] else { continue }
			let entered = partsOfLoop.filter { loops.firstPart[$0] == loops.firstPart[entry.second] }
			var toVisit = [Int]()
			for part in entered {
				for source in partsAbove[part] where loops.loopByPart[source] == loop && stepBackByPart[source] == nil {
					stepBackByPart[source] = NumberPair(source, part)
					toVisit.append(source)
				}
			}
			var position = 0
			while position < toVisit.count {
				let part = toVisit[position]
				if loops.firstPart[part] != loops.firstPart[entry.second] {
					for source in partsAbove[part] where loops.loopByPart[source] == loop && stepBackByPart[source] == nil {
						stepBackByPart[source] = stepBackByPart[part]
						toVisit.append(source)
					}
				}
				position += 1
			}
			steps += partsOfLoop.reduce(partsOfLoop.count) { $0 + partsAbove[$1].count }
		}
		var declarationsOnLoops = DeclarationsOnLoops(placesByFillStep: placesByFillStep)
		var declaringTypesByLabel = [String: Set<TypeDescription>]()
		for part in parts.indices {
			let bound = bound(byPart: part)
			steps += bound.count
			if let type = typeByPart[part] {
				declarationsOnLoops.boundByType[type, default: []] += bound.map { ($0.property.label, $0.declaringType) }
			}
			guard let loop = loops.loopByPart[part], loopsComingBack.contains(loop) else { continue }
			for bound in bound where declaringTypesByLabel[bound.property.label, default: []].insert(bound.declaringType).inserted {
				declarationsOnLoops.declarations.append(DeclarationsOnLoops.Declaration(
					property: bound.property,
					declaringType: bound.declaringType,
					declarationLocation: bound.declarationLocation,
					loop: entryByLoop[loop].flatMap { entry in
						calledForByStep[entry].flatMap { calledFor in
							stepBackByPart[part].flatMap { calledForByStep[$0] }.map { calledForAgain in
								DeclarationsOnLoops.Loop(
									closedOnProperty: calledFor.property,
									closedOnBuiltType: typeByPart[entry.second] ?? parts[entry.second].type,
									closedOnDeclaringType: calledFor.type,
									reenteringType: calledForAgain.type,
								)
							}
						}
					},
				))
			}
		}
		GenerationWork.record(steps, by: .findingValuesLeftOutOfLevels)
		return declarationsOnLoops
	}

	/// Adds the steps by which the loops build each type again to `declarationsOnLoops`, which `declarationsOnLoops(from:in:)` found.
	/// A step of a type outside the loop only enters it, so the level that it opens is the first round’s own.
	mutating func addStepsBuildingAgain(to declarationsOnLoops: inout DeclarationsOnLoops) {
		let loopByPart = findLoopsOfTypes().loopByPart
		let loopsByType = partsByType.mapValues { parts in Set(parts.map { loopByPart[$0] }) }
		for (type, loops) in loopsByType {
			declarationsOnLoops.stepsBuildingAgainByType[type] = stepsBuildingAgain(type).filter { loopsByType[$0.type]?.isDisjoint(with: loops) == false }
		}
	}

	private struct LoopsOfTypes {
		/// For each part, the one that stands for all those of its type.
		let firstPart: [Int]
		let typeByFirstPart: [Int: TypeDescription]
		/// Parts on one loop lead to each other. A part on none has a number of its own.
		let loopByPart: [Int32?]
	}

	private var knownLoopsOfTypes: LoopsOfTypes?

	/// The types that some loop with a fill comes back to. The parts that build one type are one here (`findLoopsOfTypes()`).
	private mutating func findLoopsByType() -> [TypeDescription: LoopsOfType] {
		if let knownLoopsByType {
			return knownLoopsByType
		} else {
			let loopsOfTypes = findLoopsOfTypes()
			let (firstPart, typeByFirstPart, componentByPart) = (loopsOfTypes.firstPart, loopsOfTypes.typeByFirstPart, loopsOfTypes.loopByPart)
			let componentsThroughFills = Set(parts.indices.filter { parts[$0].isPlace }.compactMap { componentByPart[$0] })
			var componentsThroughSendableFunctions = Set<Int32>()
			var componentsHoldingSendableBuilders = Set<Int32>()
			for step in stepsIntoSendableFunctions {
				guard let component = componentByPart[step.first], component == componentByPart[step.second] else { continue }
				componentsThroughSendableFunctions.insert(component)
				if levelsByStep[step]?.contains(where: { $0.fill == nil && $0.property.propertyType.isSendable }) == true {
					componentsHoldingSendableBuilders.insert(component)
				}
			}
			var steps = parts.count + stepsIntoSendableFunctions.count
			var labelsByComponent = [Int32: Set<String>]()
			var labelsInOrderByComponent = [Int32: [String]]()
			var labelsByFirstPart = [Int: Set<String>]()
			for (part, component) in componentByPart.enumerated() {
				guard let component, componentsThroughFills.contains(component) else { continue }
				for bound in bound(byPart: part) {
					steps += 1
					if labelsByComponent[component, default: []].insert(bound.property.label).inserted {
						labelsInOrderByComponent[component, default: []].append(bound.property.label)
					}
					labelsByFirstPart[firstPart[part], default: []].insert(bound.property.label)
				}
			}
			var loopsByType = [TypeDescription: LoopsOfType]()
			for (part, type) in typeByFirstPart {
				guard let component = componentByPart[part], componentsThroughFills.contains(component) else { continue }
				loopsByType[type] = LoopsOfType(comingBack: ComingBack(
					type: type,
					labelsBoundOnLoops: labelsByComponent[component, default: []],
					labelsBoundOnLoopsInOrder: labelsInOrderByComponent[component, default: []],
					labelsBoundByType: labelsByFirstPart[part, default: []],
					isInSendableFunction: componentsThroughSendableFunctions.contains(component),
				), component: component, holdsSendableBuilder: componentsHoldingSendableBuilders.contains(component))
			}
			var componentsAskedTogether = [Int32: Set<Int32>]()
			for (source, part) in parts.enumerated() {
				guard let component = componentByPart[source], componentsThroughFills.contains(component), componentsThroughSendableFunctions.contains(component) else { continue }
				steps += part.beneath.count
				for target in part.beneath where componentByPart[target] == component {
					guard let type = typeByFirstPart[firstPart[target]] else { continue }
					if loopsByType[type]?.reenteringType == nil {
						loopsByType[type]?.reenteringType = part.type
					}
					// The call whose place the type fills has the step to it.
					let stepsToType = if part.isPlace {
						partsAbove[source].filter { componentByPart[$0] == component }.map { NumberPair($0, source) }
					} else {
						[NumberPair(source, target)]
					}
					for step in stepsToType {
						let levels = levelsByStep[step, default: []]
						loopsByType[type]?.reenteringSteps.formUnion(levels)
						// A function that builds the library type whose place is filled encloses the fill too.
						loopsByType[type]?.stepsInSendableFunctions.formUnion(stepsIntoSendableFunctions.contains(step) ? levels : levels.filter(\.property.propertyType.isSendable))
						// Types on two loops can call one library type with one fill, which only the second loop leads through.
						for caller in Set(levels.compactMap { loopsByType[$0.type]?.component }) where caller != component {
							componentsAskedTogether[component, default: []].insert(caller)
							componentsAskedTogether[caller, default: []].insert(component)
						}
					}
				}
			}
			// Of loops that are asked together, the smallest number stands for all.
			for component in componentsAskedTogether.keys.sorted() where knownGroupByComponent[component] == nil {
				knownGroupByComponent[component] = component
				var toVisit = [component]
				while let visited = toVisit.popLast() {
					for other in componentsAskedTogether[visited, default: []] where knownGroupByComponent[other] == nil {
						knownGroupByComponent[other] = component
						toVisit.append(other)
					}
				}
			}
			steps += componentsAskedTogether.values.reduce(0) { $0 + $1.count }
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			knownLoopsByType = loopsByType
			for (type, loops) in loopsByType {
				knownLoopsByGroup[knownGroupByComponent[loops.component] ?? loops.component, default: []].append((type, loops))
			}
			return loopsByType
		}
	}

	/// The types of which some later round, inside a `@Sendable` function, gets a level for places of `holeType` that lacks the
	/// value of `label`. Asked only once the tree is read.
	///
	/// A level that is passed along lacks only what the types bind between the function it belongs to and the step that uses it,
	/// since a level holds what was bound before that function returns it. A step into a `@Sendable` function captures no plain
	/// level, so its function makes every one that it needs anew, and these hold only what the step’s own case takes and what a
	/// called library type hands its place there. That loses nothing where the step enters the loops from a type outside them to
	/// which no value of `label` leads. Any other step makes the level of the type it builds from the one of the type that takes it, if that has a case
	/// for the step. If it has none, the step passes along the level that the functions around it have: the last one that a
	/// function of the built type itself was handed, or that was made anew.
	///
	/// A type beneath the loops gets its level from theirs, so what that one lacks, it lacks too.
	///
	/// Each step of the loops is taken once for the types’ own levels, and once for all levels that are passed along
	/// (`typesGettingTheirLevelBack(…)`). Each step beneath them is taken once, and so is each one
	/// outside them that leads on from where `label` is bound. Places with the same ways to them share the answer
	/// (`SeamLevelsOfSteps.firstPlace(withSameWaysAs:)`).
	///
	/// Only the types on the loops of `group` are told, and only their steps are taken, however many other loops the seam has.
	/// `addTypesBeneathLoops(…)` tells those beneath all of them.
	mutating func typesLosing(_ label: String, onLoopsOf group: Int32, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) -> Set<TypeDescription> {
		let loopsByType = parts.isEmpty ? [:] : findLoopsByType()
		func isBound(_ label: String, by type: TypeDescription) -> Bool {
			loopsByType[type]?.comingBack.labelsBoundByType.contains(label) == true
		}
		var plainSteps = [TypeDescription: [PlainStep]]()
		var typesLosing = Set<TypeDescription>()
		var typesPassedAlong = Set<TypeDescription>()
		var typesBuiltInSendableFunctions = Set<TypeDescription>()
		var steps = 0
		/// Whether a step that `type` takes into a `@Sendable` function can leave a value of `label` behind.
		func canLeaveValueBehind(_ type: TypeDescription) -> Bool {
			if loopsByType[type] != nil {
				return true
			} else {
				let typesOutsideLoops = knownTypesOutsideLoops[label] ?? typesOutsideLoops(knowing: label, loopsByType: loopsByType)
				knownTypesOutsideLoops[label] = typesOutsideLoops
				return typesOutsideLoops.contains(type)
			}
		}
		for (type, loops) in knownLoopsByGroup[group, default: []] {
			steps += loops.reenteringSteps.count
			for step in loops.reenteringSteps {
				let isInSendableFunction = loops.stepsInSendableFunctions.contains(step)
				if isInSendableFunction, canLeaveValueBehind(step.type) {
					// The levels that the function passes along come from outside it, so they lack what the called type binds before.
					typesBuiltInSendableFunctions.insert(type)
				}
				if isInSendableFunction, !levels.handsLevelToSendableFunction(at: step, leadingTo: holeType) {
					// What a called type hands its place goes into the level of the type that fills it alone.
					if canLeaveValueBehind(step.type), !levels.holdsLabel(label, madeAnewAt: step, leadingTo: holeType) {
						typesLosing.insert(type)
					}
				} else {
					let hasCase = levels.hasPlainLevel(for: step, leadingTo: holeType)
					plainSteps[step.type, default: []].append(PlainStep(type: type, hasCase: hasCase, holdsLabel: levels.holdsLabel(label, handedOnAt: step, isBoundByType: isBound(label, by: step.type), leadingTo: holeType)))
					if !hasCase, levels.hasPlainLevel(type, leadingTo: holeType) {
						typesPassedAlong.insert(type)
					}
				}
			}
		}
		if !typesPassedAlong.isEmpty {
			steps += typesBuiltInSendableFunctions.count + plainSteps.values.reduce(0) { $0 + $1.count }
			typesLosing.formUnion(Self.typesGettingTheirLevelBack(
				of: typesPassedAlong,
				typesBuiltInSendableFunctions: typesBuiltInSendableFunctions,
				typesBindingLabel: Set(plainSteps.keys.filter { isBound(label, by: $0) }),
				plainSteps: plainSteps,
			))
		}
		// A type’s own level makes the next type’s, where that one has a case for the step.
		var toVisit = Array(typesLosing)
		while let type = toVisit.popLast() {
			for step in plainSteps[type, default: []] where step.hasCase && !step.holdsLabel && typesLosing.insert(step.type).inserted {
				toVisit.append(step.type)
			}
		}
		GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
		return typesLosing
	}

	/// The number of the group of loops through a fill that come back to `type`. Loops are in one group where they share a type, or
	/// where a type on one takes a step of the other, whose level then makes that of the type built there. Other loops hand each
	/// other nothing.
	mutating func groupOfLoops(of type: TypeDescription) -> Int32? {
		(parts.isEmpty ? nil : findLoopsByType()[type]?.component).map { knownGroupByComponent[$0] ?? $0 }
	}

	/// The numbers of all groups of loops through a fill (`groupOfLoops(of:)`), in no order.
	mutating func groupsOfLoops() -> some Collection<Int32> {
		_ = parts.isEmpty ? [:] : findLoopsByType()
		return knownLoopsByGroup.keys
	}

	/// A step of the loops into a function that isn’t `@Sendable`, from the type that takes it to `type`.
	private struct PlainStep {
		let type: TypeDescription
		/// Whether the plain level of the type that takes the step has a case for it.
		let hasCase: Bool
		/// Whether the level that this case makes holds the label asked about.
		let holdsLabel: Bool
	}

	/// The types among `typesPassedAlong` that a step hands a level of their own from which the label’s value is missing: a
	/// `@Sendable` function on the way made it anew, or a type on the way binds the value.
	///
	/// Each step passes the levels of all types along but the one of the type it builds, where that has a case for the step. So a
	/// type `Room` gets a lacking level back at a step without a case, if a way leads to that step that doesn’t come past `Room`
	/// before: if `Room` isn’t on every way there. One tree of what is on every way answers that for all types, where following
	/// each type’s level by itself took every step again for each of them.
	///
	/// Wider than the rule: a type that binds the value counts for every level that is passed along on the loops, also for one
	/// that never comes past it. That can only refuse too much, and telling them apart takes a second walk.
	private static func typesGettingTheirLevelBack(of typesPassedAlong: Set<TypeDescription>, typesBuiltInSendableFunctions: Set<TypeDescription>, typesBindingLabel: Set<TypeDescription>, plainSteps: [TypeDescription: [PlainStep]]) -> Set<TypeDescription> {
		// The node 0 leads to each type that a `@Sendable` function builds, and to what a type binding the label builds.
		var nodesByType = [TypeDescription: Int]()
		var successors = [[Int]()]
		func node(of type: TypeDescription) -> Int {
			if let node = nodesByType[type] {
				return node
			} else {
				nodesByType[type] = successors.count
				successors.append([])
				return successors.count - 1
			}
		}
		for type in typesBuiltInSendableFunctions {
			let built = node(of: type)
			successors[0].append(built)
		}
		for (holder, steps) in plainSteps {
			let holderNode = node(of: holder)
			let built = steps.map { node(of: $0.type) }
			successors[holderNode] = built
			if typesBindingLabel.contains(holder) {
				successors[0] += built
			}
		}
		let waysToTypes = DominatorTree(immediateDominators: ImmediateDominators.find(from: 0, successors: successors, target: \.self), root: 0)
		var types = Set<TypeDescription>()
		for (holder, steps) in plainSteps {
			let holderNode = node(of: holder)
			for step in steps where !step.hasCase && typesPassedAlong.contains(step.type) {
				if typesBindingLabel.contains(holder) || waysToTypes.dominates(0, holderNode) && !waysToTypes.dominates(node(of: step.type), holderNode) {
					types.insert(step.type)
				}
			}
		}
		return types
	}

	/// The types outside the loops that bind `label` or are built beneath one that does, outside the loops too.
	private mutating func typesOutsideLoops(knowing label: String, loopsByType: [TypeDescription: LoopsOfType]) -> Set<TypeDescription> {
		func isOutsideLoops(_ part: Int) -> Bool {
			typeByPart[part].map { loopsByType[$0] == nil } ?? true
		}
		var toVisit = findPartsBinding()[label, default: []].filter(isOutsideLoops)
		var knowing = Set(toVisit)
		var steps = toVisit.count
		while let part = toVisit.popLast() {
			steps += parts[part].beneath.count
			toVisit += parts[part].beneath.filter { isOutsideLoops($0) && knowing.insert($0).inserted }
		}
		GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
		return Set(knowing.compactMap { typeByPart[$0] })
	}

	/// The parts that bind each label, in the order of the tree.
	private mutating func findPartsBinding() -> [String: [Int]] {
		if let knownPartsBinding {
			return knownPartsBinding
		} else {
			var partsBinding = [String: [Int]]()
			var steps = parts.count
			for part in parts.indices {
				let labels = Set(bound(byPart: part).map(\.property.label))
				steps += labels.count
				for label in labels {
					partsBinding[label, default: []].append(part)
				}
			}
			GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
			knownPartsBinding = partsBinding
			return partsBinding
		}
	}

	private var knownPartsBinding: [String: [Int]]?
	/// The answers of `typesOutsideLoops(knowing:loopsByType:)`, by the label.
	private var knownTypesOutsideLoops = [String: Set<TypeDescription>]()

	/// Adds to `typesLosing`, the types on loops of which some round gets a level without the value of `label`, those beneath the
	/// loops that get theirs from such a level: a type hands on what its own level lacks, unless it binds the value itself or the
	/// level takes it for the step. It takes each step beneath such a type once, and reads the declarations for the labels that a
	/// type binds once for all labels asked about.
	mutating func addTypesBeneathLoops(to typesLosing: inout Set<TypeDescription>, losing label: String, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) {
		guard !typesLosing.isEmpty else { return }
		let loopsByType = findLoopsByType()
		var steps = 0
		var toVisit = Array(typesLosing)
		while let type = toVisit.popLast() {
			let stepsBeneathLoops = findStepsBeneathLoops(of: loopsByType)
			guard stepsBeneathLoops.types.contains(type) else { continue }
			// Every part of a type binds the same. A library type has none, and the step says what it hands its place.
			let bound = partsByType[type]?.first.map { labelsBound(byPart: $0) }
			let isBoundByType = bound?.labels.contains(label) == true
			steps += bound?.declarationsRead ?? 0
			for step in levels.stepsOfPlainLevel(of: type, leadingTo: holeType) {
				let typesBeneath = stepsBeneathLoops.typesByStep[step, default: []]
				steps += 1 + typesBeneath.count
				guard !levels.holdsLabel(label, handedOnAt: step, isBoundByType: isBoundByType, leadingTo: holeType) else { continue }
				for typeBeneath in typesBeneath where typesLosing.insert(typeBeneath).inserted {
					toVisit.append(typeBeneath)
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
	}

	/// What each step that leads to a place through a type beneath the loops builds. What fills a library type’s place gets its
	/// level from the type that calls the library type. Each edge of the tree is read once.
	private mutating func findStepsBeneathLoops(of loopsByType: [TypeDescription: LoopsOfType]) -> StepsBeneathLoops {
		if let knownStepsBeneathLoops {
			return knownStepsBeneathLoops
		} else {
			var stepsBeneathLoops = StepsBeneathLoops()
			var steps = parts.count
			for (source, part) in parts.enumerated() {
				steps += part.beneath.count
				for target in part.beneath {
					// A step to a place says which type calls the place’s library type, and what fills it.
					for step in levelsByStep[NumberPair(source, target), default: []] {
						steps += 1
						guard let typeBeneath = step.fill?.filledType ?? typeByPart[target], loopsByType[typeBeneath] == nil else { continue }
						stepsBeneathLoops.typesByStep[step.inAnyFunction, default: []].insert(typeBeneath)
						stepsBeneathLoops.types.insert(step.type)
					}
				}
			}
			GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
			knownStepsBeneathLoops = stepsBeneathLoops
			return stepsBeneathLoops
		}
	}

	private struct StepsBeneathLoops {
		/// The types beneath the loops that each step builds (`SeamLevelsOfSteps.Step.inAnyFunction`).
		var typesByStep = [SeamLevelsOfSteps.Step: Set<TypeDescription>]()
		/// The types that take one of these steps.
		var types = Set<TypeDescription>()
	}

	private var knownStepsBeneathLoops: StepsBeneathLoops?

	/// Whether every round of `type` finds the levels made anew that lead to it, its own and those of the types that lead on to it
	/// through their plain level. A type without a plain level of its own takes the one of the type it leads on to.
	///
	/// Each step of the loops is taken once at most for a level, for all the types that find theirs together.
	mutating func canMakeLevelsAnew(before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps, known: inout LevelsFound) -> Bool {
		let loopsByType = findLoopsByType()
		var toVisit = [LevelTaken(taker: type, type: type)].filter { !known.levelsFound.contains($0) }
		var visited = Set(toVisit)
		var canMakeLevels = true
		var steps = 0
		// The steps of a type have no order, so the levels equally far back are all read before one that can’t be made ends the
		// search: the work is the same in every run.
		while canMakeLevels, !toVisit.isEmpty {
			var levelsBefore = [LevelTaken]()
			for level in toVisit {
				func levelsMakingIt() -> Set<SeamSignature.ScopeEnum.Key> {
					let levelsMakingIt = known.levelsMakingPlainLevels[level.type] ?? levelsMadeAnew(among: levels).levelsMakingPlainLevel(of: level.type, leadingTo: holeType)
					known.levelsMakingPlainLevels[level.type] = levelsMakingIt
					return levelsMakingIt
				}
				for step in loopsByType[level.taker]?.reenteringSteps ?? [] {
					steps += 1
					if loopsByType[level.taker]?.stepsInSendableFunctions.contains(step) != true {
						guard !levels.hasSendableLevel(for: step, to: level.type, leadingTo: holeType, levelsMakingIt: levelsMakingIt) else { continue }
						let before = LevelTaken(taker: step.type, type: levels.hasPlainLevel(for: step, leadingTo: holeType) ? step.type : level.type)
						if !known.levelsFound.contains(before), visited.insert(before).inserted {
							levelsBefore.append(before)
						}
					} else if !levels.canMakeLevelAnew(of: level.type, leadingTo: holeType, at: step, levelsMakingIt: levelsMakingIt) {
						canMakeLevels = false
					}
				}
			}
			toVisit = levelsBefore
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		if canMakeLevels {
			known.levelsFound.formUnion(visited)
		}
		return canMakeLevels
	}

	/// What `canMakeLevelsAnew(before:leadingTo:levels:known:)` found out about the types asked for so far, for one kind of place.
	struct LevelsFound {
		/// The levels that every round finds, with those that lead on to them.
		fileprivate var levelsFound = Set<LevelTaken>()
		/// The answers of `SeamLevelsMadeAnew.levelsMakingPlainLevel(of:leadingTo:)`.
		fileprivate var levelsMakingPlainLevels = [TypeDescription: Set<SeamSignature.ScopeEnum.Key>]()
	}

	fileprivate struct LevelTaken: Hashable {
		/// The type that takes the level.
		let taker: TypeDescription
		/// The type whose level it is.
		let type: TypeDescription
	}

	/// Labels that loops leading to a place bind, and that a level handed round one of the loops holds of an earlier round.
	struct LabelsOfEarlierRounds {
		/// Those that a level of an earlier round is handed on past.
		fileprivate(set) var labels = Set<String>()
		/// The parts that a step hands a level of an earlier round.
		fileprivate(set) var partsHandedEarlierLevel = Set<Int>()
		/// The labels that each such step into a part hands it anew all the same (`labelsHandedAnew(byPlace:toFillBuilding:stepsWithLevel:steps:)`).
		fileprivate(set) var labelsHandedAnewByPart = [Int: Set<String>]()
		/// The types that those parts build.
		fileprivate(set) var typesHandedEarlierLevel = Set<TypeDescription>()
		/// The same for every part that builds one of those types.
		fileprivate(set) var labelsHandedAnewByType = [TypeDescription: Set<String>]()
		/// Those of `labels` whose loop some way enters without the type that a step comes back to, so that the step hands the
		/// type a level that no round of it opened, each with the parts of such loops that bind it.
		fileprivate(set) var partsByLabelOfLevelsNoRoundOpened = [String: Set<Int>]()
		/// Those that a type binds only after what leads to the place, each with the parts that such a type leads to:
		/// the level that they are handed lacks the label.
		fileprivate(set) var partsWithoutLabelBoundLater = [String: Set<Int>]()
		/// The parts that lead to such a place.
		fileprivate var partsLeadingToPlace = PartsLeadingToPlace()

		/// Whether some type binds `label` only after what leads to the place.
		func isBoundLater(_ label: String) -> Bool {
			partsWithoutLabelBoundLater[label] != nil
		}

		/// Whether some loop binds `label` while a step of it hands on a level that no round opened.
		func isOfLevelNoRoundOpened(_ label: String) -> Bool {
			partsByLabelOfLevelsNoRoundOpened[label] != nil
		}
	}

	/// The labels that some loop binds and a level of an earlier round is handed on past, one that leads to `place`: the loops
	/// through a fill and those of the seam's own functions alike. Every step with a level of its own opens the round's, which
	/// holds what the round binds. Where a step comes back to a type without one, whatever else is bound in the same loops
	/// counts. What that type binds itself doesn’t where every way round passes it, and every way from the root to the step
	/// too, so that the step hands on that type’s own level. A way round past it leads to the place with a value that the
	/// type’s level doesn’t hold, and a step reached without it makes the type a level that drops what the type binds.
	///
	/// `owners` are the types that declare such a place. The tree is read once, on the first call. For each place only what leads
	/// to one of `owners` is read, so a library of many loops that each lead to a place of their own reads each loop for its own
	/// place alone.
	mutating func labelsBoundPastLevelOfEarlierRound(leadingTo place: SeamLevelsOfSteps.Place, of owners: Set<TypeDescription>, root: DeclarationID, levels: SeamLevelsOfSteps, in world: TypeFactsGraph) -> LabelsOfEarlierRounds {
		_ = tree(from: root, in: world)
		let loopByPart = loopByPart ?? ScopeGenerator.stronglyConnectedComponents(of: parts.map { Set($0.beneath) })
		self.loopByPart = loopByPart
		let partsLeadingToPlace = partsLeading(to: owners)
		var steps = 0
		var partsComingBack = Set<Int>()
		var typesComingBackByLoop = [Int: Set<TypeDescription>]()
		var loopsEnteredPastTypeComingBack = Set<Int>()
		var labels = LabelsOfEarlierRounds()
		for part in partsLeadingToPlace.parts where !parts[part].isPlace {
			let sources = partsAbove[part]
			let sourcesInLoop = sources.filter { loopByPart[$0] == loopByPart[part] }
			steps += sources.count
			guard !sourcesInLoop.isEmpty else { continue }
			for case let .type(instantiable) in parts[part].binders.prefix(1) {
				let type = instantiable.concreteInstantiable
				let stepsWithLevel = levels.steps(to: type, leadingTo: place)
				for source in sourcesInLoop where comesBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel) {
					let labelsHanded = labelsHandedAnew(byPlace: source, toFillBuilding: type, stepsWithLevel: stepsWithLevel, steps: &steps)
					labels.labelsHandedAnewByPart[part] = labels.labelsHandedAnewByPart[part]?.intersection(labelsHanded) ?? labelsHanded
					partsComingBack.insert(part)
					typesComingBackByLoop[loopByPart[part], default: []].insert(type)
					if !isBuiltOnlyBeneathType(ofPart: part, source) {
						loopsEnteredPastTypeComingBack.insert(loopByPart[part])
					}
				}
			}
		}
		if !typesComingBackByLoop.isEmpty {
			let loopsPastPartsComingBack = loopsWithout(partsComingBack, among: partsLeadingToPlace, loopByPart: loopByPart).union(loopsEnteredPastTypeComingBack)
			steps += partsLeadingToPlace.count
			var bindingTypesByLabelByLoop = [Int: [String: Set<TypeDescription>]]()
			for part in partsLeadingToPlace.parts where typesComingBackByLoop[loopByPart[part]] != nil {
				let isInLoopEnteredPastTypeComingBack = loopsEnteredPastTypeComingBack.contains(loopByPart[part])
				for bound in bound(byPart: part) {
					bindingTypesByLabelByLoop[loopByPart[part], default: [:]][bound.property.label, default: []].insert(bound.declaringType)
					if isInLoopEnteredPastTypeComingBack {
						labels.partsByLabelOfLevelsNoRoundOpened[bound.property.label, default: []].insert(part)
					}
					steps += 1
				}
			}
			for (loop, bindingTypesByLabel) in bindingTypesByLabelByLoop {
				let typesComingBack = typesComingBackByLoop[loop, default: []]
				for (label, bindingTypes) in bindingTypesByLabel where loopsPastPartsComingBack.contains(loop) || !typesComingBack.isSubset(of: bindingTypes) {
					labels.labels.insert(label)
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		labels.partsHandedEarlierLevel = partsComingBack
		labels.typesHandedEarlierLevel = types(ofParts: partsComingBack)
		for part in partsComingBack {
			let type = typeByPart[part] ?? parts[part].type
			let labelsHanded = labels.labelsHandedAnewByPart[part, default: []]
			labels.labelsHandedAnewByType[type] = labels.labelsHandedAnewByType[type]?.intersection(labelsHanded) ?? labelsHanded
		}
		labels.partsWithoutLabelBoundLater = partsWithoutLabelBoundLater(leadingTo: place, from: partsLeadingToPlace, levels: levels)
		labels.partsLeadingToPlace = partsLeadingToPlace
		return labels
	}

	/// The labels that the calls of a library type hand what fills its place from their own round, though the fill’s level is one
	/// of an earlier round. The builder that a call hands the type takes what the type binds as arguments (`window: { lamp in … }`),
	/// so the fill gets the `lamp` of the round that calls. Two kinds of calls lose it on the way and hand on none:
	/// - Those of a place that another library passes up, whose own code stands between the call and the type. Where only calls from
	///   outside the loop do that, they open its first round, and the loop’s own calls hand the value to every later one as long as
	///   each of them has a level to give.
	/// - Those of a loop in which no call has a level to give. Every round then makes one anew, whose builders drop their arguments.
	private mutating func labelsHandedAnew(byPlace place: Int, toFillBuilding type: TypeDescription, stepsWithLevel: Set<SeamLevelsOfSteps.Step>, steps: inout Int) -> Set<String> {
		guard parts[place].isPlace else { return [] }
		let calls = callsInLoop(ofPlace: place, steps: &steps)
		let stepsToFill = calls.stepsByFilledType[type, default: []]
		guard !stepsToFill.isDisjoint(with: stepsWithLevel),
		      calls.areAllOfItsType || calls.areAllInLoopOfItsType && stepsToFill.isSubset(of: stepsWithLevel)
		else { return [] }
		let labels = labelsHandedByPlace[place, default: []]
		steps += labels.count
		return labels
	}

	/// The calls that lead to the place of a library type.
	private struct CallsOfPlace {
		/// Whether each calls the type that declares the place.
		var areAllOfItsType = true
		/// Whether each in the place’s loop does.
		var areAllInLoopOfItsType = true
		/// The steps to the place’s fills from the calls in its loop, by the type that the fill builds.
		var stepsByFilledType = [TypeDescription: Set<SeamLevelsOfSteps.Step>]()
	}

	/// Reads the calls of a place once, however many fills and kinds of places ask for them.
	private mutating func callsInLoop(ofPlace place: Int, steps: inout Int) -> CallsOfPlace {
		if let known = knownCallsByPlace[place] {
			return known
		} else {
			var calls = CallsOfPlace()
			for call in partsAbove[place] {
				let isOfItsType = calledTypeByPart[call] == parts[place].type
				calls.areAllOfItsType = calls.areAllOfItsType && isOfItsType
				steps += 1
				guard loopByPart?[call] == loopByPart?[place] else { continue }
				calls.areAllInLoopOfItsType = calls.areAllInLoopOfItsType && isOfItsType
				for step in levelsByStep[NumberPair(call, place), default: []] {
					steps += 1
					if let fill = step.fill {
						calls.stepsByFilledType[fill.filledType, default: []].insert(step)
					}
				}
			}
			knownCallsByPlace[place] = calls
			return calls
		}
	}

	/// The parts from which some way leads to one kind of place, and the steps among them. A type of the way that leads to many
	/// other places too holds only the steps to this one here, so that reading the ways to each place reads no step of another’s.
	fileprivate struct PartsLeadingToPlace {
		/// In the order that the tree is read in.
		var parts = [Int]()
		/// The parts of the way that each leads to at once.
		var beneath = [Int: [Int]]()

		/// The parts and the steps.
		var count: Int {
			beneath.values.reduce(parts.count) { $0 + $1.count }
		}
	}

	/// The parts from which some way leads to one that builds one of `owners`, those included. An owner declares a place of the
	/// tree’s, so the tree has a part that builds it.
	private func partsLeading(to owners: Set<TypeDescription>) -> PartsLeadingToPlace {
		var leading = Set<Int>()
		var toVisit = [Int]()
		for owner in owners {
			for part in partsByType[owner, default: []] where leading.insert(part).inserted {
				toVisit.append(part)
			}
		}
		while let part = toVisit.popLast() {
			for source in partsAbove[part] where leading.insert(source).inserted {
				toVisit.append(source)
			}
		}
		var partsLeadingToPlace = PartsLeadingToPlace(parts: leading.sorted())
		for part in partsLeadingToPlace.parts {
			for source in partsAbove[part] {
				partsLeadingToPlace.beneath[source, default: []].append(part)
			}
		}
		GenerationWork.record(partsLeadingToPlace.count, by: .findingValuesMadeAnew)
		return partsLeadingToPlace
	}

	/// The labels that some type binds only after it builds what leads on, each with the parts that it leads to there.
	private func partsWithoutLabelBoundLater(leadingTo place: SeamLevelsOfSteps.Place, from partsLeadingToPlace: PartsLeadingToPlace, levels: SeamLevelsOfSteps) -> [String: Set<Int>] {
		let labelsBoundLater = levels.labelsBoundLater(leadingTo: place)
		guard !labelsBoundLater.isEmpty else { return [:] }
		var steps = 0
		var partsByLabel = [String: Set<Int>]()
		for source in partsLeadingToPlace.parts {
			for target in partsLeadingToPlace.beneath[source, default: []] {
				steps += 1
				for step in levelsByStep[NumberPair(source, target), default: []] {
					for label in labelsBoundLater[step.inAnyFunction, default: []] {
						partsByLabel[label, default: []].insert(target)
						steps += 1
					}
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return partsByLabel
	}

	/// The labels of an earlier round's values that its levels lead each type to: those that a step hands such a level, and what
	/// these lead to until a type binds the label anew. What the type handed the level binds itself, that level lacks.
	///
	/// All of `labels` are followed at once (`handOn(_:handingOnAllAt:)`).
	mutating func labelsOfEarlierValues(in labels: LabelsOfEarlierRounds) -> LabelsByType {
		var reaching = LabelsByPart(labels: labels.labels, partsInOrder: fromTheRootDown(labels.partsLeadingToPlace), beneath: labels.partsLeadingToPlace.beneath)
		reaching.insertAllLabels(at: labels.partsHandedEarlierLevel) { labels.labelsHandedAnewByPart[$0] ?? [] }
		return handOn(reaching, handingOnAllAt: labels.partsHandedEarlierLevel.contains)
	}

	/// The labels of `partsByLabelOfLevelsNoRoundOpened` for each type that one of their loops leads to: a place of the type is
	/// `nil` in the level that no round opened, whatever a type between them binds.
	mutating func labelsOfLevelsNoRoundOpened(in labels: LabelsOfEarlierRounds) -> LabelsByType {
		guard !labels.partsByLabelOfLevelsNoRoundOpened.isEmpty else { return LabelsByType(positionByLabel: [:], wordsByType: [:]) }
		var reaching = LabelsByPart(labels: labels.partsByLabelOfLevelsNoRoundOpened.keys, partsInOrder: fromTheRootDown(labels.partsLeadingToPlace), beneath: labels.partsLeadingToPlace.beneath)
		for (label, parts) in labels.partsByLabelOfLevelsNoRoundOpened {
			reaching.insert(label, at: parts)
		}
		return handOn(reaching) { _ in true }
	}

	private func types(ofParts parts: Set<Int>) -> Set<TypeDescription> {
		Set(parts.lazy.map { typeByPart[$0] ?? self.parts[$0].type })
	}

	/// The labels that each type's level lacks, since a type before it binds them only after what leads on: a place there would
	/// hand on what an earlier round or the root bound. Such a type can be on a loop or beneath one, as a loop’s type can hold a
	/// type that never leads back to it. A type on the way that binds a label anew hands on its own. The label alone decides, since
	/// a nearer declaration of it hides each farther one, whatever its type or form.
	///
	/// All labels are followed at once (`handOn(_:handingOnAllAt:)`).
	mutating func labelsLacking(in labels: LabelsOfEarlierRounds) -> LabelsByType {
		var lacking = LabelsByPart(labels: labels.partsWithoutLabelBoundLater.keys, partsInOrder: fromTheRootDown(labels.partsLeadingToPlace), beneath: labels.partsLeadingToPlace.beneath)
		for (label, parts) in labels.partsWithoutLabelBoundLater {
			lacking.insert(label, at: parts)
		}
		return handOn(lacking) { _ in false }
	}

	/// What `labelsByPart` holds, handed on to all that each part leads to, until a type binds the label anew. A part for which
	/// `handsOnAll` is true hands on also what it binds itself.
	///
	/// All labels are followed at once, as one set for each part. Each pass takes the parts that were handed something new, from
	/// the root down (`fromTheRootDown(_:)`), so what one hands on reaches all beneath it in the same pass, and only the step
	/// that closes a loop needs another. Where each type leads back to the one before, there are as many passes as types, each
	/// with the few types that wait (`PartsWaiting`). Joining two sets takes one step for each 64 labels.
	private mutating func handOn(_ labelsByPart: LabelsByPart, handingOnAllAt handsOnAll: (Int) -> Bool) -> LabelsByType {
		var labels = labelsByPart
		let wordCount = labels.wordCount
		let partsInOrder = labels.partsInOrder
		var steps = labels.steps
		var waiting = PartsWaiting(partCount: partsInOrder.count)
		for part in partsInOrder.indices where (0..<wordCount).contains(where: { labels.words[part * wordCount + $0] != 0 }) {
			waiting.insert(part, handedBy: nil)
		}
		var handedOn = [UInt64](repeating: 0, count: wordCount)
		while let part = waiting.popFirst() {
			for word in 0..<wordCount {
				handedOn[word] = labels.words[part * wordCount + word]
			}
			steps += wordCount
			if !handsOnAll(partsInOrder[part]) {
				let labelsBound = labelsBoundOnEveryWay(byPart: partsInOrder[part])
				steps += labelsBound.count
				for label in labelsBound {
					if let position = labels.positionByLabel[label] {
						handedOn[position / 64] &= ~(1 << UInt64(position % 64))
					}
				}
			}
			for target in labels.beneath[part] {
				steps += wordCount
				for word in 0..<wordCount where handedOn[word] & ~labels.words[target * wordCount + word] != 0 {
					labels.words[target * wordCount + word] |= handedOn[word]
					waiting.insert(target, handedBy: part)
				}
			}
		}
		steps += partsInOrder.count * wordCount
		var wordsByType = [TypeDescription: [UInt64]]()
		for part in partsInOrder.indices {
			for word in 0..<wordCount where labels.words[part * wordCount + word] != 0 {
				wordsByType[typeByPart[partsInOrder[part]] ?? parts[partsInOrder[part]].type, default: [UInt64](repeating: 0, count: wordCount)][word] |= labels.words[part * wordCount + word]
				steps += 1
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return LabelsByType(positionByLabel: labels.positionByLabel, wordsByType: wordsByType)
	}

	/// The parts whose levels were handed something that they have not handed on, by their numbers from the root down. The least
	/// one of a pass comes first, and a part that a later one hands something waits for the next pass. It is a heap: taking a
	/// part costs the logarithm of how many wait.
	struct PartsWaiting {
		init(partCount: Int) {
			isWaiting = [Bool](repeating: false, count: partCount)
		}

		/// Has `part` wait, in the pass of the part that hands it something where that one comes before it.
		mutating func insert(_ part: Int, handedBy source: Int?) {
			guard !isWaiting[part] else { return }
			isWaiting[part] = true
			if let source, part <= source {
				turns.append((pass + 1) * isWaiting.count + part)
			} else {
				turns.append(pass * isWaiting.count + part)
			}
			var child = turns.count - 1
			while child > 0, turns[child] < turns[(child - 1) / 2] {
				turns.swapAt(child, (child - 1) / 2)
				child = (child - 1) / 2
			}
		}

		mutating func popFirst() -> Int? {
			guard let turn = turns.first else { return nil }
			turns.swapAt(0, turns.count - 1)
			turns.removeLast()
			var parent = 0
			while parent * 2 + 1 < turns.count {
				let left = parent * 2 + 1
				let least = left + 1 < turns.count && turns[left + 1] < turns[left] ? left + 1 : left
				guard turns[least] < turns[parent] else { break }
				turns.swapAt(least, parent)
				parent = least
			}
			pass = turn / isWaiting.count
			isWaiting[turn % isWaiting.count] = false
			return turn % isWaiting.count
		}

		private var isWaiting: [Bool]
		private var pass = 0
		/// Each waiting part’s pass and number as one, `pass * partCount + part`, none before its parent, which stands at half its
		/// position.
		private var turns = [Int]()
	}

	/// `partsLeadingToPlace`, each before those that it leads to, but for the step that closes a loop.
	private func fromTheRootDown(_ partsLeadingToPlace: PartsLeadingToPlace) -> [Int] {
		var order = [Int]()
		order.reserveCapacity(partsLeadingToPlace.parts.count)
		var toEnter = Set(partsLeadingToPlace.parts)
		for start in partsLeadingToPlace.parts where toEnter.remove(start) != nil {
			var way = [(part: start, next: 0)]
			while let (part, next) = way.last {
				if let beneath = partsLeadingToPlace.beneath[part], next < beneath.count {
					way[way.count - 1].next += 1
					let target = beneath[next]
					if toEnter.remove(target) != nil {
						way.append((target, 0))
					}
				} else {
					order.append(part)
					way.removeLast()
				}
			}
		}
		return order.reversed()
	}

	/// Labels for each of some parts of a tree, as one bit for each label, before they are handed on (`handOn(_:handingOnAllAt:)`).
	private struct LabelsByPart {
		/// - Parameters:
		///   - partsInOrder: The parts that can take labels, each before those that it leads to, but for the step that closes a loop.
		///   - beneath: The parts that each leads to.
		init(labels: some Sequence<String>, partsInOrder: [Int], beneath: [Int: [Int]]) {
			var positionByLabel = [String: Int]()
			for (position, label) in labels.sorted().enumerated() {
				positionByLabel[label] = position
			}
			var positionByPart = [Int: Int](minimumCapacity: partsInOrder.count)
			for (position, part) in partsInOrder.enumerated() {
				positionByPart[part] = position
			}
			self.partsInOrder = partsInOrder
			self.beneath = partsInOrder.map { part in beneath[part, default: []].compactMap { positionByPart[$0] } }
			self.positionByPart = positionByPart
			self.positionByLabel = positionByLabel
			wordCount = (positionByLabel.count + 63) / 64
			words = [UInt64](repeating: 0, count: partsInOrder.count * wordCount)
			steps = self.beneath.reduce(partsInOrder.count) { $0 + $1.count }
		}

		let partsInOrder: [Int]
		/// The positions in `partsInOrder` of those that each leads to.
		let beneath: [[Int]]
		/// Each label by its bit.
		let positionByLabel: [String: Int]
		/// How many words hold one part’s labels.
		let wordCount: Int
		/// The labels of each part, one part after the other, in the order of `partsInOrder`.
		var words: [UInt64]
		/// How many parts, steps between them and labels at a part this was made from.
		private(set) var steps: Int

		private let positionByPart: [Int: Int]

		/// Gives `label` to each of `parts` that can take labels.
		mutating func insert(_ label: String, at parts: Set<Int>) {
			steps += parts.count
			guard let position = positionByLabel[label] else { return }
			for part in parts.compactMap({ positionByPart[$0] }) {
				words[part * wordCount + position / 64] |= 1 << UInt64(position % 64)
			}
		}

		/// Gives every label to each of `parts` that can take labels, but for those that `labelsLeftOut` names for the part.
		mutating func insertAllLabels(at parts: Set<Int>, but labelsLeftOut: (Int) -> Set<String>) {
			steps += parts.count * wordCount
			for (id, part) in parts.compactMap({ id in positionByPart[id].map { (id, $0) } }) {
				for word in 0..<wordCount {
					words[part * wordCount + word] = word < wordCount - 1 || positionByLabel.count.isMultiple(of: 64) ? .max : (1 << UInt64(positionByLabel.count % 64)) - 1
				}
				for label in labelsLeftOut(id) {
					steps += 1
					if let position = positionByLabel[label] {
						words[part * wordCount + position / 64] &= ~(1 << UInt64(position % 64))
					}
				}
			}
		}
	}

	/// Labels for each type of a tree, as one bit for each label.
	struct LabelsByType {
		fileprivate let positionByLabel: [String: Int]
		fileprivate let wordsByType: [TypeDescription: [UInt64]]

		func contains(_ label: String, for type: TypeDescription) -> Bool {
			guard let position = positionByLabel[label], let words = wordsByType[type] else { return false }
			return words[position / 64] & (1 << UInt64(position % 64)) != 0
		}

		/// The labels of `type` as bits, which types of the same labels share.
		func words(for type: TypeDescription) -> [UInt64]? {
			wordsByType[type]
		}

		/// The labels that `words` stand for.
		func labels(of words: [UInt64]) -> Set<String> {
			Set(positionByLabel.lazy.filter { words[$0.value / 64] & (1 << UInt64($0.value % 64)) != 0 }.map(\.key))
		}
	}

	/// What a loop comes back to as one: the declarations of one property of one type, or a type wherever it fills a place. The
	/// place itself is a part of its own, told apart by what fills it and by the library type whose place it is.
	private enum PartID: Hashable {
		case declared(CycleID)
		case filling(TypeDescription)
		case place(DeclarationID, of: TypeDescription)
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
	fileprivate struct Bound {
		let property: Property
		let declaringType: TypeDescription
		let declarationLocation: Dependency.DeclarationLocation?
		var reenteringType: TypeDescription
	}

	private let handing: Handing

	private struct TypeAndPlace: Hashable {
		let type: TypeDescription
		let place: SeamLevelsOfSteps.Place
		/// The steps whose type a route leaves without a level.
		let stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>
	}

	/// The property that a call is made for, and the type that declares it.
	private struct CallingProperty: Hashable {
		let type: TypeDescription
		let property: Property
	}

	private var parts = [Part]()
	private var partByDeclaration = [DeclarationID: Int]()
	/// The parts that build each type, whichever property it is built for. They all take the one level of the type.
	private var partsByType = [TypeDescription: [Int]]()
	/// The tree's parts, once it is read, and for each those that lead to it.
	private var knownTree: OrderedGraph<Int>?
	/// How many parts and steps the tree has.
	private var sizeOfTree = 0
	private var partsAbove = [[Int]]()
	/// What the types of a part build on each step to another, by the two parts, the one that builds first. A step that has none is from a library type to its own place, or
	/// to a call of one, whose fills' steps say it.
	private var levelsByStep = [NumberPair: Set<SeamLevelsOfSteps.Step>]()
	/// The steps whose target a `@Sendable` function builds, where such steps are read at all (`Handing`).
	private var stepsIntoSendableFunctions = Set<NumberPair>()
	/// The places of the library type that a type calls for a property which one type fills, by that step, in whichever function the
	/// library type builds them.
	private var placesByFillStep = [SeamLevelsOfSteps.Step: [DeclarationsOnLoops.FilledPlace]]()
	/// The property that each step to a part is for, with the type that declares it: for a place that is filled, the place itself.
	private var calledForByStep = [NumberPair: CallingProperty]()
	/// The labels that the called library type hands what fills its place, by the place’s part: those of each such place.
	private var labelsHandedByPlace = [Int: Set<String>]()
	private var knownCallsByPlace = [Int: CallsOfPlace]()
	private var knownLoopsByType: [TypeDescription: LoopsOfType]?
	/// `knownLoopsByType` by the group of the loops (`groupOfLoops(of:)`).
	private var knownLoopsByGroup = [Int32: [(type: TypeDescription, loops: LoopsOfType)]]()
	/// The group of each `LoopsOfType.component` that is asked together with another.
	private var knownGroupByComponent = [Int32: Int32]()
	private var boundOnWaysRound = TableByKey<TypeAndPlace, [Bound]>()
	private var knownLevelsMadeAnew: SeamLevelsMadeAnew?
	private var boundLeftOutOfMadeLevelsByPlace = [SeamLevelsOfSteps.Place: [TypeDescription: [Bound]]]()
	private var boundBeforeEarlierLevelsByPlace = [SeamLevelsOfSteps.Place: [TypeDescription: [Bound]]]()
	/// The loop that each part is on, by the parts' numbers: parts on one lead to each other.
	private var loopByPart: [Int]?
	/// Which types every way from the root to a part passes, with the part that stands for all those of its type.
	private var waysFromRoot: (tree: DominatorTree, firstPart: [Int])?
	private var boundByPart = [Int: [Bound]]()
	private var labelsBoundByPart = [Int: Set<String>]()
	private var labelsBoundOnEveryWayByPart = [Int: Set<String>]()
	/// The type that a part builds, for each that `partsByType` holds.
	private var typeByPart = [Int: TypeDescription]()
	/// The library type that a part calls, for each part that is such a call.
	private var calledTypeByPart = [Int: TypeDescription]()

	private var knownMayHoldLoop: Bool?

	/// Whether the seam's tree has a filled place, and a loop or a fill that is entered again, which the world's loops leave out.
	/// Without them no loop comes back through a fill, and the tree is never read. The declarations are looked at once.
	private mutating func mayHoldLoop(in world: TypeFactsGraph) -> Bool {
		if let knownMayHoldLoop {
			return knownMayHoldLoop
		} else {
			let mayHoldLoop = !world.fills.isEmpty && (world.graph.holdsReenteredFill || world.graph.nodes.indices.contains(where: world.graph.isOnCycle))
			knownMayHoldLoop = mayHoldLoop
			return mayHoldLoop
		}
	}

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
			sizeOfTree = parts.reduce(parts.count) { $0 + $1.beneath.count }
			knownTree = tree
			return tree
		}
	}

	private mutating func readTree(from root: DeclarationID, in world: TypeFactsGraph) -> OrderedGraph<Int> {
		var numberByPartID = TableByKey<PartID, Int>()
		var toVisit = [DeclarationID]()
		var steps = 0
		var callingProperties = [DeclarationID: TableByKey<CallingProperty, Void>]()
		var filledPlaces = [(step: NumberPair, call: DeclarationID, hole: SeamSignature.Hole, filled: DeclarationID)]()
		var placesByDeclaration = [DeclarationID: [TypeDescription: Int]]()
		/// What fills a place and isn’t itself another library type.
		var fillingByDeclaration = [DeclarationID: Int]()
		var firstPlaceByFill = TableByKey<SeamLevelsOfSteps.Fill, Int>()
		/// The places of the library type that one fill fills together, by the part that they are.
		var fillKeysByPlace = [Int: Set<String>]()
		/// The number of the part `id`, for which `binders` bind too.
		func part(_ id: PartID, of type: TypeDescription, isPlace: Bool, boundBy binders: [Binder]) -> Int {
			let part = numberByPartID[id] ?? parts.count
			if part == parts.count {
				parts.append(Part(type: type, isPlace: isPlace))
				numberByPartID.setValue(part, for: id)
				if case let .type(instantiable) = binders.first {
					partsByType[instantiable.concreteInstantiable, default: []].append(part)
					typeByPart[part] = instantiable.concreteInstantiable
				} else if case let .callOfSeam(instantiable) = binders.first {
					calledTypeByPart[part] = instantiable.concreteInstantiable
				}
			}
			parts[part].binders += binders
			steps += 1
			return part
		}
		/// The number of the part that leads to `declaration`, which notes on the declaration's first read what it binds. A fill that
		/// a call passes on by name (`isPassedOn`) is the one around that call, whose part leads to all beneath it already.
		func part(of declaration: DeclarationID, filling hole: SeamSignature.Hole?, isPassedOn: Bool) -> Int {
			if let hole, let filling = fillingByDeclaration[declaration], placesByDeclaration[declaration]?[hole.scopeSeamType] == nil {
				// What fills this place fills one of another library type too.
				let place = part(.place(declaration, of: hole.scopeSeamType), of: hole.scopeSeamType, isPlace: true, boundBy: [.place(hole, reenteringType: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable)])
				placesByDeclaration[declaration, default: [:]][hole.scopeSeamType] = place
				fillKeysByPlace[place] = [hole.fillKey]
				parts[place].beneath.append(filling)
				return place
			} else if let hole, let place = placesByDeclaration[declaration]?[hole.scopeSeamType] {
				// Another way through the library type to what the same fill fills. It can bind what the ways before it only hand on.
				if fillKeysByPlace[place, default: []].insert(hole.fillKey).inserted {
					parts[place].binders.append(.place(hole, reenteringType: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable))
					steps += 1
				}
				return place
			} else if let known = partByDeclaration[declaration] {
				return known
			} else {
				let scope = world.graph.nodes[Int(declaration)].scope
				let type = scope.instantiable.concreteInstantiable
				let isAnotherSeam = declaration != root && (scope.seamCall != nil || scope.publicMockCall != nil)
				let binder: Binder = isAnotherSeam ? .callOfSeam(scope.instantiable) : .type(scope.instantiable)
				let fill = hole.map { SeamLevelsOfSteps.Fill(calledType: $0.scopeSeamType, holeType: $0.holeType, isSendable: SeamSignature.ScopeEnum.rootKey(of: $0).isSendable, filledType: type) }
				if isPassedOn, let hole, let around = fill.flatMap({ firstPlaceByFill[$0] }) {
					placesByDeclaration[declaration, default: [:]][hole.scopeSeamType] = around
					return around
				}
				toVisit.append(declaration)
				guard let hole, let fill else {
					let declared = part(.declared(world.cycle(of: declaration)), of: type, isPlace: false, boundBy: [binder])
					partByDeclaration[declaration] = declared
					return declared
				}
				let binderAbovePlace = Binder.place(hole, reenteringType: type)
				let place = part(.place(declaration, of: hole.scopeSeamType), of: hole.scopeSeamType, isPlace: true, boundBy: isAnotherSeam ? [binder, binderAbovePlace] : [binderAbovePlace])
				placesByDeclaration[declaration, default: [:]][hole.scopeSeamType] = place
				fillKeysByPlace[place] = [hole.fillKey]
				firstPlaceByFill.setValue(firstPlaceByFill[fill] ?? place, for: fill)
				if isAnotherSeam {
					partByDeclaration[declaration] = place
				} else {
					let filling = part(.filling(type), of: hole.scopeSeamType, isPlace: false, boundBy: [binder])
					partByDeclaration[declaration] = filling
					fillingByDeclaration[declaration] = filling
					parts[place].beneath.append(filling)
				}
				return place
			}
		}
		_ = part(of: root, filling: nil, isPassedOn: false)
		var stepsRead = Set<NumberPair>()
		while let declaration = toVisit.popLast() {
			guard let source = partByDeclaration[declaration] else { continue }
			let targets = world.edges(from: declaration)
			steps += targets.count
			for (index, (target, edge)) in zip(targets, world.edgeFacts(from: declaration)).enumerated() {
				// A fill that is `@Sendable` only since a call that closes the loop makes it so still takes its level from its caller.
				let isInSendableFunction = edge.opens.opensSendableFunction
				if case .plainLevel = handing, isInSendableFunction {
					continue
				}
				let node = world.graph.nodes[Int(target)]
				// A fill that a call passes on by name is a step too: a `@Sendable` function around the call builds it once more.
				guard node.key.leaf == .none else { continue }
				// The scope's fill edges follow its property edges (`SeamSiteWalk.filledHole(ofEdge:)`).
				let hole = node.key.isFill ? world.graph.nodes[Int(declaration)].scope.hole(ofFillBeforeLast: targets.count - 1 - index) : nil
				let beneath = part(of: target, filling: hole, isPassedOn: world.graph.isReentered(world.graph.edgeOffset(of: Int(declaration)) + index))
				// Several declarations of one part can lead to the same one beneath it.
				if stepsRead.insert(NumberPair(source, beneath)).inserted {
					parts[source].beneath.append(beneath)
				}
				if isInSendableFunction {
					stepsIntoSendableFunctions.insert(NumberPair(source, beneath))
				}
				if let hole {
					filledPlaces.append((NumberPair(source, beneath), call: declaration, hole: hole, filled: target))
				}
				if let property = hole?.property ?? node.property, calledForByStep[NumberPair(source, beneath)] == nil {
					calledForByStep[NumberPair(source, beneath)] = CallingProperty(type: hole?.ownerType ?? world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable, property: property)
				}
				if node.scope.seamCall != nil || node.scope.publicMockCall != nil {
					// A library type that fills a place has a level of its own for what its places are filled with, and so has a type
					// that another module’s public mock builds.
					let callingType = (hole == nil ? world.graph.nodes[Int(declaration)] : node).scope.instantiable.concreteInstantiable
					if let property = hole?.property ?? node.property {
						callingProperties[target, default: TableByKey()].setValue((), for: CallingProperty(type: callingType, property: property))
					}
				} else if hole == nil, let property = node.property {
					levelsByStep[NumberPair(source, beneath), default: []].insert(SeamLevelsOfSteps.Step(
						type: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable,
						property: property,
						fill: nil,
					))
				}
			}
		}
		var buildersFilledByCall = [DeclarationID: Set<SeamSignature.ScopeEnum.Key>]()
		for place in filledPlaces {
			buildersFilledByCall[place.call, default: []].insert(place.hole.builderKey)
		}
		var fillKeysByStep = [SeamLevelsOfSteps.Step: Set<String>]()
		for place in filledPlaces {
			// Where both builders that a call takes lead to the place, a loop can come back through the other one, on a way that hands
			// on less than the first. So only what each way hands on counts then.
			let isBehindBothBuilders = buildersFilledByCall[place.call]?.contains(place.hole.builderKey.ofOtherBuilder) == true
			let labelsHanded = isBehindBothBuilders ? place.hole.labelsHandedOnEveryWay : Set(place.hole.fields.map(\.property.label))
			labelsHandedByPlace[place.step.second] = labelsHandedByPlace[place.step.second]?.intersection(labelsHanded) ?? labelsHanded
			steps += labelsHanded.count
			for calling in callingProperties[place.call]?.keys ?? [] {
				let step = SeamLevelsOfSteps.Step(
					type: calling.type,
					property: calling.property,
					fill: SeamLevelsOfSteps.Fill(
						calledType: world.graph.nodes[Int(place.call)].scope.instantiable.concreteInstantiable,
						holeType: place.hole.holeType,
						isSendable: SeamSignature.ScopeEnum.rootKey(of: place.hole).isSendable,
						filledType: world.graph.nodes[Int(place.filled)].scope.instantiable.concreteInstantiable,
					),
				)
				levelsByStep[place.step, default: []].insert(step)
				if fillKeysByStep[step.inAnyFunction, default: []].insert(place.hole.fillKey).inserted {
					let sendableLevel = SeamSignature.ScopeEnum.Key(seamType: place.hole.scopeSeamType, holeType: place.hole.holeType, isSendable: true)
					placesByFillStep[step.inAnyFunction, default: []].append(DeclarationsOnLoops.FilledPlace(
						hole: place.hole,
						isOnSendableLevelToo: place.hole.innerSeamType != nil && world.graph.nodes[Int(place.call)].scope.calledBuilders?.enumsByKey[sendableLevel] != nil,
					))
				}
				steps += 1
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return OrderedGraph(root: 0) { [parts] in parts[$0].beneath }
	}

	/// What is bound on the ways round from the parts `comingBackTo`, which build one type, to the steps that come back to them
	/// without one of `stepsWithLevel`: of each label the declaration nearest to such a step, whose value the type built again
	/// would receive, but not the labels that the type binds itself. None where no way goes through a fill, as the seam's own
	/// functions take what such a loop binds.
	private mutating func boundOnWaysRound(to comingBackTo: Set<Int>, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> [Bound] {
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		guard let (way, loop) = wayRound(to: comingBackTo, stepsWithLevel: stepsWithLevel, steps: &steps) else { return [] }
		if let known = boundByWayRound[way] {
			return known
		} else {
			let bound = boundOnWaysRound(way, onLoop: loop, loopByPart: findLoopsOfTypes().loopByPart, steps: &steps)
			boundByWayRound.setValue(bound, for: way)
			return bound
		}
	}

	/// The parts `comingBackTo` with the last ones of the loop that lead back to them by a step without one of `stepsWithLevel`, and
	/// the loop, or `nil` where no such step comes back.
	private mutating func wayRound(to comingBackTo: Set<Int>, stepsWithLevel: Set<SeamLevelsOfSteps.Step>, steps: inout Int) -> (way: WayRound, loop: Int32)? {
		// What isn’t on a loop with the type is on no way round to it.
		let loopByPart = findLoopsOfTypes().loopByPart
		guard let loop = comingBackTo.min().flatMap({ loopByPart[$0] }) else { return nil }
		// One call of a library type can stand for several types that hold it, some of them on no way round.
		let isOnLoop = { [partsByType] (type: TypeDescription) in partsByType[type]?.first.map { loopByPart[$0] == loop } ?? true }
		// The last parts of the ways round.
		var comingBack = [Int]()
		for part in comingBackTo.sorted() {
			for source in partsAbove[part] {
				steps += 1
				if comesBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel, forTypesWhere: isOnLoop) {
					comingBack.append(source)
				}
			}
		}
		guard !comingBack.isEmpty else { return nil }
		// A place that opens a level in the other of its library type’s two functions hands on there what it hands the type that
		// fills it, and that is newer than any level.
		let labelsHanded = if comingBack.allSatisfy({ opensLevelInOtherFunction($0, stepsWithLevel: stepsWithLevel) }) {
			comingBack.dropFirst().reduce(labelsHandedByPlace[comingBack[0], default: []]) { $0.intersection(labelsHandedByPlace[$1, default: []]) }
		} else {
			Set<String>()
		}
		let way = WayRound(comingBackTo: comingBackTo, comingBack: comingBack.filter { loopByPart[$0] == loop }, labelsHanded: labelsHanded)
		guard !way.comingBack.isEmpty else { return nil }
		return (way, loop)
	}

	/// The parts that a loop comes back to, and those on it that lead to them at once by the steps it comes back by.
	private struct WayRound: Hashable {
		let comingBackTo: Set<Int>
		let comingBack: [Int]
		/// What the places that lead back hand on in the levels that they open.
		let labelsHanded: Set<String>
	}

	/// What `boundOnWaysRound(to:stepsWithLevel:)` found for each way round: sets of steps that differ only in steps the loop doesn’t
	/// come back by share it.
	private var boundByWayRound = TableByKey<WayRound, [Bound]>()

	private mutating func boundOnWaysRound(_ way: WayRound, onLoop loop: Int32, loopByPart: [Int32?], steps: inout Int) -> [Bound] {
		let (comingBackTo, comingBack) = (way.comingBackTo, way.comingBack)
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
				if loopByPart[source] == loop, !comingBackTo.contains(source), lastPartByPart[source] == nil {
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
		// The nearest to the steps that come back first.
		let waysBack = toVisit.filter { visited.contains($0) }
		guard waysBack.contains(where: { parts[$0].isPlace }) else { return [] }
		var labels = way.labelsHanded.union(comingBackTo.sorted().flatMap { bound(byPart: $0) }.map(\.property.label))
		var boundOnWaysRound = [Bound]()
		// What the seam's own code binds is nearer to where the loop comes back than what another library's does above a place.
		for binding in waysBack.filter({ !parts[$0].isPlace }) + waysBack.filter({ parts[$0].isPlace }) {
			guard let lastPart = lastPartByPart[binding] else { continue }
			let allBound = bound(byPart: binding)
			steps += allBound.count
			for var bound in allBound where labels.insert(bound.property.label).inserted {
				bound.reenteringType = typeByPart[lastPart] ?? parts[lastPart].type
				boundOnWaysRound.append(bound)
			}
		}
		return boundOnWaysRound
	}

	/// What each type of a loop misses because a type beneath it was handed the level of an earlier round and hands on what
	/// that leads to: each step from there back to the type has a level, so none of them tells of it. A label that some type
	/// on the way binds anew is left out. `reenteringType` is the type that builds this one again.
	///
	/// The loops are read once for each place, in proportion to their steps times the labels that they carry.
	private mutating func boundBeforeEarlierLevels(of place: SeamLevelsOfSteps.Place, levels: SeamLevelsOfSteps) -> [TypeDescription: [Bound]] {
		if let known = boundBeforeEarlierLevelsByPlace[place] {
			return known
		} else {
			let loopsByType = findLoopsByType()
			var steps = 0
			var lost = [Int: [Bound]]()
			var labelsLost = [Int: Set<String>]()
			var toVisit = [Int]()
			for part in parts.indices where !parts[part].isPlace {
				guard let type = typeByPart[part], loopsByType[type] != nil, levels.hasLevel(type, leadingTo: place.holeType) else { continue }
				let placeOfLevels = self.place(place, asReadInLoopsOf: type)
				let key = TypeAndPlace(type: type, place: placeOfLevels, stepsWithoutLevel: [])
				let bound: [Bound]
				if let known = boundOnWaysRound[key] {
					bound = known
				} else {
					bound = boundOnWaysRound(to: Set(partsByType[type, default: []]), stepsWithLevel: levels.steps(to: type, leadingTo: placeOfLevels))
					boundOnWaysRound.setValue(bound, for: key)
				}
				guard !bound.isEmpty else { continue }
				lost[part] = bound
				labelsLost[part] = Set(bound.map(\.property.label))
				toVisit.append(part)
			}
			var handedBack = [TypeDescription: [Bound]]()
			var labelsHandedBack = [TypeDescription: Set<String>]()
			// How many of a part’s labels it has handed on.
			var handedOnCounts = [Int: Int]()
			var position = 0
			while position < toVisit.count {
				let source = toVisit[position]
				let lostAtSource = lost[source, default: []]
				let handedOn = lostAtSource[(handedOnCounts[source] ?? 0)...]
				handedOnCounts[source] = lostAtSource.count
				for target in parts[source].beneath {
					steps += 1 + handedOn.count
					let type = typeByPart[target]
					if let type {
						guard let loop = loopsByType[type]?.component, loop == typeByPart[source].flatMap({ loopsByType[$0]?.component }) ?? loop, levelsByStep[NumberPair(source, target)]?.isSubset(of: levels.steps(to: type, leadingTo: self.place(place, asReadInLoopsOf: type))) != false else { continue }
					}
					let labelsBound = labelsBoundOnEveryWay(byPart: target)
					var isNew = false
					for var bound in handedOn where !labelsBound.contains(bound.property.label) && labelsLost[target, default: []].insert(bound.property.label).inserted {
						bound.reenteringType = typeByPart[source] ?? parts[source].type
						lost[target, default: []].append(bound)
						isNew = true
						if let type, labelsHandedBack[type, default: []].insert(bound.property.label).inserted {
							handedBack[type, default: []].append(bound)
						}
					}
					if isNew {
						toVisit.append(target)
					}
				}
				position += 1
			}
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			boundBeforeEarlierLevelsByPlace[place] = handedBack
			return handedBack
		}
	}

	/// What each type misses in a round of a loop because the type that builds it was handed a level made without the values that
	/// it binds. A step that comes back to a type without a level for it hands on the one of the round before. Where the loop is
	/// entered past that type, no round before had one, so a type on the way in makes it (`TypeBody.MadeLevel`): of the
	/// levels that it reads with no value at hand, whose members drop the values they take.
	private mutating func boundLeftOutOfMadeLevels(of place: SeamLevelsOfSteps.Place, levels: SeamLevelsOfSteps) -> [TypeDescription: [Bound]] {
		if let known = boundLeftOutOfMadeLevelsByPlace[place] {
			return known
		} else {
			var bound = [TypeDescription: [Bound]]()
			if place.handing == .plainLevel {
				let loopsByType = findLoopsByType()
				var steps = 0
				var toVisit = [TypeDescription]()
				var typesVisited = Set<TypeDescription>()
				for (part, typePart) in parts.enumerated() where !typePart.isPlace {
					guard let type = typeByPart[part], loopsByType[type] != nil, levels.hasPlainLevel(type, leadingTo: place.holeType) else { continue }
					let stepsWithLevel = levels.steps(to: type, leadingTo: place)
					steps += partsAbove[part].count
					let sources = partsAbove[part].filter { comesBackWithoutLevel(from: $0, to: part, stepsWithLevel: stepsWithLevel) && !isBuiltOnlyBeneathType(ofPart: part, $0) }
					guard !sources.isEmpty, let typesReadingLevel = levelsMadeAnew(among: levels).typesReadingPlainLevel(of: type, leadingTo: place.holeType) else { continue }
					// Each of the sources is built on some way past the type itself already.
					if typesReadingLevel.count == 1 || isAnyBuilt(of: sources, past: typesReadingLevel, steps: &steps), typesVisited.insert(type).inserted {
						toVisit.append(type)
					}
				}
				while let type = toVisit.popLast() {
					let levelsMadeAnew = levelsMadeAnew(among: levels)
					for source in partsByType[type, default: []] {
						for target in parts[source].beneath {
							guard let typeBuilt = typeByPart[target] ?? parts[target].beneath.first.flatMap({ typeByPart[$0] }) else { continue }
							steps += 1
							let labels = levelsByStep[NumberPair(source, target), default: []].reduce(into: Set<String>()) { $0.formUnion(levelsMadeAnew.labelsTakenInSomeOrder(at: $1, leadingTo: place.holeType)) }
							guard !labels.isEmpty else { continue }
							bound[typeBuilt, default: []] += self.bound(byPart: source).filter { labels.contains($0.property.label) }
							if loopsByType[typeBuilt] != nil, typesVisited.insert(typeBuilt).inserted {
								toVisit.append(typeBuilt)
							}
						}
					}
				}
				GenerationWork.record(steps, by: .findingValuesMadeAnew)
			}
			boundLeftOutOfMadeLevelsByPlace[place] = bound
			return bound
		}
	}

	/// From which of the tree's levels another can be made with no value at hand.
	private mutating func levelsMadeAnew(among levels: SeamLevelsOfSteps) -> SeamLevelsMadeAnew {
		if let knownLevelsMadeAnew {
			return knownLevelsMadeAnew
		} else {
			let levelsMadeAnew = SeamLevelsMadeAnew(among: levels)
			knownLevelsMadeAnew = levelsMadeAnew
			return levelsMadeAnew
		}
	}

	/// Whether some way from the root to one of `sources` passes no part that builds one of `types`.
	private func isAnyBuilt(of sources: [Int], past types: Set<TypeDescription>, steps: inout Int) -> Bool {
		var toVisit = sources.filter { part in typeByPart[part].map(types.contains) != true }
		var visited = Set(toVisit)
		while let part = toVisit.popLast() {
			guard !partsAbove[part].isEmpty else { return true }
			for source in partsAbove[part] {
				steps += 1
				if typeByPart[source].map(types.contains) != true, visited.insert(source).inserted {
					toVisit.append(source)
				}
			}
		}
		return false
	}

	/// Whether every way from the root to `source` passes a part that builds the type that `part` does. The ways are read
	/// once for the tree.
	private mutating func isBuiltOnlyBeneathType(ofPart part: Int, _ source: Int) -> Bool {
		let ways: (tree: DominatorTree, firstPart: [Int])
		if let waysFromRoot {
			ways = waysFromRoot
		} else {
			// The parts that build one type are one here: the first stands for all of them.
			var firstPart = Array(parts.indices)
			for sameType in partsByType.values {
				guard let first = sameType.min() else { continue }
				for part in sameType {
					firstPart[part] = first
				}
			}
			var beneath = [[Int]](repeating: [], count: parts.count)
			for (part, first) in firstPart.enumerated() {
				beneath[first] += parts[part].beneath
			}
			GenerationWork.record(parts.reduce(parts.count) { $0 + $1.beneath.count }, by: .findingValuesMadeAnew)
			ways = (DominatorTree(immediateDominators: ImmediateDominators.find(from: firstPart[0], successors: beneath) { firstPart[$0] }, root: firstPart[0]), firstPart)
			waysFromRoot = ways
		}
		return ways.tree.dominates(ways.firstPart[part], ways.firstPart[source])
	}

	/// The loops among `partsLeadingToPlace` that some way goes round without any of `partsLeftOut`.
	private func loopsWithout(_ partsLeftOut: Set<Int>, among partsLeadingToPlace: PartsLeadingToPlace, loopByPart: [Int]) -> Set<Int> {
		var positionByPart = [Int: Int](minimumCapacity: partsLeadingToPlace.parts.count)
		for (position, part) in partsLeadingToPlace.parts.enumerated() where !partsLeftOut.contains(part) {
			positionByPart[part] = position
		}
		let beneath = partsLeadingToPlace.parts.map { part in
			partsLeftOut.contains(part) ? [] : Set(partsLeadingToPlace.beneath[part, default: []].lazy.filter { loopByPart[$0] == loopByPart[part] }.compactMap { positionByPart[$0] })
		}
		let loops = ScopeGenerator.stronglyConnectedComponents(of: beneath)
		return Set(beneath.indices.lazy.filter { position in beneath[position].contains { loops[$0] == loops[position] } }.map { loopByPart[partsLeadingToPlace.parts[$0]] })
	}

	/// Whether the step from `source` to `target` hands on the level that `source` was handed, having none of `stepsWithLevel`. A
	/// step to what fills a place is taken by the call whose place it is. Several types can take one step, as one part stands for
	/// the calls of all types that hold a library type, and one fill can serve several calls. Those that `isCounted` names count:
	/// a type outside a loop is on no way round it.
	private func comesBackWithoutLevel(from source: Int, to target: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>, forTypesWhere isCounted: (TypeDescription) -> Bool = { _ in true }) -> Bool {
		func lacksLevel(from source: Int, to target: Int) -> Bool {
			levelsByStep[NumberPair(source, target)]?.contains { isCounted($0.type) && !stepsWithLevel.contains($0) } == true
		}
		return lacksLevel(from: source, to: target) || parts[source].isPlace && partsAbove[source].contains { lacksLevel(from: $0, to: source) }
	}

	/// Whether each call whose place is the part `place` has one of `stepsWithLevel` for it, though maybe only where its library type
	/// builds the place in the other of its functions, the `@Sendable` one or the one that isn’t.
	private func opensLevelInOtherFunction(_ place: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> Bool {
		parts[place].isPlace && partsAbove[place].allSatisfy { source in
			levelsByStep[NumberPair(source, place)]?.allSatisfy { step in
				stepsWithLevel.contains(step) || stepsWithLevel.contains(step.inOtherFunction)
			} == true
		}
	}

	/// What a part of a loop binds for the parts beneath it, listed once.
	private mutating func bound(byPart part: Int) -> [Bound] {
		if let known = boundByPart[part] {
			return known
		} else {
			var typesByLabel = [String: Set<TypeDescription>]()
			// Several ways through a library type to a place mostly bind the same.
			let bound = parts[part].binders.flatMap(\.bound).filter { parts[part].binders.count == 1 || typesByLabel[$0.property.label, default: []].insert($0.declaringType).inserted }
			boundByPart[part] = bound
			return bound
		}
	}

	/// The labels that a part binds for all that it leads to, gathered once. A library type that binds a label on only some of the
	/// ways to its place leaves the value of an earlier round on the others, also where each way is a place of its own that one
	/// fill fills.
	private mutating func labelsBoundOnEveryWay(byPart part: Int) -> Set<String> {
		if let known = labelsBoundOnEveryWayByPart[part] {
			return known
		} else {
			var labels = Set<String>()
			var labelsOfEachPlace: Set<String>?
			for binder in parts[part].binders {
				let labelsOfBinder = binder.bound.lazy.map(\.property.label)
				switch binder {
				case .type, .callOfSeam:
					labels.formUnion(labelsOfBinder)
				case let .place(hole, _):
					let labelsOfPlace = Set(labelsOfBinder).subtracting(hole.labelsTold.onSomeWaysOnly)
					labelsOfEachPlace = labelsOfEachPlace?.intersection(labelsOfPlace) ?? labelsOfPlace
				}
			}
			labels.formUnion(labelsOfEachPlace ?? [])
			labelsBoundOnEveryWayByPart[part] = labels
			return labels
		}
	}

	/// The labels of what `bound(byPart:)` lists, gathered once for every label that is looked for, and how many declarations
	/// this call read for them.
	private mutating func labelsBound(byPart part: Int) -> (labels: Set<String>, declarationsRead: Int) {
		if let known = labelsBoundByPart[part] {
			return (known, 0)
		} else {
			let bound = bound(byPart: part)
			let labels = Set(bound.lazy.map(\.property.label))
			labelsBoundByPart[part] = labels
			return (labels, bound.count)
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
				+ cycleReentryDeclarations.filter { $0.property != property }.map { DeclarationBoundByItsSeam(property: $0.property, declaringType: $0.declaringType, declarationLocation: $0.declarationLocation) }
		}
		return bound(fields, uncarriedDeclarations, cycleReentryDeclarations) + factsOfOtherWays.flatMap { bound($0.fields, $0.uncarriedDeclarations, $0.cycleReentryDeclarations) }
	}
}
