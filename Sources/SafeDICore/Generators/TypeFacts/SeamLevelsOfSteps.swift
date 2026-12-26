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
	/// Each case is read once.
	init(scopeEnums: [SeamSignature.ScopeEnum], of seamType: TypeDescription) {
		var steps = [Place: Set<Step>]()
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
				let held: (key: SeamSignature.ScopeEnum.Key, fill: Fill?)? = switch enumCase.kind {
				case let .fill(innerKey, _, heldKey, _, _):
					(heldKey, Fill(calledType: innerKey.seamType, holeType: innerKey.holeType, filledType: heldKey.describedType ?? heldKey.seamType))
				case let .nested(heldKey, _, _):
					(heldKey, nil)
				case .place, .inner:
					nil
				}
				if let held, let property = enumCase.property, !held.key.isSendable || answersForSendableLevel {
					steps[Place(holeType: key.holeType, handing: held.key.isSendable ? .sendableLevel : .plainLevel), default: []].insert(Step(type: type, property: property, fill: held.fill))
				}
			}
		}
		GenerationWork.record(work, by: .findingValuesMadeAnew)
		self.steps = steps
		self.holeTypesByType = holeTypesByType
		self.typesWithSendableLevel = typesWithSendableLevel
		self.typesWithPlainLevel = typesWithPlainLevel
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

	private let steps: [Place: Set<Step>]
	private let holeTypesByType: [TypeDescription: [SeamSignature.HoleType]]
	private let typesWithSendableLevel: [SeamSignature.HoleType: Set<TypeDescription>]
	private let typesWithPlainLevel: [SeamSignature.HoleType: Set<TypeDescription>]
}
