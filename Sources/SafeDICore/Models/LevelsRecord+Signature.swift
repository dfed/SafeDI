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
		self.init(builders: plan.builders, scopeEnums: plan.scopeEnums, holes: plan.holes)
	}

	private init(builders: [SeamSignature.Builder], scopeEnums: [SeamSignature.ScopeEnum], holes: [SeamSignature.Hole]) {
		var places = [SeamSignature.Hole.Site: SeamSignature.Hole]()
		var moduleNames = [TypeDescription: String]()
		var takingTypes = [LoopParameter: TypeDescription]()
		var labelsNotHanded = [String: LabelsNotHanded]()
		for hole in holes {
			places[hole.site] = hole
			labelsNotHanded[hole.fillCaseKey, default: LabelsNotHanded()].add(hole)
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
		)
		self = record.listing(labelsNotHanded)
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

	/// The record with the labels of `labelsNotHanded`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), that
	/// no level on a way to the place says, listed at the place.
	private func listing(_ labelsNotHanded: [String: LabelsNotHanded]) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.withheldByType.isEmpty || !$0.value.withheldByFiles.isEmpty || !$0.value.replaced.isEmpty || !$0.value.wrappersHiddenByFields.isEmpty }) else { return self }
		let remaining = labelsNotSaid(
			of: labelsNotHanded.mapValues { LabelsOutOfReach(withheld: $0.withheldByType.values.reduce($0.withheldByFiles) { $0.isEmpty ? $1 : $0.union($1) }, withheldWithoutField: $0.withheldWithoutField, replaced: $0.replaced, wrappersHiddenByFields: $0.wrappersHiddenByFields) },
		)
		return Self(
			builders: builders,
			levels: levels.map { level in
				Level(
					key: level.key,
					moduleName: level.moduleName,
					moduleNameOfSeamTypeAlias: level.moduleNameOfSeamTypeAlias,
					typeName: level.typeName,
					rootTypeName: level.rootTypeName,
					builderLabel: level.builderLabel,
					describesActor: level.describesActor,
					takesValuesPositionally: level.takesValuesPositionally,
					labelsWithheld: level.labelsWithheld,
					members: level.members.map { member in
						guard case let .place(place?) = member.kind, case let caseKey = level.fillCaseKey(of: member), let labels = remaining[caseKey] else { return member }
						let boundFromCallersArgument = labelsNotHanded[caseKey]?.boundFromCallersArgument.sorted() ?? []
						return Member(
							name: member.name,
							property: member.property,
							kind: .place(place.listing(labelsWithheld: labels.withheld.sorted(), labelsReplaced: labels.replaced.sorted(), wrappersHiddenByFields: labels.wrappersHiddenByFields.sorted(), boundFromCallersArgument: boundFromCallersArgument)),
							values: member.values,
							memberValuesTypeName: member.memberValuesTypeName,
							fillsPlaceNeverAskedForBefore: member.fillsPlaceNeverAskedForBefore,
							isLevelSentToActor: member.isLevelSentToActor,
						)
					},
				)
			},
		)
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason.
	private struct LabelsNotHanded {
		/// By the type that declares each, those that a way to the place doesn’t carry as declared.
		private(set) var withheldByType = [TypeDescription: Set<String>]()
		/// Those that another module's file says, of which nothing names the type that declares them.
		private(set) var withheldByFiles = Set<String>()
		/// Those that the place itself carries no value under on a way that withholds them, by the root level of the builder
		/// that builds the place on that way.
		private(set) var withheldWithoutField = [SeamSignature.ScopeEnum.Key: Set<String>]()
		private(set) var replaced = Set<String>()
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
			for way in hole.ways {
				let carriedFields = Dictionary(way.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
				var labelsWithoutField = Set<String>()
				for declaration in way.uncarriedDeclarations {
					if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: way) {
						replaced.insert(declaration.property.label)
					} else if carriedFields[declaration.property.label]?.property != declaration.property {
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
						if carriedFields[declaration.property.label] == nil {
							labelsWithoutField.insert(declaration.property.label)
						}
						if case .boundByPassingUpSeam = declaration.reason, carriedFields[declaration.property.label]?.isSeamParameter == true {
							addHidden(declaration.property)
						}
					}
				}
				if !labelsWithoutField.isEmpty {
					let builder = SeamSignature.ScopeEnum.rootKey(of: hole)
					withheldWithoutField[builder] = withheldWithoutField[builder]?.union(labelsWithoutField) ?? labelsWithoutField
				}
				replaced.formUnion(way.cycleReentryDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringCallDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringPlaceFields.map(\.carried.field.property.label))
				way.declarationsHiddenByFields.map(\.property).forEach { addHidden($0) }
			}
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
	public init(mockedType: TypeDescription, parameters: [Parameter], noTierParameters: [Parameter], tiers: [AccessLevel], guardTypeName: String, levelsRecord: LevelsRecord, receivers: [Receiver], typesDeclaredEscaping: [TypeDescription]) {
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
		)
	}

	/// The plan with its places in the order in which a module reads them from the file of the module that declares the mock. A
	/// module that is given that module's source computes the plan itself, whose places then stand in the order of the mock's
	/// tree, and the names in the code that calls the mock follow the order of the places. The file holds each place with the
	/// shortest way there, which can be another than the plan's own, whose further ways to the place come last. All else stays
	/// as computed, since the file says less of where a value is declared than an error names.
	func orderingPlacesAsItsModulesFile() -> Self {
		let positionByWay = Dictionary(holes.enumerated().map { ($0.element.fillKey, $0.offset) }, uniquingKeysWith: { first, _ in first })
		let positionByPlace = Dictionary(holes.enumerated().map { ($0.element.fillCaseKey, $0.offset) }, uniquingKeysWith: { first, _ in first })
		let positionsInFile = levelsRecord.placesHandedToCallers().holes.compactMap { positionByWay[$0.fillKey] ?? positionByPlace[$0.fillCaseKey] }
		return Self(
			mockedType: mockedType,
			parameters: parameters,
			noTierParameters: noTierParameters,
			tiers: tiers,
			guardTypeName: guardTypeName,
			holes: (positionsInFile + holes.indices).uniqued().map { holes[$0] },
			builders: builders,
			scopeEnums: scopeEnums,
			receivers: receivers,
			typesDeclaredEscaping: typesDeclaredEscaping,
		)
	}

	/// What a module info file holds of the plan's builders.
	public var levelsRecord: LevelsRecord {
		recordInFile ?? LevelsRecord(of: self)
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
			labelsWithheld: [],
			labelsReplaced: [],
			wrappersHiddenByFields: [],
			boundFromCallersArgument: [],
		)
	}

	/// The place with the labels nothing else of the record says.
	fileprivate func listing(labelsWithheld: [String], labelsReplaced: [String], wrappersHiddenByFields: [Property], boundFromCallersArgument: [Property]) -> Self {
		Self(ownerType: ownerType, property: property, instantiatedType: instantiatedType, declarationLocation: declarationLocation, erasedToConcreteExistential: erasedToConcreteExistential, declaringModuleNames: declaringModuleNames, libraryModule: libraryModule, tierAccess: tierAccess, accessCause: accessCause, labelsWithheld: labelsWithheld, labelsReplaced: labelsReplaced, wrappersHiddenByFields: wrappersHiddenByFields, boundFromCallersArgument: boundFromCallersArgument)
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a parameter of the builder function of `type`.
	fileprivate func taken(byFunctionOf type: TypeDescription) -> Self {
		Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: type, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
	}
}
