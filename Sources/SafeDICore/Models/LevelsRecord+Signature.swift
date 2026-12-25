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
	/// - Parameter signaturesBeneath: The signatures of the libraries of modules beneath, by type, as a run that reads the
	///   record finds them too. What they say is left out of the record.
	init(of signature: SeamSignature, signaturesBeneath: [TypeDescription: SeamSignature]) {
		self.init(builders: signature.builders, scopeEnums: signature.scopeEnums, holes: signature.holes, signaturesBeneath: signaturesBeneath)
	}

	/// The record of the builders `mock()` takes in `plan`, made as a library's is.
	init(of plan: StoredPublicMockPlan) {
		self.init(builders: plan.builders, scopeEnums: plan.scopeEnums, holes: plan.holes, signaturesBeneath: [:])
	}

	private init(builders: [SeamSignature.Builder], scopeEnums: [SeamSignature.ScopeEnum], holes: [SeamSignature.Hole], signaturesBeneath: [TypeDescription: SeamSignature]) {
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
				let labelsWithheld = signaturesBeneath[scopeEnum.key.seamType] == nil ? labelsWithheldByType[scopeEnum.key.describedType ?? scopeEnum.key.seamType] ?? [] : []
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
			librariesBeneath: Self.librariesCalled(byLevels: scopeEnums, in: signaturesBeneath),
		)
		self = record.listing(labelsNotHanded, besidesThoseOf: signaturesBeneath)
	}

	/// The libraries of `signaturesBeneath` that a level of another library among `scopeEnums` calls, each once, in the order
	/// the levels first call them.
	private static func librariesCalled(byLevels scopeEnums: [SeamSignature.ScopeEnum], in signaturesBeneath: [TypeDescription: SeamSignature]) -> [TypeDescription] {
		var found = Set<TypeDescription>()
		return scopeEnums.filter { signaturesBeneath[$0.key.seamType] == nil }.flatMap { scopeEnum in
			scopeEnum.cases.compactMap { enumCase in
				switch enumCase.kind {
				case .place, .nested: nil
				case let .inner(enumKey, _, _): enumKey.seamType
				case let .fill(innerKey, _, _, _, _): innerKey.seamType
				}
			}
		}.filter { signaturesBeneath[$0] != nil && found.insert($0).inserted }
	}

	/// The record with the labels of `labelsNotHanded`, by the case of the place (`SeamSignature.Hole.fillCaseKey`), that
	/// neither a level on a way to the place nor a library of `signaturesBeneath` says, listed at the place.
	private func listing(_ labelsNotHanded: [String: LabelsNotHanded], besidesThoseOf signaturesBeneath: [TypeDescription: SeamSignature]) -> Self {
		guard labelsNotHanded.contains(where: { !$0.value.withheldByType.isEmpty || !$0.value.replaced.isEmpty }) else { return self }
		let known = labelsOutOfReach(signaturesBeneath: signaturesBeneath)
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
						let key = level.fillCaseKey(of: member)
						guard case let .place(place?) = member.kind, let ofPlace = labelsNotHanded[key] else { return member }
						let withheld = ofPlace.withheldByType.values.reduce(into: Set<String>()) { $0.formUnion($1) }
						let knownOfPlace = known[key]
						return Member(
							name: member.name,
							property: member.property,
							kind: .place(place.listing(
								labelsWithheld: withheld.subtracting(knownOfPlace?.withheld ?? []).sorted(),
								labelsReplaced: ofPlace.replaced.subtracting(knownOfPlace?.replaced ?? []).sorted(),
							)),
							values: member.values,
							memberValuesTypeName: member.memberValuesTypeName,
						)
					},
				)
			},
			librariesBeneath: librariesBeneath,
		)
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason.
	private struct LabelsNotHanded {
		/// By the type that declares each.
		private(set) var withheldByType = [TypeDescription: Set<String>]()
		private(set) var replaced = Set<String>()

		/// Adds what every way to `hole` says.
		mutating func add(_ hole: SeamSignature.Hole) {
			for way in hole.ways {
				for declaration in way.uncarriedDeclarations {
					if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: way) {
						replaced.insert(declaration.property.label)
					} else {
						withheldByType[declaration.declaringType, default: []].insert(declaration.property.label)
					}
				}
				replaced.formUnion(way.cycleReentryDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringCallDeclarations.map(\.property.label))
				replaced.formUnion(way.reenteringPlaceFields.map(\.carried.field.property.label))
				replaced.formUnion(way.declarationsHiddenByFields.map(\.property.label))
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
	/// The signature of `seamType` as its library's file holds it: `levelsRecord` says which places its builders reach.
	public init(seamType: TypeDescription, parameters: [Parameter], tiers: [AccessLevel], noTierParameters: [Parameter], levelsRecord: LevelsRecord, typesDeclaredEscaping: Set<TypeDescription>) {
		self.init(seamType: seamType, parameters: parameters, tiers: tiers, noTierParameters: noTierParameters, levelsRecord: levelsRecord, signaturesBeneath: [:], typesDeclaredEscaping: typesDeclaredEscaping)
	}

	private init(seamType: TypeDescription, parameters: [Parameter], tiers: [AccessLevel], noTierParameters: [Parameter], levelsRecord: LevelsRecord, signaturesBeneath: [TypeDescription: SeamSignature], typesDeclaredEscaping: Set<TypeDescription>) {
		let (holes, scopeEnums) = levelsRecord.placesHandedToCallers(signaturesBeneath: signaturesBeneath)
		self.init(
			seamType: seamType,
			parameters: parameters,
			tiers: tiers,
			noTierParameters: noTierParameters,
			holes: holes,
			builders: levelsRecord.builders,
			scopeEnums: scopeEnums,
			typesDeclaredEscaping: typesDeclaredEscaping,
			caseIndexByHole: [Int](repeating: -1, count: holes.count),
			recordInFile: levelsRecord,
		)
	}

	/// What a module info file holds of the signature's builders.
	public var levelsRecord: LevelsRecord {
		recordInFile ?? LevelsRecord(of: self, signaturesBeneath: [:])
	}

	/// The signature with the record its module's file holds, which leaves out what `signaturesBeneath`, the signatures of the
	/// libraries of modules beneath by type, say.
	func recorded(signaturesBeneath: [TypeDescription: SeamSignature]) -> Self {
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
			recordInFile: LevelsRecord(of: self, signaturesBeneath: signaturesBeneath),
		)
	}

	/// The signature a file holds as `record`, its places read together with `signaturesBeneath`, which holds every library
	/// that `record` names (`LevelsRecord.librariesBeneath`).
	func reading(_ record: LevelsRecord, signaturesBeneath: [TypeDescription: SeamSignature]) -> Self {
		Self(seamType: seamType, parameters: parameters, tiers: tiers, noTierParameters: noTierParameters, levelsRecord: record, signaturesBeneath: signaturesBeneath, typesDeclaredEscaping: typesDeclaredEscaping)
	}
}

extension StoredPublicMockPlan {
	/// The plan of `mockedType`'s public mock as its module's file holds it: `levelsRecord` says which places its builders reach.
	public init(mockedType: TypeDescription, parameters: [Parameter], noTierParameters: [Parameter], tiers: [AccessLevel], guardTypeName: String, levelsRecord: LevelsRecord, receivers: [Receiver], typesDeclaredEscaping: [TypeDescription]) {
		let (holes, scopeEnums) = levelsRecord.placesHandedToCallers(signaturesBeneath: [:])
		self.init(
			mockedType: mockedType,
			parameters: parameters,
			noTierParameters: noTierParameters,
			tiers: tiers,
			guardTypeName: guardTypeName,
			holes: holes,
			builders: levelsRecord.builders,
			scopeEnums: scopeEnums,
			caseIndexByHole: [Int](repeating: -1, count: holes.count),
			receivers: receivers,
			typesDeclaredEscaping: typesDeclaredEscaping,
		)
	}

	/// What a module info file holds of the plan's builders.
	public var levelsRecord: LevelsRecord {
		LevelsRecord(of: self)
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
		)
	}

	/// The place with the labels nothing else of the record says.
	fileprivate func listing(labelsWithheld: [String], labelsReplaced: [String]) -> Self {
		Self(ownerType: ownerType, property: property, instantiatedType: instantiatedType, declarationLocation: declarationLocation, erasedToConcreteExistential: erasedToConcreteExistential, declaringModuleNames: declaringModuleNames, libraryModule: libraryModule, tierAccess: tierAccess, accessCause: accessCause, labelsWithheld: labelsWithheld, labelsReplaced: labelsReplaced)
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a parameter of the builder function of `type`.
	fileprivate func taken(byFunctionOf type: TypeDescription) -> Self {
		Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: type, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
	}
}
