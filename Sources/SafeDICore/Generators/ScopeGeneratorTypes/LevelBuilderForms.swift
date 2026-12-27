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

/// The forms of the builders a person writes for the levels of one hole type's enums, all found the first time a builder struct
/// asks for one, since a level's form is asked for once for every case that holds the level.
/// `DependencyTreeGenerator.builderForm(ofPlaces:)` reads of its places only the spellings of their wrappers and of the
/// values they forward, never their order or how many share a spelling, so a level is handed one place per spelling its
/// places have: reading every place of every level beneath, sorted, made the cost of a seam's enums grow with the
/// square of its places, and walking down from each level with that of its levels.
struct LevelBuilderForms {
	init(enumsOfHoleType: [SeamSignature.ScopeEnum]) {
		enumsByKey = Dictionary(enumsOfHoleType.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
	}

	/// The form of the builder a person writes for the places at and beneath the level of `key`, in that level's family.
	mutating func form(ofLevel key: SeamSignature.ScopeEnum.Key) -> DependencyTreeGenerator.BuilderForm {
		let forms = formByKey ?? foundForms()
		formByKey = forms
		return forms[key] ?? DependencyTreeGenerator.builderForm(ofPlaceProperties: [])
	}

	/// Reads the levels of the hole type now, so that a copy of these forms reads none again.
	mutating func readLevels(asking key: SeamSignature.ScopeEnum.Key) {
		_ = form(ofLevel: key)
		_ = takesSendableBuilder(atLevel: key)
	}

	/// The form of each level. A place goes up from its level to each level that holds that one, so a level is read once for each
	/// spelling of the places at and beneath it, not once more for each level above.
	private func foundForms() -> [SeamSignature.ScopeEnum.Key: DependencyTreeGenerator.BuilderForm] {
		var holdersByKey = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
		var placesByKey = [SeamSignature.ScopeEnum.Key: [PlaceSpelling: Property]]()
		var placesToHandUp = [(key: SeamSignature.ScopeEnum.Key, spelling: PlaceSpelling, place: Property)]()
		var steps = 0
		for scopeEnum in enumsByKey.values {
			steps += 1 + scopeEnum.cases.count
			for enumCase in scopeEnum.cases {
				switch enumCase.kind {
				case let .place(sites):
					// Every place of a case spells alike: its spelling is its property's, which one owner level fixes for every
					// place of a case of the place graph, and one case of the enum for every site it lists.
					if let place = sites.first?.path.last {
						placesToHandUp.append((scopeEnum.key, PlaceSpelling(of: place), place))
					}
				case let .nested(heldKey, _, _),
				     let .inner(heldKey, _, _),
				     let .fill(_, _, heldKey, _, _):
					holdersByKey[heldKey, default: []].append(scopeEnum.key)
				}
			}
		}
		while let (key, spelling, place) = placesToHandUp.popLast() {
			guard placesByKey[key, default: [:]].updateValue(place, forKey: spelling) == nil else { continue }
			let holders = holdersByKey[key, default: []]
			steps += 1 + holders.count
			placesToHandUp += holders.map { ($0, spelling, place) }
		}
		GenerationWork.record(steps, by: .declaringLevelsOfHoleTypes)
		return placesByKey.mapValues { places in
			DependencyTreeGenerator.builderForm(ofPlaceProperties: places.sorted { $0.key < $1.key }.map(\.value))
		}
	}

	/// Whether the no-scope initializer of the struct of the level of `key` takes a `@Sendable` builder: where the level
	/// is of the `@Sendable` family, or its initializer hands the builder to the no-scope initializer of a struct that
	/// takes one, a struct of the `@Sendable` family or a level that hands it on so. A level of the plain family whose
	/// call's case re-enters an enclosing call's fill through a builder held in a `Sendable` wrapper returns the called
	/// seam's struct of the `@Sendable` family (`SeamScopeEnumsByType.leadsToPlace(_:reenteringFills:)`), which no builder
	/// that is not `@Sendable` can make; the enclosing call's fill is then built in a `@Sendable` function, so the root
	/// that holds the level is of the `@Sendable` family and hands its own builder down.
	mutating func takesSendableBuilder(atLevel key: SeamSignature.ScopeEnum.Key) -> Bool {
		if let levelsTakingSendableBuilder {
			return levelsTakingSendableBuilder.contains(key)
		} else {
			// The levels that hold each level, from which a level that takes a `@Sendable` builder makes its holders take one.
			var holdersByKey = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
			var takingKeys = Set<SeamSignature.ScopeEnum.Key>()
			for (holderKey, scopeEnum) in enumsByKey {
				// The structs the level's no-scope initializer makes: a call's case for a builder it fills makes the called
				// seam's struct around the fill's level, unless it carries no scope value.
				var heldKeys = [SeamSignature.ScopeEnum.Key]()
				for enumCase in scopeEnum.cases {
					switch enumCase.kind {
					case .place:
						break
					case let .fill(innerKey, _?, heldKey, _, _):
						heldKeys += [innerKey, heldKey]
					case let .nested(heldKey, _, _),
					     let .inner(heldKey, _, _),
					     let .fill(_, _, heldKey, _, _):
						heldKeys.append(heldKey)
					}
				}
				if holderKey.isSendable || heldKeys.contains(where: \.isSendable) {
					takingKeys.insert(holderKey)
				}
				for heldKey in heldKeys {
					holdersByKey[heldKey, default: []].append(holderKey)
				}
			}
			var keysToVisit = Array(takingKeys)
			while let visitedKey = keysToVisit.popLast() {
				for holderKey in holdersByKey[visitedKey, default: []] where takingKeys.insert(holderKey).inserted {
					keysToVisit.append(holderKey)
				}
			}
			GenerationWork.record(enumsByKey.count + holdersByKey.values.reduce(0) { $0 + $1.count }, by: .declaringLevelsOfHoleTypes)
			levelsTakingSendableBuilder = takingKeys
			return takingKeys.contains(key)
		}
	}

	/// What `DependencyTreeGenerator.builderForm(ofPlaces:)` reads of a place: whether it is held in an instantiator, and
	/// then the wrapper's spelling and that of the value it forwards.
	private struct PlaceSpelling: Hashable, Comparable {
		init(of place: Property) {
			let isAnyInstantiator = place.propertyType.isAnyInstantiator
			self.isAnyInstantiator = isAnyInstantiator
			wrapper = isAnyInstantiator ? place.typeDescription.unwrapped.strippingEscaping.asSource : ""
			forwarded = isAnyInstantiator ? place.typeDescription.forwardedTypeOfWrapper?.strippingEscaping.asSource : nil
		}

		let isAnyInstantiator: Bool
		let wrapper: String
		let forwarded: String?

		static func < (lhs: PlaceSpelling, rhs: PlaceSpelling) -> Bool {
			(lhs.isAnyInstantiator ? 1 : 0, lhs.wrapper, lhs.forwarded ?? "") < (rhs.isAnyInstantiator ? 1 : 0, rhs.wrapper, rhs.forwarded ?? "")
		}
	}

	private let enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]
	private var formByKey: [SeamSignature.ScopeEnum.Key: DependencyTreeGenerator.BuilderForm]?
	private var levelsTakingSendableBuilder: Set<SeamSignature.ScopeEnum.Key>?
}
