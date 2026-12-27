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
import SwiftParser
import SwiftSyntax

extension ScopeGenerator.FillDispatcher {
	/// The levels of the seams a called seam calls on the way to a filled place, one for each enum however many ways lead
	/// through it. A way that enters such a level comes out at its places, to go on at the level of the type that fills
	/// them, so what every way through a level does to what it's handed is found for the level, from the levels its cases
	/// lead to, and holds wherever a way enters it.
	struct CarriedLevels: Sendable {
		/// - Parameters:
		///   - entered: The enums that the call's own cases lead into, in the order of the call's dispatchers.
		///   - enumsByKey: The enums of the call's builders.
		init(entered: [SeamSignature.ScopeEnum.Key], enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]) {
			var levels = [Level]()
			var visited = Set<SeamSignature.ScopeEnum.Key>()
			// Each level after those it leads to, but for a loop's: one pass over the levels then finds what the next reads.
			var stack = entered.reversed().map { (key: $0, level: Level?.none) }
			while let (key, finishedLevel) = stack.popLast() {
				if let finishedLevel {
					levels.append(finishedLevel)
				} else if visited.insert(key).inserted, let scopeEnum = enumsByKey[key] {
					let steps = scopeEnum.cases.compactMap { enumCase -> Step? in
						let ways: [SeamSignature.ScopeEnum.Key]
						switch enumCase.kind {
						case .place:
							ways = []
						case let .nested(heldKey, _, _),
						     let .inner(heldKey, _, _):
							ways = [heldKey]
						case let .fill(innerKey, innerEnumType, fillLevelKey, _, _):
							// A fill that leads to no place ends the way.
							guard innerEnumType != nil else { return nil }
							ways = [innerKey, fillLevelKey]
						}
						guard ways.allSatisfy({ enumsByKey[$0] != nil }) else { return nil }
						return Step(fields: enumCase.values?.fields ?? [], levelKeys: ways)
					}
					stack.append((key, Level(key: key, steps: steps)))
					stack += steps.reversed().flatMap { $0.levelKeys.reversed().map { (key: $0, level: nil) } }
				}
			}
			self.levels = levels
			labelsOfDeferredParameters = Set(levels.flatMap(\.steps).flatMap(\.fields).filter(\.isDeferredParameter).map(\.property.label))
			keysThatLeadToPlaces = Self.keysThatLeadToPlaces(among: levels, passingSendableLevel: nil)
			keysThatLeadToPlacesPastSendableLevel = Self.keysThatLeadToPlaces(among: levels, passingSendableLevel: keysThatLeadToPlaces)
		}

		/// A case of a level that leads on: what it carries, and the levels a way through it passes one after the other
		/// before it comes to the end of the case's level: none for a place.
		private struct Step {
			let fields: [SeamSignature.Hole.Field]
			let levelKeys: [SeamSignature.ScopeEnum.Key]
		}

		private struct Level {
			let key: SeamSignature.ScopeEnum.Key
			let steps: [Step]
		}

		private let levels: [Level]
		/// The labels some level carries from a deferred parameter.
		let labelsOfDeferredParameters: Set<String>
		/// The levels some way through which ends at a place.
		private let keysThatLeadToPlaces: Set<SeamSignature.ScopeEnum.Key>
		/// The levels some way through which ends at a place and passes a level of the `@Sendable` family, itself included.
		let keysThatLeadToPlacesPastSendableLevel: Set<SeamSignature.ScopeEnum.Key>

		/// The levels some way through which ends at a place.
		/// - Parameter passingSendableLevel: `nil` for every way; else the levels that lead to places at all, for the ways that
		///   pass a level of the `@Sendable` family.
		private static func keysThatLeadToPlaces(among levels: [Level], passingSendableLevel keysThatLeadToPlaces: Set<SeamSignature.ScopeEnum.Key>?) -> Set<SeamSignature.ScopeEnum.Key> {
			var found = Set<SeamSignature.ScopeEnum.Key>()
			var changed = true
			while changed {
				changed = false
				for level in levels where !found.contains(level.key) {
					GenerationWork.record(level.steps.count, by: .findingFunctionsOfCarriedLevels)
					let isFound = if let keysThatLeadToPlaces {
						keysThatLeadToPlaces.contains(level.key) && (level.key.isSendable || level.steps.contains { step in
							step.levelKeys.allSatisfy(keysThatLeadToPlaces.contains) && step.levelKeys.contains(where: found.contains)
						})
					} else {
						level.steps.contains { $0.levelKeys.allSatisfy(found.contains) }
					}
					if isFound {
						found.insert(level.key)
						changed = true
					}
				}
			}
			return found
		}

		/// What the ways through a level hand on of one label at its places.
		struct HandedThrough: Equatable {
			/// What the ways hand whose levels carry the label.
			var ownForms = HandedForms()
			/// Whether some way's levels carry none, which hands on what the way was handed.
			var handsOnWhatItIsHanded = false

			/// What a way hands on that is handed `forms`.
			func handing(_ forms: HandedForms) -> HandedForms {
				var handed = ownForms
				if handsOnWhatItIsHanded {
					handed.formUnion(forms)
				}
				return handed
			}
		}

		/// What the ways through each level hand on of `label` (`HandedThrough`), as a fixed point over the levels, which can
		/// recurse. A level no way through which ends at a place has none.
		func handedThrough(ofLabel label: String, memoOriginBySeamType: inout [TypeDescription: SeamSignature.Hole.Field.SeamParameterOrigin]) -> [SeamSignature.ScopeEnum.Key: HandedThrough] {
			// What each step that leads to a place carries of the label itself, found once for every pass.
			var stepsOfLevels = [(key: SeamSignature.ScopeEnum.Key, steps: [(carried: HandedForms?, levelKeys: [SeamSignature.ScopeEnum.Key])])]()
			for level in levels {
				let steps = level.steps.filter { $0.levelKeys.allSatisfy(keysThatLeadToPlaces.contains) }.map { step in
					(carried: HandedForms(ofLabel: label, carriedBy: step.fields, carriesDeferredFields: true, seamType: level.key.seamType, memoOriginBySeamType: &memoOriginBySeamType), levelKeys: step.levelKeys)
				}
				if !steps.isEmpty {
					stepsOfLevels.append((level.key, steps))
				}
			}
			var handedThroughByKey = [SeamSignature.ScopeEnum.Key: HandedThrough]()
			var changed = true
			while changed {
				changed = false
				for (key, steps) in stepsOfLevels {
					GenerationWork.record(steps.count, by: .findingFunctionsOfCarriedLevels)
					// Adds to what an earlier pass found. A level that started over could take the seams of `memoSeamTypes` in another
					// order on every pass, where levels lead to one another in more than one loop, and the passes would never end.
					var handedThrough = handedThroughByKey[key] ?? HandedThrough()
					for step in steps {
						var handedByStep = step.carried.map { HandedThrough(ownForms: $0) } ?? HandedThrough(handsOnWhatItIsHanded: true)
						for levelKey in step.levelKeys {
							// A level of a loop no way through which was found yet adds its ways on a later pass.
							let passed = handedByStep == HandedThrough() ? HandedThrough() : handedThroughByKey[levelKey] ?? HandedThrough()
							handedByStep = HandedThrough(ownForms: passed.handing(handedByStep.ownForms), handsOnWhatItIsHanded: passed.handsOnWhatItIsHanded && handedByStep.handsOnWhatItIsHanded)
						}
						handedThrough.ownForms.formUnion(handedByStep.ownForms)
						handedThrough.handsOnWhatItIsHanded = handedThrough.handsOnWhatItIsHanded || handedByStep.handsOnWhatItIsHanded
					}
					if handedThroughByKey[key] != handedThrough {
						handedThroughByKey[key] = handedThrough
						changed = true
					}
				}
			}
			return handedThroughByKey
		}
	}

	/// The way of a call's case for a builder the called seam fills with a type whose tree leads to a place: through the
	/// levels of the seam that takes the builder, from the one of `enteredKey`, to the case's target, the fill's own level.
	struct CarriedRoute: Sendable {
		let enteredKey: SeamSignature.ScopeEnum.Key
		let levels: CarriedLevels
	}

	/// The levels the cases of `dispatchers` pass before their targets, which every such case holds alike.
	static func carriedLevels(among dispatchers: [ScopeGenerator.FillDispatcher]) -> CarriedLevels? {
		for dispatcher in dispatchers {
			for dispatcherCase in dispatcher.cases {
				if let carriedRoute = dispatcherCase.carriedRoute {
					return carriedRoute.levels
				}
			}
		}
		return nil
	}

	/// Gives each case of `dispatchers` for a builder the called seam fills with a type whose tree leads to a place the
	/// levels a way through it passes (`Case.carriedRoute`).
	/// - Parameter dispatcherKeys: The enum of each dispatcher, by the dispatcher's key.
	static func passCarriedLevels(
		in dispatchers: inout [ScopeGenerator.FillDispatcher],
		dispatcherKeys: [String: SeamSignature.ScopeEnum.Key],
		enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum],
		returnsLevelStruct: (ScopeGenerator.FillDispatcher) -> Bool,
	) {
		var carriedCases = [(index: Int, caseIndex: Int, enteredKey: SeamSignature.ScopeEnum.Key, fillLevelIndex: Int)]()
		var levelDispatcherIndexByKey = [SeamSignature.ScopeEnum.Key: Int]()
		for index in dispatchers.indices where returnsLevelStruct(dispatchers[index]) {
			if let key = dispatcherKeys[dispatchers[index].key], levelDispatcherIndexByKey[key] == nil {
				levelDispatcherIndexByKey[key] = index
			}
		}
		for index in dispatchers.indices where returnsLevelStruct(dispatchers[index]) {
			guard let enumKey = dispatcherKeys[dispatchers[index].key], let scopeEnum = enumsByKey[enumKey] else { continue }
			for (caseIndex, enumCase) in scopeEnum.cases.enumerated() {
				guard case let .fill(innerKey, _?, fillLevelKey, _, _) = enumCase.kind,
				      caseIndex < dispatchers[index].cases.count,
				      dispatchers[index].cases[caseIndex].target != nil,
				      enumsByKey[innerKey] != nil,
				      let fillLevelIndex = levelDispatcherIndexByKey[fillLevelKey]
				else { continue }
				carriedCases.append((index, caseIndex, innerKey, fillLevelIndex))
			}
		}
		guard !carriedCases.isEmpty else { return }
		let levels = CarriedLevels(entered: carriedCases.map(\.enteredKey), enumsByKey: enumsByKey)
		for (index, caseIndex, enteredKey, fillLevelIndex) in carriedCases {
			dispatchers[index].cases[caseIndex].carriedRoute = CarriedRoute(enteredKey: enteredKey, levels: levels)
			if levels.keysThatLeadToPlacesPastSendableLevel.contains(enteredKey) {
				dispatchers[fillLevelIndex].isReachedPastSendableCarriedLevel = true
			}
		}
	}
}

extension ScopeGenerator.FillDispatcher.HandedForms {
	/// What a case of an enum of `seamType` that carries `fields` hands of `label`, or `nil` where it carries none: the memo
	/// of a deferred parameter where the case hands those on (`Case.carriesDeferredFields`), else the value.
	init?(ofLabel label: String, carriedBy fields: [SeamSignature.Hole.Field], carriesDeferredFields: Bool, seamType: TypeDescription?, memoOriginBySeamType: inout [TypeDescription: SeamSignature.Hole.Field.SeamParameterOrigin]) {
		guard fields.contains(where: { $0.property.label == label && (carriesDeferredFields || !$0.isDeferredParameter) }) else { return nil }
		self.init()
		if carriesDeferredFields, let field = fields.first(where: { $0.property.label == label && $0.isDeferredParameter }) {
			memos.insert(ScopeGenerator.FillDispatcher.HandedMemo(property: field.property, deferral: field.deferral))
			if let origin = field.seamParameterOrigin {
				memoSeamTypes.append(origin.seamType)
				memoOriginBySeamType[origin.seamType] = memoOriginBySeamType[origin.seamType] ?? origin
			}
			if field.deferral == .deferred(isSendable: false), let seamType {
				plainMemoRoutes.insert(ScopeGenerator.FillDispatcher.PlainMemoRoute(seamType: seamType, receivingType: field.declaringType, receivedProperty: field.property, receivedAt: field.declarationLocation))
			}
		} else {
			handsValue = true
		}
	}
}
