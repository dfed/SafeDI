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

/// A place a cycle of a seam's tree may close on: a declaration beneath the members of its cycle group built above it
/// that a call beneath it may close on (`TypeFactsVariantCycleParameters.closableMembers(of:in:in:)`), outermost first. They are
/// every one that a call beneath closes on, so they decide which calls beneath close a cycle on the declaration itself.
struct SeamCycleReentryScope: Hashable {
	let declaration: DeclarationID
	let membersAbove: [DeclarationID]
}

/// What the reads of one seam's sites share: each place's declarations between its function and the calls beneath that
/// close a cycle on it. Held by the reader of the sites for one pass over them, empty to start.
struct SeamCycleReentryMemo {
	init() {}

	fileprivate var declarationsByScope = [SeamCycleReentryScope: [SeamCycleReentryDeclarationOnPath]]()
	fileprivate var callsByGroup = [Int32: SeamCycleGroupCalls]()
	/// For each scope, what a place in a call beneath it is told (`SeamAssembledPlaces.declarationsBetween(closedOn:closedOnProperty:cycles:memo:)`).
	/// Every call on a route through the scope holds this one list, not a copy of its own.
	fileprivate var declarationsBetween = [SeamCycleReentryScope: [SeamCycleReentryBetween]]()
	/// The same for each way that the routes take through the types of one loop (`WayThroughGroup`), with the number of the way.
	fileprivate var declarationsBetweenByWay = [WayThroughGroup: (number: Int, declarationsBetween: [SeamCycleReentryBetween])]()

	/// A way through the members of one cycle group: the way to the member before, `nil` for the group's first member on the
	/// route, and the member it ends at. Routes that begin alike share their ways, so what lies above a type is read once for all
	/// of them.
	fileprivate struct WayThroughGroup: Hashable {
		let numberOfWayAbove: Int?
		let declaration: DeclarationID
	}

	/// The same for each loop through a fill, with the loop, whose identity is its own only while it is held.
	private var declarationsOnLoops = TableByKey<SeamLoopsThroughFills.Loop.IdentityOfDeclarations, (loop: SeamLoopsThroughFills.Loop, declarations: DeclarationsOnLoop)>()

	/// What a loop through a fill binds on its way round, with the number of each label.
	fileprivate struct DeclarationsOnLoop {
		let list: [SeamCycleReentryBetween]
		let labels: [Int]
	}

	/// What the places are told of the declarations in each of these lists, by where the list’s elements stand, and with the list,
	/// so that no other can stand there. Many ways tell a place of the same declaration, and ways are compared by what they share.
	private var reentriesByList = [UnsafeRawPointer: (list: [SeamCycleReentryBetween], reentries: TableByKey<ReentryOfList, SeamSignature.Hole.CycleReentryDeclaration>)]()

	/// What tells one place of a declaration otherwise than another.
	fileprivate struct ReentryOfList: Hashable {
		let index: Int
		/// The declaration of the type that declares the property on which the cycle closes, or the type itself where the cycle closes
		/// on what fills a place.
		let closedOnDeclaringDeclaration: DeclarationID
		let ownerOfFilledPlace: TypeDescription?
		let placeIsInFurtherSendableFunction: Bool
	}

	/// What a place is told of the declaration at `reentry.index` of `list`, `makeReentry()` the first time.
	fileprivate mutating func reentry(_ reentry: ReentryOfList, of list: [SeamCycleReentryBetween], orMake makeReentry: () -> SeamSignature.Hole.CycleReentryDeclaration) -> SeamSignature.Hole.CycleReentryDeclaration {
		guard let address = list.addressOfElements else { return makeReentry() }
		if let known = reentriesByList[address]?.reentries[reentry] {
			return known
		} else {
			let made = makeReentry()
			reentriesByList[address, default: (list, TableByKey())].reentries.setValue(made, for: reentry)
			return made
		}
	}

	/// What `loop` binds on its way round (`SeamLoopsThroughFills.Loop.declarationsBetween()`), one list for all routes that share it.
	fileprivate mutating func declarationsBetween(on loop: SeamLoopsThroughFills.Loop) -> DeclarationsOnLoop {
		guard let identity = loop.identityOfDeclarations else { return DeclarationsOnLoop(list: [], labels: []) }
		if let known = declarationsOnLoops[identity] {
			return known.declarations
		} else {
			let list = loop.declarationsBetween()
			let declarations = DeclarationsOnLoop(list: list, labels: list.map { labelNumbers.number(of: $0.property.label) })
			declarationsOnLoops.setValue((loop, declarations), for: identity)
			return declarations
		}
	}

	/// For how many places of a declaration, each beneath other members, the calls beneath that close a cycle on it take nothing.
	fileprivate var scopesTakingNothing = [DeclarationID: Int]()
	/// For a declaration with many such places, the members of its group that every way from it round to itself passes.
	fileprivate var membersOnEachWayRound = [DeclarationID: Set<CycleID>]()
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
			labelsAsked = [:]
			findsLevelsMadeAnew = [:]
			levelsFoundAnew = [:]
			labelsOfLevelsNoRoundOpened = [:]
		}
	}

	/// The types that lose a label by a level made anew, by the places that `levelsOfSteps` lead to and the number of the loops
	/// that the types are on, or `nil` for the answer that holds the types beneath the loops too.
	private var typesLosingLabels = [SeamSignature.HoleType: [Int32?: [String: Set<TypeDescription>]]]()
	/// The answers of `labelsLostByLevelsMadeAnew(among:before:leadingTo:)`.
	private var labelsAsked = [LoopsAndPlace: LabelsAsked]()
	/// The answers of `canMakeLevelsAnew(before:leadingTo:levels:)`.
	private var findsLevelsMadeAnew = [SeamSignature.HoleType: [TypeDescription: Bool]]()
	/// What those answers found out, for the types not asked for yet.
	private var levelsFoundAnew = [SeamSignature.HoleType: SeamLoopsThroughFills.LevelsFound]()

	/// The answers of `labelsOfLevelsNoRoundOpened(leadingTo:of:amongOwners:root:in:)`, by the kind of place.
	private var labelsOfLevelsNoRoundOpened = [SeamSignature.HoleType: LabelsOfOwners]()
	/// The sets of labels that those answers name, each once.
	private var numberByLabelSet = [Set<String>: Int]()

	/// Whether some loop of the seam's tree, whose root is `root`, comes back through what fills another library type's place.
	mutating func holdLoopThroughFill(from root: DeclarationID, in world: TypeFactsGraph) -> Bool {
		loopsHandingSendableLevel.holdLoop(in: world, from: root)
	}

	/// Whether the levels of `levelsOfSteps` leave some place of the seam a loop through a fill to be told of
	/// (`SeamLoopsThroughFills.canHandOnEarlierLevel(levels:)`).
	mutating func canTellOfLoops() -> Bool {
		levelsOfSteps.map { loopsHandingSendableLevel.canHandOnEarlierLevel(levels: $0) } == true
	}

	/// Those of `labels` whose value some later round of `type` doesn't know, since it gets a plain level for places of `holeType`
	/// that was made anew (`SeamLoopsThroughFills.typesLosing(_:onLoopsOf:leadingTo:levels:)`).
	///
	/// Each label is asked for once for all types on the same loops, or beneath them, and the places that the same steps lead to. A
	/// type then reads the labels that any of them loses, so a site only looks its labels up.
	/// - Returns: The labels asked for so far that `type` loses.
	mutating func labelsLostByLevelsMadeAnew(among labels: some Sequence<String>, before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Set<String> {
		guard let levelsOfSteps, levelsOfSteps.hasPlainLevel(type, leadingTo: holeType) else { return [] }
		let key = loopsAndPlace(of: type, leadingTo: holeType)
		var labelsLost = labelsLost(by: type, among: key)
		// Taken out and put back, so that a new label is added to the tables themselves and not to copies.
		var known = labelsAsked.removeValue(forKey: key) ?? LabelsAsked()
		known.lostByType[type] = nil
		for label in labels where known.numbers.insert(labelNumbers.number(of: label)) {
			var knownTypes = typesLosingLabels
			typesLosingLabels = [:]
			let types = typesLosing(label, among: key, levels: levelsOfSteps, knownFrom: &knownTypes)
			if !types.isEmpty {
				known.lost.append((label, types))
				labelsLost.read(label, numbered: labelNumbers.number(of: label), lostBy: types, before: type)
			}
			typesLosingLabels = knownTypes
		}
		known.lostByType[type] = labelsLost
		labelsAsked[key] = known
		return labelsLost.labels
	}

	/// Those of the labels asked for by the types of `key` that `type`, one of them, loses.
	private mutating func labelsLost(by type: TypeDescription, among key: LoopsAndPlace) -> LabelsLost {
		guard let known = labelsAsked[key] else { return LabelsLost() }
		var labelsLost = known.lostByType[type] ?? LabelsLost()
		guard labelsLost.readCount < known.lost.count else { return labelsLost }
		for (label, types) in GenerationWork.taking(known.lost[labelsLost.readCount...], by: .findingValuesMadeAnew) {
			labelsLost.read(label, numbered: labelNumbers.number(of: label), lostBy: types, before: type)
		}
		labelsAsked[key]?.lostByType[type] = labelsLost
		return labelsLost
	}

	/// The first of the places that the same steps lead to as to those of `holeType`, for all of which a type loses the same labels.
	func firstPlace(withSameWaysAs holeType: SeamSignature.HoleType) -> SeamSignature.HoleType {
		levelsOfSteps?.firstPlace(withSameWaysAs: holeType) ?? holeType
	}

	/// The types that a label is asked for together, and the first of the places that the same steps lead to.
	private struct LoopsAndPlace: Hashable {
		/// The group of loops that the types are on, or `nil` for the types on no loop.
		let group: Int32?
		let holeType: SeamSignature.HoleType
	}

	private mutating func loopsAndPlace(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> LoopsAndPlace {
		LoopsAndPlace(group: loopsHandingSendableLevel.groupOfLoops(of: type), holeType: firstPlace(withSameWaysAs: holeType))
	}

	/// The labels that the types of one `LoopsAndPlace` were asked for.
	private struct LabelsAsked {
		var numbers = NumberedLabels()
		/// The labels that some later round of any type loses, with the types, in the order they were asked for.
		var lost = [(label: String, types: Set<TypeDescription>)]()
		var lostByType = [TypeDescription: LabelsLost]()
	}

	/// The labels asked for that some later round of one type loses.
	private struct LabelsLost {
		var labels = Set<String>()
		var numbers = NumberedLabels()
		/// How many of `LabelsAsked.lost` the type has read.
		var readCount = 0

		/// Reads the next of `LabelsAsked.lost` for `type`.
		mutating func read(_ label: String, numbered number: Int, lostBy types: Set<TypeDescription>, before type: TypeDescription) {
			readCount += 1
			if types.contains(type) {
				labels.insert(label)
				numbers.insert(number)
			}
		}
	}

	/// The types of `key` some later round of which gets a level without the value of `label`. The types of one group of loops are asked
	/// together (`SeamLoopsThroughFills.typesLosing(_:onLoopsOf:leadingTo:levels:)`). Only a type on no loop, which can stand beneath
	/// any of them, needs the answers of all.
	private mutating func typesLosing(_ label: String, among key: LoopsAndPlace, levels: SeamLevelsOfSteps, knownFrom typesLosingLabels: inout [SeamSignature.HoleType: [Int32?: [String: Set<TypeDescription>]]]) -> Set<TypeDescription> {
		if let group = key.group {
			return typesLosing(label, onLoopsOf: group, leadingTo: key.holeType, levels: levels, knownFrom: &typesLosingLabels)
		} else if let known = typesLosingLabels[key.holeType]?[nil]?[label] {
			return known
		} else {
			var types = Set<TypeDescription>()
			for group in loopsHandingSendableLevel.groupsOfLoops() {
				types.formUnion(typesLosing(label, onLoopsOf: group, leadingTo: key.holeType, levels: levels, knownFrom: &typesLosingLabels))
			}
			loopsHandingSendableLevel.addTypesBeneathLoops(to: &types, losing: label, leadingTo: key.holeType, levels: levels)
			typesLosingLabels[key.holeType, default: [:]][nil, default: [:]][label] = types
			return types
		}
	}

	/// The types on the loops of `group` some later round of which gets a level without the value of `label`.
	private mutating func typesLosing(_ label: String, onLoopsOf group: Int32, leadingTo place: SeamSignature.HoleType, levels: SeamLevelsOfSteps, knownFrom typesLosingLabels: inout [SeamSignature.HoleType: [Int32?: [String: Set<TypeDescription>]]]) -> Set<TypeDescription> {
		if let known = typesLosingLabels[place]?[group]?[label] {
			return known
		} else {
			let types = loopsHandingSendableLevel.typesLosing(label, onLoopsOf: group, leadingTo: place, levels: levels)
			typesLosingLabels[place, default: [:]][group, default: [:]][label] = types
			return types
		}
	}

	/// Whether every round of `type` finds the levels made anew that lead to it (`SeamLoopsThroughFills.canMakeLevelsAnew(before:leadingTo:levels:known:)`).
	private mutating func canMakeLevelsAnew(before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, levels: SeamLevelsOfSteps) -> Bool {
		if let known = findsLevelsMadeAnew[holeType]?[type] {
			return known
		} else {
			let canMake = loopsHandingSendableLevel.canMakeLevelsAnew(before: type, leadingTo: holeType, levels: levels, known: &levelsFoundAnew[holeType, default: SeamLoopsThroughFills.LevelsFound()])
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

	/// The loops on the route `frames` that hand on levels of the places `holeTypes` from an earlier round.
	fileprivate mutating func loopsThroughFills(handing: SeamLoopsThroughFills.Handing, along frames: [DeclarationID?], leavingThrough declarationsBeneath: [DeclarationID?], toPlacesOf holeTypes: [SeamSignature.HoleType], in world: TypeFactsGraph) -> [SeamLoopsThroughFills.Loop] {
		guard let levelsOfSteps else { return [] }
		return switch handing {
		case .sendableLevel: loopsHandingSendableLevel.loops(along: frames, leavingThrough: declarationsBeneath, toPlacesOf: holeTypes, levels: levelsOfSteps, numbers: &labelNumbers, in: world)
		case .plainLevel: loopsHandingPlainLevel.loops(along: frames, leavingThrough: declarationsBeneath, toPlacesOf: holeTypes, levels: levelsOfSteps, numbers: &labelNumbers, in: world)
		}
	}

	/// The labels that some way to `hole`, the place that `fill` fills, tells of and another doesn’t, found once for each fill.
	fileprivate mutating func labelsSomeWayLacks(ofFill fill: Int32, filling hole: SeamSignature.Hole?) -> Set<String> {
		if let known = labelsSomeWayLacksByFill[fill] {
			return known
		} else {
			let labels = hole?.labelsTold.onSomeWaysOnly ?? []
			labelsSomeWayLacksByFill[fill] = labels
			return labels
		}
	}

	private var labelsSomeWayLacksByFill = [Int32: Set<String>]()

	/// What the ways to `hole` tell of, found once for each hole: many calls on a route, and many routes, fill one.
	mutating func labelsTold(onWaysTo hole: SeamSignature.Hole) -> SeamSignature.Hole.LabelsTold {
		if let known = labelsToldByHole[hole.identity] {
			return known.labels
		} else {
			let labels = hole.labelsTold
			labelsToldByHole[hole.identity] = (hole, labels)
			return labels
		}
	}

	/// Each with its hole, which holds the identity.
	private var labelsToldByHole = [ObjectIdentifier: (hole: SeamSignature.Hole, labels: SeamSignature.Hole.LabelsTold)]()

	/// What cycles hand the owner of the place that `fill` fills anew on some way to it, found once for each scope that fills places.
	/// One type fills each place of a case, so what one of them tells of holds for all.
	fileprivate mutating func declarationsReboundByCycles(ofFill fill: Int32, at step: SeamPlacesLevelID, in world: TypeFactsGraph) -> [SeamSignature.Hole.CycleReentryDeclaration] {
		if let known = declarationsReboundByFill[fill] {
			return known
		} else {
			let scope = world.declaration(of: step.variant)
			let declarationsByCase = declarationsReboundByCaseOfScope[scope] ?? {
				var declarationsByCase = [String: [SeamSignature.Hole.CycleReentryDeclaration]]()
				var labelsByCase = [String: Set<String>]()
				for hole in GenerationWork.taking(world.graph.nodes[Int(scope)].scope.holesFilled, by: .findingValuesLeftOutOfLevels) {
					let declarations = GenerationWork.taking(hole.cycleReentryDeclarations + hole.factsOfOtherWays.flatMap(\.cycleReentryDeclarations), by: .findingValuesLeftOutOfLevels)
					for var declaration in declarations where declaration.property != hole.property && labelsByCase[hole.fillCaseKey, default: []].insert(declaration.property.label).inserted {
						declaration.isToldByCalledType = true
						declarationsByCase[hole.fillCaseKey, default: []].append(declaration)
					}
				}
				return declarationsByCase
			}()
			declarationsReboundByCaseOfScope[scope] = declarationsByCase
			let declarations = declarationsByCase.isEmpty ? [] : SeamSiteWalk.filledHole(ofEdge: step, in: world).flatMap { declarationsByCase[$0.fillCaseKey] } ?? []
			declarationsReboundByFill[fill] = declarations
			return declarations
		}
	}

	private var declarationsReboundByFill = [Int32: [SeamSignature.Hole.CycleReentryDeclaration]]()
	private var declarationsReboundByCaseOfScope = [DeclarationID: [String: [SeamSignature.Hole.CycleReentryDeclaration]]]()

	/// For each frame of a route with `frameCount` frames, the labels that the frames from it on bind on every way for the site, and
	/// the site’s own. What a frame’s declarations bind is numbered once for each list of them, as many ways lead past one type.
	fileprivate mutating func labelsBoundBeneath(framesUpTo frameCount: Int, onRoute levels: [Int], in places: SeamSignature.Places, siteLabel: String?, butLabelsAtFrames labelsSomeWayLacksByFrame: [Int: Set<String>]) -> [NumberedLabels] {
		var steps = levels.count
		defer { GenerationWork.record(steps, by: .findingValuesMadeAnew) }
		var labelsBeneath = NumberedLabels()
		if let siteLabel {
			labelsBeneath.insert(labelNumbers.number(of: siteLabel))
		}
		var labels = [NumberedLabels](repeating: labelsBeneath, count: frameCount)
		for (position, level) in levels.enumerated().reversed() {
			let list = places.levels[level].declarationList
			var numbers = numberedLabelsByDeclarationList[list] ?? NumberedLabels()
			if numberedLabelsByDeclarationList[list] == nil {
				let declarations = places.declarationsBeforeAnyNextProperty(ofLevel: level)
				steps += declarations.count
				// A later round’s function can be handed a cycle parameter from above the frame, so none counts as bound here.
				for declaration in declarations where !declaration.isCycleParameter {
					numbers.insert(labelNumbers.number(of: declaration.field.property.label))
				}
				numberedLabelsByDeclarationList[list] = numbers
			}
			if let labelsSomeWayLacks = labelsSomeWayLacksByFrame[position] {
				steps += labelsSomeWayLacks.count
				var numbersLacking = NumberedLabels()
				for label in labelsSomeWayLacks {
					numbersLacking.insert(labelNumbers.number(of: label))
				}
				numbers = numbers.subtracting(numbersLacking)
			}
			labelsBeneath.formUnion(numbers)
			labels[min(position, frameCount - 1)] = labelsBeneath
		}
		return labels
	}

	/// The labels of each list of declarations, but its cycle parameters’, once a route has led past it.
	private var numberedLabelsByDeclarationList = [Int: NumberedLabels]()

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

	/// The labels that something on the loops of `loop` binds. Each label’s number is found once for the loops.
	private mutating func numberedLabels(onLoopsOf loop: SeamLoopsThroughFills.LoopInSendableFunction, in world: TypeFactsGraph) -> NumberedLabels {
		if let known = numberedLabelsByLoop[loop.component] {
			return known
		} else {
			var numbers = NumberedLabels()
			for label in GenerationWork.taking(loopsHandingSendableLevel.labelsBound(onLoopsOf: loop, in: world), by: .findingValuesMadeAnew) {
				numbers.insert(labelNumbers.number(of: label))
			}
			numberedLabelsByLoop[loop.component] = numbers
			return numbers
		}
	}

	/// The labels asked for that every later round of `type` is known to have.
	private mutating func labelsKept(by type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> NumberedLabels {
		let key = loopsAndPlace(of: type, leadingTo: holeType)
		return (labelsAsked[key]?.numbers ?? NumberedLabels()).subtracting(labelsLost(by: type, among: key).numbers)
	}

	/// How many labels something on the loops of `loop` binds that `type` isn’t known to have in every later round.
	fileprivate mutating func countOfLabels(onLoopsOf loop: SeamLoopsThroughFills.LoopInSendableFunction, before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, in world: TypeFactsGraph) -> Int {
		let kept = labelsKept(by: type, leadingTo: holeType)
		return numberedLabels(onLoopsOf: loop, in: world).count(notIn: kept)
	}

	/// The labels that something on the loops of `loop` binds, but those of `settled`, the one that `loop` comes back for and those that
	/// every later round of `type` is known to have. This reads a word for each 64 labels and those left.
	fileprivate mutating func labels(onLoopsOf loop: SeamLoopsThroughFills.LoopInSendableFunction, before type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, butSettled settled: NumberedLabels, in world: TypeFactsGraph) -> [String] {
		let numbers = numberedLabels(onLoopsOf: loop, in: world)
		var settled = settled
		settled.insert(labelNumbers.number(of: loop.property.label))
		settled.formUnion(labelsKept(by: type, leadingTo: holeType))
		return numbers.numbers(notIn: settled).map { labelNumbers.labels[$0] }
	}

	private var numberedLabelsByLoop = [Int32: NumberedLabels]()

	/// `loop` with those of `labels` that it binds between two rounds: also where each step of it has a level of its own, which
	/// `loopsThroughFills(handing:along:leavingThrough:toPlacesOf:in:)` says nothing of.
	fileprivate mutating func loopMakingLevelsAnew(_ loop: SeamLoopsThroughFills.LoopInSendableFunction, ofLabels labels: Set<String>, leadingTo holeType: SeamSignature.HoleType, in world: TypeFactsGraph) -> SeamLoopsThroughFills.Loop {
		loopsHandingSendableLevel.loop(of: loop, ofLabels: labels, leadingTo: holeType, in: world)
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

	/// The labels that some loop leading to a place of `holeType`, which `owner` declares, binds while a step of it hands on a level that
	/// no round opened (`SeamLoopsThroughFills.LabelsOfEarlierRounds.partsByLabelOfLevelsNoRoundOpened`), so that the place is `nil`
	/// there: none until the seam's levels are known. The loops are read once for each kind of place, for all of `owners`, the types
	/// that declare one, and owners told of the same labels share one set.
	mutating func labelsOfLevelsNoRoundOpened(leadingTo holeType: SeamSignature.HoleType, of owner: TypeDescription, amongOwners owners: Set<TypeDescription>, root: DeclarationID, in world: TypeFactsGraph) -> LabelSet? {
		guard let levelsOfSteps else { return nil }
		// Taken out and put back, so that a new set is added to the table itself and not to a copy.
		var labelsOfOwners: LabelsOfOwners
		if let known = labelsOfLevelsNoRoundOpened.removeValue(forKey: holeType) {
			labelsOfOwners = known
		} else {
			let labels = loopsHandingSendableLevel.labelsBoundPastLevelOfEarlierRound(leadingTo: .init(holeType: holeType, handing: .plainLevel), of: owners, root: root, levels: levelsOfSteps, in: world)
			labelsOfOwners = LabelsOfOwners(labelsByType: loopsHandingSendableLevel.labelsOfLevelsNoRoundOpened(in: labels))
		}
		defer { labelsOfLevelsNoRoundOpened[holeType] = labelsOfOwners }
		guard let words = labelsOfOwners.labelsByType.words(for: owner) else { return nil }
		if let known = labelsOfOwners.labelSetByWords[words] {
			return known
		} else {
			let labels = labelsOfOwners.labelsByType.labels(of: words)
			let number = numberByLabelSet[labels] ?? numberByLabelSet.count
			numberByLabelSet[labels] = number
			let labelSet = LabelSet(number: number, labels: labels)
			labelsOfOwners.labelSetByWords[words] = labelSet
			return labelSet
		}
	}

	/// A set of labels with its number, by which work done for it is kept without hashing each label.
	struct LabelSet {
		let number: Int
		let labels: Set<String>
	}

	private struct LabelsOfOwners {
		let labelsByType: SeamLoopsThroughFills.LabelsByType
		var labelSetByWords = [[UInt64]: LabelSet]()
	}

	/// Takes from `holes`, the places of the library type `seamType`, the declarations a cycle binds again whose label a level
	/// on the way to the place hands, where every round opens its own level and so hands its own value. Where some round hands
	/// on a level of an earlier one past such a declaration, it stays, and with it the error of a fill that reads the label.
	///
	/// Every loop of the tree is asked, wherever the place stands: a hole keeps the types of its first way alone, and another
	/// way can come to the place through others.
	///
	/// The label alone says which value is meant, though two types of a loop can bind it for two types: a place holds one value
	/// for a label, and the nearest declaration hides all others, as names do in Swift. Only whether that one value can be an
	/// earlier round’s is decided here. Whether its type fits the reader is asked afterwards, of the place’s field.
	mutating func leaveOutLabelsHandedInEachRound(ofPlaces holes: inout [SeamSignature.Hole], of seamType: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum], root: DeclarationID, in world: TypeFactsGraph) {
		var levels = levelsOfSteps
		let ownersByHoleType = Dictionary(grouping: holes.filter { $0.innerSeamType == nil }, by: \.holeType).mapValues { Set($0.map(\.ownerType)) }
		var labelsOfEarlierRoundsByPlace = [SeamLevelsOfSteps.Place: SeamLoopsThroughFills.LabelsOfEarlierRounds]()
		func labelsOfEarlierRounds(leadingTo place: SeamLevelsOfSteps.Place) -> SeamLoopsThroughFills.LabelsOfEarlierRounds {
			if let known = labelsOfEarlierRoundsByPlace[place] {
				return known
			} else {
				let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType, in: world)
				levels = levelsOfSteps
				let labels = loopsHandingSendableLevel.labelsBoundPastLevelOfEarlierRound(leadingTo: place, of: ownersByHoleType[place.holeType, default: []], root: root, levels: levelsOfSteps, in: world)
				labelsOfEarlierRoundsByPlace[place] = labels
				return labels
			}
		}
		/// A place behind a `Sendable` level can be read from a plain one too, which a later step of the loop hands on.
		func isOfLevelNoRoundOpened(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			labelsOfEarlierRounds(leadingTo: .init(holeType: hole.holeType, handing: .plainLevel)).isOfLevelNoRoundOpened(label)
				|| hole.isSendable && labelsOfEarlierRounds(leadingTo: .init(holeType: hole.holeType, handing: .sendableLevel)).isOfLevelNoRoundOpened(label)
		}
		var labelsOfEarlierValuesByPlace = [SeamLevelsOfSteps.Place: SeamLoopsThroughFills.LabelsByType]()
		/// Whether a level of an earlier round leads to the place with its own value of the label, past no type that binds it anew.
		func isValueOfEarlierRound(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			(hole.isSendable ? [.plainLevel, .sendableLevel] : [SeamLoopsThroughFills.Handing.plainLevel]).contains { handing in
				let place = SeamLevelsOfSteps.Place(holeType: hole.holeType, handing: handing)
				let labels = labelsOfEarlierRounds(leadingTo: place)
				guard labels.labels.contains(label) else { return false }
				if labels.typesHandedEarlierLevel.contains(hole.ownerType), labels.labelsHandedAnewByType[hole.ownerType]?.contains(label) != true {
					return true
				} else {
					let labelsOfEarlierValues = labelsOfEarlierValuesByPlace[place] ?? loopsHandingSendableLevel.labelsOfEarlierValues(in: labels)
					labelsOfEarlierValuesByPlace[place] = labelsOfEarlierValues
					return labelsOfEarlierValues.contains(label, for: hole.ownerType)
				}
			}
		}
		var labelsLackingByPlace = [SeamLevelsOfSteps.Place: SeamLoopsThroughFills.LabelsByType]()
		/// Whether a type of a loop binds the label only after what leads to the place, which then hands on an earlier one.
		func isBoundTooLate(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			(hole.isSendable ? [.plainLevel, .sendableLevel] : [SeamLoopsThroughFills.Handing.plainLevel]).contains { handing in
				let place = SeamLevelsOfSteps.Place(holeType: hole.holeType, handing: handing)
				let labels = labelsOfEarlierRounds(leadingTo: place)
				guard labels.isBoundLater(label) else { return false }
				let labelsLacking = labelsLackingByPlace[place] ?? loopsHandingSendableLevel.labelsLacking(in: labels)
				labelsLackingByPlace[place] = labelsLacking
				return labelsLacking.contains(label, for: hole.ownerType)
			}
		}
		var typesLosingLabels = [SeamSignature.HoleType: [Int32?: [String: Set<TypeDescription>]]]()
		/// Whether some round of the place's owner gets a plain level made anew, which knows nothing of what the loop binds before it.
		func isLostByLevelMadeAnew(_ label: String, at hole: SeamSignature.Hole) -> Bool {
			let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType, in: world)
			levels = levelsOfSteps
			return levelsOfSteps.hasPlainLevel(hole.ownerType, leadingTo: hole.holeType)
				&& typesLosing(
					label,
					among: LoopsAndPlace(group: loopsHandingSendableLevel.groupOfLoops(of: hole.ownerType), holeType: levelsOfSteps.firstPlace(withSameWaysAs: hole.holeType)),
					levels: levelsOfSteps,
					knownFrom: &typesLosingLabels,
				).contains(hole.ownerType)
		}
		/// Whether each level of the place’s owner takes the value from the function that makes it, which has its own round’s,
		/// though the place itself takes none on this way.
		func isHandedToOwner(_ declaration: SeamSignature.Hole.CycleReentryDeclaration, at hole: SeamSignature.Hole) -> Bool {
			let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType, in: world)
			levels = levelsOfSteps
			return levelsOfSteps.isHandedToEveryLevel(declaration.property.label, boundBy: declaration.declaringType, of: hole.ownerType, withPlaceOf: hole.holeType)
		}
		func declarationsLeft(of declarations: [SeamSignature.Hole.CycleReentryDeclaration], fields: [SeamSignature.Hole.Field], at hole: SeamSignature.Hole) -> [SeamSignature.Hole.CycleReentryDeclaration] {
			guard !declarations.isEmpty else { return declarations }
			let labelsHeld = Set(fields.map(\.property.label))
			// What the place's own case hands is read in the round that builds the place, whichever round its level is of. A place
			// built only if available can be left `nil` in a level that no round opened.
			let labelsOfCase = Set((hole.enumPlace?.values ?? []).map(\.property.label))
			return declarations.filter { declaration in
				let label = declaration.property.label
				return if declaration.property == hole.property || declaration.isToldByCalledType {
					// What another library type’s module tells of its own loops is settled there.
					true
				} else if labelsOfCase.contains(label) {
					hole.holeType.builtType.isOptional && isOfLevelNoRoundOpened(label, at: hole)
				} else {
					!(labelsHeld.contains(label) || isHandedToOwner(declaration, at: hole)) || isBoundTooLate(label, at: hole) || isValueOfEarlierRound(label, at: hole) || isLostByLevelMadeAnew(label, at: hole)
				}
			}.map { declaration in
				var declaration = declaration
				declaration.isToldByCalledType = false
				return declaration
			}
		}
		for position in holes.indices where holes[position].innerSeamType == nil {
			let hole = holes[position]
			let declarations = declarationsLeft(of: hole.cycleReentryDeclarations, fields: hole.fields, at: hole)
			if declarations.count < hole.cycleReentryDeclarations.count || hole.cycleReentryDeclarations.contains(where: \.isToldByCalledType) {
				holes[position].cycleReentryDeclarations = declarations
			}
			// The place gets the list back once, since each write to a hole copies its fields.
			var factsOfOtherWays = hole.factsOfOtherWays
			var leavesOutAny = false
			for (index, facts) in hole.factsOfOtherWays.enumerated() {
				let declarations = declarationsLeft(of: facts.cycleReentryDeclarations, fields: facts.fields, at: hole)
				if declarations.count < facts.cycleReentryDeclarations.count || facts.cycleReentryDeclarations.contains(where: \.isToldByCalledType) {
					factsOfOtherWays[index].cycleReentryDeclarations = declarations
					leavesOutAny = true
				}
			}
			if leavesOutAny {
				holes[position].factsOfOtherWays = factsOfOtherWays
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
		var labelsOfRoundsByPlace = TableByKey<PlaceOfType, Set<String>>()
		for hole in holes where hole.innerSeamType == nil {
			let declarations = hole.cycleReentryDeclarations + hole.factsOfOtherWays.flatMap(\.cycleReentryDeclarations)
			guard !declarations.isEmpty else { continue }
			labelsOfRoundsByPlace[PlaceOfType(hole), default: []].formUnion(GenerationWork.taking(declarations, by: .findingValuesOfLaterRounds).lazy.map(\.property.label))
		}
		guard !labelsOfRoundsByPlace.keys.isEmpty else { return }
		for position in holes.indices where holes[position].innerSeamType == nil {
			guard let labelsOfRounds = labelsOfRoundsByPlace[PlaceOfType(holes[position])] else { continue }
			func declarationsLeft(of declarations: [SeamSignature.Hole.UncarriedDeclaration]) -> [SeamSignature.Hole.UncarriedDeclaration] {
				GenerationWork.taking(declarations, by: .findingValuesOfLaterRounds).filter { declaration in
					guard case .boundOutsideSendableFunction = declaration.reason else { return true }
					return !labelsOfRounds.contains(declaration.property.label)
				}
			}
			holes[position].uncarriedDeclarations = declarationsLeft(of: holes[position].uncarriedDeclarations)
			holes[position].factsOfOtherWays = holes[position].factsOfOtherWays.map { facts in
				var facts = facts
				facts.uncarriedDeclarations = declarationsLeft(of: facts.uncarriedDeclarations)
				return facts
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

	/// Tells each of `holes`, a type’s own places, of the values of a loop that some round’s levels leave out
	/// (`SeamValuesLeftOutOfLevels`).
	mutating func tellValuesLeftOutOfLevels(to holes: inout [SeamSignature.Hole], of seamType: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum], root: DeclarationID, in world: TypeFactsGraph) {
		guard holes.contains(where: { $0.innerSeamType == nil }), var declarations = loopsHandingSendableLevel.declarationsOnLoops(from: root, in: world) else { return }
		for reads in SeamValuesLeftOutOfLevels.Reads.allCases {
			if reads == .requiringValue {
				loopsHandingSendableLevel.addStepsBuildingAgain(to: &declarations)
			}
			var valuesLeftOut = SeamValuesLeftOutOfLevels(scopeEnums: scopeEnums, of: seamType, bindingOnLoops: declarations, for: reads)
			valuesLeftOut.tell(&holes)
			guard valuesLeftOut.handsOnOptionalParameter else { break }
		}
	}

	/// Tells each of `holes`, a type's own places that its levels name, of the declarations outside a `@Sendable` function that
	/// a way to the place among `sites`, the places of every way, can't bring it, where no way that the levels name has the
	/// label at all. A way round a loop inside such a function gets a level of its own, which holds none of the label: what
	/// fills the place and reads it would get `nil` there without a word. It doesn’t where each level above the place takes the
	/// label where it is made.
	static func tellLabelsOfWaysWithoutPlace(to holes: inout [SeamSignature.Hole], of seamType: TypeDescription, among sites: [SeamSignature.Hole], scopeEnums: [SeamSignature.ScopeEnum], in world: TypeFactsGraph) {
		var levels: SeamLevelsOfSteps?
		var positionsByPlace = TableByKey<PlaceOfType, [Int]>()
		for (position, hole) in holes.enumerated() where hole.innerSeamType == nil {
			positionsByPlace[PlaceOfType(hole), default: []].append(position)
		}
		let namedSites = Set(holes.map(\.site))
		var labelsHeldByPlace = TableByKey<PlaceOfType, Set<String>>()
		for site in sites where site.innerSeamType == nil && !namedSites.contains(site.site) {
			let place = PlaceOfType(site)
			guard let positions = positionsByPlace[place] else { continue }
			for declaration in GenerationWork.taking(site.uncarriedDeclarationsOfEveryWay, by: .findingValuesOfLaterRounds) {
				guard case .boundOutsideSendableFunction = declaration.reason else { continue }
				// The set changes where it's stored, so that a new label costs no copy of the others.
				if labelsHeldByPlace[place, default: Set(positions.flatMap { holes[$0].fieldsOfEveryWay.map(\.property.label) + holes[$0].uncarriedDeclarationsOfEveryWay.map(\.property.label) })].insert(declaration.property.label).inserted {
					let levelsOfSteps = levels ?? SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType, in: world)
					levels = levelsOfSteps
					for position in positions where !levelsOfSteps.isHandedToEveryLevel(declaration.property.label, boundBy: declaration.declaringType, of: site.ownerType, withPlaceOf: holes[position].holeType) {
						holes[position].uncarriedDeclarations.append(declaration)
					}
				}
			}
		}
	}
}

/// The calls between the types of one group of cycles in a seam's tree, each type by its cycle identity.
private struct SeamCycleGroupCalls {
	/// Reads the calls of the types that `declaration`, a member of `group`, leads to: those of the whole group.
	init(from declaration: DeclarationID, group: Int32, cycles: TypeFactsVariantCycleParameters, world: TypeFactsGraph) {
		var isMet: Set = [world.cycle(of: declaration)]
		var declarationsToRead = [declaration]
		var edgesRead = 0
		while let declaration = declarationsToRead.popLast() {
			let caller = world.cycle(of: declaration)
			let edges = world.edges(from: declaration)
			edgesRead += edges.count
			// What is in no group, or another, closes no cycle on a member of this one.
			for child in edges where cycles.cycleGroups[Int(child)] == group {
				let cycle = world.cycle(of: child)
				// A fill is another seam's, so it is no call of the loop, but a type of the group can stand beneath it alone.
				if !world.graph.nodes[Int(child)].key.isFill {
					childrenByCycle[caller, default: []].append(child)
					builtByCycle[caller, default: []].append(cycle)
				}
				if isMet.insert(cycle).inserted {
					declarationsToRead.append(child)
				}
			}
		}
		GenerationWork.record(edgesRead, by: .findingSeamReentrySteps)
		wholeLoops = loops(among: isMet)
	}

	/// The types of the loop that `cycle` is on once the types of `cyclesAbove` are taken out: those that it leads to and
	/// that lead back to it without them, or `nil` where none does.
	///
	/// The types are taken out one after another, each from the loop it is on alone, and a loop without one of its types is
	/// taken apart once, however many places stand beneath those types.
	mutating func loop(of cycle: CycleID, passingNone cyclesAbove: [CycleID]) -> Set<CycleID>? {
		var loop = wholeLoops[cycle]
		for above in cyclesAbove {
			guard let types = loop.map({ typesByLoop[$0] }) else { return nil }
			guard types.contains(above) else { continue }
			let taking = LoopWithoutType(loop: loop, type: above)
			let loopsLeft = loopsLeftByTaking[taking] ?? loops(among: types.subtracting([above]))
			loopsLeftByTaking[taking] = loopsLeft
			loop = loopsLeft[cycle]
		}
		return loop.map { typesByLoop[$0] }
	}

	/// The loops that the calls between `types` alone make, by each type on one. Reads those types' calls once.
	private mutating func loops(among types: Set<CycleID>) -> [CycleID: Int] {
		var callsRead = 0
		var builtInLoops = [CycleID: [CycleID]]()
		for type in types {
			let built = builtByCycle[type, default: []]
			callsRead += built.count
			builtInLoops[type] = built.filter { types.contains($0) }
		}
		let components = DependencyTreeGenerator.stronglyConnectedComponents(of: Array(types)) { builtInLoops[$0, default: []] }
		GenerationWork.record(callsRead, by: .findingSeamReentrySteps)
		var loopByCycle = [CycleID: Int]()
		for component in components where component.count > 1 || component.contains(where: { builtByCycle[$0, default: []].contains($0) }) {
			let loop = loopByTypes[component] ?? typesByLoop.count
			if loop == typesByLoop.count {
				typesByLoop.append(component)
				loopByTypes[component] = loop
			}
			for cycle in component {
				loopByCycle[cycle] = loop
			}
		}
		return loopByCycle
	}

	/// A loop that one of its types is taken out of.
	private struct LoopWithoutType: Hashable {
		let loop: Int?
		let type: CycleID
	}

	/// The calls of each type that build a type of the group, in edge order.
	private(set) var childrenByCycle = [CycleID: [DeclarationID]]()
	/// The types those calls build.
	private var builtByCycle = [CycleID: [CycleID]]()
	/// The loops found so far, each by its place in `typesByLoop`.
	private var typesByLoop = [Set<CycleID>]()
	private var loopByTypes = [Set<CycleID>: Int]()
	/// The loops with no type taken out, by each type on one.
	private var wholeLoops = [CycleID: Int]()
	private var loopsLeftByTaking = [LoopWithoutType: [CycleID: Int]]()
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

/// A declaration of a type built between a place a cycle closes on and a call beneath that closes it.
private struct SeamCycleReentryDeclarationOnPath {
	let property: Property
	let declaringType: TypeDescription
	let declarationLocation: Dependency.DeclarationLocation?
	/// For a parameter of a builder function a cycle closes on, the scope whose function takes it.
	let parameterOfScope: SeamCycleReentryScope?
	/// For a declaration a cycle nested inside a type between declares, that type.
	var typeOfScopeNestedCyclePassesIt: TypeDescription?
	/// The type that makes the call that closes the cycle.
	var reenteringType: TypeDescription
}

extension SeamAssembledPlaces {
	/// The declarations the cycles of the seam's tree hand the owner of the site `hole` names, a `.place` event's step
	/// with the route `walk` holds at that event, when they build it again, in the order the tree's site reads them
	/// (`SeamBuilderParameters.fields(of:)`): for each scope on the route below the root that a call beneath closes a
	/// cycle on, outermost first, the declarations between its function and those calls, the first of each label, but the
	/// site's own label and the labels whose nearest declaration at the site is inside the function, which are bound
	/// again at each level. `answers` are the site's along its route (`SeamSignature.Places.BoundOnRoute`).
	///
	/// What fills another library type's place is such a scope too where a call beneath builds it again in the seam's own
	/// function: that function hands every round's places the level the first one was handed. A round that comes back through
	/// the library type's place again is handed a level of its own, and closes nothing here.
	///
	/// A site is told the same of the loops that come back through what fills another library type's place
	/// (`SeamLoopsThroughFills`), so that its caller is refused only a fill that reads what such a loop binds anew.
	///
	/// Each place's declarations are read once per `memo`, in one pass over the calls of the place's loop, never once per
	/// way around it. `labelsLostByLevelsMadeAnew` gains the labels that only a level made anew loses.
	func cycleReentries(along routeOfWalk: [SeamSiteWalkStep], to hole: SeamSiteWalkStep, answers: SeamSignature.Places.BoundOnRoute, labels labelNumbers: inout SeamSignature.Places.RouteAnswers.LabelNumbers, labelsLostByLevelsMadeAnew: inout Set<String>, memo: inout SeamCycleReentryMemo) -> [SeamSignature.Hole.CycleReentryDeclaration] {
		let world = drafts.world
		func concreteType(of declaration: DeclarationID) -> TypeDescription {
			world.graph.nodes[Int(declaration)].scope.instantiable.concreteInstantiable
		}
		// Each frame of the route, root first, as the tree's site holds them: the scope each step leaves, a fill's own
		// frame building nothing of the seam's, then the owner.
		var frameVariants: [VariantID?] = routeOfWalk.map { step in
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
		for step in routeOfWalk {
			sendableDepthByFrame.append(sendableDepthByFrame[sendableDepthByFrame.count - 1] + (step.opensSendableFunction ? 1 : 0))
		}
		let siteSendableDepth = sendableDepthByFrame[sendableDepthByFrame.count - 1]

		var reentries = [SeamSignature.Hole.CycleReentryDeclaration]()
		/// The numbers of the labels of `reentries`.
		var numberedLabelsTold = NumberedLabels()
		var knownPositionsBoundAt: [String: Int]?
		/// Where the route binds each label (`SeamSignature.Places.BoundOnRoute.positionsBoundAt(in:)`), read for the first loop
		/// that asks.
		func positionsBoundAt() -> [String: Int] {
			let positions = knownPositionsBoundAt ?? answers.positionsBoundAt(in: places)
			knownPositionsBoundAt = positions
			return positions
		}
		// Where the answers told of few labels, a wide route is asked for the first ones alone, until they read as many levels as the route
		// has declarations. Then each level is read whole, once, from the last one up. A route of narrow levels is read so at once.
		let declarationCount = answers.tellsOfEveryLabel ? 0 : answers.declarationCount(in: places)
		var levelsLeftToReadForSingleLabels = declarationCount > 4 * frameVariants.count ? declarationCount : 0
		var levelsLeftToRead = answers.route.levels.count
		var positionsRead = [String: Int]()
		/// Where the route binds `label` at `frame` or beneath it, or `nil` where it doesn’t.
		func positionBoundAt(_ label: String, from frame: Int) -> Int? {
			guard !answers.tellsOfEveryLabel else { return positionsBoundAt()[label].flatMap { $0 >= frame ? $0 : nil } }
			guard levelsLeftToReadForSingleLabels <= 0 else {
				let (position, levelsRead) = answers.position(of: label, from: frame, in: places, labels: &labelNumbers)
				levelsLeftToReadForSingleLabels -= levelsRead
				return position
			}
			while positionsRead[label] == nil, levelsLeftToRead > frame {
				levelsLeftToRead -= 1
				for labelBound in answers.labelsBound(at: levelsLeftToRead, in: places, labels: &labelNumbers) where positionsRead[labelBound] == nil {
					positionsRead[labelBound] = levelsLeftToRead
				}
			}
			return positionsRead[label].flatMap { $0 >= frame ? $0 : nil }
		}
		/// The labels that the called library type hands a fill of the route on only some of the ways to its place, by the frame of
		/// what the fill builds.
		lazy var labelsSomeWayLacksByFrame = routeOfWalk.enumerated().reduce(into: [Int: Set<String>]()) { labelsByFrame, element in
			let (position, step) = element
			switch step.kind {
			case .property, .filled:
				break
			case let .fill(fill, _):
				let labels = memo.labelsSomeWayLacks(ofFill: fill, filling: SeamSiteWalk.filledHole(ofEdge: step.level, in: world))
				if !labels.isEmpty {
					labelsByFrame[position + 1] = labels
				}
			}
		}

		/// Whether every round of a loop that comes back to the route's `frame` binds `label`, last bound at `position`, beneath the
		/// frame on every way to the site: a library type on the route that hands its place the label on some of its ways leaves an
		/// earlier one on the others.
		func isBoundOnEveryWay(_ label: String, at position: Int, beneath frame: Int) -> Bool {
			var position = position
			while labelsSomeWayLacksByFrame[position]?.contains(label) == true {
				GenerationWork.record(position - frame, by: .findingValuesMadeAnew)
				guard let positionAbove = (frame..<position).last(where: { positionAbove in
					places.declarationsBeforeAnyNextProperty(ofLevel: answers.route.levels[positionAbove]).contains { !$0.isCycleParameter && $0.field.property.label == label }
				}) else { return false }
				position = positionAbove
			}
			return true
		}
		/// Whether the site is told of what a loop that comes back to the route's `frame` binds under `label`. A loop through a fill
		/// comes back with the level of an earlier round, also to what a fill builds.
		func isTold(_ label: String, numbered number: Int, atFrame frame: Int, isThroughFill: Bool) -> Bool {
			// Most labels of an inner loop were told by an outer one.
			guard !numberedLabelsTold.contains(number), label != siteLabel else { return false }
			guard let position = positionBoundAt(label, from: frame) else { return true }
			return isThroughFill && !isBoundOnEveryWay(label, at: position, beneath: frame)
		}
		/// Tells of those of `declarationsBetween` that `isIncluded` names by position. With `isHandedValuesOfOwner`, what a loop through a
		/// fill builds again can receive those that the owner of the filled place declares.
		/// - Parameter numbers: The number of each declaration’s label, where they are known.
		/// - Parameter tellsOfSomeWays: Whether the site is told of a label that a library type on the route binds on only some ways to
		///   its place.
		func append(_ declarationsBetween: [SeamCycleReentryBetween], labelsNumbered numbers: [Int]? = nil, closedOn declaration: DeclarationID, atFrame frame: Int, isThroughFill: Bool, tellsOfSomeWays: Bool, isHandedValuesOfOwner: Bool = false, where isIncluded: (Int) -> Bool = { _ in true }) {
			let declaringDeclaration = routeOfWalk[frame - 1].declaringDeclaration
			let isFilled = declaringDeclaration < 0
			let closedOnDeclaringType: TypeDescription? = if isFilled {
				// The step before `.filled` is the call's `.fill`.
				routeOfWalk.prefix(frame - 1).last.flatMap { SeamSiteWalk.filledHole(ofEdge: $0.level, in: world)?.ownerType }
			} else {
				concreteType(of: declaringDeclaration)
			}
			guard let closedOnDeclaringType else { return }
			let typeBuiltAgain = world.graph.nodes[Int(declaration)].scope.instantiable
			for index in declarationsBetween.indices where isIncluded(index) {
				// Read in place: most ways are told of every declaration, and a copy of each took as long as telling of it.
				let label = declarationsBetween[index].property.label
				let number = numbers?[index] ?? memo.labelNumbers.number(of: label)
				guard isTold(label, numbered: number, atFrame: frame, isThroughFill: tellsOfSomeWays) else { continue }
				let isHandedValue = isHandedValuesOfOwner && declarationsBetween[index].declaringType == closedOnDeclaringType
				// It receives the value already, so every round’s level holds the one of its round.
				guard !isHandedValue || !typeBuiltAgain.dependencies.contains(where: { $0.source.isReceived && $0.property.label == label }) else { continue }
				numberedLabelsTold.insert(number)
				let reentry = SeamCycleReentryMemo.ReentryOfList(
					index: index,
					closedOnDeclaringDeclaration: declaringDeclaration,
					ownerOfFilledPlace: isFilled ? closedOnDeclaringType : nil,
					placeIsInFurtherSendableFunction: isThroughFill && !isHandedValue || sendableDepthByFrame[frame] < siteSendableDepth,
				)
				reentries.append(memo.reentry(reentry, of: declarationsBetween) {
					let between = declarationsBetween[index]
					return SeamSignature.Hole.CycleReentryDeclaration(
						property: between.property,
						declaringType: between.declaringType,
						declarationLocation: between.declarationLocation,
						parameterTakingType: between.parameterTakingType,
						closedOnProperty: between.closedOnProperty,
						closedOnBuiltType: concreteType(of: declaration),
						closedOnDeclaringType: closedOnDeclaringType,
						reenteringType: between.reenteringType,
						placeIsInFurtherSendableFunction: reentry.placeIsInFurtherSendableFunction,
					)
				})
			}
		}
		let frames = frameVariants.map { $0.map(world.declaration) }
		for closing in declarationsBetween(closedOnEachOf: frames, memo: &memo) {
			append(closing.declarationsBetween, closedOn: closing.declaration, atFrame: closing.frame, isThroughFill: false, tellsOfSomeWays: false)
		}
		if let siteProperty {
			let owner = world.graph.nodes[Int(world.declaration(of: hole.level.variant))].scope.instantiable
			let holeType = SeamSignature.Hole.holeType(of: siteProperty, declaredBy: owner.dependencies.first { $0.property == siteProperty })
			let declarationsBeneath = declarationsBuilt(along: routeOfWalk) + [Self.target(of: hole.level, in: world)]
			// A place that is `Sendable` itself can be read from a `Sendable` level outside every `@Sendable` function.
			let isReadFromSendableLevel = siteSendableDepth > 0 || memo.levelsOfSteps?.hasSendableLevelsAlone(owner.concreteInstantiable, leadingTo: holeType) == true
			let loopsHandingOn = memo.loopsThroughFills(handing: isReadFromSendableLevel ? .sendableLevel : .plainLevel, along: frames, leavingThrough: declarationsBeneath, toPlacesOf: [holeType], in: world)
			// A later round of a place that no `@Sendable` function encloses can stand in one, with a level made anew.
			let loopsHandingOnInSendableFunctions = isReadFromSendableLevel ? [] : memo.loopsThroughFills(handing: .sendableLevel, along: frames, leavingThrough: declarationsBeneath, toPlacesOf: [holeType], in: world)
			// An owner that gets no plain level loses none.
			let loopsMakingLevelsAnew = memo.levelsOfSteps?.hasPlainLevel(owner.concreteInstantiable, leadingTo: holeType) == true ? memo.innermostLoopsInSendableFunctions(along: frames, leadingTo: holeType, in: world) : []
			// Few labels are looked up one by one. Where the loops bind more of them than the site has above it, the labels bound
			// beneath each frame are gathered once, and each loop compares a word for each 64 of them.
			let labelCount = (loopsHandingOn + loopsHandingOnInSendableFunctions).reduce(0) { $0 + $1.labels.count } + loopsMakingLevelsAnew.reduce(0) { $0 + memo.countOfLabels(onLoopsOf: $1, before: owner.concreteInstantiable, leadingTo: holeType, in: world) }
			let looksLabelsUp = labelCount <= frames.count || answers.tellsOfEveryLabel && labelCount <= positionsBoundAt().count + frames.count
			/// Whether a loop that comes back to `frame` can tell of one of the `labels` that it binds: neither an outer frame told of it nor
			/// is it bound beneath the frame.
			func mayTell(ofAnyOf labels: [String], atFrame frame: Int) -> Bool {
				var labelsRead = 0
				defer { GenerationWork.record(labelsRead, by: .findingValuesMadeAnew) }
				return labels.contains { label in
					labelsRead += 1
					guard !numberedLabelsTold.contains(memo.labelNumbers.number(of: label)), label != siteLabel else { return false }
					guard let position = positionBoundAt(label, from: frame) else { return true }
					return labelsSomeWayLacksByFrame[position]?.contains(label) == true
				}
			}
			// The labels that no loop can tell of where it comes back to a frame, since they are bound beneath it. Most frames of a loop
			// have none left but these and those that the outer frames told of.
			var labelsBoundBeneathFrames = [NumberedLabels]()
			/// The labels that a loop that comes back to `frame` can’t tell of: they are bound beneath it, or an outer frame told of them.
			func labelsSettled(atFrame frame: Int) -> NumberedLabels {
				if labelsBoundBeneathFrames.isEmpty {
					labelsBoundBeneathFrames = memo.labelsBoundBeneath(framesUpTo: frames.count, onRoute: answers.route.levels, in: places, siteLabel: siteLabel, butLabelsAtFrames: labelsSomeWayLacksByFrame)
				}
				var settled = labelsBoundBeneathFrames[frame]
				settled.formUnion(numberedLabelsTold)
				return settled
			}
			func mayTell(of loop: SeamLoopsThroughFills.Loop, butSettled settled: NumberedLabels) -> Bool {
				looksLabelsUp ? mayTell(ofAnyOf: loop.labels, atFrame: loop.frame) : !loop.numberedLabels.isSubset(of: settled)
			}
			for loop in loopsHandingOn {
				let settled = looksLabelsUp ? numberedLabelsTold : labelsSettled(atFrame: loop.frame)
				guard mayTell(of: loop, butSettled: settled) else { continue }
				let declarations = memo.declarationsBetween(on: loop)
				// A step that hands on no `Sendable` level can hand on a plain one of its round, so there only a level made anew can lack
				// what the library type binds on some ways alone.
				append(declarations.list, labelsNumbered: declarations.labels, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true, tellsOfSomeWays: !isReadFromSendableLevel) { !settled.contains(declarations.labels[$0]) }
			}
			for loop in loopsHandingOnInSendableFunctions where mayTell(of: loop, butSettled: looksLabelsUp ? NumberedLabels() : labelsSettled(atFrame: loop.frame)) {
				let labelsLost = memo.labelsLostByLevelsMadeAnew(among: loop.labels.filter { isTold($0, numbered: memo.labelNumbers.number(of: $0), atFrame: loop.frame, isThroughFill: true) }, before: owner.concreteInstantiable, leadingTo: holeType)
				guard !labelsLost.isEmpty else { continue }
				let declarations = memo.declarationsBetween(on: loop).list
				append(declarations, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true, tellsOfSomeWays: true) { labelsLost.contains(declarations[$0].property.label) }
			}
			for loop in loopsMakingLevelsAnew {
				let labelsNotSettled = memo.labels(onLoopsOf: loop, before: owner.concreteInstantiable, leadingTo: holeType, butSettled: looksLabelsUp ? NumberedLabels() : labelsSettled(atFrame: loop.frame), in: world)
				let labelsTold = GenerationWork.taking(labelsNotSettled, by: .findingValuesMadeAnew).filter { isTold($0, numbered: memo.labelNumbers.number(of: $0), atFrame: loop.frame, isThroughFill: true) }
				guard !labelsTold.isEmpty else { continue }
				// A value bound outside the site’s `@Sendable` function is left out in every round already.
				let labelsLost = memo.labelsLostByLevelsMadeAnew(among: labelsTold.filter { !answers.labelsBoundOutsideSendableFunction.contains($0) }, before: owner.concreteInstantiable, leadingTo: holeType).intersection(labelsTold)
				guard !labelsLost.isEmpty else { continue }
				// The ways round are walked only where some value is lost.
				let loop = memo.loopMakingLevelsAnew(loop, ofLabels: labelsLost, leadingTo: holeType, in: world)
				let reentriesBefore = reentries.count
				let declarations = memo.declarationsBetween(on: loop).list
				append(declarations, closedOn: loop.declaration, atFrame: loop.frame, isThroughFill: true, tellsOfSomeWays: true, isHandedValuesOfOwner: true) { labelsLost.contains(declarations[$0].property.label) }
				labelsLostByLevelsMadeAnew.formUnion(reentries.dropFirst(reentriesBefore).map(\.property.label))
			}
			let place = SeamLevelsOfSteps.DeclaredPlace(holeType: holeType, ownerType: owner.concreteInstantiable, property: siteProperty)
			if holeType.builtType.isOptional, let loop = memo.loopsWithoutLevel(along: routeOfWalk, frames: frames, places: [place], in: world).first(where: { !$0.placesLeftNil.isEmpty })?.loop {
				let declaringDeclaration = routeOfWalk[loop.frame - 1].declaringDeclaration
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
		// What another library type can’t hand its own place in a later round, it can’t hand what stands beneath the place either,
		// however many libraries further down. The step after a fill’s is the fill’s own frame, and what it builds comes after.
		for (position, step) in routeOfWalk.enumerated() {
			guard case let .fill(fill, _) = step.kind else { continue }
			for declaration in GenerationWork.taking(memo.declarationsReboundByCycles(ofFill: fill, at: step.level, in: world), by: .findingValuesLeftOutOfLevels) where isTold(declaration.property.label, numbered: memo.labelNumbers.number(of: declaration.property.label), atFrame: position + 2, isThroughFill: true) {
				numberedLabelsTold.insert(memo.labelNumbers.number(of: declaration.property.label))
				reentries.append(declaration)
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

	/// The scopes on `route`, a route the walk holds, and the scope at its end, `lastVariant`, that a cycle in their trees
	/// closes on, outermost first, as `SeamBuilderParameters.holesPassedUp` meets them on the way to a call
	/// (`declarationACycleClosesOn`), each with the declarations between its function and the calls that close on it,
	/// before any site's filter: first those that the seam's own functions close on, then those that a loop through what fills
	/// another library type's place comes back to, once for each of `placesHandedOn` that a level leads to which it hands on. A
	/// scope no call beneath closes on has none and is left out.
	func scopesClosedOn(along route: [SeamSiteWalkStep], endingAt lastVariant: VariantID, handingOn placesHandedOn: [SeamLevelsOfSteps.DeclaredPlace], memo: inout SeamCycleReentryMemo) -> [ScopeClosedOnAlongRoute] {
		let world = drafts.world
		var frameVariants: [VariantID?] = route.map { step in
			if case .filled = step.kind {
				nil
			} else {
				step.level.variant
			}
		}
		frameVariants.append(lastVariant)
		let frames = frameVariants.map { $0.map(world.declaration) }
		var scopes = declarationsBetween(closedOnEachOf: frames, memo: &memo).map { closing in
			ScopeClosedOnAlongRoute(
				frame: closing.frame,
				builtType: world.graph.nodes[Int(closing.declaration)].scope.instantiable.concreteInstantiable,
				declaringDeclaration: route[closing.frame - 1].declaringDeclaration,
				declarationsBetween: closing.declarationsBetween,
			)
		}
		for handing in SeamLoopsThroughFills.Handing.allCases {
			for loop in memo.loopsThroughFills(handing: handing, along: frames, leavingThrough: declarationsBuilt(along: route) + [nil], toPlacesOf: placesHandedOn.map(\.holeType), in: world) {
				scopes.append(ScopeClosedOnAlongRoute(
					frame: loop.frame,
					builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
					declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
					declarationsBetween: memo.declarationsBetween(on: loop).list,
					handedThroughFill: loop.place,
				))
			}
		}
		// A level made anew needs no word here: a call's place is told of everything that is bound on the way to the call.
		for loopWithoutLevel in memo.loopsWithoutLevel(along: route, frames: frames, places: placesHandedOn.filter(\.holeType.builtType.isOptional), in: world) where !loopWithoutLevel.placesLeftNil.isEmpty {
			let loop = loopWithoutLevel.loop
			scopes.append(ScopeClosedOnAlongRoute(
				frame: loop.frame,
				builtType: world.graph.nodes[Int(loop.declaration)].scope.instantiable.concreteInstantiable,
				declaringDeclaration: route[loop.frame - 1].declaringDeclaration,
				declarationsBetween: [],
				leavingNil: PlacesLeftNil(places: loopWithoutLevel.placesLeftNil, closedOnProperty: loop.property, reenteringType: loop.reenteringType),
			))
		}
		return scopes
	}

	/// For each scope of a route beneath its root whose function a call beneath closes a cycle on, the declarations between the
	/// two, the outermost scope first; a scope for which there are none is left out. `frames` holds the declaration of each scope
	/// of the route, `nil` for one that builds nothing of the seam's.
	private func declarationsBetween(closedOnEachOf frames: [DeclarationID?], memo: inout SeamCycleReentryMemo) -> [(frame: Int, declaration: DeclarationID, declarationsBetween: [SeamCycleReentryBetween])] {
		guard let cycles = variantCycleParameters else { return [] }
		let world = drafts.world
		var wayByGroup = [Int32: (number: Int, members: [DeclarationID])]()
		var closings = [(frame: Int, declaration: DeclarationID, declarationsBetween: [SeamCycleReentryBetween])]()
		for (frame, declaration) in frames.enumerated() {
			guard let declaration else { continue }
			let group = cycles.cycleGroups[Int(declaration)]
			guard group >= 0 else { continue }
			let way = SeamCycleReentryMemo.WayThroughGroup(numberOfWayAbove: wayByGroup[group]?.number, declaration: declaration)
			let number: Int
			let found: [SeamCycleReentryBetween]
			if let known = memo.declarationsBetweenByWay[way] {
				(number, found) = known
			} else {
				number = memo.declarationsBetweenByWay.count
				let membersAbove = wayByGroup[group]?.members ?? []
				found = if frame > 0, let closedOnProperty = world.graph.nodes[Int(declaration)].property, !everyWayRound(to: declaration, passesOneOf: membersAbove, cycles: cycles, memo: memo) {
					declarationsBetween(
						closedOn: SeamCycleReentryScope(declaration: declaration, membersAbove: cycles.closableMembers(of: declaration, in: membersAbove, in: world)),
						closedOnProperty: closedOnProperty,
						cycles: cycles,
						memo: &memo,
					)
				} else {
					[]
				}
				memo.declarationsBetweenByWay[way] = (number, found)
			}
			wayByGroup[group, default: (number, [])].number = number
			wayByGroup[group, default: (number, [])].members.append(declaration)
			if !found.isEmpty {
				closings.append((frame, declaration, found))
			}
		}
		return closings
	}

	/// Whether every way from `declaration` round to itself is known to pass one of `membersAbove`, the members of its group above
	/// it, and its place keeps that member: then no call beneath closes a cycle on it
	/// (`findDeclarationsBetween(closedOn:closedOnProperty:cycles:memo:)`). The nearest member is looked at first, which in a ring
	/// is on every way round.
	private func everyWayRound(to declaration: DeclarationID, passesOneOf membersAbove: [DeclarationID], cycles: TypeFactsVariantCycleParameters, memo: SeamCycleReentryMemo) -> Bool {
		guard let membersOnEachWayRound = memo.membersOnEachWayRound[declaration] else { return false }
		return membersAbove.reversed().contains { member in
			membersOnEachWayRound.contains(drafts.world.cycle(of: member)) && cycles.closableCycles.containsCycle(of: member, beneath: declaration)
		}
	}

	/// The declarations between the function of the scope of `variant`, which a route reaches beneath what `declarationsAbove`
	/// tells the scopes above it build, `nil` for one that builds nothing of the seam's, and the calls beneath that close a
	/// cycle on it: what `scopesClosedOn(along:endingAt:handingOn:memo:)` tells of the last scope of that route.
	func declarationsBetween(closedOn variant: VariantID, beneath declarationsAbove: [DeclarationID?], memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
		let world = drafts.world
		let declaration = world.declaration(of: variant)
		guard let cycles = variantCycleParameters, cycles.cycleGroups[Int(declaration)] >= 0, let closedOnProperty = world.graph.nodes[Int(declaration)].property else { return [] }
		let scope = SeamCycleReentryScope(declaration: declaration, membersAbove: cycles.closableMembers(of: declaration, in: declarationsAbove.compactMap(\.self), in: world))
		return declarationsBetween(closedOn: scope, closedOnProperty: closedOnProperty, cycles: cycles, memo: &memo)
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

	/// For how many places of one declaration the calls beneath that close a cycle on it are found to take nothing before the ways
	/// round to the declaration are read once for all of its places (`membersOnEachWayRound(to:cycles:)`). A few places cost less
	/// than those ways.
	private static let scopesReadBeforeWaysRound = 8

	/// The declarations between the function of `scope` and each call beneath it that closes a cycle on it, the first of
	/// each label (`SeamLoopDeclarations`), less the scope's own property and the labels it declares itself; a parameter of
	/// a scope between, which a cycle nested inside passes, is reported as the declaration that cycle's closing call passes
	/// it.
	private func declarationsBetween(closedOn scope: SeamCycleReentryScope, closedOnProperty: Property, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
		if let known = memo.declarationsBetween[scope] {
			return known
		} else {
			let found = findDeclarationsBetween(closedOn: scope, closedOnProperty: closedOnProperty, cycles: cycles, memo: &memo)
			memo.declarationsBetween[scope] = found
			GenerationWork.record(found.count, by: .collectingDeclarationsOfACycle)
			return found
		}
	}

	/// `declarationsBetween(closedOn:closedOnProperty:cycles:memo:)`, found anew. `closedOnProperty` is the property that the
	/// scope's own declaration builds.
	private func findDeclarationsBetween(closedOn scope: SeamCycleReentryScope, closedOnProperty: Property, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryBetween] {
		let world = drafts.world
		if let membersOnEachWayRound = memo.membersOnEachWayRound[scope.declaration], scope.membersAbove.contains(where: { membersOnEachWayRound.contains(world.cycle(of: $0)) }) {
			// A call that builds one of these again closes a cycle on it, so no way round to the scope's declaration passes it.
			return []
		}
		let instantiable = world.graph.nodes[Int(scope.declaration)].scope.instantiable
		var ownLabels: Set<String> = [closedOnProperty.label]
		for dependency in instantiable.dependencies where Self.isBoundByItsScope(dependency) {
			ownLabels.insert(dependency.property.label)
		}
		let isReadBefore = memo.declarationsByScope[scope] != nil
		let declarationsOnLoop = declarations(ofLoopClosingOn: scope, cycles: cycles, memo: &memo)
		if !isReadBefore, declarationsOnLoop.isEmpty, !scope.membersAbove.isEmpty, memo.membersOnEachWayRound[scope.declaration] == nil {
			// Where a loop is entered at each of its types, all but one of the ways to each type end like this.
			memo.scopesTakingNothing[scope.declaration, default: 0] += 1
			if memo.scopesTakingNothing[scope.declaration] == Self.scopesReadBeforeWaysRound {
				memo.membersOnEachWayRound[scope.declaration] = membersOnEachWayRound(to: scope.declaration, cycles: cycles)
			}
		}
		return declarationsOnLoop.compactMap { declaration in
			guard !ownLabels.contains(declaration.property.label) else { return nil }
			// A nested cycle's parameter is bound by a declaration beneath the scope that takes it, so the chain ends.
			var binding = declaration
			var scopesPassed = Set<SeamCycleReentryScope>()
			while let parameterScope = binding.parameterOfScope, scopesPassed.insert(parameterScope).inserted {
				guard let next = declarations(ofLoopClosingOn: parameterScope, cycles: cycles, memo: &memo).first(where: { $0.property.label == binding.property.label }) else { break }
				binding = next
			}
			return SeamCycleReentryBetween(
				property: binding.property,
				declaringType: binding.declaringType,
				declarationLocation: binding.declarationLocation,
				parameterTakingType: declaration.parameterOfScope.map { _ in declaration.declaringType } ?? declaration.typeOfScopeNestedCyclePassesIt,
				closedOnProperty: closedOnProperty,
				reenteringType: declaration.reenteringType,
			)
		}
	}

	/// The members of its group that every way from `declaration` round to itself passes. Beneath one of them no call closes
	/// a cycle on `declaration`. At most two passes over the calls of the group, the second of which ends where a way round
	/// passes none of the members left.
	private func membersOnEachWayRound(to declaration: DeclarationID, cycles: TypeFactsVariantCycleParameters) -> Set<CycleID> {
		let world = drafts.world
		let group = cycles.cycleGroups[Int(declaration)]
		var edgesRead = 0
		func calls(of declaration: DeclarationID) -> [DeclarationID] {
			let edges = world.edges(from: declaration)
			edgesRead += edges.count
			return edges.filter { !world.graph.nodes[Int($0)].key.isFill && cycles.cycleGroups[Int($0)] == group }
		}
		// One shortest way round: what every way passes is on it.
		var builderByDeclaration = [DeclarationID: DeclarationID]()
		var toVisit = [declaration]
		var lastOnWay: DeclarationID?
		var next = 0
		while lastOnWay == nil, next < toVisit.count {
			let visited = toVisit[next]
			next += 1
			for target in calls(of: visited) {
				if world.closesCycle(target, on: declaration) {
					lastOnWay = visited
				} else if builderByDeclaration[target] == nil {
					builderByDeclaration[target] = visited
					toVisit.append(target)
				}
			}
		}
		var way = [CycleID]()
		while let onWay = lastOnWay, onWay != declaration {
			way.append(world.cycle(of: onWay))
			lastOnWay = builderByDeclaration[onWay]
		}
		way.reverse()
		// Then the way is gone down, each time with everything that is reached past it. A member on the way is passed by where
		// something before it leads further down, or round.
		let positions = Dictionary(way.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
		var declarationsAtPosition = [[DeclarationID]](repeating: [], count: way.count)
		var reached: Set<DeclarationID> = [declaration]
		var furthest = -1
		var membersOnEachWay = Set<CycleID>()
		toVisit = [declaration]
		for position in way.indices where furthest < way.count {
			while furthest < way.count, let visited = toVisit.popLast() {
				for target in calls(of: visited) {
					if world.closesCycle(target, on: declaration) {
						furthest = way.count
					} else if reached.insert(target).inserted {
						if let positionOfTarget = positions[world.cycle(of: target)] {
							furthest = max(furthest, positionOfTarget)
							declarationsAtPosition[positionOfTarget].append(target)
						} else {
							toVisit.append(target)
						}
					}
				}
			}
			if furthest == position {
				membersOnEachWay.insert(way[position])
			}
			toVisit = declarationsAtPosition[position]
		}
		GenerationWork.record(edgesRead, by: .findingSeamReentrySteps)
		return membersOnEachWay
	}

	/// What the types between `scope` and the calls beneath that close a cycle on it declare, the first of each label, read
	/// once per `memo`.
	private func declarations(ofLoopClosingOn scope: SeamCycleReentryScope, cycles: TypeFactsVariantCycleParameters, memo: inout SeamCycleReentryMemo) -> [SeamCycleReentryDeclarationOnPath] {
		if let known = memo.declarationsByScope[scope] {
			return known
		} else {
			let group = cycles.cycleGroups[Int(scope.declaration)]
			let types = memo.callsByGroup[group, default: SeamCycleGroupCalls(from: scope.declaration, group: group, cycles: cycles, world: drafts.world)]
				.loop(of: drafts.world.cycle(of: scope.declaration), passingNone: scope.membersAbove.map(drafts.world.cycle(of:)))
			let declarations: [SeamCycleReentryDeclarationOnPath]
			if let types, let calls = memo.callsByGroup[group] {
				var loop = SeamLoopDeclarations(closingOn: scope, passing: types, calls: calls, cycles: cycles, world: drafts.world)
				declarations = loop.declarations()
			} else {
				declarations = []
			}
			memo.declarationsByScope[scope] = declarations
			return declarations
		}
	}

	/// The declarations of the types a seam's tree builds between a place a cycle closes on and the calls that close it,
	/// with those of every cycle nested between.
	///
	/// Those types are the ones that the place's type leads to and that lead back to it, passing no type built above it: a
	/// type on a cycle nested inside a type between does too. So one pass over the calls between them finds them for every
	/// place beneath the same types (`SeamCycleGroupCalls.loop(of:passingNone:)`), where the ways themselves multiply with each
	/// type that builds several of the others.
	///
	/// Which declaration of a label stands for it, and the type that is said to close the cycle, only an error names. They
	/// follow a depth-first walk in edge order that enters each type once: the types on the first way to a closing call
	/// nearest that call first, then those on the later ways.
	private struct SeamLoopDeclarations {
		/// One type of the loop, as the walk enters it.
		private struct Build {
			let declaration: DeclarationID
			let type: TypeDescription
			/// What its scope declares, nearest to the scopes beneath first.
			let own: [SeamCycleReentryDeclarationOnPath]
			/// The labels its scope binds, its own property's included.
			let boundLabels: Set<String>
			/// The build beneath on its first way to a closing call; `nil` where it makes that call itself, or none is known.
			var next: Int?
			/// The builds beneath on its later ways.
			var later = [Int]()
			/// The builds beneath that lead back to this one alone, whose declarations the cycle on this one passes it.
			var nested = [Int]()
			/// The builds beneath that lead back only to types above this one, which leads no further itself.
			var returning = [Int]()
			/// Whether a way from it reaches a closing call and passes no type entered before it.
			var reachesClosingCall = false
			/// The build that makes the closing call its first way reaches.
			var closing: Int?
		}

		private struct Frame {
			let build: Int
			var children: ArraySlice<DeclarationID>
			/// The builds beneath that lead back to a build of the path alone, each with the innermost such build's depth.
			var returning = [(build: Int, depth: Int)]()
			/// The depth of the innermost build of the path above that a call of this one closes a cycle on.
			var closedOnDepth: Int?
		}

		private enum Step {
			/// Writes what the ways through a build declare, with what the walk above says of them.
			case ways(Int, closing: Int?, passedBy: Int?)
			/// Writes what a build on such a way declares.
			case own(Int, closing: Int?, passedBy: Int?)
			case write(Int, closing: Int?, passedBy: Int?)
			case hideLabels(of: Int)
			case showLabels(of: Int)
		}

		private let scope: SeamCycleReentryScope
		private let cycles: TypeFactsVariantCycleParameters
		private let world: TypeFactsGraph
		/// The calls of the group of cycles that the place is in.
		private let calls: SeamCycleGroupCalls
		/// The types of the loop, by cycle identity.
		private let types: Set<CycleID>
		private var builds = [Build]()

		init(closingOn scope: SeamCycleReentryScope, passing types: Set<CycleID>, calls: SeamCycleGroupCalls, cycles: TypeFactsVariantCycleParameters, world: TypeFactsGraph) {
			self.scope = scope
			self.types = types
			self.calls = calls
			self.cycles = cycles
			self.world = world
		}

		/// The calls of the type of `cycle` that build a type of the loop.
		private func children(of cycle: CycleID) -> [DeclarationID] {
			let children = calls.childrenByCycle[cycle, default: []]
			GenerationWork.record(children.count, by: .findingSeamReentrySteps)
			return children.filter { types.contains(world.cycle(of: $0)) }
		}

		/// The first declaration of each label.
		mutating func declarations() -> [SeamCycleReentryDeclarationOnPath] {
			enterBuilds()
			GenerationWork.record(builds.count, by: .collectingCycleReentriesFromFacts)
			return declarationsInOrder()
		}

		/// Enters each type of the loop once, depth first in edge order.
		private mutating func enterBuilds() {
			var buildByCycle = [CycleID: Int]()
			var depthByCycle = [CycleID: Int]()
			var path = scope.membersAbove
			var frames = [Frame]()
			func enter(_ declaration: DeclarationID) {
				let cycle = world.cycle(of: declaration)
				buildByCycle[cycle] = builds.count
				depthByCycle[cycle] = frames.count
				frames.append(Frame(build: builds.count, children: children(of: cycle)[...]))
				builds.append(build(of: declaration, beneath: path))
				path.append(declaration)
			}
			enter(scope.declaration)
			while var frame = frames.popLast() {
				if let child = frame.children.popFirst() {
					let cycle = world.cycle(of: child)
					if let depth = depthByCycle[cycle] {
						if depth > 0 {
							// A call that builds its own type again leads to no type above.
							guard depth < frames.count else {
								frames.append(frame)
								continue
							}
							frame.closedOnDepth = max(frame.closedOnDepth ?? depth, depth)
						} else if !builds[frame.build].reachesClosingCall {
							builds[frame.build].reachesClosingCall = true
							builds[frame.build].closing = frame.build
						}
						frames.append(frame)
					} else if buildByCycle[cycle] != nil {
						frames.append(frame)
					} else {
						frames.append(frame)
						enter(child)
					}
				} else {
					path.removeLast()
					depthByCycle[world.cycle(of: builds[frame.build].declaration)] = nil
					leave(frame, depth: frames.count, frames: &frames)
				}
			}
		}

		/// Settles what stands beneath the build of `frame`, and hands it to the frame above.
		private mutating func leave(_ frame: Frame, depth: Int, frames: inout [Frame]) {
			let build = frame.build
			builds[build].nested = frame.returning.filter { $0.depth == depth }.map(\.build)
			let returning = frame.returning.filter { $0.depth != depth }
			let closedOnDepth = (returning.map(\.depth) + [frame.closedOnDepth].compactMap(\.self)).max()
			guard let above = frames.indices.last else {
				builds[build].later += returning.map(\.build)
				return
			}
			let parent = frames[above].build
			if builds[build].reachesClosingCall || closedOnDepth == nil {
				builds[build].later += returning.map(\.build)
				if builds[parent].reachesClosingCall {
					builds[parent].later.append(build)
				} else {
					builds[parent].reachesClosingCall = true
					builds[parent].next = build
					builds[parent].closing = builds[build].closing
				}
			} else if let closedOnDepth {
				builds[build].returning = returning.map(\.build)
				frames[above].returning.append((build, closedOnDepth))
			}
		}

		/// The build of `declaration` beneath `path`.
		private func build(of declaration: DeclarationID, beneath path: [DeclarationID]) -> Build {
			let node = world.graph.nodes[Int(declaration)]
			let instantiable = node.scope.instantiable
			let builtType = instantiable.concreteInstantiable
			var own = [SeamCycleReentryDeclarationOnPath]()
			var boundLabels = Set(node.property.map { [$0.label] } ?? [])
			func declare(_ property: Property, by type: TypeDescription, at location: Dependency.DeclarationLocation?, asParameterOf scope: SeamCycleReentryScope? = nil) {
				own.append(SeamCycleReentryDeclarationOnPath(property: property, declaringType: type, declarationLocation: location, parameterOfScope: scope, reenteringType: builtType))
			}
			for dependency in instantiable.dependencies where SeamAssembledPlaces.isBoundByItsScope(dependency) {
				declare(dependency.property, by: builtType, at: dependency.declarationLocation)
				boundLabels.insert(dependency.property.label)
			}
			if !cycles.parametersByPlace.isEmpty {
				// The parameters of its function at this place, each declared, as far as a fill's reader is told, by the first
				// type in the function's body that receives it, then as the function's own.
				let scope = SeamCycleReentryScope(declaration: declaration, membersAbove: cycles.closableMembers(of: declaration, in: path, in: world))
				let parameters = cycles.parameters(atPlace: TypeFactsCycleFunctionParameters.Place(declaration: declaration, componentMembersAbove: cycles.placeMembers(of: declaration, in: path, in: world)))
				for parameter in parameters {
					declare(parameter.parameter.property, by: parameter.receiver.type, at: parameter.receiver.declarationLocation)
				}
				for parameter in parameters {
					declare(parameter.parameter.property, by: builtType, at: nil, asParameterOf: scope)
					boundLabels.insert(parameter.parameter.property.label)
				}
			}
			return Build(declaration: declaration, type: builtType, own: own.reversed(), boundLabels: boundLabels)
		}

		/// The first declaration of each label, in the order the ways declare them: on the first way the build nearest the
		/// closing call first, each after what the cycles nested inside it declare, then the later ways', deepest first.
		private func declarationsInOrder() -> [SeamCycleReentryDeclarationOnPath] {
			let firstClosing = builds.indices.first { builds[$0].closing == $0 }
			var declarations = [SeamCycleReentryDeclarationOnPath]()
			var labels = Set<String>()
			// How many builds whose nested cycles are being written bind each label: what stands there never names it.
			var countOfHidingBuilds = [String: Int]()
			var steps = [Step.ways(0, closing: nil, passedBy: nil)]
			while let step = steps.popLast() {
				switch step {
				case let .ways(start, closing, passedBy):
					let closing = closing ?? builds[start].closing ?? firstClosing
					var way = [start]
					while let next = builds[way[way.count - 1]].next {
						way.append(next)
					}
					// The step taken next is the last one on the stack.
					for build in way {
						steps += builds[build].later.reversed().map { .ways($0, closing: builds[$0].closing ?? closing, passedBy: passedBy) }
					}
					steps += way.map { .own($0, closing: closing, passedBy: passedBy) }
				case let .own(build, closing, passedBy):
					guard build > 0 else { continue }
					steps.append(.write(build, closing: closing, passedBy: passedBy))
					if !builds[build].nested.isEmpty {
						steps.append(.showLabels(of: build))
						steps += builds[build].nested.reversed().map { .ways($0, closing: closing, passedBy: passedBy ?? build) }
						steps.append(.hideLabels(of: build))
					}
					steps += builds[build].returning.reversed().map { .ways($0, closing: closing, passedBy: passedBy) }
				case let .hideLabels(build):
					for label in builds[build].boundLabels {
						countOfHidingBuilds[label, default: 0] += 1
					}
				case let .showLabels(build):
					for label in builds[build].boundLabels {
						countOfHidingBuilds[label, default: 0] -= 1
					}
				case let .write(build, closing, passedBy):
					for var declaration in builds[build].own where countOfHidingBuilds[declaration.property.label, default: 0] == 0 && labels.insert(declaration.property.label).inserted {
						declaration.typeOfScopeNestedCyclePassesIt = passedBy.map { builds[$0].type }
						if let closing {
							declaration.reenteringType = builds[closing].type
						}
						declarations.append(declaration)
					}
				}
			}
			return declarations
		}
	}
}
