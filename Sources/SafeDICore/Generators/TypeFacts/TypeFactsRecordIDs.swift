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

/// What a world of per-type facts reads of one scope record, by the generator's IDs, interned once when the record is
/// frozen (`FrozenScopeMap`), so that no world built from the record hashes a property, a type, a label, a module's name
/// or a declaration location again (`TypeFactsWorldIDs`). Held by the record for as long as its table lives.
struct TypeFactsRecordIDs: Sendable {
	init(freezing scope: Scope, interningIn space: ConstructionInternerSpace) {
		let instantiable = scope.instantiable
		var dependencyByLabel = [String: Dependency]()
		for dependency in instantiable.dependencies where dependencyByLabel[dependency.property.label] == nil {
			dependencyByLabel[dependency.property.label] = dependency
		}
		// The location of the first dependency of `label`, which a world's binding of the label names.
		func location(ofLabel label: String) -> LocationID? {
			dependencyByLabel[label]?.declarationLocation.map { space.intern(location: $0) }
		}
		var createdLabels = Set<String>()
		for dependency in instantiable.dependencies {
			switch dependency.source {
			case .instantiated, .forwarded:
				createdLabels.insert(dependency.property.label)
			case .received, .aliased:
				break
			}
		}
		var dependencyProperties = [PropertyID]()
		var aliasFulfillingProperties = [PropertyID?]()
		var aliasFulfillingLabelIsCreated = [Bool]()
		var dependencyLocations = [LocationID?]()
		for dependency in instantiable.dependencies {
			dependencyProperties.append(space.intern(dependency.property))
			dependencyLocations.append(location(ofLabel: dependency.property.label))
			if case let .aliased(fulfillingProperty, _, _) = dependency.source {
				aliasFulfillingProperties.append(space.intern(fulfillingProperty))
				aliasFulfillingLabelIsCreated.append(createdLabels.contains(fulfillingProperty.label))
			} else {
				aliasFulfillingProperties.append(nil)
				aliasFulfillingLabelIsCreated.append(false)
			}
		}
		self.dependencyProperties = dependencyProperties
		self.aliasFulfillingProperties = aliasFulfillingProperties
		self.aliasFulfillingLabelIsCreated = aliasFulfillingLabelIsCreated
		self.dependencyLocations = dependencyLocations
		// A world's root is handed its forwarded properties by no scope above it, so they hide nothing its tree receives
		// but the instances of the wrappers among them, which its tree reads from those wrappers.
		let declaredAtRoot = scope.propertiesToDeclare.union(scope.forwardedLazilyInstantiatedInstanceProperties)
		var declaredBeneathRoot = declaredAtRoot
		for dependency in instantiable.dependencies where dependency.source == .forwarded {
			declaredBeneathRoot.insert(dependency.property)
		}
		self.declaredAtRoot = declaredAtRoot.sorted().map { space.intern($0) }
		self.declaredBeneathRoot = declaredBeneathRoot.sorted().map { space.intern($0) }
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
		ownTypesDeclaredEscaping = Self.ownTypesDeclaredEscaping(of: scope).map { space.intern($0) }
		requiredThroughAlias = (scope.seamCall?.requiredThroughAliasProperties.sorted() ?? []).map { space.intern($0) }
		var entryProperties = [PropertyID]()
		var entryAliasFulfillingProperties = [PropertyID?]()
		var entryLocations = [LocationID?]()
		for propertyToGenerate in scope.propertiesToGenerate {
			switch propertyToGenerate {
			case let .instantiated(property, _, _), let .hole(property, _, _):
				entryProperties.append(space.intern(property))
				entryAliasFulfillingProperties.append(nil)
				entryLocations.append(location(ofLabel: property.label))
			case let .aliased(property, fulfillingProperty, _, _, _):
				entryProperties.append(space.intern(property))
				entryAliasFulfillingProperties.append(space.intern(fulfillingProperty))
				entryLocations.append(location(ofLabel: property.label))
			}
		}
		self.entryProperties = entryProperties
		self.entryAliasFulfillingProperties = entryAliasFulfillingProperties
		self.entryLocations = entryLocations
		notGeneratedProperties = scope.instantiatedDependenciesNotGenerated.map { space.intern($0.property) }
		notGeneratedLocations = scope.instantiatedDependenciesNotGenerated.map { location(ofLabel: $0.property.label) }
		moduleName = instantiable.moduleName.map { space.intern(label: $0) }
		declaredPropertyForms = scope.sortedDeclaredPropertyForms.map { property, forms in
			(space.intern(property), forms.sorted().map(\.asSource).joined(separator: ", "))
		}
	}

	/// Each dependency's property, in the order the instantiable declares them.
	let dependencyProperties: [PropertyID]
	/// Each dependency's fulfilling property where it is an alias, else `nil`, in the same order.
	let aliasFulfillingProperties: [PropertyID?]
	/// Whether each dependency is an alias whose fulfilling label the scope instantiates or forwards, which the alias then
	/// renames, in the same order.
	let aliasFulfillingLabelIsCreated: [Bool]
	/// The location of the first dependency of each dependency's label, in the same order.
	let dependencyLocations: [LocationID?]
	/// What the scope declares, sorted, where it is a world's root: its declarations and the instances of the wrappers
	/// it is forwarded.
	let declaredAtRoot: [PropertyID]
	/// What the scope declares, sorted, beneath a world's root: those, and every property it is forwarded.
	let declaredBeneathRoot: [PropertyID]
	/// Whether each dependency is an alias whose forms the scope declares, at a world's root and beneath it.
	let aliasIsDeclaredAtRoot: [Bool]
	let aliasIsDeclaredBeneathRoot: [Bool]
	/// The names the scope's own construction declares `@escaping`, sorted.
	let ownTypesDeclaredEscaping: [TypeID]
	/// The pass-throughs a seam call's tree requires through an alias received only if available, sorted.
	let requiredThroughAlias: [PropertyID]
	/// The property of each of the scope's properties to generate, in their order.
	let entryProperties: [PropertyID]
	/// The fulfilling property of each property to generate that is an alias, else `nil`, in the same order.
	let entryAliasFulfillingProperties: [PropertyID?]
	/// The location of the first dependency of each property to generate's label, in the same order.
	let entryLocations: [LocationID?]
	/// The property of each `@Instantiated` dependency no scope builds, in `instantiatedDependenciesNotGenerated` order.
	let notGeneratedProperties: [PropertyID]
	/// The location of the first dependency of each one's label, in the same order.
	let notGeneratedLocations: [LocationID?]
	/// The name of the instantiable's module, as a label.
	let moduleName: LabelID?
	/// Each of `Scope.sortedDeclaredPropertyForms`, in its order: the property's ID, and the text of the forms it provides,
	/// sorted, which a world's variants key their answers by.
	let declaredPropertyForms: [(property: PropertyID, forms: String)]

	/// The names a scope's own construction declares `@escaping`: its initializer's and its mock's, the fulfilling
	/// property of a non-erasing alias whose property's name they declare so, and those of the seam or public mock it calls,
	/// as `ScopeGenerator`'s `typesDeclaredEscaping` reads them before its children's, in a fixed order.
	private static func ownTypesDeclaredEscaping(of scope: Scope) -> [TypeDescription] {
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
/// A value no record holds an ID of (one a fill's memo or struct bindings derive) is looked up by value, which builds a
/// lookup of the world's values on first use, so only a world that reads such a value hashes any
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

	/// The world's ID of the module named `name`, a label of the generator's interner.
	mutating func moduleID(of name: LabelID) -> Int32 {
		modules.id(ofClass: interner.classID(of: name).raw, global: name.raw, hashed: &valuesHashed) { interner.label(name) }
	}

	/// The world's ID of `location`.
	mutating func id(of location: LocationID) -> Int32 {
		locations.id(ofClass: location.raw, global: location.raw, hashed: &valuesHashed) { interner.location(location) }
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

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: Property) -> Int32? {
		properties.existingID(ofValue: property, hashed: &valuesHashed)
	}

	/// The world's ID of `label`, when the world has given it one.
	mutating func existingID(ofLabel label: String) -> Int32? {
		labels.existingID(ofValue: label, hashed: &valuesHashed)
	}

	/// The world's ID of `property`, when the world has given it one.
	func existingID(of property: PropertyID) -> Int32? {
		properties.existingID(ofClass: interner.classID(of: property).raw)
	}

	/// The world's ID of `property`'s label, when the world has given it one.
	func existingLabelID(of property: PropertyID) -> Int32? {
		labels.existingID(ofClass: interner.classID(of: interner.labelID(of: property)).raw)
	}

	/// The generator's ID of the property the world's `property` names, or `nil` where it was given by value.
	func globalID(ofProperty property: Int32) -> PropertyID? {
		let global = properties.globalIDs[Int(property)]
		return global < 0 ? nil : interner.propertyID(raw: global)
	}

	private(set) var properties = TypeFactsClassInterner<Property>()
	private(set) var types = TypeFactsClassInterner<TypeDescription>()
	private(set) var labels = TypeFactsClassInterner<String>()
	private(set) var modules = TypeFactsClassInterner<String>()
	private(set) var locations = TypeFactsClassInterner<Dependency.DeclarationLocation>()
	/// How many values the world has hashed: each value a lookup by value asks about or holds.
	private(set) var valuesHashed = 0
}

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
