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

// The declarations a cycle in a seam's tree hands a site's owner when it builds it again
// (`SeamSignature.Hole.CycleReentryDeclaration`), read off the seam's facts world alone, as
// `SeamBuilderParameters.declarationsBetween(closedOnScope:closedOnDeclaration:)` reads them off the tree: one list per
// place a cycle closes on (`TypeFactsCycleFunctionParameters.Place`), each site's own read along its route.

/// One build of a declaration on the way down from a place a cycle closes on: its variant beneath the members of its
/// cycle group built above it that its place keeps (`TypeFactsVariantCycleParameters.placeMembers(of:in:)`), outermost
/// first. A way down that reaches a call closing a cycle on the place passes only members of the place's group, and
/// the members kept are every one a call beneath can close on, so they tell every build on it apart as the tree does.
struct SeamCycleReentryScope: Hashable {
	let variant: VariantID
	let membersAbove: [DeclarationID]
}

/// What the reads of one seam's sites share: each place's declarations between its function and the calls beneath that
/// close a cycle on it. Held by the reader of the sites for one pass over them, empty to start.
struct SeamCycleReentryMemo {
	init() {}

	/// For each scope, what the calls beneath it that close on it take, with what the cycles nested inside declare.
	fileprivate var declarationsOfNestedCycles = [ScopeID: [SeamCycleReentryDeclarationOnPath]]()
	fileprivate var reenteringTypesOfNestedCycles = [ScopeID: [TypeDescription]]()
	/// The groups whose ways down pass one declaration beneath many sets of members above it, which are read by
	/// `SeamAssembledPlaces.firstDeclarationsOfLabels(closingOn:cycles:memo:)`.
	fileprivate var groupsWithManyWays = Set<Int32>()
	/// The groups whose cycles nest inside one another so that `firstDeclarationsOfLabels(closingOn:cycles:memo:)` reads their
	/// calls over and over. Their scopes are read, however many those are.
	fileprivate var groupsReadByScopes = Set<Int32>()
	/// The scopes of each group that `firstDeclarationsOfLabels(closingOn:cycles:memo:)` answered.
	fileprivate var scopesReadByWays = [Int32: [ScopeID]]()
	/// How many declarations each group holds, counted once a scope has many beneath it.
	fileprivate var declarationCountByGroup = [Int32: Int]()
	/// For a declaration of such a group, the labels its scope binds or its function takes as a parameter at any place.
	fileprivate var labelsDeclaredByDeclaration = [DeclarationID: Set<String>]()
	/// The same without the cycles nested deeper: what the ways down themselves declare.
	fileprivate var declarationsOnPaths = [ScopeID: [SeamCycleReentryDeclarationOnPath]]()
	/// What the calls beneath each scope that close on it hand it, as a site or a call on some route reads it.
	fileprivate var declarationsBetweenByScope = [ScopeID: [SeamCycleReentryBetween]]()
	/// The loops that come back through what fills another library type's place, around which a `Sendable` level is handed on.
	private var loopsHandingSendableLevel = SeamLoopsThroughFills(.sendableLevel)
	/// The same for a level that isn't `Sendable`.
	private var loopsHandingPlainLevel = SeamLoopsThroughFills(.plainLevel)
	/// The numbers of the labels that `NumberedLabels` of this seam hold.
	fileprivate var labelNumbers = LabelNumbers()

	/// The steps for which the seam's types have a level of their own, known once the seam's builders are shaped; until then
	/// no site is told of a loop through a fill.
	var levelsOfSteps: SeamLevelsOfSteps? {
		didSet {
			typesLosingLabels = [:]
			labelsLost = [:]
			findsLevelsMadeAnew = [:]
		}
	}

	/// The types that lose a label by a level made anew, by the places that `levelsOfSteps` lead to.
	private var typesLosingLabels = [SeamSignature.HoleType: [String: Set<TypeDescription>]]()
	/// The answers of `labelsLostByLevelsMadeAnew(among:before:leadingTo:)`.
	private var labelsLost = [TypeAndPlace: LabelsLost]()
	/// The answers of `canMakeLevelsAnew(before:leadingTo:levels:)`.
	private var findsLevelsMadeAnew = [SeamSignature.HoleType: [TypeDescription: Bool]]()

	/// Whether some loop of the seam's tree, whose root is `root`, comes back through what fills another library type's place.
	mutating func holdLoopThroughFill(from root: DeclarationID, in world: TypeFactsGraph) -> Bool {
		loopsHandingSendableLevel.holdLoop(in: world, from: root)
	}

	/// Those of `labels` whose value some later round of `type` doesn't know, since it gets a plain level for places of `holeType`
	/// that was made anew (`SeamLoopsThroughFills.typesLosing(_:leadingTo:levels:)`).
	///
	/// The answers are kept for each type and the places that the same steps lead to, so a site only looks its labels up.
	mutating func labelsLostByLevelsMadeAnew(among labels: some Sequence<String>, before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Set<String> {
		guard let levelsOfSteps, levelsOfSteps.hasPlainLevel(type, leadingTo: holeType) else { return [] }
		let place = levelsOfSteps.firstPlace(withSameWaysAs: holeType)
		// Taken out and put back, so that a new label is added to the tables themselves and not to copies.
		var known = labelsLost.removeValue(forKey: TypeAndPlace(type: type, holeType: place)) ?? LabelsLost()
		for label in labels where known.asked.insert(label).inserted {
			var knownTypes = typesLosingLabels
			typesLosingLabels = [:]
			if typesLosing(label, leadingTo: place, levels: levelsOfSteps, knownFrom: &knownTypes).contains(type) {
				known.lost.insert(label)
			}
			typesLosingLabels = knownTypes
		}
		labelsLost[TypeAndPlace(type: type, holeType: place)] = known
		return known.lost
	}

	/// The first of the places that the same steps lead to as to those of `holeType`, for all of which a type loses the same labels.
	func firstPlace(withSameWaysAs holeType: SeamSignature.HoleType) -> SeamSignature.HoleType {
		levelsOfSteps?.firstPlace(withSameWaysAs: holeType) ?? holeType
	}

	private struct TypeAndPlace: Hashable {
		let type: TypeDescription
		let holeType: SeamSignature.HoleType
	}

	/// The labels that a type was asked for, and those of them that some later round of it loses.
	private struct LabelsLost {
		var asked = Set<String>()
		var lost = Set<String>()
	}

	private mutating func typesLosing(_ label: String, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps, knownFrom typesLosingLabels: inout [SeamSignature.HoleType: [String: Set<TypeDescription>]]) -> Set<TypeDescription> {
		let place = levels.firstPlace(withSameWaysAs: holeType)
		if let known = typesLosingLabels[place]?[label] {
			return known
		} else {
			let types = loopsHandingSendableLevel.typesLosing(label, leadingTo: place, levels: levels)
			typesLosingLabels[place, default: [:]][label] = types
			return types
		}
	}

	/// Whether every round of `type` finds the levels made anew that lead to it (`SeamLoopsThroughFills.canMakeLevelsAnew(before:leadingTo:levels:)`).
	private mutating func canMakeLevelsAnew(before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) -> Bool {
		if let known = findsLevelsMadeAnew[holeType]?[type] {
			return known
		} else {
			let canMake = loopsHandingSendableLevel.canMakeLevelsAnew(before: type, leadingTo: holeType, levels: levels)
			findsLevelsMadeAnew[holeType, default: [:]][type] = canMake
			return canMake
		}
	}

	/// What the loops through a fill that come back to `declaration` can hand it from an earlier round, whichever levels the seam
	/// has.
	mutating func loopsThroughFills(comingBackTo declaration: DeclarationID, from root: DeclarationID, in world: TypeFactsGraph) -> SeamLoopsThroughFills.ComingBack? {
		// The tree of `Sendable` levels holds the whole of the other one.
		loopsHandingSendableLevel.loops(comingBackTo: declaration, from: root, in: world)
	}

	/// The loops on the route `frames` that hand on levels of the places `holeTypes`, or of any where that is `nil`, from an
	/// earlier round.
	fileprivate mutating func loopsThroughFills(handing: SeamLoopsThroughFills.Handing, along frames: [DeclarationID?], leavingThrough declarationsBeneath: [DeclarationID?], toPlacesOf holeTypes: [SeamSignature.HoleType]?, in world: TypeFactsGraph) -> [SeamLoopsThroughFills.Loop] {
		guard let levelsOfSteps else { return [] }
		return switch handing {
		case .sendableLevel: loopsHandingSendableLevel.loops(along: frames, leavingThrough: declarationsBeneath, toPlacesOf: holeTypes, levels: levelsOfSteps, numbers: &labelNumbers, in: world)
		case .plainLevel: loopsHandingPlainLevel.loops(along: frames, leavingThrough: declarationsBeneath, toPlacesOf: holeTypes, levels: levelsOfSteps, numbers: &labelNumbers, in: world)
		}
	}

	/// For each frame of a route with `frameCount` frames, the labels whose nearest declaration for the site stands at the frame or
	/// beneath it, and the site’s own.
	fileprivate mutating func labelsBoundBeneath(framesUpTo frameCount: Int, answers: SeamSignature.Places.RouteAnswers, siteLabel: String?) -> [NumberedLabels] {
		GenerationWork.record(answers.positionBoundAt.count + frameCount, by: .findingValuesMadeAnew)
		var labels = [NumberedLabels](repeating: NumberedLabels(), count: frameCount)
		for (label, position) in answers.positionBoundAt {
			labels[min(position, frameCount - 1)].insert(labelNumbers.number(of: label))
		}
		if let siteLabel {
			labels[frameCount - 1].insert(labelNumbers.number(of: siteLabel))
		}
		for frame in labels.indices.dropLast().reversed() {
			labels[frame].formUnion(labels[frame + 1])
		}
		return labels
	}

	/// A loop on a route that comes back inside a `@Sendable` function, some step of which can’t hand on the level that the route
	/// goes down to a place.
	fileprivate struct LoopWithoutLevel {
		let loop: SeamLoopsThroughFills.LoopInSendableFunction
		/// The places built only if available that no level leads to there, so that they are `nil`. A library can’t know whether an
		/// app fills such a place, so only an app that does is refused.
		let placesLeftNil: Set<SeamLevelsOfSteps.DeclaredPlace>
	}

	/// The loops on the route `frames` that come back inside a `@Sendable` function to a type with a level that isn’t `Sendable`,
	/// each by the innermost of its types on the route.
	fileprivate mutating func innermostLoopsInSendableFunctions(along frames: [DeclarationID?], leadingTo holeType: SeamSignature.HoleType, in world: TypeFactsGraph) -> [SeamLoopsThroughFills.LoopInSendableFunction] {
		guard let levelsOfSteps else { return [] }
		var innermost = [SeamLoopsThroughFills.LoopInSendableFunction]()
		for loop in loopsHandingSendableLevel.loopsInSendableFunctions(along: frames, in: world) where levelsOfSteps.hasPlainLevel(world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable, leadingTo: holeType) {
			if innermost.last?.component == loop.component {
				innermost.removeLast()
			}
			innermost.append(loop)
		}
		return innermost
	}

	/// The loops on the route `frames` some step of which, inside a `@Sendable` function, holds no level that leads down the route
	/// to some of `places`, outermost first.
	///
	/// The route is read once for each place, from its end up.
	fileprivate mutating func loopsWithoutLevel(along route: [SeamSiteWalkStep], frames: [DeclarationID?], places: [SeamLevelsOfSteps.DeclaredPlace], in world: TypeFactsGraph) -> [LoopWithoutLevel] {
		guard let levelsOfSteps, !places.isEmpty else { return [] }
		let loops = loopsHandingSendableLevel.loopsInSendableFunctions(along: frames, in: world)
		guard !loops.isEmpty else { return [] }
		func type(ofFrame frame: Int) -> TypeDescription? {
			frames[frame].map { world.graph.nodes[Int($0)].scope.instantiable.concreteInstantiable }
		}
		var loopsWithoutLevel = [LoopWithoutLevel]()
		// For each place, the levels of each frame’s type that lead down the route to it, from the owner’s up.
		let levelsByFrameAndPlace = places.map { place in
			// `nil` for a frame between two rounds, whose levels the place doesn’t hang on.
			var levelsByFrame = [Set<SeamSignature.ScopeEnum.Key>?](repeating: nil, count: frames.count)
			var levels = if let calledType = type(ofFrame: route.count), calledType != place.ownerType {
				levelsOfSteps.levelsReadInSendableFunctions(ofCalled: calledType, leadingTo: place.holeType)
			} else {
				levelsOfSteps.levelsReadInSendableFunctions(holding: place)
			}
			levelsByFrame[route.count] = levels
			var index = route.count - 1
			while index >= 0 {
				// What fills a place has its level from the call’s case, which holds it beside the library type’s own.
				if case .property = route[index].kind, let source = type(ofFrame: index), let property = world.graph.nodes[Int(SeamAssembledPlaces.target(of: route[index].level, in: world))].property {
					let levelsOfSource = levelsOfSteps.levelsReadInSendableFunctions(of: source, leadingTo: place.holeType, through: property, holding: levels)
					// A step without a level of its own hands on the `Sendable` one of an earlier round, so the place hangs on that round.
					let levelsHandedOn = levels.filter(\.isSendable)
					// The step to a call whose place is filled hands on the level of the type that fills it.
					var builtFrame = index + 1
					while builtFrame + 2 < frames.count, frames[builtFrame + 1] == nil {
						builtFrame += 2
					}
					if levelsOfSource.isEmpty, !levelsHandedOn.isEmpty, let builtType = type(ofFrame: builtFrame), let earlierFrame = frames[..<index].indices.last(where: { type(ofFrame: $0) == builtType }) {
						index = earlierFrame
						levels = levelsHandedOn
					} else if levelsOfSource.isEmpty, let builtType = type(ofFrame: builtFrame), !levelsOfSteps.levelsHandedInSendableFunctions(to: builtType, leadingTo: place.holeType, by: .init(type: source, property: property, fill: nil)).madeAnew.isDisjoint(with: levels) {
						// A level made anew hangs on no level of the rounds above.
						break
					} else {
						levels = levelsOfSource
					}
				}
				levelsByFrame[index] = levels
				index -= 1
			}
			return (place: place, levelsByFrame: levelsByFrame)
		}
		GenerationWork.record(places.count * route.count, by: .findingValuesMadeAnew)
		for loop in loops {
			guard let builtType = type(ofFrame: loop.frame) else { continue }
			// Where the frame’s own function is a `@Sendable` one, it reads its level itself, also for a call beneath that closes on it.
			let ownFunctionsProperty = route[loop.frame - 1].opensSendableFunction ? loop.property : nil
			var placesLeftNil = Set<SeamLevelsOfSteps.DeclaredPlace>()
			for (place, levelsByFrame) in levelsByFrameAndPlace {
				guard let levels = levelsByFrame[loop.frame] else { continue }
				for handed in handedLevels(to: builtType, leadingTo: place.holeType, by: loop.reenteringSteps, butCallsOf: ownFunctionsProperty, in: levelsOfSteps) where handed.held.isDisjoint(with: levels) {
					if place.holeType.builtType.isOptional, handed.madeAnew.isDisjoint(with: levels) || !canMakeLevelsAnew(before: builtType, leadingTo: place.holeType, levels: levelsOfSteps) {
						placesLeftNil.insert(place)
					}
				}
			}
			if !placesLeftNil.isEmpty {
				loopsWithoutLevel.append(LoopWithoutLevel(loop: loop, placesLeftNil: placesLeftNil))
			}
		}
		return loopsWithoutLevel
	}

	/// The levels of `type` that lead to places of `holeType` and that a `@Sendable` function can hand it, for each of `steps`, which
	/// build it again: each such set of levels once, as a type has few. A step that
	/// builds the type for `ownFunctionsProperty` itself calls a function that needs none.
	private mutating func handedLevels(to type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, by steps: Set<SeamLevelsOfSteps.Step>, butCallsOf ownFunctionsProperty: Property?, in levelsOfSteps: SeamLevelsOfSteps) -> Set<SeamLevelsOfSteps.LevelsHandedOn> {
		let key = LeveledType(type: type, holeType: holeType, ownFunctionsProperty: ownFunctionsProperty)
		if let known = levelsHandedInSendableFunctions[key] {
			return known
		} else {
			GenerationWork.record(steps.count, by: .findingValuesMadeAnew)
			var handed = Set<SeamLevelsOfSteps.LevelsHandedOn>()
			for step in steps where step.fill != nil || step.property != ownFunctionsProperty {
				handed.insert(levelsOfSteps.levelsHandedInSendableFunctions(to: type, leadingTo: holeType, by: step))
			}
			levelsHandedInSendableFunctions[key] = handed
			return handed
		}
	}

	private struct LeveledType: Hashable {
		let type: TypeDescription
		let holeType: SeamSignature.HoleType
		let ownFunctionsProperty: Property?
	}

	private var levelsHandedInSendableFunctions = [LeveledType: Set<SeamLevelsOfSteps.LevelsHandedOn>]()

	/// Takes from `holes`, the places of the library type `seamType`, the declarations a cycle binds again whose label a level
	/// on the way to the place hands, where every round opens its own level and so hands its own value. Where some round hands
	/// on a level of an earlier one past such a declaration, it stays, and with it the error of a fill that reads the label.
	///
	/// Every loop of the tree is asked, wherever the place stands: a hole keeps the types of its first way alone, and another
	/// way can come to the place through others.
	mutating func leaveOutLabelsHandedInEachRound(ofPlaces holes: inout [SeamSignature.Hole], of seamType: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum], root: DeclarationID, in world: TypeFactsGraph) {
		var levels = levelsOfSteps
		var labelsOfEarlierRoundsByPlace = [SeamLevelsOfSteps.Place: SeamLoopsThroughFills.LabelsOfEarlierRounds]()
		func labelsOfEarlierRounds(leadingTo place: SeamLevelsOfSteps.Place) -> SeamLoopsThroughFills.LabelsOfEarlierRounds {
			if let known = labelsOfEarlierRoundsByPlace[place] {
				return known
			} else {
				let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType)
				levels = levelsOfSteps
				let labels = loopsHandingSendableLevel.labelsBoundPastLevelOfEarlierRound(leadingTo: place, root: root, levels: levelsOfSteps, in: world)
				labelsOfEarlierRoundsByPlace[place] = labels
				return labels
			}
		}
		/// A place behind a `Sendable` level can be read from a plain one too, which a later step of the loop hands on.
		func isHandedByEarlierRound(_ label: String, at hole: SeamSignature.Hole, among labels: KeyPath<SeamLoopsThroughFills.LabelsOfEarlierRounds, Set<String>>) -> Bool {
			labelsOfEarlierRounds(leadingTo: .init(holeType: hole.holeType, handing: .plainLevel))[keyPath: labels].contains(label)
				|| hole.isSendable && labelsOfEarlierRounds(leadingTo: .init(holeType: hole.holeType, handing: .sendableLevel))[keyPath: labels].contains(label)
		}
		var typesHandedEarlierValueByPlace = [SeamLevelsOfSteps.Place: [String: Set<TypeDescription>]]()
		/// Whether a level of an earlier round leads to the place with its own value of the label, past no type that binds it anew.
		func isValueOfEarlierRound(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			(hole.isSendable ? [.plainLevel, .sendableLevel] : [SeamLoopsThroughFills.Handing.plainLevel]).contains { handing in
				let place = SeamLevelsOfSteps.Place(holeType: hole.holeType, handing: handing)
				let labels = labelsOfEarlierRounds(leadingTo: place)
				guard labels.labels.contains(label) else { return false }
				if labels.typesHandedEarlierLevel.contains(hole.ownerType) {
					return true
				} else if let known = typesHandedEarlierValueByPlace[place]?[label] {
					return known.contains(hole.ownerType)
				} else {
					let types = loopsHandingSendableLevel.typesHandedEarlierValue(of: label, in: labels)
					typesHandedEarlierValueByPlace[place, default: [:]][label] = types
					return types.contains(hole.ownerType)
				}
			}
		}
		var typesWithoutLabelByPlace = [SeamLevelsOfSteps.Place: [String: Set<TypeDescription>]]()
		/// Whether a type of a loop binds the label only after what leads to the place, which then hands on an earlier one.
		func isBoundTooLate(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			(hole.isSendable ? [.plainLevel, .sendableLevel] : [SeamLoopsThroughFills.Handing.plainLevel]).contains { handing in
				let place = SeamLevelsOfSteps.Place(holeType: hole.holeType, handing: handing)
				if let known = typesWithoutLabelByPlace[place]?[label] {
					return known.contains(hole.ownerType)
				} else {
					let types = loopsHandingSendableLevel.typesHandedLevel(without: label, in: labelsOfEarlierRounds(leadingTo: place))
					typesWithoutLabelByPlace[place, default: [:]][label] = types
					return types.contains(hole.ownerType)
				}
			}
		}
		var typesLosingLabels = [SeamSignature.HoleType: [String: Set<TypeDescription>]]()
		/// Whether some round of the place's owner gets a plain level made anew, which knows nothing of what the loop binds before it.
		func isLostByLevelMadeAnew(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType)
			levels = levelsOfSteps
			return levelsOfSteps.hasPlainLevel(hole.ownerType, leadingTo: hole.holeType)
				&& typesLosing(label, leadingTo: hole.holeType, levels: levelsOfSteps, knownFrom: &typesLosingLabels).contains(hole.ownerType)
		}
		func declarationsLeft(of declarations: [SeamSignature.Hole.CycleReentryDeclaration], fields: [SeamSignature.Hole.Field], at hole: SeamSignature.Hole) -> [SeamSignature.Hole.CycleReentryDeclaration] {
			guard !declarations.isEmpty else { return declarations }
			let labelsHeld = Set(fields.map(\.property.label))
			// What the place's own case hands is read in the round that builds the place, whichever round its level is of. A place
			// built only if available can be left `nil` in a level that no round opened.
			let labelsOfCase = Set((hole.enumPlace?.values ?? []).map(\.property.label))
			return declarations.filter { declaration in
				let label = declaration.property.label
				return if declaration.property == hole.property {
					true
				} else if labelsOfCase.contains(label) {
					hole.holeType.builtType.isOptional && isHandedByEarlierRound(label, at: hole, among: \.labelsOfLevelsNoRoundOpened)
				} else {
					!labelsHeld.contains(label) || isBoundTooLate(label, at: hole) || isValueOfEarlierRound(label, at: hole) || isLostByLevelMadeAnew(label, at: hole)
				}
			}
		}
		for position in holes.indices where holes[position].innerSeamType == nil {
			let hole = holes[position]
			let declarations = declarationsLeft(of: hole.cycleReentryDeclarations, fields: hole.fields, at: hole)
			if declarations.count < hole.cycleReentryDeclarations.count {
				holes[position].cycleReentryDeclarations = declarations
			}
			for (index, facts) in hole.factsOfOtherWays.enumerated() {
				let declarations = declarationsLeft(of: facts.cycleReentryDeclarations, fields: facts.fields, at: hole)
				if declarations.count < facts.cycleReentryDeclarations.count {
					holes[position].factsOfOtherWays[index].cycleReentryDeclarations = declarations
				}
			}
		}
		Self.leaveOutLabelsRefusedInSomeRound(ofPlaces: &holes)
	}

	/// Takes from `holes`, a type's own places, the declarations outside a `@Sendable` function whose label a loop gives the
	/// same place another value of in each round. That refuses what fills the place, so the round that declares the label
	/// outside needs no second error. It is asked after `leaveOutLabelsHandedInEachRound(ofPlaces:of:scopeEnums:root:in:)`: a
	/// label that every round hands refuses nothing.
	static func leaveOutLabelsRefusedInSomeRound(ofPlaces holes: inout [SeamSignature.Hole]) {
		var labelsOfRoundsByPlace = [PlaceOfType: Set<String>]()
		for hole in holes where hole.innerSeamType == nil {
			let declarations = hole.cycleReentryDeclarations + hole.factsOfOtherWays.flatMap(\.cycleReentryDeclarations)
			guard !declarations.isEmpty else { continue }
			labelsOfRoundsByPlace[PlaceOfType(hole), default: []].formUnion(GenerationWork.taking(declarations, by: .findingValuesOfLaterRounds).lazy.map(\.property.label))
		}
		guard !labelsOfRoundsByPlace.isEmpty else { return }
		for position in holes.indices where holes[position].innerSeamType == nil {
			guard let labelsOfRounds = labelsOfRoundsByPlace[PlaceOfType(holes[position])] else { continue }
			func declarationsLeft(of declarations: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
				GenerationWork.taking(declarations, by: .findingValuesOfLaterRounds).filter { declaration in
					guard case .boundOutsideSendableFunction = declaration.reason else { return true }
					return !labelsOfRounds.contains(declaration.property.label)
				}
			}
			holes[position].uncarriedDeclarations = declarationsLeft(of: holes[position].uncarriedDeclarations)
			for index in holes[position].factsOfOtherWays.indices {
				holes[position].factsOfOtherWays[index].uncarriedDeclarations = declarationsLeft(of: holes[position].factsOfOtherWays[index].uncarriedDeclarations)
			}
		}
	}

	/// A place, by the type that declares it and its label there, whichever way leads to that type.
	private struct PlaceOfType: Hashable {
		init(_ hole: SeamSignature.Hole) {
			ownerType = hole.ownerType
			label = hole.property.label
		}

		let ownerType: TypeDescription
		let label: String
	}

	/// Tells each of `holes`, a type's own places that its levels name, of the declarations outside a `@Sendable` function that
	/// a way to the place among `sites`, the places of every way, can't bring it, where no way that the levels name has the
	/// label at all. A way round a loop inside such a function gets a level of its own, which holds none of the label: what
	/// fills the place and reads it would get `nil` there without a word.
	static func tellLabelsOfWaysWithoutPlace(to holes: inout [SeamSignature.Hole], among sites: [SeamSignature.Hole]) {
		var positionsByPlace = [PlaceOfType: [Int]]()
		for (position, hole) in holes.enumerated() where hole.innerSeamType == nil {
			positionsByPlace[PlaceOfType(hole), default: []].append(position)
		}
		let namedSites = Set(holes.map(\.site))
		var labelsHeldByPlace = [PlaceOfType: Set<String>]()
		for site in sites where site.innerSeamType == nil && !namedSites.contains(site.site) {
			let place = PlaceOfType(site)
			guard let positions = positionsByPlace[place] else { continue }
			for declaration in GenerationWork.taking(site.uncarriedDeclarationsOfEveryWay, by: .findingValuesOfLaterRounds) {
				guard case .boundOutsideSendableFunction = declaration.reason else { continue }
				var labelsHeld = labelsHeldByPlace[place] ?? Set(positions.flatMap { holes[$0].fieldsOfEveryWay.map(\.property.label) + holes[$0].uncarriedDeclarationsOfEveryWay.map(\.property.label) })
				if labelsHeld.insert(declaration.property.label).inserted {
					for position in positions {
						holes[position].uncarriedDeclarations.append(declaration)
					}
				}
				labelsHeldByPlace[place] = labelsHeld
			}
		}
	}

	/// The scopes met so far, each numbered by the order it is first met, with the steps down its edges: the members each
	/// step's place keeps are found once per scope, never again by each walk that passes it.
	typealias ScopeID = Int32
	fileprivate private(set) var scopes = [SeamCycleReentryScope]()
	fileprivate private(set) var stepsByScope = [[WayDownStep]?]()
	private var idByScope = [SeamCycleReentryScope: ScopeID]()

	fileprivate mutating func id(of scope: SeamCycleReentryScope) -> ScopeID {
		if let known = idByScope[scope] {
			return known
		} else {
			let id = ScopeID(scopes.count)
			idByScope[scope] = id
			scopes.append(scope)
			stepsByScope.append(nil)
			return id
		}
	}

	fileprivate mutating func setSteps(_ steps: [WayDownStep], of scope: ScopeID) {
		stepsByScope[Int(scope)] = steps
	}

	/// What a step down an edge from a build on a way down reaches.
	fileprivate enum WayDownStep {
		/// A call that closes a cycle on this member of the group built above.
		case closing(on: DeclarationID)
		/// A build of a member of the group, beneath.
		case scope(ScopeID)
		/// A fill, which is another seam's, or a member of another group, or what is no member: no way down to a call that
		/// closes a cycle on a member of the group passes it.
		case none
	}
}

/// One declaration between the function of a place a cycle closes on and a call beneath that closes it.
struct SeamCycleReentryBetween {
	let property: Property
	let declaringType: TypeDescription
	let declarationLocation: Dependency.DeclarationLocation?
	/// The type whose builder function takes the label as a parameter between the two, when a cycle nested inside passes
	/// it the declaration above, or `nil` when `declaringType` is between the two itself.
	let parameterTakingType: TypeDescription?
	let closedOnProperty: Property
	/// The type that instantiates `closedOnProperty` again.
	let reenteringType: TypeDescription
}

/// A declaration on a way down to a call that closes a cycle.
private struct SeamCycleReentryDeclarationOnPath {
	let property: Property
	let declaringType: TypeDescription
	let declarationLocation: Dependency.DeclarationLocation?
	/// For a parameter of a builder function a cycle closes on, the scope whose function takes it.
	let parameterOfScope: SeamCycleReentryMemo.ScopeID?
	/// For a declaration a cycle nested inside a scope between declares, the type that scope builds.
	var typeOfScopeNestedCyclePassesIt: TypeDescription?
}

extension SeamAssembledPlaces {
	/// The declarations the cycles of the seam's tree hand the owner of the site `hole` names, a `.place` event's step
	/// with the route `walk` holds at that event, when they build it again, in the order the tree's site reads them
	/// (`SeamBuilderParameters.fields(of:)`): for each scope on the route below the root that a call beneath closes a
	/// cycle on, outermost first, the declarations between its function and those calls, the first of each label, but the
	/// site's own label and the labels whose nearest declaration at the site is inside the function, which are bound
	/// again at each level. `answers` are the site's along its route (`SeamSignature.Places.RouteAnswers`).
	///
	/// What fills another library type's place is such a scope too where a call beneath builds it again in the seam's own
	/// function: that function hands every round's places the level the first one was handed. A round that comes back through
	/// the library type's place again is handed a level of its own, and closes nothing here.
	///
	/// A site is told the same of the loops that come back through what fills another library type's place
	/// (`SeamLoopsThroughFills`), so that its caller is refused only a fill that reads what such a loop binds anew.
	///
	/// Each place's declarations are read once per `memo`: the work grows with the builds on the ways down from the places
	/// cycles close on, never with the sites.
	func cycleReentries(of walk: SeamSiteWalk, to hole: SeamSiteWalkStep, answers: SeamSignature.Places.RouteAnswers, memo: inout SeamCycleReentryMemo) -> [SeamSignature.Hole.CycleReentryDeclaration] {
		let world = drafts.world
		func concreteType(of declaration: DeclarationID) -> TypeDescription {
			world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
		}
		// Each frame of the route, root first, as the tree's site holds them: the scope each step leaves, a fill's own
		// frame building nothing of the seam's, then the owner.
		var frameVariants: [VariantID?] = walk.route.map { step in
			if case .filled = step.kind {
				nil
			} else {
				step.level.variant
			}
		}
		frameVariants.append(hole.level.variant)
		let siteProperty = world.graph.nodes[Int(Self.target(of: hole.level, in: world))].property
		let siteLabel = siteProperty?.label
		// How many `@Sendable` functions enclose what each frame binds, its own included.
		var sendableDepthByFrame = [0]
		for step in walk.route {
			sendableDepthByFrame.append(sendableDepthByFrame[sendableDepthByFrame.count - 1] + (step.opensSendableFunction ? 1 : 0))
		}
		let siteSendableDepth = sendableDepthByFrame[sendableDepthByFrame.count - 1]

		var membersAboveByGroup = [Int32: [DeclarationID]]()
		var reentries = [SeamSignature.Hole.CycleReentryDeclaration]()
		var labelsOfReentries = Set<String>()
		/// The numbers of `labelsOfReentries`.
		var numberedLabelsTold = NumberedLabels()
		/// Whether the site is told of what a loop that comes back to the route's `frame` binds under `label`.
		func isTold(_ label: String, atFrame frame: Int) -> Bool {
			// Most labels of an inner loop were told by an outer one.
			!labelsOfReentries.contains(label)
				&& label != siteLabel
				&& (answers.positionBoundAt[label] ?? -1) < frame
				&& (walk.route[frame - 1].declaringDeclaration >= 0 || answers.labelsBoundOutsideSendableFunction.contains(label))
		}
		func append(_ declarationsBetween: [SeamCycleReentryBetween], closedOn declaration: DeclarationID, atFrame frame: Int, isThroughFill: Bool) {
			let declaringDeclaration = walk.route[frame - 1].declaringDeclaration
			let isFilled = declaringDeclaration < 0
			// A loop through a fill comes back to no scope that a fill builds.
			guard !isFilled || !isThroughFill else { return }
			let closedOnDeclaringType: TypeDescription? = if isFilled {
				// The step before `.filled` is the call's `.fill`.
				walk.route.prefix(frame - 1).last.flatMap { walk.filledHole(ofEdge: $0.level)?.ownerType }
			} else {
				concreteType(of: declaringDeclaration)
			}
			guard let closedOnDeclaringType else { return }
			for between in declarationsBetween where isTold(between.property.label, atFrame: frame) {
				labelsOfReentries.insert(between.property.label)
				numberedLabelsTold.insert(memo.labelNumbers.number(of: between.property.label))
				reentries.append(SeamSignature.Hole.CycleReentryDeclaration(
					property: between.property,
					declaringType: between.declaringType,
					declarationLocation: between.declarationLocation,
					parameterTakingType: between.parameterTakingType,
					closedOnProperty: between.closedOnProperty,
					closedOnBuiltType: concreteType(of: declaration),
					closedOnDeclaringType: closedOnDeclaringType,
					reenteringType: between.reenteringType,
					placeIsInFurtherSendableFunction: isThroughFill || sendableDepthByFrame[frame] < siteSendableDepth,
				))
			}
		}
		for (frame, variant) in frameVariants.enumerated() {
			guard let cycles = variantCycleParameters, let variant else { continue }
			let declaration = world.declaration(of: variant)
			let group = cycles.cycleGroups[Int(declaration)]
			guard group >= 0 else { continue }
			let scope = SeamCycleReentryScope(variant: variant, membersAbove: cycles.placeMembers(of: declaration, in: membersAboveByGroup[group, default: []], in: world))
			membersAboveByGroup[group, default: []].append(declaration)
			guard frame > 0, let closedOnProperty = world.graph.nodes[Int(declaration)].property else { continue }
			append(declarationsBetween(closedOn: memo.id(of: scope), closedOnProperty: closedOnProperty, cycles: cycles, memo: &memo), closedOn: declaration, atFrame: frame, isThroughFill: false)
		}
		if let siteProperty {
			let owner = world.graph.nodes[Int(world.declaration(of: hole.level.variant))].scope.instantiable
			let holeType = SeamSignature.Hole.holeType(of: siteProperty, declaredBy: owner.dependencies.first { $0.property == siteProperty })
			let frames = frameVariants.map { $0.map(world.declaration) }
			let declarationsBeneath = declarationsBuilt(along: walk.route) + [Self.target(of: hole.level, in: world)]
			// The labels that no loop can tell of where it comes back to a frame, since they are bound beneath it. Most frames of a loop
			// have none left but these and those that the outer frames told of.
			var labelsBoundBeneathFrames = [NumberedLabels]()
			func mayTell(of loop: SeamLoopsThroughFills.Loop) -> Bool {
				if labelsBoundBeneathFrames.isEmpty {
					labelsBoundBeneathFrames = memo.labelsBoundBeneath(framesUpTo: frames.count, answers: answers, siteLabel: siteLabel)
				}
				var settled = labelsBoundBeneathFrames[loop.frame]
				settled.formUnion(numberedLabelsTold)
				return !loop.numberedLabels.isSubset(of: settled)
			}
			for loop in memo.loopsThroughFills(handing: siteSendableDepth > 0 ? .sendableLevel : .plainLevel, along: frames, leavingThrough: declarationsBeneath, toPlacesOf: [holeType], in: world) where mayTell(of: loop) {
				append(loop.declarationsBetween { isTold($0, atFrame: loop.frame) }, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true)
			}
			if siteSendableDepth == 0 {
				// A later round of a place that no `@Sendable` function encloses can stand in one, with a level made anew.
				for loop in memo.loopsThroughFills(handing: .sendableLevel, along: frames, leavingThrough: declarationsBeneath, toPlacesOf: [holeType], in: world) where mayTell(of: loop) {
					let labelsLost = memo.labelsLostByLevelsMadeAnew(among: loop.labels.filter { isTold($0, atFrame: loop.frame) }, before: owner.concreteInstantiable, leadingTo: holeType)
					guard !labelsLost.isEmpty else { continue }
					append(loop.declarationsBetween { labelsLost.contains($0) && isTold($0, atFrame: loop.frame) }, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true)
				}
			}
			let place = SeamLevelsOfSteps.DeclaredPlace(holeType: holeType, ownerType: owner.concreteInstantiable, property: siteProperty)
			if holeType.builtType.isOptional, let loop = memo.loopsWithoutLevel(along: walk.route, frames: frames, places: [place], in: world).first(where: { !$0.placesLeftNil.isEmpty })?.loop {
				let declaringDeclaration = walk.route[loop.frame - 1].declaringDeclaration
				reentries.append(.leavingNil(
					siteProperty,
					of: owner.concreteInstantiable,
					declaredAt: owner.dependencies.first { $0.property == siteProperty }?.declarationLocation,
					closedOnProperty: loop.property,
					closedOnBuiltType: concreteType(of: loop.declaration),
					closedOnDeclaringType: declaringDeclaration >= 0 ? concreteType(of: declaringDeclaration) : nil,
					reenteringType: loop.reenteringType,
				))
			}
		}
		return reentries
	}

	/// Where the route to the site `hole` first builds the type inside which each loop on it turns, for the loops that come back in
	/// a `@Sendable` function: the innermost type of each. Such a round can be built with a level made anew, and what is bound above
	/// the frame then doesn’t reach it (`SeamCycleReentryMemo.labelsLostByLevelsMadeAnew(among:before:leadingTo:)`).
	func loopsMakingLevelsAnew(on route: [SeamSiteWalkStep], to hole: SeamSiteWalkStep, memo: inout SeamCycleReentryMemo) -> [LoopMakingLevelAnew] {
		let world = drafts.world
		guard let siteProperty = world.graph.nodes[Int(Self.target(of: hole.level, in: world))].property else { return [] }
		let owner = world.graph.nodes[Int(world.declaration(of: hole.level.variant))].scope.instantiable
		let place = SeamLevelsOfSteps.DeclaredPlace(
			holeType: SeamSignature.Hole.holeType(of: siteProperty, declaredBy: owner.dependencies.first { $0.property == siteProperty }),
			ownerType: owner.concreteInstantiable,
			property: siteProperty,
		)
		var frames: [DeclarationID?] = route.map { step in
			if case .filled = step.kind {
				nil
			} else {
				world.declaration(of: step.level.variant)
			}
		}
		frames.append(world.declaration(of: hole.level.variant))
		return memo.innermostLoopsInSendableFunctions(along: frames, leadingTo: place.holeType, in: world).map { loop in
			LoopMakingLevelAnew(
				frame: loop.frame,
				property: loop.property,
				type: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
				holeType: place.holeType,
			)
		}
	}

	struct LoopMakingLevelAnew {
		let frame: Int
		let property: Property
		let type: TypeDescription
		/// What the level leads to.
		let holeType: SeamSignature.HoleType
	}

	/// A scope on a route down the seam's tree that a cycle in its tree closes on: where it is on the route, the type it
	/// builds, the declaration whose type declares its property (`-1` beneath a fill), and the declarations between its
	/// function and the calls beneath that close on it.
	struct ScopeClosedOnAlongRoute {
		/// The index of the scope among the route's frames: the scopes the route's steps leave, then the scope at its end.
		let frame: Int
		let builtType: TypeDescription
		let declaringDeclaration: DeclarationID
		let declarationsBetween: [SeamCycleReentryBetween]
		/// Where those calls are beneath what fills another library type's place, the place that the level leads to which
		/// the loop hands on.
		var handedThroughFill: SeamLevelsOfSteps.Place?
		/// Where a loop through a fill leaves places `nil` that the scope leads to, these places with how the loop comes back.
		var leavingNil: PlacesLeftNil?
	}

	/// The places that a loop leaves `nil`, with the declaration that it comes back to and the type that builds it again.
	struct PlacesLeftNil {
		let places: Set<SeamLevelsOfSteps.DeclaredPlace>
		let closedOnProperty: Property
		let reenteringType: TypeDescription
	}

	/// Of which places the levels that a loop through a fill hands on are asked for.
	enum HoleTypesHandedOn {
		/// Every loop through a fill, whichever levels it hands on.
		case any
		/// The loops that hand on a level of one of these.
		case of([SeamLevelsOfSteps.DeclaredPlace])
	}

	/// The scopes on `route`, a route the walk holds, and the scope at its end, `lastVariant`, that a cycle in their trees
	/// closes on, outermost first, as `SeamBuilderParameters.holesPassedUp` meets them on the way to a call
	/// (`declarationACycleClosesOn`), each with the declarations between its function and the calls that close on it,
	/// before any site's filter: first those that the seam's own functions close on, then those that a loop through what fills
	/// another library type's place comes back to, once for each place that a level leads to which it hands on. A scope no
	/// call beneath closes on has none and is left out. With `onlyAtEnd`, only the scope at the route’s end is told of.
	func scopesClosedOn(along route: [SeamSiteWalkStep], endingAt lastVariant: VariantID, handingOnPlacesOf holeTypesHandedOn: HoleTypesHandedOn, onlyAtEnd: Bool = false, memo: inout SeamCycleReentryMemo) -> [ScopeClosedOnAlongRoute] {
		let world = drafts.world
		var frameVariants: [VariantID?] = route.map { step in
			if case .filled = step.kind {
				nil
			} else {
				step.level.variant
			}
		}
		frameVariants.append(lastVariant)
		var membersAboveByGroup = [Int32: [DeclarationID]]()
		var scopes = [ScopeClosedOnAlongRoute]()
		for (frame, variant) in frameVariants.enumerated() {
			guard let cycles = variantCycleParameters, let variant else { continue }
			let declaration = world.declaration(of: variant)
			let group = cycles.cycleGroups[Int(declaration)]
			guard group >= 0 else { continue }
			let scope = SeamCycleReentryScope(variant: variant, membersAbove: cycles.placeMembers(of: declaration, in: membersAboveByGroup[group, default: []], in: world))
			membersAboveByGroup[group, default: []].append(declaration)
			guard frame > 0, !onlyAtEnd || frame == route.count, let closedOnProperty = world.graph.nodes[Int(declaration)].property else { continue }
			let declarationsBetween = declarationsBetween(closedOn: memo.id(of: scope), closedOnProperty: closedOnProperty, cycles: cycles, memo: &memo)
			guard !declarationsBetween.isEmpty else { continue }
			scopes.append(ScopeClosedOnAlongRoute(
				frame: frame,
				builtType: world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable,
				declaringDeclaration: route[frame - 1].declaringDeclaration,
				declarationsBetween: declarationsBetween,
			))
		}
		let frames = frameVariants.map { $0.map(world.declaration) }
		for handing in SeamLoopsThroughFills.Handing.allCases {
			let holeTypes: [SeamSignature.HoleType]? = switch holeTypesHandedOn {
			case .any: nil
			case let .of(places): places.map(\.holeType)
			}
			for loop in memo.loopsThroughFills(handing: handing, along: frames, leavingThrough: declarationsBuilt(along: route) + [nil], toPlacesOf: holeTypes, in: world) where !onlyAtEnd || loop.frame == route.count {
				scopes.append(ScopeClosedOnAlongRoute(
					frame: loop.frame,
					builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
					declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
					declarationsBetween: loop.declarationsBetween { _ in true },
					handedThroughFill: loop.place,
				))
			}
		}
		if case let .of(places) = holeTypesHandedOn {
			// A level made anew needs no word here: a call's place is told of everything that is bound on the way to the call.
			for loopWithoutLevel in memo.loopsWithoutLevel(along: route, frames: frames, places: places.filter(\.holeType.builtType.isOptional), in: world) where !loopWithoutLevel.placesLeftNil.isEmpty {
				let loop = loopWithoutLevel.loop
				scopes.append(ScopeClosedOnAlongRoute(
					frame: loop.frame,
					builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
					declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
					declarationsBetween: [],
					leavingNil: PlacesLeftNil(places: loopWithoutLevel.placesLeftNil, closedOnProperty: loop.property, reenteringType: loop.reenteringType),
				))
			}
		}
		return scopes
	}

	/// The declaration that each step of `route` builds, or `nil` for a step that leads to what fills a place.
	private func declarationsBuilt(along route: [SeamSiteWalkStep]) -> [DeclarationID?] {
		route.map { step in
			switch step.kind {
			case .property: Self.target(of: step.level, in: drafts.world)
			case .fill, .filled: nil
			}
		}
	}

	/// Whether the scope of the type that declares `dependency` binds it for the scopes beneath: an instantiated, aliased or
	/// forwarded property, as `SeamBuilderParameters.declarationsBound(by:includingForwardedProperties:reason:)` counts them.
	static func isBoundByItsScope(_ dependency: Dependency) -> Bool {
		switch dependency.source {
		case .instantiated, .aliased, .forwarded:
			true
		case .received:
			false
		}
	}

	/// The node the edge of `level` builds.
	fileprivate static func target(of level: SeamPlacesLevelID, in world: TypeFactsGraph) -> Int32 {
		let edges = world.edges(from: world.declaration(of: level.variant))
		return edges[edges.startIndex + Int(level.edge)]
	}

	/// The declarations between the function of `scope` and each call beneath it that closes a cycle on it
	/// (`SeamBuilderParameters.declarationsBetween(closedOnScope:closedOnDeclaration:)`): the first of each label, less the
	/// scope's own property and the labels it declares itself; a parameter of a scope between, which a cycle nested
	/// inside passes, is reported as the declaration that cycle's closing call passes it.
	///
	/// The answer is found once for each scope, whose variant says which property it is, however many routes pass it.
	private func declarationsBetween(closedOn scope: SeamCycleReentryMemo.ScopeID, closedOnProperty: Property, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
		if let known = memo.declarationsBetweenByScope[scope] {
			return known
		} else {
			let declarationsBetween = findDeclarationsBetween(closedOn: scope, closedOnProperty: closedOnProperty, cycles: cycles, memo: &memo)
			memo.declarationsBetweenByScope[scope] = declarationsBetween
			return declarationsBetween
		}
	}

	private func findDeclarationsBetween(closedOn scope: SeamCycleReentryMemo.ScopeID, closedOnProperty: Property, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
		let world = drafts.world
		let instantiable = world.graph.nodes[Int(world.declaration(of: memo.scopes[Int(scope)].variant))].scope.instantiable
		var ownLabels: Set<String> = [closedOnProperty.label]
		for dependency in instantiable.dependencies where Self.isBoundByItsScope(dependency) {
			ownLabels.insert(dependency.property.label)
		}
		let (declarations, reenteringTypes) = declarationsOfCycles(closingOn: scope, cycles: cycles, memo: &memo)
		return zip(declarations, reenteringTypes).compactMap { declaration, reenteringType in
			guard !ownLabels.contains(declaration.property.label) else { return nil }
			// A nested cycle's parameter is bound by a declaration beneath the scope that takes it, so the chain ends.
			var binding = declaration
			var scopesPassed = Set<SeamCycleReentryMemo.ScopeID>()
			while let parameterScope = binding.parameterOfScope, scopesPassed.insert(parameterScope).inserted {
				let onPaths = memo.declarationsOnPaths[parameterScope] ?? joinedDeclarations(beneath: parameterScope, cycles: cycles, includesNestedCycles: false, memo: &memo).declarations
				memo.declarationsOnPaths[parameterScope] = onPaths
				guard let next = onPaths.first(where: { $0.property.label == binding.property.label }) else { break }
				binding = next
			}
			return SeamCycleReentryBetween(
				property: binding.property,
				declaringType: binding.declaringType,
				declarationLocation: binding.declarationLocation,
				parameterTakingType: declaration.parameterOfScope.map { _ in declaration.declaringType } ?? declaration.typeOfScopeNestedCyclePassesIt,
				closedOnProperty: closedOnProperty,
				reenteringType: reenteringType,
			)
		}
	}

	/// What the calls beneath `scope` that close on it take, with what the cycles nested inside declare, and the type that
	/// makes the call each declaration's first path reaches: first the cycles nested beneath, each after every one beneath
	/// it, each folded once per memo.
	private func declarationsOfCycles(closingOn scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> (declarations: [SeamCycleReentryDeclarationOnPath], reenteringTypes: [TypeDescription]) {
		if let known = memo.declarationsOfNestedCycles[scope], let reenteringTypes = memo.reenteringTypesOfNestedCycles[scope] {
			return (known, reenteringTypes)
		}
		let group = cycles.cycleGroups[Int(drafts.world.declaration(of: memo.scopes[Int(scope)].variant))]
		let nestedScopes = memo.groupsWithManyWays.contains(group) ? nil : scopesClosedOnInPostOrder(beneath: scope, cycles: cycles, memo: &memo)
		guard let nestedScopes else {
			memo.groupsWithManyWays.insert(group)
			if let declarations = firstDeclarationsOfLabels(closingOn: scope, cycles: cycles, memo: &memo) {
				memo.declarationsOfNestedCycles[scope] = declarations.declarations
				memo.reenteringTypesOfNestedCycles[scope] = declarations.reenteringTypes
				memo.scopesReadByWays[group, default: []].append(scope)
				return declarations
			} else {
				// From here on the group is read as if it had been read by its scopes from the start.
				memo.groupsWithManyWays.remove(group)
				memo.groupsReadByScopes.insert(group)
				for scopeReadByWays in memo.scopesReadByWays.removeValue(forKey: group) ?? [] {
					memo.declarationsOfNestedCycles[scopeReadByWays] = nil
					memo.reenteringTypesOfNestedCycles[scopeReadByWays] = nil
				}
				return declarationsOfCycles(closingOn: scope, cycles: cycles, memo: &memo)
			}
		}
		for nestedScope in nestedScopes + [scope] where memo.declarationsOfNestedCycles[nestedScope] == nil {
			let joined = joinedDeclarations(beneath: nestedScope, cycles: cycles, includesNestedCycles: true, memo: &memo)
			memo.declarationsOfNestedCycles[nestedScope] = joined.declarations
			memo.reenteringTypesOfNestedCycles[nestedScope] = joined.reenteringTypes
		}
		return (memo.declarationsOfNestedCycles[scope] ?? [], memo.reenteringTypesOfNestedCycles[scope] ?? [])
	}

	/// The steps down the edges of `scope`, a build of a member of `group`, in edge order. The members above it that its
	/// key keeps are every one a call beneath it can close on, so they decide what closes where on every path to it.
	private func wayDownSteps(from scopeID: SeamCycleReentryMemo.ScopeID, group: Int32, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryMemo.WayDownStep] {
		if let known = memo.stepsByScope[Int(scopeID)] {
			return known
		} else {
			let world = drafts.world
			let scope = memo.scopes[Int(scopeID)]
			let declaration = world.declaration(of: scope.variant)
			let path = scope.membersAbove + [declaration]
			let steps: [SeamCycleReentryMemo.WayDownStep] = zip(world.edges(from: declaration), world.calls(of: scope.variant)).map { target, callee in
				if world.graph.nodes[Int(target)].key.isFill || cycles.cycleGroups[Int(target)] != group {
					.none
				} else if let member = path.first(where: { world.closesCycle(target, on: $0) }) {
					.closing(on: member)
				} else {
					.scope(memo.id(of: SeamCycleReentryScope(variant: callee, membersAbove: cycles.placeMembers(of: target, in: path, in: world))))
				}
			}
			GenerationWork.record(steps.count, by: .findingSeamReentrySteps)
			memo.setSteps(steps, of: scopeID)
			return steps
		}
	}

	/// The scopes beneath `scope` on ways down to calls closing on it that a call beneath them closes a cycle on, each
	/// after every such scope beneath it; `nil` where the ways down pass the same declarations beneath so many sets of
	/// members that reading each scope would double with each layer of such declarations.
	private func scopesClosedOnInPostOrder(beneath scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryMemo.ScopeID]? {
		let world = drafts.world
		let group = cycles.cycleGroups[Int(world.declaration(of: memo.scopes[Int(scope)].variant))]
		// The members the calls beneath each scope close on: one member of a cycle identity is built on a path.
		var closedOnBeneath = [SeamCycleReentryMemo.ScopeID: Set<DeclarationID>]()
		var closedOn = [SeamCycleReentryMemo.ScopeID]()
		var scopesEntered = 0
		let scopesEnteredPerDeclaration = SeamSignatureObservation.scopesEnteredPerDeclaration ?? Self.scopesEnteredPerDeclaration
		var toVisit = [(scope: scope, isEntered: false)]
		while let (visitedScope, isEntered) = toVisit.popLast() {
			guard closedOnBeneath[visitedScope] == nil else { continue }
			let steps = wayDownSteps(from: visitedScope, group: group, cycles: cycles, memo: &memo)
			if isEntered {
				var members = Set<DeclarationID>()
				for step in steps {
					switch step {
					case let .closing(member):
						members.insert(member)
					case let .scope(child):
						members.formUnion(closedOnBeneath[child] ?? [])
					case .none:
						break
					}
				}
				closedOnBeneath[visitedScope] = members
				if visitedScope != scope, members.contains(world.declaration(of: memo.scopes[Int(visitedScope)].variant)) {
					closedOn.append(visitedScope)
				}
			} else {
				scopesEntered += 1
				if scopesEntered > scopesEnteredPerDeclaration, !mayEnterFurtherScope(afterEntering: scopesEntered, ofGroup: group, scopesEnteredPerDeclaration: scopesEnteredPerDeclaration, cycles: cycles, memo: &memo) {
					return nil
				}
				toVisit.append((visitedScope, true))
				for case let .scope(child) in steps.reversed() {
					toVisit.append((child, false))
				}
			}
		}
		return closedOn
	}

	/// What a scope between a call and the function the call closes a cycle on declares itself, in order, with the type
	/// it builds and the labels it binds, which hide what a cycle nested inside declares.
	private func declarationsOfScope(_ scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, memo: SeamCycleReentryMemo) -> (builtType: TypeDescription, own: [SeamCycleReentryDeclarationOnPath], labelsBound: Set<String>) {
		let world = drafts.world
		let declaration = world.declaration(of: memo.scopes[Int(scope)].variant)
		let instantiable = world.graph.nodes[Int(declaration)].scope.instantiable
		let builtType = instantiable.concreteInstantiable
		var own = [SeamCycleReentryDeclarationOnPath]()
		var labelsBound = Set(world.graph.nodes[Int(declaration)].property.map { [$0.label] } ?? [])
		for dependency in instantiable.dependencies where Self.isBoundByItsScope(dependency) {
			own.append(SeamCycleReentryDeclarationOnPath(property: dependency.property, declaringType: builtType, declarationLocation: dependency.declarationLocation, parameterOfScope: nil))
			labelsBound.insert(dependency.property.label)
		}
		// The parameters of its function at this place, each declared, as far as a fill's reader is told, by the first
		// type in the function's body that receives it, then as the function's own.
		let parameters = cycles.parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: memo.scopes[Int(scope)].membersAbove))
		for parameter in parameters {
			own.append(SeamCycleReentryDeclarationOnPath(property: parameter.parameter.property, declaringType: parameter.receiver.type, declarationLocation: parameter.receiver.declarationLocation, parameterOfScope: nil))
		}
		for parameter in parameters {
			own.append(SeamCycleReentryDeclarationOnPath(property: parameter.parameter.property, declaringType: builtType, declarationLocation: nil, parameterOfScope: scope))
			labelsBound.insert(parameter.parameter.property.label)
		}
		return (builtType, own, labelsBound)
	}

	/// Whether `scopesClosedOnInPostOrder(beneath:cycles:memo:)`, which entered `scopesEntered` scopes of `group`, may go
	/// on: a limit on the scopes there are beneath a scope, whatever the order they are entered in. A group whose scopes are
	/// read in any case has none.
	private func mayEnterFurtherScope(afterEntering scopesEntered: Int, ofGroup group: Int32, scopesEnteredPerDeclaration: Int, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> Bool {
		if memo.declarationCountByGroup.isEmpty {
			for group in cycles.cycleGroups where group >= 0 {
				memo.declarationCountByGroup[group, default: 0] += 1
			}
		}
		return memo.groupsReadByScopes.contains(group) || scopesEntered <= scopesEnteredPerDeclaration * memo.declarationCountByGroup[group, default: 0]
	}

	/// How many scopes `scopesClosedOnInPostOrder(beneath:cycles:memo:)` enters for each declaration of the group before
	/// the ways down are read by `firstDeclarationsOfLabels(closingOn:cycles:memo:)` instead, which reads the calls of a
	/// small loop more often than its scopes are read.
	private static var scopesEnteredPerDeclaration: Int {
		64
	}

	/// How many calls `firstDeclarationsOfLabels(closingOn:cycles:memo:)` reads for one scope and each declaration of the group
	/// before it gives up. Layers that all lead back to the first take fewer than twenty. Where calls lead back into the middle
	/// of the layers too, each cycle inside another is read again on each way around it: thousands for each declaration with
	/// seven layers, and four times as many with each further one.
	private static var callsReadPerDeclaration: Int {
		256
	}

	/// What `declarationsOfCycles(closingOn:cycles:memo:)` gives for `scope`, found without reading each scope beneath it.
	/// Only the first declaration of each label is told, so the ways down are followed in the same order, each beneath
	/// every member above it, and a way is left out only where each label that a type on it can declare has its first
	/// declaration already: such a way adds nothing.
	///
	/// Each way followed adds a label and is no longer than the group, so the work doesn't grow with the ways, but it can with
	/// the cycles nested inside others: `nil` where it takes more than `callsReadPerDeclaration`.
	private func firstDeclarationsOfLabels(closingOn scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> (declarations: [SeamCycleReentryDeclarationOnPath], reenteringTypes: [TypeDescription])? {
		/// A scope on the way being followed.
		struct ScopeOnWay {
			let scope: SeamCycleReentryMemo.ScopeID
			var stepsLeft: ArraySlice<SeamCycleReentryMemo.WayDownStep>
			/// Whether a way through the scope has reached a call that closes the cycle, and what the scope declares is told.
			var isTold = false
			/// Whether what the cycles that close on the scope itself declare is told, which comes before its own.
			var hasToldNestedCycles = false
		}
		/// The search beneath one scope for the calls that close a cycle on it.
		struct Search {
			let closedOn: DeclarationID
			/// The way being followed, from the scope the cycle closes on.
			var way: [ScopeOnWay]
			/// The declarations that a way followed has passed. Beneath the first scope of each, whether a way leads to such a
			/// call is found by following it; only a further one is asked first.
			var declarationsPassed = Set<DeclarationID>()
			/// While the scopes of the way are told, the last first: which is next, and the type whose call closes the cycle.
			var telling: (position: Int, reenteringType: TypeDescription)?
			/// For a cycle nested inside others, the labels that the scopes it is nested in bind, which hide its own.
			var hiddenLabels = Set<String>()
			/// For a cycle nested inside others, the type that the outermost scope it is nested in builds, and the type whose
			/// call closes the cycle around that scope.
			var nestedIn: (type: TypeDescription, reenteringType: TypeDescription)?
		}
		let world = drafts.world
		let group = cycles.cycleGroups[Int(world.declaration(of: memo.scopes[Int(scope)].variant))]
		var declarations = [SeamCycleReentryDeclarationOnPath]()
		var reenteringTypes = [TypeDescription]()
		var callsRead = 0
		let mostCallsRead = Self.callsReadPerDeclaration * memo.declarationCountByGroup[group, default: 0]
		/// The declarations on ways from `scope` that pass no member above it to calls that close a cycle on `closedOn`, but
		/// `closedOn` itself; `nil` where there is no such way.
		func declarationsOnWays(from scope: SeamCycleReentryScope, toCallsClosingOn closedOn: DeclarationID) -> Set<DeclarationID>? {
			let start = world.declaration(of: scope.variant)
			let cyclesAbove = Set(scope.membersAbove.map(world.cycle(of:)))
			var buildersByDeclaration: [DeclarationID: [DeclarationID]] = [start: []]
			var toVisit = [start]
			var declarationsOnWays = Set<DeclarationID>()
			let callsReadBefore = callsRead
			while let declaration = toVisit.popLast() {
				let edges = world.edges(from: declaration)
				callsRead += edges.count
				for target in edges where !world.graph.nodes[Int(target)].key.isFill && cycles.cycleGroups[Int(target)] == group {
					if world.closesCycle(target, on: closedOn) {
						declarationsOnWays.insert(declaration)
					} else if !cyclesAbove.contains(world.cycle(of: target)) {
						if buildersByDeclaration[target] == nil {
							toVisit.append(target)
						}
						buildersByDeclaration[target, default: []].append(declaration)
					}
				}
			}
			GenerationWork.record(callsRead - callsReadBefore, by: .findingSeamReentrySteps)
			guard !declarationsOnWays.isEmpty else { return nil }
			toVisit = Array(declarationsOnWays)
			while let declaration = toVisit.popLast() {
				for builder in buildersByDeclaration[declaration, default: []] where declarationsOnWays.insert(builder).inserted {
					toVisit.append(builder)
				}
			}
			declarationsOnWays.remove(closedOn)
			return declarationsOnWays
		}
		let declarationsBeneath = declarationsOnWays(from: memo.scopes[Int(scope)], toCallsClosingOn: world.declaration(of: memo.scopes[Int(scope)].variant)) ?? []
		if declarationsBeneath.contains(where: { memo.labelsDeclaredByDeclaration[$0] == nil }) {
			for declaration in cycles.cycleGroups.indices where cycles.cycleGroups[declaration] == group {
				memo.labelsDeclaredByDeclaration[DeclarationID(declaration)] = Set(world.graph.nodes[declaration].scope.instantiable.dependencies.lazy.filter(Self.isBoundByItsScope).map(\.property.label))
			}
			for (place, parameters) in cycles.parametersByPlace where cycles.cycleGroups[Int(place.declaration)] == group {
				memo.labelsDeclaredByDeclaration[place.declaration, default: []].formUnion(parameters.map(\.parameter.property.label))
			}
		}
		let labelsDeclared = memo.labelsDeclaredByDeclaration
		/// The labels that a type on some way can declare and that have no declaration yet.
		var labelsLeft = declarationsBeneath.reduce(into: Set<String>()) { $0.formUnion(labelsDeclared[$1, default: []]) }
		func canAddLabel(_ declaration: DeclarationID, hiddenLabels: Set<String>) -> Bool {
			labelsDeclared[declaration, default: []].contains { labelsLeft.contains($0) && !hiddenLabels.contains($0) }
		}
		func search(closingOn scope: SeamCycleReentryMemo.ScopeID) -> Search {
			let steps = wayDownSteps(from: scope, group: group, cycles: cycles, memo: &memo)
			return Search(closedOn: world.declaration(of: memo.scopes[Int(scope)].variant), way: [ScopeOnWay(scope: scope, stepsLeft: steps[...], isTold: true)])
		}
		var scopesRead = 0
		var searches = [search(closingOn: scope)]
		while !labelsLeft.isEmpty, var current = searches.popLast() {
			guard callsRead <= mostCallsRead else {
				GenerationWork.record(scopesRead, by: .collectingCycleReentriesFromFacts)
				return nil
			}
			if let telling = current.telling {
				guard !current.way[telling.position].isTold else {
					current.telling = nil
					searches.append(current)
					continue
				}
				let toldScope = current.way[telling.position].scope
				let (builtType, own, labelsBound) = declarationsOfScope(toldScope, cycles: cycles, memo: memo)
				if !current.way[telling.position].hasToldNestedCycles {
					current.way[telling.position].hasToldNestedCycles = true
					var nested = search(closingOn: toldScope)
					nested.hiddenLabels = current.hiddenLabels.union(labelsBound)
					nested.nestedIn = current.nestedIn ?? (builtType, telling.reenteringType)
					searches.append(current)
					if labelsLeft.contains(where: { !nested.hiddenLabels.contains($0) }), let onWays = declarationsOnWays(from: memo.scopes[Int(toldScope)], toCallsClosingOn: nested.closedOn), onWays.contains(where: { canAddLabel($0, hiddenLabels: nested.hiddenLabels) }) {
						searches.append(nested)
					}
					continue
				}
				scopesRead += 1
				for var declaration in own.reversed() where !current.hiddenLabels.contains(declaration.property.label) && labelsLeft.remove(declaration.property.label) != nil {
					declaration.typeOfScopeNestedCyclePassesIt = current.nestedIn?.type
					declarations.append(declaration)
					reenteringTypes.append(current.nestedIn?.reenteringType ?? telling.reenteringType)
				}
				current.way[telling.position].isTold = true
				current.telling = (telling.position - 1, telling.reenteringType)
				searches.append(current)
			} else if var last = current.way.popLast() {
				let step = last.stepsLeft.popFirst()
				if step != nil {
					current.way.append(last)
				}
				switch step {
				case let .closing(member):
					if member == current.closedOn, !last.isTold {
						let declaration = world.declaration(of: memo.scopes[Int(last.scope)].variant)
						current.telling = (current.way.count - 1, world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable)
					}
				case let .scope(child):
					let scopeOfChild = memo.scopes[Int(child)]
					let isFollowed = if current.declarationsPassed.insert(world.declaration(of: scopeOfChild.variant)).inserted {
						!last.isTold || labelsLeft.contains { !current.hiddenLabels.contains($0) }
					} else if last.isTold, !labelsLeft.contains(where: { !current.hiddenLabels.contains($0) }) {
						false
					} else {
						declarationsOnWays(from: scopeOfChild, toCallsClosingOn: current.closedOn).map { onWays in
							!last.isTold || onWays.contains { canAddLabel($0, hiddenLabels: current.hiddenLabels) }
						} ?? false
					}
					if isFollowed {
						current.way.append(ScopeOnWay(scope: child, stepsLeft: wayDownSteps(from: child, group: group, cycles: cycles, memo: &memo)[...]))
					}
				case nil, .some(.none):
					break
				}
				searches.append(current)
			}
		}
		GenerationWork.record(scopesRead, by: .collectingCycleReentriesFromFacts)
		return (declarations, reenteringTypes)
	}

	/// What the ways down from `scope` to the calls beneath that close a cycle on it declare
	/// (`SeamBuilderParameters.declarationsToScopes(closingCycleOn:beneath:building:nestedCycles:)`): the first of each
	/// label, the ways in a depth-first walk in edge order, and on each the nearest to the closing call first, with the
	/// type that makes the call the declaration's first way reaches. Each scope is read once. Where `includesNestedCycles` is
	/// `true`, a scope between that a cycle nested inside closes on stands, just above its children, for each label that
	/// cycle declares again and the scope does not bind itself.
	private func joinedDeclarations(beneath scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, includesNestedCycles: Bool, memo: inout SeamCycleReentryMemo) -> (declarations: [SeamCycleReentryDeclarationOnPath], reenteringTypes: [TypeDescription]) {
		let world = drafts.world
		let closedOnDeclaration = world.declaration(of: memo.scopes[Int(scope)].variant)
		let group = cycles.cycleGroups[Int(closedOnDeclaration)]

		struct Joined {
			var declarations = [SeamCycleReentryDeclarationOnPath]()
			var reenteringTypes = [TypeDescription]()
			/// How many of `declarations` the first way holds, which come first.
			var countOnFirstPath = 0
			let reenteringTypeOfFirstPath: TypeDescription
		}
		// `nil` for a scope no way beneath which reaches a call closing on `scope`.
		var joinedBeneath = [SeamCycleReentryMemo.ScopeID: Joined?]()
		/// What the ways through `steps`, the steps down from a scope that builds `type` and declares `own`, nearest first,
		/// declare; `nil` when none reaches a call that closes on `scope`.
		func joined(_ steps: [SeamCycleReentryMemo.WayDownStep], of type: TypeDescription, declaring own: [SeamCycleReentryDeclarationOnPath]) -> Joined? {
			var joined: Joined?
			var labels = Set<String>()
			for step in steps {
				let beneathStep: Joined? = switch step {
				case let .closing(member):
					member == closedOnDeclaration ? Joined(reenteringTypeOfFirstPath: type) : nil
				case let .scope(child):
					joinedBeneath[child] ?? nil
				case .none:
					nil
				}
				guard let beneathStep else { continue }
				if var joinedSoFar = joined {
					for (declaration, reenteringType) in zip(beneathStep.declarations, beneathStep.reenteringTypes) where labels.insert(declaration.property.label).inserted {
						joinedSoFar.declarations.append(declaration)
						joinedSoFar.reenteringTypes.append(reenteringType)
					}
					joined = joinedSoFar
				} else {
					// The first way: what it declares beneath this scope, then this scope's own, then the later ways' beneath.
					var first = Joined(reenteringTypeOfFirstPath: beneathStep.reenteringTypeOfFirstPath)
					for index in 0..<beneathStep.countOnFirstPath where labels.insert(beneathStep.declarations[index].property.label).inserted {
						first.declarations.append(beneathStep.declarations[index])
						first.reenteringTypes.append(beneathStep.reenteringTypes[index])
					}
					for declaration in own where labels.insert(declaration.property.label).inserted {
						first.declarations.append(declaration)
						first.reenteringTypes.append(beneathStep.reenteringTypeOfFirstPath)
					}
					first.countOnFirstPath = first.declarations.count
					for index in beneathStep.countOnFirstPath..<beneathStep.declarations.count where labels.insert(beneathStep.declarations[index].property.label).inserted {
						first.declarations.append(beneathStep.declarations[index])
						first.reenteringTypes.append(beneathStep.reenteringTypes[index])
					}
					joined = first
				}
			}
			return joined
		}

		let rootSteps = wayDownSteps(from: scope, group: group, cycles: cycles, memo: &memo)
		var toVisit = [(scope: SeamCycleReentryMemo.ScopeID, isEntered: Bool)]()
		for case let .scope(child) in rootSteps.reversed() {
			toVisit.append((child, false))
		}
		var scopesRead = 0
		while let (visitedScope, isEntered) = toVisit.popLast() {
			guard joinedBeneath[visitedScope] == nil else { continue }
			let visitedSteps = wayDownSteps(from: visitedScope, group: group, cycles: cycles, memo: &memo)
			if isEntered {
				scopesRead += 1
				let (builtType, own, labelsBoundByScope) = declarationsOfScope(visitedScope, cycles: cycles, memo: memo)
				var ownNearestFirst = [SeamCycleReentryDeclarationOnPath]()
				for var nested in includesNestedCycles ? memo.declarationsOfNestedCycles[visitedScope, default: []] : [] where !labelsBoundByScope.contains(nested.property.label) {
					nested.typeOfScopeNestedCyclePassesIt = builtType
					ownNearestFirst.append(nested)
				}
				ownNearestFirst += own.reversed()
				joinedBeneath[visitedScope] = .some(joined(visitedSteps, of: builtType, declaring: ownNearestFirst))
			} else {
				toVisit.append((visitedScope, true))
				for case let .scope(child) in visitedSteps.reversed() {
					toVisit.append((child, false))
				}
			}
		}
		GenerationWork.record(scopesRead, by: .collectingCycleReentriesFromFacts)
		let closedOnType = world.graph.nodes[Int(closedOnDeclaration)].scope.instantiable.concreteInstantiable
		let result = joined(rootSteps, of: closedOnType, declaring: [])
		return (result?.declarations ?? [], result?.reenteringTypes ?? [])
	}
}
