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

/// The names each type's generated function spells `@escaping` as a parameter's type: typealiases of function types.
///
/// SafeDI cannot see what a typealias stands for. An initializer that takes a dependency as `@escaping Handler` says that
/// `Handler` is a function type there, since Swift accepts `@escaping` on no other. A value has one type wherever it is
/// handed, so what one initializer says of a value holds in every function that hands the value on: from the type that is
/// forwarded it, or instantiates it, down to each type that receives it, a loop's functions included. It holds upward and
/// downward alike, since a type that receives the value only if available takes `Handler?`, which says nothing.
///
/// The fact follows a value, never a spelling: `Handler` can be another module's struct in a type the value never reaches.
/// One type's function spells each name one way, as the type's own source does.
struct EscapingTypeNames: Sendable {
	/// Finds the names once for the module `instantiables` declares, in whatever order they arrive: every step inserts into
	/// a set. Where no initializer declares a name `@escaping`, nothing is walked. Otherwise the work grows with the values
	/// of such types each type receives or hands on, times the types that instantiate it: what the generated calls pass.
	init(declaredBy instantiables: [TypeDescription: Instantiable]) {
		var names = [TypeDescription: Set<TypeDescription>]()
		var declaredNames = Set<TypeDescription>()
		for instantiable in instantiables.values {
			let ownNames = instantiable.typesDeclaredEscapingByItsDeclaration
			guard !ownNames.isEmpty else { continue }
			names[instantiable.concreteInstantiable, default: []].formUnion(ownNames)
			declaredNames.formUnion(ownNames)
		}
		guard !declaredNames.isEmpty else {
			namesByConcreteType = [:]
			return
		}
		var declaredProperties = [DeclaredLabel: Set<Property>]()
		var aliases = [DeclaredLabel: Set<Property>]()
		var instantiatingTypes = [TypeDescription: Set<TypeDescription>]()
		var values = HandedValues()
		func declare(_ property: Property, labeled declaredLabel: DeclaredLabel, isDeclaredEscaping: Bool) {
			declaredProperties[declaredLabel, default: []].insert(property)
			if isDeclaredEscaping {
				values.declareEscaping(property, of: declaredLabel.type)
			}
		}
		for instantiable in instantiables.values {
			let type = instantiable.concreteInstantiable
			let propertiesDeclaredEscaping = instantiable.propertiesDeclaredEscapingByName
			for dependency in instantiable.dependencies {
				let isDeclaredEscaping = propertiesDeclaredEscaping.contains(dependency.property)
				let declaredLabel = DeclaredLabel(type: type, label: dependency.property.label)
				switch dependency.source {
				case .instantiated:
					declare(dependency.property, labeled: declaredLabel, isDeclaredEscaping: isDeclaredEscaping)
					if let instantiated = instantiables[dependency.asInstantiatedType] {
						instantiatingTypes[instantiated.concreteInstantiable, default: []].insert(type)
					}
				case .forwarded:
					declare(dependency.property, labeled: declaredLabel, isDeclaredEscaping: isDeclaredEscaping)
				case .received:
					values.receive(dependency.property.asUnwrappedProperty, in: type, isDeclaredEscaping: isDeclaredEscaping, ifNamedIn: declaredNames)
				case .aliased(_, erasedToConcreteExistential: true, _):
					// The alias hands the value to an initializer, which may take any type, and declares what that makes.
					declare(dependency.property, labeled: declaredLabel, isDeclaredEscaping: isDeclaredEscaping)
				case let .aliased(fulfillingProperty, erasedToConcreteExistential: false, _):
					let fulfilling = fulfillingProperty.asUnwrappedProperty
					aliases[declaredLabel, default: []].insert(fulfilling)
					values.receive(fulfilling, in: type, isDeclaredEscaping: isDeclaredEscaping, ifNamedIn: declaredNames)
				}
			}
		}
		while let value = values.nextToHandOn() {
			let property = values.handed[value].property
			for instantiatingType in instantiatingTypes[values.handed[value].type, default: []] {
				GenerationWork.record(1, by: .findingEscapingTypeNames)
				let declaredLabel = DeclaredLabel(type: instantiatingType, label: property.label)
				if let declared = declaredProperties[declaredLabel] {
					// The type declares the label, so it hands its own value, where that is the one received.
					guard declared.contains(property) else { continue }
					values.hand(value, from: HandedValue(type: instantiatingType, property: property), isReceivedThere: false)
				} else if let fulfillingProperties = aliases[declaredLabel] {
					for fulfillingProperty in fulfillingProperties {
						values.hand(value, from: HandedValue(type: instantiatingType, property: fulfillingProperty), isReceivedThere: true)
					}
				} else {
					values.hand(value, from: HandedValue(type: instantiatingType, property: property), isReceivedThere: true)
				}
			}
		}
		for value in values.knownEscaping() {
			names[value.type, default: []].insert(value.property.typeDescription)
		}
		namesByConcreteType = names
	}

	/// The names the function that builds a type whose concrete type is `concreteType` spells `@escaping`, for what the type
	/// takes and hands on.
	func names(inFunctionBuilding concreteType: TypeDescription) -> Set<TypeDescription> {
		namesByConcreteType[concreteType, default: []]
	}

	private let namesByConcreteType: [TypeDescription: Set<TypeDescription>]

	/// A label one type declares.
	private struct DeclaredLabel: Hashable {
		let type: TypeDescription
		let label: String
	}

	/// One value as one type receives it, hands it on or is forwarded it: its label and type there, without the `?` of a
	/// receive only if available.
	private struct HandedValue: Hashable {
		let type: TypeDescription
		let property: Property
	}

	/// The values met so far, each by its position in `handed`, and which of them are one value handed from one type to
	/// another.
	private struct HandedValues {
		/// The values, in the order they were met.
		private(set) var handed = [HandedValue]()

		/// Meets `property`, which `type` receives, where its type is one of `names`.
		mutating func receive(_ property: Property, in type: TypeDescription, isDeclaredEscaping: Bool, ifNamedIn names: Set<TypeDescription>) {
			guard names.contains(property.typeDescription) else { return }
			let value = meet(HandedValue(type: type, property: property), isReceived: true)
			if isDeclaredEscaping {
				declaredEscaping.append(value)
			}
		}

		/// Records that `type`, which declares `property` itself, takes it `@escaping`.
		mutating func declareEscaping(_ property: Property, of type: TypeDescription) {
			declaredEscaping.append(meet(HandedValue(type: type, property: property), isReceived: false))
		}

		/// Records that `value` is handed on from `source`, whose type receives it from another where `isReceivedThere`.
		mutating func hand(_ value: Int, from source: HandedValue, isReceivedThere: Bool) {
			let source = meet(source, isReceived: isReceivedThere)
			sameValues[value].append(source)
			sameValues[source].append(value)
		}

		/// A received value whose sources nothing has asked for yet, or `nil` once every one was given.
		mutating func nextToHandOn() -> Int? {
			pending.popLast()
		}

		/// Every value some type it is handed to, or that is forwarded or makes it, takes `@escaping`.
		func knownEscaping() -> [HandedValue] {
			var pending = declaredEscaping
			var isKnown = [Bool](repeating: false, count: handed.count)
			var known = [HandedValue]()
			while let value = pending.popLast() {
				guard !isKnown[value] else { continue }
				isKnown[value] = true
				known.append(handed[value])
				pending.append(contentsOf: sameValues[value])
			}
			return known
		}

		private mutating func meet(_ value: HandedValue, isReceived: Bool) -> Int {
			let position = positions[value, default: handed.count]
			if position == handed.count {
				positions[value] = position
				handed.append(value)
				sameValues.append([])
				isAskedForSources.append(false)
			}
			if isReceived, !isAskedForSources[position] {
				isAskedForSources[position] = true
				pending.append(position)
			}
			return position
		}

		private var isAskedForSources = [Bool]()
		private var positions = [HandedValue: Int]()
		private var declaredEscaping = [Int]()
		private var pending = [Int]()
		private var sameValues = [[Int]]()
	}
}

extension Instantiable {
	/// The properties whose type the initializer or the mock of this declaration takes `@escaping` by name
	/// (`TypeDescription.nameDeclaredEscaping`), each with that name as its type.
	fileprivate var propertiesDeclaredEscapingByName: Set<Property> {
		Set(((initializer?.arguments ?? []) + (mockInitializer?.arguments ?? [])).compactMap { argument in
			argument.typeDescription.nameDeclaredEscaping.map { Property(label: argument.innerLabel, typeDescription: $0) }
		})
	}
}
