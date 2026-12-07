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

	/// The ID of the instantiated type of the property at `index` of `propertiesToGenerate` (`ScopeRecord.instantiatedTypeIDs`).
	func instantiatedTypeID(at index: Int) -> TypeID {
		record.instantiatedTypeIDs[index]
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

	/// See `ScopeRecord.publicMockCallFillStructBindingIDs`.
	var publicMockCallFillStructBindingIDs: [ScopeRecord.FillStructBindingIDs] {
		record.publicMockCallFillStructBindingIDs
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

	/// The hole the argument at `index` of `holeArguments` is passed for, read without making the scope of each fill,
	/// which `holeArguments` makes: a call's fills are read one at a time, once per edge.
	func hole(ofArgumentAt index: Int) -> SeamSignature.Hole {
		switch record.holeArguments[index] {
		case let .fill(hole, _, _), let .passUp(hole):
			hole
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
