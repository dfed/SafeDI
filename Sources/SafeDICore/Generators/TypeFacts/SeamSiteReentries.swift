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

import Foundation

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

	// TRIAL 193: tells one world's records apart, and whether its graph is written.
	let trialID = UInt64.random(in: 0...UInt64.max)
	var trialWroteGraph = false

	/// For each scope, what the calls beneath it that close on it take, with what the cycles nested inside declare.
	fileprivate var declarationsOfNestedCycles = [ScopeID: [SeamCycleReentryDeclarationOnPath]]()
	fileprivate var reenteringTypesOfNestedCycles = [ScopeID: [TypeDescription]]()
	/// The same without the cycles nested deeper: what the ways down themselves declare.
	fileprivate var declarationsOnPaths = [ScopeID: [SeamCycleReentryDeclarationOnPath]]()
	/// The loops that come back through what fills another library type's place, around which a `Sendable` level is handed on.
	private var loopsHandingSendableLevel = SeamLoopsThroughFills(.sendableLevel)
	/// The same for a level that isn't `Sendable`.
	private var loopsHandingPlainLevel = SeamLoopsThroughFills(.plainLevel)

	/// The steps for which the seam's types have a level of their own, known once the seam's builders are shaped; until then
	/// no site is told of a loop through a fill.
	var levelsOfSteps: SeamLevelsOfSteps?

	/// Whether some loop of the seam's tree, whose root is `root`, comes back through what fills another library type's place.
	mutating func holdLoopThroughFill(from root: DeclarationID, in world: TypeFactsGraph) -> Bool {
		loopsHandingSendableLevel.holdLoop(in: world, from: root)
	}

	/// What the loops through a fill that come back to `declaration` can hand it from an earlier round, whichever levels the seam
	/// has.
	mutating func loopsThroughFills(comingBackTo declaration: DeclarationID, from root: DeclarationID, in world: TypeFactsGraph) -> SeamLoopsThroughFills.ComingBack? {
		// The tree of `Sendable` levels holds the whole of the other one.
		loopsHandingSendableLevel.loops(comingBackTo: declaration, from: root, in: world)
	}

	/// The loops on the route `frames` that hand on levels of the places `holeTypes`, or of any where that is `nil`, from an
	/// earlier round.
	fileprivate mutating func loopsThroughFills(handing: SeamLoopsThroughFills.Handing, along frames: [DeclarationID?], leavingThrough properties: [Property?], toPlacesOf holeTypes: [SeamSignature.HoleType]?, in world: TypeFactsGraph) -> [SeamLoopsThroughFills.Loop] {
		guard let levelsOfSteps else { return [] }
		return switch handing {
		case .sendableLevel: loopsHandingSendableLevel.loops(along: frames, leavingThrough: properties, toPlacesOf: holeTypes, levels: levelsOfSteps, in: world)
		case .plainLevel: loopsHandingPlainLevel.loops(along: frames, leavingThrough: properties, toPlacesOf: holeTypes, levels: levelsOfSteps, in: world)
		}
	}

	/// The loops on the route `frames` that leave some of `places` `nil` where they
	/// come back to them, each with those places. A place built only if available is `nil` where some step of the loop that builds
	/// the type again can hand it no level, inside a `@Sendable` function, that leads down the route to the place. A library can’t know
	/// whether an app fills the place, so only an app that does is refused.
	///
	/// The route is read once for each place, from its end up.
	fileprivate mutating func loopsLeavingNil(along route: [SeamSiteWalkStep], frames: [DeclarationID?], places: [SeamLevelsOfSteps.DeclaredPlace], in world: TypeFactsGraph) -> [(loop: SeamLoopsThroughFills.LoopInSendableFunction, places: Set<SeamLevelsOfSteps.DeclaredPlace>)] {
		let optionalPlaces = places.filter(\.holeType.builtType.isOptional)
		guard let levelsOfSteps, !optionalPlaces.isEmpty else { return [] }
		let loops = loopsHandingSendableLevel.loopsInSendableFunctions(along: frames, in: world)
		guard !loops.isEmpty else { return [] }
		func type(ofFrame frame: Int) -> TypeDescription? {
			frames[frame].map { world.graph.nodes[Int($0)].scope.instantiable.concreteInstantiable }
		}
		var leavingNil = [(loop: SeamLoopsThroughFills.LoopInSendableFunction, places: Set<SeamLevelsOfSteps.DeclaredPlace>)]()
		// For each place, the levels of each frame’s type that lead down the route to it, from the owner’s up.
		let levelsByFrameAndPlace = optionalPlaces.map { place in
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
					} else {
						levels = levelsOfSource
					}
				}
				levelsByFrame[index] = levels
				index -= 1
			}
			return (place: place, levelsByFrame: levelsByFrame)
		}
		GenerationWork.record(optionalPlaces.count * route.count, by: .findingValuesMadeAnew)
		for loop in loops {
			guard let builtType = type(ofFrame: loop.frame) else { continue }
			// Where the frame’s own function is a `@Sendable` one, it reads its level itself, also for a call beneath that closes on it.
			let ownFunctionsProperty = route[loop.frame - 1].opensSendableFunction ? loop.property : nil
			let placesLeftNil = levelsByFrameAndPlace.filter { place, levelsByFrame in
				guard let levels = levelsByFrame[loop.frame] else { return false }
				return handedLevels(to: builtType, leadingTo: place.holeType, by: loop.reenteringSteps, butCallsOf: ownFunctionsProperty, in: levelsOfSteps).contains { $0.isDisjoint(with: levels) }
			}
			if !placesLeftNil.isEmpty {
				leavingNil.append((loop, Set(placesLeftNil.map(\.place))))
			}
		}
		return leavingNil
	}

	/// The levels of `type` that lead to places of `holeType` and that a `@Sendable` function can hand it, for each of `steps`, which
	/// build it again: each such set of levels once, as a type has few. A step that builds the type for `ownFunctionsProperty`
	/// itself calls a function that needs none.
	private mutating func handedLevels(to type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, by steps: Set<SeamLevelsOfSteps.Step>, butCallsOf ownFunctionsProperty: Property?, in levelsOfSteps: SeamLevelsOfSteps) -> Set<Set<SeamSignature.ScopeEnum.Key>> {
		let key = LeveledType(type: type, holeType: holeType, ownFunctionsProperty: ownFunctionsProperty)
		if let known = levelsHandedInSendableFunctions[key] {
			return known
		} else {
			GenerationWork.record(steps.count, by: .findingValuesMadeAnew)
			let handed = Set(steps.filter { $0.fill != nil || $0.property != ownFunctionsProperty }.map { levelsOfSteps.levelsHandedInSendableFunctions(to: type, leadingTo: holeType, by: $0) })
			levelsHandedInSendableFunctions[key] = handed
			return handed
		}
	}

	private struct LeveledType: Hashable {
		let type: TypeDescription
		let holeType: SeamSignature.HoleType
		let ownFunctionsProperty: Property?
	}

	private var levelsHandedInSendableFunctions = [LeveledType: Set<Set<SeamSignature.ScopeEnum.Key>>]()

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
					!labelsHeld.contains(label) || isHandedByEarlierRound(label, at: hole, among: \.labels) || isBoundTooLate(label, at: hole)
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
		/// A place, by the type that declares it and its label there, whichever way leads to that type.
		struct PlaceOfType: Hashable {
			init(_ hole: SeamSignature.Hole) {
				ownerType = hole.ownerType
				label = hole.property.label
			}

			let ownerType: TypeDescription
			let label: String
		}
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
	/// What a fill builds is such a scope only for the labels that a `@Sendable` function keeps from the place; any other
	/// each round's fill hands the place anew.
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
		var trialEntries = [String]()
		// TRIAL: the type that owns the place, as the trial's records name it.
		let trialOwnerName = world.graph.nodes[Int(world.declaration(of: hole.level.variant))].scope.instantiable.concreteInstantiable.asSource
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
			for between in declarationsBetween
				where between.property.label != siteLabel
				&& (!isFilled || answers.labelsBoundOutsideSendableFunction.contains(between.property.label))
				&& !reentries.contains(where: { $0.property.label == between.property.label })
				&& (answers.positionBoundAt[between.property.label] ?? -1) < frame
				&& !Trial193.drops.contains(trialOwnerName + "|" + between.property.label)
			{
				trialEntries.append("[\(Trial193.quoted(between.property.label)),\(Trial193.quoted(between.declaringType.asSource)),\(declaration),\(frame),\(isThroughFill ? 1 : 0),\(isFilled ? 1 : 0),\(between.parameterTakingType == nil ? 0 : 1)]")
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
			for loop in memo.loopsThroughFills(handing: siteSendableDepth > 0 ? .sendableLevel : .plainLevel, along: frameVariants.map { $0.map(world.declaration) }, leavingThrough: propertiesOfSteps(of: walk.route) + [siteProperty], toPlacesOf: [holeType], in: world) {
				append(loop.declarationsBetween, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true)
			}
			let place = SeamLevelsOfSteps.DeclaredPlace(holeType: holeType, ownerType: owner.concreteInstantiable, property: siteProperty)
			if let loop = memo.loopsLeavingNil(along: walk.route, frames: frameVariants.map { $0.map(world.declaration) }, places: [place], in: world).first?.loop {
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
		if Trial193.isOn, let cycles = variantCycleParameters {
			if !memo.trialWroteGraph {
				memo.trialWroteGraph = true
				var nodes = [String]()
				for index in world.graph.nodes.indices {
					let node = world.graph.nodes[index]
					let instantiable = node.scope.instantiable
					let bound = instantiable.dependencies.filter(Self.isBoundByItsScope).map { Trial193.quoted($0.property.label) }
					let edges = world.edges(from: DeclarationID(index)).map { "\($0)" }
					nodes.append("{\"i\":\(index),\"fill\":\(node.key.isFill ? 1 : 0),\"group\":\(cycles.cycleGroups[index]),\"cycle\":\(Trial193.quoted("\(world.cycle(of: Int32(index)))")),\"label\":\(node.property.map { Trial193.quoted($0.label) } ?? "null"),\"type\":\(Trial193.quoted(instantiable.concreteInstantiable.asSource)),\"bound\":[\(bound.joined(separator: ","))],\"edges\":[\(edges.joined(separator: ","))]}")
				}
				var places = [String]()
				for (place, parameters) in cycles.parametersByPlace {
					places.append("[\(place.declaration),[\(place.componentMembersAbove.map { "\($0)" }.joined(separator: ","))],[\(parameters.map { Trial193.quoted($0.parameter.property.label) }.joined(separator: ","))]]")
				}
				Trial193.write("{\"k\":\"G\",\"w\":\(memo.trialID),\"nodes\":[\(nodes.joined(separator: ","))],\"places\":[\(places.sorted().joined(separator: ","))]}")
			}
			let frames = frameVariants.map { $0.map { "\(world.declaration(of: $0))" } ?? "null" }
			let bound = answers.positionBoundAt.sorted { $0.key < $1.key }.map { "\(Trial193.quoted($0.key)):\($0.value)" }
			Trial193.write("{\"k\":\"S\",\"w\":\(memo.trialID),\"frames\":[\(frames.joined(separator: ","))],\"site\":\(siteLabel.map(Trial193.quoted) ?? "null"),\"sendable\":[\(sendableDepthByFrame.map { "\($0)" }.joined(separator: ","))],\"bound\":{\(bound.joined(separator: ","))},\"out\":[\(answers.labelsBoundOutsideSendableFunction.sorted().map(Trial193.quoted).joined(separator: ","))],\"old\":[\(trialEntries.joined(separator: ","))]}")
		}
		return reentries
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
	/// call beneath closes on has none and is left out.
	func scopesClosedOn(along route: [SeamSiteWalkStep], endingAt lastVariant: VariantID, handingOnPlacesOf holeTypesHandedOn: HoleTypesHandedOn, memo: inout SeamCycleReentryMemo) -> [ScopeClosedOnAlongRoute] {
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
			guard frame > 0, let closedOnProperty = world.graph.nodes[Int(declaration)].property else { continue }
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
			for loop in memo.loopsThroughFills(handing: handing, along: frames, leavingThrough: propertiesOfSteps(of: route) + [nil], toPlacesOf: holeTypes, in: world) {
				scopes.append(ScopeClosedOnAlongRoute(
					frame: loop.frame,
					builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
					declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
					declarationsBetween: loop.declarationsBetween,
					handedThroughFill: loop.place,
				))
			}
		}
		if case let .of(places) = holeTypesHandedOn {
			for (loop, placesLeftNil) in memo.loopsLeavingNil(along: route, frames: frames, places: places, in: world) {
				scopes.append(ScopeClosedOnAlongRoute(
					frame: loop.frame,
					builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
					declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
					declarationsBetween: [],
					leavingNil: PlacesLeftNil(places: placesLeftNil, closedOnProperty: loop.property, reenteringType: loop.reenteringType),
				))
			}
		}
		return scopes
	}

	/// The property that each step of `route` takes, or `nil` for a step that leads to what fills a place.
	private func propertiesOfSteps(of route: [SeamSiteWalkStep]) -> [Property?] {
		route.map { step in
			switch step.kind {
			case .property: drafts.world.graph.nodes[Int(Self.target(of: step.level, in: drafts.world))].property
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
	private func declarationsBetween(closedOn scope: SeamCycleReentryMemo.ScopeID, closedOnProperty: Property, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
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
		for nestedScope in scopesClosedOnInPostOrder(beneath: scope, cycles: cycles, memo: &memo) + [scope] where memo.declarationsOfNestedCycles[nestedScope] == nil {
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
	/// after every such scope beneath it.
	private func scopesClosedOnInPostOrder(beneath scope: SeamCycleReentryMemo.ScopeID, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryMemo.ScopeID] {
		let world = drafts.world
		let group = cycles.cycleGroups[Int(world.declaration(of: memo.scopes[Int(scope)].variant))]
		// The members the calls beneath each scope close on: one member of a cycle identity is built on a path.
		var closedOnBeneath = [SeamCycleReentryMemo.ScopeID: Set<DeclarationID>]()
		var closedOn = [SeamCycleReentryMemo.ScopeID]()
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
				toVisit.append((visitedScope, true))
				for case let .scope(child) in steps.reversed() {
					toVisit.append((child, false))
				}
			}
		}
		return closedOn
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
			let declaration = world.declaration(of: memo.scopes[Int(visitedScope)].variant)
			let visitedSteps = wayDownSteps(from: visitedScope, group: group, cycles: cycles, memo: &memo)
			if isEntered {
				scopesRead += 1
				let instantiable = world.graph.nodes[Int(declaration)].scope.instantiable
				let builtType = instantiable.concreteInstantiable
				var own = [SeamCycleReentryDeclarationOnPath]()
				var labelsBoundByScope = Set(world.graph.nodes[Int(declaration)].property.map { [$0.label] } ?? [])
				for dependency in instantiable.dependencies where Self.isBoundByItsScope(dependency) {
					own.append(SeamCycleReentryDeclarationOnPath(property: dependency.property, declaringType: builtType, declarationLocation: dependency.declarationLocation, parameterOfScope: nil))
					labelsBoundByScope.insert(dependency.property.label)
				}
				// The parameters of its function at this place, each declared, as far as a fill's reader is told, by the first
				// type in the function's body that receives it, then as the function's own.
				let parameters = cycles.parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: memo.scopes[Int(visitedScope)].membersAbove))
				for parameter in parameters {
					own.append(SeamCycleReentryDeclarationOnPath(property: parameter.parameter.property, declaringType: parameter.receiver.type, declarationLocation: parameter.receiver.declarationLocation, parameterOfScope: nil))
				}
				for parameter in parameters {
					own.append(SeamCycleReentryDeclarationOnPath(property: parameter.parameter.property, declaringType: builtType, declarationLocation: nil, parameterOfScope: visitedScope))
					labelsBoundByScope.insert(parameter.parameter.property.label)
				}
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

// TRIAL 193, never to land: writes what the walk sees and decides, one JSON line per record, to the file that the
// environment variable SAFEDI_TRIAL193 names.
enum Trial193 {
	static let path: String? = ProcessInfo.processInfo.environment["SAFEDI_TRIAL193"]
	static var isOn: Bool {
		path != nil
	}

	/// TRIAL: whether every place of a loop's function takes what any of its places takes (`SAFEDI_TRIAL193_FOLD`).
	static let foldsParameters: Bool = ProcessInfo.processInfo.environment["SAFEDI_TRIAL193_FOLD"] != nil

	/// TRIAL: `Type|label` lines of the file `SAFEDI_TRIAL193_DROP` names: older values the walk lists at a place of
	/// that type that the rule without sets does not, left out so that the app can be judged by running it.
	static let drops: Set<String> = {
		guard let path = ProcessInfo.processInfo.environment["SAFEDI_TRIAL193_DROP"], let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
		return Set(text.split(separator: "\n").map(String.init))
	}()

	static func quoted(_ text: String) -> String {
		var result = "\""
		for scalar in text.unicodeScalars {
			switch scalar {
			case "\"": result += "\\\""
			case "\\": result += "\\\\"
			case "\n": result += "\\n"
			case "\t": result += "\\t"
			default: result.unicodeScalars.append(scalar)
			}
		}
		return result + "\""
	}

	static func write(_ line: String) {
		guard let path, let handle = fopen(path, "a") else { return }
		let text = line + "\n"
		fwrite(text, 1, text.utf8.count, handle)
		fclose(handle)
	}
}
