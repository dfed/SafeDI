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

/// The position of a record in one `ScopeTable`. It means nothing outside its table.
struct ScopeID: Hashable, Sendable {
	fileprivate let index: Int32

	fileprivate init(_ index: Int) {
		self.index = Int32(truncatingIfNeeded: index)
	}
}

/// What construction reads of a `Scope`, frozen once its map is complete: the scopes it builds are named by their position
/// in the table that holds it, and every value `Scope` computes on first read is computed when the record is made. Nothing
/// in it changes, so a task that builds a tree from it shares it with every other.
final class ScopeRecord: Sendable {
	/// A property the scope builds, as `Scope.PropertyToGenerate` holds it, with the scope it builds named by its position.
	enum PropertyToGenerate: Sendable {
		/// A property the scope instantiates, with its ID in the table's interner.
		case instantiated(Property, ScopeID, erasedToConcreteExistential: Bool, id: PropertyID)
		case hole(Property, erasedToConcreteExistential: Bool)
		case aliased(
			Property,
			fulfilledBy: Property,
			erasedToConcreteExistential: Bool,
			onlyIfAvailable: Bool,
			declarationReference: String,
		)

		/// See `Scope.PropertyToGenerate.property`.
		var property: Property {
			switch self {
			case let .instantiated(property, _, _, _),
			     let .hole(property, _),
			     let .aliased(property, _, _, _, _):
				property
			}
		}

		/// See `Scope.PropertyToGenerate.lazilyInstantiatedInstanceProperty`.
		var lazilyInstantiatedInstanceProperty: Property? {
			switch self {
			case let .instantiated(property, _, _, _), let .hole(property, _):
				property.asLazilyInstantiatedInstanceProperty
			case let .aliased(property, _, _, _, _):
				property.asLazilyInstantiatedInstancePropertyOfDeclaredBinding
			}
		}

		/// See `Scope.PropertyToGenerate.receivableProperties`.
		var receivableProperties: [Property] {
			if let lazilyInstantiatedInstanceProperty {
				[property, lazilyInstantiatedInstanceProperty]
			} else {
				[property]
			}
		}
	}

	/// How a call passes the builder for one place, as `Scope.HoleArgument` holds it, with the scope of a fill named by its
	/// position and the IDs its tree is built with.
	enum HoleArgument: Sendable {
		case fill(SeamSignature.Hole, ScopeID, FillContext)
		case passUp(SeamSignature.Hole)
	}

	/// What a fill's tree is built with, interned when the call's record is made: the ID of the hole's property, which the
	/// fill builds.
	struct FillContext: Sendable {
		let propertyID: PropertyID
	}

	/// The ID of `instantiable`'s concrete type in the table's interner.
	let concreteTypeID: TypeID

	/// See `Scope.instantiable`.
	let instantiable: Instantiable
	/// See `Scope.builtInlineSeamComment`.
	let builtInlineSeamComment: String?
	/// See `Scope.isUnavailableDependency`.
	let isUnavailableDependency: Bool
	/// See `Scope.seamCall`.
	let seamCall: SeamCall?
	/// See `Scope.publicMockCall`.
	let publicMockCall: PublicMockCall?
	/// See `Scope.propertiesToGenerate`.
	let propertiesToGenerate: [PropertyToGenerate]
	/// The ID of each property's instantiated type (`TypeDescription.asInstantiatedType`), by its position in
	/// `propertiesToGenerate`. Interned once, when the record is made, so that a world reads the type an alias or a hole
	/// builds by its ID and hashes no value for it.
	let instantiatedTypeIDs: [TypeID]
	/// The aliases of `propertiesToGenerate` that receive a label under that same label (`fulfilledByDependencyNamed:` its
	/// own label), which declare nothing new. Found once, when the record is made, for every world that reads the record.
	let receivesOfOwnLabel: Set<Property>
	/// See `Scope.holeArguments`.
	let holeArguments: [HoleArgument]
	/// The labels a fill of each place the call fills reads of the caller's scope on some route of an inner seam's enum
	/// (`InnerScopeReaders.labelsSomeInnerRouteLacks(of:)`), by the place's site; a place of none is absent. Found once,
	/// when the record of a call that passes a fill is made, for the facts, the tree and the records that each read them.
	let labelsSomeInnerRouteLacksBySite: [SeamSignature.Hole.Site: Set<String>]
	/// What the one fill of each case nested by type that the call fills binds, by the case's key
	/// (`ScopeGenerator.fillCaseKey(of:)`, `CalledBuilders.caseFields(of:labelsSomeInnerRouteLacksBySite:)`).
	/// Found once, when the record of a call that passes a fill is made: the facts' fill rows, the tree's fills and the records' fills each read it, and
	/// reading it over every route to a case costs a walk of the called seam's place graph.
	let caseFieldsByCaseKey: [String: ScopeGenerator.CaseFields]
	/// For a call of another module's public mock, what each of its fills binds from its site's scope struct
	/// (`ScopeGenerator.structBindings(ofFillOf:passedByPublicMockCall:labelsSomeInnerRouteLacks:)`), in the order of the
	/// call's fill arguments, which is the order of its fill edges, and empty for any other scope. A public mock's caller
	/// hands its fills no memo and reads no case's caller reads, so what a fill binds reads the call's record alone: made
	/// once, when the record is made, by the generator's ID of each property, so that every world that reaches the call
	/// looks each up by its class (`TypeFactsWorldIDs.existingID(of:)`), where each world hashed every property again.
	let publicMockCallFillStructBindingIDs: [FillStructBindingIDs]
	/// See `Scope.fillReceivedProperties`.
	let fillReceivedProperties: [SeamSignature.Hole.Site: Set<Property>]
	/// See `Scope.fillLabelsReadOnlyIfAvailable`.
	let fillLabelsReadOnlyIfAvailable: [SeamSignature.Hole.Site: Set<String>]
	/// See `Scope.propertiesToDeclare`.
	let propertiesToDeclare: Set<Property>
	/// See `Scope.instantiatedDependenciesNotGenerated`.
	let instantiatedDependenciesNotGenerated: [Dependency]
	/// See `Scope.forwardedLazilyInstantiatedInstanceProperties`.
	let forwardedLazilyInstantiatedInstanceProperties: [Property]
	/// See `Scope.declaredLabels`.
	let declaredLabels: Set<String>
	/// See `Scope.sortedDeclaredPropertyForms`.
	let sortedDeclaredPropertyForms: [(property: Property, forms: Set<Property>)]
	/// See `Scope.declaredLazilyInstantiatedInstanceProperties`.
	let declaredLazilyInstantiatedInstanceProperties: Set<Property>
	/// Whether the scope calls another tree: a seam's call, a public mock's call, or a hole argument. Folded over a mock
	/// root's records, it is `MockRootTreeChecks.holdsCall`, read without a walk of the root's scopes.
	let holdsCall: Bool
	/// Whether the scope's type has a dependency, or the scope a child, of a `Sendable` wrapper type. Folded over a mock
	/// root's records, it is the walk's `holdsSendableWrapper` in `MockRootTreeChecks`.
	let holdsSendableWrapper: Bool
	/// See `Scope.createdBindings`.
	private let createdBindings: [Property: Property]

	/// What one fill of a call of another module's public mock binds (`ScopeGenerator.FillStructBindings`), each property
	/// by the generator's ID, in property order.
	struct FillStructBindingIDs: Sendable {
		/// See `ScopeGenerator.FillStructBindings.bound`.
		let bound: [PropertyID]
		/// See `ScopeGenerator.FillStructBindings.hiddenFromCaller`.
		let hiddenFromCaller: [PropertyID]
	}

	/// Whether the scope calls a seam tier that omits a parameter, or one no tier takes.
	var callsSeamTierOmittingParameter: Bool {
		seamCall.map { !($0.omittedParameters.isEmpty && $0.noTierParameters.isEmpty) } ?? false
	}

	/// See `Scope.calledBuilders`.
	var calledBuilders: CalledBuilders? {
		seamCall?.calledBuilders ?? publicMockCall?.calledBuilders
	}

	/// The property this scope's type creates – instantiates, is forwarded, or declares by an alias – that a dependency
	/// of the type reads for `property`, which it receives only if available: the first form of `property` (see
	/// `Property.formsReadByOnlyIfAvailableReceive`) that a created property provides (see
	/// `CycleParameter.forms(providedBy:)`). `nil` when the type creates none, and the dependency reads the nearest
	/// declaration above the scope.
	func createdBinding(of property: Property) -> Property? {
		for form in property.formsReadByOnlyIfAvailableReceive {
			if let binding = createdBindings[form] {
				return binding
			}
		}
		return nil
	}

	/// The aliases among `propertiesToGenerate` that receive a label under that same label.
	private static func receivesOfOwnLabel(among propertiesToGenerate: [PropertyToGenerate]) -> Set<Property> {
		GenerationWork.record(propertiesToGenerate.count + 1, by: .findingReceivesOfOwnLabel)
		var receivesOfOwnLabel = Set<Property>()
		for case let .aliased(property, fulfillingProperty, _, _, _) in propertiesToGenerate where fulfillingProperty.label == property.label {
			receivesOfOwnLabel.insert(property)
		}
		return receivesOfOwnLabel
	}

	/// The record of a mock root made from its promotion plan, as `init(freezing:concreteTypeID:propertiesToGenerate:instantiatedTypeIDs:holeArguments:)`
	/// makes it from the mock root's `Scope`: a mock root calls no other tree and is built, so
	/// every field a call or a production tree sets is empty, and every field `Scope` computes on first read is computed
	/// here from `instantiable` and `propertiesToGenerate`, as `Scope` computes it.
	fileprivate init(mockRootOf instantiable: Instantiable, concreteTypeID: TypeID, propertiesToGenerate: [PropertyToGenerate], instantiatedTypeIDs: [TypeID]) {
		self.instantiable = instantiable
		self.concreteTypeID = concreteTypeID
		builtInlineSeamComment = nil
		isUnavailableDependency = false
		seamCall = nil
		publicMockCall = nil
		self.propertiesToGenerate = propertiesToGenerate
		self.instantiatedTypeIDs = instantiatedTypeIDs
		receivesOfOwnLabel = Self.receivesOfOwnLabel(among: propertiesToGenerate)
		holeArguments = []
		labelsSomeInnerRouteLacksBySite = [:]
		caseFieldsByCaseKey = [:]
		publicMockCallFillStructBindingIDs = []
		fillReceivedProperties = [:]
		fillLabelsReadOnlyIfAvailable = [:]
		var generatedProperties = Set<Property>()
		for propertyToGenerate in propertiesToGenerate {
			generatedProperties.insert(propertyToGenerate.property)
			if let instanceProperty = propertyToGenerate.lazilyInstantiatedInstanceProperty {
				generatedProperties.insert(instanceProperty)
			}
		}
		let instantiatedDependenciesNotGenerated = instantiable.dependencies.filter { dependency in
			switch dependency.source {
			case .instantiated:
				!generatedProperties.contains(dependency.property)
			case .received, .aliased, .forwarded:
				false
			}
		}
		self.instantiatedDependenciesNotGenerated = instantiatedDependenciesNotGenerated
		propertiesToDeclare = Set(
			propertiesToGenerate.flatMap(\.receivableProperties)
				+ instantiatedDependenciesNotGenerated.flatMap(\.receivableProperties),
		)
		let forwardedDependencies = instantiable.dependencies.filter { $0.source == .forwarded }
		let forwardedLazilyInstantiatedInstanceProperties = forwardedDependencies.compactMap(\.lazilyInstantiatedInstanceProperty)
		self.forwardedLazilyInstantiatedInstanceProperties = forwardedLazilyInstantiatedInstanceProperties
		let declaredProperties = propertiesToGenerate.map(\.property)
			+ instantiatedDependenciesNotGenerated.map(\.property)
			+ forwardedDependencies.map(\.property)
		declaredLabels = Set(declaredProperties.map(\.label))
		sortedDeclaredPropertyForms = declaredProperties
			.sorted()
			.map { (property: $0, forms: CycleParameter.forms(providedBy: $0)) }
		let declaredPropertySet = Set(declaredProperties)
		declaredLazilyInstantiatedInstanceProperties = Set(
			(
				propertiesToGenerate.compactMap(\.lazilyInstantiatedInstanceProperty)
					+ instantiatedDependenciesNotGenerated.compactMap(\.lazilyInstantiatedInstanceProperty)
					+ forwardedLazilyInstantiatedInstanceProperties,
			).filter { !declaredPropertySet.contains($0) },
		)
		var createdBindings = [Property: Property]()
		for dependency in instantiable.dependencies where !dependency.source.isReceived {
			for form in CycleParameter.forms(providedBy: dependency.property) where createdBindings[form] == nil {
				createdBindings[form] = dependency.property
			}
		}
		self.createdBindings = createdBindings
		holdsCall = false
		holdsSendableWrapper = instantiable.dependencies.contains(where: \.property.propertyType.isSendable)
			|| propertiesToGenerate.contains(where: \.property.propertyType.isSendable)
	}

	fileprivate init(freezing scope: Scope, concreteTypeID: TypeID, propertiesToGenerate: [PropertyToGenerate], instantiatedTypeIDs: [TypeID], holeArguments: [HoleArgument], interning intern: (Property) -> PropertyID) {
		instantiable = scope.instantiable
		self.concreteTypeID = concreteTypeID
		builtInlineSeamComment = scope.builtInlineSeamComment
		isUnavailableDependency = scope.isUnavailableDependency
		seamCall = scope.seamCall
		publicMockCall = scope.publicMockCall
		self.propertiesToGenerate = propertiesToGenerate
		self.instantiatedTypeIDs = instantiatedTypeIDs
		receivesOfOwnLabel = Self.receivesOfOwnLabel(among: propertiesToGenerate)
		self.holeArguments = holeArguments
		// Only a call that passes a fill reads either column, so only its record finds them: every other record makes neither
		// the inner seams' readers nor the called seam's place query.
		var filledPlaces = [SeamSignature.Hole]()
		for case let .fill(hole, _, _) in holeArguments {
			filledPlaces.append(hole)
		}
		let calledBuilders = filledPlaces.isEmpty ? nil : scope.calledBuilders
		var labelsSomeInnerRouteLacksBySite = [SeamSignature.Hole.Site: Set<String>]()
		var placesByCaseKey = [String: [SeamSignature.Hole]]()
		let innerScopeReaders = calledBuilders.map { InnerScopeReaders(enumsByKey: $0.enumsByKey) }
		for hole in filledPlaces {
			if let labels = innerScopeReaders?.labelsSomeInnerRouteLacks(of: hole), !labels.isEmpty {
				labelsSomeInnerRouteLacksBySite[hole.site] = labels
			}
			if hole.enumPlace != nil {
				placesByCaseKey[ScopeGenerator.fillCaseKey(of: hole), default: []].append(hole)
			}
		}
		self.labelsSomeInnerRouteLacksBySite = labelsSomeInnerRouteLacksBySite
		caseFieldsByCaseKey = placesByCaseKey.mapValues { places in
			CalledBuilders.caseFields(of: places, labelsSomeInnerRouteLacksBySite: labelsSomeInnerRouteLacksBySite)
		}
		var publicMockCallFillStructBindingIDs = [FillStructBindingIDs]()
		if scope.publicMockCall != nil {
			for hole in filledPlaces {
				let bindings = ScopeGenerator.structBindings(ofFillOf: hole, passedByPublicMockCall: true, labelsSomeInnerRouteLacks: labelsSomeInnerRouteLacksBySite[hole.site, default: []])
				// Sorted, so that a property the generator's space did not hold takes the same ID on every run.
				publicMockCallFillStructBindingIDs.append(FillStructBindingIDs(
					bound: bindings.bound.sorted().map(intern),
					hiddenFromCaller: bindings.hiddenFromCaller.sorted().map(intern),
				))
			}
		}
		self.publicMockCallFillStructBindingIDs = publicMockCallFillStructBindingIDs
		fillReceivedProperties = scope.fillReceivedProperties
		fillLabelsReadOnlyIfAvailable = scope.fillLabelsReadOnlyIfAvailable
		propertiesToDeclare = scope.propertiesToDeclare
		instantiatedDependenciesNotGenerated = scope.instantiatedDependenciesNotGenerated
		forwardedLazilyInstantiatedInstanceProperties = scope.forwardedLazilyInstantiatedInstanceProperties
		declaredLabels = scope.declaredLabels
		sortedDeclaredPropertyForms = scope.sortedDeclaredPropertyForms
		declaredLazilyInstantiatedInstanceProperties = scope.declaredLazilyInstantiatedInstanceProperties
		createdBindings = scope.createdBindings
		holdsCall = scope.seamCall != nil || scope.publicMockCall != nil || !scope.holeArguments.isEmpty
		holdsSendableWrapper = scope.instantiable.dependencies.contains(where: \.property.propertyType.isSendable)
			|| scope.propertiesToGenerate.contains(where: \.property.propertyType.isSendable)
	}
}

/// One scope map, frozen: a record per scope, found by its `ScopeID`, and the map's keys. Built once, serially, from a
/// complete map (`FrozenScopeMap`), and read by every tree built from that map.
///
/// Every `ConstructionScope` holds its table, and the scopes are copied into every node a tree or a shared graph keeps, so
/// the table is one reference to an immutable box of what it holds (`Box`): a copy retains the box alone, where a table
/// that held its interner's chunked tables and its records by value retained and released each of them. A table is never
/// changed in place: `FrozenScopeMap` makes a new box from the old one's contents (`changing(_:)`) each time it freezes
/// more of a map, so a box is shared only once made, and value semantics hold with no uniqueness check. A box holds its
/// contents as long as some table refers to it: the tables of a map and its roots' tables, for as long as a tree, a
/// construction memo or the mock worlds' graph keeps a scope of them; a box a freeze replaced is freed with its last table.
struct ScopeTable: Sendable {
	fileprivate init(interner: ConstructionInterner) {
		box = Box(Contents(interner: interner))
	}

	private init(_ contents: Contents) {
		box = Box(contents)
	}

	/// What a table holds, by value, inside its box.
	fileprivate struct Contents: Sendable {
		/// The IDs the records hold, and what each projects: the snapshot published once the table was made, which holds every
		/// ID its records hold.
		var interner: ConstructionInterner
		/// See `ScopeTable.storage`.
		var storage = Storage(records: [], idByKey: [:])
		/// See `ScopeTable.overlaidRecords`.
		var overlaidRecords = [Int: ScopeRecord]()
		/// See `ScopeTable.count`.
		var count = 0
		/// See `ScopeTable.reachableKeys`.
		var reachableKeys: Set<TypeDescription>?
	}

	/// The contents of one table, never changed once made.
	private final class Box: Sendable {
		init(_ contents: Contents) {
			self.contents = contents
		}

		let contents: Contents
	}

	private let box: Box

	/// This table with `change` made to a copy of its contents, in a box of its own.
	fileprivate func changing(_ change: (inout Contents) -> Void) -> ScopeTable {
		var contents = box.contents
		change(&contents)
		return ScopeTable(contents)
	}

	/// The IDs the records hold, and what each projects: the snapshot published once the table was made, which holds every
	/// ID its records hold.
	var interner: ConstructionInterner {
		box.contents.interner
	}

	/// The record at `id`, which this table gave.
	subscript(id: ScopeID) -> ScopeRecord {
		let index = Int(id.index)
		if !overlaidRecords.isEmpty, let record = overlaidRecords[index] {
			return record
		} else {
			return storage.records[index]
		}
	}

	/// The scopes of the calls that pass a fill among the records `root` builds, its fills' included, each once, in the
	/// order a walk down from `root` first meets them: the records whose dispatchers the walk of `root`'s world makes as it
	/// reaches each (`TypeFactsRecordFacts.ByRecord.callDispatchers(of:)`), which `seamWorldRootLayout` makes at once
	/// before that walk (`TypeFactsRecordFacts.ByRecord.makeCallDispatchers(of:width:)`).
	func scopesOfCallsPassingFills(reachedFrom root: ScopeRecord) -> [ConstructionScope] {
		var scopes = [ConstructionScope]()
		var visited = Set<ObjectIdentifier>()
		var pending = [root]
		while let record = pending.popLast() {
			guard visited.insert(ObjectIdentifier(record)).inserted else { continue }
			var passesFill = false
			for case let .fill(_, id, _) in record.holeArguments.reversed() {
				passesFill = true
				pending.append(self[id])
			}
			if passesFill, record.calledBuilders != nil {
				scopes.append(ConstructionScope(table: self, record: record))
			}
			for case let .instantiated(_, id, _, _) in record.propertiesToGenerate.reversed() {
				pending.append(self[id])
			}
		}
		return scopes
	}

	/// How many records the table holds: `storage`'s, then those `overlaidRecords` holds after them.
	fileprivate var count: Int {
		box.contents.count
	}

	/// The position of the scope the map held under `key`, or `nil` when it held none: for a signature pass's table, when
	/// the pass's map holds no `key`, whatever the base holds.
	func id(forKey key: TypeDescription) -> ScopeID? {
		if let reachableKeys, !reachableKeys.contains(key) {
			nil
		} else {
			storage.idByKey[key]
		}
	}

	/// The records of the map a table was frozen from, and that map's keys, each with the position of its scope: shared,
	/// never copied, by every table made from it (a signature pass's, a root's), each of which holds only what it adds.
	fileprivate final class Storage: Sendable {
		init(records: [ScopeRecord], idByKey: [TypeDescription: ScopeID], moduleDeclarations: FrozenModuleDeclarations = FrozenModuleDeclarations(), cycleDeclarations: FrozenCycleDeclarations = FrozenCycleDeclarations()) {
			self.records = records
			self.idByKey = idByKey
			self.moduleDeclarations = moduleDeclarations
			self.cycleDeclarations = cycleDeclarations
			holdsSeamCallOmittingParameter = records.contains(where: \.callsSeamTierOmittingParameter)
		}

		/// The records, in `ScopeID` order.
		let records: [ScopeRecord]
		/// For lookup only: never iterated, but by the tests' projection.
		let idByKey: [TypeDescription: ScopeID]
		/// The module declaration IDs of what `records` declare, given at the freeze.
		let moduleDeclarations: FrozenModuleDeclarations
		/// What the members of each cycle of `records` are declared as, found at the freeze.
		let cycleDeclarations: FrozenCycleDeclarations
		/// Whether one of `records` calls a seam tier that omits a parameter, or one no tier takes: found once per freeze of
		/// a map, in one pass over its records.
		let holdsSeamCallOmittingParameter: Bool
	}

	fileprivate var storage: Storage {
		box.contents.storage
	}

	/// The module declaration IDs the records of the map this table was frozen from declare, given at that map's freeze:
	/// shared, as `storage` is, by every table made from it.
	var moduleDeclarations: FrozenModuleDeclarations {
		storage.moduleDeclarations
	}

	/// What the members of each cycle of the map this table was frozen from are declared as, found at that map's freeze:
	/// shared, as `storage` is, by every table made from it.
	var cycleDeclarations: FrozenCycleDeclarations {
		storage.cycleDeclarations
	}

	/// Whether a record of this table calls a seam tier that omits a parameter, or one no tier takes: the only table whose
	/// roots' worlds `DependencyTreeGenerator.validateNoSeamTierOmitsProvidedValue(inTreesRootedAt:)` builds to judge them.
	/// The map's records are scanned once, at its freeze; a table made from it scans only the records it adds or puts in
	/// place of the map's, and counts a map's record it puts another in place of, which can only build a world that finds
	/// nothing.
	var holdsSeamCallOmittingParameter: Bool {
		storage.holdsSeamCallOmittingParameter || overlaidRecords.values.contains(where: \.callsSeamTierOmittingParameter)
	}

	/// The position of the record at `id` among the records of the map this table was frozen from, or -1 for a record that
	/// is not one of them: one a signature pass puts in place of the base's, or one given a position after them.
	func baseRecordIndex(of id: ScopeID) -> Int32 {
		let index = Int(id.index)
		guard index < storage.records.count, overlaidRecords.isEmpty || overlaidRecords[index] == nil else { return -1 }
		return id.index
	}

	/// The records a table holds beyond `storage`, by position: those a signature pass puts in place of the base's
	/// (`FrozenScopeMap.overlaying`), and those of the scopes given positions after `storage`'s, which a freeze makes here
	/// first (`FrozenScopeMap.freezePendingScopes`) and a map's freeze then moves into `storage`.
	fileprivate var overlaidRecords: [Int: ScopeRecord] {
		box.contents.overlaidRecords
	}

	/// For a signature pass's table, the keys the pass's map holds, which its reachable types fulfill
	/// (`FrozenScopeMap.overlaying`): a key outside them names no record. `nil` for a table frozen from a map, whose keys are its own.
	fileprivate var reachableKeys: Set<TypeDescription>? {
		box.contents.reachableKeys
	}
}

/// A complete scope map frozen into a `ScopeTable`, with what names each of its scopes there: used where the map lives, to
/// freeze a root's scope, which is in no map, against the table.
///
/// The order of the records decides nothing a tree built from them holds, but it is fixed all the same, so that a table is
/// the same however the map's entries arrive:
/// 1. every scope a key of the map reaches, ordered by its concrete type, then by the first of the keys that reach it – one key
///    reaches one scope, so two scopes never share it, and the order is total (`precedesInScopeOrder`);
/// 2. then every scope a record refers to that no key reaches, in the order the records, taken in `ScopeID` order, first refer
///    to it: in `propertiesToGenerate`'s order, then in `holeArguments`'. Every map today builds its scopes' children from its
///    own entries, so this adds none; the rule makes the order total either way.
struct FrozenScopeMap {
	/// Freezes the map whose entries are `entries`, in whatever order they arrive.
	/// - Parameters:
	///   - internerSpace: The generator's ID space, in which the records' values are interned.
	///   - findingCycleDeclarations: Whether a production root is laid out from the table, whose cycles read what their
	///     members are declared as (`FrozenCycleDeclarations`); a mock root's never ask.
	init(freezing entries: some Sequence<(key: TypeDescription, scope: Scope)>, interningIn internerSpace: ConstructionInternerSpace, findingCycleDeclarations: Bool = true) {
		self.internerSpace = internerSpace
		table = ScopeTable(interner: internerSpace.snapshot())
		var entries = Array(entries)
		if let entryOrder = ScopeTableObservation.entryOrder {
			entries = entryOrder(entries.count).map { entries[$0] }
		}
		var firstKeyByScope = [ObjectIdentifier: (key: TypeDescription, scope: Scope)]()
		for entry in entries {
			let identifier = ObjectIdentifier(entry.scope)
			if let firstKey = firstKeyByScope[identifier]?.key, !TypeDescription.precedesInScopeOrder(entry.key, firstKey) {
				continue
			}
			firstKeyByScope[identifier] = entry
		}
		// The sort compares positions over keys made once, never the entries themselves, which are costly to copy: each scope's
		// concrete type is spelled once, two concrete types are compared for equality as the numbers of their groups, and a
		// key is spelled only for a scope that shares its concrete type with another, the only ones whose keys are compared.
		let firstEntries = Array(firstKeyByScope.values)
		var groupByConcreteType = [TypeDescription: Int]()
		var scopeCountByGroup = [Int]()
		var groups = [Int]()
		var concreteTypeOrders = [TypeDescription.ScopeOrderKey]()
		groups.reserveCapacity(firstEntries.count)
		concreteTypeOrders.reserveCapacity(firstEntries.count)
		for entry in firstEntries {
			let concreteType = entry.scope.instantiable.concreteInstantiable
			if let group = groupByConcreteType[concreteType] {
				groups.append(group)
				scopeCountByGroup[group] += 1
			} else {
				groupByConcreteType[concreteType] = scopeCountByGroup.count
				groups.append(scopeCountByGroup.count)
				scopeCountByGroup.append(1)
			}
			concreteTypeOrders.append(TypeDescription.ScopeOrderKey(concreteType))
		}
		// A scope alone in its group has no key to compare, so its place holds its concrete type's spelling, never read.
		let keyOrders = firstEntries.indices.map { index in
			scopeCountByGroup[groups[index]] > 1 ? TypeDescription.ScopeOrderKey(firstEntries[index].key) : concreteTypeOrders[index]
		}
		let sortedIndices = firstEntries.indices.sorted { lhs, rhs in
			if groups[lhs] == groups[rhs] {
				keyOrders[lhs].precedes(keyOrders[rhs])
			} else {
				concreteTypeOrders[lhs].precedes(concreteTypeOrders[rhs])
			}
		}
		for index in sortedIndices {
			_ = id(of: firstEntries[index].scope)
		}
		var idByKey = [TypeDescription: ScopeID]()
		for (key, scope) in entries {
			idByKey[key] = id(of: scope)
		}
		freezePendingScopes()
		// Every table made from this one shares what it holds now.
		let interner = internerSpace.snapshot()
		let records = (0..<table.count).compactMap { table.overlaidRecords[$0] }
		let moduleDeclarations = FrozenModuleDeclarations(numbering: records, interningIn: internerSpace)
		let cycleDeclarations = findingCycleDeclarations ? FrozenCycleDeclarations(of: records) : FrozenCycleDeclarations()
		table = table.changing { contents in
			contents.storage = ScopeTable.Storage(records: records, idByKey: idByKey, moduleDeclarations: moduleDeclarations, cycleDeclarations: cycleDeclarations)
			contents.overlaidRecords = [:]
			contents.interner = interner
		}
		scopeStorage = ScopeStorage(scopes: addedScopes, idByScope: addedIDByScope)
		baseScopeCount = addedScopes.count
		addedScopes = []
		addedIDByScope = [:]
		if let observer = ScopeTableObservation.observer {
			observer(table.projection)
		}
	}

	/// What a task of a parallel signature computation makes this map again from, in an ID space of its own: the table,
	/// and a copy of the space's IDs as they are now. The map's own scopes are not carried: a signature pass's map builds
	/// scopes of its own, which name the base's positions by key (`overlaying`), never by identity.
	struct Base: Sendable {
		fileprivate let table: ScopeTable
		fileprivate let scopeCount: Int
		fileprivate let builder: ConstructionInterner.Builder
	}

	/// This map as a `Base`.
	var base: Base {
		Base(table: table, scopeCount: baseScopeCount, builder: internerSpace.copyOfBuilder())
	}

	/// The map `base` was taken of, in an ID space of its own whose IDs start as the base's did.
	init(base: Base) {
		internerSpace = ConstructionInternerSpace(copying: base.builder)
		table = base.table
		baseScopeCount = base.scopeCount
	}

	/// The ID space this map interns in.
	var space: ConstructionInternerSpace {
		internerSpace
	}

	/// The frozen table.
	private(set) var table: ScopeTable
	/// The generator's ID space, in which every freeze of this map and of the tables made from it interns its records' values.
	private let internerSpace: ConstructionInternerSpace

	/// The table of one signature pass, from this base, frozen once from a seam world in which every seam of the declaration
	/// map is built and not called: each record of a type that is no seam depends on the declarations alone, so it is the
	/// base's; the record of each seam call the pass's seams reach from `rootScopes` is the pass's own, made from
	/// `passScopeMap`'s scope that calls it, its fills found by `fulfillingKey`, then looked up among the pass map's keys
	/// alone (`ScopeTable.reachableKeys`), since a place whose fulfilling type the pass does not reach is passed up. A key
	/// the pass map lacks names no record. Construction reaches a record only through the identifiers of the records above
	/// it, from a seam's root down its instantiated children and the fills of its calls (`scopesReached(from:…)`), so a
	/// call the pass's seams do not reach keeps the base's record, which nothing of the pass reads: the pass map of a seam
	/// that calls a chain of seams holds the call of every seam down the chain, and recording each again made a chain's
	/// passes grow with the cube of its length.
	/// The overlay oracle checks, over the seam corpus, that each reached key's record equals the record frozen from the
	/// pass's map.
	func overlaying(
		passScopeMap: [TypeDescription: Scope],
		rootScopes: [Scope],
		fulfillingKey: (SeamSignature.Hole) -> TypeDescription?,
	) -> FrozenScopeMap {
		var frozenScopeMap = self
		let reachableKeys = Set(passScopeMap.keys)
		frozenScopeMap.table = table.changing { $0.reachableKeys = reachableKeys }
		var passEntries = Array(passScopeMap)
		if let entryOrder = ScopeTableObservation.entryOrder {
			passEntries = entryOrder(passEntries.count).map { passEntries[$0] }
		}
		// A scope the pass's map holds under several keys names the base's position of the first of them in
		// `precedesInScopeOrder`, as a freeze orders a scope by its first key, so no order the entries arrive in decides it.
		var firstKeyByScope = [ObjectIdentifier: TypeDescription]()
		for (key, scope) in passEntries {
			guard let id = table.storage.idByKey[key] else { continue }
			let identifier = ObjectIdentifier(scope)
			if let firstKey = firstKeyByScope[identifier], !TypeDescription.precedesInScopeOrder(key, firstKey) {
				continue
			}
			firstKeyByScope[identifier] = key
			frozenScopeMap.addedIDByScope[identifier] = id
		}
		var callScopeByID = [ScopeID: Scope]()
		for scope in Self.scopesReached(from: rootScopes, passScopeMap: passScopeMap, fulfillingKey: fulfillingKey) where scope.seamCall != nil {
			if let id = frozenScopeMap.addedIDByScope[ObjectIdentifier(scope)] {
				callScopeByID[id] = scope
			}
		}
		// The pass's scopes are held for as long as their identifiers name positions.
		frozenScopeMap.overlaidScopes = Array(passScopeMap.values)
		// Looking a key up reads neither the records overlaid nor the scopes given positions here, so the pass's records are
		// put in the table together, after the last is made.
		var passRecords = [Int: ScopeRecord]()
		for (id, scope) in callScopeByID.sorted(by: { $0.key.index < $1.key.index }) {
			let holeArguments = (scope.seamCall?.holes ?? []).map { hole -> ScopeRecord.HoleArgument in
				if let key = fulfillingKey(hole), let fillID = frozenScopeMap.table.id(forKey: key) {
					.fill(hole, fillID, frozenScopeMap.fillContext(of: hole))
				} else {
					.passUp(hole)
				}
			}
			passRecords[Int(id.index)] = frozenScopeMap.recordCountingMisses(freezing: scope, holeArguments: holeArguments)
		}
		frozenScopeMap.table = frozenScopeMap.table.changing { contents in
			contents.overlaidRecords.merge(passRecords) { _, passRecord in passRecord }
		}
		if let overlaidCallRecords = ScopeTableObservation.overlaidCallRecords {
			overlaidCallRecords(callScopeByID.values.map(\.instantiable.concreteInstantiable.asSource).sorted())
		}
		frozenScopeMap.freezePendingScopes()
		frozenScopeMap.publishInterner()
		if let observer = ScopeTableObservation.observer {
			observer(frozenScopeMap.table.projection)
		}
		return frozenScopeMap
	}

	/// Every scope construction can reach from `rootScopes` in a pass: each instantiated child, and, from a seam call, the
	/// pass map's scope of each place's fulfilling type, which the call's record names as a fill. Walked with an explicit
	/// stack, since a tree can be as deep as the module has types; each scope once.
	static func scopesReached(
		from rootScopes: [Scope],
		passScopeMap: [TypeDescription: Scope],
		fulfillingKey: (SeamSignature.Hole) -> TypeDescription?,
	) -> [Scope] {
		var reached = [Scope]()
		var visited = Set<ObjectIdentifier>()
		var stack = rootScopes
		while let scope = stack.popLast() {
			guard visited.insert(ObjectIdentifier(scope)).inserted else { continue }
			reached.append(scope)
			for propertyToGenerate in scope.propertiesToGenerate {
				switch propertyToGenerate {
				case let .instantiated(_, childScope, _):
					stack.append(childScope)
				case .hole, .aliased:
					break
				}
			}
			for hole in scope.seamCall?.holes ?? [] {
				if let key = fulfillingKey(hole), let fillScope = passScopeMap[key] {
					stack.append(fillScope)
				}
			}
		}
		return reached
	}

	/// The record of each of `scopes`, a signature pass's seam roots, which are in no map, frozen together against the table
	/// once for the pass, in the order given, and the table their children are found in: this one, with a record appended for
	/// each root and each scope a root refers to that the map did not hold. What the roots' records respell is interned with
	/// them, as `freezing(rootScope:)` interns a root's.
	func freezing(seamRoots scopes: [Scope]) -> (table: ScopeTable, records: [ScopeRecord]) {
		var frozenScopeMap = self
		let ids = scopes.map { frozenScopeMap.id(of: $0) }
		internerSpace.interning(countingMissesIn: .internedAtFreeze) { frozenScopeMap.freezePendingScopes() }
		frozenScopeMap.publishInterner()
		return (frozenScopeMap.table, ids.map { frozenScopeMap.table[$0] })
	}

	/// The record of `scope` – a mock root's or a seam's root, which is in no map, or a root the map holds – frozen against
	/// the table, and the table its children are found in: this one, with a record appended for each scope it refers to
	/// that the map did not hold.
	func freezing(rootScope scope: Scope) -> (table: ScopeTable, record: ScopeRecord) {
		var frozenScopeMap = self
		// What a root's promotion respells is interned with its record, before any tree is built from the table.
		let record = internerSpace.interning(countingMissesIn: .internedAtFreeze) { frozenScopeMap.record(freezing: scope) }
		frozenScopeMap.freezePendingScopes()
		frozenScopeMap.publishInterner()
		return (frozenScopeMap.table, record)
	}

	/// The record of the mock root of `instantiable`, made of its own record's properties followed by `promoted`, each
	/// built from a record this map holds, and the table its children are found in: this map's, which holds every record
	/// the root refers to, so none is appended. What the root's promotion respells is interned with its record, as
	/// `freezing(rootScope:)` interns it.
	func freezing(mockRootOf instantiable: Instantiable, ownRecord: ScopeRecord, ownChildProperties: [Property], promoted: [(property: Property, id: ScopeID, erasedToConcreteExistential: Bool)]) -> (table: ScopeTable, record: ScopeRecord) {
		var frozenScopeMap = self
		let record = internerSpace.interning(countingMissesIn: .internedAtFreeze) {
			// The mocked type's own children, each as the mock root builds it: an own `x: X` its tree receives as a
			// `LazilyInstantiated` is built as that wrapper (`MockRootPromotionPlan.ownChildProperties`).
			var propertiesToGenerate = [ScopeRecord.PropertyToGenerate]()
			// Each child's instantiated type, interned as `record(freezing:holeArguments:)` interns it.
			var instantiatedTypeIDs = [TypeID]()
			for (index, (propertyToGenerate, builtProperty)) in zip(ownRecord.propertiesToGenerate, ownChildProperties).enumerated() {
				switch propertyToGenerate {
				case let .instantiated(_, id, erasedToConcreteExistential, _):
					propertiesToGenerate.append(.instantiated(builtProperty, id, erasedToConcreteExistential: erasedToConcreteExistential, id: internerSpace.intern(builtProperty)))
					instantiatedTypeIDs.append(internerSpace.intern(builtProperty.typeDescription.asInstantiatedType))
				case .hole, .aliased:
					propertiesToGenerate.append(propertyToGenerate)
					instantiatedTypeIDs.append(ownRecord.instantiatedTypeIDs[index])
				}
			}
			for (property, id, erasedToConcreteExistential) in promoted {
				propertiesToGenerate.append(.instantiated(property, id, erasedToConcreteExistential: erasedToConcreteExistential, id: internerSpace.intern(property)))
				instantiatedTypeIDs.append(internerSpace.intern(property.typeDescription.asInstantiatedType))
			}
			return ScopeRecord(mockRootOf: instantiable, concreteTypeID: internerSpace.intern(instantiable.concreteInstantiable), propertiesToGenerate: propertiesToGenerate, instantiatedTypeIDs: instantiatedTypeIDs)
		}
		frozenScopeMap.publishInterner()
		return (frozenScopeMap.table, record)
	}

	/// The scopes of the map this one was frozen from, in `ScopeID` order, with the position of each: shared, as
	/// `ScopeTable.Storage` is. Holding them keeps each identifier naming its own scope.
	private final class ScopeStorage {
		init(scopes: [Scope], idByScope: [ObjectIdentifier: ScopeID]) {
			self.scopes = scopes
			self.idByScope = idByScope
		}

		let scopes: [Scope]
		let idByScope: [ObjectIdentifier: ScopeID]
	}

	private var scopeStorage = ScopeStorage(scopes: [], idByScope: [:])
	/// The number of positions `scopeStorage` names, which a map made from a `Base` names without holding the scopes.
	private var baseScopeCount = 0
	/// The scopes given positions after `scopeStorage`'s, in `ScopeID` order.
	private var addedScopes = [Scope]()
	/// The positions of `addedScopes`, and of a signature pass's scopes, which name the base's (`overlaying`).
	private var addedIDByScope = [ObjectIdentifier: ScopeID]()
	/// A signature pass's scopes, held for as long as their identifiers name positions (`overlaying`).
	private var overlaidScopes = [Scope]()

	/// Every scope this map gave a position, in `ScopeID` order.
	var scopesInIDOrder: [Scope] {
		scopeStorage.scopes + addedScopes
	}

	/// The record of `scope`, a scope this map gave a position, or `nil` for one it gave none.
	func record(of scope: Scope) -> ScopeRecord? {
		let identifier = ObjectIdentifier(scope)
		return (addedIDByScope[identifier] ?? scopeStorage.idByScope[identifier]).map { table[$0] }
	}

	/// The position of `scope`, given to it now when it has none.
	private mutating func id(of scope: Scope) -> ScopeID {
		let identifier = ObjectIdentifier(scope)
		if let id = addedIDByScope[identifier] ?? scopeStorage.idByScope[identifier] {
			return id
		} else {
			let id = ScopeID(baseScopeCount + addedScopes.count)
			addedScopes.append(scope)
			addedIDByScope[identifier] = id
			return id
		}
	}

	/// Makes the record of every scope given a position but no record yet, in `ScopeID` order; each can give more positions.
	/// Making a record reads nothing of the table, so the records are put in it together, after the last is made.
	private mutating func freezePendingScopes() {
		var count = table.count
		guard count < baseScopeCount + addedScopes.count else { return }
		var pendingRecords = [Int: ScopeRecord]()
		while count < baseScopeCount + addedScopes.count {
			pendingRecords[count] = recordCountingMisses(freezing: addedScopes[count - baseScopeCount])
			count += 1
		}
		table = table.changing { contents in
			contents.overlaidRecords.merge(pendingRecords) { _, pendingRecord in pendingRecord }
			contents.count = count
		}
	}

	/// Publishes the snapshot of the ID space in the table, which then holds every ID its records hold.
	private mutating func publishInterner() {
		let interner = internerSpace.snapshot()
		table = table.changing { $0.interner = interner }
	}

	/// The record of `scope`, giving a position to each scope it refers to: with `holeArguments` where they are given.
	private mutating func record(freezing scope: Scope, holeArguments givenHoleArguments: [ScopeRecord.HoleArgument]? = nil) -> ScopeRecord {
		var propertiesToGenerate = [ScopeRecord.PropertyToGenerate]()
		var instantiatedTypeIDs = [TypeID]()
		propertiesToGenerate.reserveCapacity(scope.propertiesToGenerate.count)
		instantiatedTypeIDs.reserveCapacity(scope.propertiesToGenerate.count)
		for propertyToGenerate in scope.propertiesToGenerate {
			switch propertyToGenerate {
			case let .instantiated(property, childScope, erasedToConcreteExistential):
				propertiesToGenerate.append(.instantiated(property, id(of: childScope), erasedToConcreteExistential: erasedToConcreteExistential, id: internerSpace.intern(property)))
				instantiatedTypeIDs.append(internerSpace.intern(property.typeDescription.asInstantiatedType))
			case let .hole(property, erasedToConcreteExistential, _):
				propertiesToGenerate.append(.hole(property, erasedToConcreteExistential: erasedToConcreteExistential))
				instantiatedTypeIDs.append(internerSpace.intern(property.typeDescription.asInstantiatedType))
			case let .aliased(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, declarationReference):
				propertiesToGenerate.append(.aliased(property, fulfilledBy: fulfillingProperty, erasedToConcreteExistential: erasedToConcreteExistential, onlyIfAvailable: onlyIfAvailable, declarationReference: declarationReference))
				instantiatedTypeIDs.append(internerSpace.intern(property.typeDescription.asInstantiatedType))
			}
		}
		let holeArguments = givenHoleArguments ?? scope.holeArguments.map { holeArgument -> ScopeRecord.HoleArgument in
			switch holeArgument {
			case let .fill(hole, fillScope):
				.fill(hole, id(of: fillScope), fillContext(of: hole))
			case let .passUp(hole):
				.passUp(hole)
			}
		}
		let internerSpace = internerSpace
		return ScopeRecord(freezing: scope, concreteTypeID: internerSpace.intern(scope.instantiable.concreteInstantiable), propertiesToGenerate: propertiesToGenerate, instantiatedTypeIDs: instantiatedTypeIDs, holeArguments: holeArguments) { property in
			internerSpace.interning(countingMissesIn: .internedAtFreeze) { internerSpace.intern(property) }
		}
	}

	/// The record of `scope`, as `record(freezing:holeArguments:)` makes it, counting what a leaf that calls a seam or
	/// another module's public mock interns as interned at freeze: its instantiable is the call's signature.
	private mutating func recordCountingMisses(freezing scope: Scope, holeArguments givenHoleArguments: [ScopeRecord.HoleArgument]? = nil) -> ScopeRecord {
		if scope.seamCall != nil || scope.publicMockCall != nil {
			internerSpace.interning(countingMissesIn: .internedAtFreeze) { record(freezing: scope, holeArguments: givenHoleArguments) }
		} else {
			record(freezing: scope, holeArguments: givenHoleArguments)
		}
	}

	/// What the tree of a fill of `hole` is built with, interned now.
	private func fillContext(of hole: SeamSignature.Hole) -> ScopeRecord.FillContext {
		internerSpace.interning(countingMissesIn: .excluded) { fillContextInterned(of: hole) }
	}

	private func fillContextInterned(of hole: SeamSignature.Hole) -> ScopeRecord.FillContext {
		ScopeRecord.FillContext(
			propertyID: internerSpace.intern(hole.property),
		)
	}
}

extension ScopeTable {
	/// The record each of `keys` names, as text in which each scope it refers to is named by the smallest of `keys` that
	/// names it, never by its position, so that two tables of one pass that number their records differently compare
	/// (the overlay oracle). A key that names no record is left out.
	func projectionByKey(_ keys: some Collection<TypeDescription>) -> [TypeDescription: String] {
		var smallestKeyByID = [ScopeID: TypeDescription]()
		for key in keys {
			if let id = id(forKey: key), smallestKeyByID[id].map({ TypeDescription.precedesInScopeOrder(key, $0) }) ?? true {
				smallestKeyByID[id] = key
			}
		}
		func name(_ id: ScopeID) -> String {
			smallestKeyByID[id]?.asSource ?? "unkeyed \(self[id].instantiable.concreteInstantiable.asSource)"
		}
		var projectionByKey = [TypeDescription: String]()
		for key in keys {
			guard let id = id(forKey: key) else { continue }
			let record = self[id]
			var text = "\(record.instantiable.concreteInstantiable.asSource)"
			if let seamCall = record.seamCall {
				text.append(" calls \(seamCall.guardTypeName)")
			}
			for propertyToGenerate in record.propertiesToGenerate {
				switch propertyToGenerate {
				case let .instantiated(property, childID, _, _):
					text.append(" \(property.asSource) -> \(name(childID))")
				case let .hole(property, _):
					text.append(" \(property.asSource) -> hole")
				case let .aliased(property, fulfillingProperty, _, _, _):
					text.append(" \(property.asSource) = \(fulfillingProperty.asSource)")
				}
			}
			for holeArgument in record.holeArguments {
				switch holeArgument {
				case let .fill(hole, fillID, _):
					text.append(" fill \(hole.property.asSource) -> \(name(fillID))")
				case let .passUp(hole):
					text.append(" pass up \(hole.property.asSource)")
				}
			}
			for line in record.fillLabelsReadOnlyIfAvailable.map({ " \($0.key) reads only if available \($0.value.sorted())" }).sorted() {
				text.append(line)
			}
			projectionByKey[key] = text
		}
		return projectionByKey
	}
}

extension ScopeTable {
	/// The table as text: each record in `ScopeID` order, by its concrete type, the keys that reach it, and the positions of
	/// the scopes it builds and fills. Two freezes of one map give the same text exactly when they give the same table.
	fileprivate var projection: String {
		var keysByID = [ScopeID: [TypeDescription]]()
		for (key, id) in storage.idByKey {
			keysByID[id, default: []].append(key)
		}
		var lines = [String]()
		for index in 0..<count {
			let record = self[ScopeID(index)]
			var line = "\(index): \(record.instantiable.concreteInstantiable.asSource)"
			let keys = (keysByID[ScopeID(index)] ?? []).sorted(by: TypeDescription.precedesInScopeOrder)
			line.append(" keys [\(keys.map(\.asSource).joined(separator: ", "))]")
			for propertyToGenerate in record.propertiesToGenerate {
				switch propertyToGenerate {
				case let .instantiated(property, id, _, _):
					line.append(" \(property.label) -> \(id.index)")
				case let .hole(property, _):
					line.append(" \(property.label) -> hole")
				case let .aliased(property, fulfillingProperty, _, _, _):
					line.append(" \(property.label) = \(fulfillingProperty.label)")
				}
			}
			for case let .fill(hole, id, _) in record.holeArguments {
				line.append(" fill \(hole.property.label) -> \(id.index)")
			}
			lines.append(line)
		}
		return lines.joined(separator: "\n")
	}
}

/// What the tests read of each freeze, and how they order its entries: set by the tests, never by the tool.
/// The module declaration IDs (`TypeFactsModuleIDs`) of the declarations a frozen map's own records make, given once, when
/// the map freezes (`FrozenScopeMap.init(freezing:interningIn:)`), in record order. A declaration a record makes is one of
/// its slots: each of its properties to generate (a child it instantiates, an alias or a hole it declares), then each of
/// its hole arguments, the order `TypeFactsDeclaration.edges` lists them in, so that a walk gives a declaration it reaches
/// through a base record's slot its ID with one array read. Two slots that build one record as one property, alike, make
/// one declaration and share its ID. A world's root, its own slots, and a record a table holds beyond its map's, are no
/// slot of a base record: the module's serial builder numbers those (`TypeFactsModuleIDs.Builder`). These are the only two
/// sites that give a module declaration ID; this one's initializer is private to the freeze.
///
/// No ID reaches output: a test numbers the IDs in another order (`FrozenModuleDeclarationsObservation.idOrder`) and
/// compares everything SafeDI produces.
final class FrozenModuleDeclarations: Sendable {
	/// A declaration of a base record built as a property, by the record's position, the property's raw ID, and how it is
	/// built.
	struct Child: Hashable, Sendable {
		let record: Int32
		let property: Int32
		let erasedToConcreteExistential: Bool
		let isFill: Bool
	}

	/// The module ID of the declaration slot `slot` of the base record at `record` makes, or -1 for a slot that makes none:
	/// a property the record lists again, or a hole it passes up.
	func id(ofSlot slot: Int, ofRecord record: Int32) -> Int32 {
		idBySlot[Int(slotOffsets[Int(record)]) + slot]
	}

	/// The module ID of `child` where a base record makes it, or -1 where none does: a root's own child no base record
	/// builds as that property is numbered by the module's serial builder.
	func id(of child: Child) -> Int32 {
		idByChild[child] ?? -1
	}

	/// No declarations: the numbering of a table frozen from no map.
	fileprivate init() {
		slotOffsets = [0]
		idBySlot = []
		idByChild = [:]
	}

	/// Numbers the declarations `records` make, in their order, in IDs reserved from `internerSpace`.
	fileprivate init(numbering records: [ScopeRecord], interningIn internerSpace: ConstructionInternerSpace) {
		var slotOffsets = [Int32]()
		slotOffsets.reserveCapacity(records.count + 1)
		var localIDBySlot = [Int32]()
		var localIDByChild = [Child: Int32]()
		var count: Int32 = 0
		func newID() -> Int32 {
			count += 1
			return count - 1
		}
		for record in records {
			slotOffsets.append(Int32(localIDBySlot.count))
			// As `TypeFactsDeclaration.edges` lists them: a property listed again makes no declaration, and its slot keeps -1.
			let recordStart = localIDBySlot.count
			localIDBySlot.append(contentsOf: repeatElement(-1, count: record.propertiesToGenerate.count))
			var listedProperties = Set<Property>()
			for (index, propertyToGenerate) in record.propertiesToGenerate.enumerated() where listedProperties.insert(propertyToGenerate.property).inserted {
				switch propertyToGenerate {
				case let .instantiated(_, childID, erasedToConcreteExistential, propertyID):
					let child = Child(record: childID.index, property: propertyID.raw, erasedToConcreteExistential: erasedToConcreteExistential, isFill: false)
					if let id = localIDByChild[child] {
						localIDBySlot[recordStart + index] = id
					} else {
						let id = newID()
						localIDByChild[child] = id
						localIDBySlot[recordStart + index] = id
					}
				case .hole, .aliased:
					localIDBySlot[recordStart + index] = newID()
				}
			}
			for holeArgument in record.holeArguments {
				switch holeArgument {
				case let .fill(hole, childID, fillContext):
					let child = Child(record: childID.index, property: fillContext.propertyID.raw, erasedToConcreteExistential: hole.erasedToConcreteExistential, isFill: true)
					if let id = localIDByChild[child] {
						localIDBySlot.append(id)
					} else {
						let id = newID()
						localIDByChild[child] = id
						localIDBySlot.append(id)
					}
				case .passUp:
					localIDBySlot.append(-1)
				}
			}
		}
		slotOffsets.append(Int32(localIDBySlot.count))
		let first = internerSpace.reservingModuleDeclarationIDs(Int(count))
		let positions = FrozenModuleDeclarationsObservation.idOrder.map { $0(Int(count)).map(Int32.init) }
		func moduleID(_ localID: Int32) -> Int32 {
			first + (positions?[Int(localID)] ?? localID)
		}
		self.slotOffsets = slotOffsets
		idBySlot = localIDBySlot.map { $0 < 0 ? -1 : moduleID($0) }
		idByChild = localIDByChild.mapValues(moduleID)
	}

	/// Where each record's slots start in `idBySlot`, by its position; one more than the records.
	private let slotOffsets: [Int32]
	/// The module ID of each slot's declaration, or -1.
	private let idBySlot: [Int32]
	/// For lookup only, never iterated: the module ID of each declaration of a base record built as a property.
	private let idByChild: [Child: Int32]
}

/// What the members of each dependency cycle of a frozen map are declared as: found once, when the map freezes
/// (`FrozenScopeMap.init(freezing:interningIn:findingCycleDeclarations:)`), and read by every root whose world holds a member.
///
/// A cycle's members are the same whichever root reaches it: what a record builds is the record's own, so a root that
/// reaches one member reaches them all by the same declarations, and nothing a root itself declares is built beneath the
/// cycle. A declaration is on a cycle where the record that makes it and the record it builds reach each other.
///
/// The map a seam's signature pass reads builds the module's seams in place, where the pass calls them
/// (`FrozenScopeMap.overlaying`). A seam's call passes only what the seam's tree builds, so a cycle through one holds at
/// least here what it holds there; every other cycle is the same. A root that calls such a seam as a leaf can so keep `nil`
/// for a label only the seam's own tree declares on the cycle, where the call passes a value.
///
/// It holds a component's number for each record and the forms of each cycle's declarations, for as long as its map's table.
final class FrozenCycleDeclarations: Sendable {
	/// No cycle: what a table frozen from no map holds, or from one whose readers ask for none.
	init() {
		componentByRecord = []
		formsByComponent = [:]
	}

	/// Finds the cycles of `records`, where one of them receives a property only if available: no other type's
	/// construction asks.
	init(of records: [ScopeRecord]) {
		guard records.contains(where: { record in
			record.instantiable.dependencies.contains { $0.source == .received(onlyIfAvailable: true) }
		}) else {
			componentByRecord = []
			formsByComponent = [:]
			return
		}
		let declarationsByRecord = records.map(Self.declarations(madeBy:))
		GenerationWork.record(records.count + declarationsByRecord.reduce(0) { $0 + $1.count }, by: .findingCycleDeclarations)
		let componentByRecord = ScopeGenerator.stronglyConnectedComponents(of: declarationsByRecord.map { Set($0.map(\.record)) })
		var formsByComponent = [Int: Set<Property>]()
		for (record, declarations) in declarationsByRecord.enumerated() {
			for declaration in declarations where componentByRecord[record] == componentByRecord[declaration.record] {
				formsByComponent[componentByRecord[record], default: []].formUnion(CycleParameter.forms(providedBy: declaration.property))
			}
		}
		self.componentByRecord = componentByRecord
		self.formsByComponent = formsByComponent
	}

	/// Whether a member of the cycle the record at `record` is on is declared as `property` or as its optional: the label
	/// and the type, since two members can be declared as one label of two types. The optional is the form asked for, since
	/// a declaration of either provides it: a member declared `@Instantiated(onlyIfAvailable: true)` is an optional itself.
	func isMember(ofCycleOfRecord record: Int, declaredAs property: Property) -> Bool {
		componentByRecord.indices.contains(record) && formsByComponent[componentByRecord[record]]?.contains(property.asOptionalProperty) == true
	}

	/// The declarations `record` makes that build a record, each with that record's position.
	private static func declarations(madeBy record: ScopeRecord) -> [(record: Int, property: Property)] {
		var declarations = [(record: Int, property: Property)]()
		for case let .instantiated(property, id, _, _) in record.propertiesToGenerate {
			declarations.append((Int(id.index), property))
		}
		for case let .fill(hole, id, _) in record.holeArguments {
			declarations.append((Int(id.index), hole.property))
		}
		return declarations
	}

	/// The strongly connected component of each record, by its position. Empty where nothing asks.
	private let componentByRecord: [Int]
	/// For lookup only, never iterated: each form the members of a component's cycles provide, by the component.
	private let formsByComponent: [Int: Set<Property>]
}

/// How the tests order the module declaration IDs a freeze gives: set by the tests, never by the tool.
public enum FrozenModuleDeclarationsObservation {
	/// When set, a freeze gives its declarations the IDs this returns, a permutation of the positions of as many
	/// declarations as it is passed, so that a test can show that no module declaration ID reaches what SafeDI produces.
	@TaskLocal public static var idOrder: TaskLocalFunction<@Sendable (_ declarationCount: Int) -> [Int]>?
}

public enum ScopeTableObservation {
	/// When set, each freeze takes its map's entries, and each signature pass's overlay its pass map's, in the order this
	/// returns, a permutation of the positions of as many entries as it is passed, so that a test can show a table does not
	/// depend on the order entries arrive in.
	@TaskLocal public static var entryOrder: TaskLocalFunction<@Sendable (_ entryCount: Int) -> [Int]>?
	/// Called with each table a map freezes, and each table a signature pass assembles (`FrozenScopeMap.overlaying`), as text
	/// (`ScopeTable.projection`).
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (_ projection: String) -> Void>?
	/// When set, called once per seam signature pass with each key whose record in the pass's table, assembled from the base
	/// and the pass's overlay, differs from the record frozen from the pass's own map (by `ScopeTable.projectionByKey`), and
	/// each key outside the pass's map that names a record: the overlay oracle. Empty when the two agree.
	@TaskLocal public static var overlayOracle: TaskLocalFunction<@Sendable (_ mismatches: [String]) -> Void>?
	/// Called once per seam signature pass with the types, by `asSource` in sorted order, of the seam calls whose records
	/// the pass's table takes from the pass's map rather than the base's (`FrozenScopeMap.overlaying`).
	@TaskLocal public static var overlaidCallRecords: TaskLocalFunction<@Sendable (_ calledTypes: [String]) -> Void>?
}

extension TypeDescription {
	/// Whether `lhs` comes before `rhs` in the order of a `ScopeTable`'s records: by `<`, which compares spellings, and, for
	/// two unequal types of one spelling, which `<` leaves unordered, by their structure as `String(reflecting:)` spells it.
	/// A total order on unequal types, so no arrival order breaks a tie.
	static func precedesInScopeOrder(_ lhs: TypeDescription, _ rhs: TypeDescription) -> Bool {
		ScopeOrderKey(lhs).precedes(ScopeOrderKey(rhs))
	}

	/// A type with the spellings `precedesInScopeOrder` compares, spelled once, so that a sort of many types spells each
	/// once rather than at every comparison. Held only for the sort that makes it, and a class, so that the sort
	/// copies a reference where it reads one.
	final class ScopeOrderKey {
		init(_ type: TypeDescription) {
			self.type = type
			spellings = (withoutAny: type.withoutAny.asSource, asSource: type.asSource)
		}

		/// Whether this key's type comes before `other`'s in `precedesInScopeOrder`'s order: by `<`'s spellings, then, for
		/// two unequal types of one spelling, by their structure as `String(reflecting:)` spells it.
		func precedes(_ other: ScopeOrderKey) -> Bool {
			spellings < other.spellings || (spellings == other.spellings && String(reflecting: type) < String(reflecting: other.type))
		}

		private let type: TypeDescription
		private let spellings: (withoutAny: String, asSource: String)
	}
}
