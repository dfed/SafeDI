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
	/// - Parameter librariesBeneath: What the files of the libraries of modules beneath say, as a run that reads the record
	///   finds them too. It is left out of the record.
	init(of signature: SeamSignature, librariesBeneath: LibrariesBeneath) {
		self.init(builders: signature.builders, scopeEnums: signature.scopeEnums, holes: signature.holes, librariesBeneath: librariesBeneath)
	}

	/// The record of the builders `mock()` takes in `plan`, made as a library's is.
	init(of plan: StoredPublicMockPlan) {
		self.init(builders: plan.builders, scopeEnums: plan.scopeEnums, holes: plan.holes, librariesBeneath: LibrariesBeneath())
	}

	private init(builders: [SeamSignature.Builder], scopeEnums: [SeamSignature.ScopeEnum], holes: [SeamSignature.Hole], librariesBeneath: LibrariesBeneath) {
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
				let labelsWithheld = !librariesBeneath.holds(scopeEnum.key.seamType) ? (labelsWithheldByType[scopeEnum.key.describedType ?? scopeEnum.key.seamType] ?? []).union(scopeEnum.labelsWithheld) : []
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
										takingTypes[LoopParameter(takingType: type, property: field.property)].map(field.taken(byFunctionOf:)) ?? field
									},
									labelsBoundLater: values.labelsBoundLater,
								)
							},
							memberValuesTypeName: enumCase.memberValuesTypeName,
						)
					},
				)
			},
			librariesBeneath: Self.librariesCalled(byLevels: scopeEnums, in: librariesBeneath),
		)
		self = record.listing(labelsNotHanded, besidesThoseOf: librariesBeneath)
	}

	/// The libraries of `librariesBeneath` that a level of another library among `scopeEnums` calls, each once, in the order
	/// the levels first call them.
	private static func librariesCalled(byLevels scopeEnums: [SeamSignature.ScopeEnum], in librariesBeneath: LibrariesBeneath) -> [TypeDescription] {
		var found = Set<TypeDescription>()
		return scopeEnums.filter { !librariesBeneath.holds($0.key.seamType) }.flatMap { scopeEnum in
			scopeEnum.cases.compactMap { enumCase in
				switch enumCase.kind {
				case .place, .nested: nil
				case let .inner(enumKey, _, _): enumKey.seamType
				case let .fill(innerKey, _, _, _, _): innerKey.seamType
				}
			}
		}.filter { librariesBeneath.holds($0) && found.insert($0).inserted }
	}

	/// The record with the labels of `labelsNotHanded`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), that
	/// neither a level on a way to the place nor a library beneath says, listed at the place.
	private func listing(_ labelsNotHanded: [String: LabelsNotHanded], besidesThoseOf librariesBeneath: LibrariesBeneath) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.withheldByType.isEmpty || !$0.value.withheldByFiles.isEmpty || !$0.value.replaced.isEmpty || !$0.value.wrappersHiddenByFields.isEmpty }) else { return self }
		let remaining = labelsNotSaid(
			of: labelsNotHanded.mapValues { LabelsOutOfReach(withheld: $0.withheldByType.values.reduce(into: $0.withheldByFiles) { $0.formUnion($1) }, withheldWithoutField: $0.withheldWithoutField, replaced: $0.replaced, wrappersHiddenByFields: $0.wrappersHiddenByFields) },
			librariesBeneath: librariesBeneath,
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
						guard case let .place(place?) = member.kind, case let caseKey = level.fillCaseKey(of: member), let labels = remaining[caseKey] else { return member }
						let boundFromCallersArgument = labelsNotHanded[caseKey]?.boundFromCallersArgument.sorted() ?? []
						return Member(
							name: member.name,
							property: member.property,
							kind: .place(place.listing(labelsWithheld: labels.withheld.sorted(), labelsReplaced: labels.replaced.sorted(), wrappersHiddenByFields: labels.wrappersHiddenByFields.sorted(), boundFromCallersArgument: boundFromCallersArgument)),
							values: member.values,
							memberValuesTypeName: member.memberValuesTypeName,
						)
					},
				)
			},
			librariesBeneath: self.librariesBeneath,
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
		/// Those withheld that a public mock binds from its caller's argument on some way, and the labels of the others.
		private var boundFromArgumentOnSomeWay = Set<Property>()
		private var labelsBoundOtherwise = Set<String>()

		/// The declarations that every way which withholds them binds from the argument of the mock's caller. Two of one label
		/// tell nothing apart at the place, so neither is among them.
		var boundFromCallersArgument: [Property] {
			Dictionary(grouping: boundFromArgumentOnSomeWay, by: \.label).values.compactMap { $0.count == 1 && !labelsBoundOtherwise.contains($0[0].label) ? $0[0] : nil }
		}

		/// Adds what every way to `hole` says.
		mutating func add(_ hole: SeamSignature.Hole) {
			for way in hole.ways {
				let carriedFields = Dictionary(way.fields.map { ($0.property.label, $0) }, uniquingKeysWith: { first, _ in first })
				let carried = carriedFields.mapValues(\.property)
				for declaration in way.uncarriedDeclarations {
					if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: way) {
						replaced.insert(declaration.property.label)
					} else if carried[declaration.property.label] != declaration.property {
						if declaration.isReadFromRecord {
							withheldByFiles.insert(declaration.property.label)
						} else {
							withheldByType[declaration.declaringType, default: []].insert(declaration.property.label)
						}
						if declaration.isBoundFromCallersArgument {
							boundFromArgumentOnSomeWay.insert(declaration.property)
						} else {
							labelsBoundOtherwise.insert(declaration.property.label)
						}
						if carried[declaration.property.label] == nil {
							withheldWithoutField[SeamSignature.ScopeEnum.rootKey(of: hole), default: []].insert(declaration.property.label)
						}
						if case .boundByPassingUpSeam = declaration.reason, carriedFields[declaration.property.label]?.isSeamParameter == true {
							addHidden(declaration.property)
						}
					}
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
		recordInFile ?? LevelsRecord(of: self, librariesBeneath: LibrariesBeneath())
	}

	/// The signature with the record its module's file holds, which leaves out what the files of
	/// the libraries of modules beneath say.
	func recorded(librariesBeneath: LibrariesBeneath) -> Self {
		Self(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: holes,
			builders: builders,
			scopeEnums: scopeEnums,
			typesDeclaredEscaping: typesDeclaredEscaping,
			recordInFile: LevelsRecord(of: self, librariesBeneath: librariesBeneath),
		)
	}

	/// The signature with the places and levels its record holds, read together with `librariesBeneath`, which holds every
	/// library that the record names (`LevelsRecord.librariesBeneath`).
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
			recordInFile: record,
		)
	}
}

extension StoredPublicMockPlan {
	/// The plan of `mockedType`'s public mock as its module's file holds it: `levelsRecord` says which places its builders reach.
	public init(mockedType: TypeDescription, parameters: [Parameter], noTierParameters: [Parameter], tiers: [AccessLevel], guardTypeName: String, levelsRecord: LevelsRecord, receivers: [Receiver], typesDeclaredEscaping: [TypeDescription]) {
		let (holes, scopeEnums) = levelsRecord.placesHandedToCallers(librariesBeneath: LibrariesBeneath())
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
