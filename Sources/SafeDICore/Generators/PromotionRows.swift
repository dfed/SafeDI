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

/// What the check of children that require one another reads of a frozen map's records
/// (`DependencyTreeGenerator.childrenRequiringEachOther(of:children:rows:)`): what each record's tree receives from above it,
/// what each record declares, and the children it builds. Production validation reads it of the received-properties column
/// folded at the freeze (`FrozenReceivedProperties`), and a mock root's promotion reads it of its rows (`PromotionRows`).
protocol ReceivedPropertiesRows: Sendable {
	/// What the tree of `record` receives from above it.
	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties
	/// What `record` declares for the records beneath it.
	func declarations(of record: ScopeRecord) -> DependencyTreeGenerator.ScopeDeclarations
	/// Each property `record` instantiates, as it builds it, with the record that builds it, in order.
	func instantiatedChildren(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)]
}

/// What promotion reads of a mock scope map's records, one set of rows per frozen map: the records path of promotion
/// (`DependencyTreeGenerator.promoteMockRoot(_:rootRecord:rows:)`) reads a mock root's own row, the rows of what it promotes, and
/// their facts, which are folded once for the map (`PromotionRecordFacts`).
protocol PromotionRows: ReceivedPropertiesRows {
	/// The record the map holds under `type`, with its position in the map's table, which a mock root's record names it by
	/// (`FrozenScopeMap.freezing(mockRootOf:ownRecord:promoted:)`), or `nil` when it holds none.
	func record(forType type: TypeDescription) -> (id: ScopeID, record: ScopeRecord)?
	/// Whether a mock can build the received `property` from `record` (`DependencyTreeGenerator.mockCanBuild(_:from:)`).
	func mockCanBuild(_ property: Property, from record: ScopeRecord) -> Bool
	/// The concrete type a mock builds `property` from when no record is keyed by its type
	/// (`DependencyTreeGenerator.concreteTypeErased(to:in:)`).
	func concreteTypeErased(to property: Property) -> TypeDescription?
	/// The properties `record` builds, in order.
	func propertiesToGenerate(of record: ScopeRecord) -> [ScopeRecord.PropertyToGenerate]
	/// Each property the tree of `record` receives or renames from above, in the order a walk of the tree first meets it,
	/// each once (`PromotionRecordFacts.receivesInTreeOrderByRecord`).
	func receivesInTreeOrder(of record: ScopeRecord) -> [Property]
	/// The fills the calls of other modules' public mocks in the tree of `record` pass, in the order the same walk meets
	/// them, each once.
	func fillsInTreeOrder(of record: ScopeRecord) -> [ScopeRecord]
	/// Each place of `record`'s call, a seam's or another module's public mock's, that a fill fulfills, with the fill's
	/// record, in order.
	func holeFills(of record: ScopeRecord) -> [(hole: SeamSignature.Hole, record: ScopeRecord)]
	/// What the tree of `record`, the record included, holds of what the checks of a mock root's tree ask.
	func treeHoldings(of record: ScopeRecord) -> PromotionRecordFacts.TreeHoldings
	/// The subtree of each record of the map, as a mock root's cycle validation reads it (`MockRootCycleSubtrees`).
	var cycleSubtrees: MockRootCycleSubtrees { get }
	/// Whether this module can construct everything the tree of `record`, built as `property`, constructs, which a mock
	/// promotes a dependency the calls of other modules' public mocks build when passed `nil` only where it can.
	func constructsAccessibly(_ record: ScopeRecord, builtAs property: Property) -> Bool
}

/// The rows of one frozen map: the fields of its `ScopeRecord`s, and the facts folded once for the map
/// (`PromotionRecordFacts`).
struct ScopeRecordPromotionRows: PromotionRows {
	/// - Parameter checksConstructions: Whether the promotion checks which of what the calls of other modules' public mocks
	///   build when passed `nil` this module can construct: where it does not, it promotes each, as the Scope path does
	///   without an emitting module. Where it does, the module is the one `facts` were folded for.
	init(table: ScopeTable, erasedToConcreteTypeMap: [TypeDescription: TypeDescription], facts: PromotionRecordFacts, checksConstructions: Bool) {
		self.table = table
		self.erasedToConcreteTypeMap = erasedToConcreteTypeMap
		self.facts = facts
		self.checksConstructions = checksConstructions
	}

	func record(forType type: TypeDescription) -> (id: ScopeID, record: ScopeRecord)? {
		table.id(forKey: type).map { (id: $0, record: table[$0]) }
	}

	func receivedProperties(of record: ScopeRecord) -> DependencyTreeGenerator.ReceivedProperties {
		facts.receivedProperties(of: record) ?? DependencyTreeGenerator.ReceivedProperties(received: [], onlyIfAvailable: [], requiredAliasFulfillingProperties: [], passedByPublicMockCalls: [], builtWhenNilByPublicMockCalls: [])
	}

	func declarations(of record: ScopeRecord) -> DependencyTreeGenerator.ScopeDeclarations {
		DependencyTreeGenerator.ScopeDeclarations(record: record)
	}

	func mockCanBuild(_ property: Property, from record: ScopeRecord) -> Bool {
		DependencyTreeGenerator.mockCanBuild(property, from: record.instantiable)
	}

	func concreteTypeErased(to property: Property) -> TypeDescription? {
		DependencyTreeGenerator.concreteTypeErased(to: property, in: erasedToConcreteTypeMap)
	}

	func propertiesToGenerate(of record: ScopeRecord) -> [ScopeRecord.PropertyToGenerate] {
		record.propertiesToGenerate
	}

	func receivesInTreeOrder(of record: ScopeRecord) -> [Property] {
		facts.receivesInTreeOrder(of: record)
	}

	func fillsInTreeOrder(of record: ScopeRecord) -> [ScopeRecord] {
		facts.fillsInTreeOrder(of: record)
	}

	func instantiatedChildren(of record: ScopeRecord) -> [(property: Property, record: ScopeRecord)] {
		var children = [(property: Property, record: ScopeRecord)]()
		for case let .instantiated(property, childID, _, _) in record.propertiesToGenerate {
			children.append((property, table[childID]))
		}
		return children
	}

	func holeFills(of record: ScopeRecord) -> [(hole: SeamSignature.Hole, record: ScopeRecord)] {
		var fills = [(hole: SeamSignature.Hole, record: ScopeRecord)]()
		for case let .fill(hole, fillID, _) in record.holeArguments {
			fills.append((hole, table[fillID]))
		}
		return fills
	}

	func treeHoldings(of record: ScopeRecord) -> PromotionRecordFacts.TreeHoldings {
		facts.treeHoldings(of: record)
	}

	var cycleSubtrees: MockRootCycleSubtrees {
		facts.cycleSubtrees
	}

	func constructsAccessibly(_ record: ScopeRecord, builtAs property: Property) -> Bool {
		guard checksConstructions else { return true }
		return facts.constructsAccessibly(record, rootIsConstructedWithMockMethod: record.instantiable.mockReturnTypeIsCompatible(withPropertyType: property.typeDescription.asInstantiatedType)) ?? true
	}

	private let table: ScopeTable
	private let erasedToConcreteTypeMap: [TypeDescription: TypeDescription]
	private let facts: PromotionRecordFacts
	private let checksConstructions: Bool
}
