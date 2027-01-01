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

extension DependencyTreeGenerator {
	/// What this module’s trees read of other modules’ library types once they build inline those on account of which `error` was
	/// thrown, or `nil` where that is no way round the error.
	///
	/// A generated initializer of a library type can hand on a builder that keeps a value which nothing reads
	/// (`TypeBodies.valuesKeptUnread()`). Code that builds the library type itself holds only what it reads. This module can do so
	/// where it sees the same declaration of every type that the library type’s own module builds, and where no library type of
	/// its own builds one of them: the modules that call that type work out its signature from the library types it calls.
	/// The caller builds the trees again, once, and reports `error` where those have an error of their own.
	///
	/// - Throws: `error`, naming why this module can’t build the library types itself, where that is so. Or what reading another
	///   module’s declarations throws: that this run read too little of it, on which `generate` runs again.
	public func seamsBuildingLibraryTypesInline(insteadOf error: any Error) throws -> SeamResolution? {
		guard let error = error as? DependencyTreeGeneratorError, let values = error.valuesKeptUnread else { return nil }
		let libraryTypes = Set(values.flatMap(\.libraryTypesAbove))
		var reasons = [TypeDescription: DependencyTreeGeneratorError.ValueKeptUnread.ReasonNotBuiltInline]()
		for (libraryType, ownLibraryType) in ownLibraryTypesByLibraryTypeBuilt() where libraryTypes.contains(libraryType) {
			reasons[libraryType] = .builtByOwnLibraryType(ownLibraryType, libraryType: libraryType)
		}
		for libraryType in libraryTypes.sorted() {
			guard let foreignSeam = seams.foreignSeams[libraryType] else { continue }
			if let reason = try reasonDeclarationIsNotSeen(amongTypesBuiltBy: libraryType, seeing: foreignSeam.visibleDeclarations().instantiables) {
				// With its own library type’s attribute gone, this module would still not see the declaration.
				reasons[libraryType] = reason
			}
		}
		guard reasons.isEmpty else {
			throw error.naming { value in
				let reasons = value.libraryTypesAbove.compactMap { reasons[$0] }
				return reasons.first(where: \.isDeclarationNotSeen) ?? reasons.first
			}
		}
		return seams.buildingInline(libraryTypes)
	}

	/// The library types of other modules that this module’s own library types build, each with the first of those, by name, whose
	/// tree builds it with no other own library type between them.
	private func ownLibraryTypesByLibraryTypeBuilt() -> [TypeDescription: TypeDescription] {
		var ownLibraryTypesByLibraryTypeBuilt = [TypeDescription: TypeDescription]()
		var typesMet = generatedSeamTypes
		var modulesTellingFulfillersApart = Set<String?>()
		for ownLibraryType in generatedSeamTypes.sorted() {
			var typesToVisit = [ownLibraryType]
			while let type = typesToVisit.popLast() {
				guard let instantiable = typeDescriptionToFulfillingInstantiableMap[type] else { continue }
				GenerationWork.record(1 + instantiable.dependencies.count, by: .findingValuesKeptUnread)
				if seams.foreignSeams[type] != nil {
					ownLibraryTypesByLibraryTypeBuilt[type] = ownLibraryType
				}
				var typesBuilt = instantiable.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
				// One library type of a module is enough, since each names the same types.
				if let fulfillersToldApart = instantiable.fulfillersToldApart, modulesTellingFulfillersApart.insert(instantiable.moduleName).inserted {
					typesBuilt += fulfillersToldApart
				}
				for typeBuilt in typesBuilt {
					let typeBuilt = typeDescriptionToFulfillingInstantiableMap[typeBuilt]?.concreteInstantiable ?? typeBuilt
					if typesMet.insert(typeBuilt).inserted {
						typesToVisit.append(typeBuilt)
					}
				}
			}
		}
		return ownLibraryTypesByLibraryTypeBuilt
	}

	/// That this module doesn’t see, or can’t use, a declaration which `libraryType` builds, such as an `internal` one: the first met
	/// among `instantiables`, which the module of `libraryType` sees.
	private func reasonDeclarationIsNotSeen(amongTypesBuiltBy libraryType: TypeDescription, seeing instantiables: [TypeDescription: Instantiable]) -> DependencyTreeGeneratorError.ValueKeptUnread.ReasonNotBuiltInline? {
		var typesMet = Set<TypeDescription>()
		var typesToVisit = [libraryType]
		while let type = typesToVisit.popLast() {
			guard typesMet.insert(type).inserted, let instantiable = instantiables[type] else { continue }
			GenerationWork.record(1 + instantiable.dependencies.count, by: .findingValuesKeptUnread)
			guard let instantiableSeen = typeDescriptionToFulfillingInstantiableMap[type],
			      instantiableSeen.concreteInstantiable == instantiable.concreteInstantiable,
			      instantiableSeen.moduleName == instantiable.moduleName,
			      canConstruct(instantiableSeen)
			else {
				return .declarationNotSeen(type: instantiable.concreteInstantiable, moduleName: instantiable.moduleName)
			}
			// Another library type is called, or is compared on its own.
			if type == libraryType || !instantiable.generatesDependencyTree {
				typesToVisit += instantiable.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
			}
		}
		return nil
	}

	/// Whether the declarations of `instantiable` let this module’s code construct it.
	private func canConstruct(_ instantiable: Instantiable) -> Bool {
		guard let emittingModuleToCheck else { return true }
		return instantiable.accessNeeds(constructingWithMockMethod: false).allSatisfy { $0.level.satisfies(emittingModuleToCheck.requirement(of: $0, constructing: instantiable)) }
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// The values that builders would keep, where each error joined here is one.
	fileprivate var valuesKeptUnread: [ValueKeptUnread]? {
		let errors = if case let .independentErrors(errors) = self {
			errors
		} else {
			[self]
		}
		let values = errors.compactMap { error in
			if case let .valueKeptUnread(value) = error {
				value
			} else {
				nil
			}
		}
		return values.count == errors.count ? values : nil
	}

	/// This error, where each value kept says what `reason` returns for it.
	fileprivate func naming(_ reason: (ValueKeptUnread) -> ValueKeptUnread.ReasonNotBuiltInline?) -> Self {
		Self.reportingAll(of: (valuesKeptUnread ?? []).map { value in
			var value = value
			value.reasonNotBuiltInline = reason(value)
			return .valueKeptUnread(value)
		}) ?? self
	}
}
