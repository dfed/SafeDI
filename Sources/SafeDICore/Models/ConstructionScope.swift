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

	/// The names every function that builds this scope spells `@escaping` (`ScopeRecord.typesDeclaredEscaping`).
	var typesDeclaredEscaping: Set<TypeDescription> {
		record.typesDeclaredEscaping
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

	/// See `ScopeRecord.labelsNotHandedToFillBySite`.
	var labelsNotHandedToFillBySite: [SeamSignature.Hole.Site: SeamSignature.Hole.LabelsNotHanded] {
		record.labelsNotHandedToFillBySite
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

	var forwardedLazilyInstantiatedInstanceProperties: [Property] {
		record.forwardedLazilyInstantiatedInstanceProperties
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
	}

	/// Every property that the scope generates. A caller that needs one of them asks for that one
	/// (`propertyToGenerate(at:)`), since this makes them all.
	var propertiesToGenerate: [PropertyToGenerate] {
		GenerationWork.record(record.propertiesToGenerate.count, by: .listingPropertiesOfScopes)
		return record.propertiesToGenerate.indices.map(propertyToGenerate)
	}

	/// The property of `propertiesToGenerate` at `index`.
	func propertyToGenerate(at index: Int) -> PropertyToGenerate {
		switch record.propertiesToGenerate[index] {
		case let .instantiated(property, id, erasedToConcreteExistential, propertyID):
			.instantiated(property, ConstructionScope(table: table, record: table[id]), erasedToConcreteExistential: erasedToConcreteExistential, id: propertyID)
		case let .hole(property, erasedToConcreteExistential):
			.hole(property, erasedToConcreteExistential: erasedToConcreteExistential)
		case let .aliased(property, fulfillingProperty, erasedToConcreteExistential, onlyIfAvailable, declarationReference):
			.aliased(property, fulfilledBy: fulfillingProperty, erasedToConcreteExistential: erasedToConcreteExistential, onlyIfAvailable: onlyIfAvailable, declarationReference: declarationReference)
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

	/// The places that the scope’s call fills, in the order of `holeArguments`.
	var holesFilled: [SeamSignature.Hole] {
		record.holeArguments.compactMap { argument in
			switch argument {
			case let .fill(hole, _, _): hole
			case .passUp: nil
			}
		}
	}

	/// Of each fill of `holeArguments`, in order, whether the called library type builds the place in a `@Sendable` function, or the
	/// place holds a `Sendable` builder itself.
	var fillsBuiltInSendableFunctions: [Bool] {
		record.holeArguments.compactMap { argument in
			switch argument {
			case let .fill(hole, _, _):
				hole.isSendable || hole.property.propertyType.isSendable
			case .passUp:
				nil
			}
		}
	}

	/// The hole of the fill `position` fills before the last of `holeArguments`, read without going over the others.
	/// `nil` where there are not as many fills.
	func hole(ofFillBeforeLast position: Int) -> SeamSignature.Hole? {
		GenerationWork.record(1, by: .findingFillsAroundPlaces)
		return record.fillIndices.dropLast(position).last.map(hole(ofArgumentAt:))
	}

	let table: ScopeTable
	fileprivate let record: ScopeRecord
}
