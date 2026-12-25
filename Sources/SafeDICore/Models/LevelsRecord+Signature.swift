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

// What a library's file says of its builders, made from the signature its module's run computed.

extension LevelsRecord {
	/// The record of the builders `signature` takes. One look at each place the signature lists and each field it holds, and
	/// one at each case of its levels.
	///
	/// Every level's cases carry the property they are for: this module made them, or read them from another file.
	/// - Parameter libraries: The libraries of modules beneath that the record names. What their files say, a run that reads the
	///   record finds there too, and it is left out of the record.
	init(of signature: SeamSignature, libraries: LibrariesNamed) {
		var places = [SeamSignature.Hole.Site: SeamSignature.Hole]()
		var moduleNames = [TypeDescription: String]()
		// The parameters of each type's builder function that a loop passes on.
		var parametersByTakingType = [TypeDescription: Set<Property>]()
		var labelsNotHanded = [String: LabelsNotHanded]()
		for hole in signature.holes {
			places[hole.site] = hole
			labelsNotHanded[hole.fillCaseKey, default: LabelsNotHanded()].add(hole)
			for type in hole.typesOfEveryWay where moduleNames[type.type] == nil {
				moduleNames[type.type] = type.moduleName
			}
			for field in hole.fieldsOfEveryWay {
				if let takingType = field.parameterTakingType {
					parametersByTakingType[takingType, default: []].insert(field.property)
				}
			}
		}
		var labelsWithheldByType = [TypeDescription: Set<String>]()
		for notHanded in labelsNotHanded.values {
			labelsWithheldByType.merge(notHanded.withheldByType) { $0.union($1) }
		}
		let record = Self(
			builders: signature.builders,
			levels: signature.scopeEnums.map { scopeEnum in
				let labelsWithheld = libraries.library(scopeEnum.key.seamType) == nil ? labelsWithheldByType[scopeEnum.key.describedType ?? scopeEnum.key.seamType] ?? [] : []
				let type = scopeEnum.key.describedType ?? scopeEnum.key.seamType
				return Level(
					key: scopeEnum.key,
					moduleName: moduleNames[type],
					typeName: scopeEnum.typeName,
					rootTypeName: scopeEnum.rootTypeName,
					builderLabel: scopeEnum.builderLabel,
					takesValuesPositionally: scopeEnum.takesValuesPositionally,
					labelsWithheld: labelsWithheld.filter { label in
						scopeEnum.cases.contains { enumCase in
							enumCase.values.map { values in !values.labelsBoundLater.contains(label) && !values.fields.contains { $0.property.label == label } } ?? true
						}
					}.sorted(),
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
										parametersByTakingType[type]?.contains(field.property) == true ? field.taken(byFunctionOf: type) : field
									},
									labelsBoundLater: values.labelsBoundLater,
								)
							},
							memberValuesTypeName: enumCase.memberValuesTypeName,
						)
					},
				)
			},
			librariesCalled: libraries.called,
			librariesBeneath: libraries.beneath,
		)
		self = record.listing(labelsNotHanded, besidesThoseOf: libraries)
	}

	/// The record with the labels of `labelsNotHanded`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), that
	/// neither a level on a way to the place nor a library beneath says, listed at the place.
	private func listing(_ labelsNotHanded: [String: LabelsNotHanded], besidesThoseOf libraries: LibrariesNamed) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.withheldByType.isEmpty || !$0.value.replaced.isEmpty || !$0.value.wrappersHiddenByFields.isEmpty }) else { return self }
		let remaining = labelsNotSaid(
			of: labelsNotHanded.mapValues { LabelsOutOfReach(withheld: $0.withheldByType.values.reduce(into: Set()) { $0.formUnion($1) }, withheldWithoutField: $0.withheldWithoutField, replaced: $0.replaced, wrappersHiddenByFields: $0.wrappersHiddenByFields) },
			libraries: libraries,
		)
		return Self(
			builders: builders,
			levels: levels.map { level in
				Level(
					key: level.key,
					moduleName: level.moduleName,
					typeName: level.typeName,
					rootTypeName: level.rootTypeName,
					builderLabel: level.builderLabel,
					takesValuesPositionally: level.takesValuesPositionally,
					labelsWithheld: level.labelsWithheld,
					members: level.members.map { member in
						guard case let .place(place?) = member.kind, let labels = remaining[level.fillCaseKey(of: member)] else { return member }
						return Member(
							name: member.name,
							property: member.property,
							kind: .place(place.listing(labelsWithheld: labels.withheld.sorted(), labelsReplaced: labels.replaced.sorted(), wrappersHiddenByFields: labels.wrappersHiddenByFields.sorted())),
							values: member.values,
							memberValuesTypeName: member.memberValuesTypeName,
						)
					},
				)
			},
			librariesCalled: librariesCalled,
			librariesBeneath: librariesBeneath,
		)
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason.
	private struct LabelsNotHanded {
		/// By the type that declares each, those that a way to the place doesn’t carry as declared.
		private(set) var withheldByType = [TypeDescription: Set<String>]()
		/// Those that the place itself carries no value under on a way that withholds them.
		private(set) var withheldWithoutField = Set<String>()
		private(set) var replaced = Set<String>()
		private(set) var wrappersHiddenByFields = Set<Property>()

		/// Adds what every way to `hole` says, a place of the library's own signature. Work: the facts the hole holds, each once:
		/// a label's facts on one way depend on no other label's, so no way is put together (`SeamSignature.Hole.ways`).
		mutating func add(_ hole: SeamSignature.Hole) {
			let factsOfFirstWay = SeamSignature.Hole.FactsOfOtherWay(
				label: "",
				fields: hole.fields,
				uncarriedDeclarations: hole.uncarriedDeclarations,
				cycleReentryDeclarations: hole.cycleReentryDeclarations,
				reenteringCallDeclarations: hole.reenteringCallDeclarations,
				reenteringPlaceFields: hole.reenteringPlaceFields,
				declarationsHiddenByFields: hole.declarationsHiddenByFields,
				typesTakingParameters: [],
			)
			add(factsOfFirstWay, of: hole)
			for facts in hole.factsOfOtherWays {
				add(facts, of: hole)
			}
		}

		/// Adds `facts`, which a way to `hole` holds, each with every fact of its label there.
		private mutating func add(_ facts: SeamSignature.Hole.FactsOfOtherWay, of hole: SeamSignature.Hole) {
			let carriedFields = Dictionary(facts.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
			for declaration in facts.uncarriedDeclarations {
				let label = declaration.property.label
				let field = carriedFields[label]
				if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: hole) {
					replaced.insert(label)
				} else if field?.property != declaration.property {
					withheldByType[declaration.declaringType, default: []].insert(label)
					if field == nil {
						withheldWithoutField.insert(label)
					}
					if case .boundByPassingUpSeam = declaration.reason, field?.isSeamParameter == true {
						addHidden(declaration.property)
					}
				}
			}
			replaced.formUnion(facts.cycleReentryDeclarations.map(\.property.label))
			replaced.formUnion(facts.reenteringCallDeclarations.map(\.property.label))
			replaced.formUnion(facts.reenteringPlaceFields.map(\.carried.field.property.label))
			facts.declarationsHiddenByFields.map(\.property).forEach { addHidden($0) }
		}

		/// Adds `property`, whose declaration a parameter of the library that opens the place hides, where it is a wrapper: a
		/// receive of any other form reads the parameter, or an error says so.
		private mutating func addHidden(_ property: Property) {
			if property.asLazilyInstantiatedInstanceProperty != nil {
				wrappersHiddenByFields.insert(property)
			}
		}
	}
}

extension SeamSignature {
	/// The signature of `seamType` as its library's file holds it. It lists no places and no levels until a run reads them from
	/// `levelsRecord` with what the libraries beneath say (`reading(librariesBeneath:)`): a run reads those of the libraries
	/// it calls alone, and each once.
	public init(seamType: TypeDescription, parameters: [Parameter], tiers: [AccessLevel], noTierParameters: [Parameter], levelsRecord: LevelsRecord, typesDeclaredEscaping: Set<TypeDescription>) {
		self.init(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			builders: levelsRecord.builders,
			typesDeclaredEscaping: typesDeclaredEscaping,
			recordInFile: levelsRecord,
		)
	}

	/// What a module info file holds of the signature's builders.
	public var levelsRecord: LevelsRecord {
		recordInFile ?? LevelsRecord(of: self, libraries: LibrariesNamed())
	}

	/// The signature with the record its module's file holds, which leaves out what the files of
	/// the libraries of modules beneath say.
	/// - Parameter moduleNameOfLibrary: The module that declares a library of another module that the signature's module calls,
	///   or `nil` for one of its own.
	func recorded(librariesBeneath: LibrariesBeneath, moduleNameOfLibrary: (TypeDescription) -> String?) -> Self {
		Self(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: holes,
			builders: builders,
			scopeEnums: scopeEnums,
			typesDeclaredEscaping: typesDeclaredEscaping,
			places: places,
			caseIndexByHole: caseIndexByHole,
			recordInFile: LevelsRecord(of: self, libraries: librariesBeneath.named(by: self, moduleNameOfLibrary: moduleNameOfLibrary)),
		)
	}

	/// The signature with the places and levels its record holds, read together with `librariesBeneath`, which holds every
	/// library that the record names.
	func reading(librariesBeneath: LibrariesBeneath) -> Self {
		let record = levelsRecord
		let (holes, scopeEnums) = record.placesHandedToCallers(librariesBeneath: librariesBeneath)
		return Self(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: holes,
			builders: record.builders,
			scopeEnums: scopeEnums,
			typesDeclaredEscaping: typesDeclaredEscaping,
			caseIndexByHole: [Int](repeating: -1, count: holes.count),
			recordInFile: record,
		)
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
		)
	}

	/// The place with the labels nothing else of the record says.
	fileprivate func listing(labelsWithheld: [String], labelsReplaced: [String], wrappersHiddenByFields: [Property]) -> Self {
		Self(ownerType: ownerType, property: property, instantiatedType: instantiatedType, declarationLocation: declarationLocation, erasedToConcreteExistential: erasedToConcreteExistential, declaringModuleNames: declaringModuleNames, libraryModule: libraryModule, tierAccess: tierAccess, accessCause: accessCause, labelsWithheld: labelsWithheld, labelsReplaced: labelsReplaced, wrappersHiddenByFields: wrappersHiddenByFields)
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a parameter of the builder function of `type`.
	fileprivate func taken(byFunctionOf type: TypeDescription) -> Self {
		Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: type, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
	}
}
