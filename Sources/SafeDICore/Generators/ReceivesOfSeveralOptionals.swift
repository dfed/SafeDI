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
	/// (`Instantiable.labelsReadAsOptional`).
	///
	/// Such a receive asks for what one of `Db?` asks for, and Swift adds the layer where the value is passed. A generator that
	/// took only one layer off would look for a `Db?` and miss a `Db`, so every declaration is read this way before anything else
	/// reads it. A value that the run declares as `Db??` itself is handed on with both layers, so the receives of its label that
	/// spell its type stay as they are written.
	///
	/// `Db??` tells a value that isn’t available, `nil`, from one that is and is empty, `.some(nil)`. Only a value declared as
	/// `Db?` can be empty, so where the run declares none of the label, each `nil` handed to such a receive stays `nil`
	/// (`Instantiable.labelsWhoseNilIsNotAvailable`). Takes one step for each dependency declared.
	mutating func readReceivesOfSeveralOptionalsAsOptional() {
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
		for (type, instantiable) in self {
			let receives = instantiable.dependencies.filter { dependency in
				let received = dependency.propertyReceivedFromAbove
				return dependency.isReceivedOnlyIfAvailable
					&& received.typeDescription.beneathSeveralOptionals != nil
					&& typesByLabel[received.label]?.contains(received.typeDescription) != true
			}
			if !receives.isEmpty {
				self[type] = instantiable.readingAsOptional(
					receivesLabeled: Set(receives.map(\.property.label)),
					whoseNilIsNotAvailable: Set(receives.lazy.filter { dependency in
						let received = dependency.propertyReceivedFromAbove
						return typesByLabel[received.label]?.contains(received.typeDescription.withOneOptionalOfSeveral) != true
					}.map(\.property.label)),
				)
			}
		}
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
	var withOneOptionalOfSeveral: TypeDescription {
		beneathSeveralOptionals.map { .optional($0) } ?? self
	}
}
