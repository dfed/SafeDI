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

/// The properties of other modules' types whose types this module's code writes as they are declared, though their names mean
/// another type here (`DependencyTreeGenerator.makePropertiesKeepingTheirTypes(isInMock:)`).
struct PropertiesKeepingTheirTypes {
	/// None.
	init() {
		names = []
	}

	/// - Parameters:
	///   - propertiesByLabel: The properties of each label that has some whose types aren't spelled alike for this module.
	///   - instantiables: The declarations that the module sees, by the types they fulfill.
	///   - typesTakingValuesFromCaller: The library types that the module declares or sees, whose callers hand them what their trees
	///     receive from above.
	///   - typesBuilt: The types that a declaration instantiates.
	init(
		propertiesByLabel: [String: [SpelledProperty]],
		instantiables: [TypeDescription: Instantiable],
		typesTakingValuesFromCaller: Set<TypeDescription>,
		typesBuilt: (Instantiable) -> [TypeDescription],
	) {
		let declarations = instantiables.filter { $0.key == $0.value.concreteInstantiable }.values
		var typesBuildingType = [TypeDescription: [Instantiable]]()
		for declaration in declarations {
			for type in Set(typesBuilt(declaration).compactMap { instantiables[$0]?.concreteInstantiable }) {
				typesBuildingType[type, default: []].append(declaration)
			}
		}
		let labels = Set(propertiesByLabel.keys)

		// A value of a label goes from the type that holds it down to those that receive it, through every type between them that
		// neither holds nor receives it. Each type stands once for each label that it receives or passes on.
		var valuesInReach = ValuesInReach()
		// The labels that a type declares, read once: each value beneath the type asks for its own.
		let labelsDeclaredByType = Dictionary(uniqueKeysWithValues: declarations.map { ($0.concreteInstantiable, $0.labelsDeclared(among: labels)) })
		var receivers = [HeldLabel]()
		var visitedReceivers = Set<HeldLabel>()
		for declaration in declarations {
			for label in declaration.labelsReceivedFromAbove(among: labels, declaring: labelsDeclaredByType[declaration.concreteInstantiable, default: []]) {
				let receiver = HeldLabel(type: declaration.concreteInstantiable, label: label)
				visitedReceivers.insert(receiver)
				receivers.append(receiver)
			}
		}
		while let receiver = receivers.popLast() {
			GenerationWork.record(1 + typesBuildingType[receiver.type, default: []].count, by: .comparingValuesOfOneLabel)
			for parent in typesBuildingType[receiver.type, default: []] {
				let label = HeldLabel(type: parent.concreteInstantiable, label: receiver.label)
				valuesInReach.join(receiver, with: label)
				if !labelsDeclaredByType[parent.concreteInstantiable, default: []].contains(receiver.label), visitedReceivers.insert(label).inserted {
					receivers.append(label)
				}
			}
		}

		let valuesFromCaller = Set(visitedReceivers.filter { typesTakingValuesFromCaller.contains($0.type) }.map { valuesInReach.representative(of: $0) })

		var modulesByName = [HeldTypeName: TypeDescription?]()
		var namesSpelledApart = Set<HeldTypeName>()
		for (label, properties) in propertiesByLabel {
			for property in properties {
				let value = valuesInReach.representative(of: HeldLabel(type: property.declaringType, label: label))
				for (name, module) in property.modulesByName {
					let heldName = HeldTypeName(heldLabel: value, name: name)
					if property.isKeptAsWritten || valuesFromCaller.contains(value) {
						namesSpelledApart.insert(heldName)
					} else if let otherModule = modulesByName.updateValue(module, forKey: heldName), otherModule != module {
						namesSpelledApart.insert(heldName)
					}
				}
			}
		}
		names = Set(propertiesByLabel.flatMap { label, properties in
			properties.flatMap { property in
				let heldLabel = HeldLabel(type: property.declaringType, label: label)
				let value = valuesInReach.representative(of: heldLabel)
				return property.modulesByName.keys
					.filter { namesSpelledApart.contains(HeldTypeName(heldLabel: value, name: $0)) }
					.map { HeldTypeName(heldLabel: heldLabel, name: $0) }
			}
		})
	}

	/// A property's type as this module's code would write it: the module before each outermost name, or `nil` for a name that
	/// stays as written.
	struct SpelledProperty {
		let declaringType: TypeDescription
		var modulesByName: [String: TypeDescription?]
		/// Whether the type stays as written whatever other types the property's value reaches.
		var isKeptAsWritten: Bool
	}

	/// The outermost name of a type that the type of a property of `label` holds.
	struct LabeledTypeName: Hashable {
		let label: String
		let name: String
	}

	/// Whether `property`, which `instantiable` holds or receives, keeps its type as written.
	func contains(_ property: Property, declaredBy instantiable: Instantiable) -> Bool {
		guard !names.isEmpty else { return false }
		let heldLabel = HeldLabel(type: instantiable.concreteInstantiable, label: property.label)
		var isContained = false
		_ = property.typeDescription.nestingOutermostNames { name in
			isContained = isContained || names.contains(HeldTypeName(heldLabel: heldLabel, name: name))
			return nil
		}
		return isContained
	}

	private let names: Set<HeldTypeName>

	/// The value of a label where a type holds it or passes it on.
	private struct HeldLabel: Hashable {
		let type: TypeDescription
		let label: String
	}

	/// An outermost name in the type of such a value.
	private struct HeldTypeName: Hashable {
		let heldLabel: HeldLabel
		let name: String
	}

	/// The sets of values of one label that can be one value, each known by one of them.
	private struct ValuesInReach {
		mutating func join(_ value: HeldLabel, with other: HeldLabel) {
			let representative = representative(of: value)
			let otherRepresentative = self.representative(of: other)
			guard representative != otherRepresentative else { return }
			// The smaller set joins the larger one, so that the ways to a representative stay short.
			let size = sizes[representative, default: 1]
			let otherSize = sizes[otherRepresentative, default: 1]
			let (smaller, larger) = size < otherSize ? (representative, otherRepresentative) : (otherRepresentative, representative)
			nextByValue[smaller] = larger
			sizes[larger] = size + otherSize
		}

		func representative(of value: HeldLabel) -> HeldLabel {
			var value = value
			while let next = nextByValue[value] {
				value = next
			}
			return value
		}

		private var nextByValue = [HeldLabel: HeldLabel]()
		private var sizes = [HeldLabel: Int]()
	}
}

extension Dependency {
	/// The property this declares and, where it takes its value from another one, that one.
	var propertiesHeldOrReceived: [Property] {
		switch source {
		case let .aliased(fulfillingProperty, _, _): [property, fulfillingProperty]
		case .forwarded, .instantiated, .received: [property]
		}
	}
}

extension Instantiable {
	/// The labels among `labels` that the type declares a dependency under.
	fileprivate func labelsDeclared(among labels: Set<String>) -> Set<String> {
		GenerationWork.record(dependencies.count, by: .comparingValuesOfOneLabel)
		return Set(dependencies.lazy.map(\.property.label).filter(labels.contains))
	}

	/// The labels among `labels` of the values that the type, which declares `declaredLabels` of them, takes from the types above
	/// it.
	fileprivate func labelsReceivedFromAbove(among labels: Set<String>, declaring declaredLabels: Set<String>) -> Set<String> {
		var labelsReceived = Set<String>()
		for dependency in dependencies {
			switch dependency.source {
			case .received:
				labelsReceived.insert(dependency.property.label)
			case let .aliased(fulfillingProperty, _, _):
				if !declaredLabels.contains(fulfillingProperty.label) {
					labelsReceived.insert(fulfillingProperty.label)
				}
			case .forwarded, .instantiated:
				break
			}
		}
		return labelsReceived.intersection(labels)
	}
}
