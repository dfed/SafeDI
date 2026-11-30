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

/// What a world of per-type facts reads of one scope record, by value: made once per world for each record the world
/// reaches (`TypeFactsGraph.init(walk:…)`), never when the record is frozen, so that a table no world is built from,
/// such as a seam signature pass's, interns nothing for the facts, and the world gives each value its own ID
/// (`TypeFactsWorldIDs`) where it reads it. Held by the world's build alone, and gone with it.
struct TypeFactsRecordFacts {
	init(of scope: ConstructionScope) {
		let instantiable = scope.instantiable
		let dependencies = instantiable.dependencies
		// The index of the first dependency of each label, which a world's binding of the label names by its location; a
		// map of indices, so no dependency is copied.
		var firstIndexByLabel = [String: Int]()
		firstIndexByLabel.reserveCapacity(dependencies.count)
		for (index, dependency) in dependencies.enumerated() where firstIndexByLabel[dependency.property.label] == nil {
			firstIndexByLabel[dependency.property.label] = index
		}
		// The location of the first dependency of `label`.
		func location(ofLabel label: String) -> Dependency.DeclarationLocation? {
			firstIndexByLabel[label].flatMap { dependencies[$0].declarationLocation }
		}
		// Only an alias asks which labels the scope creates, so a scope without one builds no set of them.
		var createdLabels = Set<String>()
		if dependencies.contains(where: {
			if case .aliased = $0.source {
				true
			} else {
				false
			}
		}) {
			for dependency in dependencies {
				switch dependency.source {
				case .instantiated, .forwarded:
					createdLabels.insert(dependency.property.label)
				case .received, .aliased:
					break
				}
			}
		}
		var aliasFulfillingLabelIsCreated = [Bool]()
		var dependencyLocations = [Dependency.DeclarationLocation?]()
		aliasFulfillingLabelIsCreated.reserveCapacity(dependencies.count)
		dependencyLocations.reserveCapacity(dependencies.count)
		for dependency in dependencies {
			dependencyLocations.append(location(ofLabel: dependency.property.label))
			if case let .aliased(fulfillingProperty, _, _) = dependency.source {
				aliasFulfillingLabelIsCreated.append(createdLabels.contains(fulfillingProperty.label))
			} else {
				aliasFulfillingLabelIsCreated.append(false)
			}
		}
		self.aliasFulfillingLabelIsCreated = aliasFulfillingLabelIsCreated
		self.dependencyLocations = dependencyLocations
		// A world's root is handed its forwarded properties by no scope above it, so they hide nothing its tree receives
		// but the instances of the wrappers among them, which its tree reads from those wrappers.
		let declaredAtRoot = scope.propertiesToDeclare.union(scope.forwardedLazilyInstantiatedInstanceProperties)
		var declaredBeneathRoot = declaredAtRoot
		for dependency in instantiable.dependencies where dependency.source == .forwarded {
			declaredBeneathRoot.insert(dependency.property)
		}
		self.declaredAtRoot = declaredAtRoot.sorted()
		self.declaredBeneathRoot = declaredBeneathRoot.sorted()
		// An alias whose forms a declaration of its own scope provides reads that declaration, and receives nothing.
		var aliasIsDeclaredAtRoot = [Bool]()
		var aliasIsDeclaredBeneathRoot = [Bool]()
		for dependency in instantiable.dependencies {
			if case let .aliased(fulfillingProperty, _, isOnlyIfAvailable) = dependency.source {
				let forms = isOnlyIfAvailable ? fulfillingProperty.formsReadByOnlyIfAvailableReceive : [fulfillingProperty]
				aliasIsDeclaredAtRoot.append(forms.contains(where: declaredAtRoot.contains))
				aliasIsDeclaredBeneathRoot.append(forms.contains(where: declaredBeneathRoot.contains))
			} else {
				aliasIsDeclaredAtRoot.append(false)
				aliasIsDeclaredBeneathRoot.append(false)
			}
		}
		self.aliasIsDeclaredAtRoot = aliasIsDeclaredAtRoot
		self.aliasIsDeclaredBeneathRoot = aliasIsDeclaredBeneathRoot
		ownTypesDeclaredEscaping = Self.ownTypesDeclaredEscaping(of: scope)
		var entryLocations = [Dependency.DeclarationLocation?]()
		for propertyToGenerate in scope.identity.propertiesToGenerate {
			switch propertyToGenerate {
			case let .instantiated(property, _, _, _), let .hole(property, _), let .aliased(property, _, _, _, _):
				entryLocations.append(location(ofLabel: property.label))
			}
		}
		self.entryLocations = entryLocations
		notGeneratedLocations = scope.instantiatedDependenciesNotGenerated.map { location(ofLabel: $0.property.label) }
		var publicMockCallFillStructBindings = [ScopeGenerator.FillStructBindings]()
		if scope.publicMockCall != nil {
			let labelsSomeInnerRouteLacksBySite = scope.labelsSomeInnerRouteLacksBySite
			for case let .fill(hole, _, _) in scope.holeArguments {
				publicMockCallFillStructBindings.append(ScopeGenerator.structBindings(ofFillOf: hole, passedByPublicMockCall: true, labelsSomeInnerRouteLacks: labelsSomeInnerRouteLacksBySite[hole.site, default: []]))
			}
		}
		self.publicMockCallFillStructBindings = publicMockCallFillStructBindings
	}

	/// Whether each dependency is an alias whose fulfilling label the scope instantiates or forwards, which the alias then
	/// renames, in the order the instantiable declares them.
	let aliasFulfillingLabelIsCreated: [Bool]
	/// The location of the first dependency of each dependency's label, in the same order.
	let dependencyLocations: [Dependency.DeclarationLocation?]
	/// What the scope declares, sorted, where it is a world's root: its declarations and the instances of the wrappers
	/// it is forwarded.
	let declaredAtRoot: [Property]
	/// What the scope declares, sorted, beneath a world's root: those, and every property it is forwarded.
	let declaredBeneathRoot: [Property]
	/// Whether each dependency is an alias whose forms the scope declares, at a world's root and beneath it.
	let aliasIsDeclaredAtRoot: [Bool]
	let aliasIsDeclaredBeneathRoot: [Bool]
	/// The names the scope's own construction declares `@escaping`, sorted.
	let ownTypesDeclaredEscaping: [TypeDescription]
	/// The location of the first dependency of each property to generate's label, in their order.
	let entryLocations: [Dependency.DeclarationLocation?]
	/// For a call of another module's public mock, what each of its fills binds from its site's scope struct, in the order
	/// of the call's fill arguments (`FillsOfCall.structBindings(receivedByFillTarget:publicMockCallFillStructBindings:)`),
	/// and empty for any other scope. A public mock's caller hands its fills no memo and reads no case's caller reads, so
	/// what a fill binds reads the call's record alone: made once per record, it is made once per module however many
	/// worlds reach the call, where each world made it again, which grew with the fills times their fields in every world.
	let publicMockCallFillStructBindings: [ScopeGenerator.FillStructBindings]

	/// Each record's facts, made the first time a world being built reaches the record, by the record's identity: a
	/// record's facts read the record alone, which every table frozen from one map shares, so a world of any of them reads
	/// the same facts. It keeps each record alive, so no other record takes its address while it lives, and it lives as
	/// long as the world being built, or the module's type facts that hand it to every world they build
	/// (`TypeFactsModuleSet.Builder`).
	struct ByRecord {
		mutating func facts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
			let key = ObjectIdentifier(scope.identity)
			if let entry = factsByRecord[key] {
				return entry.facts
			}
			let facts = TypeFactsRecordFacts(of: scope)
			factsByRecord[key] = (scope.identity, facts)
			return facts
		}

		private var factsByRecord = [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]()
	}

	/// The location of the first dependency of each `@Instantiated` dependency no scope builds, in
	/// `instantiatedDependenciesNotGenerated` order.
	let notGeneratedLocations: [Dependency.DeclarationLocation?]

	/// The names a scope's own construction declares `@escaping`: its initializer's and its mock's, the fulfilling
	/// property of a non-erasing alias whose property's name they declare so, and those of the seam or public mock it calls,
	/// as `ScopeGenerator`'s `typesDeclaredEscaping` reads them before its children's, in a fixed order.
	private static func ownTypesDeclaredEscaping(of scope: ConstructionScope) -> [TypeDescription] {
		let instantiable = scope.instantiable
		var typesDeclaredEscaping = Set(instantiable.initializer?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(instantiable.mockInitializer?.typesDeclaredEscaping ?? [])
		let initializerTypesDeclaredEscaping = typesDeclaredEscaping
		for dependency in instantiable.dependencies where initializerTypesDeclaredEscaping.contains(dependency.property.typeDescription) {
			if case let .aliased(fulfillingProperty: fulfillingProperty, erasedToConcreteExistential: false, onlyIfAvailable: _) = dependency.source,
			   let fulfillingName = TypeDescription.attributed(fulfillingProperty.typeDescription, specifiers: [], attributes: ["escaping"]).nameDeclaredEscaping
			{
				typesDeclaredEscaping.insert(fulfillingName)
			}
		}
		typesDeclaredEscaping.formUnion(scope.publicMockCall?.typesDeclaredEscaping ?? [])
		typesDeclaredEscaping.formUnion(scope.seamCall?.typesDeclaredEscaping ?? [])
		return typesDeclaredEscaping.sorted()
	}
}

/// A world's dense IDs of the properties, types, labels, modules and declaration locations it reads, in the order the
/// graph's build first gives each, keyed by the class the generator's interner gives each value (`ConstructionInterner`),
/// which compares them as `==` does: the world reads the IDs its records hold and hashes no value. The values are the
/// generator's, each the first spelling of its class the world met, as a world that interned the values kept it.
///
/// A value no record holds an ID of (a dependency's, a leaf's, a form's, one a fill's memo or struct bindings derive) is
/// looked up by value, which builds a lookup of the world's values on first use
/// (`GenerationWork.Step.hashingWorldValues` counts each value hashed). Everything here is the world's own and dies with
/// the world's build, but the values the graph keeps.
struct TypeFactsWorldIDs: Sendable {
	/// The generator's IDs, which every record of the world's table holds.
	let interner: ConstructionInterner

	/// The world's ID of `property`.
	mutating func id(of property: PropertyID) -> Int32 {
		properties.id(ofClass: interner.classID(of: property).raw, global: property.raw, hashed: &valuesHashed) { interner.property(property) }
	}

	/// The world's ID of `type`.
	mutating func id(of type: TypeID) -> Int32 {
		types.id(ofClass: interner.classID(of: type).raw, global: type.raw, hashed: &valuesHashed) { interner.type(type) }
	}

	/// The world's ID of `label`.
	mutating func id(of label: LabelID) -> Int32 {
		labels.id(ofClass: interner.classID(of: label).raw, global: label.raw, hashed: &valuesHashed) { interner.label(label) }
	}

	/// The world's ID of `property`'s label.
	mutating func labelID(of property: PropertyID) -> Int32 {
		id(of: interner.labelID(of: property))
	}

	/// The world's ID of the module named `name`.
	mutating func moduleID(ofName name: String) -> Int32 {
		modules.id(ofValue: name, hashed: &valuesHashed)
	}

	/// The world's ID of `location`.
	mutating func id(of location: Dependency.DeclarationLocation) -> Int32 {
		locations.id(ofValue: location, hashed: &valuesHashed)
	}

	/// The world's ID of `property`'s label, which no record holds an ID of.
	mutating func labelID(of property: Property) -> Int32 {
		id(ofLabel: property.label)
	}

	/// The world's ID of `property`, which no record holds an ID of.
	mutating func id(of property: Property) -> Int32 {
		properties.id(ofValue: property, hashed: &valuesHashed)
	}

	/// The world's ID of `type`, which no record holds an ID of: a frontier's of a top graph, which the shared graph's
	/// rows hold by value.
	mutating func id(ofType type: TypeDescription) -> Int32 {
		types.id(ofValue: type, hashed: &valuesHashed)
	}

	/// The world's ID of `label`, which no record holds an ID of.
	mutating func id(ofLabel label: String) -> Int32 {
		labels.id(ofValue: label, hashed: &valuesHashed)
	}

	/// The world's ID of the property `declaration` is built as, or of a leaf's own property, which no record holds an ID of;
	/// `nil` for a world's root.
	mutating func id(ofPropertyOf declaration: TypeFactsDeclaration) -> Int32? {
		if let propertyID = declaration.propertyID {
			id(of: propertyID)
		} else if let property = declaration.property {
			id(of: property)
		} else {
			nil
		}
	}

	/// `id(ofPropertyOf:)`, when the world has given it one.
	mutating func existingID(ofPropertyOf declaration: TypeFactsDeclaration) -> Int32? {
		if let propertyID = declaration.propertyID {
			existingID(of: propertyID)
		} else if let property = declaration.property {
			existingID(of: property)
		} else {
			nil
		}
	}

	/// The world's ID of the label of the property `declaration` is built as, or of a leaf's own property, when the world
	/// has given it one.
	mutating func existingLabelID(ofPropertyOf declaration: TypeFactsDeclaration) -> Int32? {
		if let propertyID = declaration.propertyID {
			existingLabelID(of: propertyID)
		} else if let property = declaration.property {
			existingID(ofLabel: property.label)
		} else {
			nil
		}
	}

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: Property) -> Int32? {
		properties.existingID(ofValue: property, hashed: &valuesHashed)
	}

	/// The world's ID of `label`, when the world has given it one.
	mutating func existingID(ofLabel label: String) -> Int32? {
		labels.existingID(ofValue: label, hashed: &valuesHashed)
	}

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: PropertyID) -> Int32? {
		properties.existingID(ofClass: interner.classID(of: property).raw, hashed: &valuesHashed) { interner.property(property) }
	}

	/// The world's ID of `property`'s label, when the world has given it one.
	mutating func existingLabelID(of property: PropertyID) -> Int32? {
		let label = interner.labelID(of: property)
		return labels.existingID(ofClass: interner.classID(of: label).raw, hashed: &valuesHashed) { interner.label(label) }
	}

	/// The world's ID of the property a frontier's rows hold: by class where they hold the generator's ID.
	mutating func id(ofHeldProperty held: TypeFactsHeldProperty) -> Int32 {
		switch held {
		case let .id(property):
			id(of: property)
		case let .value(property):
			id(of: property)
		}
	}

	/// The world's ID of the property a seed's answer holds: by class where it holds the generator's ID.
	mutating func id(ofSeedProperty held: TypeFactsGraph.Seed.HeldProperty) -> Int32 {
		if held.classID >= 0 {
			properties.id(ofClass: held.classID, global: held.globalID, hashed: &valuesHashed) { held.property }
		} else {
			id(of: held.property)
		}
	}

	/// `id(ofSeedProperty:)`, when the world has given it one.
	mutating func existingID(ofSeedProperty held: TypeFactsGraph.Seed.HeldProperty) -> Int32? {
		if held.classID >= 0 {
			properties.existingID(ofClass: held.classID, hashed: &valuesHashed) { held.property }
		} else {
			existingID(of: held.property)
		}
	}

	/// The world's ID of the type a frontier's rows hold: by class where they hold the generator's ID.
	mutating func id(ofHeldType held: TypeFactsHeldType) -> Int32 {
		switch held {
		case let .id(type):
			id(of: type)
		case let .value(type):
			id(ofType: type)
		}
	}

	/// The world's ID of the label a frontier's rows hold: by class where they hold the generator's ID.
	mutating func id(ofHeldLabel held: TypeFactsHeldLabel) -> Int32 {
		switch held {
		case let .id(label):
			id(of: label)
		case let .value(label):
			id(ofLabel: label)
		}
	}

	/// The property of the world's ID `id`, as a frontier's rows hold it: the generator's ID where the world gave it its
	/// ID by class, else the value.
	func heldProperty(of id: Int32) -> TypeFactsHeldProperty {
		let global = properties.globalIDs[Int(id)]
		return global >= 0 ? .id(interner.propertyID(raw: global)) : .value(properties.values[Int(id)])
	}

	/// The type of the world's ID `id`, as a frontier's rows hold it.
	func heldType(of id: Int32) -> TypeFactsHeldType {
		let global = types.globalIDs[Int(id)]
		return global >= 0 ? .id(interner.typeID(raw: global)) : .value(types.values[Int(id)])
	}

	/// The label of the world's ID `id`, as a frontier's rows hold it.
	func heldLabel(of id: Int32) -> TypeFactsHeldLabel {
		let global = labels.globalIDs[Int(id)]
		return global >= 0 ? .id(interner.labelID(raw: global)) : .value(labels.values[Int(id)])
	}

	private(set) var properties = TypeFactsClassInterner<Property>()
	private(set) var types = TypeFactsClassInterner<TypeDescription>()
	private(set) var labels = TypeFactsClassInterner<String>()
	private(set) var modules = TypeFactsClassInterner<String>()
	private(set) var locations = TypeFactsClassInterner<Dependency.DeclarationLocation>()
	/// How many values the world has hashed: each value a lookup by value asks about or holds.
	private(set) var valuesHashed = 0
}

/// A value one world hands another of the same module (a mock world's frontier rows, `TypeFactsGraph.FrontierRows`):
/// the generator's ID of it where the world that holds it gave it its ID by class, which the world it is handed to reads
/// by class too, hashing no value, and otherwise the value. Both worlds read the module's one ID space
/// (`ConstructionInterner`), which never renumbers, so an ID names one value in either.
enum TypeFactsHeldValue<ID: Sendable, Value: Sendable>: Sendable {
	case id(ID)
	case value(Value)
}

typealias TypeFactsHeldProperty = TypeFactsHeldValue<PropertyID, Property>
typealias TypeFactsHeldType = TypeFactsHeldValue<TypeID, TypeDescription>
typealias TypeFactsHeldLabel = TypeFactsHeldValue<LabelID, String>

/// A world's dense IDs of one kind of value, keyed by the class ID the generator gives each value, in the order the
/// graph's build first gives each, with the generator's ID of the first value of each, or -1 for one given by value.
struct TypeFactsClassInterner<Value: Hashable & Sendable>: Sendable {
	mutating func id(ofClass classID: Int32, global: Int32, hashed: inout Int, _ value: () -> Value) -> Int32 {
		if let id = idByClass[classID] {
			return id
		}
		let value = value()
		if idByValue != nil {
			hashed += 1
			if let id = idByValue?[value] {
				idByClass[classID] = id
				return id
			}
		}
		let id = Int32(values.count)
		idByClass[classID] = id
		idByValue?[value] = id
		values.append(value)
		globalIDs.append(global)
		return id
	}

	func existingID(ofClass classID: Int32) -> Int32? {
		idByClass[classID]
	}

	/// The ID of the value of class `classID`, when the world has given it one, by class or by value: a value given its ID
	/// by value is found by value, and its class then remembered.
	mutating func existingID(ofClass classID: Int32, hashed: inout Int, _ value: () -> Value) -> Int32? {
		if let id = idByClass[classID] {
			return id
		}
		guard !values.isEmpty, let id = existingID(ofValue: value(), hashed: &hashed) else { return nil }
		idByClass[classID] = id
		return id
	}

	mutating func id(ofValue value: Value, hashed: inout Int) -> Int32 {
		if let id = existingID(ofValue: value, hashed: &hashed) {
			return id
		}
		let id = Int32(values.count)
		idByValue?[value] = id
		values.append(value)
		globalIDs.append(-1)
		return id
	}

	mutating func existingID(ofValue value: Value, hashed: inout Int) -> Int32? {
		if idByValue == nil {
			var idByValue = [Value: Int32]()
			for (id, value) in values.enumerated() {
				idByValue[value] = Int32(id)
			}
			hashed += values.count
			self.idByValue = idByValue
		}
		hashed += 1
		return idByValue?[value]
	}

	private(set) var values = [Value]()
	private(set) var globalIDs = [Int32]()
	private var idByClass = [Int32: Int32]()
	/// Built on the first lookup by value, and kept up to date after it.
	private var idByValue: [Value: Int32]?
}
