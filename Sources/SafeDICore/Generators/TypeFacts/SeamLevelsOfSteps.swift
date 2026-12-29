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

/// Which types of a seam's tree have a level of their own for each step on the way to a place, read off the seam's scope
/// enums. Where a loop takes such a step, the round opens the level that it needs; where it takes one without, the type hands
/// on a level that an earlier round opened (`SeamLoopsThroughFills`).
struct SeamLevelsOfSteps {
	/// A place, as far as the levels that lead to it tell one from another.
	struct Place: Hashable {
		let holeType: SeamSignature.HoleType
		let handing: SeamLoopsThroughFills.Handing
	}

	/// A place, told apart by the type that declares it and the property.
	struct DeclaredPlace: Hashable {
		let holeType: SeamSignature.HoleType
		let ownerType: TypeDescription
		let property: Property

		init(holeType: SeamSignature.HoleType, ownerType: TypeDescription, property: Property) {
			self.holeType = holeType
			self.ownerType = ownerType
			self.property = property
		}

		init(_ hole: SeamSignature.Hole) {
			self.init(holeType: hole.holeType, ownerType: hole.ownerType, property: hole.property)
		}
	}

	/// A type and the kind of place that its levels lead to.
	private struct LeveledType: Hashable {
		let holeType: SeamSignature.HoleType
		let type: TypeDescription
	}

	/// A case of a level, told apart by the property that it stands for.
	private struct LevelCase: Hashable {
		let level: SeamSignature.ScopeEnum.Key
		let property: Property
	}

	/// What a type builds for its property, or what fills a place of the library type that it calls for it.
	struct Step: Hashable {
		let type: TypeDescription
		let property: Property
		let fill: Fill?

		/// The step for the called library type’s place in whichever function that type builds it.
		var inAnyFunction: Step {
			building(inSendableFunction: false)
		}

		/// The step for the called library type’s place in the other of that type’s two functions, or the step itself where it
		/// calls none.
		var inOtherFunction: Step {
			building(inSendableFunction: fill?.isSendable != true)
		}

		/// The step for the called library type’s place in a `@Sendable` function of that type, or in one that isn’t.
		func building(inSendableFunction isSendable: Bool) -> Step {
			guard let fill, fill.isSendable != isSendable else { return self }
			return Step(type: type, property: property, fill: Fill(calledType: fill.calledType, holeType: fill.holeType, isSendable: isSendable, filledType: fill.filledType))
		}
	}

	struct Fill: Hashable {
		let calledType: TypeDescription
		let holeType: SeamSignature.HoleType
		/// Whether the called library type builds the place in a `@Sendable` function, to which a caller’s plain level can’t be handed.
		let isSendable: Bool
		let filledType: TypeDescription
	}

	/// - Parameters:
	///   - scopeEnums: The enums of the builders that the seam takes, its called library types' among them.
	///   - world: The seam's facts, which tell which properties a type can build before which.
	///
	/// Each case is read twice at most.
	init(scopeEnums: [SeamSignature.ScopeEnum], of seamType: TypeDescription, in world: TypeFactsGraph) {
		var steps = [Place: Set<Step>]()
		var labelsBoundLater = [Place: [Step: Set<String>]]()
		var typesWithSendableLevel = [SeamSignature.HoleType: Set<TypeDescription>]()
		var typesWithPlainLevel = [SeamSignature.HoleType: Set<TypeDescription>]()
		var stepsOfPlainLevels = [SeamSignature.HoleType: Set<Step>]()
		var stepsOfPlainLevelsByType = [LeveledType: [Step]]()
		var stepsOfPlainLevelsIntoSendableFunctions = [SeamSignature.HoleType: Set<Step>]()
		var typesWithPlainLevelHandedByRootsSendableLevel = [SeamSignature.HoleType: Set<TypeDescription>]()
		var labelsHandedToPlainLevels = [SeamSignature.HoleType: [Step: Set<String>]]()
		var labelsHandedByCalledTypes = [SeamSignature.HoleType: [Step: Set<String>]]()
		var labelsTakenByEveryLevel = [SeamSignature.HoleType: [Step: Set<String>]]()
		var levelsWithPlace = [LeveledType: [SeamSignature.ScopeEnum.Key]]()
		var labelsHandedByEveryStep = [SeamSignature.ScopeEnum.Key: Set<String>]()
		var labelsHandedByRoot = [SeamSignature.ScopeEnum.Key: Set<String>]()
		var labelsHandedByLevel = [SeamSignature.ScopeEnum.Key: Set<String>]()
		var stepsBetweenLevels = [SeamSignature.HoleType: [SeamTypesWithLevel.Step]]()
		var work = 0
		var enumsByKey = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum](minimumCapacity: scopeEnums.count)
		for scopeEnum in scopeEnums where enumsByKey[scopeEnum.key] == nil {
			enumsByKey[scopeEnum.key] = scopeEnum
		}
		for scopeEnum in scopeEnums where scopeEnum.key.seamType == seamType {
			let type = scopeEnum.key.describedType ?? seamType
			if scopeEnum.key.isSendable {
				typesWithSendableLevel[scopeEnum.key.holeType, default: []].insert(type)
			} else {
				typesWithPlainLevel[scopeEnum.key.holeType, default: []].insert(type)
			}
		}
		for scopeEnum in scopeEnums where scopeEnum.key.seamType == seamType {
			let key = scopeEnum.key
			let type = key.describedType ?? seamType
			// A type with a level of each family is asked for its `Sendable` one by a place that a `@Sendable` function encloses.
			let answersForSendableLevel = key.isSendable || typesWithSendableLevel[key.holeType]?.contains(type) != true
			for enumCase in scopeEnum.cases {
				work += 1
				guard let held = Self.heldLevel(of: enumCase) else {
					if case .place = enumCase.kind, levelsWithPlace[LeveledType(holeType: key.holeType, type: type)]?.last != key {
						levelsWithPlace[LeveledType(holeType: key.holeType, type: type), default: []].append(key)
					}
					continue
				}
				if key.isSendable, key.describedType == nil, !held.key.isSendable, let heldType = held.key.describedType {
					typesWithPlainLevelHandedByRootsSendableLevel[key.holeType, default: []].insert(heldType)
				}
				let labelsHanded = Set((enumCase.values?.fields ?? []).map(\.property.label))
				work += labelsHanded.count
				if key.describedType == nil {
					labelsHandedByRoot[held.key] = labelsHandedByRoot[held.key]?.intersection(labelsHanded) ?? labelsHanded
				} else {
					labelsHandedByEveryStep[held.key] = labelsHandedByEveryStep[held.key]?.intersection(labelsHanded) ?? labelsHanded
				}
				if let property = enumCase.property, !held.key.isSendable || answersForSendableLevel {
					let place = Place(holeType: key.holeType, handing: held.key.isSendable ? .sendableLevel : .plainLevel)
					let stepInItsFunction = Step(type: type, property: property, fill: held.fill)
					let step = stepInItsFunction.inAnyFunction
					steps[place, default: []].insert(stepInItsFunction)
					stepsBetweenLevels[key.holeType, default: []].append(SeamTypesWithLevel.Step(source: type, target: held.key.describedType ?? held.key.seamType, takesNoValue: enumCase.values?.fields.isEmpty ?? true))
					if !held.key.isSendable {
						if !key.isSendable, stepsOfPlainLevels[key.holeType, default: []].insert(step).inserted {
							stepsOfPlainLevelsByType[LeveledType(holeType: key.holeType, type: type), default: []].append(step)
						}
						if !key.isSendable, stepInItsFunction.fill?.isSendable == true {
							stepsOfPlainLevelsIntoSendableFunctions[key.holeType, default: []].insert(stepInItsFunction)
						}
						labelsTakenByEveryLevel[key.holeType, default: [:]][step] = labelsTakenByEveryLevel[key.holeType]?[step]?.intersection(labelsHanded) ?? labelsHanded
						if !labelsHanded.isEmpty {
							labelsHandedToPlainLevels[key.holeType, default: [:]][step, default: []].formUnion(labelsHanded)
						}
						if case let .fill(innerKey, _?, _, _, _) = enumCase.kind {
							let labels = labelsHandedByLevel[innerKey] ?? SeamLabelsHandedToPlaces(from: [innerKey], enumsByKey: enumsByKey).labelsOfEveryPlace
							labelsHandedByLevel[innerKey] = labels
							labelsHandedByCalledTypes[key.holeType, default: [:]][step] = labelsHandedByCalledTypes[key.holeType]?[step]?.intersection(labels) ?? labels
						}
					}
					if let boundLater = enumCase.values?.labelsBoundLater.subtracting([property.label]), !boundLater.isEmpty {
						work += boundLater.count
						labelsBoundLater[place, default: [:]][step, default: []].formUnion(boundLater)
					}
				}
			}
		}
		// A `Sendable` level can lead to levels that aren’t, which are made where it is read.
		var toVisit = scopeEnums.filter { $0.key.seamType == seamType && $0.key.isSendable }.map(\.key)
		var keysReadInSendableFunctions = Set(toVisit)
		var levelsReadInSendableFunctions = [LeveledType: [SeamSignature.ScopeEnum.Key]]()
		var levelsByCase = [LevelCase: [SeamSignature.ScopeEnum.Key]]()
		var stepsToPlainLevels = [SeamSignature.HoleType: Set<Step>]()
		while let key = toVisit.popLast() {
			guard let scopeEnum = enumsByKey[key] else { continue }
			let type = key.describedType ?? key.seamType
			levelsReadInSendableFunctions[LeveledType(holeType: key.holeType, type: type), default: []].append(key)
			for enumCase in scopeEnum.cases {
				work += 1
				let property = Self.property(of: enumCase, isOwnCase: key.seamType == seamType)
				if let held = Self.heldLevel(of: enumCase), let property, !held.key.isSendable {
					stepsToPlainLevels[key.holeType, default: []].insert(Step(type: type, property: property, fill: held.fill))
				}
				let heldKeys = Self.heldKeys(of: enumCase)
				if let property {
					levelsByCase[LevelCase(level: key, property: property), default: []] += heldKeys
				}
				toVisit += heldKeys.filter { keysReadInSendableFunctions.insert($0).inserted }
			}
		}
		GenerationWork.record(work, by: .findingValuesMadeAnew)
		self.seamType = seamType
		self.scopeEnums = scopeEnums
		self.world = world
		self.levelsReadInSendableFunctions = levelsReadInSendableFunctions
		self.levelsByCase = levelsByCase
		stepsToPlainLevelsInSendableFunctions = stepsToPlainLevels
		self.steps = steps
		self.stepsBetweenLevels = stepsBetweenLevels
		self.stepsOfPlainLevels = stepsOfPlainLevels
		self.stepsOfPlainLevelsByType = stepsOfPlainLevelsByType
		self.stepsOfPlainLevelsIntoSendableFunctions = stepsOfPlainLevelsIntoSendableFunctions
		self.typesWithPlainLevelHandedByRootsSendableLevel = typesWithPlainLevelHandedByRootsSendableLevel
		self.labelsHandedToPlainLevels = labelsHandedToPlainLevels
		self.labelsHandedByCalledTypes = labelsHandedByCalledTypes
		self.labelsTakenByEveryLevel = labelsTakenByEveryLevel
		self.labelsBoundLater = labelsBoundLater
		self.levelsWithPlace = levelsWithPlace
		self.labelsHandedByEveryStep = labelsHandedByEveryStep
		self.labelsHandedByRoot = labelsHandedByRoot
		self.typesWithSendableLevel = typesWithSendableLevel
		self.typesWithPlainLevel = typesWithPlainLevel
		var firstPlaceByWays = [WaysToPlace: SeamSignature.HoleType]()
		var placesWithSameWays = [SeamSignature.HoleType: SeamSignature.HoleType]()
		var firstPlaces = [SeamSignature.HoleType]()
		for scopeEnum in scopeEnums where scopeEnum.key.seamType == seamType && placesWithSameWays[scopeEnum.key.holeType] == nil {
			let holeType = scopeEnum.key.holeType
			let ways = WaysToPlace(
				typesWithSendableLevel: typesWithSendableLevel[holeType, default: []],
				typesWithPlainLevel: typesWithPlainLevel[holeType, default: []],
				stepsToSendableLevels: steps[Place(holeType: holeType, handing: .sendableLevel), default: []],
				stepsToPlainLevels: steps[Place(holeType: holeType, handing: .plainLevel), default: []],
				stepsOfPlainLevels: stepsOfPlainLevels[holeType, default: []],
				stepsToPlainLevelsInSendableFunctions: stepsToPlainLevels[holeType, default: []],
				labelsHandedToPlainLevels: labelsHandedToPlainLevels[holeType, default: [:]],
				labelsHandedByCalledTypes: labelsHandedByCalledTypes[holeType, default: [:]],
				labelsTakenByEveryLevel: labelsTakenByEveryLevel[holeType, default: [:]],
			)
			let first = firstPlaceByWays[ways] ?? holeType
			if firstPlaceByWays.updateValue(first, forKey: ways) == nil {
				firstPlaces.append(first)
			}
			placesWithSameWays[holeType] = first
		}
		firstPlaceWithSameWays = placesWithSameWays
		self.firstPlaces = firstPlaces
	}

	/// What the types of the seam's tree have on the way to a kind of place, whichever kind it is. Many kinds of place mostly share
	/// it, as those that one type declares do.
	private struct WaysToPlace: Hashable {
		let typesWithSendableLevel: Set<TypeDescription>
		let typesWithPlainLevel: Set<TypeDescription>
		let stepsToSendableLevels: Set<Step>
		let stepsToPlainLevels: Set<Step>
		let stepsOfPlainLevels: Set<Step>
		let stepsToPlainLevelsInSendableFunctions: Set<Step>
		let labelsHandedToPlainLevels: [Step: Set<String>]
		let labelsHandedByCalledTypes: [Step: Set<String>]
		let labelsTakenByEveryLevel: [Step: Set<String>]
	}

	/// The first of the kinds of place, in the order of the seam's scope enums, to which the same steps lead with the same labels
	/// as to `holeType`. What a loop hands on or loses on the way to a place is worked out once for all of them.
	func firstPlace(withSameWaysAs holeType: SeamSignature.HoleType) -> SeamSignature.HoleType {
		firstPlaceWithSameWays[holeType] ?? holeType
	}

	/// The first of each group of kinds of place that the same steps lead to, in the order of the seam's scope enums.
	let firstPlaces: [SeamSignature.HoleType]

	/// Whether a `@Sendable` function of the seam's can be handed a level.
	var hasLevelReadInSendableFunction: Bool {
		!levelsReadInSendableFunctions.isEmpty
	}

	/// The types that have a level that leads to a place of `holeType`.
	func typesHoldingLevel(leadingTo holeType: SeamSignature.HoleType) -> Set<TypeDescription> {
		typesWithPlainLevel[holeType, default: []].union(typesWithSendableLevel[holeType, default: []])
	}

	/// Whether `type` has a level that leads to a place of `holeType`.
	func hasLevel(_ type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		typesWithPlainLevel[holeType]?.contains(type) == true || typesWithSendableLevel[holeType]?.contains(type) == true
	}

	/// The property that `enumCase` is for: of a called library type’s cases, only that of a place, which its sites name. The
	/// library type’s other cases name none where they were read from a file, and its own module has to get the same answer.
	private static func property(of enumCase: SeamSignature.ScopeEnum.Case, isOwnCase: Bool) -> Property? {
		if isOwnCase {
			enumCase.property
		} else {
			enumCase.placeSites.first?.path.last
		}
	}

	/// The levels that `enumCase` holds.
	fileprivate static func heldKeys(of enumCase: SeamSignature.ScopeEnum.Case) -> [SeamSignature.ScopeEnum.Key] {
		switch enumCase.kind {
		case .place: []
		case let .fill(innerKey, _, heldKey, _, _): [innerKey, heldKey]
		case let .nested(heldKey, _, _): [heldKey]
		case let .inner(innerKey, _, _): [innerKey]
		}
	}

	/// The level of the type that the property of `enumCase` builds, or of the type that fills the place of what it calls.
	fileprivate static func heldLevel(of enumCase: SeamSignature.ScopeEnum.Case) -> (key: SeamSignature.ScopeEnum.Key, fill: Fill?)? {
		switch enumCase.kind {
		case let .fill(innerKey, _, heldKey, _, _):
			(heldKey, Fill(calledType: innerKey.seamType, holeType: innerKey.holeType, isSendable: innerKey.isSendable, filledType: heldKey.describedType ?? heldKey.seamType))
		case let .nested(heldKey, _, _):
			(heldKey, nil)
		case .place, .inner:
			nil
		}
	}

	/// The steps for which the type that takes them has a level that leads to `place` from `type`, which the steps build. Where
	/// `type` has levels of one family alone, its functions take one of these in and out of `@Sendable` functions: a `Sendable`
	/// level can lead to one that isn’t, and one that isn’t to a `Sendable` one.
	func steps(to type: TypeDescription, leadingTo place: Place) -> Set<Step> {
		let hasSendableLevel = typesWithSendableLevel[place.holeType]?.contains(type) == true
		let hasPlainLevel = typesWithPlainLevel[place.holeType]?.contains(type) == true
		let handing = if hasSendableLevel != hasPlainLevel {
			hasSendableLevel ? SeamLoopsThroughFills.Handing.sendableLevel : .plainLevel
		} else {
			place.handing
		}
		return steps[Place(holeType: place.holeType, handing: handing), default: []]
	}

	/// The types of the seam's tree that can have a level leading to a place of `holeType`. It goes through the steps to such a
	/// place once.
	func typesWithLevel(leadingTo holeType: SeamSignature.HoleType) -> SeamTypesWithLevel {
		SeamTypesWithLevel(steps: stepsBetweenLevels[holeType, default: []])
	}

	/// The labels that the type taking each step binds only after what the step builds, so that the level it hands on for `place`
	/// lacks them: none for a step whose level holds all that the type binds.
	func labelsBoundLater(leadingTo place: Place) -> [Step: Set<String>] {
		labelsBoundLater[place, default: [:]]
	}

	/// The steps for which the type that takes them has a level, inside a `@Sendable` function, that leads to one of `type` that
	/// isn’t `Sendable`, or `nil` where a `Sendable` level of `type` leads on through `property` too. Where only the others do,
	/// a `Sendable` level of an earlier round says nothing about what `property` builds.
	func stepsToPlainLevelsInSendableFunctions(to type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, through property: Property) -> Set<Step>? {
		let levels = levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: type), default: []].filter { levelsByCase[LevelCase(level: $0, property: property)] != nil }
		return if levels.isEmpty || levels.contains(where: \.isSendable) {
			nil
		} else {
			stepsToPlainLevelsInSendableFunctions[holeType, default: []]
		}
	}

	/// The levels that a `@Sendable` function can be handed of the type that declares `place`, and that have a case for it.
	func levelsReadInSendableFunctions(holding place: DeclaredPlace) -> Set<SeamSignature.ScopeEnum.Key> {
		Set(levelsReadInSendableFunctions[LeveledType(holeType: place.holeType, type: place.ownerType), default: []].filter { levelsByCase[LevelCase(level: $0, property: place.property)] != nil })
	}

	/// The levels that a `@Sendable` function can be handed of the library type `calledType`, whose call passes up a place of
	/// `holeType`.
	func levelsReadInSendableFunctions(ofCalled calledType: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Set<SeamSignature.ScopeEnum.Key> {
		Set(levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: calledType), default: []])
	}

	/// The levels that a `@Sendable` function can be handed of `type`, and whose case for `property` holds one of `levels`.
	func levelsReadInSendableFunctions(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, through property: Property, holding levels: Set<SeamSignature.ScopeEnum.Key>) -> Set<SeamSignature.ScopeEnum.Key> {
		guard !levels.isEmpty else { return [] }
		return Set(levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: type), default: []].filter {
			levelsByCase[LevelCase(level: $0, property: property), default: []].contains(where: levels.contains)
		})
	}

	/// The levels of a type that a `@Sendable` function can hand it where a step builds it again.
	struct LevelsHandedOn: Hashable {
		/// Those that the case for the step holds, in the levels of the type that takes it, and the `Sendable` ones of an earlier
		/// round.
		let held: Set<SeamSignature.ScopeEnum.Key>
		/// Where that case holds none that isn’t `Sendable`, those that a `Sendable` level leads to: the loop hands on a function
		/// that makes one from what it was opened with, which knows nothing that is bound outside the loop.
		let madeAnew: Set<SeamSignature.ScopeEnum.Key>
	}

	/// The levels of `type` that a `@Sendable` function can hand it where `step` builds it again.
	func levelsHandedInSendableFunctions(to type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, by step: Step) -> LevelsHandedOn {
		var levels = Set(levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: type), default: []].filter(\.isSendable))
		for level in levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: step.type), default: []] {
			levels.formUnion(levelsByCase[LevelCase(level: level, property: step.property), default: []].filter { ($0.describedType ?? $0.seamType) == type })
		}
		return LevelsHandedOn(
			held: levels,
			madeAnew: levels.contains { !$0.isSendable } ? [] : Set(levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: type), default: []]).subtracting(levels),
		)
	}

	/// Whether a function that builds `type` for `step` with a level made anew finds one: a `Sendable` level of the type taking the
	/// step holds it, `type` has no level that isn’t `Sendable`, or the seam’s root can make it with no value at hand.
	/// - Parameter levelsMakingIt: What `SeamLevelsMadeAnew.levelsMakingPlainLevel(of:leadingTo:)` answers, asked for only where
	///   the levels at hand don’t tell.
	func canMakeLevelAnew(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, at step: Step, levelsMakingIt: () -> Set<SeamSignature.ScopeEnum.Key>) -> Bool {
		!hasPlainLevel(type, leadingTo: holeType)
			|| levelsHandedInSendableFunctions(to: type, leadingTo: holeType, by: step).held.contains { !$0.isSendable }
			|| levelsMakingIt().contains(SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: true, describedType: nil))
	}

	/// Whether a `Sendable` level of the type taking `step` holds, for what the step builds, the level of `type` that isn’t
	/// `Sendable`, or one of `levelsMakingIt`, so that a `@Sendable` function, which captures that `Sendable` level, finds the way
	/// on to the place. For one kind of place a type has at most two levels, a `Sendable` one and another, for each library type
	/// whose tree holds it. Where `type` has no plain level, any level leads on.
	/// - Parameter levelsMakingIt: What `SeamLevelsMadeAnew.levelsMakingPlainLevel(of:leadingTo:)` answers, asked for only where
	///   the levels at hand don’t tell.
	func hasSendableLevel(for step: Step, to type: TypeDescription, leadingTo holeType: SeamSignature.HoleType, levelsMakingIt: () -> Set<SeamSignature.ScopeEnum.Key>) -> Bool {
		let levelsHeld = levelsReadInSendableFunctions[LeveledType(holeType: holeType, type: step.type), default: []].compactMap { level in
			level.isSendable ? levelsByCase[LevelCase(level: level, property: step.property)] : nil
		}
		return if levelsHeld.isEmpty || !hasPlainLevel(type, leadingTo: holeType) {
			!levelsHeld.isEmpty
		} else {
			levelsHeld.joined().contains { $0.seamType == seamType && !$0.isSendable }
				|| !levelsMakingIt().isDisjoint(with: levelsHeld.joined())
		}
	}

	/// Whether `type` has a level that isn’t `Sendable`, which a `@Sendable` function can capture none of.
	func hasPlainLevel(_ type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		typesWithPlainLevel[holeType]?.contains(type) == true
	}

	/// Whether the plain level of the type taking `step` has a case for it, so that what the step builds is handed a level that
	/// knows what this type binds.
	func hasPlainLevel(for step: Step, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		stepsOfPlainLevels[holeType]?.contains(step.inAnyFunction) == true
	}

	/// The steps that `type` takes for which its plain level has a case, in the order of the cases, whichever function of a called
	/// library type builds the place (`Step.inAnyFunction`).
	func stepsOfPlainLevel(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> [Step] {
		stepsOfPlainLevelsByType[LeveledType(holeType: holeType, type: type), default: []]
	}

	/// Whether the plain level of the type taking `step` has a case for a place that the called library type builds in a `@Sendable`
	/// function, and later rounds get that level. What the case hands on is `Sendable`, so the function captures it, with all that
	/// the type’s level knows.
	///
	/// A type that has a `Sendable` level too gets that one in each later round, since what the `@Sendable` function builds reads it
	/// from outside, where it was made before the types of the round. Only where the root’s own `Sendable` level hands on the type’s
	/// plain one, as for a `Sendable` builder of the type that the root holds, does every `@Sendable` function that builds the type
	/// read that. With such a builder further in, which level the function reads follows the order of the root’s properties.
	func handsLevelToSendableFunction(at step: Step, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		stepsOfPlainLevelsIntoSendableFunctions[holeType]?.contains(step) == true
			&& (typesWithSendableLevel[holeType]?.contains(step.type) != true || typesWithPlainLevelHandedByRootsSendableLevel[holeType]?.contains(step.type) == true)
	}

	/// Whether the plain level that the type taking `step` hands on for it holds the value that the type’s function has of `label`:
	/// one that the type binds itself, which its own plain level hands on, any that the level takes for the step, or what the
	/// library type that the step calls hands its place.
	func holdsLabel(_ label: String, handedOnAt step: Step, isBoundByType: Bool, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		isBoundByType && hasPlainLevel(for: step, leadingTo: holeType)
			|| labelsHandedToPlainLevels[holeType]?[step.inAnyFunction]?.contains(label) == true
			|| labelsHandedByCalledType(at: step, leadingTo: holeType).contains(label)
	}

	/// Whether the plain level that a `@Sendable` function makes anew for `step` holds a value of `label`: one that each level of
	/// the type taking the step takes for it, or that the library type which the step calls hands its place. What the type binds
	/// itself is outside that function.
	func holdsLabel(_ label: String, madeAnewAt step: Step, leadingTo holeType: SeamSignature.HoleType) -> Bool {
		labelsTakenByEveryLevel[holeType]?[step.inAnyFunction]?.contains(label) == true
			|| labelsHandedByCalledType(at: step, leadingTo: holeType).contains(label)
	}

	/// The labels of the values that the library type which `step` calls hands what fills its place there.
	private func labelsHandedByCalledType(at step: Step, leadingTo holeType: SeamSignature.HoleType) -> Set<String> {
		labelsHandedByCalledTypes[holeType]?[step.inAnyFunction] ?? []
	}

	/// Whether every level of `type` with a place takes the value of `label` that `declaringType` binds, where a type of the tree
	/// makes it. The seam’s own type leads there past no other, so its step takes the value only where it binds it itself.
	func isHandedToEveryLevel(_ label: String, boundBy declaringType: TypeDescription, of type: TypeDescription, withPlaceOf holeType: SeamSignature.HoleType) -> Bool {
		guard let levels = levelsWithPlace[LeveledType(holeType: holeType, type: type)] else { return false }
		return levels.allSatisfy { level in
			labelsHandedByEveryStep[level]?.contains(label) == true
				&& (declaringType != seamType || labelsHandedByRoot[level]?.contains(label) != false)
		}
	}

	private let levelsWithPlace: [LeveledType: [SeamSignature.ScopeEnum.Key]]
	/// The labels of the values that each level takes at every step that makes it from another type’s level.
	private let labelsHandedByEveryStep: [SeamSignature.ScopeEnum.Key: Set<String>]
	/// The labels of the values that each level takes at every step that makes it from the root’s level.
	private let labelsHandedByRoot: [SeamSignature.ScopeEnum.Key: Set<String>]
	private let stepsOfPlainLevels: [SeamSignature.HoleType: Set<Step>]
	private let stepsOfPlainLevelsByType: [LeveledType: [Step]]
	/// What `handsLevelToSendableFunction(at:leadingTo:)` answers.
	private let stepsOfPlainLevelsIntoSendableFunctions: [SeamSignature.HoleType: Set<Step>]
	/// The types whose plain level the root’s own `Sendable` level hands on, by the hole type of the places it leads to.
	private let typesWithPlainLevelHandedByRootsSendableLevel: [SeamSignature.HoleType: Set<TypeDescription>]
	/// The labels of the values that a level takes where it leads to a plain one, by the step that it does so for.
	private let labelsHandedToPlainLevels: [SeamSignature.HoleType: [Step: Set<String>]]
	/// Of `labelsHandedToPlainLevels`, those that each level of the type takes for the step.
	private let labelsTakenByEveryLevel: [SeamSignature.HoleType: [Step: Set<String>]]
	/// What `labelsHandedByCalledType(at:leadingTo:)` answers.
	private let labelsHandedByCalledTypes: [SeamSignature.HoleType: [Step: Set<String>]]
	fileprivate let seamType: TypeDescription
	/// The cases that hold each level.
	fileprivate let scopeEnums: [SeamSignature.ScopeEnum]
	fileprivate let world: TypeFactsGraph
	private let steps: [Place: Set<Step>]
	/// The types whose levels lead to one another, in the order of the seam's scope enums.
	private let stepsBetweenLevels: [SeamSignature.HoleType: [SeamTypesWithLevel.Step]]
	private let labelsBoundLater: [Place: [Step: Set<String>]]
	/// The levels that a `@Sendable` function can be handed, the `Sendable` ones and those that these lead to, by the type whose
	/// they are.
	private let levelsReadInSendableFunctions: [LeveledType: [SeamSignature.ScopeEnum.Key]]
	/// What each case of those levels holds: nothing where the case is a place.
	private let levelsByCase: [LevelCase: [SeamSignature.ScopeEnum.Key]]
	/// The steps for which one of those levels leads to one that isn’t `Sendable`.
	private let stepsToPlainLevelsInSendableFunctions: [SeamSignature.HoleType: Set<Step>]
	private let firstPlaceWithSameWays: [SeamSignature.HoleType: SeamSignature.HoleType]
	private let typesWithSendableLevel: [SeamSignature.HoleType: Set<TypeDescription>]
	private let typesWithPlainLevel: [SeamSignature.HoleType: Set<TypeDescription>]
}

/// From which levels of a library type's tree another level can be made with no value at hand. Only a loop that hands a level on
/// past what binds a value asks for it, so it is read off the cases then, once for the tree.
struct SeamLevelsMadeAnew {
	/// Each case is read once.
	init(among levels: SeamLevelsOfSteps) {
		let seamType = levels.seamType
		var work = 0
		// Which values a level takes depends on the order of the type's properties, which decides nothing here: each case counts
		// with every value that it takes in some order.
		var siblings = SiblingsByType(in: levels.world)
		var casesHolding = [SeamSignature.ScopeEnum.Key: [HoldingCase]]()
		var labelsTakenBySteps = [SeamSignature.HoleType: [SeamLevelsOfSteps.Step: Set<String>]]()
		var keysRead = Set<SeamSignature.ScopeEnum.Key>()
		for scopeEnum in levels.scopeEnums where keysRead.insert(scopeEnum.key).inserted {
			let key = scopeEnum.key
			for enumCase in scopeEnum.cases {
				let labelsTaken = siblings.labelsTaken(by: enumCase, of: key, in: seamType)
				work += 1 + labelsTaken.count
				for held in SeamLevelsOfSteps.heldKeys(of: enumCase) {
					casesHolding[held, default: []].append(HoldingCase(level: key, labelsTaken: labelsTaken))
				}
				if key.seamType == seamType, !key.isSendable, let held = SeamLevelsOfSteps.heldLevel(of: enumCase), let property = enumCase.property, !held.key.isSendable {
					labelsTakenBySteps[key.holeType, default: [:]][SeamLevelsOfSteps.Step(type: key.describedType ?? seamType, property: property, fill: held.fill).inAnyFunction, default: []].formUnion(labelsTaken)
				}
			}
		}
		work += siblings.steps
		GenerationWork.record(work, by: .findingValuesMadeAnew)
		self.seamType = seamType
		self.casesHolding = casesHolding
		self.labelsTakenBySteps = labelsTakenBySteps
	}

	/// The levels from which the one of `type` that isn’t `Sendable` can be read with no value at hand, that level among them.
	/// The order in which a type declares its properties doesn’t count: a level is among them only if its type leads on so in
	/// every order.
	func levelsMakingPlainLevel(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Set<SeamSignature.ScopeEnum.Key> {
		var toVisit = [SeamSignature.ScopeEnum.Key(seamType: seamType, holeType: holeType, isSendable: false, describedType: type)]
		var levels = Set(toVisit)
		// The values that a type can have built before any of its properties that lead on: one of these is enough for an order in
		// which each of the properties takes a value.
		var labelsTakenByEveryCase = [SeamSignature.ScopeEnum.Key: Set<String>]()
		var steps = 0
		while let level = toVisit.popLast() {
			steps += 1
			for holding in casesHolding[level, default: []] where !levels.contains(holding.level) {
				steps += 1 + holding.labelsTaken.count
				let labels = labelsTakenByEveryCase[holding.level]?.intersection(holding.labelsTaken) ?? holding.labelsTaken
				labelsTakenByEveryCase[holding.level] = labels
				if labels.isEmpty {
					levels.insert(holding.level)
					toVisit.append(holding.level)
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesMadeAnew)
		return levels
	}

	/// The types from whose own levels the one of `type` that isn’t `Sendable` can be read with no value at hand, that type among
	/// them, or `nil` where the seam’s root is one of them. A type between the root and a loop that is none of these makes the
	/// level instead, and leaves out the values that its members take.
	func typesReadingPlainLevel(of type: TypeDescription, leadingTo holeType: SeamSignature.HoleType) -> Set<TypeDescription>? {
		let levels = levelsMakingPlainLevel(of: type, leadingTo: holeType).filter { $0.seamType == seamType }
		return levels.contains { $0.describedType == nil } ? nil : Set(levels.compactMap(\.describedType))
	}

	/// The labels of the values that the plain level of the type taking `step` takes in some order of the type’s properties, where
	/// it leads to the plain one of what the step builds.
	func labelsTakenInSomeOrder(at step: SeamLevelsOfSteps.Step, leadingTo holeType: SeamSignature.HoleType) -> Set<String> {
		labelsTakenBySteps[holeType]?[step.inAnyFunction] ?? []
	}

	/// A case that holds a level, with the labels of the values that it takes in some order of its type's properties.
	private struct HoldingCase {
		let level: SeamSignature.ScopeEnum.Key
		let labelsTaken: Set<String>
	}

	private let seamType: TypeDescription
	private let casesHolding: [SeamSignature.ScopeEnum.Key: [HoldingCase]]
	private let labelsTakenBySteps: [SeamSignature.HoleType: [SeamLevelsOfSteps.Step: Set<String>]]

	/// Which of the properties that a type of the seam's tree binds can be bound before which others.
	private struct SiblingsByType {
		init(in world: TypeFactsGraph) {
			self.world = world
			for (declaration, node) in world.graph.nodes.enumerated() where node.key.leaf == .none && node.scope.seamCall == nil && node.scope.publicMockCall == nil {
				let type = node.scope.instantiable.concreteInstantiable
				if declarationByType[type] == nil {
					declarationByType[type] = DeclarationID(declaration)
				}
			}
			steps = world.graph.nodes.count
		}

		/// How many declarations and labels were read.
		private(set) var steps: Int

		/// The labels of the values that `enumCase` takes in some order of the properties of the type that `level` describes: those that
		/// it takes, and every other property that the type binds, unless building it reads what the case is for. Of a called library
		/// type’s levels, only the values in the order that its module declares are known.
		mutating func labelsTaken(by enumCase: SeamSignature.ScopeEnum.Case, of level: SeamSignature.ScopeEnum.Key, in seamType: TypeDescription) -> Set<String> {
			guard let fields = enumCase.values?.fields else { return [] }
			let labels = Set(fields.map(\.property.label))
			let takesSiblings = switch enumCase.kind {
			case .place, .inner: false
			case .fill, .nested: level.seamType == seamType && !level.isSendable
			}
			guard takesSiblings, let property = enumCase.property else { return labels }
			let siblings = siblings(of: level.describedType ?? seamType)
			return labels.union(siblings.labels).subtracting(siblings.labelsReading(property.label, steps: &steps))
		}

		private struct Siblings {
			let labels: Set<String>
			/// The labels of the properties whose trees read each label.
			let readersByLabel: [String: [String]]

			/// `label` and those that can only be bound after it.
			func labelsReading(_ label: String, steps: inout Int) -> Set<String> {
				var labels: Set = [label]
				var toVisit = [label]
				while let label = toVisit.popLast() {
					let readers = readersByLabel[label, default: []]
					steps += readers.count
					toVisit += readers.filter { labels.insert($0).inserted }
				}
				return labels
			}
		}

		private let world: TypeFactsGraph
		private var declarationByType = [TypeDescription: DeclarationID]()
		private var siblingsByType = [TypeDescription: Siblings]()

		private mutating func siblings(of type: TypeDescription) -> Siblings {
			if let known = siblingsByType[type] {
				return known
			} else {
				var labels = Set<String>()
				var readersByLabel = [String: [String]]()
				if let declaration = declarationByType[type] {
					labels = Set(world.graph.nodes[Int(declaration)].scope.instantiable.dependencies.filter(SeamAssembledPlaces.isBoundByItsScope).map(\.property.label))
					for target in world.edges(from: declaration) {
						let node = world.graph.nodes[Int(target)]
						guard !node.key.isFill, let property = node.property else { continue }
						let labelsRead = world.labels(of: target)
						steps += 1 + labelsRead.count
						for labelRead in labelsRead {
							let label = world.labelTexts[Int(labelRead)]
							guard labels.contains(label), label != property.label else { continue }
							readersByLabel[label, default: []].append(property.label)
						}
					}
				}
				let siblings = Siblings(labels: labels, readersByLabel: readersByLabel)
				siblingsByType[type] = siblings
				return siblings
			}
		}
	}
}
