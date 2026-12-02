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
		declaredPropertyFormsTexts = scope.sortedDeclaredPropertyForms.map(\.forms.spelledInOrder)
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
	/// The forms each of the scope's declarations provides, as an answer's text spells them, in the order of
	/// `ConstructionScope.sortedDeclaredPropertyForms`: spelled once per record, where each world's answers spelled them
	/// again (`TypeFactsGraph.AnswerTable`).
	let declaredPropertyFormsTexts: [String]
	/// The location of the first dependency of each property to generate's label, in their order.
	let entryLocations: [Dependency.DeclarationLocation?]
	/// For a call of another module's public mock, what each of its fills binds from its site's scope struct, in the order
	/// of the call's fill arguments (`FillsOfCall.structBindings(receivedByFillTarget:publicMockCallFillStructBindings:)`),
	/// and empty for any other scope. A public mock's caller hands its fills no memo and reads no case's caller reads, so
	/// what a fill binds reads the call's record alone: made once per record, it is made once per module however many
	/// worlds reach the call, where each world made it again, which grew with the fills times their fields in every world.
	let publicMockCallFillStructBindings: [ScopeGenerator.FillStructBindings]

	/// Each record's facts, and the dispatchers of each call record (`fillSendabilityDispatchers(of:)`), made the first
	/// time a world being built reaches the record, by the record's identity: a
	/// record's facts read the record alone, which every table frozen from one map shares, so a world of any of them reads
	/// the same facts, and the order records are reached in reaches no fact. It keeps each record alive, so no other record
	/// takes its address while it lives, and it lives as long as the world being built, or its owner that hands it to every
	/// world it builds: the module's type facts (`TypeFactsModuleSet.Builder`), and the mock driver's serial phase, which
	/// hands one to the mock worlds' shared graph and every world it names a root from, then freezes it for the lowering
	/// (`frozen()`).
	struct ByRecord {
		init() {
			module = nil
		}

		/// A store that reads `module`'s facts first and makes, for this store alone, only those of a record `module` lacks,
		/// each counted (`GenerationWork.Step.makingRecordFactsMissingFromModule`): a lowering task's, which stores nothing
		/// in the module's.
		init(reading module: Frozen) {
			self.module = module
			tables = module.tables
		}

		mutating func facts(of scope: ConstructionScope) -> TypeFactsRecordFacts {
			if let facts = module?.facts(of: scope) {
				return facts
			}
			let key = ObjectIdentifier(scope.identity)
			if let entry = factsByRecord[key] {
				return entry.facts
			}
			let facts = TypeFactsRecordFacts(of: scope)
			GenerationWork.record(1, by: module == nil ? .makingRecordFacts : .makingRecordFactsMissingFromModule)
			factsByRecord[key] = (scope.identity, facts)
			return facts
		}

		/// Gives the module's IDs, in the store's tables, to the property `declaration` is built as and to each its record
		/// declares or receives, and makes their facts (`TypeFactsModuleTables.publishedPropertyFacts(hashed:)`): for the
		/// mock worlds' top graphs, built in tasks that read the tables frozen, so that a property many worlds give has its
		/// facts made once, for the module, and no task makes them again.
		mutating func givingModuleIDs(toPropertiesOf declaration: TypeFactsDeclaration) {
			var ids = TypeFactsWorldIDs(interner: declaration.scope.interner, tables: tables)
			tables = TypeFactsModuleTables()
			_ = ids.id(ofPropertyOf: declaration)
			for dependency in declaration.scope.instantiable.dependencies {
				_ = ids.id(of: dependency.property)
				if case let .aliased(fulfillingProperty, _, _) = dependency.source {
					_ = ids.id(of: fulfillingProperty)
				}
			}
			_ = ids.propertyFacts(comparesForms: true)
			tables = ids.returningTables()
		}

		/// The dispatchers of the call `scope`'s record makes (`TypeFactsFillSendability.recordDispatchers(of:)`), made the
		/// first time a walk reaches the record, as its facts are. `frozen()` leaves them out: a lowering task's store makes
		/// those of the calls its world reaches, which the serial phase's worlds already decided. The mock worlds' top
		/// graphs, built in tasks of their own, read them frozen (`frozenWithFillSendabilityDispatchers()`).
		mutating func fillSendabilityDispatchers(of scope: ConstructionScope) -> [TypeFactsFillSendability.RecordDispatcher] {
			if let dispatchers = module?.fillSendabilityDispatchers(of: scope) {
				return dispatchers
			}
			let key = ObjectIdentifier(scope.identity)
			if let entry = dispatchersByRecord[key] {
				return entry.dispatchers
			}
			let dispatchers = TypeFactsFillSendability.recordDispatchers(of: scope)
			dispatchersByRecord[key] = (scope.identity, dispatchers)
			return dispatchers
		}

		/// The facts this store made, and those of the store it reads, which take no more: read by tasks that run at once.
		func frozen() -> Frozen {
			var factsByRecord = module?.factsByRecord ?? [:]
			factsByRecord.merge(self.factsByRecord) { module, _ in module }
			return Frozen(factsByRecord: factsByRecord, dispatchersByRecord: [:], tables: tables.frozen())
		}

		/// The facts and the call dispatchers this store made, for the mock worlds' top graphs, which tasks build at once
		/// (`MockWorldsSharedGraph`), with those of the store it reads.
		func frozenWithFillSendabilityDispatchers() -> Frozen {
			var dispatchersByRecord = module?.dispatchersByRecord ?? [:]
			dispatchersByRecord.merge(self.dispatchersByRecord) { module, _ in module }
			let frozen = frozen()
			return Frozen(factsByRecord: frozen.factsByRecord, dispatchersByRecord: dispatchersByRecord, tables: frozen.tables)
		}

		/// Each record's facts, frozen: every record a store reached, kept alive with its facts for as long as a holder
		/// keeps this. The mock driver's lives until its last lowering task returns.
		struct Frozen: Sendable {
			/// The facts of `scope`'s record, or `nil` where no world the store built reached it.
			func facts(of scope: ConstructionScope) -> TypeFactsRecordFacts? {
				factsByRecord[ObjectIdentifier(scope.identity)]?.facts
			}

			/// The dispatchers of `scope`'s record's call, or `nil` where the store froze none of it.
			func fillSendabilityDispatchers(of scope: ConstructionScope) -> [TypeFactsFillSendability.RecordDispatcher]? {
				dispatchersByRecord[ObjectIdentifier(scope.identity)]?.dispatchers
			}

			fileprivate let factsByRecord: [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]
			fileprivate let dispatchersByRecord: [ObjectIdentifier: (record: ScopeRecord, dispatchers: [TypeFactsFillSendability.RecordDispatcher])]
			/// The store's tables, frozen (`TypeFactsModuleTables.frozen()`): a store reading this one serves its worlds the
			/// module's IDs, and each world numbers only what they lack.
			fileprivate let tables: TypeFactsModuleTables
		}

		/// The tables every world this store serves numbers its labels, reads, types and properties in
		/// (`TypeFactsModuleTables`), so that their IDs mean one value in each of them: for a store reading a frozen one,
		/// that store's tables, frozen, which the store's own worlds number after.
		var tables = TypeFactsModuleTables()

		private let module: Frozen?
		private var factsByRecord = [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]()
		/// The dispatchers of each call record a walk this store served reached, each kept with its record, as the facts are.
		private var dispatchersByRecord = [ObjectIdentifier: (record: ScopeRecord, dispatchers: [TypeFactsFillSendability.RecordDispatcher])]()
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
	/// The world's IDs over `interner`, numbering labels in `tables`, which the world gives back once built
	/// (`returningTables()`): a world's label ID is then every world's of the tables, while each world lists only the
	/// labels it gave an ID (`labelsGiven`).
	init(interner: ConstructionInterner, tables: TypeFactsModuleTables = TypeFactsModuleTables()) {
		self.interner = interner
		self.tables = tables
	}

	/// The generator's IDs, which every record of the world's table holds.
	let interner: ConstructionInterner

	/// The tables, with what this world added, for the next world built: the world's IDs give no more labels after.
	mutating func returningTables() -> TypeFactsModuleTables {
		let tables = tables
		self.tables = TypeFactsModuleTables()
		return tables
	}

	/// Each label the world gave an ID, by that ID, in the order the world first gave each.
	private(set) var labelsGiven = [Int32]()
	/// Each read the world gave an ID, by that ID, in the order the world first gave each.
	private(set) var readsGiven = [Int32]()
	/// Each type the world gave an ID, by that ID, in the order the world first gave each.
	private(set) var typesGiven = [Int32]()
	/// Each property the world gave an ID, by that ID, in the order the world first gave each.
	private(set) var propertiesGiven = [Int32]()

	/// The world's ID of `read`, every world's of the tables.
	mutating func id(of read: Read) -> Int32 {
		let id = tables.reads.id(of: read)
		if isReadGiven.insert(id).inserted {
			readsGiven.append(id)
		}
		return id
	}

	/// Each read of the tables, by ID, which holds the world's own: for the world's build alone, as `labelValues` is.
	var readValues: TypeFactsTableValues<Read> {
		tables.reads.values
	}

	/// Each read of the tables, published, which a world keeps: called once the world has given every read an ID.
	mutating func publishedReads() -> TypeFactsSharedValues<Read> {
		tables.publishedReads()
	}

	/// The world's ID of `read`, without listing it among the reads the world gave: for the oracle that folds a served
	/// declaration again under a test, so that the world lists the same reads whether a test watches. The module's row of
	/// the declaration holds every read its subtree makes, so the tables give no new ID here unless that row is wrong.
	mutating func unlistedID(of read: Read) -> Int32 {
		tables.reads.id(of: read)
	}

	/// The module's row of what `declaration`'s subtree reads from above in the world's mode, as its position in
	/// `servedReadRows(forMockGeneration:)`, where an earlier world of the tables handed the module that row.
	func servedReadRow(of declaration: TypeFactsDeclaration, forMockGeneration: Bool) -> Int32? {
		tables.columns[forMockGeneration ? 1 : 0].reads.servedReadRow(of: declaration)
	}

	/// The module's rows of reads in the world's mode, which the world's nodes read at `rowByNode`
	/// (`TypeFactsModuleReads.readRowsInIDOrder`).
	func servedReadRows(rowByNode: [Int32], forMockGeneration: Bool) -> ServedReadRows {
		let reads = tables.columns[forMockGeneration ? 1 : 0].reads
		return ServedReadRows(rowByNode: rowByNode, rows: reads.readRowsInIDOrder, labelRows: reads.labelRowsInReadOrder)
	}

	/// The text of each label of the tables, by ID, which holds the world's own: for the world's build alone, which keeps
	/// no reference to it (`TypeFactsModuleTables.publishedLabelTexts()` gives the texts a world keeps).
	var labelValues: TypeFactsTableValues<String> {
		tables.labels.values
	}

	private var tables: TypeFactsModuleTables
	/// The labels the world gave an ID, to tell them from those other worlds of the tables gave.
	private var isLabelGiven = Set<Int32>()
	private var isReadGiven = Set<Int32>()
	private var isTypeGiven = Set<Int32>()
	private var isPropertyGiven = Set<Int32>()

	private mutating func given(property: Int32) -> Int32 {
		if isPropertyGiven.insert(property).inserted {
			propertiesGiven.append(property)
		}
		return property
	}

	private func givenByThisWorld(property: Int32?) -> Int32? {
		property.flatMap { isPropertyGiven.contains($0) ? $0 : nil }
	}

	private mutating func given(type: Int32) -> Int32 {
		if isTypeGiven.insert(type).inserted {
			typesGiven.append(type)
		}
		return type
	}

	private mutating func given(label: Int32) -> Int32 {
		if isLabelGiven.insert(label).inserted {
			labelsGiven.append(label)
		}
		return label
	}

	private func givenByThisWorld(_ label: Int32?) -> Int32? {
		label.flatMap { isLabelGiven.contains($0) ? $0 : nil }
	}

	/// The world's ID of `property`, every world's of the tables.
	mutating func id(of property: PropertyID) -> Int32 {
		given(property: tables.properties.id(ofClass: interner.classID(of: property).raw, global: property.raw, hashed: &valuesHashed) { interner.property(property) })
	}

	/// The world's ID of `type`, every world's of the tables.
	mutating func id(of type: TypeID) -> Int32 {
		given(type: tables.types.id(ofClass: interner.classID(of: type).raw, global: type.raw, hashed: &valuesHashed) { interner.type(type) })
	}

	/// The world's ID of `label`.
	mutating func id(of label: LabelID) -> Int32 {
		given(label: tables.labels.id(ofClass: interner.classID(of: label).raw, global: label.raw, hashed: &valuesHashed) { interner.label(label) })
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

	/// The world's ID of `property`, which no record holds an ID of, every world's of the tables.
	mutating func id(of property: Property) -> Int32 {
		given(property: tables.properties.id(ofValue: property, hashed: &valuesHashed))
	}

	/// The world's ID of `type`, which no record holds an ID of: a frontier's of a top graph, which the shared graph's
	/// rows hold by value.
	mutating func id(ofType type: TypeDescription) -> Int32 {
		given(type: tables.types.id(ofValue: type, hashed: &valuesHashed))
	}

	/// The world's ID of `label`, which no record holds an ID of.
	mutating func id(ofLabel label: String) -> Int32 {
		given(label: tables.labels.id(ofValue: label, hashed: &valuesHashed))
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

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: Property) -> Int32? {
		givenByThisWorld(property: tables.properties.existingID(ofValue: property, hashed: &valuesHashed))
	}

	/// The world's ID of `label`, when the world has given it one.
	mutating func existingID(ofLabel label: String) -> Int32? {
		givenByThisWorld(tables.labels.existingID(ofValue: label, hashed: &valuesHashed))
	}

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: PropertyID) -> Int32? {
		givenByThisWorld(property: tables.properties.existingID(ofClass: interner.classID(of: property).raw, hashed: &valuesHashed) { interner.property(property) })
	}

	/// The world's ID of `property`'s label, when the world has given it one.
	mutating func existingLabelID(of property: PropertyID) -> Int32? {
		let label = interner.labelID(of: property)
		return givenByThisWorld(tables.labels.existingID(ofClass: interner.classID(of: label).raw, hashed: &valuesHashed) { interner.label(label) })
	}

	/// Each property of the tables, by ID, which holds the world's own: for the world's build alone, as `labelValues` is.
	var propertyValues: TypeFactsTableValues<Property> {
		tables.properties.values
	}

	/// Each property of the tables, published, which a world keeps: called once the world has given every property an ID.
	mutating func publishedProperties() -> TypeFactsSharedValues<Property> {
		tables.publishedProperties()
	}

	/// The facts of every property of the tables (`TypeFactsPropertyFacts`), made once for every world of the tables, read
	/// with or without forms as `comparesForms` says. The world gives an ID to what the facts name of each property it
	/// gave one, as a world that made them itself did: its label, its unwrapped form, the instance a lazy wrapper creates
	/// and, where it compares forms, the forms, in that order, property by property.
	mutating func propertyFacts(comparesForms: Bool) -> TypeFactsPropertyFacts {
		var facts = tables.publishedPropertyFacts(hashed: &valuesHashed)
		facts.comparesForms = comparesForms
		while propertiesWithFactsGiven < propertiesGiven.count {
			let property = propertiesGiven[propertiesWithFactsGiven]
			_ = given(label: facts.labels[Int(property)])
			_ = given(property: facts.unwrapped[Int(property)])
			let instance = facts.instances[Int(property)]
			if instance >= 0 {
				_ = given(property: instance)
			}
			for form in facts.formsRead(by: property) {
				_ = given(property: form)
			}
			for form in facts.formsProvided(by: property) {
				_ = given(property: form)
			}
			propertiesWithFactsGiven += 1
		}
		return facts
	}

	/// Whether the world gave an ID to a property since it last read the facts (`propertyFacts(comparesForms:)`).
	var hasPropertiesWithoutFacts: Bool {
		propertiesWithFactsGiven < propertiesGiven.count
	}

	/// How many of `propertiesGiven` the world gave what their facts name.
	private var propertiesWithFactsGiven = 0

	private(set) var modules = TypeFactsClassInterner<String>()
	private(set) var locations = TypeFactsClassInterner<Dependency.DeclarationLocation>()
	/// How many values the world has hashed: each value a lookup by value asks about or holds.
	private(set) var valuesHashed = 0
}

/// A world's dense IDs of one kind of value, keyed by the class ID the generator gives each value, in the order the
/// graph's build first gives each. Over a frozen base (`frozen()`), which every world of a phase built at once shares
/// without copying, it gives the base's IDs and numbers only what the base lacks, after them.
struct TypeFactsClassInterner<Value: Hashable & Sendable>: Sendable {
	mutating func id(ofClass classID: Int32, global _: Int32, hashed: inout Int, _ value: () -> Value) -> Int32 {
		if let id = base?.idByClass[classID] ?? idByClass[classID] {
			return id
		}
		let value = value()
		if let base, base.holdsValuesGivenByValue {
			hashed += 1
			if let id = base.idByValue[value] {
				idByClass[classID] = id
				return id
			}
		}
		if idByValue != nil {
			hashed += 1
			if let id = idByValue?[value] {
				idByClass[classID] = id
				return id
			}
		}
		let id = Int32(baseCount + localValues.count)
		idByClass[classID] = id
		idByValue?[value] = id
		localValues.append(value)
		return id
	}

	func existingID(ofClass classID: Int32) -> Int32? {
		base?.idByClass[classID] ?? idByClass[classID]
	}

	/// The ID of the value of class `classID`, when the world has given it one, by class or by value: a value given its ID
	/// by value is found by value, and its class then remembered.
	mutating func existingID(ofClass classID: Int32, hashed: inout Int, _ value: () -> Value) -> Int32? {
		if let id = existingID(ofClass: classID) {
			return id
		}
		guard baseCount + localValues.count > 0, let id = existingID(ofValue: value(), hashed: &hashed) else { return nil }
		idByClass[classID] = id
		return id
	}

	mutating func id(ofValue value: Value, hashed: inout Int) -> Int32 {
		if let id = existingID(ofValue: value, hashed: &hashed) {
			return id
		}
		let id = Int32(baseCount + localValues.count)
		idByValue?[value] = id
		localValues.append(value)
		holdsValuesGivenByValue = true
		return id
	}

	mutating func existingID(ofValue value: Value, hashed: inout Int) -> Int32? {
		if let base {
			hashed += 1
			if let id = base.idByValue[value] {
				return id
			}
		}
		if idByValue == nil {
			var idByValue = [Value: Int32]()
			let baseCount = baseCount
			for (offset, value) in localValues.enumerated() {
				idByValue[value] = Int32(baseCount + offset)
			}
			hashed += localValues.count
			self.idByValue = idByValue
		}
		hashed += 1
		return idByValue?[value]
	}

	/// Each value by its ID: the base's, then this interner's own.
	var values: TypeFactsTableValues<Value> {
		TypeFactsTableValues(base: base?.values ?? [], local: localValues)
	}

	/// The interner with every value it holds frozen into a base, looked up by class and by value, which copies of it share
	/// and number after: made once per freeze, in time and space linear in the values.
	func frozen() -> TypeFactsClassInterner<Value> {
		var values = base?.values ?? []
		values.append(contentsOf: localValues)
		var idByClass = base?.idByClass ?? [:]
		idByClass.merge(self.idByClass) { base, _ in base }
		var idByValue = [Value: Int32](minimumCapacity: values.count)
		for (id, value) in values.enumerated() {
			idByValue[value] = Int32(id)
		}
		var frozen = TypeFactsClassInterner<Value>()
		frozen.base = Base(values: values, idByClass: idByClass, idByValue: idByValue, holdsValuesGivenByValue: holdsValuesGivenByValue || (base?.holdsValuesGivenByValue ?? false))
		return frozen
	}

	private final class Base: Sendable {
		init(values: [Value], idByClass: [Int32: Int32], idByValue: [Value: Int32], holdsValuesGivenByValue: Bool) {
			self.values = values
			self.idByClass = idByClass
			self.idByValue = idByValue
			self.holdsValuesGivenByValue = holdsValuesGivenByValue
		}

		let values: [Value]
		let idByClass: [Int32: Int32]
		let idByValue: [Value: Int32]
		/// Whether some value was given its ID by value: only then can a value of a class the base lacks equal one it holds.
		let holdsValuesGivenByValue: Bool
	}

	private var baseCount: Int {
		base?.values.count ?? 0
	}

	private var base: Base?
	private var localValues = [Value]()
	private var idByClass = [Int32: Int32]()
	/// Built on the first lookup by value, and kept up to date after it: this interner's own values alone.
	private var idByValue: [Value: Int32]?
	/// Whether this interner gave some value its ID by value.
	private var holdsValuesGivenByValue = false
}

/// The values of a table by ID: those of a frozen base every world of a phase shares, then the world's own.
struct TypeFactsTableValues<Value: Sendable>: RandomAccessCollection, Sendable {
	init(base: [Value], local: [Value]) {
		self.base = base
		self.local = local
	}

	var startIndex: Int {
		0
	}

	var endIndex: Int {
		base.count + local.count
	}

	subscript(position: Int) -> Value {
		position < base.count ? base[position] : local[position - base.count]
	}

	/// The values as one array: the world's own alone, uncopied, where there is no base.
	var array: [Value] {
		base.isEmpty ? local : base + local
	}

	private let base: [Value]
	private let local: [Value]
}
