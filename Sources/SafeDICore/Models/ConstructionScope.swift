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

/// A scope as construction reads it: a record of a frozen `ScopeTable`, with the table that names the scopes it builds and
/// fills. Construction reads nothing of a `Scope` itself, so a tree can be built from it on any task.
struct ConstructionScope: Sendable {
	init(table: ScopeTable, record: ScopeRecord) {
		self.table = table
		self.record = record
	}

	/// What a construction memo keys and keeps alive for this scope: its record, which every table made from one frozen
	/// map shares, and which names one scope in each.
	var identity: ScopeRecord {
		record
	}

	var instantiable: Instantiable {
		record.instantiable
	}

	/// The ID of `instantiable`'s concrete type in `interner`.
	var concreteTypeID: TypeID {
		record.concreteTypeID
	}

	/// The IDs this scope's record holds, and what each projects.
	var interner: ConstructionInterner {
		table.interner
	}

	var builtInlineSeamComment: String? {
		record.builtInlineSeamComment
	}

	var isUnavailableDependency: Bool {
		record.isUnavailableDependency
	}

	var isCallPlace: Bool {
		record.isCallPlace
	}

	var callPlaceRequiredAliasFulfillingProperties: Set<Property> {
		record.callPlaceRequiredAliasFulfillingProperties
	}

	var seamCall: SeamCall? {
		record.seamCall
	}

	var publicMockCall: PublicMockCall? {
		record.publicMockCall
	}

	var calledBuilders: CalledBuilders? {
		record.calledBuilders
	}

	/// See `ScopeRecord.caseFieldsByCaseKey`.
	var caseFieldsByCaseKey: [String: ScopeGenerator.CaseFields] {
		record.caseFieldsByCaseKey
	}

	/// See `ScopeRecord.labelsSomeInnerRouteLacksBySite`.
	var labelsSomeInnerRouteLacksBySite: [SeamSignature.Hole.Site: Set<String>] {
		record.labelsSomeInnerRouteLacksBySite
	}

	var fillReceivedProperties: [SeamSignature.Hole.Site: Set<Property>] {
		record.fillReceivedProperties
	}

	var fillLabelsReadOnlyIfAvailable: [SeamSignature.Hole.Site: Set<String>] {
		record.fillLabelsReadOnlyIfAvailable
	}

	var propertiesToDeclare: Set<Property> {
		record.propertiesToDeclare
	}

	var instantiatedDependenciesNotGenerated: [Dependency] {
		record.instantiatedDependenciesNotGenerated
	}

	var declaredLabels: Set<String> {
		record.declaredLabels
	}

	var sortedDeclaredPropertyForms: [(property: Property, forms: Set<Property>)] {
		record.sortedDeclaredPropertyForms
	}

	var declaredLazilyInstantiatedInstanceProperties: Set<Property> {
		record.declaredLazilyInstantiatedInstanceProperties
	}

	var forwardedLazilyInstantiatedInstanceProperties: [Property] {
		record.forwardedLazilyInstantiatedInstanceProperties
	}

	/// `ScopeRecord.createdBinding(of:)`.
	func createdBinding(of property: Property) -> Property? {
		record.createdBinding(of: property)
	}

	/// `Scope.PropertyToGenerate`, with the scope built read from the table.
	enum PropertyToGenerate: Sendable {
		case instantiated(Property, ConstructionScope, erasedToConcreteExistential: Bool, id: PropertyID)
		case hole(Property, erasedToConcreteExistential: Bool)
		case aliased(
			Property,
			fulfilledBy: Property,
			erasedToConcreteExistential: Bool,
			onlyIfAvailable: Bool,
			declarationReference: String,
		)

		/// The property the scope lists the child under.
		var listedProperty: Property {
			switch self {
			case let .instantiated(property, _, _, _), let .hole(property, _), let .aliased(property, _, _, _, _):
				property
			}
		}
	}

	var propertiesToGenerate: [PropertyToGenerate] {
		record.propertiesToGenerate.map { propertyToGenerate in
			switch propertyToGenerate {
			case let .instantiated(property, id, erasedToConcreteExistential, propertyID):
				.instantiated(property, ConstructionScope(table: table, record: table[id]), erasedToConcreteExistential: erasedToConcreteExistential, id: propertyID)
			case let .hole(property, erasedToConcreteExistential):
				.hole(property, erasedToConcreteExistential: erasedToConcreteExistential)
			case let .aliased(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, declarationReference):
				.aliased(property, fulfilledBy: fulfillingProperty, erasedToConcreteExistential: erasedToConcreteExistential, onlyIfAvailable: onlyIfAvailable, declarationReference: declarationReference)
			}
		}
	}

	/// `Scope.HoleArgument`, with the fulfilling scope read from the table.
	enum HoleArgument: Sendable {
		case fill(SeamSignature.Hole, ConstructionScope, ScopeRecord.FillContext)
		case passUp(SeamSignature.Hole)
	}

	var holeArguments: [HoleArgument] {
		record.holeArguments.map { argument in
			switch argument {
			case let .fill(hole, id, fillContext):
				.fill(hole, ConstructionScope(table: table, record: table[id]), fillContext)
			case let .passUp(hole):
				.passUp(hole)
			}
		}
	}

	/// The scope of every declaration of the world this scope builds, each once: this scope, then each scope a scope met
	/// instantiates or fills, depth first. They are the scopes the facts' walk reaches (`TypeFactsDeclaration.edges`), found
	/// without making a declaration of each edge, for a question any one of them answers.
	var scopesOfWorld: [ConstructionScope] {
		var scopes = [self]
		var met: Set<ObjectIdentifier> = [ObjectIdentifier(record)]
		var next = 0
		while next < scopes.count {
			let scope = scopes[next]
			next += 1
			var childIDs = [ScopeID]()
			for case let .instantiated(_, id, _, _) in scope.record.propertiesToGenerate {
				childIDs.append(id)
			}
			for case let .fill(_, id, _) in scope.record.holeArguments {
				childIDs.append(id)
			}
			for id in childIDs where met.insert(ObjectIdentifier(table[id])).inserted {
				scopes.append(ConstructionScope(table: table, record: table[id]))
			}
		}
		return scopes
	}

	/// Whether the world this scope roots holds a call of another module's public mock (`publicMockCall`) beneath a type with
	/// no generated mock, or inside a `@Sendable` function: a scope built between this one and the call whose type
	/// generates no mock, or an edge on the way that opens a `@Sendable` function (a `SendableInstantiator`, erased or not,
	/// or a `SendableLazilyInstantiated`). Read from the records alone, each record once with each of the two answers of
	/// what is above it, whatever the number of paths: linear in the world's records and edges.
	var holdsPublicMockCallBeneathUnmockedTypeOrInsideSendableFunction: Bool {
		// The records met with each answer.
		var metUnflagged = Set<ObjectIdentifier>()
		var metFlagged = Set<ObjectIdentifier>()
		// Each scope with whether something above it, beneath this scope, is a type with no mock or a `@Sendable` function.
		var pending = [(scope: self, isBeneathUnmockedTypeOrInsideSendableFunction: false)]
		while let (scope, isFlagged) = pending.popLast() {
			var children = [(scope: ConstructionScope, opensSendableFunction: Bool)]()
			for case let .instantiated(property, child, _, _) in scope.propertiesToGenerate {
				children.append((child, property.propertyType.isSendable))
			}
			for case let .fill(_, child, _) in scope.holeArguments {
				children.append((child, false))
			}
			for (child, opensSendableFunction) in children {
				let isChildFlagged = isFlagged || opensSendableFunction
				guard child.publicMockCall == nil || !isChildFlagged else { return true }
				let isBeneathChildFlagged = isChildFlagged || !child.instantiable.generatesMock
				let isFirstMet = isBeneathChildFlagged ? metFlagged.insert(ObjectIdentifier(child.record)).inserted : metUnflagged.insert(ObjectIdentifier(child.record)).inserted
				if isFirstMet {
					pending.append((child, isBeneathChildFlagged))
				}
			}
		}
		return false
	}

	/// Whether a call of this scope fills a hole (`HoleArgument.fill`), read from the record without making the fill's scope.
	var fillsAHole: Bool {
		record.holeArguments.contains { argument in
			switch argument {
			case .fill:
				true
			case .passUp:
				false
			}
		}
	}

	let table: ScopeTable
	fileprivate let record: ScopeRecord
}

/// The scopes one tree builds at one place only: one reference reaches each, from a scope at one place, or it is the root
/// and nothing references it. Within one pass of the tree, no other place has a construction memo key that names such a
/// scope, so its place's generator is never reused there (see `ConstructionMemo`). A place a pass does not build (inside a
/// cycle it closes, say) only leaves a scope out where it could be in. Records are shared by every table of one frozen
/// map, and so by every tree built from it, so this is decided once per tree, from the tree's root.
///
/// A tree that may take a later pass keys every place: a later pass reuses a place's generator from the pass before only
/// through its entry (`ConstructionMemo.settledReuse`), and without one builds the place's whole subtree again, every pass.
struct ScopesBuiltAtOnePlace: Sendable {
	/// The scopes `root`'s tree builds at one place, or `nil` where the tree may take more than one pass: where a scope it
	/// reaches reaches itself again, through the scopes it builds or the fills of its calls (a cycle the tree closes, whose
	/// builder function can take parameters, or a call of a seam inside one of its own fills), or where a type it reaches
	/// receives an instantiator, which a loop of builders can rebind (`Scope.createScopeGenerator` builds a tree again while
	/// its cycle parameters, loops of builders or fills' labels change). Deciding a tree that takes one pass may take more
	/// only keys places the pass looks up in vain; it changes no generated code.
	init?(treeRootedAt root: ConstructionScope) {
		// The records the root reaches through the scopes it builds and the fills of its calls, each appended when it is
		// first referenced, after the record that references it, so the record that references a record referenced once
		// precedes it, and one pass in that order decides every record.
		var records = [root.record]
		var indexByRecord = [ObjectIdentifier(root.record): 0]
		var referenceCounts = [1]
		var lastReferrers = [0]
		var referencedIndices = [[Int]]()
		var referrer = 0
		while referrer < records.count {
			for dependency in records[referrer].instantiable.dependencies where dependency.receivesInstantiator {
				return nil
			}
			referencedIndices.append([])
			func reference(_ id: ScopeID) {
				let record = root.table[id]
				if let index = indexByRecord[ObjectIdentifier(record)] {
					referenceCounts[index] += 1
					lastReferrers[index] = referrer
					referencedIndices[referrer].append(index)
				} else {
					indexByRecord[ObjectIdentifier(record)] = records.count
					referencedIndices[referrer].append(records.count)
					records.append(record)
					referenceCounts.append(1)
					lastReferrers.append(referrer)
				}
			}
			for case let .instantiated(_, id, _, _) in records[referrer].propertiesToGenerate {
				reference(id)
			}
			// A fill place has no key and stores nothing, so counting its reference only keys, with nothing to hit, a scope the
			// tree otherwise builds at one place. The count is kept so that one place means one reference of any kind.
			for case let .fill(_, id, _) in records[referrer].holeArguments {
				reference(id)
			}
			referrer += 1
		}
		// The records leave in topological order, each once every reference to it has: a record that never leaves is on a
		// cycle, or beneath one.
		var unremovedReferenceCounts = referenceCounts
		unremovedReferenceCounts[0] -= 1
		var recordsLeft = unremovedReferenceCounts[0] == 0 ? [0] : []
		var leftCount = 0
		while let index = recordsLeft.popLast() {
			leftCount += 1
			for referenced in referencedIndices[index] {
				unremovedReferenceCounts[referenced] -= 1
				if unremovedReferenceCounts[referenced] == 0 {
					recordsLeft.append(referenced)
				}
			}
		}
		guard leftCount == records.count else { return nil }
		var isAtOnePlace = [Bool]()
		isAtOnePlace.reserveCapacity(records.count)
		var recordsAtOnePlace = Set<ObjectIdentifier>()
		for index in records.indices {
			let atOnePlace = referenceCounts[index] == 1 && (index == 0 || isAtOnePlace[lastReferrers[index]])
			isAtOnePlace.append(atOnePlace)
			if atOnePlace {
				recordsAtOnePlace.insert(ObjectIdentifier(records[index]))
			}
		}
		self.recordsAtOnePlace = recordsAtOnePlace
		self.records = records
	}

	/// Whether the tree builds `scope` at one place only.
	func contains(_ scope: ConstructionScope) -> Bool {
		recordsAtOnePlace.contains(ObjectIdentifier(scope.record))
	}

	private let recordsAtOnePlace: Set<ObjectIdentifier>
	/// Every record the tree reaches, held so that no other record takes the address of one `recordsAtOnePlace` names.
	private let records: [ScopeRecord]
}
