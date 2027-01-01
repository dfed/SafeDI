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

extension TypeBodies {
	/// The values that a builder of another module’s library type would keep though nothing reads them, in the order in which the
	/// module’s bodies are made.
	///
	/// A library type that is forwarded a value can hold a builder of another library type that is forwarded one too. Where a
	/// place beneath both is filled in a `@Sendable` function, the library around them hands the module that fills it both
	/// values in one struct, once the inner builder is called. So that builder holds the outer value until then, read or not
	/// (`handing` in `RootCode.source(readingMember:of:namedFirst:asFunctionOf:takingStruct:handing:writtenIn:)`): an object that is
	/// the value and stores the builder would never be freed. Only the module that fills the place knows what reads the value,
	/// so that module is told. SafeDI 2.4.6 wrote code for such a library that doesn’t compile.
	///
	/// One step for each case of a `Sendable` level, each value that such a case hands, and each answer of a call that it makes.
	/// Where a value is found, the places that the library passes up are listed once, one step for each step of the way there.
	func valuesKeptUnread() -> [DependencyTreeGenerator.DependencyTreeGeneratorError.ValueKeptUnread] {
		var steps = 0
		let locationOfFirstRoot = roots.lazy.compactMap { self.bodies[$0].scope.instantiable.declarationLocation }.min { Dependency.DeclarationLocation.precedesInSourceOrder($0, $1) }
		var placesByCall = [ObjectIdentifier: [BuilderAbovePlace: [SeamSignature.Hole]]]()
		var values = [DependencyTreeGenerator.DependencyTreeGeneratorError.ValueKeptUnread]()
		for body in bodies {
			guard case let .level(key) = body.kind, key.isSendable, let calledBuilders = body.scope.calledBuilders, let scopeEnum = calledBuilders.enumsByKey[key] else { continue }
			for (spot, enumCase) in scopeEnum.cases.enumerated() {
				steps += 1
				guard case let .fill(builderKey, _, _, _, _) = enumCase.kind, let fields = enumCase.values?.fields, let innerType = fields.last?.declaringType else { continue }
				// What the inner library type is forwarded comes last, and is there only once its builder is called.
				let outerFields = fields.prefix { $0.declaringType != innerType }
				steps += fields.count
				guard !outerFields.isEmpty else { continue }
				var fieldsRead = Set<Int32>()
				for call in body.calls where Int(call.spot) == spot {
					steps += call.answers.count
					for case let .field(_, field) in call.answers {
						fieldsRead.insert(field)
					}
				}
				let unreadFields = outerFields.enumerated().filter { index, field in
					!fieldsRead.contains(Int32(index)) && !WellKnownTypeNames.holdingNoObject.contains(field.property.typeDescription.unwrapped.asSource)
				}.map(\.element)
				guard !unreadFields.isEmpty else { continue }
				let call = ObjectIdentifier(body.scope.identity)
				if placesByCall[call] == nil {
					var places = [BuilderAbovePlace: [SeamSignature.Hole]]()
					for hole in calledBuilders.holes where hole.isSendable {
						let way = hole.passedUpRoute + hole.declaredSitePath
						steps += way.count
						let builtTypes = way.map(\.property.typeDescription.asInstantiatedType)
						for builtType in Set(builtTypes) {
							places[BuilderAbovePlace(holeType: hole.holeType, builtType: builtType), default: []].append(hole)
						}
					}
					placesByCall[call] = places
				}
				let place = placesByCall[call]?[BuilderAbovePlace(holeType: key.holeType, builtType: builderKey.holeType.builtType)]?.lazy
					.compactMap { hole in hole.wayThroughBuilder(of: builderKey.holeType.builtType, heldBy: builderKey.seamType).map { (hole: hole, way: $0) } }
					.first
				guard let place else { continue }
				let locationOfFill = instantiables[place.hole.instantiatedType]?.declarationLocation
				var libraryTypesAboveEmptyPlace: [TypeDescription]?
				if instantiables[place.hole.instantiatedType] == nil {
					steps += place.way.stepsToHolder.count
					let typesAbove = place.way.stepsToHolder.compactMap(\.declaringType) + place.way.stepsToHolder.dropLast().map(\.property.typeDescription.asInstantiatedType)
					libraryTypesAboveEmptyPlace = Set((typesAbove.compactMap { instantiables[$0] } + [body.scope.instantiable]).filter(\.generatesDependencyTree).map(\.concreteInstantiable)).sorted()
				}
				values += unreadFields.map { field in
					DependencyTreeGenerator.DependencyTreeGeneratorError.ValueKeptUnread(
						value: field.property,
						forwardingType: field.declaringType,
						outerBuilder: place.way.outerBuilder,
						builder: place.way.builder,
						builderOwnerType: place.way.builderOwnerType,
						place: place.hole.property,
						placeOwnerType: place.hole.ownerType,
						isBuilderReadPast: outerFields.indices.contains { fieldsRead.contains(Int32($0)) },
						sendableProperties: place.way.propertiesBeneath.filter(\.propertyType.isSendable),
						libraryTypesAboveEmptyPlace: libraryTypesAboveEmptyPlace,
						location: locationOfFill ?? locationOfFirstRoot,
					)
				}
			}
		}
		GenerationWork.record(steps, by: .findingValuesKeptUnread)
		return values
	}

	/// A type that a builder builds on the way to a library’s place.
	private struct BuilderAbovePlace: Hashable {
		let holeType: SeamSignature.HoleType
		let builtType: TypeDescription
	}
}
