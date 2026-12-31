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

	/// - Parameter declarationsBeneath: Those of places that `holes` lacks.
	fileprivate static func reading(builders: [SeamSignature.Builder], scopeEnums: [SeamSignature.ScopeEnum], holes: [SeamSignature.Hole], declarationsBeneath: [DeclarationNotHanded] = []) -> (record: Self, reader: WaysReader) {
		var places = [SeamSignature.Hole.Site: SeamSignature.Hole]()
		var moduleNames = [TypeDescription: String]()
		var takingTypes = [LoopParameter: TypeDescription]()
		var labelsNotHanded = [BuiltPlace: LabelsNotHanded]()
		for hole in holes {
			places[hole.site] = hole
			labelsNotHanded[hole.builtPlace, default: LabelsNotHanded()].add(hole)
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
		for notHanded in labelsNotHanded.values {
			labelsWithheldByType.merge(notHanded.withheldByType) { $0.union($1) }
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
						)
					},
				)
			},
			declarationsNotHanded: labelsNotHanded.values.reduce(into: Set(declarationsBeneath)) { $0.formUnion($1.declarations) }.sorted { ($0.property, $0.declaringType) < ($1.property, $1.declaringType) },
		)
		var reader = WaysReader(record)
		let listing = record.listing(labelsNotHanded, reader: &reader)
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
	private func listing(_ labelsNotHanded: [BuiltPlace: LabelsNotHanded], reader: inout WaysReader) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.withheldByType.isEmpty || !$0.value.withheldByFiles.isEmpty || !$0.value.boundAbove.isEmpty || !$0.value.replaced.isEmpty || !$0.value.wrappersHiddenByFields.isEmpty }) else { return self }
		let remaining = reader.labelsNotSaid(
			of: labelsNotHanded.mapValues { LabelsOutOfReach(withheld: $0.withheldByType.values.reduce($0.withheldByFiles) { $0.isEmpty ? $1 : $0.union($1) }, withheldWithoutField: $0.withheldWithoutField, replaced: $0.replaced, wrappersHiddenByFields: $0.wrappersHiddenByFields) },
		)
		// Most labels have one declaration, which each place that is not handed the label is not handed.
		let indicesOfSharedLabels = Dictionary(grouping: declarationsNotHanded.indices) { declarationsNotHanded[$0].property.label }.filter { $0.value.count > 1 }
		let indexByDeclaration = indicesOfSharedLabels.isEmpty ? [:] : Dictionary(zip(declarationsNotHanded, declarationsNotHanded.indices), uniquingKeysWith: { first, _ in first })
		let sharedDeclarationsByType = Dictionary(grouping: indicesOfSharedLabels.isEmpty ? [] : declarationsNotHanded.filter { indicesOfSharedLabels[$0.property.label] != nil }, by: \.declaringType)
		/// Whether the place binds what its way declares, and otherwise what it binds of the labels it binds something of, or what it
		/// does not where that is less.
		func declarationsBound(at labels: LabelsNotHanded, place: BuiltPlace) -> (areThoseOfItsWay: Bool, typesOffItsWay: [TypeDescription], indicesBound: [Int], indicesNotBound: [Int]) {
			guard !indicesOfSharedLabels.isEmpty else { return (false, [], [], []) }
			let boundByLabel = Dictionary(grouping: labels.declarations.lazy.filter { indicesOfSharedLabels[$0.property.label] != nil }, by: \.property.label)
			GenerationWork.record(labels.declarations.count, by: .readingLevelsRecords)
			guard boundByLabel.contains(where: { $0.value.count < (indicesOfSharedLabels[$0.key] ?? []).count }) else { return (false, [], [], []) }
			if let way = labels.shortestWay, way.declares(boundByLabel, inTypesDeclaring: sharedDeclarationsByType) {
				return (true, reader.typesOffShortestWay(to: place, declaring: boundByLabel, amongTypesOnWay: way.typesDeclaringOnWay), [], [])
			}
			var bound = [Int]()
			var notBound = [Int]()
			for (label, declarations) in boundByLabel {
				let indicesOfLabel = indicesOfSharedLabels[label] ?? []
				let indicesBound = declarations.compactMap { indexByDeclaration[$0] }
				if indicesBound.count <= indicesOfLabel.count / 2 {
					bound += indicesBound
				} else if indicesBound.count < indicesOfLabel.count {
					let indicesBound = Set(indicesBound)
					notBound += GenerationWork.taking(indicesOfLabel, by: .readingLevelsRecords).filter { !indicesBound.contains($0) }
				}
			}
			return (false, [], bound.sorted(), notBound.sorted())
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
							labelsBoundAbove: labelsOfPlace.boundAbove.sorted(),
							wrappersHiddenByFields: labels.wrappersHiddenByFields.sorted(),
							boundFromCallersArgument: labelsOfPlace.boundFromCallersArgument.sorted(),
							bindsWhatItsWayDeclares: declarationsBound.areThoseOfItsWay,
							typesOffItsWay: declarationsBound.typesOffItsWay,
							indicesBound: declarationsBound.indicesBound,
							indicesNotBound: declarationsBound.indicesNotBound,
							labelsNotOnWay: [],
							indicesNotWithheld: [],
						)
					}
					return place.listing(notHandedByPlainBuilder: notHanded(isSendable: false), notHandedBySendableBuilder: notHanded(isSendable: true))
				}
			},
			declarationsNotHanded: declarationsNotHanded,
		)
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason.
	fileprivate struct LabelsNotHanded {
		/// The labels that a way to the place does not carry as declared.
		var withheld: Set<String> {
			withheldByType.values.reduce(withheldByFiles) { $0.union($1) }
		}

		/// By the type that declares each, those that a way to the place doesn’t carry as declared.
		private(set) var withheldByType = [TypeDescription: Set<String>]()
		/// Those that another module's file says, of which nothing names the type that declares them.
		private(set) var withheldByFiles = Set<String>()
		/// Those that the place itself carries no value under on a way that withholds them, by the root level of the builder
		/// that builds the place on that way.
		private(set) var withheldWithoutField = [SeamSignature.ScopeEnum.Key: Set<String>]()
		private(set) var replaced = Set<String>()
		/// Those that the place carries a value under whose property a type farther up a way to it binds too.
		private(set) var boundAbove = Set<String>()
		/// The shortest way to the place, where one builder leads there: the one whose types a module that reads the record goes by.
		var shortestWay: SeamSignature.Hole? {
			placesAdded.count == 1 ? placesAdded[0] : nil
		}

		private var placesAdded = [SeamSignature.Hole]()
		/// The declarations of all of those labels.
		private(set) var declarations = Set<DeclarationNotHanded>()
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
		mutating func add(_ hole: SeamSignature.Hole) {
			placesAdded.append(hole)
			add(ofWaysTo: hole, builder: SeamSignature.ScopeEnum.rootKey(of: hole))
		}

		/// Adds what the ways to `hole` say, each label as each way tells of it: the hole's own way of all labels, and each of its
		/// further facts of one, so that no list is copied into a way.
		private mutating func add(ofWaysTo hole: SeamSignature.Hole, builder: SeamSignature.ScopeEnum.Key) {
			let fieldsByLabel = Dictionary(hole.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			// A set that grows hashes each declaration again, which reads its types' whole names.
			declarations.reserveCapacity(declarations.count + hole.uncarriedDeclarations.count + hole.factsOfOtherWays.count)
			add(
				hole.uncarriedDeclarations,
				carried: { fieldsByLabel[$0] },
				at: hole,
				builder: builder,
				rebound: hole.cycleReentryDeclarations,
				reenteringCalls: hole.reenteringCallDeclarations,
				reenteringPlaces: hole.reenteringPlaceFields,
				hiddenByFields: hole.declarationsHiddenByFields,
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
				)
			}
			for way in hole.waysFromOtherRoot {
				add(ofWaysTo: way, builder: builder)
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
		) {
			for declaration in uncarriedDeclarations {
				declarations.insert(DeclarationNotHanded(property: declaration.property, declaringType: declaration.declaringType))
				let field = carried(declaration.property.label)
				if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: hole) {
					replaced.insert(declaration.property.label)
				} else if field?.property != declaration.property {
					if declaration.isReadFromRecord {
						withheldByFiles.insert(declaration.property.label)
					} else {
						withheldByType[declaration.declaringType, default: []].insert(declaration.property.label)
					}
					if declaration.isBoundFromCallersArgument {
						boundFromArgumentOnSomeWay.insert(declaration.property)
					} else {
						labelsBoundOtherwise.append(declaration.property.label)
					}
					if field == nil {
						withheldWithoutField[builder, default: []].insert(declaration.property.label)
					}
					if case .boundByPassingUpSeam = declaration.reason, field?.isSeamParameter == true {
						addHidden(declaration.property)
					}
				} else {
					boundAbove.insert(declaration.property.label)
				}
			}
			for declaration in rebound {
				addReplaced(declaration.property, declaredBy: declaration.declaringType)
			}
			for declaration in reenteringCalls {
				addReplaced(declaration.property, declaredBy: declaration.declaringType)
			}
			for field in reenteringPlaces {
				addReplaced(field.carried.field.property, declaredBy: field.carried.field.declaringType)
			}
			for declaration in hiddenByFields {
				addHidden(declaration.property)
			}
		}

		private mutating func addReplaced(_ property: Property, declaredBy type: TypeDescription) {
			replaced.insert(property.label)
			declarations.insert(DeclarationNotHanded(property: property, declaringType: type))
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
	public init(mockedType: TypeDescription, parameters: [Parameter], noTierParameters: [Parameter], tiers: [AccessLevel], guardTypeName: String, levelsRecord: LevelsRecord, receivers: [Receiver], typesDeclaredEscaping: [TypeDescription], inFiles: LevelsRecordInFiles? = nil) {
		let (holes, scopeEnums) = levelsRecord.placesHandedToCallers()
		self.init(
			mockedType: mockedType,
			parameters: parameters,
			noTierParameters: noTierParameters,
			tiers: tiers,
			guardTypeName: guardTypeName,
			holes: holes,
			builders: levelsRecord.builders,
			scopeEnums: scopeEnums,
			receivers: receivers,
			typesDeclaredEscaping: typesDeclaredEscaping,
			recordInFile: levelsRecord,
			inFiles: inFiles,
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
	func holdingRecordForFile(declarationsBeneath: [LevelsRecord.DeclarationNotHanded] = []) -> Self? {
		var (record, reader) = recordInFile.map { ($0, LevelsRecord.WaysReader($0)) } ?? LevelsRecord.reading(builders: builders, scopeEnums: scopeEnums, holes: holes, declarationsBeneath: declarationsBeneath)
		// TRIAL: a wrong record, which the reading back has to find.
		if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_PLANT"] == "record" {
			record = record.sayingLess()
			reader.read(record)
		}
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

	/// TRIAL. How `record`, read as a caller reads it, differs in values from the plan: nothing, the places it says otherwise, or that no list cures it.
	func differencesInValues(of record: LevelsRecord) -> String {
		var reader = LevelsRecord.WaysReader(record)
		let waysInFile = reader.ways(to: nil)
		let waysByPlace = Dictionary(grouping: holes, by: \.builtPlace)
		let placesInFile = Set(waysInFile.map(\.builtPlace))
		guard placesInFile == Set(waysByPlace.keys) else { return "other places" }
		var valuesInPlan = ValuesInPlan(waysByPlace: waysByPlace)
		var texts = [String]()
		for place in waysInFile.lazy.map(\.builtPlace).uniqued() {
			let ways = waysInFile.filter { $0.builtPlace == place }
			if let corrections = Self.corrections(of: ways, toSay: &valuesInPlan) {
				if let correction = corrections[place] {
					texts.append("\(place.caseKey) \(correction)")
				}
			} else {
				texts.append("\(place.caseKey) no list cures")
			}
		}
		return texts.isEmpty ? "the same values" : texts.joined(separator: "; ")
	}

	/// TRIAL. Whether the plan hands each place besides those of `sites` what the plans it calls say of the place with what `additions` say of all, and
	/// keeps alike from each what those plans don't.
	private func handsPlacesFartherOff(than sites: Set<SeamSignature.Hole.Site>, whatPlansSay plansCalled: [StoredPublicMockPlan], with additions: LevelsRecordAdditions) -> Bool {
		/// The labels that some place is told of besides those that the called plan tells: each place is told of all of them.
		var withheldBesides = Set<String>()
		var replacedBesides = Set<String>()
		var boundAboveBesides = Set<String>()
		var labelsByPlace = [LevelsRecord.LabelsNotHanded]()
		/// Those of `notBound` that the places withhold which the called plan doesn't tell to: the same at each place, of which the nearest are
		/// read back.
		var notBoundWithheld: Set<LevelsRecord.DeclarationNotHanded>?
		func labels(_ ways: [SeamSignature.Hole]) -> LevelsRecord.LabelsNotHanded {
			ways.reduce(into: LevelsRecord.LabelsNotHanded()) { $0.add($1) }
		}
		var waysByPlaceCalled = [LevelsRecord.BuiltPlace: [SeamSignature.Hole]]()
		for plan in plansCalled {
			// The first plan that holds a level tells of it.
			waysByPlaceCalled.merge(Dictionary(grouping: plan.holes, by: \.builtPlace)) { first, _ in first }
		}
		let notBound = Set(additions.beneath.declarationsNotBound + additions.beneath.declarationsNotWithheld)
		let bound = additions.declarations.prefix(additions.addedCount).filter { !notBound.contains($0) }
		let agreesOnValues = Dictionary(grouping: holes.lazy.filter { !sites.contains($0.site) }, by: \.builtPlace).allSatisfy { place, ways in
			guard let waysCalled = waysByPlaceCalled[place] else { return false }
			let fields = Set(ways.lazy.flatMap(\.fieldsOfEveryWay).map(\.property))
			guard fields == Set(waysCalled.lazy.flatMap(\.fieldsOfEveryWay).map(\.property)) else { return false }
			let told = labels(ways)
			let toldByCalled = labels(waysCalled)
			guard told.wrappersHiddenByFields == toldByCalled.wrappersHiddenByFields,
			      told.boundFromCallersArgument == toldByCalled.boundFromCallersArgument,
			      told.replaced.isSuperset(of: toldByCalled.replaced),
			      told.boundAbove.isSuperset(of: toldByCalled.boundAbove),
			      told.withheld.isSuperset(of: toldByCalled.withheld)
			else { return false }
			withheldBesides.formUnion(told.withheld.subtracting(toldByCalled.withheld))
			replacedBesides.formUnion(told.replaced.subtracting(toldByCalled.replaced))
			boundAboveBesides.formUnion(told.boundAbove.subtracting(toldByCalled.boundAbove))
			labelsByPlace.append(told)
			let labelsHanded = Set(fields.lazy.map(\.label)).subtracting(toldByCalled.declarations.lazy.map(\.property.label))
			let besides = told.declarations.subtracting(toldByCalled.declarations).intersection(notBound)
			guard besides == notBoundWithheld ?? besides else { return false }
			notBoundWithheld = besides
			return told.declarations == toldByCalled.declarations.union(besides).union(bound.lazy.filter { !labelsHanded.contains($0.property.label) })
		}
		let withheld = Set(additions.beneath.labelsWithheld)
		let replaced = Set(additions.beneath.labelsReplaced)
		let boundAbove = Set(additions.beneath.labelsBoundAbove)
		return agreesOnValues
			&& withheldBesides.isSubset(of: withheld) && replacedBesides.isSubset(of: replaced) && boundAboveBesides.isSubset(of: boundAbove)
			&& labelsByPlace.allSatisfy { told in
				told.withheld.isSuperset(of: withheld) && told.replaced.isSuperset(of: replaced) && told.boundAbove.isSuperset(of: boundAbove)
			}
	}

	/// TRIAL. The plan as its file holds it by the plans it calls, of which only the levels near the mock are made and read back, or `nil` where it
	/// calls none or those levels tell that the rest can't be read by rule.
	func holdingAdditionsNearForFile(planCalled: (TypeDescription) -> StoredPublicMockPlan?) -> Self? {
		var keysByType = [TypeDescription: Set<SeamSignature.ScopeEnum.Key>]()
		var typesNamed = [TypeDescription: [TypeDescription]]()
		for scopeEnum in scopeEnums {
			keysByType[scopeEnum.key.seamType, default: []].insert(scopeEnum.key)
			typesNamed[scopeEnum.key.seamType, default: []] += scopeEnum.levelsNamed.lazy.map(\.seamType)
		}
		var typesSeen: Set<TypeDescription> = [mockedType]
		func types(namedBy types: [TypeDescription]) -> [TypeDescription] {
			types.flatMap { typesNamed[$0] ?? [] }.filter { typesSeen.insert($0).inserted }
		}
		let typesCalled = types(namedBy: [mockedType])
		let typesBeneath = types(namedBy: typesCalled)
		guard keysByType.count > 1 + typesCalled.count + typesBeneath.count else { return nil }
		let plansCalled = typesCalled.compactMap(planCalled)
		let called = plansCalled.compactMap(\.inFiles)
		guard called.count == typesCalled.count else { return nil }
		func keys(of types: [TypeDescription]) -> Set<SeamSignature.ScopeEnum.Key> {
			types.reduce(into: Set()) { $0.formUnion(keysByType[$1] ?? []) }
		}
		let ownKeys = keys(of: [mockedType])
		let keysCalled = keys(of: typesCalled)
		let near = ownKeys.union(keysCalled).union(keys(of: typesBeneath))
		let scopeEnumsNear = scopeEnums.filter { near.contains($0.key) }
		let sites = Set(scopeEnumsNear.lazy.flatMap(\.cases).flatMap(\.placeSites))
		let planNear = Self(mockedType: mockedType, parameters: parameters, noTierParameters: noTierParameters, tiers: tiers, guardTypeName: guardTypeName, holes: holes.filter { sites.contains($0.site) }, builders: builders, scopeEnums: scopeEnumsNear, receivers: receivers, typesDeclaredEscaping: typesDeclaredEscaping)
		guard let record = planNear.holdingRecordForFile(declarationsBeneath: LevelsRecordInFiles.declarations(ofPlansCalled: called))?.recordInFile,
		      let inFiles = LevelsRecordInFiles.additions(near: record, ownKeys: ownKeys, keysCalled: keysCalled, called: called),
		      handsPlacesFartherOff(than: Set(scopeEnums.lazy.filter { ownKeys.contains($0.key) || keysCalled.contains($0.key) }.flatMap(\.cases).flatMap(\.placeSites)), whatPlansSay: plansCalled, with: inFiles.additions)
		else { return nil }
		return Self(mockedType: mockedType, parameters: parameters, noTierParameters: noTierParameters, tiers: tiers, guardTypeName: guardTypeName, holes: holes, builders: builders, scopeEnums: scopeEnums, receivers: receivers, typesDeclaredEscaping: typesDeclaredEscaping, inFiles: inFiles)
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

	/// A number for each declaration that the ways to a plan's places withhold, and for each label of one. A declaration is hashed
	/// where a way tells of it, which reads its type's whole name, and what the ways to a place tell is then compared by number.
	/// Held while one record is compared with its plan.
	private struct DeclarationNumbers {
		private(set) var declarations = [LevelsRecord.DeclarationNotHanded]()
		private(set) var labelNumbers = [Int]()
		private(set) var labels = [String]()

		mutating func number(of declaration: LevelsRecord.DeclarationNotHanded) -> Int {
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
			Set(Set(numbers.lazy.map { labelNumbers[$0] }).lazy.map { labels[$0] })
		}

		private var numberByDeclaration = [LevelsRecord.DeclarationNotHanded: Int]()
		private var numberByLabel = [String: Int]()
	}

	/// What a plan's ways hand its places, each place's values read once however often a record of it is corrected.
	private struct ValuesInPlan {
		init(waysByPlace: [LevelsRecord.BuiltPlace: [SeamSignature.Hole]]) {
			self.waysByPlace = waysByPlace
		}

		let waysByPlace: [LevelsRecord.BuiltPlace: [SeamSignature.Hole]]
		/// The numbers of the declarations that the plan's places withhold, and of those that its record's do.
		var numbers = DeclarationNumbers()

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
		init(on ways: [SeamSignature.Hole], numberingDeclarationsIn numbers: inout DeclarationNumbers) {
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
		func correction(toSay values: Self, numbers: DeclarationNumbers) -> Correction? {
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
		private func labelsSaid(numbers: DeclarationNumbers) -> Set<String> {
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

	/// Whether `declarations`, by label, are those of their labels that the types on the way to the place declare, but for those
	/// whose values the place carries. The way is read from the place on, and no farther than to a type that tells them apart.
	fileprivate func declares(_ declarations: [String: [LevelsRecord.DeclarationNotHanded]], inTypesDeclaring declarationsByType: [TypeDescription: [LevelsRecord.DeclarationNotHanded]]) -> Bool {
		let fieldsByLabel = Dictionary(grouping: fields, by: \.property.label)
		var typesRead = Set<TypeDescription>()
		var declaredOnWayCount = 0
		for type in typesDeclaringOnWay.reversed() where typesRead.insert(type).inserted {
			GenerationWork.record(1, by: .readingLevelsRecords)
			for declaration in declarationsByType[type] ?? [] {
				guard let ofLabel = declarations[declaration.property.label], fieldsByLabel[declaration.property.label]?.contains(where: { $0.property == declaration.property && $0.declaringType == declaration.declaringType }) != true else { continue }
				guard ofLabel.contains(declaration) else { return false }
				declaredOnWayCount += 1
			}
		}
		return declaredOnWayCount == declarations.values.reduce(0) { $0 + $1.count }
	}

	/// Whether the lists of both places alone tell that a fill is handed the same at each: one way leads to each, on which they say
	/// the same, whatever the order of the values withheld.
	fileprivate func saysAtOnce(theValuesOf place: Self) -> Bool {
		guard hasOneWay, place.hasOneWay, property == place.property else { return false }
		GenerationWork.record(fields.count, by: .readingLevelsRecords)
		return fields.elementsEqual(place.fields) { $0.property == $1.property }
			&& cycleReentryDeclarations.elementsEqual(place.cycleReentryDeclarations) { $0.property == $1.property }
			&& reenteringCallDeclarations.elementsEqual(place.reenteringCallDeclarations) { $0.property == $1.property }
			&& reenteringPlaceFields.elementsEqual(place.reenteringPlaceFields) { $0.carried.field.property == $1.carried.field.property }
			&& declarationsHiddenByFields.elementsEqual(place.declarationsHiddenByFields) { $0.property == $1.property }
			&& withholds(theDeclarationsOf: place)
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
	init(of enumCase: SeamSignature.ScopeEnum.Case, placeAt: (SeamSignature.Hole.Site) -> SeamSignature.Hole?) {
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
				)
			},
		)
	}
}
