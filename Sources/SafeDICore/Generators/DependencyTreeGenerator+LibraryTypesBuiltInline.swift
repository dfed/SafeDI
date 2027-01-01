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
	/// (`TypeBodies.valuesKeptUnread()`). Where no type fills the place beneath that builder, no declaration of the app is at
	/// fault, and code that builds the library type itself hands the place `nil` without such a builder. This module can do so
	/// where it sees the same declaration of every type that the library type’s own module builds, and where no library type of
	/// its own builds one of them: the modules that call that type work out its signature from the library types it calls.
	/// The caller builds the trees again, once, and reports `error` where those have an error of their own.
	public func seamsBuildingLibraryTypesInline(insteadOf error: any Error) throws -> SeamResolution? {
		guard let error = error as? DependencyTreeGeneratorError, let libraryTypes = error.libraryTypesAboveEmptyPlaces,
		      libraryTypes.isDisjoint(with: Self.typesReachable(fromRoots: generatedSeamTypes, in: typeDescriptionToFulfillingInstantiableMap))
		else { return nil }
		for (libraryType, foreignSeam) in seams.foreignSeams where libraryTypes.contains(libraryType) {
			let instantiables = try foreignSeam.visibleDeclarations().instantiables
			var typesMet = Set<TypeDescription>()
			var typesToVisit = [libraryType]
			while let type = typesToVisit.popLast() {
				guard typesMet.insert(type).inserted, let instantiable = instantiables[type] else { continue }
				GenerationWork.record(1 + instantiable.dependencies.count, by: .findingValuesKeptUnread)
				guard let instantiableSeen = typeDescriptionToFulfillingInstantiableMap[type],
				      instantiableSeen.concreteInstantiable == instantiable.concreteInstantiable,
				      instantiableSeen.moduleName == instantiable.moduleName
				else { return nil }
				// Another library type is called, or is compared on its own.
				if type == libraryType || !instantiable.generatesDependencyTree {
					typesToVisit += instantiable.dependencies.filter(\.isInstantiated).map(\.asInstantiatedType)
				}
			}
		}
		return seams.buildingInline(libraryTypes)
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// The library types to build inline where each error joined here is a value that a builder above an empty place would keep.
	fileprivate var libraryTypesAboveEmptyPlaces: Set<TypeDescription>? {
		if case let .independentErrors(errors) = self {
			errors.reduce(Set()) { types, error in
				types.flatMap { types in error.libraryTypesAboveEmptyPlaces.map(types.union) }
			}
		} else if case let .valueKeptUnread(value) = self {
			value.libraryTypesAboveEmptyPlace.map(Set.init)
		} else {
			nil
		}
	}
}
