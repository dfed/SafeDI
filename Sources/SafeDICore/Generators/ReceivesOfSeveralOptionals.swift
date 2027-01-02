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

extension [TypeDescription: Instantiable] {
	/// Reads each receive only if available of `Db??` as one of `Db?`, in every declaration that holds one
	/// (`Instantiable.writtenTypesReadAsOptional`).
	///
	/// Such a receive asks for what one of `Db?` asks for, and Swift adds the layer where the value is passed. A generator that
	/// took only one layer off would look for a `Db?` and miss a `Db`, so every declaration is read this way before anything else
	/// reads it. A value declared as `Db??` itself is handed on with both layers, so the receives of its label that spell its type
	/// and may stand beneath it stay as they are written. One that may also stand beneath a `Db` can’t be read either way, which
	/// fulfillment validation reports as hidden (`FulfillmentRead.losesValue(declaredAs:)`).
	///
	/// `Db??` tells a value that isn’t available, `nil`, from one that is and is empty, `.some(nil)`. Only a value declared as
	/// `Db?` can be empty, so where the run declares none of the label, each `nil` handed to such a receive stays `nil`
	/// (`Instantiable.labelsWhoseNilIsNotAvailable`). Takes one step for each dependency declared, and where the run declares a
	/// `Db??` that a receive spells, one more for each dependency of the types beneath.
	mutating func readReceivesOfSeveralOptionalsAsOptional() {
		GenerationWork.record(values.reduce(0) { $0 + $1.dependencies.count }, by: .findingReceivesOfSeveralOptionals)
		let receivers = filter { $0.value.dependencies.contains(where: \.isReceiveOfSeveralOptionals) }
		guard !receivers.isEmpty else { return }
		// The optional types that each label is declared as, a lazy wrapper by what it makes.
		var typesByLabel = [String: Set<TypeDescription>]()
		for instantiable in values {
			for dependency in instantiable.dependencies where !dependency.isReceivedOnlyIfAvailable {
				let type = dependency.property.typeDescription.lazilyInstantiatedInstanceType ?? dependency.property.typeDescription
				if type.isOptional {
					typesByLabel[dependency.property.label, default: []].insert(type)
				}
			}
		}
		func isDeclaredAsWritten(_ dependency: Dependency) -> Bool {
			let received = dependency.propertyReceivedFromAbove
			return typesByLabel[received.label]?.contains(received.typeDescription) == true
		}
		let typesBeneathSeveralOptionals: TypesBeneath = if receivers.values.contains(where: { $0.dependencies.contains { $0.isReceiveOfSeveralOptionals && isDeclaredAsWritten($0) } }) {
			typesBeneathDeclarationsOfSeveralOptionals()
		} else {
			.types([])
		}
		for (type, instantiable) in receivers {
			let receives = instantiable.dependencies.filter { dependency in
				dependency.isReceiveOfSeveralOptionals && !(isDeclaredAsWritten(dependency) && typesBeneathSeveralOptionals.mayContain(instantiable.concreteInstantiable))
			}
			guard !receives.isEmpty else { continue }
			self[type] = instantiable.readingAsOptional(
				receivesLabeled: Set(receives.map(\.property.label)),
				whoseNilIsNotAvailable: Set(receives.lazy.filter { dependency in
					let received = dependency.propertyReceivedFromAbove
					return typesByLabel[received.label]?.contains(received.typeDescription.withOneOptionalOfSeveral) != true
				}.map(\.property.label)),
			)
		}
	}

	/// The types that a declaration of a `Db??`, of any label, may hand its value to: each that declares one, and each that is built
	/// beneath it.
	private func typesBeneathDeclarationsOfSeveralOptionals() -> TypesBeneath {
		var instantiablesToVisit = values.filter { instantiable in
			instantiable.dependencies.contains { !$0.isReceivedOnlyIfAvailable && $0.property.typeDescription.beneathSeveralOptionals != nil }
		}
		var types = Set<TypeDescription>()
		while let instantiable = instantiablesToVisit.popLast() {
			guard types.insert(instantiable.concreteInstantiable).inserted else { continue }
			GenerationWork.record(instantiable.dependencies.count, by: .findingReceivesOfSeveralOptionals)
			for dependency in instantiable.dependencies where dependency.source.isInstantiated {
				guard let built = self[dependency.asInstantiatedType] else { return .unknown }
				instantiablesToVisit.append(built)
			}
		}
		return .types(types)
	}
}

/// The types that may be built beneath some declarations.
private enum TypesBeneath {
	case types(Set<TypeDescription>)
	/// A type beneath them is one that the run doesn’t know, as where a module list leaves it out, so any type may be beneath it.
	case unknown

	func mayContain(_ type: TypeDescription) -> Bool {
		switch self {
		case let .types(types): types.contains(type)
		case .unknown: true
		}
	}
}

extension Instantiable {
	/// Returns a copy of this Instantiable whose receives labeled by one of `labels`, and what its initializers take for them,
	/// spell `Db?` in place of `Db??`. A `nil` handed to those that `labelsWhoseNilIsNotAvailable` holds stays `nil`.
	fileprivate func readingAsOptional(receivesLabeled labels: Set<String>, whoseNilIsNotAvailable labelsWhoseNilIsNotAvailable: Set<String>) -> Instantiable {
		func replacedArgument(_ argument: Initializer.Argument) -> Initializer.Argument {
			labels.contains(argument.innerLabel) ? argument.withUpdatedTypeDescription(argument.typeDescription.withOneOptionalOfSeveral) : argument
		}
		func withOneOptional(_ property: Property) -> Property {
			property.withUpdatedTypeDescription(property.typeDescription.withOneOptionalOfSeveral)
		}
		var instantiable = self
		instantiable.dependencies = dependencies.map { dependency in
			guard labels.contains(dependency.property.label) else { return dependency }
			let source: Dependency.Source = switch dependency.source {
			case let .aliased(fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable):
				.aliased(fulfillingProperty: withOneOptional(fulfillingProperty), erasedToConcreteExistential: erasedToConcreteExistential, onlyIfAvailable: onlyIfAvailable)
			case .received, .instantiated, .forwarded:
				dependency.source
			}
			return Dependency(
				property: withOneOptional(dependency.property),
				source: source,
				declarationLocation: dependency.declarationLocation,
				identifierRange: dependency.identifierRange,
				typeAnnotationRange: dependency.typeAnnotationRange,
				bareAttributeRange: dependency.bareAttributeRange,
			)
		}
		instantiable.initializer = initializer?.mapArguments(replacedArgument)
		instantiable.mockInitializer = mockInitializer?.mapArguments(replacedArgument)
		instantiable.writtenTypesReadAsOptional = Dictionary(dependencies.lazy.filter { labels.contains($0.property.label) }.map { ($0.property.label, $0.property.typeDescription) }, uniquingKeysWith: { first, _ in first })
		instantiable.labelsWhoseNilIsNotAvailable = labelsWhoseNilIsNotAvailable
		return instantiable
	}
}

extension Dependency {
	/// Whether the dependency is received only if available, by its own name or by another.
	fileprivate var isReceivedOnlyIfAvailable: Bool {
		switch source {
		case let .received(onlyIfAvailable), let .aliased(_, _, onlyIfAvailable):
			onlyIfAvailable
		case .instantiated, .forwarded:
			false
		}
	}

	/// Whether the dependency is received only if available, with more than one optional.
	fileprivate var isReceiveOfSeveralOptionals: Bool {
		isReceivedOnlyIfAvailable && propertyReceivedFromAbove.typeDescription.beneathSeveralOptionals != nil
	}

	/// The property that the dependency asks for above its type: the one that fulfills it, where it’s received by another name.
	fileprivate var propertyReceivedFromAbove: Property {
		switch source {
		case let .aliased(fulfillingProperty, _, _):
			fulfillingProperty
		case .received, .instantiated, .forwarded:
			property
		}
	}
}

extension TypeDescription {
	/// `Db` for a `Db??`, or with more layers, and `nil` for a type with one layer or none.
	var beneathSeveralOptionals: TypeDescription? {
		guard case let .optional(.optional(wrapped)) = self else { return nil }
		var innermost = wrapped
		while case let .optional(wrapped) = innermost {
			innermost = wrapped
		}
		return innermost
	}

	/// `Db?` for a `Db??`, or with more layers, and every other type as it is.
	fileprivate var withOneOptionalOfSeveral: TypeDescription {
		beneathSeveralOptionals.map { .optional($0) } ?? self
	}
}
