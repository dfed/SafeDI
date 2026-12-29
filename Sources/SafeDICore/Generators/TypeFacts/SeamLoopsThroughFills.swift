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

		/// What is bound on the way round, of the labels that `isIncluded` names. A route reads few of them at most of its frames,
		/// so what no caller needs isn’t built.
		func declarationsBetween(ofLabels isIncluded: (String) -> Bool) -> [SeamCycleReentryBetween] {
			bound.compactMap { between in
				between.property.label == closedOnProperty.label || !isIncluded(between.property.label) ? nil : SeamCycleReentryBetween(
					property: between.property,
					declaringType: between.declaringType,
					declarationLocation: between.declarationLocation,
					parameterTakingType: nil,
					closedOnProperty: closedOnProperty,
					reenteringType: between.reenteringType,
				)
			}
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
	/// to a declaration are walked once for all places that the same steps lead to, and only where some step comes back without
	/// a level, so the work grows with the steps of the loops times how many of them share such a step. They are walked again
	/// only where a route gives a level to a type that such a walk told something of. What a frame says is kept, so a route
	/// looks each of its frames up, and reads what a frame hands back only where it holds a label that no frame before did.
	mutating func loops(along frames: [DeclarationID?], leavingThrough declarationsBeneath: [DeclarationID?], toPlacesOf holeTypes: [SeamSignature.HoleType], levels: SeamLevelsOfSteps, numbers: inout LabelNumbers, in world: TypeFactsGraph) -> [Loop] {
		guard mayHoldLoop(in: world), let root = frames.first.flatMap(\.self) else { return [] }
		_ = tree(from: root, in: world)
		var steps = frames.count
		var stepsAskedForLevel = 0
		defer {
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			GenerationWork.record(stepsAskedForLevel, by: .findingTypesWithLevel)
		}
		var loops = [Loop]()
		// Only a loop that a type off it leads back into asks which types the route goes through.
		var routesTypesWithLevel = [SeamSignature.HoleType: RoutesTypesWithLevel]()
		var framesHandedBack = [(frame: Int, declaration: DeclarationID, holeType: SeamSignature.HoleType, property: Property, handed: HandedAround)]()
		for (frame, declaration) in frames.enumerated().dropFirst() {
			guard let declaration, let property = world.graph.nodes[Int(declaration)].property else { continue }
			for holeType in holeTypes {
				guard let stepsBack = stepsBack(to: declaration, buildingBeneath: declarationsBeneath[frame], leadingTo: holeType, levels: levels, in: world, root: root) else { continue }
				var typesGivenLevel = Set<TypeDescription>()
				if !stepsBack.stepsWithoutLevelByType.isEmpty, let typesWithLevel = typesWithLevelByHoleType[holeType] {
					var routes = routesTypesWithLevel[holeType] ?? RoutesTypesWithLevel(givenByRoot: stepsBack.typesGivenLevelByRoot)
					routes.addTypes(ofFramesUpTo: frame, of: frames, typesWithLevel: typesWithLevel, in: world)
					// Whichever are fewer are looked up among the others.
					stepsAskedForLevel += min(routes.given.count, stepsBack.stepsWithoutLevelByType.count)
					typesGivenLevel = routes.given.count < stepsBack.stepsWithoutLevelByType.count
						? routes.given.filter { stepsBack.stepsWithoutLevelByType[$0] != nil }
						: Set(stepsBack.stepsWithoutLevelByType.keys.filter(routes.given.contains))
					routesTypesWithLevel[holeType] = routes
				}
				let handed = handedAround(on: property, by: stepsBack, typesGivenLevel: typesGivenLevel, levels: levels, numbers: &numbers)
				if !handed.bound.isEmpty {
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

	/// The steps that come back to `declaration` with a level for places of `holeType`, where the route goes on to
	/// `declarationBeneath`, or `nil` where no level of its type leads to one.
	private mutating func stepsBack(to declaration: DeclarationID, buildingBeneath declarationBeneath: DeclarationID?, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps, in world: TypeFactsGraph, root: DeclarationID) -> StepsBack? {
		let key = FrameAndPlace(declaration: declaration, declarationBeneath: declarationBeneath, holeType: holeType)
		if let known = stepsBackByFrame[key] {
			return known
		} else {
			let type = world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
			guard levels.hasLevel(type, leadingTo: holeType) else {
				stepsBackByFrame[key] = .some(nil)
				return nil
			}
			let place = SeamLevelsOfSteps.Place(holeType: levels.firstPlace(withSameWaysAs: holeType), handing: handing)
			// A site inside a `@Sendable` function can hang on a level that isn’t `Sendable`, which its round makes anew.
			let stepsToPlainLevels: Set<SeamLevelsOfSteps.Step>? = switch handing {
			case .sendableLevel:
				declarationBeneath.flatMap { world.graph.nodes[Int($0)].property }.flatMap { levels.stepsToPlainLevelsInSendableFunctions(to: type, leadingTo: holeType, through: $0) }
			case .plainLevel: nil
			}
			var typesWithLevel = typesWithLevelByHoleType.removeValue(forKey: holeType) ?? levels.typesWithLevel(leadingTo: holeType)
			let steps = stepsToPlainLevels ?? levels.steps(to: type, leadingTo: place)
			// Whether any other type has a level says nothing about the ways round to `type`.
			let stepsFromOutsideLoop = stepsBuildingAgain(type).filter { (steps.contains($0) || steps.contains($0.inOtherFunction)) && !typesWithLevel.isOnLoop($0.type, with: type) }
			let typesGivenLevelByRoot = stepsFromOutsideLoop.isEmpty ? [] : typesWithLevel.typesGivenLevel(by: world.graph.nodes[Int(root)].scope.instantiable.concreteInstantiable)
			typesWithLevelByHoleType[holeType] = typesWithLevel
			let stepsBack = StepsBack(
				type: type,
				place: stepsToPlainLevels == nil ? place : SeamLevelsOfSteps.Place(holeType: place.holeType, handing: .plainLevel),
				stepsWithLevel: steps,
				stepsWithoutLevelByType: Dictionary(grouping: stepsFromOutsideLoop.filter { !typesGivenLevelByRoot.contains($0.type) }, by: \.type),
				typesGivenLevelByRoot: typesGivenLevelByRoot,
				number: numberOfStepsBack,
			)
			numberOfStepsBack += 1
			stepsBackByFrame[key] = stepsBack
			return stepsBack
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
					stepsBuildingAgain.formUnion(levelsByStep[Step(source: source, target: part), default: []])
					if parts[source].isPlace {
						steps += partsAbove[source].count
						for call in partsAbove[source] {
							stepsBuildingAgain.formUnion(levelsByStep[Step(source: call, target: source), default: []])
						}
					}
				}
			}
			GenerationWork.record(steps, by: .findingTypesWithLevel)
			stepsBuildingAgainByType[type] = stepsBuildingAgain
			return stepsBuildingAgain
		}
	}

	/// What the loops that close on `property` by `stepsBack` hand the type they come back to from an earlier round, where the
	/// route gives `typesGivenLevel`, of the types that the root gives no level, one.
	///
	/// Most such types change nothing: many of them come back to one type, and only the nearest that binds a label is told. So
	/// the ways round are walked for a route only without those types it gives a level that the walk before told something of.
	private mutating func handedAround(on property: Property, by stepsBack: StepsBack, typesGivenLevel: Set<TypeDescription>, levels: SeamLevelsOfSteps, numbers: inout LabelNumbers) -> HandedAround {
		var typesLeftOut = Set<TypeDescription>()
		while true {
			let handed = handedAround(on: property, by: stepsBack, leavingOut: typesLeftOut, levels: levels, numbers: &numbers)
			let typesToldOf = typesGivenLevel.intersection(handed.typesToldOf)
			guard !typesToldOf.isSubset(of: typesLeftOut) else { return handed }
			typesLeftOut.formUnion(typesToldOf)
		}
	}

	private mutating func handedAround(on property: Property, by stepsBack: StepsBack, leavingOut typesLeftOut: Set<TypeDescription>, levels: SeamLevelsOfSteps, numbers: inout LabelNumbers) -> HandedAround {
		let key = StepsBackOnRoute(number: stepsBack.number, typesLeftOut: typesLeftOut)
		if let known = handedAroundByStepsBack[key] {
			return known
		} else {
			// The type opens its level in neither function of a library type that it calls.
			let stepsWithoutLevel = Set(stepsBack.stepsWithoutLevelByType.lazy.filter { !typesLeftOut.contains($0.key) }.flatMap(\.value).flatMap { [$0, $0.inOtherFunction] })
			let boundKey = TypeAndPlace(type: stepsBack.type, place: stepsBack.place, stepsWithoutLevel: stepsWithoutLevel)
			let onWaysRound: BoundOnWaysRound
			if let known = boundOnWaysRound[boundKey] {
				onWaysRound = known
			} else {
				onWaysRound = boundOnWaysRound(to: Set(partsByType[stepsBack.type, default: []]), stepsWithLevel: stepsBack.stepsWithLevel, stepsWithoutLevel: stepsWithoutLevel)
				boundOnWaysRound[boundKey] = onWaysRound
			}
			let bound = onWaysRound.bound
			let handed = HandedAround(
				bound: bound.contains { $0.property.label != property.label } ? bound : [],
				typesToldOf: onWaysRound.typesToldOf,
				handedBack: boundBeforeEarlierLevels(of: SeamLevelsOfSteps.Place(holeType: stepsBack.place.holeType, handing: handing), levels: levels)[stepsBack.type, default: []].filter { $0.property.label != property.label },
				comingBackFor: property.label,
				numbers: &numbers,
			)
			GenerationWork.record(stepsWithoutLevel.count, by: .findingTypesWithLevel)
			GenerationWork.record(handed.bound.count + handed.handedBack.count, by: .findingValuesMadeAnew)
			handedAroundByStepsBack[key] = handed
			return handed
		}
	}

	/// The types on a route that have a level though the root gives them none, read frame by frame.
	private struct RoutesTypesWithLevel {
		init(givenByRoot: Set<TypeDescription>) {
			self.givenByRoot = givenByRoot
		}

		/// Those of the frames of `frames` up to `frame`, and those that they hand a level through steps that take no value.
		mutating func addTypes(ofFramesUpTo frame: Int, of frames: [DeclarationID?], typesWithLevel: SeamTypesWithLevel, in world: TypeFactsGraph) {
			guard frameCount <= frame else { return }
			for declaration in frames[frameCount...frame] {
				guard let declaration else { continue }
				typesWithLevel.add(typesGivenLevelBy: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable, to: &given, leavingOut: givenByRoot)
			}
			GenerationWork.record(frame + 1 - frameCount, by: .findingTypesWithLevel)
			frameCount = frame + 1
		}

		private(set) var given = Set<TypeDescription>()
		private let givenByRoot: Set<TypeDescription>
		private var frameCount = 0
	}

	/// The steps of the seam's levels that a loop can come back to a frame of a route by.
	private struct StepsBack {
		let type: TypeDescription
		let place: SeamLevelsOfSteps.Place
		/// Those that lead to a level of `type`, as the type taking each has a level of its own.
		let stepsWithLevel: Set<SeamLevelsOfSteps.Step>
		/// Those of `stepsWithLevel` whose own type neither the loop nor the root hands a new level, so that only the route can, by
		/// that type.
		let stepsWithoutLevelByType: [TypeDescription: [SeamLevelsOfSteps.Step]]
		/// The types that the root hands a level, where some step comes from outside the loop.
		let typesGivenLevelByRoot: Set<TypeDescription>
		/// Its number among all that were found.
		let number: Int
	}

	private struct StepsBackOnRoute: Hashable {
		let number: Int
		let typesLeftOut: Set<TypeDescription>
	}

	/// What one frame of a route is handed from an earlier round.
	private struct HandedAround {
		init(bound: [Bound], typesToldOf: Set<TypeDescription>, handedBack: [Bound], comingBackFor label: String, numbers: inout LabelNumbers) {
			self.bound = bound
			self.typesToldOf = typesToldOf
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
		/// See `BoundOnWaysRound.typesToldOf`.
		let typesToldOf: Set<TypeDescription>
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

	private var stepsBackByFrame = [FrameAndPlace: StepsBack?]()
	private var numberOfStepsBack = 0
	private var handedAroundByStepsBack = [StepsBackOnRoute: HandedAround]()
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
			let componentsThroughSendableFunctions = Set(stepsIntoSendableFunctions.compactMap { step in
				componentByPart[step.source] == componentByPart[step.target] ? componentByPart[step.source] : nil
			})
			var steps = parts.count + stepsIntoSendableFunctions.count
			var labelsByComponent = [Int32: Set<String>]()
			var labelsByFirstPart = [Int: Set<String>]()
			for (part, component) in componentByPart.enumerated() {
				guard let component, componentsThroughFills.contains(component) else { continue }
				for bound in bound(byPart: part) {
					steps += 1
					labelsByComponent[component, default: []].insert(bound.property.label)
					labelsByFirstPart[firstPart[part], default: []].insert(bound.property.label)
				}
			}
			var loopsByType = [TypeDescription: LoopsOfType]()
			for (part, type) in typeByFirstPart {
				guard let component = componentByPart[part], componentsThroughFills.contains(component) else { continue }
				loopsByType[type] = LoopsOfType(comingBack: ComingBack(
					type: type,
					labelsBoundOnLoops: labelsByComponent[component, default: []],
					labelsBoundByType: labelsByFirstPart[part, default: []],
					isInSendableFunction: componentsThroughSendableFunctions.contains(component),
				), component: component)
			}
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
						partsAbove[source].filter { componentByPart[$0] == component }.map { Step(source: $0, target: source) }
					} else {
						[Step(source: source, target: target)]
					}
					for step in stepsToType {
						let levels = levelsByStep[step, default: []]
						loopsByType[type]?.reenteringSteps.formUnion(levels)
						// A function that builds the library type whose place is filled encloses the fill too.
						loopsByType[type]?.stepsInSendableFunctions.formUnion(stepsIntoSendableFunctions.contains(step) ? levels : levels.filter(\.property.propertyType.isSendable))
					}
				}
			}
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			knownLoopsByType = loopsByType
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
	mutating func typesLosing(_ label: String, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) -> Set<TypeDescription> {
		let loopsByType = parts.isEmpty ? [:] : findLoopsByType()
		func isBound(_ label: String, by type: TypeDescription) -> Bool {
			loopsByType[type]?.comingBack.labelsBoundByType.contains(label) == true
		}
		var plainSteps = [TypeDescription: [PlainStep]]()
		var typesLosing = Set<TypeDescription>()
		var typesPassedAlong = Set<TypeDescription>()
		var typesBuiltInSendableFunctions = Set<TypeDescription>()
		var steps = 0
		var knownTypesOutsideLoops: Set<TypeDescription>?
		/// Whether a step that `type` takes into a `@Sendable` function can leave a value of `label` behind.
		func canLeaveValueBehind(_ type: TypeDescription) -> Bool {
			if loopsByType[type] != nil {
				return true
			} else {
				let typesOutsideLoops = knownTypesOutsideLoops ?? typesOutsideLoops(knowing: label, loopsByType: loopsByType)
				knownTypesOutsideLoops = typesOutsideLoops
				return typesOutsideLoops.contains(type)
			}
		}
		for (type, loops) in loopsByType {
			steps += loops.reenteringSteps.count
			for step in loops.reenteringSteps {
				if loops.stepsInSendableFunctions.contains(step), !levels.handsLevelToSendableFunction(at: step, leadingTo: holeType) {
					guard canLeaveValueBehind(step.type) else { continue }
					// What a called type hands its place goes into the level of the type that fills it alone.
					typesBuiltInSendableFunctions.insert(type)
					if !levels.holdsLabel(label, madeAnewAt: step, leadingTo: holeType) {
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
		steps += addTypesBeneathLoops(to: &typesLosing, losing: label, leadingTo: holeType, levels: levels, loopsByType: loopsByType)
		GenerationWork.record(steps, by: .findingValuesOfLaterRounds)
		return typesLosing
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

	/// Adds to `typesLosing`, the types on loops of which some round gets a level without the value of `label`, those beneath the
	/// loops that get theirs from such a level: a type hands on what its own level lacks, unless it binds the value itself or the
	/// level takes it for the step. Returns how many steps it took, each beneath such a type once, and how many declarations it
	/// read for the labels that a type binds, once for all labels asked about.
	private mutating func addTypesBeneathLoops(to typesLosing: inout Set<TypeDescription>, losing label: String, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps, loopsByType: [TypeDescription: LoopsOfType]) -> Int {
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
		return steps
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
					for step in levelsByStep[Step(source: source, target: target), default: []] {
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
	/// Each step of the loops is taken once at most for a level.
	mutating func canMakeLevelsAnew(before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) -> Bool {
		struct Level: Hashable {
			/// The type that takes the level.
			let taker: TypeDescription
			/// The type whose level it is.
			let type: TypeDescription
		}

		let loopsByType = findLoopsByType()
		var toVisit = [Level(taker: type, type: type)]
		var visited = Set(toVisit)
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		while let level = toVisit.popLast() {
			for step in loopsByType[level.taker]?.reenteringSteps ?? [] {
				steps += 1
				if loopsByType[level.taker]?.stepsInSendableFunctions.contains(step) != true {
					// A taker with a level of its own that doesn’t lead on to the type passes that type’s level along, which its caller’s
					// levels don’t hold for it either.
					let isPassedAlong = level.taker != level.type && levels.hasLevel(level.taker, leadingTo: holeType)
					guard isPassedAlong || !levels.hasSendableLevel(for: step, leadingTo: holeType) else { continue }
					let before = Level(taker: step.type, type: !isPassedAlong && levels.hasPlainLevel(for: step, leadingTo: holeType) ? step.type : level.type)
					if visited.insert(before).inserted {
						toVisit.append(before)
					}
				} else if !levels.canMakeLevelAnew(of: level.type, leadingTo: holeType, at: step) {
					return false
				}
			}
		}
		return true
	}

	/// Labels that loops leading to a place bind, and that a level handed round one of the loops holds of an earlier round.
	struct LabelsOfEarlierRounds {
		/// Those that a level of an earlier round is handed on past.
		fileprivate(set) var labels = Set<String>()
		/// The parts that a step hands a level of an earlier round.
		fileprivate(set) var partsHandedEarlierLevel = Set<Int>()
		/// The types that those parts build.
		fileprivate(set) var typesHandedEarlierLevel = Set<TypeDescription>()
		/// The parts whose values a level leaves out that a step hands on: it was made around the level of a type beneath them,
		/// since the way that enters the loop comes past none of them.
		fileprivate(set) var partsLeftOutOfLevels = Set<Int>()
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
		if !loopsEnteredPastTypeComingBack.isEmpty {
			labels.partsLeftOutOfLevels = partsLeftOutOfLevels(leadingTo: place, levels: levels)
		}
		labels.partsHandedEarlierLevel = partsComingBack
		labels.typesHandedEarlierLevel = types(ofParts: partsComingBack)
		labels.partsWithoutLabelBoundLater = partsWithoutLabelBoundLater(leadingTo: place, from: partsLeadingToPlace, levels: levels)
		labels.partsLeadingToPlace = partsLeadingToPlace
		return labels
	}

	/// The parts of the loops whose values a level leaves out that a step hands on for `place`. Where the root enters a loop past the
	/// type that the step builds again, no function has a level of that type to hand on, so it’s made around the first one on
	/// each way beneath that every way to the step comes past, whose function hands on its own. A `Sendable` level leads to every
	/// plain one, so nothing is left out where the root enters the loop with a `Sendable` builder, or where its own `Sendable` level
	/// returns the type’s whole (`SeamLevelsOfSteps.hasLevelReturnedWhole(_:leadingTo:)`).
	private mutating func partsLeftOutOfLevels(leadingTo place: SeamLevelsOfSteps.Place, levels: SeamLevelsOfSteps) -> Set<Int> {
		if let known = partsLeftOutOfLevelsByPlace[place] {
			return known
		} else {
			var steps = 0
			// The parts that each walk down from a type ended at, and by each part that one came past, those walks.
			var endsOfWalks = [Set<Int>]()
			var walksByPart = [Int: [Int]]()
			if place.handing == .plainLevel {
				let loopByPart = loopByPart ?? ScopeGenerator.stronglyConnectedComponents(of: parts.map { Set($0.beneath) })
				self.loopByPart = loopByPart
				var stepsBack = [Step]()
				for part in parts.indices where !parts[part].isPlace {
					guard let type = typeByPart[part], levels.hasLevel(type, leadingTo: place.holeType), !levels.hasLevelReturnedWhole(type, leadingTo: place.holeType) else { continue }
					let stepsWithLevel = levels.steps(to: type, leadingTo: place)
					for source in partsAbove[part] where loopByPart[source] == loopByPart[part] && comesBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel) {
						steps += 1
						// The ways that start with a plain step are read only where some way comes past no such type at all.
						if !isBuiltOnlyBeneathType(ofPart: part, source), isEnteredPastType(ofPart: part, onWayTo: source) {
							stepsBack.append(Step(source: source, target: part))
						}
					}
				}
				for stepBack in stepsBack {
					let (source, part) = (stepBack.source, stepBack.target)
					var partsOfWalk = Set([part])
					var ends = Set<Int>()
					var toVisit = [part]
					while let part = toVisit.popLast() {
						steps += 1
						// A walk that came past this part and ended where this one has to has met all that lies beneath it.
						let walks = walksByPart[part, default: []]
						steps += walks.count
						if let walk = walks.first(where: { endsOfWalks[$0].allSatisfy { isBuiltOnlyBeneathType(ofPart: $0, source) } }) {
							ends.formUnion(endsOfWalks[walk])
							partsOfWalk.remove(part)
							continue
						}
						steps += parts[part].beneath.count
						for target in parts[part].beneath where loopByPart[target] == loopByPart[part] {
							if isBuiltOnlyBeneathType(ofPart: target, source) {
								ends.insert(target)
							} else if partsOfWalk.insert(target).inserted {
								toVisit.append(target)
							}
						}
					}
					for part in partsOfWalk {
						walksByPart[part, default: []].append(endsOfWalks.count)
					}
					endsOfWalks.append(ends)
				}
			}
			GenerationWork.record(steps, by: .findingValuesMadeAnew)
			let partsLeftOut = Set(walksByPart.keys)
			partsLeftOutOfLevelsByPlace[place] = partsLeftOut
			return partsLeftOut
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
				for step in levelsByStep[Step(source: source, target: target), default: []] {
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
	/// these lead to until a type binds the label anew. What the type handed the level binds itself, that level lacks,
	/// and so does one that was made around a part's type (`LabelsOfEarlierRounds.partsLeftOutOfLevels`).
	///
	/// All of `labels` are followed at once (`handOn(_:handingOnAllAt:)`).
	mutating func labelsOfEarlierValues(in labels: LabelsOfEarlierRounds) -> LabelsByType {
		var reaching = LabelsByPart(labels: labels.labels, partsInOrder: fromTheRootDown(labels.partsLeadingToPlace), beneath: labels.partsLeadingToPlace.beneath)
		reaching.insertAllLabels(at: labels.partsHandedEarlierLevel)
		return handOn(reaching) { labels.partsHandedEarlierLevel.contains($0) || labels.partsLeftOutOfLevels.contains($0) }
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
				let bound = bound(byPart: partsInOrder[part])
				steps += bound.count
				for bound in bound {
					if let position = labels.positionByLabel[bound.property.label] {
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
	private struct PartsWaiting {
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

		/// Gives every label to each of `parts` that can take labels.
		mutating func insertAllLabels(at parts: Set<Int>) {
			steps += parts.count * wordCount
			for part in parts.compactMap({ positionByPart[$0] }) {
				for word in 0..<wordCount {
					words[part * wordCount + word] = word < wordCount - 1 || positionByLabel.count.isMultiple(of: 64) ? .max : (1 << UInt64(positionByLabel.count % 64)) - 1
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
	/// The steps whose target a `@Sendable` function builds, where such steps are read at all (`Handing`).
	private var stepsIntoSendableFunctions = Set<Step>()
	/// The labels that the called library type hands what fills its place, by the place’s part: those of each such place.
	private var labelsHandedByPlace = [Int: Set<String>]()
	private var knownLoopsByType: [TypeDescription: LoopsOfType]?
	private var boundOnWaysRound = [TypeAndPlace: BoundOnWaysRound]()
	private var boundBeforeEarlierLevelsByPlace = [SeamLevelsOfSteps.Place: [TypeDescription: [Bound]]]()
	private var partsLeftOutOfLevelsByPlace = [SeamLevelsOfSteps.Place: Set<Int>]()
	/// The loop that each part is on, by the parts' numbers: parts on one lead to each other.
	private var loopByPart: [Int]?
	/// Which types every way from the root to a part passes, with the part that stands for all those of its type.
	private var waysFromRoot: (tree: DominatorTree, firstPart: [Int])?
	/// The same for the ways that start with a step that isn’t `Sendable`.
	private var plainWaysFromRoot: (tree: DominatorTree, firstPart: [Int])?
	private var boundByPart = [Int: [Bound]]()
	private var labelsBoundByPart = [Int: Set<String>]()
	/// The type that a part builds, for each that `partsByType` holds.
	private var typeByPart = [Int: TypeDescription]()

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
		var placesByDeclaration = [DeclarationID: [TypeDescription: Int]]()
		/// What fills a place and isn’t itself another library type.
		var fillingByDeclaration = [DeclarationID: Int]()
		var firstPlaceByFill = [SeamLevelsOfSteps.Fill: Int]()
		/// The number of the part `id`, for which `binders` bind too.
		func part(_ id: PartID, of type: TypeDescription, isPlace: Bool, boundBy binders: [Binder]) -> Int {
			let part = numberByPartID[id] ?? parts.count
			if part == parts.count {
				parts.append(Part(type: type, isPlace: isPlace))
				numberByPartID[id] = part
				if case let .type(instantiable) = binders.first {
					partsByType[instantiable.concreteInstantiable, default: []].append(part)
					typeByPart[part] = instantiable.concreteInstantiable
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
				parts[place].beneath.append(filling)
				return place
			} else if let known = hole.flatMap({ placesByDeclaration[declaration]?[$0.scopeSeamType] }) ?? partByDeclaration[declaration] {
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
				firstPlaceByFill[fill] = firstPlaceByFill[fill] ?? place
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
		var stepsRead = Set<Step>()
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
				let beneath = part(of: target, filling: hole, isPassedOn: world.isReenteredFill(from: declaration, edgeIndex: index))
				// Several declarations of one part can lead to the same one beneath it.
				if stepsRead.insert(Step(source: source, target: beneath)).inserted {
					parts[source].beneath.append(beneath)
				}
				if isInSendableFunction {
					stepsIntoSendableFunctions.insert(Step(source: source, target: beneath))
				}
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
			let labelsHanded = Set(place.hole.fields.map(\.property.label))
			labelsHandedByPlace[place.step.target] = labelsHandedByPlace[place.step.target]?.intersection(labelsHanded) ?? labelsHanded
			steps += labelsHanded.count
			for calling in callingProperties[place.call, default: []] {
				levelsByStep[place.step, default: []].insert(SeamLevelsOfSteps.Step(
					type: calling.type,
					property: calling.property,
					fill: SeamLevelsOfSteps.Fill(
						calledType: world.graph.nodes[Int(place.call)].scope.instantiable.concreteInstantiable,
						holeType: place.hole.holeType,
						isSendable: SeamSignature.ScopeEnum.rootKey(of: place.hole).isSendable,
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
	/// with none of `stepsWithLevel`, or with one of `stepsWithoutLevel`: of each label the declaration nearest to such a step, whose value the type built again
	/// would receive, but not the labels that the type binds itself. None where no way goes through a fill, as the seam's own
	/// functions take what such a loop binds.
	private mutating func boundOnWaysRound(to comingBackTo: Set<Int>, stepsWithLevel allStepsWithLevel: Set<SeamLevelsOfSteps.Step>, stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>) -> BoundOnWaysRound {
		let stepsWithLevel = stepsWithoutLevel.isEmpty ? allStepsWithLevel : allStepsWithLevel.subtracting(stepsWithoutLevel)
		var steps = 0
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		// The last parts of the ways round.
		var comingBack = [Int]()
		// The types of `stepsWithoutLevel` without which such a part would have come back with a level.
		var typesByPartComingBack = [Int: Set<TypeDescription>]()
		for part in comingBackTo.sorted() {
			for source in partsAbove[part] {
				steps += 1
				if comesBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel) {
					comingBack.append(source)
					if !stepsWithoutLevel.isEmpty, typesByPartComingBack[source] == nil {
						typesByPartComingBack[source] = typesComingBackWithoutLevel(from: source, to: part, stepsWithLevel: stepsWithLevel, stepsWithoutLevel: stepsWithoutLevel)
					}
				}
			}
		}
		guard !comingBack.isEmpty else { return BoundOnWaysRound(bound: [], typesToldOf: []) }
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
		// The nearest to the steps that come back first.
		let waysBack = toVisit.filter { visited.contains($0) }
		guard let firstPlace = waysBack.first(where: { parts[$0].isPlace }) else { return BoundOnWaysRound(bound: [], typesToldOf: []) }
		var typesToldOf = lastPartByPart[firstPlace].flatMap { typesByPartComingBack[$0] } ?? []
		var labels = Set(comingBackTo.sorted().flatMap { bound(byPart: $0) }.map(\.property.label))
		// A place that opens a level in the other of its library type’s two functions hands on there what it hands the type that
		// fills it, and that is newer than any level.
		if let opensNone = comingBack.first(where: { !opensLevelInOtherFunction($0, stepsWithLevel: stepsWithLevel) }) {
			typesToldOf.formUnion(typesByPartComingBack[opensNone, default: []])
			typesToldOf.formUnion(typesOpeningLevelInNeitherFunction(opensNone, stepsWithLevel: stepsWithLevel, stepsWithoutLevel: stepsWithoutLevel))
		} else {
			var labelsHanded = labelsHandedByPlace[comingBack[0], default: []]
			typesToldOf.formUnion(typesByPartComingBack[comingBack[0], default: []])
			for place in comingBack.dropFirst() {
				let labelsHandedByAll = labelsHanded.intersection(labelsHandedByPlace[place, default: []])
				if labelsHandedByAll.count < labelsHanded.count {
					typesToldOf.formUnion(typesByPartComingBack[place, default: []])
					labelsHanded = labelsHandedByAll
				}
			}
			labels.formUnion(labelsHanded)
		}
		var boundOnWaysRound = [Bound]()
		// What the seam's own code binds is nearer to where the loop comes back than what another library's does above a place.
		for binding in waysBack.filter({ !parts[$0].isPlace }) + waysBack.filter({ parts[$0].isPlace }) {
			guard let lastPart = lastPartByPart[binding] else { continue }
			let allBound = bound(byPart: binding)
			steps += allBound.count
			for var bound in allBound where labels.insert(bound.property.label).inserted {
				bound.reenteringType = parts[lastPart].type
				boundOnWaysRound.append(bound)
				typesToldOf.formUnion(typesByPartComingBack[lastPart, default: []])
			}
		}
		return BoundOnWaysRound(bound: boundOnWaysRound, typesToldOf: typesToldOf)
	}

	/// What `boundOnWaysRound(to:stepsWithLevel:stepsWithoutLevel:)` found.
	private struct BoundOnWaysRound {
		let bound: [Bound]
		/// The types of the steps without a level that `bound` tells something of: where any other type of them has a level, the same
		/// is bound.
		let typesToldOf: Set<TypeDescription>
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
				let key = TypeAndPlace(type: type, place: place, stepsWithoutLevel: [])
				let bound: [Bound]
				if let known = boundOnWaysRound[key] {
					bound = known.bound
				} else {
					let onWaysRound = boundOnWaysRound(to: Set(partsByType[type, default: []]), stepsWithLevel: levels.steps(to: type, leadingTo: place), stepsWithoutLevel: [])
					boundOnWaysRound[key] = onWaysRound
					bound = onWaysRound.bound
				}
				guard !bound.isEmpty else { continue }
				lost[part] = bound
				labelsLost[part] = Set(bound.map(\.property.label))
				toVisit.append(part)
			}
			let partsLeftOut = partsLeftOutOfLevels(leadingTo: place, levels: levels)
			for part in partsLeftOut.sorted() {
				let bound = bound(byPart: part)
				steps += bound.count
				if lost[part] == nil {
					toVisit.append(part)
				}
				for bound in bound where labelsLost[part, default: []].insert(bound.property.label).inserted {
					lost[part, default: []].append(bound)
				}
			}
			var handedBack = [TypeDescription: [Bound]]()
			var labelsHandedBack = [TypeDescription: Set<String>]()
			// How many of a part’s labels it has handed on, and the labels that each part binds.
			var handedOnCounts = [Int: Int]()
			var labelsBoundByPart = [Int: Set<String>]()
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
						guard let loop = loopsByType[type]?.component, loop == typeByPart[source].flatMap({ loopsByType[$0]?.component }) ?? loop, levelsByStep[Step(source: source, target: target)]?.isSubset(of: levels.steps(to: type, leadingTo: place)) != false else { continue }
					}
					let labelsBound = labelsBoundByPart[target] ?? Set(bound(byPart: target).map(\.property.label))
					labelsBoundByPart[target] = labelsBound
					var isNew = false
					for var bound in handedOn where (partsLeftOut.contains(target) || !labelsBound.contains(bound.property.label)) && labelsLost[target, default: []].insert(bound.property.label).inserted {
						bound.reenteringType = parts[source].type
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

	/// Whether every way from the root to `source` passes a part that builds the type that `part` does. The ways are read
	/// once for the tree.
	private mutating func isBuiltOnlyBeneathType(ofPart part: Int, _ source: Int) -> Bool {
		let ways = waysFromRoot ?? waysFromRoot { _ in true }
		waysFromRoot = ways
		return ways.tree.dominates(ways.firstPart[part], ways.firstPart[source])
	}

	/// Whether some way from the root to `source` starts with a step that isn’t `Sendable` and passes no part that builds the
	/// type that `part` does. The ways are read once for the tree.
	private mutating func isEnteredPastType(ofPart part: Int, onWayTo source: Int) -> Bool {
		let ways = plainWaysFromRoot ?? waysFromRoot { target in
			levelsByStep[Step(source: 0, target: target), default: []].contains { !$0.property.propertyType.isSendable }
		}
		plainWaysFromRoot = ways
		let source = ways.firstPart[source]
		return ways.tree.dominates(ways.firstPart[0], source) && !ways.tree.dominates(ways.firstPart[part], source)
	}

	/// Which types every way passes from the root to a part that starts with a step to a part for which `isTaken`.
	private func waysFromRoot(where isTaken: (Int) -> Bool) -> (tree: DominatorTree, firstPart: [Int]) {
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
			beneath[first] += part == 0 ? parts[part].beneath.filter(isTaken) : parts[part].beneath
		}
		GenerationWork.record(parts.reduce(parts.count) { $0 + $1.beneath.count }, by: .findingValuesMadeAnew)
		return (DominatorTree(immediateDominators: ImmediateDominators.find(from: firstPart[0], successors: beneath) { firstPart[$0] }, root: firstPart[0]), firstPart)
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
	/// step to what fills a place is taken by the call whose place it is.
	private func comesBackWithoutLevel(from source: Int, to target: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> Bool {
		func lacksLevel(from source: Int, to target: Int) -> Bool {
			levelsByStep[Step(source: source, target: target)]?.isSubset(of: stepsWithLevel) == false
		}
		return lacksLevel(from: source, to: target) || parts[source].isPlace && partsAbove[source].contains { lacksLevel(from: $0, to: source) }
	}

	/// The types of `stepsWithoutLevel` that one step has which `comesBackWithoutLevel(from:to:stepsWithLevel:)` is told by, or none
	/// where a step of another type does.
	private func typesComingBackWithoutLevel(from source: Int, to target: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>, stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>) -> Set<TypeDescription> {
		let steps = [Step(source: source, target: target)] + (parts[source].isPlace ? partsAbove[source].map { Step(source: $0, target: source) } : [])
		for step in steps {
			let withoutLevel = levelsByStep[step, default: []].subtracting(stepsWithLevel)
			if !withoutLevel.isEmpty {
				return withoutLevel.isSubset(of: stepsWithoutLevel) ? Set(withoutLevel.map(\.type)) : []
			}
		}
		return []
	}

	/// The types of `stepsWithoutLevel` that one call has for which `opensLevelInOtherFunction(_:stepsWithLevel:)` doesn't hold, or
	/// none where it wouldn't hold with a level for each of them either.
	private func typesOpeningLevelInNeitherFunction(_ place: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>, stepsWithoutLevel: Set<SeamLevelsOfSteps.Step>) -> Set<TypeDescription> {
		guard parts[place].isPlace else { return [] }
		for source in partsAbove[place] {
			guard let steps = levelsByStep[Step(source: source, target: place)] else { return [] }
			let withoutLevel = steps.filter { !stepsWithLevel.contains($0) && !stepsWithLevel.contains($0.inOtherFunction) }
			if !withoutLevel.isEmpty {
				return withoutLevel.isSubset(of: stepsWithoutLevel) ? Set(withoutLevel.map(\.type)) : []
			}
		}
		return []
	}

	/// Whether each call whose place is the part `place` has one of `stepsWithLevel` for it, though maybe only where its library type
	/// builds the place in the other of its functions, the `@Sendable` one or the one that isn’t.
	private func opensLevelInOtherFunction(_ place: Int, stepsWithLevel: Set<SeamLevelsOfSteps.Step>) -> Bool {
		parts[place].isPlace && partsAbove[place].allSatisfy { source in
			levelsByStep[Step(source: source, target: place)]?.allSatisfy { step in
				stepsWithLevel.contains(step) || stepsWithLevel.contains(step.inOtherFunction)
			} == true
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
