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
	public init(of signature: SeamSignature) {
		self.init(builders: signature.builders, scopeEnums: signature.scopeEnums, holes: signature.holes)
	}

	/// The record of the builders `mock()` takes in `plan`, made as a library's is.
	public init(of plan: StoredPublicMockPlan) {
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
		self.init(
			builders: builders,
			levels: scopeEnums.map { scopeEnum in
				let type = scopeEnum.key.describedType ?? scopeEnum.key.seamType
				return Level(
					key: scopeEnum.key,
					moduleName: moduleNames[type],
					typeName: scopeEnum.typeName,
					rootTypeName: scopeEnum.rootTypeName,
					builderLabel: scopeEnum.builderLabel,
					takesValuesPositionally: scopeEnum.takesValuesPositionally,
					members: scopeEnum.cases.compactMap { enumCase in
						guard let property = enumCase.property ?? enumCase.placeSites.first?.path.last else { return nil }
						return Member(
							name: enumCase.name,
							property: property,
							kind: Kind(of: enumCase, placeAt: { places[$0] }, labelsNotHanded: labelsNotHanded),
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
		)
	}

	/// The labels a place's ways declare that its fill cannot read from the place, whatever the reason.
	fileprivate struct LabelsNotHanded {
		private(set) var withheld = Set<String>()
		private(set) var replaced = Set<String>()

		/// Adds what every way to `hole` says.
		mutating func add(_ hole: SeamSignature.Hole) {
			for way in hole.ways {
				for declaration in way.uncarriedDeclarations {
					if case let .boundByPassingUpSeam(_, _, place) = declaration.reason, !place.isPresentation(of: way) {
						replaced.insert(declaration.property.label)
					} else {
						withheld.insert(declaration.property.label)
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
		let (holes, scopeEnums) = levelsRecord.placesHandedToCallers()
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
		)
	}

	/// What a module info file holds of the signature's builders.
	public var levelsRecord: LevelsRecord {
		LevelsRecord(of: self)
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
	fileprivate init(of enumCase: SeamSignature.ScopeEnum.Case, placeAt: (SeamSignature.Hole.Site) -> SeamSignature.Hole?, labelsNotHanded: [String: LevelsRecord.LabelsNotHanded]) {
		switch enumCase.kind {
		case let .place(sites):
			self = .place(sites.lazy.compactMap(placeAt).first.map { hole in
				LevelsRecord.Place(of: hole, labelsNotHanded: labelsNotHanded[hole.fillCaseKey] ?? LevelsRecord.LabelsNotHanded(), labelsBoundLater: enumCase.values?.labelsBoundLater ?? [])
			})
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
	fileprivate init(of hole: SeamSignature.Hole, labelsNotHanded: LevelsRecord.LabelsNotHanded, labelsBoundLater: Set<String>) {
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
			labelsWithheld: labelsNotHanded.withheld.subtracting(labelsBoundLater).sorted(),
			labelsReplaced: labelsNotHanded.replaced.sorted(),
		)
	}
}

extension SeamSignature.Hole.Field {
	/// The field as a parameter of the builder function of `type`.
	fileprivate func taken(byFunctionOf type: TypeDescription) -> Self {
		Self(property: property, access: access, accessCause: accessCause, declaringType: declaringType, declarationLocation: declarationLocation, isReceivedOnlyIfAvailable: isReceivedOnlyIfAvailable, parameterTakingType: type, deferral: deferral, bindsMemo: bindsMemo, isSeamParameter: isSeamParameter, isBoundByPublicMockRoot: isBoundByPublicMockRoot, seamParameterOrigin: seamParameterOrigin)
	}
}
