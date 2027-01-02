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

// What a module's file says of its public mock's builders, made from the plan its module's run computed.

extension LevelsRecord {
	/// The record of the builders `mock()` takes in `plan`, made as a library's is.
	init(of plan: StoredPublicMockPlan) {
		self = Self.reading(plan).record
	}

	/// The record of `plan`, with the reader that found which labels its levels say.
	fileprivate static func reading(_ plan: StoredPublicMockPlan) -> (record: Self, reader: WaysReader) {
		reading(builders: plan.builders, scopeEnums: plan.scopeEnums, holes: plan.holes)
	}

	private static func reading(builders: [SeamSignature.Builder], scopeEnums: [SeamSignature.ScopeEnum], holes: [SeamSignature.Hole]) -> (record: Self, reader: WaysReader) {
		var places = [SeamSignature.Hole.Site: SeamSignature.Hole]()
		var moduleNames = [TypeDescription: String]()
		var takingTypes = [LoopParameter: TypeDescription]()
		var labelsNotHanded = [BuiltPlace: LabelsNotHanded]()
		var numbers = DeclarationNumbers()
		for hole in holes {
			places[hole.site] = hole
			labelsNotHanded[hole.builtPlace, default: LabelsNotHanded()].add(hole, numberingDeclarationsIn: &numbers)
			for type in hole.typesToOwner where moduleNames[type.type] == nil {
				moduleNames[type.type] = type.moduleName
			}
			for field in hole.fieldsOfEveryWay {
				if let takingType = field.parameterTakingType {
					takingTypes[LoopParameter(takingType: takingType, property: field.property)] = takingType
				}
			}
		}
		var labelsWithheldByType = [TypeDescription: Set<String>]()
		for number in labelsNotHanded.values.reduce(into: Set<Int>(), { $0.formUnion($1.declarationsWithheld) }) {
			let declaration = numbers.declarations[number]
			labelsWithheldByType[declaration.declaringType, default: []].insert(declaration.property.label)
		}
		let numbersInOrder = numbers.declarations.indices.sorted {
			let (first, second) = (numbers.declarations[$0], numbers.declarations[$1])
			return (first.property, first.declaringType) < (second.property, second.declaringType)
		}
		let record = Self(
			builders: builders,
			levels: scopeEnums.map { scopeEnum in
				// The level of a called public mock withholds what its module's file says too: a place read from that file names no
				// type that declares a label it doesn't carry.
				let type = scopeEnum.key.describedType ?? scopeEnum.key.seamType
				let labelsWithheld = (labelsWithheldByType[type] ?? []).union(scopeEnum.labelsWithheld)
				return Level(
					key: scopeEnum.key,
					moduleName: moduleNames[type],
					moduleNameOfSeamTypeAlias: scopeEnum.moduleNameOfSeamTypeAlias,
					typeName: scopeEnum.typeName,
					rootTypeName: scopeEnum.rootTypeName,
					builderLabel: scopeEnum.builderLabel,
					describesActor: scopeEnum.describesActor,
					takesValuesPositionally: scopeEnum.takesValuesPositionally,
					labelsWithheld: Self.labels(labelsWithheld, leftUnsaidBySomeCaseOf: scopeEnum).sorted(),
					members: scopeEnum.cases.compactMap { enumCase in
						guard let property = enumCase.property ?? enumCase.placeSites.first?.path.last else { return nil }
						return Member(
							name: enumCase.name,
							property: property,
							kind: Kind(of: enumCase, placeAt: { places[$0] }),
							values: enumCase.values.map { values in
								SeamSignature.ScopeEnum.Values(
									typeName: values.typeName,
									fields: values.fields.map { field in
										takingTypes[LoopParameter(takingType: type, property: field.property)].map(field.taken(byFunctionOf:)) ?? field
									},
									labelsBoundLater: values.labelsBoundLater,
									runs: values.runs,
								)
							},
							memberValuesTypeName: enumCase.memberValuesTypeName,
							fillsPlaceNeverAskedForBefore: enumCase.fillsPlaceNeverAskedForBefore,
							isLevelSentToActor: enumCase.isLevelSentToActor,
							labelsOfSharedLazyValues: enumCase.labelsOfSharedLazyValues,
						)
					},
				)
			},
			declarationsNotHanded: numbersInOrder.map { numbers.declarations[$0] },
		)
		var reader = WaysReader(record)
		let listing = record.listing(labelsNotHanded, numbers: numbers, numbersInOrder: numbersInOrder, reader: &reader)
		reader.read(listing)
		return (listing, reader)
	}

	/// Those of `labels` that some case of `scopeEnum` neither holds a field of nor lists as bound later. The lists of each case
	/// are read once for all labels: a type with many places lists as many labels in each of its cases.
	private static func labels(_ labels: Set<String>, leftUnsaidBySomeCaseOf scopeEnum: SeamSignature.ScopeEnum) -> Set<String> {
		var saidByEachCase = labels
		for enumCase in scopeEnum.cases where !saidByEachCase.isEmpty {
			if let values = enumCase.values {
				var unsaid = saidByEachCase.filter { !values.labelsBoundLater.contains($0) }
				for field in values.fields where !unsaid.isEmpty {
					unsaid.remove(field.property.label)
				}
				for label in unsaid {
					saidByEachCase.remove(label)
				}
			} else {
				saidByEachCase = []
			}
		}
		return labels.subtracting(saidByEachCase)
	}

	/// The record with the labels of `labelsNotHanded` that no level on a way to the place says, listed at the place.
	/// - Parameters:
	///   - numbers: The numbers that `labelsNotHanded` gives the declarations.
	///   - numbersInOrder: The number of each of the record's `declarationsNotHanded`.
	private func listing(_ labelsNotHanded: [BuiltPlace: LabelsNotHanded], numbers: DeclarationNumbers, numbersInOrder: [Int], reader: inout WaysReader) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.saysNothingToList }) else { return self }
		let remaining = reader.labelsNotSaid(of: labelsNotHanded.mapValues { $0.labelsOutOfReach(numbers: numbers) })
		var indexByNumber = numbersInOrder
		// Most labels have one declaration, which each place that is not handed the label is not handed.
		var indicesByLabelNumber = [[Int]](repeating: [], count: numbers.labels.count)
		for (index, number) in numbersInOrder.enumerated() {
			indexByNumber[number] = index
			indicesByLabelNumber[numbers.labelNumbers[number]].append(index)
		}
		let labelNumberByIndex = numbersInOrder.map { numbers.labelNumbers[$0] }
		let indicesOfSharedLabels = declarationsNotHanded.indices.filter { indicesByLabelNumber[labelNumberByIndex[$0]].count > 1 }
		let sharedIndicesByType = Dictionary(grouping: indicesOfSharedLabels) { declarationsNotHanded[$0].declaringType }
		/// Whether the place binds what its way declares, and otherwise what it binds of the labels it binds something of, or what it
		/// does not where that is less.
		func declarationsBound(at labels: LabelsNotHanded, place: BuiltPlace) -> (areThoseOfItsWay: Bool, typesOffItsWay: [TypeDescription], indicesBound: [Int], indicesNotBound: [Int]) {
			guard !indicesOfSharedLabels.isEmpty else { return (false, [], [], []) }
			let declarationsBound = labels.declarations
			var bound = DeclarationsOfSharedLabels(labelNumberByIndex: labelNumberByIndex)
			for number in declarationsBound where indicesByLabelNumber[numbers.labelNumbers[number]].count > 1 {
				bound.insert(indexByNumber[number])
			}
			GenerationWork.record(declarationsBound.count, by: .readingLevelsRecords)
			guard bound.indicesByLabelNumber.contains(where: { $0.value.count < indicesByLabelNumber[$0.key].count }) else { return (false, [], [], []) }
			if let way = labels.shortestWay, way.declares(bound, of: declarationsNotHanded, inTypesDeclaring: sharedIndicesByType) {
				return (true, reader.typesOffShortestWay(to: place, declaring: bound, amongTypesOnWay: way.typesDeclaringOnWay), [], [])
			}
			var indicesToList = [Int]()
			var indicesToListAsNotBound = [Int]()
			for (labelNumber, indicesBound) in bound.indicesByLabelNumber {
				let indicesOfLabel = indicesByLabelNumber[labelNumber]
				if indicesBound.count <= indicesOfLabel.count / 2 {
					indicesToList += indicesBound
				} else if indicesBound.count < indicesOfLabel.count {
					indicesToListAsNotBound += GenerationWork.taking(indicesOfLabel, by: .readingLevelsRecords).filter { !bound.indices.contains($0) }
				}
			}
			return (false, [], indicesToList.sorted(), indicesToListAsNotBound.sorted())
		}
		return Self(
			builders: builders,
			levels: levels.map { level in
				level.mappingPlaces { member, place in
					let caseKey = level.fillCaseKey(of: member)
					func notHanded(isSendable: Bool) -> Place.NotHanded {
						let place = BuiltPlace(caseKey: caseKey, isSendable: isSendable)
						guard let labels = remaining[place], let labelsOfPlace = labelsNotHanded[place] else { return .none }
						let declarationsBound = declarationsBound(at: labelsOfPlace, place: place)
						return Place.NotHanded(
							labelsWithheld: labels.withheld.sorted(),
							labelsReplaced: labels.replaced.sorted(),
							labelsBoundAbove: numbers.labels(numbered: labelsOfPlace.boundAbove).sorted(),
							wrappersHiddenByFields: labels.wrappersHiddenByFields.sorted(),
							boundFromCallersArgument: labelsOfPlace.boundFromCallersArgument.sorted(),
							bindsWhatItsWayDeclares: declarationsBound.areThoseOfItsWay,
							typesOffItsWay: declarationsBound.typesOffItsWay,
							indicesBound: declarationsBound.indicesBound,
							indicesNotBound: declarationsBound.indicesNotBound,
							labelsNotOnWay: [],
							indicesNotWithheld: labelsOfPlace.declarationsReplacedBesideOthersUncarried(numbers: numbers).map { indexByNumber[$0] }.sorted(),
						)
					}
					return place.listing(notHandedByPlainBuilder: notHanded(isSendable: false), notHandedBySendableBuilder: notHanded(isSendable: true))
				}
			},
			declarationsNotHanded: declarationsNotHanded,
		)
	}

	/// A number for each declaration that the ways to a plan's places withhold, and for each label of one. A declaration is hashed
	/// where a way tells of it, which reads its type's whole name, and what the ways to a place tell is then told apart by number.
	/// Held while one plan's record is made, or compared with the plan.
	fileprivate struct DeclarationNumbers {
		private(set) var declarations = [DeclarationNotHanded]()
		private(set) var labelNumbers = [Int]()
		private(set) var labels = [String]()

		mutating func number(of declaration: DeclarationNotHanded) -> Int {
			if let number = numberByDeclaration[declaration] {
				return number
			} else {
				let label = declaration.property.label
				let labelNumber = numberByLabel[label] ?? labels.count
				if labelNumber == labels.count {
					labels.append(label)
					numberByLabel[label] = labelNumber
				}
				numberByDeclaration[declaration] = declarations.count
				declarations.append(declaration)
				labelNumbers.append(labelNumber)
				return declarations.count - 1
			}
		}

		/// The labels of the declarations that `numbers` stand for.
		func labels(of numbers: Set<Int>) -> Set<String> {
			labels(numbered: Set(numbers.lazy.map { labelNumbers[$0] }))
		}

		/// The labels that `labelNumbers` stand for.
		func labels(numbered labelNumbers: Set<Int>) -> Set<String> {
			Set(labelNumbers.lazy.map { labels[$0] })
		}

		private var numberByDeclaration = [DeclarationNotHanded: Int]()
		private var numberByLabel = [String: Int]()
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason. Declarations and labels
	/// stand as the numbers that `DeclarationNumbers` gives them.
	private struct LabelsNotHanded {
		/// The declarations that a way to the place doesn’t carry as declared, of which it names the type that declares them.
		private(set) var declarationsWithheld = Set<Int>()
		/// The labels that another module's file says, of which nothing names the type that declares them.
		private var withheldByFiles = Set<Int>()
		/// The labels that the place itself carries no value under on a way that withholds them, by the root level of the builder
		/// that builds the place on that way.
		private var withheldWithoutField = [SeamSignature.ScopeEnum.Key: Set<Int>]()
		private var replaced = Set<Int>()
		/// The labels that the place carries a value under whose property a type farther up a way to it binds too.
		private(set) var boundAbove = Set<Int>()
		/// The shortest way to the place, where one builder leads there: the one whose types a module that reads the record goes by.
		var shortestWay: SeamSignature.Hole? {
			placesAdded.count == 1 ? placesAdded[0] : nil
		}

		/// Whether a place has nothing to list of these, whatever its levels say.
		var saysNothingToList: Bool {
			declarationsWithheld.isEmpty && withheldByFiles.isEmpty && boundAbove.isEmpty && replaced.isEmpty && wrappersHiddenByFields.isEmpty
		}

		/// The labels by name.
		func labelsOutOfReach(numbers: DeclarationNumbers) -> LabelsOutOfReach {
			LabelsOutOfReach(
				withheld: numbers.labels(numbered: withheldByFiles.union(declarationsWithheld.lazy.map { numbers.labelNumbers[$0] })),
				withheldWithoutField: withheldWithoutField.mapValues(numbers.labels(numbered:)),
				replaced: numbers.labels(numbered: replaced),
				boundAbove: numbers.labels(numbered: boundAbove),
				wrappersHiddenByFields: wrappersHiddenByFields,
			)
		}

		private var placesAdded = [SeamSignature.Hole]()
		/// The declarations of all of those labels.
		var declarations: Set<Int> {
			declarationsReplaced.isEmpty ? declarationsUncarried : declarationsUncarried.union(declarationsReplaced)
		}

		/// The declarations that the ways bind and replace again, of labels of which they withhold others: a module that reads the
		/// record withholds each declaration that the place binds of a label it is not handed, but for those that the place lists.
		func declarationsReplacedBesideOthersUncarried(numbers: DeclarationNumbers) -> [Int] {
			let declarationsReplacedAlone = declarationsReplaced.subtracting(declarationsUncarried)
			guard !declarationsReplacedAlone.isEmpty else { return [] }
			let labelsUncarried = Set(declarationsUncarried.lazy.map { numbers.labelNumbers[$0] })
			GenerationWork.record(declarationsUncarried.count + declarationsReplacedAlone.count, by: .readingLevelsRecords)
			return declarationsReplacedAlone.filter { labelsUncarried.contains(numbers.labelNumbers[$0]) }
		}

		private var declarationsUncarried = Set<Int>()
		private var declarationsReplaced = Set<Int>()
		private(set) var wrappersHiddenByFields = Set<Property>()
		/// Those withheld that a public mock binds from its caller's argument on some way.
		private var boundFromArgumentOnSomeWay = Set<Property>()
		/// The labels of which some way binds a declaration otherwise, each as often as a way does. Most places have one for each
		/// value around them, and no declaration from the argument to compare them with.
		private var labelsBoundOtherwise = [String]()

		/// The declarations that every way which withholds them binds from the argument of the mock's caller. Two of one label
		/// tell nothing apart at the place, so neither is among them.
		var boundFromCallersArgument: [Property] {
			guard !boundFromArgumentOnSomeWay.isEmpty else { return [] }
			let labelsBoundOtherwise = Set(labelsBoundOtherwise)
			return Dictionary(grouping: boundFromArgumentOnSomeWay, by: \.label).filter { $0.value.count == 1 && !labelsBoundOtherwise.contains($0.key) }.flatMap(\.value)
		}

		/// Adds what every way to `hole` says.
		mutating func add(_ hole: SeamSignature.Hole, numberingDeclarationsIn numbers: inout DeclarationNumbers) {
			placesAdded.append(hole)
			add(ofWaysTo: hole, builder: SeamSignature.ScopeEnum.rootKey(of: hole), numberingDeclarationsIn: &numbers)
		}

		/// Adds what the ways to `hole` say, each label as each way tells of it: the hole's own way of all labels, and each of its
		/// further facts of one, so that no list is copied into a way.
		private mutating func add(ofWaysTo hole: SeamSignature.Hole, builder: SeamSignature.ScopeEnum.Key, numberingDeclarationsIn numbers: inout DeclarationNumbers) {
			let fieldsByLabel = Dictionary(hole.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			declarationsUncarried.reserveCapacity(declarationsUncarried.count + hole.uncarriedDeclarations.count + hole.factsOfOtherWays.count)
			add(
				hole.uncarriedDeclarations,
				carried: { fieldsByLabel[$0] },
				at: hole,
				builder: builder,
				rebound: hole.cycleReentryDeclarations,
				reenteringCalls: hole.reenteringCallDeclarations,
				reenteringPlaces: hole.reenteringPlaceFields,
				hiddenByFields: hole.declarationsHiddenByFields,
				numberingDeclarationsIn: &numbers,
			)
			for facts in hole.factsOfOtherWays {
				let field = facts.fields.first
				add(
					facts.uncarriedDeclarations,
					carried: { _ in field },
					at: hole,
					builder: builder,
					rebound: facts.cycleReentryDeclarations,
					reenteringCalls: facts.reenteringCallDeclarations,
					reenteringPlaces: facts.reenteringPlaceFields,
					hiddenByFields: facts.declarationsHiddenByFields,
					numberingDeclarationsIn: &numbers,
				)
			}
		}

		/// Adds what one way to `hole` says of the labels of these lists.
		private mutating func add(
			_ uncarriedDeclarations: [SeamSignature.Hole.UncarriedDeclaration],
			carried: (String) -> SeamSignature.Hole.Field?,
			at hole: SeamSignature.Hole,
			builder: SeamSignature.ScopeEnum.Key,
			rebound: [SeamSignature.Hole.CycleReentryDeclaration],
			reenteringCalls: [SeamSignature.Hole.ReenteringCallDeclaration],
			reenteringPlaces: [SeamSignature.Hole.ReenteringPlaceField],
			hiddenByFields: [SeamSignature.Hole.DeclarationHiddenByField],
			numberingDeclarationsIn numbers: inout DeclarationNumbers,
		) {
			for declaration in uncarriedDeclarations {
				let number = numbers.number(of: DeclarationNotHanded(property: declaration.property, declaringType: declaration.declaringType))
				let labelNumber = numbers.labelNumbers[number]
				declarationsUncarried.insert(number)
				let field = carried(declaration.property.label)
				if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: hole) {
					replaced.insert(labelNumber)
				} else if field?.property != declaration.property {
					if declaration.isReadFromRecord {
						withheldByFiles.insert(labelNumber)
					} else {
						declarationsWithheld.insert(number)
					}
					if declaration.isBoundFromCallersArgument {
						boundFromArgumentOnSomeWay.insert(declaration.property)
					} else {
						labelsBoundOtherwise.append(declaration.property.label)
					}
					if field == nil {
						withheldWithoutField[builder, default: []].insert(labelNumber)
					}
					if case .boundByPassingUpSeam = declaration.reason, field?.isSeamParameter == true {
						addHidden(declaration.property)
					}
				} else {
					boundAbove.insert(labelNumber)
				}
			}
			for declaration in rebound {
				addReplaced(declaration.property, declaredBy: declaration.declaringType, numberingDeclarationsIn: &numbers)
			}
			for declaration in reenteringCalls {
				addReplaced(declaration.property, declaredBy: declaration.declaringType, numberingDeclarationsIn: &numbers)
			}
			for field in reenteringPlaces {
				addReplaced(field.carried.field.property, declaredBy: field.carried.field.declaringType, numberingDeclarationsIn: &numbers)
			}
			for declaration in hiddenByFields {
				addHidden(declaration.property)
			}
		}

		private mutating func addReplaced(_ property: Property, declaredBy type: TypeDescription, numberingDeclarationsIn numbers: inout DeclarationNumbers) {
			let number = numbers.number(of: DeclarationNotHanded(property: property, declaringType: type))
			replaced.insert(numbers.labelNumbers[number])
			declarationsReplaced.insert(number)
		}

		/// Adds `property`, whose declaration a parameter of the library that opens the place hides, where it is a wrapper: a
		/// receive of any other form reads the parameter, or an error says so.
		private mutating func addHidden(_ property: Property) {
			if property.asLazilyInstantiatedInstanceProperty != nil {
				wrappersHiddenByFields.insert(property)
			}
		}
	}

	/// A parameter of a type's builder function that a loop passes on.
	private struct LoopParameter: Hashable {
		let takingType: TypeDescription
		let property: Property
	}
}

extension StoredPublicMockPlan {
	/// The plan of `mockedType`'s public mock as its module's file holds it: `levelsRecord` says which places its builders reach.
	public init(_ plan: InFile) {
		let (holes, scopeEnums) = plan.levelsRecord.placesHandedToCallers()
		self.init(
			mockedType: plan.mockedType,
			parameters: plan.parameters,
			noTierParameters: plan.noTierParameters,
			tiers: plan.tiers,
			guardTypeName: plan.guardTypeName,
			holes: holes,
			builders: plan.levelsRecord.builders,
			scopeEnums: scopeEnums,
			receivers: plan.receivers,
			typesDeclaredEscaping: plan.typesDeclaredEscaping,
			recordInFile: plan.levelsRecord,
		)
	}

	/// The plan with its places in the order in which a module reads them from the file of the module that declares the mock. A
	/// module that is given that module's source computes the plan itself, whose places then stand in the order of the mock's
	/// tree, and the names in the code that calls the mock follow the order of the places. The file holds each place with the
	/// shortest way there, which can be another than the plan's own: each place is ordered by the file's
	/// (`Hole.wayOrderingPlaces`), and the plan's further ways to it follow. All else stays
	/// as computed, since the file says less of where a value is declared than an error names.
	func orderingPlacesAsItsModulesFile() -> Self {
		let placesInFile = levelsRecord.placesHandedToCallers().holes
		let listedByPlace = Dictionary(placesInFile.map { ($0.builtPlace, $0) }, uniquingKeysWith: { first, _ in first })
		return Self(
			mockedType: mockedType,
			parameters: parameters,
			noTierParameters: noTierParameters,
			tiers: tiers,
			guardTypeName: guardTypeName,
			holes: positions(ofPlacesInFile: placesInFile).map { position in
				listedByPlace[holes[position].builtPlace].map { holes[position].inModulesFile(listedAs: $0) } ?? holes[position]
			},
			builders: builders,
			scopeEnums: scopeEnums,
			receivers: receivers,
			typesDeclaredEscaping: typesDeclaredEscaping,
		)
	}

	/// The positions of the plan's places in the order of `placesInFile`, those read from its record, each followed by the further
	/// ways to it, then of any others.
	private func positions(ofPlacesInFile placesInFile: [SeamSignature.Hole]) -> [Int] {
		let positionByWay = Dictionary(holes.enumerated().map { ($0.element.fillKey, $0.offset) }, uniquingKeysWith: { first, _ in first })
		let positionByPlace = Dictionary(holes.enumerated().map { ($0.element.fillCaseKey, $0.offset) }, uniquingKeysWith: { first, _ in first })
		let positionsInFile = placesInFile.compactMap { positionByWay[$0.fillKey] ?? positionByPlace[$0.fillCaseKey] }
		let positionsByPlace = Dictionary(grouping: holes.indices) { holes[$0].builtPlace }
		return (positionsInFile.flatMap { [$0] + positionsByPlace[holes[$0].builtPlace, default: []] } + holes.indices).uniqued()
	}

	/// The plan with the record its module's file holds of it, or `nil` where a module that read the record would take a place for
	/// another than this plan, which its module's run computed, says it is. The record says once what a level hands on, for every
	/// way through the level, so it can't tell some ways apart, as those of the plain and of the `@Sendable` builder through one
	/// level that binds a value outside the `@Sendable` function. Where the lists of a place can tell what its levels say wrongly of it,
	/// as in a loop that several mocks enter, each at its own type, the record gets them; otherwise the file holds no plan of the mock,
	/// and a module that calls it computes the plan, as one that is given the source does: both write the same code.
	func holdingRecordForFile() -> Self? {
		var (record, reader) = recordInFile.map { ($0, LevelsRecord.WaysReader($0)) } ?? LevelsRecord.reading(self)
		if !saysOneThingOfEachPlace(in: record) {
			let waysInFile = reader.ways(to: nil)
			let ways = positions(ofPlacesInFile: waysInFile).map { holes[$0] }
			guard waysInFile.map(\.builtPlace).uniqued() == ways.map(\.builtPlace).uniqued() else { return nil }
			let waysByPlace = Dictionary(grouping: ways, by: \.builtPlace)
			var valuesInPlan = ValuesInPlan(waysByPlace: waysByPlace)
			guard var corrections = Self.corrections(of: waysInFile, toSay: &valuesInPlan) else { return nil }
			// Listing a label as withheld withholds each declaration of it, so the reading after tells which of them no way withholds.
			let correctionCount = 2
			for _ in 0..<correctionCount where !corrections.isEmpty {
				record = record.listing(corrections)
				reader.read(record)
				// What a place lists changes only what is read of that place.
				guard let correctionsLeft = Self.corrections(of: reader.ways(to: Set(corrections.keys)), toSay: &valuesInPlan) else { return nil }
				corrections = correctionsLeft
			}
			guard corrections.isEmpty else { return nil }
		}
		return Self(
			mockedType: mockedType,
			parameters: parameters,
			noTierParameters: noTierParameters,
			tiers: tiers,
			guardTypeName: guardTypeName,
			holes: holes,
			builders: builders,
			scopeEnums: scopeEnums,
			receivers: receivers,
			typesDeclaredEscaping: typesDeclaredEscaping,
			recordInFile: record,
		)
	}

	/// Whether one way, of one builder, leads to each place of the plan, and hands on or withholds each label once, as the one
	/// property that every level of `record` hands on under the label, with no plain builder beside a `@Sendable` one, which could
	/// share a level that only one of them leads to a place from: the record then says of the place what the plan does, with
	/// nothing to tell apart. Most mocks are such, and reading each place back costs as much as making the record.
	private func saysOneThingOfEachPlace(in record: LevelsRecord) -> Bool {
		guard Set(record.builders.lazy.map(\.enumKey.isSendable)).count <= 1, let propertyByLabel = record.propertyByLabel else { return false }
		return holes.allSatisfy { $0.isHandedEachLabelOnOneWayAtMost(asIn: propertyByLabel) }
			&& Set(GenerationWork.taking(holes, by: .readingLevelsRecords).lazy.map(\.fillCaseKey)).count == holes.count
	}

	/// What the record of which `waysInFile` are read has to say otherwise of each of their places for a module that reads it to hand
	/// the place what the plan's ways say: none where it reads them back, and `nil` where the record can't say it. The
	/// values are compared a place at a time, and no farther than to the first of which it can't: reading them back is a third of the
	/// work of a mock whose plan the record can't hold.
	private static func corrections(of waysInFile: [SeamSignature.Hole], toSay valuesInPlan: inout ValuesInPlan) -> [LevelsRecord.BuiltPlace: Correction]? {
		let waysByPlaceInFile = Dictionary(grouping: waysInFile, by: \.builtPlace)
		var corrections = [LevelsRecord.BuiltPlace: Correction]()
		for place in waysInFile.lazy.map(\.builtPlace).uniqued() {
			let waysInFile = waysByPlaceInFile[place, default: []]
			let ways = valuesInPlan.waysByPlace[place, default: []]
			// Most places read back as they are, which their lists tell without a set of either's values.
			guard !waysInFile.elementsEqual(ways, by: { $0.saysAtOnce(theValuesOf: $1) }) else { continue }
			let inFile = ValuesToldApart(on: waysInFile, numberingDeclarationsIn: &valuesInPlan.numbers)
			let inPlan = valuesInPlan.values(of: place)
			if inFile != inPlan {
				guard let correction = inFile.correction(toSay: inPlan, numbers: valuesInPlan.numbers) else { return nil }
				corrections[place] = correction
			} else if !ValuesNoListTells(on: waysInFile).tellTheSame(as: ValuesNoListTells(on: ways)) {
				return nil
			}
		}
		return corrections
	}

	/// What a plan's ways hand its places, each place's values read once however often a record of it is corrected.
	private struct ValuesInPlan {
		init(waysByPlace: [LevelsRecord.BuiltPlace: [SeamSignature.Hole]]) {
			self.waysByPlace = waysByPlace
		}

		let waysByPlace: [LevelsRecord.BuiltPlace: [SeamSignature.Hole]]
		/// The numbers of the declarations that the plan's places withhold, and of those that its record's do.
		var numbers = LevelsRecord.DeclarationNumbers()

		/// The values of `place`, whose declarations `numbers` holds.
		mutating func values(of place: LevelsRecord.BuiltPlace) -> ValuesToldApart {
			if let values = valuesByPlace[place] {
				return values
			} else {
				let values = ValuesToldApart(on: waysByPlace[place, default: []], numberingDeclarationsIn: &numbers)
				valuesByPlace[place] = values
				return values
			}
		}

		private var valuesByPlace = [LevelsRecord.BuiltPlace: ValuesToldApart]()
	}

	/// The values that ways hand a place and those they withhold, of which a record's place can list what its levels say wrongly.
	/// Neither why a value is out of reach nor where it is declared counts, which only an error names.
	private struct ValuesToldApart: Equatable {
		/// The values of all `ways` of one builder to a place.
		init(on ways: [SeamSignature.Hole], numberingDeclarationsIn numbers: inout LevelsRecord.DeclarationNumbers) {
			var fields = Set<Property>()
			for way in ways {
				let fieldsOfEveryWay = way.fieldsOfEveryWay
				let uncarriedDeclarations = way.uncarriedDeclarationsOfEveryWay
				GenerationWork.record(fieldsOfEveryWay.count + uncarriedDeclarations.count, by: .readingLevelsRecords)
				// A set that grows hashes each value again, which reads its type's whole name.
				fields.reserveCapacity(fields.count + fieldsOfEveryWay.count)
				fields.formUnion(fieldsOfEveryWay.lazy.map(\.property))
				declarationsNotHanded.reserveCapacity(declarationsNotHanded.count + uncarriedDeclarations.count)
				for declaration in uncarriedDeclarations {
					declarationsNotHanded.insert(numbers.number(of: LevelsRecord.DeclarationNotHanded(property: declaration.property, declaringType: declaration.declaringType)))
				}
			}
			// A fill that receives a value only if available takes either form of it, and one that requires it can’t be handed the
			// optional, so the plain form beside the optional one says nothing.
			self.fields = fields.contains { $0.typeDescription.isOptional } ? fields.filter { $0.typeDescription.isOptional || !fields.contains($0.asOptionalProperty) } : fields
		}

		/// The fields some way hands the place.
		private let fields: Set<Property>
		/// The numbers of the declarations some way withholds.
		private var declarationsNotHanded = Set<Int>()

		/// What a record of which these values are read has to list for `values` to be read of it, or `nil` where they hand the place
		/// other values, or differ in what no list tells.
		func correction(toSay values: Self, numbers: LevelsRecord.DeclarationNumbers) -> Correction? {
			let labelsSaid = values.labelsSaid(numbers: numbers)
			GenerationWork.record(fields.count + declarationsNotHanded.count, by: .readingLevelsRecords)
			let declarationsWithheld = values.declarationsNotHanded.subtracting(declarationsNotHanded)
			let labelsWithheld = numbers.labels(of: declarationsWithheld)
			let correction = Correction(
				labelsNotOnWay: self.labelsSaid(numbers: numbers).subtracting(labelsSaid),
				declarationsNotWithheld: Set(declarationsNotHanded.subtracting(values.declarationsNotHanded).lazy.map { numbers.declarations[$0] }.filter { labelsSaid.contains($0.property.label) }),
				labelsWithheld: labelsWithheld,
				labelsWithheldOfSomeType: labelsWithheld.intersection(numbers.labels(of: declarationsNotHanded)),
				typesWithheld: Set(declarationsWithheld.lazy.map { numbers.declarations[$0].declaringType }),
			)
			let correctsFields = values.fields.isSubset(of: fields) && fields.subtracting(values.fields).allSatisfy { correction.labelsNotOnWay.contains($0.label) }
			return correctsFields && !correction.isEmpty ? correction : nil
		}

		/// The labels under which some way hands the place a value or binds one that it does not hand.
		private func labelsSaid(numbers: LevelsRecord.DeclarationNumbers) -> Set<String> {
			numbers.labels(of: declarationsNotHanded).union(fields.lazy.map(\.label))
		}
	}

	/// What else decides which reads a fill of a place may make and what they give it, which no list of a record's place tells: read
	/// only of a place whose values are the same (`ValuesToldApart`).
	private struct ValuesNoListTells {
		/// The values of all `ways` of one builder to a place.
		init(on ways: [SeamSignature.Hole]) {
			for place in ways {
				let uncarriedDeclarations = place.uncarriedDeclarationsOfEveryWay
				GenerationWork.record(uncarriedDeclarations.count, by: .readingLevelsRecords)
				boundByLabelNotHanded.formUnion(place.labelsNoFillIsHandedOnSomeWay)
				for declaration in uncarriedDeclarations where declaration.isBoundFromCallersArgument {
					boundFromCallersArgument.insert(declaration.property)
				}
				let labelsOnFirstWay = Set(place.fields.lazy.map(\.property.label))
				for facts in place.factsOfOtherWays {
					if facts.fields.isEmpty {
						if labelsOnFirstWay.contains(facts.label) {
							labelsSomeOtherWayLacks.insert(facts.label)
						}
					} else if !labelsOnFirstWay.contains(facts.label) {
						labelsFirstWayLacks.insert(facts.label)
					}
				}
				for way in place.waysFromOtherRoot.flatMap(\.ways) {
					let labelsOnWay = Set(way.fields.lazy.map(\.property.label))
					labelsSomeOtherWayLacks.formUnion(labelsOnFirstWay.subtracting(labelsOnWay))
					labelsFirstWayLacks.formUnion(labelsOnWay.subtracting(labelsOnFirstWay))
				}
				wrappersHidden.formUnion(place.declarationsHiddenByFieldsOnEveryWay.lazy.map(\.property).filter { $0.asLazilyInstantiatedInstanceProperty != nil })
				isLeftNil = isLeftNil || place.declarationLeavingNil != nil
			}
		}

		/// Whether a fill makes the same reads of a place of which `other` is told.
		///
		/// Which of the ways the place is told of first is no fact of it: a record is read from the shortest, and a plan from the one
		/// that leads through the types declared first. So two that start with other ways tell the same where the same labels are
		/// lacking on some way.
		func tellTheSame(as other: Self) -> Bool {
			boundByLabelNotHanded.tellsTheSame(as: other.boundByLabelNotHanded)
				&& boundFromCallersArgument == other.boundFromCallersArgument
				&& wrappersHidden == other.wrappersHidden
				&& isLeftNil == other.isLeftNil
				&& (labelsSomeOtherWayLacks == other.labelsSomeOtherWayLacks
					|| labelsSomeOtherWayLacks.union(labelsFirstWayLacks) == other.labelsSomeOtherWayLacks.union(other.labelsFirstWayLacks))
		}

		/// The labels on the first way that some other way hands nothing under, and those of the other ways that the first lacks.
		private var labelsSomeOtherWayLacks = Set<String>()
		private var labelsFirstWayLacks = Set<String>()
		/// What the ways bind of the labels no fill is handed on one of them.
		private var boundByLabelNotHanded = SeamSignature.Hole.LabelsNotHanded()
		private var boundFromCallersArgument = Set<Property>()
		private var wrappersHidden = Set<Property>()
		private var isLeftNil = false
	}

	/// What a record's place lists besides what it says, so that a module reads of it what the ways of a mock's plan to it hand on
	/// and withhold (`LevelsRecord.Place.NotHanded`).
	fileprivate struct Correction {
		let labelsNotOnWay: Set<String>
		let declarationsNotWithheld: Set<LevelsRecord.DeclarationNotHanded>
		let labelsWithheld: Set<String>
		/// Those of `labelsWithheld` that the record withholds as another type declares them.
		let labelsWithheldOfSomeType: Set<String>
		/// The types that declare what the ways withhold and the record does not.
		let typesWithheld: Set<TypeDescription>

		var isEmpty: Bool {
			labelsNotOnWay.isEmpty && declarationsNotWithheld.isEmpty && labelsWithheld.isEmpty
		}
	}

	/// What a module info file holds of the plan's builders.
	public var levelsRecord: LevelsRecord {
		recordInFile ?? LevelsRecord(of: self)
	}
}

extension SeamSignature.Hole {
	fileprivate var builtPlace: LevelsRecord.BuiltPlace {
		LevelsRecord.BuiltPlace(caseKey: fillCaseKey, isSendable: isSendable)
	}

	/// The types that declare what is on the way to the place.
	fileprivate var typesDeclaringOnWay: [TypeDescription] {
		(passedUpRoute + declaredSitePath).compactMap(\.declaringType) + [ownerType]
	}

	/// Whether `bound`, indices of `declarations`, are those of their labels that the types on the way to the place declare, but for
	/// those whose values the place carries. The way is read from the place on, and no farther than to a type that tells them apart.
	fileprivate func declares(_ bound: LevelsRecord.DeclarationsOfSharedLabels, of declarations: [LevelsRecord.DeclarationNotHanded], inTypesDeclaring indicesByType: [TypeDescription: [Int]]) -> Bool {
		let fieldsByLabel = Dictionary(grouping: fields, by: \.property.label)
		var typesRead = Set<TypeDescription>()
		var declaredOnWayCount = 0
		for type in typesDeclaringOnWay.reversed() where typesRead.insert(type).inserted {
			GenerationWork.record(1, by: .readingLevelsRecords)
			for index in indicesByType[type] ?? [] where bound.bindsLabel(ofDeclarationAt: index) {
				let declaration = declarations[index]
				guard fieldsByLabel[declaration.property.label]?.contains(where: { $0.property == declaration.property && $0.declaringType == declaration.declaringType }) != true else { continue }
				guard bound.indices.contains(index) else { return false }
				declaredOnWayCount += 1
			}
		}
		return declaredOnWayCount == bound.indices.count
	}

	/// Whether the lists of both places alone tell that a fill is handed the same at each: one way leads to each, on which they say
	/// the same, whatever the order of the values withheld.
	fileprivate func saysAtOnce(theValuesOf place: Self) -> Bool {
		guard hasOneWay, place.hasOneWay, property == place.property else { return false }
		GenerationWork.record(fields.count, by: .readingLevelsRecords)
		return fields.elementsEqual(place.fields) { $0.property == $1.property }
			&& reenteringCallDeclarations.elementsEqual(place.reenteringCallDeclarations) { $0.property == $1.property }
			&& reenteringPlaceFields.elementsEqual(place.reenteringPlaceFields) { $0.carried.field.property == $1.carried.field.property }
			&& declarationsHiddenByFields.elementsEqual(place.declarationsHiddenByFields) { $0.property == $1.property }
			&& withholds(theDeclarationsOf: place)
			&& loopsBind(whatThoseOnTheWayTo: place)
	}

	/// Whether loops on the one way to the place bind what those on the way to `place` do, for places that are handed and withhold
	/// the same. A record names what each type on the way makes anew, and a plan what each round does, so that one can name a value
	/// more that its way binds outside the loop too: no fill can tell, as long as the loops bind something of the same labels.
	private func loopsBind(whatThoseOnTheWayTo place: Self) -> Bool {
		guard !cycleReentryDeclarations.elementsEqual(place.cycleReentryDeclarations, by: { $0.property == $1.property }) else { return true }
		GenerationWork.record(cycleReentryDeclarations.count + place.cycleReentryDeclarations.count, by: .readingLevelsRecords)
		let propertiesBound = Set(cycleReentryDeclarations.lazy.map(\.property))
		let propertiesBoundOfPlace = Set(place.cycleReentryDeclarations.lazy.map(\.property))
		var propertiesOfOne = propertiesBound.symmetricDifference(propertiesBoundOfPlace)
		// The place's own property tells where a loop leaves it `nil` (`declarationLeavingNil`).
		guard !propertiesOfOne.contains(property) else { return false }
		let labelsOfBoth = Set(propertiesBound.intersection(propertiesBoundOfPlace).lazy.map(\.label))
		guard propertiesOfOne.allSatisfy({ labelsOfBoth.contains($0.label) }) else { return false }
		for declaration in uncarriedDeclarations where !propertiesOfOne.isEmpty {
			GenerationWork.record(1, by: .readingLevelsRecords)
			propertiesOfOne.remove(declaration.property)
		}
		return propertiesOfOne.isEmpty
	}

	/// Whether the place's one way withholds the declarations of `place`'s, in whatever order. A record lists them sorted and a plan by
	/// the mock that withholds them, so each is looked for among those not yet found from where the one before it was, and none for
	/// longer than a few walks of the list take in all: the caller compares sets of them where this can't tell.
	private func withholds(theDeclarationsOf place: Self) -> Bool {
		let count = uncarriedDeclarations.count
		guard count == place.uncarriedDeclarations.count else { return false }
		var isFound = [Bool](repeating: false, count: count)
		var position = 0
		var stepsLeft = 8 * count
		var comparisonCount = 0
		defer { GenerationWork.record(comparisonCount, by: .readingLevelsRecords) }
		return place.uncarriedDeclarations.allSatisfy { declarationOfPlace in
			for _ in 0..<min(count, stepsLeft) {
				let candidate = position
				position = candidate + 1 == count ? 0 : candidate + 1
				stepsLeft -= 1
				guard !isFound[candidate] else { continue }
				comparisonCount += 1
				let declaration = uncarriedDeclarations[candidate]
				if declaration.property == declarationOfPlace.property,
				   declaration.declaringType == declarationOfPlace.declaringType,
				   declaration.isBoundFromCallersArgument == declarationOfPlace.isBoundFromCallersArgument,
				   isNearerThanFields(declaration) == place.isNearerThanFields(declarationOfPlace)
				{
					isFound[candidate] = true
					return true
				}
			}
			return false
		}
	}

	private var hasOneWay: Bool {
		factsOfOtherWays.isEmpty && waysFromOtherRoot.isEmpty
	}

	/// Whether the place has one way, which hands it the property of `propertyByLabel` under each label or withholds the one
	/// declaration of it, and none hidden, replaced where a loop reenters, or bound from the argument of a mock's caller.
	fileprivate func isHandedEachLabelOnOneWayAtMost(asIn propertyByLabel: [String: Property]) -> Bool {
		guard hasOneWay, cycleReentryDeclarations.isEmpty, reenteringCallDeclarations.isEmpty, reenteringPlaceFields.isEmpty, declarationsHiddenByFields.isEmpty else { return false }
		var labels = Set<String>()
		return GenerationWork.taking(fields, by: .readingLevelsRecords).allSatisfy { labels.insert($0.property.label).inserted && propertyByLabel[$0.property.label] == $0.property }
			&& GenerationWork.taking(uncarriedDeclarations, by: .readingLevelsRecords).allSatisfy { !$0.isBoundFromCallersArgument && labels.insert($0.property.label).inserted }
	}
}

extension LevelsRecord {
	/// The record with what each place of `corrections` has to list besides.
	fileprivate func listing(_ corrections: [BuiltPlace: StoredPublicMockPlan.Correction]) -> Self {
		let indexByDeclaration = Dictionary(zip(declarationsNotHanded, declarationsNotHanded.indices), uniquingKeysWith: { first, _ in first })
		return Self(
			builders: builders,
			levels: levels.map { level in
				level.mappingPlaces { member, place in
					let caseKey = level.fillCaseKey(of: member)
					func listing(_ notHanded: Place.NotHanded, isSendable: Bool) -> Place.NotHanded {
						if let correction = corrections[BuiltPlace(caseKey: caseKey, isSendable: isSendable)] {
							Place.NotHanded(
								// A label that the place says of some type on its way already needs only the other types that declare it.
								labelsWithheld: (notHanded.bindsWhatItsWayDeclares ? correction.labelsWithheld.subtracting(correction.labelsWithheldOfSomeType) : correction.labelsWithheld).union(notHanded.labelsWithheld).sorted(),
								labelsReplaced: notHanded.labelsReplaced,
								labelsBoundAbove: notHanded.labelsBoundAbove,
								wrappersHiddenByFields: notHanded.wrappersHiddenByFields,
								boundFromCallersArgument: notHanded.boundFromCallersArgument,
								bindsWhatItsWayDeclares: notHanded.bindsWhatItsWayDeclares,
								typesOffItsWay: notHanded.bindsWhatItsWayDeclares ? correction.typesWithheld.union(notHanded.typesOffItsWay).sorted() : [],
								indicesBound: notHanded.indicesBound,
								indicesNotBound: notHanded.indicesNotBound,
								labelsNotOnWay: correction.labelsNotOnWay.union(notHanded.labelsNotOnWay).sorted(),
								indicesNotWithheld: Set(correction.declarationsNotWithheld.lazy.compactMap { indexByDeclaration[$0] }).union(notHanded.indicesNotWithheld).sorted(),
							)
						} else {
							notHanded
						}
					}
					return place.listing(notHandedByPlainBuilder: listing(place.notHandedByPlainBuilder, isSendable: false), notHandedBySendableBuilder: listing(place.notHandedBySendableBuilder, isSendable: true))
				}
			},
			declarationsNotHanded: declarationsNotHanded,
		)
	}

	/// The property that the record's levels hand on under each label, or `nil` where they hand on two under one label, as a
	/// value and its optional, or where two declarations of one label are withheld.
	fileprivate var propertyByLabel: [String: Property]? {
		guard zip(declarationsNotHanded, declarationsNotHanded.dropFirst()).allSatisfy({ $0.property.label != $1.property.label }) else { return nil }
		var propertyByLabel = [String: Property]()
		for level in levels {
			for member in level.members {
				guard let values = member.values else { continue }
				for field in GenerationWork.taking(values.fields, by: .readingLevelsRecords) where propertyByLabel.updateValue(field.property, forKey: field.property.label).map({ $0 != field.property }) == true {
					return nil
				}
			}
		}
		return propertyByLabel
	}
}

extension LevelsRecord.Kind {
	/// The kind of `enumCase`, the first of whose places that the signature lists `placeAt` holds.
	fileprivate init(of enumCase: SeamSignature.ScopeEnum.Case, placeAt: (SeamSignature.Hole.Site) -> SeamSignature.Hole?) {
		switch enumCase.kind {
		case let .place(sites):
			self = .place(sites.lazy.compactMap(placeAt).first.map(LevelsRecord.Place.init(of:)))
		case let .nested(enumKey, enumType, isIndirect):
			self = .nested(level: enumKey, levelType: enumType, isIndirect: isIndirect)
		case let .inner(enumKey, enumType, isIndirect):
			self = .inner(level: enumKey, levelType: enumType, isIndirect: isIndirect)
		case let .fill(innerKey, innerEnumType, enumKey, enumType, isIndirect):
			self = .fill(innerLevel: innerKey, innerLevelType: innerEnumType, level: enumKey, levelType: enumType, isIndirect: isIndirect)
		}
	}
}

extension LevelsRecord.Place {
	fileprivate init(of hole: SeamSignature.Hole) {
		self.init(
			ownerType: hole.ownerType,
			property: hole.property,
			instantiatedType: hole.instantiatedType,
			declarationLocation: hole.declarationLocation,
			erasedToConcreteExistential: hole.erasedToConcreteExistential,
			declaringModuleNames: hole.declaringModuleNames,
			libraryModule: hole.scopeSeamModule,
			tierAccess: hole.tierAccess,
			accessCause: hole.accessCause,
			notHandedByPlainBuilder: .none,
			notHandedBySendableBuilder: .none,
		)
	}

	/// The place with the labels nothing else of the record says.
	func listing(notHandedByPlainBuilder: NotHanded, notHandedBySendableBuilder: NotHanded) -> Self {
		Self(ownerType: ownerType, property: property, instantiatedType: instantiatedType, declarationLocation: declarationLocation, erasedToConcreteExistential: erasedToConcreteExistential, declaringModuleNames: declaringModuleNames, libraryModule: libraryModule, tierAccess: tierAccess, accessCause: accessCause, notHandedByPlainBuilder: notHandedByPlainBuilder, notHandedBySendableBuilder: notHandedBySendableBuilder)
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a parameter of the builder function of `type`.
	fileprivate func taken(byFunctionOf type: TypeDescription) -> Self {
		Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: type, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
	}
}

extension LevelsRecord.Level {
	/// The level with what `mappedPlace` makes of each place among its members.
	func mappingPlaces(_ mappedPlace: (LevelsRecord.Member, LevelsRecord.Place) -> LevelsRecord.Place) -> Self {
		Self(
			key: key,
			moduleName: moduleName,
			moduleNameOfSeamTypeAlias: moduleNameOfSeamTypeAlias,
			typeName: typeName,
			rootTypeName: rootTypeName,
			builderLabel: builderLabel,
			describesActor: describesActor,
			takesValuesPositionally: takesValuesPositionally,
			labelsWithheld: labelsWithheld,
			members: members.map { member in
				guard case let .place(place?) = member.kind else { return member }
				return LevelsRecord.Member(
					name: member.name,
					property: member.property,
					kind: .place(mappedPlace(member, place)),
					values: member.values,
					memberValuesTypeName: member.memberValuesTypeName,
					fillsPlaceNeverAskedForBefore: member.fillsPlaceNeverAskedForBefore,
					isLevelSentToActor: member.isLevelSentToActor,
					labelsOfSharedLazyValues: member.labelsOfSharedLazyValues,
				)
			},
		)
	}
}
