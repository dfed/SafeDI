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
		var fillKeyTexts = [String]()
		for case let .fill(hole, _, _) in scope.holeArguments {
			fillKeyTexts.append(ScopeGenerator.fillKey(of: hole))
		}
		self.fillKeyTexts = fillKeyTexts
	}

	/// The key of each fill the scope's call passes (`ScopeGenerator.fillKey(of:)`), in the order of its hole arguments:
	/// spelled once per record, where each world that walks the call spelled them again (`TypeFactsWalk`).
	let fillKeyTexts: [String]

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

	/// Each record's facts, and the dispatchers of each call record (`callDispatchers(of:)`), made the first
	/// time a world being built reaches the record, by the record's identity: a
	/// record's facts read the record alone, which every table frozen from one map shares, so a world of any of them reads
	/// the same facts, and the order records are reached in reaches no fact. It keeps each record alive, so no other record
	/// takes its address while it lives, and it lives as long as the world being built, or its owner that hands it to every
	/// world it builds: the module's type facts (`TypeFactsModuleSet.Builder`), and the mock driver's serial phase, which
	/// hands one to the mock worlds' shared graph and every world it names a root from, then freezes it for the lowering
	/// (`frozen()`).
	struct ByRecord: Sendable {
		init() {
			module = nil
		}

		/// A store that reads `module`'s facts first and makes, for this store alone, only those of a record `module` lacks,
		/// each counted (`GenerationWork.Step.makingRecordFactsMissingFromModule`): a lowering task's, which stores nothing
		/// in the module's.
		init(reading module: Frozen) {
			self.module = module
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

		/// Takes the facts `other` made of records this store reads from no module and has not made, so that a world built
		/// of this store reads them as `other`'s worlds did, with nothing made again: the seams' own-root worlds a module
		/// lays out after every component settles read the records each component's settling pass made (its seams' roots)
		/// beside the module's (`DependencyTreeGenerator.SeamWorldsGraph`).
		mutating func taking(factsMadeBy other: ByRecord) {
			for (key, entry) in other.factsByRecord where factsByRecord[key] == nil {
				factsByRecord[key] = entry
			}
		}

		/// The dispatchers of the call `scope`'s record makes (`TypeFactsFillSendability.callDispatchers(of:)`), with what
		/// decides its fills' sendability of them (`TypeFactsFillSendability.recordDispatchers(of:)`), made the first time a
		/// walk reaches the record, as its facts are: one entry per call record, which the fill sendability and what a seam
		/// call's fills bind (`FillsOfCall.structBindings(receivedByFillTarget:)`) each read, where each made the
		/// dispatchers again. `frozen()` leaves them out: a lowering task's store makes those of the calls its world reaches,
		/// which the serial phase's worlds already decided. The mock worlds' top graphs, built in tasks of their own, read
		/// them frozen (`frozenWithFillSendabilityDispatchers()`).
		mutating func callDispatchers(of scope: ConstructionScope) -> CallDispatchers {
			if let dispatchers = module?.callDispatchers(of: scope) {
				return dispatchers
			}
			let key = ObjectIdentifier(scope.identity)
			if let entry = dispatchersByRecord[key] {
				return entry.dispatchers
			}
			let made = TypeFactsFillSendability.callDispatchers(of: scope)
			let dispatchers = CallDispatchers(dispatchers: made, sendabilityDispatchers: TypeFactsFillSendability.recordDispatchers(of: made))
			dispatchersByRecord[key] = (scope.identity, dispatchers)
			return dispatchers
		}

		/// Makes the dispatchers of each of `scopes`, calls that pass a fill, `width` at once, and keeps them
		/// as `callDispatchers(of:)` would the first time a walk reaches each: a module's first world otherwise made each on
		/// its walk, one after another, though each reads its call's record alone. A record whose dispatchers the store
		/// holds already is left as it is, so what a walk reads is the same either way.
		mutating func makeCallDispatchers(of scopes: [ConstructionScope], width: Int) async throws {
			let pending = scopes.filter { module?.callDispatchers(of: $0) == nil && dispatchersByRecord[ObjectIdentifier($0.identity)] == nil }
			guard pending.count > 1 else { return }
			let made = try await BoundedConcurrency.map(pending, width: width) { scope, _ in
				let dispatchers = TypeFactsFillSendability.callDispatchers(of: scope)
				return CallDispatchers(dispatchers: dispatchers, sendabilityDispatchers: TypeFactsFillSendability.recordDispatchers(of: dispatchers))
			}
			for (scope, dispatchers) in zip(pending, made) {
				dispatchersByRecord[ObjectIdentifier(scope.identity)] = (scope.identity, dispatchers)
			}
		}

		/// A call record's dispatchers (`callDispatchers(of:)`): as the tree declares them where no enclosing call declares
		/// one of their enums, and what decides its fills' sendability of each.
		struct CallDispatchers: Sendable {
			let dispatchers: [ScopeGenerator.FillDispatcher]
			let sendabilityDispatchers: [TypeFactsFillSendability.RecordDispatcher]
		}

		/// The facts this store made, and those of the store it reads, which take no more: read by tasks that run at once.
		func frozen() -> Frozen {
			var factsByRecord = module?.factsByRecord ?? [:]
			factsByRecord.merge(self.factsByRecord) { module, _ in module }
			return Frozen(factsByRecord: factsByRecord, dispatchersByRecord: [:])
		}

		/// The facts and the call dispatchers this store made, for the mock worlds' top graphs, which tasks build at once
		/// (`MockWorldsSharedGraph`), with those of the store it reads.
		func frozenWithFillSendabilityDispatchers() -> Frozen {
			var dispatchersByRecord = module?.dispatchersByRecord ?? [:]
			dispatchersByRecord.merge(self.dispatchersByRecord) { module, _ in module }
			return Frozen(factsByRecord: frozen().factsByRecord, dispatchersByRecord: dispatchersByRecord)
		}

		/// Each record's facts, frozen: every record a store reached, kept alive with its facts for as long as a holder
		/// keeps this. The mock driver's lives until its last lowering task returns.
		struct Frozen: Sendable {
			/// The facts of each record `table` was frozen with under one of `keys` that `isIncluded`, each made once and
			/// counted (`GenerationWork.Step.makingRecordFacts`): the seam driver's, made before its components fan out from
			/// the types its components reach, which every signature pass of every seam reads, making for itself only the facts
			/// of the records that pass freezes anew or that no key names.
			init(ofRecordsOf table: ScopeTable, forKeys keys: some Sequence<TypeDescription>, where isIncluded: (ScopeRecord) -> Bool) {
				var factsByRecord = [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]()
				for key in keys {
					guard let id = table.id(forKey: key) else { continue }
					let record = table[id]
					let identifier = ObjectIdentifier(record)
					guard factsByRecord[identifier] == nil, isIncluded(record) else { continue }
					factsByRecord[identifier] = (record, TypeFactsRecordFacts(of: ConstructionScope(table: table, record: record)))
				}
				GenerationWork.record(factsByRecord.count, by: .makingRecordFacts)
				self.init(factsByRecord: factsByRecord, dispatchersByRecord: [:])
			}

			fileprivate init(factsByRecord: [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)], dispatchersByRecord: [ObjectIdentifier: (record: ScopeRecord, dispatchers: CallDispatchers)]) {
				self.factsByRecord = factsByRecord
				self.dispatchersByRecord = dispatchersByRecord
			}

			/// The facts of `scope`'s record, or `nil` where no world the store built reached it.
			func facts(of scope: ConstructionScope) -> TypeFactsRecordFacts? {
				factsByRecord[ObjectIdentifier(scope.identity)]?.facts
			}

			/// The dispatchers of `scope`'s record's call, or `nil` where the store froze none of it.
			func callDispatchers(of scope: ConstructionScope) -> CallDispatchers? {
				dispatchersByRecord[ObjectIdentifier(scope.identity)]?.dispatchers
			}

			fileprivate let factsByRecord: [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]
			fileprivate let dispatchersByRecord: [ObjectIdentifier: (record: ScopeRecord, dispatchers: CallDispatchers)]
		}

		/// The tables every world this store serves numbers its labels in (`TypeFactsModuleTables`), so that their IDs mean one
		/// label in each of them.
		var tables = TypeFactsModuleTables.empty

		/// Empties the store of everything it made, as a store made anew would be, keeping the module it reads: a seam
		/// signature pass's store, emptied at each pass, whose records are the pass's own freeze.
		mutating func removeAll() {
			tables = .empty
			factsByRecord.removeAll(keepingCapacity: true)
			dispatchersByRecord.removeAll(keepingCapacity: true)
		}

		private let module: Frozen?
		private var factsByRecord = [ObjectIdentifier: (record: ScopeRecord, facts: TypeFactsRecordFacts)]()
		/// The dispatchers of each call record a walk this store served reached, each kept with its record, as the facts are.
		private var dispatchersByRecord = [ObjectIdentifier: (record: ScopeRecord, dispatchers: CallDispatchers)]()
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
	init(interner: ConstructionInterner, tables: TypeFactsModuleTables = .empty) {
		self.interner = interner
		self.tables = tables
	}

	/// The generator's IDs, which every record of the world's table holds.
	let interner: ConstructionInterner

	/// The tables, with what this world added, for the next world built: the world's IDs give no more labels after.
	mutating func returningTables() -> TypeFactsModuleTables {
		let tables = tables
		self.tables = .empty
		return tables
	}

	/// The module ID of each of `nodes`, in order (`TypeFactsModuleTables.moduleDeclarationIDs(of:)`).
	mutating func moduleDeclarationIDs(of nodes: [TypeFactsDeclaration]) -> [Int32] {
		tables.moduleDeclarationIDs(of: nodes)
	}

	/// Changes the module's rows of clean declarations' edges in the world's mode (`TypeFactsModuleEdges`), which the
	/// world reads and fills while it is built.
	mutating func changeModuleEdges<Result>(forMockGeneration: Bool, _ change: (inout TypeFactsModuleEdges) -> Result) -> Result {
		change(&tables.columns[forMockGeneration ? 1 : 0].edges)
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
	var readValues: [Read] {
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

	/// The module's row of what the subtree of the declaration of module ID `declaration` reads from above in the world's mode, as its position in
	/// `servedReadRows(forMockGeneration:)`, where an earlier world of the tables handed the module that row.
	func servedReadRow(of declaration: Int32, forMockGeneration: Bool) -> Int32? {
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
	var labelValues: [String] {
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

	/// Called with an ID found beforehand, never with a lookup in the tables as its argument: the call reads the world's IDs
	/// before its argument, and an argument that changes them then copies them, with every reference they hold to the
	/// module's tables, once per call.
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
		let id = tables.properties.existingID(ofValue: property, hashed: &valuesHashed)
		return givenByThisWorld(property: id)
	}

	/// The world's ID of `label`, when the world has given it one.
	mutating func existingID(ofLabel label: String) -> Int32? {
		let id = tables.labels.existingID(ofValue: label, hashed: &valuesHashed)
		return givenByThisWorld(id)
	}

	/// The world's ID of `property`, when the world has given it one.
	mutating func existingID(of property: PropertyID) -> Int32? {
		let id = tables.properties.existingID(ofClass: interner.classID(of: property).raw, hashed: &valuesHashed) { interner.property(property) }
		return givenByThisWorld(property: id)
	}

	/// The world's ID of `property`'s label, when the world has given it one.
	mutating func existingLabelID(of property: PropertyID) -> Int32? {
		let label = interner.labelID(of: property)
		let id = tables.labels.existingID(ofClass: interner.classID(of: label).raw, hashed: &valuesHashed) { interner.label(label) }
		return givenByThisWorld(id)
	}

	/// Each property of the tables, by ID, which holds the world's own: for the world's build alone, as `labelValues` is.
	var propertyValues: [Property] {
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
		makeRoomIfEmpty()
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
		makeRoomIfEmpty()
		let id = Int32(values.count)
		idByValue?[value] = id
		values.append(value)
		globalIDs.append(-1)
		return id
	}

	mutating func existingID(ofValue value: Value, hashed: inout Int) -> Int32? {
		if idByValue == nil {
			var idByValue = [Value: Int32](minimumCapacity: values.count + Self.firstCapacity)
			for (id, value) in values.enumerated() {
				idByValue[value] = Int32(id)
			}
			hashed += values.count
			self.idByValue = idByValue
		}
		hashed += 1
		return idByValue?[value]
	}

	/// Makes room for the first few values before the first is given: a world's own tables start empty and most hold a few
	/// values of each kind, which would otherwise grow each column several times.
	private mutating func makeRoomIfEmpty() {
		guard values.isEmpty else { return }
		values.reserveCapacity(Self.firstCapacity)
		globalIDs.reserveCapacity(Self.firstCapacity)
		idByClass.reserveCapacity(Self.firstCapacity)
	}

	private static var firstCapacity: Int {
		8
	}

	private(set) var values = [Value]()
	private(set) var globalIDs = [Int32]()
	private var idByClass = [Int32: Int32]()
	/// Built on the first lookup by value, and kept up to date after it.
	private var idByValue: [Value: Int32]?
}
