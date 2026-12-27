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
	}

	struct Fill: Hashable {
		let calledType: TypeDescription
		let holeType: SeamSignature.HoleType
		let filledType: TypeDescription
	}

	/// - Parameter scopeEnums: The enums of the builders that the seam takes, its called library types' among them.
	///
	/// Each case is read twice at most.
	init(scopeEnums: [SeamSignature.ScopeEnum], of seamType: TypeDescription) {
		var steps = [Place: Set<Step>]()
		var labelsBoundLater = [Place: [Step: Set<String>]]()
		var typesWithSendableLevel = [SeamSignature.HoleType: Set<TypeDescription>]()
		var typesWithPlainLevel = [SeamSignature.HoleType: Set<TypeDescription>]()
		var holeTypesByType = [TypeDescription: [SeamSignature.HoleType]]()
		var work = 0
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
			if holeTypesByType[type]?.contains(key.holeType) != true {
				holeTypesByType[type, default: []].append(key.holeType)
			}
			// A type with a level of each family is asked for its `Sendable` one by a place that a `@Sendable` function encloses.
			let answersForSendableLevel = key.isSendable || typesWithSendableLevel[key.holeType]?.contains(type) != true
			for enumCase in scopeEnum.cases {
				work += 1
				if let held = Self.heldLevel(of: enumCase), let property = enumCase.property, !held.key.isSendable || answersForSendableLevel {
					let place = Place(holeType: key.holeType, handing: held.key.isSendable ? .sendableLevel : .plainLevel)
					let step = Step(type: type, property: property, fill: held.fill)
					steps[place, default: []].insert(step)
					if let boundLater = enumCase.values?.labelsBoundLater.subtracting([property.label]), !boundLater.isEmpty {
						work += boundLater.count
						labelsBoundLater[place, default: [:]][step, default: []].formUnion(boundLater)
					}
				}
			}
		}
		// A `Sendable` level can lead to levels that aren’t, which are made where it is read.
		var enumsByKey = [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum](minimumCapacity: scopeEnums.count)
		for scopeEnum in scopeEnums where enumsByKey[scopeEnum.key] == nil {
			enumsByKey[scopeEnum.key] = scopeEnum
		}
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
				let heldKeys: [SeamSignature.ScopeEnum.Key] = switch enumCase.kind {
				case .place: []
				case let .fill(innerKey, _, heldKey, _, _): [innerKey, heldKey]
				case let .nested(heldKey, _, _): [heldKey]
				case let .inner(innerKey, _, _): [innerKey]
				}
				if let property {
					levelsByCase[LevelCase(level: key, property: property), default: []] += heldKeys
				}
				toVisit += heldKeys.filter { keysReadInSendableFunctions.insert($0).inserted }
			}
		}
		GenerationWork.record(work, by: .findingValuesMadeAnew)
		self.levelsReadInSendableFunctions = levelsReadInSendableFunctions
		self.levelsByCase = levelsByCase
		stepsToPlainLevelsInSendableFunctions = stepsToPlainLevels
		self.steps = steps
		self.labelsBoundLater = labelsBoundLater
		self.holeTypesByType = holeTypesByType
		self.typesWithSendableLevel = typesWithSendableLevel
		self.typesWithPlainLevel = typesWithPlainLevel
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

	/// The level of the type that the property of `enumCase` builds, or of the type that fills the place of what it calls.
	private static func heldLevel(of enumCase: SeamSignature.ScopeEnum.Case) -> (key: SeamSignature.ScopeEnum.Key, fill: Fill?)? {
		switch enumCase.kind {
		case let .fill(innerKey, _, heldKey, _, _):
			(heldKey, Fill(calledType: innerKey.seamType, holeType: innerKey.holeType, filledType: heldKey.describedType ?? heldKey.seamType))
		case let .nested(heldKey, _, _):
			(heldKey, nil)
		case .place, .inner:
			nil
		}
	}

	/// The places that the levels of `type` lead to, in the order of the seam's scope enums.
	func holeTypes(ofLevelsOf type: TypeDescription) -> [SeamSignature.HoleType] {
		holeTypesByType[type, default: []]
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

	private let steps: [Place: Set<Step>]
	private let labelsBoundLater: [Place: [Step: Set<String>]]
	/// The levels that a `@Sendable` function can be handed, the `Sendable` ones and those that these lead to, by the type whose
	/// they are.
	private let levelsReadInSendableFunctions: [LeveledType: [SeamSignature.ScopeEnum.Key]]
	/// What each case of those levels holds: nothing where the case is a place.
	private let levelsByCase: [LevelCase: [SeamSignature.ScopeEnum.Key]]
	/// The steps for which one of those levels leads to one that isn’t `Sendable`.
	private let stepsToPlainLevelsInSendableFunctions: [SeamSignature.HoleType: Set<Step>]
	private let holeTypesByType: [TypeDescription: [SeamSignature.HoleType]]
	private let typesWithSendableLevel: [SeamSignature.HoleType: Set<TypeDescription>]
	private let typesWithPlainLevel: [SeamSignature.HoleType: Set<TypeDescription>]
}
