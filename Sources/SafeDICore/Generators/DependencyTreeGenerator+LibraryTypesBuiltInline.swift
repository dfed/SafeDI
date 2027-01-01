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
	/// - Throws: `error`, naming what this module doesn’t see, where that is why it can’t build the library types itself.
	public func seamsBuildingLibraryTypesInline(insteadOf error: any Error) throws -> SeamResolution? {
		guard let error = error as? DependencyTreeGeneratorError, let values = error.valuesKeptUnread else { return nil }
		let libraryTypes = Set(values.flatMap(\.libraryTypesAbove))
		guard libraryTypes.isDisjoint(with: Self.typesReachable(fromRoots: generatedSeamTypes, in: typeDescriptionToFulfillingInstantiableMap))
		else { return nil }
		for libraryType in libraryTypes.sorted() {
			guard let foreignSeam = seams.foreignSeams[libraryType] else { continue }
			if let declaration = try declarationNotSeen(amongTypesBuiltBy: libraryType, seeing: foreignSeam.visibleDeclarations().instantiables) {
				throw error.naming(declaration)
			}
		}
		return seams.buildingInline(libraryTypes)
	}

	/// `error` where the trees that build those library types inline threw `inlineError`: it names the declaration that this
	/// module can’t use, such as an `internal` one of the library, where that is why.
	public static func error(_ error: any Error, afterBuildingInlineThrew inlineError: any Error) -> any Error {
		guard let error = error as? DependencyTreeGeneratorError, case let .inaccessibleConstructions(constructions)? = inlineError as? DependencyTreeGeneratorError, let construction = constructions.first else { return error }
		return error.naming(.init(type: construction.constructedType, moduleName: construction.declaringModule.moduleName))
	}

	/// The first declaration among `instantiables`, which the module of `libraryType` sees, that `libraryType` builds and this
	/// module doesn’t see.
	private func declarationNotSeen(amongTypesBuiltBy libraryType: TypeDescription, seeing instantiables: [TypeDescription: Instantiable]) -> DependencyTreeGeneratorError.ValueKeptUnread.DeclarationNotSeen? {
		var typesMet = Set<TypeDescription>()
		var typesToVisit = [libraryType]
		while let type = typesToVisit.popLast() {
			guard typesMet.insert(type).inserted, let instantiable = instantiables[type] else { continue }
			GenerationWork.record(1 + instantiable.dependencies.count, by: .findingValuesKeptUnread)
			guard let instantiableSeen = typeDescriptionToFulfillingInstantiableMap[type],
			      instantiableSeen.concreteInstantiable == instantiable.concreteInstantiable,
			      instantiableSeen.moduleName == instantiable.moduleName
			else {
				return .init(type: instantiable.concreteInstantiable, moduleName: instantiable.moduleName)
			}
			// Another library type is called, or is compared on its own.
			if type == libraryType || !instantiable.generatesDependencyTree {
				typesToVisit += instantiable.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
			}
		}
		return nil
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

	/// This error, where each value kept says that the module doesn’t see `declaration`.
	fileprivate func naming(_ declaration: ValueKeptUnread.DeclarationNotSeen) -> Self {
		Self.reportingAll(of: (valuesKeptUnread ?? []).map { value in
			var value = value
			value.declarationNotSeen = declaration
			return .valueKeptUnread(value)
		}) ?? self
	}
}
