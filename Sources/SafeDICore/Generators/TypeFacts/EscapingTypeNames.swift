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
/// The object lives as long as the map of scopes it was made from, shared by every table of it, and holds one name for each
/// type and each such name the type takes or hands on. What finds them is let go once they are found.
struct EscapingTypeNames: Sendable {
	/// Finds the names of the trees `scopes` make, in whatever order they arrive: the order decides only the positions values
	/// are met at, and the names found are sets. Where no initializer, and no seam or public mock the scopes call, declares a
	/// name `@escaping`, nothing is walked. Otherwise the work grows with the values of such types each type receives or
	/// hands on, times the types that instantiate it: what the generated calls pass.
	///
	/// Which type builds a property, and which one fills a place of a called seam or public mock, is read from the scopes,
	/// which hold what the generator decided for the trees it makes of them: nothing is decided here. A scope that makes such
	/// a call stands for a tree whose declarations the module may not read; the dependencies it declares are what the call
	/// passes, and the call says which of their types its tree declares `@escaping`.
	init(of scopes: Set<Scope>) {
		var names = [TypeDescription: Set<TypeDescription>]()
		var declaredNames = Set<TypeDescription>()
		for scope in scopes {
			let ownNames = scope.instantiable.typesDeclaredEscapingByItsDeclaration
				.union(scope.seamCall?.typesDeclaredEscaping ?? [])
				.union(scope.publicMockCall?.typesDeclaredEscaping ?? [])
			guard !ownNames.isEmpty else { continue }
			names[scope.instantiable.concreteInstantiable, default: []].formUnion(ownNames)
			declaredNames.formUnion(ownNames)
		}
		guard !declaredNames.isEmpty else {
			namesByConcreteType = [:]
			return
		}
		var declaredProperties = [DeclaredLabel: Set<Property>]()
		var aliases = [DeclaredLabel: Set<Alias>]()
		var instantiatingTypes = [TypeDescription: Set<InstantiatingType>]()
		var values = HandedValues()
		for scope in scopes {
			let type = scope.instantiable.concreteInstantiable
			for dependency in scope.instantiable.dependencies {
				let declaredLabel = DeclaredLabel(type: type, label: dependency.property.label)
				switch dependency.source {
				case .instantiated, .forwarded:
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
			for child in scope.builtChildren {
				instantiatingTypes[child.instantiable.concreteInstantiable, default: []].insert(InstantiatingType(type: type))
			}
			guard scope.seamCall != nil || scope.publicMockCall != nil else { continue }
			let passedProperties = Set(scope.instantiable.dependencies.map(\.property.asUnwrappedProperty))
			GenerationWork.record(1 + passedProperties.count, by: .findingEscapingTypeNames)
			for fill in scope.fills(walksSeamCallFills: true) {
				GenerationWork.record(1 + fill.fieldForms.count, by: .findingEscapingTypeNames)
				var propertiesTreeProvides = Set<Property>()
				for fieldForm in fill.fieldForms where declaredNames.contains(fieldForm.asUnwrappedProperty.typeDescription) && !passedProperties.contains(fieldForm.asUnwrappedProperty) {
					propertiesTreeProvides.insert(fieldForm.asUnwrappedProperty)
				}
				instantiatingTypes[fill.scope.instantiable.concreteInstantiable, default: []].insert(InstantiatingType(type: type, propertiesTreeProvides: propertiesTreeProvides))
			}
		}
		while let value = values.nextToHandOn() {
			let property = values.handed[value].property
			for instantiating in instantiatingTypes[values.handed[value].type, default: []] {
				GenerationWork.record(1, by: .findingEscapingTypeNames)
				let instantiatingType = instantiating.type
				let declaredLabel = DeclaredLabel(type: instantiatingType, label: property.label)
				if instantiating.propertiesTreeProvides.contains(property) {
					// The called tree hands its own value. A function of a loop above the call can still take the value the call's
					// caller holds under the label, which is another one: it is met as one the call receives.
					values.receive(property, in: instantiatingType, ifNamedIn: declaredNames)
				} else if let declared = declaredProperties[declaredLabel] {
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

	/// A type that instantiates another, itself or through a call it stands for.
	private struct InstantiatingType: Hashable {
		let type: TypeDescription
		/// The values a called tree itself hands the type that fills its place, which no caller hands on.
		var propertiesTreeProvides = Set<Property>()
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
