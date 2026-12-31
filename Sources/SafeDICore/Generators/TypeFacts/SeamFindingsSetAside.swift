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

// What reading a seam's places finds of values that something hides from a place, and then has a reason to leave out: another
// declaration of the label stands nearer on that way, or a level hands the value on. Neither reason holds on every way, and
// which do is known only from the levels that the seam's builders get. So a step that leaves a finding out sets it aside here,
// and all of them are asked one question once the levels are settled: whether some way of levels leads from the type that binds
// the value to the place without taking it. Without that question the place would get an older value, or `nil`, without a word.

/// A value that may be hidden from a place, in the form that the place's hole tells it to whoever fills the place.
enum SeamFindingSetAside {
	/// What a call that builds a library type again passes on in place of the value.
	case call(SeamSignature.Hole.ReenteringCallDeclaration)
	/// A field of a place whose fill makes such a call.
	case placeField(SeamSignature.Hole.ReenteringPlaceField)
	/// A declaration that no function hands the place.
	case declaration(SeamSignature.Hole.UncarriedDeclaration)

	var property: Property {
		switch self {
		case let .call(call): call.property
		case let .placeField(field): field.carried.field.property
		case let .declaration(declaration): declaration.property
		}
	}

	/// The type whose level hands the value on: the one that declares it, or that declares the place which carries it.
	var bindingType: TypeDescription {
		switch self {
		case let .call(call): call.declaringType
		case let .placeField(field): field.carried.reenteringPlace.ownerType
		case let .declaration(declaration): declaration.declaringType
		}
	}
}

/// The findings set aside for one place.
struct SeamFindingsSetAside {
	/// The type of the seam's own tree that calls the seam whose place this is, or `nil` for a place of the seam's own tree.
	var caller: TypeDescription?
	var findings = [SeamFindingSetAside]()
}

/// Which of the findings set aside are lost, asked of the levels that a seam's builders got.
struct SeamFindingsAskedOfLevels {
	/// Tells each of `holes`, the places of the library type `seamType`, those of the findings set aside for it that are lost.
	///
	/// - Parameters:
	///   - scopeEnums: The enums of the builders that the seam takes.
	///   - world: The seam's facts.
	static func tell(_ findingsBySite: [SeamSignature.Hole.Site: SeamFindingsSetAside], to holes: inout [SeamSignature.Hole], of seamType: TypeDescription, scopeEnums: [SeamSignature.ScopeEnum], in world: TypeFactsGraph) {
		guard holes.contains(where: { findingsBySite[$0.site] != nil }) else { return }
		var asked = SeamFindingsAskedOfLevels(levels: SeamLevelsOfSteps(scopeEnums: scopeEnums, of: seamType, in: world), scopeEnums: scopeEnums, of: seamType)
		asked.tell(findingsBySite, to: &holes)
	}

	// MARK: Private

	/// - Parameter levels: The same levels, which tell what a `@Sendable` function is handed.
	private init(levels: SeamLevelsOfSteps, scopeEnums: [SeamSignature.ScopeEnum], of seamType: TypeDescription) {
		var work = 0
		let enumsByKey = Dictionary(scopeEnums.lazy.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
		var labelsByCalledLevel = [SeamSignature.ScopeEnum.Key: Set<String>]()
		for scopeEnum in scopeEnums where scopeEnum.key.seamType == seamType && stepsByLevel[scopeEnum.key] == nil {
			let key = scopeEnum.key
			let type = key.describedType ?? seamType
			levelsByType[LeveledType(type: type, holeType: key.holeType), default: []].append(key)
			var steps = [Step]()
			var labelsHandedByStep = [FillStep: Set<String>]()
			for enumCase in scopeEnum.cases {
				work += 1
				let labels = Set((enumCase.values?.fields ?? []).map(\.property.label))
				work += labels.count
				if let held = SeamLevelsOfSteps.heldLevel(of: enumCase) {
					// The type's plain level goes along there instead, and is asked of its own accord.
					let step = enumCase.property.map { SeamLevelsOfSteps.Step(type: type, property: $0, fill: held.fill) }
					guard !key.isSendable || step.map({ levels.handsLevelToSendableFunction(at: $0, leadingTo: key.holeType) }) != true else { continue }
					steps.append(Step(target: held.key, labels: labels))
					if case let .fill(innerKey, innerEnumType, _, _, _) = enumCase.kind {
						let step = FillStep(property: enumCase.property, place: FilledPlace(seamType: innerKey.seamType, instantiatedType: innerKey.holeType.instantiatedType, holeType: key.holeType))
						if innerEnumType == nil {
							// The fill's `@Sendable` functions take this level, and others the one that the called type hands its values.
							labelsHandedByStep[step] = labelsHandedByStep[step] ?? []
						} else {
							let labelsHanded = labelsByCalledLevel[innerKey] ?? SeamLabelsHandedToPlaces(from: [innerKey], enumsByKey: enumsByKey).labelsOfEveryPlace
							labelsByCalledLevel[innerKey] = labelsHanded
							labelsHandedByStep[step, default: []].formUnion(labelsHanded)
						}
					}
					if labels.isEmpty {
						levelsStepping[held.key, default: []].append(key)
					}
				} else {
					steps.append(Step(target: nil, labels: labels))
				}
			}
			stepsByLevel[key] = steps
			for (step, labelsHanded) in labelsHandedByStep {
				work += labelsHanded.count + 1
				labelsHandedToFills[step.place] = labelsHandedToFills[step.place]?.intersection(labelsHanded) ?? labelsHanded
			}
		}
		for key in scopeEnums.lazy.map(\.key) where key.seamType != seamType {
			work += 1
			if let type = key.describedType {
				placesByTypeOfCalledTree[type, default: []].append(key)
			}
		}
		GenerationWork.record(work, by: .askingFindingsSetAside)
	}

	/// Tells each of `holes` those of its findings that are lost. What the place takes on some way, or is told of already, isn't
	/// asked again: that way's own steps answered it.
	private mutating func tell(_ findingsBySite: [SeamSignature.Hole.Site: SeamFindingsSetAside], to holes: inout [SeamSignature.Hole]) {
		for position in holes.indices {
			let hole = holes[position]
			guard let setAside = findingsBySite[hole.site] else { continue }
			let labelsKnown = Set(hole.fieldsOfEveryWay.map(\.property.label)).union(hole.uncarriedDeclarationsOfEveryWay.map(\.property.label))
				.union(hole.reenteringCallDeclarationsBeneathFill.map(\.property.label))
				.union((hole.cycleReentryDeclarations + hole.factsOfOtherWays.flatMap(\.cycleReentryDeclarations)).map(\.property.label))
			let place = LeveledType(type: setAside.caller ?? hole.ownerType, holeType: hole.holeType)
			var told = hole
			for finding in GenerationWork.taking(setAside.findings, by: .askingFindingsSetAside) where !labelsKnown.contains(finding.property.label) && isLost(finding, at: place) {
				switch finding {
				case let .call(call):
					if !told.reenteringCallDeclarations.contains(call) {
						told.reenteringCallDeclarations.append(call)
					}
				case let .placeField(field):
					if !told.reenteringPlaceFields.contains(field) {
						told.reenteringPlaceFields.append(field)
					}
				case let .declaration(declaration):
					if !told.uncarriedDeclarations.contains(declaration) {
						told.uncarriedDeclarations.append(declaration)
					}
				}
			}
			holes[position] = told
		}
	}

	private struct LeveledType: Hashable {
		let type: TypeDescription
		let holeType: SeamSignature.HoleType
	}

	private struct Step {
		/// The level that the step leads to, or `nil` where it leads to a place, or to a call that passes one up.
		let target: SeamSignature.ScopeEnum.Key?
		/// The labels of the values that it takes along.
		let labels: Set<String>
	}

	/// A place of a called library type that the seam's tree fills with a type on the way to a place of `holeType`.
	private struct FilledPlace: Hashable {
		let seamType: TypeDescription
		let instantiatedType: TypeDescription
		let holeType: SeamSignature.HoleType
	}

	/// A call of a library type, told apart by its property, with the place that is filled there.
	private struct FillStep: Hashable {
		let property: Property?
		let place: FilledPlace
	}

	private struct Question: Hashable {
		let label: String
		let bindingType: TypeDescription
		/// The place of a called library type that carries the value, where one does.
		let carryingPlace: FilledPlace?
		let place: LeveledType
	}

	/// The levels that the types of called library types' trees have there.
	private var placesByTypeOfCalledTree = [TypeDescription: [SeamSignature.ScopeEnum.Key]]()
	/// The labels that a called library type hands every fill of its place.
	private var labelsHandedToFills = [FilledPlace: Set<String>]()
	private var levelsByType = [LeveledType: [SeamSignature.ScopeEnum.Key]]()
	private var stepsByLevel = [SeamSignature.ScopeEnum.Key: [Step]]()
	/// The levels with a step to each level that takes nothing along.
	private var levelsStepping = [SeamSignature.ScopeEnum.Key: [SeamSignature.ScopeEnum.Key]]()
	private var levelsTakingNothing = [LeveledType: Set<SeamSignature.ScopeEnum.Key>]()
	private var answers = [Question: Bool]()

	/// Whether some way of levels leads from the type that binds the value to `place` though no step on it takes the value. A type
	/// of a called library's tree has no level here; there the library type hands the value to the fill of its place, or nothing does.
	private mutating func isLost(_ finding: SeamFindingSetAside, at place: LeveledType) -> Bool {
		let carryingPlace: FilledPlace? = if case let .placeField(field) = finding {
			FilledPlace(seamType: field.carried.reenteringPlace.seamType, instantiatedType: field.carried.reenteringPlace.instantiatedType, holeType: place.holeType)
		} else {
			nil
		}
		let question = Question(label: finding.property.label, bindingType: finding.bindingType, carryingPlace: carryingPlace, place: place)
		if let answer = answers[question] {
			return answer
		} else {
			let answer = leadsWithoutValue(question)
			answers[question] = answer
			return answer
		}
	}

	private mutating func leadsWithoutValue(_ question: Question) -> Bool {
		guard var toVisit = levelsByType[LeveledType(type: question.bindingType, holeType: question.place.holeType)] else {
			let carryingPlaces = question.carryingPlace.map { [$0] } ?? placesByTypeOfCalledTree[question.bindingType, default: []].map {
				FilledPlace(seamType: $0.seamType, instantiatedType: $0.holeType.instantiatedType, holeType: question.place.holeType)
			}
			let labelsHanded = GenerationWork.taking(carryingPlaces, by: .askingFindingsSetAside).compactMap { labelsHandedToFills[$0] }
			return labelsHanded.isEmpty || !labelsHanded.allSatisfy { $0.contains(question.label) }
		}
		// Most values are lost where a function hands nothing on at all, which is asked once for each place.
		let levelsTakingNothing = levelsTakingNothing(to: question.place)
		var met = Set(toVisit)
		var work = 0
		defer { GenerationWork.record(work, by: .askingFindingsSetAside) }
		while let level = toVisit.popLast() {
			if levelsTakingNothing.contains(level) {
				return true
			}
			for step in stepsByLevel[level, default: []] {
				work += 1
				if step.labels.contains(question.label) {
					continue
				} else if let target = step.target {
					if met.insert(target).inserted {
						toVisit.append(target)
					}
				} else if leadsStraight(from: level, to: question.place) {
					return true
				}
			}
		}
		return false
	}

	/// The levels from which steps that take nothing along lead to `place`.
	private mutating func levelsTakingNothing(to place: LeveledType) -> Set<SeamSignature.ScopeEnum.Key> {
		if let levels = levelsTakingNothing[place] {
			return levels
		} else {
			var toVisit = levelsByType[place, default: []].filter { stepsByLevel[$0, default: []].contains { $0.target == nil && $0.labels.isEmpty } }
			var met = Set(toVisit)
			var work = 0
			while let level = toVisit.popLast() {
				for source in levelsStepping[level, default: []] {
					work += 1
					if met.insert(source).inserted {
						toVisit.append(source)
					}
				}
			}
			GenerationWork.record(work, by: .askingFindingsSetAside)
			levelsTakingNothing[place] = met
			return met
		}
	}

	private func leadsStraight(from level: SeamSignature.ScopeEnum.Key, to place: LeveledType) -> Bool {
		levelsByType[place]?.contains(level) == true
	}
}
