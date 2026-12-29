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

/// What a library type hands each of its places: a label counts where the levels on every way to the place hand a value of it
/// that the library type reads or binds in the round that builds the place. A builder that isn’t `Sendable` and that a level
/// takes only if available doesn’t count: a way through a `@Sendable` function gives `nil` for it
/// (`TypeBodies.handNothingToPlacesFilledInSendableFunctions()`).
///
/// Both questions about a place ask here: whether a loop through a library type loses a value that this type hands on anyway
/// (`SeamLevelsOfSteps`), and whether what fills the place finds a value that the place itself leaves out
/// (`CalledBuilders.handsLabel(_:to:)`).
struct SeamLabelsHandedToPlaces {
	/// - Parameters:
	///   - keys: The levels to start from, which are handed nothing.
	///
	/// A level is read again only where a further way to it hands on fewer labels, so once for each of them at most.
	init(from keys: [SeamSignature.ScopeEnum.Key], enumsByKey: [SeamSignature.ScopeEnum.Key: SeamSignature.ScopeEnum]) {
		var labelsByPlace = [Place: Set<String>]()
		var labelsByLevel = Dictionary(keys.map { ($0, Set<String>()) }, uniquingKeysWith: { first, _ in first })
		var toVisit = keys
		var work = 0
		while let level = toVisit.popLast() {
			// A `Sendable` level is read inside a `@Sendable` function, which no value bound outside it reaches.
			let labelsAbove = level.isSendable ? [] : labelsByLevel[level, default: []]
			for enumCase in enumsByKey[level]?.cases ?? [] {
				let fields = enumCase.values?.fields ?? []
				work += labelsAbove.count + fields.count + 1
				let labels = labelsAbove.subtracting(enumCase.values?.labelsBoundLater ?? []).union(fields.lazy.map(\.property).filter { !$0.typeDescription.isOptional || !$0.propertyType.isNonSendableWrapper }.map(\.label))
				switch enumCase.kind {
				case let .place(sites):
					let place = Place(level: level, property: sites.first?.path.last)
					labelsByPlace[place] = labelsByPlace[place]?.intersection(labels) ?? labels
				case let .fill(_, _, heldKey, _, _), let .nested(heldKey, _, _), let .inner(heldKey, _, _):
					let known = labelsByLevel[heldKey]
					let labelsOfHeld = known?.intersection(labels) ?? labels
					if labelsOfHeld != known {
						labelsByLevel[heldKey] = labelsOfHeld
						toVisit.append(heldKey)
					}
				}
			}
		}
		GenerationWork.record(work, by: .findingValuesMadeAnew)
		self.labelsByPlace = labelsByPlace
	}

	/// The labels handed to the place that `property` of the type whose level is `level` stands for.
	func labels(ofPlaceFor property: Property?, in level: SeamSignature.ScopeEnum.Key) -> Set<String> {
		labelsByPlace[Place(level: level, property: property)] ?? []
	}

	/// The labels handed to every place that the levels lead to.
	var labelsOfEveryPlace: Set<String> {
		let labels = Array(labelsByPlace.values)
		return labels.dropFirst().reduce(labels.first ?? []) { $0.intersection($1) }
	}

	// MARK: Private

	/// A place, told apart by the level that it is a case of and the property that it stands for, which its sites name.
	private struct Place: Hashable {
		let level: SeamSignature.ScopeEnum.Key
		let property: Property?
	}

	private let labelsByPlace: [Place: Set<String>]
}

/// Whether what a `@Sendable` function of a library type builds is handed a value of a label by the levels inside the
/// function, on every way from there to a place, so that a value bound outside the function is read by none of them.
///
/// What fills a place is refused for a value bound outside the function that builds the place. That value is the nearest one
/// that a type on the way declares, but a type inside the function can receive the label itself and hand on what it holds:
/// then the place gets the value of its own round, and nothing asks for the one outside.
struct SeamLevelsHandingInsideFunction {
	init(calledBuilders: CalledBuilders?) {
		scopeEnums = calledBuilders?.scopeEnums ?? []
	}

	/// Whether every way from what `functions`, the ones a place leaves values bound outside of, build to `hole`’s hole type
	/// hands on a value of `label`, where the hole’s own case takes `values` of that label. The levels are walked once for each
	/// label and hole type that is asked about, and not at all where a function builds the very type that holds the place and
	/// that type hands it nothing of the label.
	mutating func hand(_ label: String, to hole: SeamSignature.Hole, taking values: [SeamSignature.Hole.Field], inside functions: [SeamSignature.Hole.UncarriedDeclaration.SendableFunction]) -> Bool {
		guard let levelKey = hole.enumPlace?.levelKey else { return false }
		let isLeftOutByItsOwnLevel = !levelKey.isSendable && !values.contains(where: Self.isHandedOn)
		return functions.allSatisfy { function in
			switch function {
			case let .instantiator(builtType), let .sendableLazyWrapper(builtType):
				let level = SeamSignature.ScopeEnum.Key(seamType: levelKey.seamType, holeType: levelKey.holeType, isSendable: false, describedType: builtType)
				guard level != levelKey || !isLeftOutByItsOwnLevel else { return false }
				return calledLevels.contains(level) && !levels(readingFromAbove: label, leadingTo: levelKey.holeType).contains(level)
			case .other:
				return false
			}
		}
	}

	// MARK: Private

	private let scopeEnums: [SeamSignature.ScopeEnum]
	private lazy var calledLevels = Set(scopeEnums.lazy.map(\.key))
	private lazy var casesByHoleType = TypeBody.Library.casesOfPlainLevels(of: scopeEnums) { values in
		Set(values.fields.lazy.filter(Self.isHandedOn).map(\.property.label))
	}

	/// Whether a level hands on the value of `field`: a builder that it takes only if available can be `nil`, as in
	/// `SeamLabelsHandedToPlaces`, and a value that a type binds later is none that it hands on.
	private static func isHandedOn(_ field: SeamSignature.Hole.Field) -> Bool {
		!field.property.typeDescription.isOptional || !field.property.propertyType.isNonSendableWrapper
	}

	private var levelsReadingFromAbove = [Read: Set<SeamSignature.ScopeEnum.Key>]()

	private mutating func levels(readingFromAbove label: String, leadingTo holeType: SeamSignature.HoleType) -> Set<SeamSignature.ScopeEnum.Key> {
		let read = Read(label: label, holeType: holeType)
		if let known = levelsReadingFromAbove[read] {
			return known
		} else {
			let levels = TypeBody.Library.plainLevels(readingFromAbove: label, among: casesByHoleType[holeType] ?? [])
			levelsReadingFromAbove[read] = levels
			return levels
		}
	}

	private struct Read: Hashable {
		let label: String
		let holeType: SeamSignature.HoleType
	}
}
