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
/// The fact follows a value, never a spelling alone: `Handler` can be another module's struct in a type the value never
/// reaches. Within one type a name stands for one type, as it does in the type's own source, so the function of a type that
/// spells it `@escaping` for one value spells it so for each, and so does every function that hands it one of them.
///
/// The object lives as long as the declarations it was made from, shared by every table of them, and holds one name for each
/// type and each such name the type takes or hands on. What finds them is let go once they are found.
struct EscapingTypeNames: Sendable {
	/// Finds the names once for the module `instantiables` declares, in whatever order they arrive: the order decides only
	/// the positions values are met at, and the names found are sets. Where no initializer declares a name `@escaping`,
	/// nothing is walked. Otherwise the work grows with the values of such types each type receives or hands on, times the
	/// types that instantiate it: what the generated calls pass.
	///
	/// `calls` are the calls the module's trees make of seams and public mocks other modules generated, by called type. The
	/// module may read no declaration of a type beneath one, so each says what its tree receives and which places the
	/// module fills, as the called type's own receives and properties would.
	init(declaredBy instantiables: [TypeDescription: Instantiable], calling calls: [TypeDescription: Call] = [:]) {
		var names = [TypeDescription: Set<TypeDescription>]()
		var declaredNames = Set<TypeDescription>()
		for instantiable in instantiables.values {
			let ownNames = instantiable.typesDeclaredEscapingByItsDeclaration
			guard !ownNames.isEmpty else { continue }
			names[instantiable.concreteInstantiable, default: []].formUnion(ownNames)
			declaredNames.formUnion(ownNames)
		}
		for (calledType, call) in calls where !call.typesDeclaredEscaping.isEmpty {
			names[calledType, default: []].formUnion(call.typesDeclaredEscaping)
			declaredNames.formUnion(call.typesDeclaredEscaping)
		}
		guard !declaredNames.isEmpty else {
			namesByConcreteType = [:]
			return
		}
		var declaredProperties = [DeclaredLabel: Set<Property>]()
		var aliases = [DeclaredLabel: Set<Alias>]()
		var instantiatingTypes = [TypeDescription: Set<InstantiatingType>]()
		var fakesByFulfilledType = [TypeDescription: Set<TypeDescription>]()
		for instantiable in instantiables.values where instantiable.mockOnly {
			for fulfilledType in instantiable.instantiableTypes {
				fakesByFulfilledType[fulfilledType, default: []].insert(instantiable.concreteInstantiable)
			}
		}
		// Every type a tree of the module can build `property` as, where its declaration names `instantiatedType`.
		// Production builds the type the map holds under that name. A mock builds one of the same type, or the type that
		// holds the property's type, which is a fake that fulfills it or, where the module sees no declaration of the named
		// type, what fulfills it otherwise (`DependencyTreeGenerator.mockScope(instantiating:as:in:)`). A fake takes its place
		// in the map of scopes mocks are built from, not in this one, so every fake of the type is recorded.
		func recordInstantiation(of property: Property, as instantiatedType: TypeDescription, by instantiatingType: InstantiatingType) {
			let propertyType = property.typeDescription.asInstantiatedType
			if let built = instantiables[instantiatedType] ?? instantiables[propertyType] {
				instantiatingTypes[built.concreteInstantiable, default: []].insert(instantiatingType)
			}
			for fake in fakesByFulfilledType[propertyType, default: []] {
				instantiatingTypes[fake, default: []].insert(instantiatingType)
			}
		}
		var values = HandedValues()
		for instantiable in instantiables.values {
			let type = instantiable.concreteInstantiable
			for dependency in instantiable.dependencies {
				let declaredLabel = DeclaredLabel(type: type, label: dependency.property.label)
				switch dependency.source {
				case .instantiated:
					declaredProperties[declaredLabel, default: []].insert(dependency.property)
					recordInstantiation(of: dependency.property, as: dependency.asInstantiatedType, by: InstantiatingType(type: type))
				case .forwarded:
					declaredProperties[declaredLabel, default: []].insert(dependency.property)
				case .received:
					values.receive(dependency.property.asUnwrappedProperty, in: type, ifNamedIn: declaredNames)
				case let .aliased(fulfillingProperty, erasedToConcreteExistential: true, _):
					// The alias hands the value it receives to an initializer, which may take any type, and declares what that
					// makes.
					declaredProperties[declaredLabel, default: []].insert(dependency.property)
					values.receive(fulfillingProperty.asUnwrappedProperty, in: type, ifNamedIn: declaredNames)
				case let .aliased(fulfillingProperty, erasedToConcreteExistential: false, _):
					let fulfilling = fulfillingProperty.asUnwrappedProperty
					aliases[declaredLabel, default: []].insert(Alias(declared: dependency.property.asUnwrappedProperty, fulfilling: fulfilling))
					values.receive(fulfilling, in: type, ifNamedIn: declaredNames)
				}
			}
		}
		for (calledType, call) in calls {
			for property in call.receivedProperties {
				values.receive(property.asUnwrappedProperty, in: calledType, ifNamedIn: declaredNames)
			}
			for hole in call.filledHoles {
				recordInstantiation(
					of: hole.property,
					as: hole.instantiatedType,
					by: InstantiatingType(type: calledType, labelsItsTreeProvides: Set(hole.fields.map(\.property.label)).subtracting(call.receivedProperties.map(\.label))),
				)
			}
		}
		while let value = values.nextToHandOn() {
			let property = values.handed[value].property
			for instantiating in instantiatingTypes[values.handed[value].type, default: []] where !instantiating.labelsItsTreeProvides.contains(property.label) {
				let instantiatingType = instantiating.type
				GenerationWork.record(1, by: .findingEscapingTypeNames)
				let declaredLabel = DeclaredLabel(type: instantiatingType, label: property.label)
				if let declared = declaredProperties[declaredLabel] {
					// The type declares the label, so it hands its own value, where that is the one received.
					guard declared.contains(property) else { continue }
					values.hand(value, from: HandedValue(type: instantiatingType, property: property), isReceivedThere: false)
				} else if let aliases = aliases[declaredLabel] {
					// The type hands the value under the alias's name, where that is the one received: an alias of a
					// `LazilyInstantiated` hands another value, and its instance is one the wrapper makes.
					for alias in aliases where alias.declared == property {
						let declaredValue = values.hand(value, from: HandedValue(type: instantiatingType, property: property), isReceivedThere: false)
						values.hand(declaredValue, from: HandedValue(type: instantiatingType, property: alias.fulfilling), isReceivedThere: true)
					}
				} else {
					values.hand(value, from: HandedValue(type: instantiatingType, property: property), isReceivedThere: true)
				}
			}
		}
		for spelling in values.spellingsDeclaredEscaping(where: { names[$0.type, default: []].contains($0.name) }) {
			names[spelling.type, default: []].insert(spelling.name)
		}
		namesByConcreteType = names
	}

	/// The names the function that builds a type whose concrete type is `concreteType` spells `@escaping`, for what the type
	/// takes and hands on.
	func names(inFunctionBuilding concreteType: TypeDescription) -> Set<TypeDescription> {
		namesByConcreteType[concreteType, default: []]
	}

	/// What a call of a seam or public mock another module generated says of the tree beneath it.
	struct Call {
		/// What the called tree receives from its caller, as it receives it.
		let receivedProperties: [Property]
		/// The types of those the called tree declares `@escaping`.
		let typesDeclaredEscaping: Set<TypeDescription>
		/// The places of the called tree whose builders the caller can fill.
		let filledHoles: [SeamSignature.Hole]
	}

	/// A type that instantiates another, itself or through a call it stands for.
	private struct InstantiatingType: Hashable {
		let type: TypeDescription
		/// The labels of the values a called tree itself hands the type that fills its place, which no caller hands on.
		var labelsItsTreeProvides = Set<String>()
	}

	private let namesByConcreteType: [TypeDescription: Set<TypeDescription>]

	/// A label one type declares.
	private struct DeclaredLabel: Hashable {
		let type: TypeDescription
		let label: String
	}

	/// What one type declares for an alias, and what fulfills it there, each without the `?` of a receive only if available.
	private struct Alias: Hashable {
		let declared: Property
		let fulfilling: Property
	}

	/// One value as one type receives it, hands it on or is forwarded it: its label and type there, without the `?` of a
	/// receive only if available.
	private struct HandedValue: Hashable {
		let type: TypeDescription
		let property: Property
	}

	/// A name of a value's type, as the function that builds `type` spells it.
	private struct Spelling: Hashable {
		let type: TypeDescription
		let name: TypeDescription
	}

	/// The values met so far, each by its position in `handed`, and which of them are one value handed from one type to
	/// another.
	private struct HandedValues {
		/// The values, in the order they were met.
		private(set) var handed = [HandedValue]()

		/// Meets `property`, which `type` receives, where its type is one of `names`.
		mutating func receive(_ property: Property, in type: TypeDescription, ifNamedIn names: Set<TypeDescription>) {
			guard names.contains(property.typeDescription) else { return }
			_ = meet(HandedValue(type: type, property: property), isReceived: true)
		}

		/// Records that `value` is handed on from `source`, whose type receives it from another where `isReceivedThere`, and
		/// returns the position of `source`.
		@discardableResult
		mutating func hand(_ value: Int, from source: HandedValue, isReceivedThere: Bool) -> Int {
			let source = meet(source, isReceived: isReceivedThere)
			sameValues[value].append(source)
			sameValues[source].append(value)
			return source
		}

		/// A received value whose sources nothing has asked for yet, or `nil` once every one was given.
		mutating func nextToHandOn() -> Int? {
			pending.popLast()
		}

		/// Every spelling of a value's type that its function declares `@escaping`: where `isDeclared`, and where the function
		/// hands a value to, or is handed one by, a function that does.
		func spellingsDeclaredEscaping(where isDeclared: (Spelling) -> Bool) -> [Spelling] {
			var pending = spellings.indices.filter { isDeclared(spellings[$0]) }
			var isKnown = [Bool](repeating: false, count: spellings.count)
			var known = [Spelling]()
			while let spelling = pending.popLast() {
				guard !isKnown[spelling] else { continue }
				isKnown[spelling] = true
				known.append(spellings[spelling])
				for value in valuesBySpelling[spelling] {
					pending.append(contentsOf: sameValues[value].lazy.map { spellingByValue[$0] })
				}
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
				let spelling = Spelling(type: value.type, name: value.property.typeDescription)
				let spellingPosition = spellingPositions[spelling, default: spellings.count]
				if spellingPosition == spellings.count {
					spellingPositions[spelling] = spellingPosition
					spellings.append(spelling)
					valuesBySpelling.append([])
				}
				spellingByValue.append(spellingPosition)
				valuesBySpelling[spellingPosition].append(position)
			}
			if isReceived, !isAskedForSources[position] {
				isAskedForSources[position] = true
				pending.append(position)
			}
			return position
		}

		/// Whether the types that hand each value on are asked for. It is kept apart from `positions`, since a type met first as
		/// the declarer of a value can be met again as a receiver of it, which must still ask.
		private var isAskedForSources = [Bool]()
		private var positions = [HandedValue: Int]()
		private var pending = [Int]()
		private var sameValues = [[Int]]()
		/// The spellings met, each by its position, the values of each, and the spelling of each value.
		private var spellings = [Spelling]()
		private var spellingPositions = [Spelling: Int]()
		private var valuesBySpelling = [[Int]]()
		private var spellingByValue = [Int]()
	}
}
