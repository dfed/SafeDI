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
		var declaredProperties = [DeclaredLabel: Set<Int>]()
		var aliases = [DeclaredLabel: Set<Alias>]()
		var instantiatingTypes = [Int: Set<InstantiatingType>]()
		var values = HandedValues()
		for scope in scopes {
			let type = values.types.number(of: scope.instantiable.concreteInstantiable)
			for dependency in scope.instantiable.dependencies {
				let declaredLabel = DeclaredLabel(type: type, label: dependency.property.label)
				switch dependency.source {
				case .instantiated, .forwarded:
					declaredProperties[declaredLabel, default: []].insert(values.properties.number(of: dependency.property))
				case .received:
					values.receive(dependency.property.asUnwrappedProperty, in: type, ifNamedIn: declaredNames)
				case let .aliased(fulfillingProperty, erasedToConcreteExistential: true, _):
					// The alias hands the value it receives to an initializer, which may take any type, and declares what that
					// makes.
					declaredProperties[declaredLabel, default: []].insert(values.properties.number(of: dependency.property))
					values.receive(fulfillingProperty.asUnwrappedProperty, in: type, ifNamedIn: declaredNames)
				case let .aliased(fulfillingProperty, erasedToConcreteExistential: false, _):
					let fulfilling = fulfillingProperty.asUnwrappedProperty
					aliases[declaredLabel, default: []].insert(Alias(declared: values.properties.number(of: dependency.property.asUnwrappedProperty), fulfilling: values.properties.number(of: fulfilling)))
					values.receive(fulfilling, in: type, ifNamedIn: declaredNames)
				}
			}
			for child in scope.builtChildren {
				instantiatingTypes[values.types.number(of: child.instantiable.concreteInstantiable), default: []].insert(InstantiatingType(type: type))
			}
			guard scope.seamCall != nil || scope.publicMockCall != nil else { continue }
			let passedProperties = Set(scope.instantiable.dependencies.map(\.property.asUnwrappedProperty))
			GenerationWork.record(1 + passedProperties.count, by: .findingEscapingTypeNames)
			for fill in scope.fills(walksSeamCallFills: true) {
				GenerationWork.record(1 + fill.fieldForms.count, by: .findingEscapingTypeNames)
				let propertiesTreeProvides = Set(fill.fieldForms.lazy.map(\.asUnwrappedProperty).filter { declaredNames.contains($0.typeDescription) && !passedProperties.contains($0) }.map { values.properties.number(of: $0) })
				instantiatingTypes[values.types.number(of: fill.scope.instantiable.concreteInstantiable), default: []].insert(InstantiatingType(type: type, propertiesTreeProvides: propertiesTreeProvides))
			}
		}
		while let value = values.nextToHandOn() {
			let property = values.handed.values[value].property
			let label = values.properties.values[property].label
			for instantiating in instantiatingTypes[values.handed.values[value].type, default: []] {
				GenerationWork.record(1, by: .findingEscapingTypeNames)
				let instantiatingType = instantiating.type
				let declaredLabel = DeclaredLabel(type: instantiatingType, label: label)
				if instantiating.propertiesTreeProvides.contains(property) {
					// The called tree hands its own value. A function of a loop above the call can still take the value the call's
					// caller holds under the label, which is another one: it is met as one the call receives.
					values.receive(HandedValue(type: instantiatingType, property: property))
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
		for (type, name) in values.spellingsDeclaredEscaping(where: { type, name in names[type, default: []].contains(name) }) {
			names[type, default: []].insert(name)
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
		let type: Int
		/// The values a called tree itself hands the type that fills its place, which no caller hands on.
		var propertiesTreeProvides = Set<Int>()
	}

	private let namesByConcreteType: [TypeDescription: Set<TypeDescription>]

	/// A number for each value of one kind, in the order the walk meets them. The types and properties the walk compares are
	/// told apart by their numbers, each found once, so that following a value hashes no type again.
	private struct Numbers<Value: Hashable> {
		private(set) var values = [Value]()
		private var numberByValue = [Value: Int]()

		mutating func number(of value: Value) -> Int {
			let number = numberByValue[value, default: values.count]
			if number == values.count {
				numberByValue[value] = number
				values.append(value)
			}
			return number
		}
	}

	/// A label one type, by its number, declares.
	private struct DeclaredLabel: Hashable {
		let type: Int
		let label: String
	}

	/// What one type declares for an alias, and what fulfills it there, each without the `?` of a receive only if available,
	/// by their numbers.
	private struct Alias: Hashable {
		let declared: Int
		let fulfilling: Int
	}

	/// One value as one type receives it, hands it on or is forwarded it: its label and type there, without the `?` of a
	/// receive only if available, by their numbers.
	private struct HandedValue: Hashable {
		let type: Int
		let property: Int
	}

	/// A name of a value's type, as the function that builds `type` spells it, by their numbers.
	private struct Spelling: Hashable {
		let type: Int
		let name: Int
	}

	/// The values met so far, each by its number in `handed`, and which of them are one value handed from one type to
	/// another.
	private struct HandedValues {
		private(set) var handed = Numbers<HandedValue>()
		/// The types met, and the types values are spelled with.
		var types = Numbers<TypeDescription>()
		var properties = Numbers<Property>()

		/// Meets `property`, which `type` receives, where its type is one of `names`.
		mutating func receive(_ property: Property, in type: Int, ifNamedIn names: Set<TypeDescription>) {
			guard names.contains(property.typeDescription) else { return }
			receive(HandedValue(type: type, property: properties.number(of: property)))
		}

		/// Meets `value` as one its type receives.
		mutating func receive(_ value: HandedValue) {
			_ = meet(value, isReceived: true)
		}

		/// Records that `value` is handed on from `source`, whose type receives it from another where `isReceivedThere`, and
		/// returns the number of `source`.
		@discardableResult
		mutating func hand(_ value: Int, from source: HandedValue, isReceivedThere: Bool) -> Int {
			let source = meet(source, isReceived: isReceivedThere)
			let (spelling, sourceSpelling) = (representative(ofSpelling: spellingByValue[value]), representative(ofSpelling: spellingByValue[source]))
			representatives[max(spelling, sourceSpelling)] = min(spelling, sourceSpelling)
			return source
		}

		/// A received value whose sources nothing has asked for yet, or `nil` once every one was given.
		mutating func nextToHandOn() -> Int? {
			pending.popLast()
		}

		/// Every spelling of a value's type that its function declares `@escaping`: where `isDeclared`, and where the function
		/// hands a value to, or is handed one by, a function that does.
		mutating func spellingsDeclaredEscaping(where isDeclared: (_ type: TypeDescription, _ name: TypeDescription) -> Bool) -> [(type: TypeDescription, name: TypeDescription)] {
			let named = spellings.values.map { (type: types.values[$0.type], name: types.values[$0.name]) }
			var isAnyDeclared = [Bool](repeating: false, count: named.count)
			for (spelling, (type, name)) in named.enumerated() where isDeclared(type, name) {
				isAnyDeclared[representative(ofSpelling: spelling)] = true
			}
			return named.indices.filter { isAnyDeclared[representative(ofSpelling: $0)] }.map { named[$0] }
		}

		private mutating func meet(_ value: HandedValue, isReceived: Bool) -> Int {
			let number = handed.number(of: value)
			if number == spellingByValue.count {
				isAskedForSources.append(false)
				let spelling = spellings.number(of: Spelling(type: value.type, name: types.number(of: properties.values[value.property].typeDescription)))
				if spelling == representatives.count {
					representatives.append(spelling)
				}
				spellingByValue.append(spelling)
			}
			if isReceived, !isAskedForSources[number] {
				isAskedForSources[number] = true
				pending.append(number)
			}
			return number
		}

		/// The spelling that stands for every one joined with `spelling`; each look-up shortens the way to it for the next. A
		/// value handed on makes a fixed number of look-ups, each of at most a logarithm of the spellings joined on average,
		/// so they grow as the hand-ons do, which are counted.
		private mutating func representative(ofSpelling spelling: Int) -> Int {
			var spelling = spelling
			while representatives[spelling] != spelling {
				representatives[spelling] = representatives[representatives[spelling]]
				spelling = representatives[spelling]
			}
			return spelling
		}

		/// Whether the types that hand each value on are asked for. It is kept apart from `handed`, since a type met first as
		/// the declarer of a value can be met again as a receiver of it, which must still ask.
		private var isAskedForSources = [Bool]()
		private var pending = [Int]()
		/// The spellings met, the spelling of each value, and for each spelling one it is joined with, or itself: two are
		/// joined where a function that spells one hands a value to a function that spells the other.
		private var spellings = Numbers<Spelling>()
		private var spellingByValue = [Int]()
		private var representatives = [Int]()
	}
}
